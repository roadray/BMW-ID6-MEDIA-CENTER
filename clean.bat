@echo off
chcp 65001 >nul
cd /d "%~dp0"
if exist build rmdir /s /q build
if exist dist rmdir /s /q dist
if exist BMW-ID6-MEDIA-CENTER.spec.bak del /q BMW-ID6-MEDIA-CENTER.spec.bak
echo 빌드 임시 파일을 정리했습니다. .venv와 build-logs는 보존했습니다.
pause
