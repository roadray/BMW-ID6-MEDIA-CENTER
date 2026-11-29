# BMW ID6 MEDIA CENTER

**Version:** 0.1.1  
**Platform:** Windows 10/11 x64  
**UI:** Python + PySide6

BMW G30 / NBT EVO iDrive 6 환경을 위한 Windows PC용 미디어센터 GUI 초기 버전입니다.

## 주요 구성
- 한국어 PySide6 GUI
- 차량 작업 전 준비 체크리스트
- PC 네트워크 정보 표시 및 작업 로그 저장
- PyInstaller 단일 EXE 빌드 구성
- GitHub Actions Windows x64 자동 빌드

## EXE 빌드
1. Windows 10/11 64비트와 Python 3.11 x64를 준비합니다.
2. 저장소 ZIP을 내려받아 압축을 풉니다.
3. `build.bat`를 실행합니다.
4. 결과 파일: `dist\BMW-ID6-MEDIA-CENTER.exe`

PowerShell에서는 `.`build.ps1 -Clean`을 실행할 수 있습니다. 자세한 내용은 [BUILD_KR.md](BUILD_KR.md)를 참고하세요.

## GitHub Actions 빌드
저장소의 **Actions → Windows Build**에서 실행 상태를 확인하고, 성공한 실행의 Artifacts에서 Windows EXE를 받을 수 있습니다.

## 안전 범위
이 버전은 ECU 쓰기, 코딩, 플래싱, SSH 잠금 해제, 펌웨어 변경 또는 차량 네트워크 명령 전송 기능을 제공하지 않습니다. 화면에 표시되는 네트워크 정보는 PC 정보이며 차량 연결 성공을 의미하지 않습니다.

## Visual Studio 2022
Visual Studio 2022는 소스 편집에 사용할 수 있으나 EXE 빌드의 필수 조건은 아닙니다.
