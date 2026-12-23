@echo off
rem Read-only check before installing: can the map be installed on this head unit?
setlocal
chcp 65001 >nul
cd /d "%~dp0"
set "D="
if defined WSL_DISTRO (set "D=-d %WSL_DISTRO%") else (wsl.exe -d CarPlay -u root -- true >nul 2>&1 && set "D=-d CarPlay")
wsl.exe %D% -u root -- true >nul 2>&1 || goto nowsl
wsl.exe %D% -u root --cd "%~dp0." -- sh ./check.sh
echo.
pause
exit /b

:nowsl
echo WSL with Ubuntu is needed. Run in an administrator PowerShell:  wsl --install -d Ubuntu
pause
exit /b 1
