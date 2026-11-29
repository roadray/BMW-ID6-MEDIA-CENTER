# BMW ID6 MEDIA CENTER v0.1.1 - resilient Windows build
[CmdletBinding()]
param(
    [switch]$Clean,
    [switch]$NoPause
)
$ErrorActionPreference = "Stop"
Set-Location -LiteralPath $PSScriptRoot
$env:PYTHONUTF8 = "1"
$env:PIP_DISABLE_PIP_VERSION_CHECK = "1"
$Venv = Join-Path $PSScriptRoot ".venv"
$Python = Join-Path $Venv "Scripts\python.exe"
$LogDir = Join-Path $PSScriptRoot "build-logs"
New-Item -ItemType Directory -Force -Path $LogDir | Out-Null
$Log = Join-Path $LogDir ("build-" + (Get-Date -Format "yyyyMMdd-HHmmss") + ".log")
$BuildExit = 0
try { Start-Transcript -Path $Log -Force | Out-Null } catch { Write-Warning "Transcript logging unavailable: $_" }

function Test-PythonCandidate {
    param([string]$Command, [string[]]$PrefixArgs = @())
    try {
        $output = & $Command @PrefixArgs -c "import sys,struct; print('%d.%d|%d' % (sys.version_info[0],sys.version_info[1],struct.calcsize('P')*8))" 2>&1
        if ($LASTEXITCODE -ne 0 -or -not $output) { return $false }
        $line = @($output | Where-Object { "$_" -match '^\d+\.\d+\|\d+$' } | Select-Object -Last 1)
        if ($line.Count -eq 0) { return $false }
        $parts = "$($line[0])".Trim().Split('|')
        $version = [version]$parts[0]
        return ($version.Major -eq 3 -and $version.Minor -ge 10 -and $version.Minor -le 14 -and $parts[1] -eq "64")
    } catch { return $false }
}

function New-BuildVenv {
    param([string]$Command, [string[]]$PrefixArgs = @())
    if (Test-Path $Venv) { Remove-Item $Venv -Recurse -Force }
    & $Command @PrefixArgs -m venv $Venv
    if ($LASTEXITCODE -ne 0 -or -not (Test-Path $Python)) {
        throw "Python virtual environment creation failed (exit code $LASTEXITCODE)."
    }
}

function Get-PrivatePythonInstaller {
    param([string]$Url, [string]$Destination)
    Write-Host "[Python runtime] Download source: $Url"
    Write-Host "[Python runtime] Destination: $Destination"
    if (Test-Path $Destination) {
        $existing = Get-Item $Destination
        if ($existing.Length -ge 10000000) {
            Write-Host "[Python runtime] Reusing existing installer ($([math]::Round($existing.Length/1MB,1)) MB)."
            return
        }
        Remove-Item $Destination -Force
    }

    $curl = Get-Command curl.exe -CommandType Application -ErrorAction SilentlyContinue
    if ($curl) {
        Write-Host "[Python runtime] Downloading with curl.exe (max 5 minutes; retry enabled)..."
        & $curl.Source --fail --location --show-error --retry 3 --retry-delay 2 --connect-timeout 20 --max-time 300 --output $Destination $Url
        $curlExit = $LASTEXITCODE
        if ($curlExit -ne 0) {
            if (Test-Path $Destination) { Remove-Item $Destination -Force -ErrorAction SilentlyContinue }
            throw "Python installer download failed using curl.exe (exit code $curlExit). Check network, proxy, firewall, or antivirus."
        }
    } else {
        Write-Host "[Python runtime] curl.exe not found. Using PowerShell download with a 5-minute timeout..."
        [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
        try {
            Invoke-WebRequest -Uri $Url -OutFile $Destination -UseBasicParsing -TimeoutSec 300
        } catch {
            if (Test-Path $Destination) { Remove-Item $Destination -Force -ErrorAction SilentlyContinue }
            throw "Python installer download failed: $($_.Exception.Message)"
        }
    }

    if (-not (Test-Path $Destination)) { throw "Download command finished but installer file does not exist." }
    $downloaded = Get-Item $Destination
    if ($downloaded.Length -lt 10000000) {
        Remove-Item $Destination -Force -ErrorAction SilentlyContinue
        throw "Downloaded installer is too small ($($downloaded.Length) bytes); likely an incomplete download or proxy error."
    }
    Write-Host "[Python runtime] Download complete: $([math]::Round($downloaded.Length/1MB,1)) MB"

    $signature = Get-AuthenticodeSignature -FilePath $Destination
    if ($signature.Status -ne "Valid" -or $signature.SignerCertificate.Subject -notmatch "Python Software Foundation") {
        Remove-Item $Destination -Force -ErrorAction SilentlyContinue
        throw "Downloaded Python installer signature is invalid or is not signed by Python Software Foundation. The file was rejected."
    }
    Write-Host "[Python runtime] Digital signature verified: $($signature.SignerCertificate.Subject)"
}

try {
    Write-Host "==================================================" -ForegroundColor Cyan
    Write-Host " BMW ID6 MEDIA CENTER v0.1.1 - Windows EXE Builder" -ForegroundColor Cyan
    Write-Host " Project: $PSScriptRoot"
    Write-Host " Log: $Log"
    Write-Host "==================================================" -ForegroundColor Cyan

    if ((Test-Path $Python) -and -not (Test-PythonCandidate -Command $Python)) {
        Write-Host "Existing .venv is incompatible; rebuilding only the project venv."
        Remove-Item $Venv -Recurse -Force
    }

    if (-not (Test-Path $Python)) {
        $selected = $false
        $pyLauncher = Get-Command py.exe -CommandType Application -ErrorAction SilentlyContinue
        if ($pyLauncher) {
            foreach ($minor in @(14,13,12,11,10)) {
                if (Test-PythonCandidate -Command $pyLauncher.Source -PrefixArgs @("-3.$minor")) {
                    Write-Host "Using Python 3.$minor (64-bit) via py launcher."
                    New-BuildVenv -Command $pyLauncher.Source -PrefixArgs @("-3.$minor")
                    $selected = $true
                    break
                }
            }
        }

        if (-not $selected) {
            $pythonCommands = @(Get-Command python.exe -CommandType Application -All -ErrorAction SilentlyContinue)
            foreach ($candidate in $pythonCommands) {
                if (Test-PythonCandidate -Command $candidate.Source) {
                    Write-Host "Using compatible Python: $($candidate.Source)"
                    New-BuildVenv -Command $candidate.Source
                    $selected = $true
                    break
                }
            }
        }

        if (-not $selected) {
            # The Python installer can report success while reusing an already
            # registered 3.12 installation instead of populating .python-runtime.
            # Resolve that existing interpreter directly before attempting a
            # private installer, and never alter the user's global PATH.
            $registeredPython = @()
            $registryLocations = @(
                @{ Hive = [Microsoft.Win32.Registry]::CurrentUser; Path = "Software\Python\PythonCore\3.12\InstallPath" },
                @{ Hive = [Microsoft.Win32.Registry]::LocalMachine; Path = "Software\Python\PythonCore\3.12\InstallPath" },
                @{ Hive = [Microsoft.Win32.Registry]::LocalMachine; Path = "Software\WOW6432Node\Python\PythonCore\3.12\InstallPath" }
            )
            foreach ($location in $registryLocations) {
                try {
                    $key = $location.Hive.OpenSubKey($location.Path)
                    if ($key) {
                        $installPath = $key.GetValue("")
                        $key.Close()
                        if ($installPath) {
                            $candidatePath = Join-Path ([string]$installPath) "python.exe"
                            if (Test-Path $candidatePath) { $registeredPython += $candidatePath }
                        }
                    }
                } catch {}
            }
            $registeredPython += @(
                (Join-Path $env:LOCALAPPDATA "Programs\Python\Python312\python.exe"),
                (Join-Path $env:ProgramFiles "Python312\python.exe")
            )
            foreach ($candidatePath in ($registeredPython | Select-Object -Unique)) {
                if (Test-Path $candidatePath) {
                    if (Test-PythonCandidate -Command $candidatePath) {
                        Write-Host "Using registered Python 3.12 (64-bit): $candidatePath"
                        New-BuildVenv -Command $candidatePath
                        $selected = $true
                        break
                    }
                }
            }
        }

        if (-not $selected) {
            $runtimeDir = Join-Path $PSScriptRoot ".python-runtime"
            $installer = Join-Path $env:TEMP "python-3.12.10-amd64.exe"
            $installerUrl = "https://www.python.org/ftp/python/3.12.10/python-3.12.10-amd64.exe"
            Write-Host "No supported Python 3.10-3.14 x64 found. Preparing private Python 3.12.10..."
            Get-PrivatePythonInstaller -Url $installerUrl -Destination $installer

            # Remove an incomplete previous private runtime before retrying.
            if (Test-Path $runtimeDir) {
                Write-Host "[Python runtime] Removing incomplete runtime directory..."
                Remove-Item $runtimeDir -Recurse -Force
            }
            New-Item -ItemType Directory -Force -Path $runtimeDir | Out-Null
            $installerLog = Join-Path $LogDir ("python-install-" + (Get-Date -Format "yyyyMMdd-HHmmss") + ".log")
            Write-Host "[Python runtime] Installing privately to: $runtimeDir"
            Write-Host "[Python runtime] Installer log: $installerLog"
            # Use one quoted argument string for Windows PowerShell 5.1 compatibility.
            $installArgs = '/quiet InstallAllUsers=0 "TargetDir=' + $runtimeDir + '" Include_pip=1 Include_launcher=0 Include_test=0 PrependPath=0 Shortcuts=0 /log "' + $installerLog + '"'
            $install = Start-Process -FilePath $installer -ArgumentList $installArgs -Wait -PassThru
            Write-Host "[Python runtime] Installer exit code: $($install.ExitCode)"
            if ($install.ExitCode -ne 0 -and $install.ExitCode -ne 3010) {
                throw "Private Python installation failed (exit code $($install.ExitCode)). Installer log: $installerLog"
            }
            $runtimePython = Join-Path $runtimeDir "python.exe"
            if (-not (Test-Path $runtimePython)) {
                $logTail = ""
                if (Test-Path $installerLog) {
                    $logTail = (Get-Content $installerLog -Tail 35 -ErrorAction SilentlyContinue) -join [Environment]::NewLine
                }
                throw ("Installer exit code {0}, but python.exe was not created at {1}. Installer log: {2}. Last log lines: {3}" -f $install.ExitCode, $runtimePython, $installerLog, $logTail)
            }
            Write-Host "[Python runtime] Installation verified."
            New-BuildVenv -Command $runtimePython
        }
    }

    if (-not (Test-Path $Python)) { throw "Build Python not found: $Python" }
    $Version = & $Python -c "import sys,struct; print(sys.version); print('Architecture: %s-bit' % (struct.calcsize('P')*8))"
    if ($LASTEXITCODE -ne 0) { throw "The project Python cannot start." }
    Write-Host $Version

    Write-Host "[1/4] Upgrade pip..."
    & $Python -m pip install --upgrade pip
    if ($LASTEXITCODE -ne 0) { throw "pip upgrade failed. Check network/proxy/SSL settings." }

    Write-Host "[2/4] Install dependencies..."
    & $Python -m pip install -r (Join-Path $PSScriptRoot "requirements-build.txt")
    if ($LASTEXITCODE -ne 0) { throw "Dependency installation failed. Check build-logs and internet access." }

    Write-Host "[3/4] Verify application imports..."
    & $Python -c "from PySide6.QtWidgets import QApplication; from bmw_id6.ui.main_window import MainWindow; print('Application imports: OK')"
    if ($LASTEXITCODE -ne 0) { throw "Application import check failed. See the traceback above." }

    if ($Clean) {
        Remove-Item (Join-Path $PSScriptRoot "build") -Recurse -Force -ErrorAction SilentlyContinue
        Remove-Item (Join-Path $PSScriptRoot "dist") -Recurse -Force -ErrorAction SilentlyContinue
    }

    Write-Host "[4/4] Compile EXE with PyInstaller..."
    & $Python -m PyInstaller --noconfirm --clean (Join-Path $PSScriptRoot "BMW-ID6-MEDIA-CENTER.spec")
    if ($LASTEXITCODE -ne 0) { throw "PyInstaller failed with exit code $LASTEXITCODE." }

    $Exe = Join-Path $PSScriptRoot "dist\BMW-ID6-MEDIA-CENTER.exe"
    if (-not (Test-Path $Exe)) { throw "PyInstaller ended without creating the expected EXE." }
    $SizeMB = [math]::Round((Get-Item $Exe).Length / 1MB, 2)
    $Hash = (Get-FileHash -Algorithm SHA256 $Exe).Hash
    Write-Host ""
    Write-Host "BUILD SUCCESS" -ForegroundColor Green
    Write-Host "EXE: $Exe"
    Write-Host "Size: $SizeMB MB"
    Write-Host "SHA256: $Hash"
    Write-Host "Log: $Log"
} catch {
    $BuildExit = 1
    Write-Host ""
    Write-Host ("BUILD FAILED: " + $_.Exception.Message) -ForegroundColor Red
    Write-Host "Log: $Log"
} finally {
    try { Stop-Transcript | Out-Null } catch {}
    if (-not $NoPause) { Read-Host "Press Enter to close" | Out-Null }
}
exit $BuildExit
