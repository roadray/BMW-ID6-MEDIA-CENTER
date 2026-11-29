@echo off
chcp 65001 >nul
cd /d "%~dp0"
where py >nul 2>nul || (echo Python 3.11 이상이 필요합니다.& pause & exit /b 1)
if not exist .venv py -3 -m venv .venv
call .venv\Scripts\activate.bat
python -m pip install --upgrade pip
pip install -r requirements.txt
if errorlevel 1 goto error
python app\main.py
if errorlevel 1 goto error
exit /b 0
:error
echo 실행 오류가 발생했습니다.
pause
exit /b 1
