@echo off
chcp 65001 >nul
cd /d "%~dp0"
where powershell.exe >nul 2>nul
if errorlevel 1 (
  echo Windows PowerShell을 찾을 수 없습니다.
  pause
  exit /b 1
)
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0build.ps1"
if errorlevel 1 (
  echo.
  echo EXE 빌드에 실패했습니다. build-logs 폴더의 로그를 확인하세요.
  pause
  exit /b 1
)
echo.
echo 완료: dist\BMW-ID6-MEDIA-CENTER.exe
pause
