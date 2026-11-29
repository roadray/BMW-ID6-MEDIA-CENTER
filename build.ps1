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
            $runtimeDir = Join-Path $PSScriptRoot ".python-runtime"
            $installer = Join-Path $env:TEMP "python-3.12.10-amd64.exe"
            $installerUrl = "https://www.python.org/ftp/python/3.12.10/python-3.12.10-amd64.exe"
            Write-Host "No supported Python 3.10-3.14 x64 found. Preparing private Python 3.12.10..."
            [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
            if (-not (Test-Path $installer) -or (Get-Item $installer).Length -lt 10000000) {
                Invoke-WebRequest -Uri $installerUrl -OutFile $installer -UseBasicParsing
            }
            if (-not (Test-Path $installer) -or (Get-Item $installer).Length -lt 10000000) {
                throw "Python installer download is incomplete. Check internet access, proxy, or antivirus."
            }
            New-Item -ItemType Directory -Force -Path $runtimeDir | Out-Null
            $targetArg = 'TargetDir="' + $runtimeDir + '"'
            $install = Start-Process -FilePath $installer -ArgumentList @(
                "/quiet", "InstallAllUsers=0", $targetArg,
                "Include_pip=1", "Include_launcher=0", "Include_test=0",
                "PrependPath=0", "Shortcuts=0"
            ) -Wait -PassThru
            if ($install.ExitCode -ne 0 -and $install.ExitCode -ne 3010) {
                throw "Private Python installation failed (exit code $($install.ExitCode))."
            }
            $runtimePython = Join-Path $runtimeDir "python.exe"
            if (-not (Test-Path $runtimePython)) { throw "Private Python was not installed at $runtimePython." }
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
