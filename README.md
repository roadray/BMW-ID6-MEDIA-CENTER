# BMW ID6 MEDIA CENTER

**Version:** 0.1.1  
**Platform:** Windows 10/11 x64  
**UI:** Python + PySide6

Windows PC용 BMW G30 / NBT EVO / iDrive 6 보조 GUI 프로젝트입니다.

## Features
- Korean PySide6 desktop GUI
- Vehicle preparation checklist and activity log
- External SSH client launcher (does not unlock SSH)
- TCP port reachability check
- Local backup of user-selected files
- GitHub latest-release lookup
- Telegram contact shortcut

## Build
1. Download and extract the latest repository ZIP.
2. Run `build.bat` on Windows 10/11 x64.
3. Output: `dist\BMW-ID6-MEDIA-CENTER.exe`
4. Build logs: `build-logs\`

The build script searches for a compatible 64-bit Python and can install a private Python 3.12 runtime inside the project folder if needed. It does not remove or modify the user's existing Python installation. Internet access is required for the first build.

## Telegram contact
Phone: **+82 10 4573 1281**  
Link: https://t.me/+821045731281

Telegram link availability can depend on the account's privacy settings.

## Safety scope
This release does not perform ECU coding, flashing, SSH unlocking, firmware modification, or vehicle-network write operations. It does not include a Telegram licensing server or YouTube/OTT playback.

## GitHub Actions
Open **Actions → Windows Build** and download the artifact from a successful run.
