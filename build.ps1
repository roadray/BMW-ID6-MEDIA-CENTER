[CmdletBinding()]
param(
    [switch]$Clean,
    [switch]$NoPause
)
$ErrorActionPreference = "Stop"
Set-Location $PSScriptRoot
$Venv = Join-Path $PSScriptRoot ".venv"
$Python = Join-Path $Venv "Scripts\python.exe"
$LogDir = Join-Path $PSScriptRoot "build-logs"
New-Item -ItemType Directory -Force -Path $LogDir | Out-Null
$Log = Join-Path $LogDir ("build-" + (Get-Date -Format "yyyyMMdd-HHmmss") + ".log")
Start-Transcript -Path $Log -Force | Out-Null
try {
    Write-Host "=== BMW ID6 MEDIA CENTER v0.1.1 EXE Build ===" -ForegroundColor Cyan
    if (-not (Get-Command py -ErrorAction SilentlyContinue)) {
        throw "Python Launcher(py)가 없습니다. Python 3.11 x64를 설치하고 'Add Python to PATH'를 선택하세요."
    }
    if (-not (Test-Path $Python)) {
        py -3.11 -m venv $Venv
        if ($LASTEXITCODE -ne 0) { throw "Python 가상환경 생성 실패" }
    }
    & $Python -m pip install --upgrade pip
    if ($LASTEXITCODE -ne 0) { throw "pip 업데이트 실패" }
    & $Python -m pip install -r (Join-Path $PSScriptRoot "requirements-build.txt")
    if ($LASTEXITCODE -ne 0) { throw "빌드 의존성 설치 실패" }
    if ($Clean) {
        Remove-Item (Join-Path $PSScriptRoot "build") -Recurse -Force -ErrorAction SilentlyContinue
        Remove-Item (Join-Path $PSScriptRoot "dist") -Recurse -Force -ErrorAction SilentlyContinue
    }
    & $Python -m PyInstaller --noconfirm --clean (Join-Path $PSScriptRoot "BMW-ID6-MEDIA-CENTER.spec")
    if ($LASTEXITCODE -ne 0) { throw "PyInstaller 컴파일 실패" }
    $Exe = Join-Path $PSScriptRoot "dist\BMW-ID6-MEDIA-CENTER.exe"
    if (-not (Test-Path $Exe)) { throw "빌드 명령은 끝났지만 EXE 파일을 찾을 수 없습니다." }
    Write-Host "빌드 성공: $Exe" -ForegroundColor Green
    Write-Host "로그: $Log"
}
catch {
    Write-Host ("빌드 실패: " + $_) -ForegroundColor Red
    Write-Host "상세 로그: $Log"
    exit 1
}
finally {
    Stop-Transcript | Out-Null
    if (-not $NoPause) { Read-Host "Enter 키를 누르면 종료합니다" }
}
