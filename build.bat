@echo off
chcp 65001 >nul
cd /d "%~dp0"
where py >nul 2>nul || (echo Python 3.11 이상이 필요합니다.& pause & exit /b 1)
if not exist .venv py -3 -m venv .venv
call .venv\Scripts\activate.bat
python -m pip install --upgrade pip
pip install -r requirements-build.txt
if errorlevel 1 goto error
pyinstaller --noconfirm --clean --onefile --windowed --name BMW-ID6-MEDIA-CENTER app\main.py
if errorlevel 1 goto error
echo 빌드 완료: dist\BMW-ID6-MEDIA-CENTER.exe
pause
exit /b 0
:error
echo 빌드 실패. 위 오류를 확인하세요.
pause
exit /b 1
