# BMW ID6 MEDIA CENTER v0.1.1

Windows 10/11 x64용 BMW G30 / NBT EVO / iDrive 6 PC 보조 GUI 프로젝트입니다.

## 실행 및 빌드
1. GitHub 저장소의 최신 main ZIP을 내려받아 압축을 풉니다.
2. 폴더 안의 `build.bat`를 실행합니다.
3. 빌드가 끝나면 `dist\BMW-ID6-MEDIA-CENTER.exe`가 생성됩니다.
4. 로그는 `build-logs` 폴더에서 확인할 수 있습니다.

빌드 스크립트는 호환 가능한 64비트 Python을 탐색하고, 없으면 프로젝트 전용 Python 3.12 런타임을 준비합니다. 기존 Python 설치는 삭제하거나 변경하지 않습니다. 최초 실행에는 인터넷 연결이 필요합니다.

## 포함 기능
- 한국어 PySide6 GUI 및 대시보드
- 차량 작업 전 준비 체크리스트
- 외부 SSH 클라이언트 선택/실행 (SSH 잠금 해제 기능은 아님)
- TCP 포트 도달성 검사 (SSH 인증 검사가 아님)
- 사용자가 선택한 파일의 로컬 백업
- 배터리 상태 표시 영역 (진단 어댑터 연결 전 실제 값 미표시)
- GitHub 최신 Release 조회
- 작업 로그

## 안전 및 미구현 항목
이 버전은 ECU 코딩/플래싱, FA/SVT/CAFD 자동 추출, SSH 잠금 해제, 펌웨어 변경, 차량 네트워크 명령 전송, Telegram 운영 서버/라이선스 발급, YouTube/OTT 재생을 제공하지 않습니다. 차량 ECU에 쓰기 작업을 수행하지 않습니다.

## GitHub
https://github.com/roadray/BMW-ID6-MEDIA-CENTER
