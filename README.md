# BMW ID6 MEDIA CENTER

**Version:** 0.1.1  
**Platform:** Windows 10/11 x64  
**UI:** Python + PySide6

BMW G30 / NBT EVO iDrive 6 환경을 위한 PC 측 미디어센터·진단 보조 GUI의 초기 공개 버전입니다.

## 포함 기능
- 차량/헤드유닛 기본 정보 메모
- 연결 전 준비 상태 체크리스트
- PC 네트워크 어댑터 및 IP 정보 표시
- 작업 로그 보기 및 저장
- 한국어 UI
- PyInstaller EXE 빌드 스크립트와 GitHub Actions

## 안전 범위
이 버전은 차량 ECU에 쓰기 작업을 수행하지 않습니다. 코딩, 플래싱, SSH 잠금 해제, 펌웨어 변경, 차량 네트워크 명령 전송 기능은 포함하지 않습니다. 표시되는 PC 네트워크 정보는 차량 연결이나 ECU 통신 성공을 의미하지 않습니다.

## 실행
1. Windows 10/11 64비트에서 Python 3.11 이상 설치
2. `run_from_source.bat` 실행
3. 또는 `build.bat` 실행 후 `dist\BMW-ID6-MEDIA-CENTER.exe` 실행

## Visual Studio 2022
폴더를 Visual Studio 2022에서 열어 Python 프로젝트로 편집할 수 있습니다. 필수 IDE는 아니며 명령줄 빌드는 Python 가상환경을 사용합니다.

## 버전
0.1.1 — 초기 실행 가능한 GUI 골격, 빌드 스크립트, Windows CI 구성.
