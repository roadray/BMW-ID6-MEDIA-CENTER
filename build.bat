@echo off
setlocal
chcp 65001 >nul
title BMW ID6 MEDIA CENTER - Build v0.1.1
cd /d "%~dp0"
echo ==================================================
echo  BMW ID6 MEDIA CENTER v0.1.1 - Windows EXE Build
echo  Folder: %CD%
echo ==================================================
where powershell.exe >nul 2>nul
if errorlevel 1 (
  echo [ERROR] Windows PowerShell was not found.
  pause
  exit /b 1
)
if not exist "%~dp0build.ps1" (
  echo [ERROR] build.ps1 is missing. Extract the complete ZIP first.
  pause
  exit /b 1
)
powershell.exe -NoLogo -NoProfile -ExecutionPolicy Bypass -File "%~dp0build.ps1" -Clean -NoPause
set "BUILD_EXIT=%ERRORLEVEL%"
if not "%BUILD_EXIT%"=="0" (
  echo.
  echo [FAILED] Build failed. Open the newest log in build-logs.
  echo Exit code: %BUILD_EXIT%
  pause
  exit /b %BUILD_EXIT%
)
echo.
echo ==================================================
echo  BUILD SUCCESS
echo  Output: %CD%\dist\BMW-ID6-MEDIA-CENTER.exe
echo ==================================================
pause
endlocal
exit /b 0
