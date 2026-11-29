$ErrorActionPreference = "Stop"
python -m pip install --upgrade pip
python -m pip install -r requirements.txt pyinstaller
python -m PyInstaller --noconfirm --clean --windowed --name BMW-ID6-MEDIA-CENTER main.py
Write-Host "Build complete: dist\BMW-ID6-MEDIA-CENTER"
