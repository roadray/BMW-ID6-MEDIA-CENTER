[CmdletBinding()]
param(
    [switch]$Clean,
    [switch]$NoPause
)

$ErrorActionPreference = "Stop"
Set-Location -LiteralPath $PSScriptRoot
$env:PYTHONUTF8 = "1"
$Venv = Join-Path $PSScriptRoot ".venv"
$Python = Join-Path $Venv "Scripts\python.exe"
$LogDir = Join-Path $PSScriptRoot "build-logs"
New-Item -ItemType Directory -Force -Path $LogDir | Out-Null
$Log = Join-Path $LogDir ("build-" + (Get-Date -Format "yyyyMMdd-HHmmss") + ".log")
Start-Transcript -Path $Log -Force | Out-Null
$BuildExit = 0

function Test-PythonCandidate {
    param([string]$Command, [string[]]$PrefixArgs)
    try {
        $output = & $Command @PrefixArgs -c "import sys,struct; print('%d.%d|%d' % (sys.version_info[0],sys.version_info[1],struct.calcsize('P')*8))" 2>$null
        if ($LASTEXITCODE -ne 0 -or -not $output) { return $false }
        $parts = "$output".Trim().Split('|')
        if ($parts.Count -ne 2) { return $false }
        $version = [version]$parts[0]
        return ($version.Major -eq 3 -and $version.Minor -ge 10 -and $version.Minor -le 14 -and $parts[1] -eq "64")
    } catch { return $false }
}

try {
    Write-Host "=== BMW ID6 MEDIA CENTER v0.1.1 Windows EXE build ===" -ForegroundColor Cyan
    Write-Host "Checking installed Python interpreters..."

    if ((Test-Path $Python) -and -not (Test-PythonCandidate -Command $Python -PrefixArgs @())) {
        Write-Host "Existing virtual environment uses an unsupported Python version; recreating it."
        Remove-Item $Venv -Recurse -Force
    }

    if (-not (Test-Path $Python)) {
        if (Test-Path $Venv) { Remove-Item $Venv -Recurse -Force }

        $selected = $false
        $pyLauncher = Get-Command py -ErrorAction SilentlyContinue
        if ($pyLauncher) {
            foreach ($minor in @(14,13,12,11,10)) {
                if (Test-PythonCandidate -Command $pyLauncher.Source -PrefixArgs @("-3.$minor")) {
                    Write-Host "Using Python 3.$minor from Python Launcher."
                    & $pyLauncher.Source "-3.$minor" -m venv $Venv
                    if ($LASTEXITCODE -eq 0) { $selected = $true; break }
                }
            }
        }

        if (-not $selected) {
            $systemPython = Get-Command python -ErrorAction SilentlyContinue
            if ($systemPython -and (Test-PythonCandidate -Command $systemPython.Source -PrefixArgs @())) {
                Write-Host "Using the compatible Python found on PATH."
                & $systemPython.Source -m venv $Venv
                if ($LASTEXITCODE -eq 0) { $selected = $true }
            }
        }

        # Python 3.15 and other unsupported versions are skipped. Install a
        # private Python 3.12 runtime so the user's existing Python is untouched.
        if (-not $selected) {
            $runtimeDir = Join-Path $PSScriptRoot ".python-runtime"
            $installer = Join-Path $env:TEMP "python-3.12.10-amd64.exe"
            $installerUrl = "https://www.python.org/ftp/python/3.12.10/python-3.12.10-amd64.exe"
            Write-Host "No compatible 64-bit Python 3.10-3.14 was found."
            Write-Host "Downloading private Python 3.12.10 runtime (existing Python will not be changed)..."
            [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
            Invoke-WebRequest -Uri $installerUrl -OutFile $installer -UseBasicParsing
            if (-not (Test-Path $installer) -or (Get-Item $installer).Length -lt 10000000) {
                throw "Python runtime download failed or the installer is incomplete."
            }
            New-Item -ItemType Directory -Force -Path $runtimeDir | Out-Null
            $install = Start-Process -FilePath $installer -ArgumentList @(
                "/quiet", "InstallAllUsers=0", "TargetDir=$runtimeDir",
                "Include_pip=1", "Include_launcher=0", "Include_test=0",
                "PrependPath=0", "Shortcuts=0"
            ) -Wait -PassThru
            if ($install.ExitCode -ne 0 -and $install.ExitCode -ne 3010) {
                throw "Private Python installation failed with exit code $($install.ExitCode)."
            }
            $runtimePython = Join-Path $runtimeDir "python.exe"
            if (-not (Test-Path $runtimePython)) { throw "Private Python runtime was not found after installation." }
            & $runtimePython -m venv $Venv
            if ($LASTEXITCODE -ne 0) { throw "Could not create the build virtual environment using private Python." }
        }

        if (-not (Test-Path $Python)) { throw "Virtual environment creation failed. Check the Python installation and permissions." }
    }

    $Version = & $Python -c "import sys,struct; print('%d.%d %d-bit' % (sys.version_info[0],sys.version_info[1],struct.calcsize('P')*8))"
    if ($LASTEXITCODE -ne 0) { throw "The virtual environment Python could not be started." }
    Write-Host "Build interpreter: $Version"

    & $Python -m pip install --disable-pip-version-check --upgrade pip
    if ($LASTEXITCODE -ne 0) { throw "pip upgrade failed. Check internet access." }

    & $Python -m pip install --disable-pip-version-check -r (Join-Path $PSScriptRoot "requirements-build.txt")
    if ($LASTEXITCODE -ne 0) { throw "Build dependency installation failed. Check internet/PyPI access." }

    if ($Clean) {
        Remove-Item (Join-Path $PSScriptRoot "build") -Recurse -Force -ErrorAction SilentlyContinue
        Remove-Item (Join-Path $PSScriptRoot "dist") -Recurse -Force -ErrorAction SilentlyContinue
    }

    & $Python -m PyInstaller --noconfirm --clean (Join-Path $PSScriptRoot "BMW-ID6-MEDIA-CENTER.spec")
    if ($LASTEXITCODE -ne 0) { throw "PyInstaller compilation failed." }

    $Exe = Join-Path $PSScriptRoot "dist\BMW-ID6-MEDIA-CENTER.exe"
    if (-not (Test-Path $Exe)) { throw "Build command finished but the EXE file was not found." }
    $SizeMB = [math]::Round((Get-Item $Exe).Length / 1MB, 2)
    Write-Host "BUILD SUCCESS: $Exe ($SizeMB MB)" -ForegroundColor Green
    Write-Host "Log: $Log"
} catch {
    $BuildExit = 1
    Write-Host ("BUILD FAILED: " + $_.Exception.Message) -ForegroundColor Red
    Write-Host "Detailed log: $Log"
} finally {
    Stop-Transcript | Out-Null
    if (-not $NoPause) { Read-Host "Press Enter to close this window" | Out-Null }
}
exit $BuildExit
