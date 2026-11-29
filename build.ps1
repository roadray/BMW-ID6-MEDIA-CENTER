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
try {
    Write-Host "=== BMW ID6 MEDIA CENTER v0.1.1 EXE Build ===" -ForegroundColor Cyan

    # Find a usable Python interpreter. The Python Launcher is optional.
    $PythonCommand = Get-Command py -ErrorAction SilentlyContinue
    $SystemPython = Get-Command python -ErrorAction SilentlyContinue
    if (-not (Test-Path $Python)) {
        if (Test-Path $Venv) { Remove-Item $Venv -Recurse -Force }
        if ($PythonCommand) {
            & $PythonCommand.Source -3.11 -m venv $Venv
            if ($LASTEXITCODE -ne 0) {
                Write-Host "Python 3.11 launcher target unavailable; trying installed python..."
                if (-not $SystemPython) { throw "Python 3.11 x64를 설치하세요. https://www.python.org/downloads/" }
                & $SystemPython.Source -m venv $Venv
            }
        } elseif ($SystemPython) {
            & $SystemPython.Source -m venv $Venv
        } else {
            throw "Python을 찾을 수 없습니다. Python 3.11 x64 설치 후 다시 실행하세요."
        }
        if ($LASTEXITCODE -ne 0 -or -not (Test-Path $Python)) { throw "가상환경 생성 실패. Python 설치 및 PATH를 확인하세요." }
    }

    $Version = & $Python -c "import sys; print('%d.%d' % sys.version_info[:2])"
    if ($LASTEXITCODE -ne 0) { throw "가상환경 Python 실행 실패" }
    Write-Host "사용 Python: $Version"
    $Parts = $Version.Split('.')
    if ([int]$Parts[0] -lt 3 -or ([int]$Parts[0] -eq 3 -and [int]$Parts[1] -lt 10)) {
        throw "Python 3.10 이상이 필요합니다. 권장 버전은 3.11 x64입니다."
    }

    & $Python -m pip install --disable-pip-version-check --upgrade pip
    if ($LASTEXITCODE -ne 0) { throw "pip 업데이트 실패" }
    & $Python -m pip install --disable-pip-version-check -r (Join-Path $PSScriptRoot "requirements-build.txt")
    if ($LASTEXITCODE -ne 0) { throw "빌드 의존성 설치 실패. 인터넷/PyPI 연결을 확인하세요." }

    if ($Clean) {
        Remove-Item (Join-Path $PSScriptRoot "build") -Recurse -Force -ErrorAction SilentlyContinue
        Remove-Item (Join-Path $PSScriptRoot "dist") -Recurse -Force -ErrorAction SilentlyContinue
    }
    & $Python -m PyInstaller --noconfirm --clean (Join-Path $PSScriptRoot "BMW-ID6-MEDIA-CENTER.spec")
    if ($LASTEXITCODE -ne 0) { throw "PyInstaller 컴파일 실패" }

    $Exe = Join-Path $PSScriptRoot "dist\BMW-ID6-MEDIA-CENTER.exe"
    if (-not (Test-Path $Exe)) { throw "빌드 명령은 끝났지만 EXE 파일을 찾을 수 없습니다." }
    $SizeMB = [math]::Round((Get-Item $Exe).Length / 1MB, 2)
    Write-Host "빌드 성공: $Exe ($SizeMB MB)" -ForegroundColor Green
    Write-Host "로그: $Log"
} catch {
    $BuildExit = 1
    Write-Host ("빌드 실패: " + $_.Exception.Message) -ForegroundColor Red
    Write-Host "상세 로그: $Log"
} finally {
    Stop-Transcript | Out-Null
    if (-not $NoPause) { Read-Host "Enter 키를 누르면 종료합니다" | Out-Null }
}
exit $BuildExit
