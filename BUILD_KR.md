# Windows EXE 빌드 안내 (v0.1.1)

## 준비물
- Windows 10 또는 Windows 11 64비트
- 인터넷 연결 (최초 빌드 시 Python/패키지 다운로드)

Visual Studio 2022는 소스 편집용으로 사용할 수 있으며 EXE 빌드 필수 조건은 아닙니다.

## 빌드
1. 저장소의 최신 main ZIP을 내려받아 새 폴더에 압축을 풉니다.
2. 프로젝트 폴더에서 `build.bat`를 더블클릭합니다.
3. 완료되면 `dist\BMW-ID6-MEDIA-CENTER.exe`가 생성됩니다.
4. 실패하면 `build-logs` 폴더의 가장 최신 로그를 확인합니다.

빌드 스크립트는 64비트 Python 3.10~3.14를 찾아 사용합니다. 호환 버전이 없으면 프로젝트 내부 `.python-runtime`에 Python 3.12 런타임을 설치합니다. 기존 Python 3.15 등은 변경하거나 삭제하지 않습니다.

## PowerShell로 빌드
프로젝트 폴더에서 실행:
```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -NoExit -File ".\build.ps1" -Clean
```

## 결과물
- 실행 파일: `dist\BMW-ID6-MEDIA-CENTER.exe`
- 빌드 로그: `build-logs\build-YYYYMMDD-HHMMSS.log`

## GitHub Actions
저장소의 **Actions → Windows Build**에서 실행 상태를 확인합니다. 성공한 실행의 Artifacts에서 `BMW-ID6-MEDIA-CENTER-Windows-x64`를 내려받을 수 있습니다.

## Telegram 문의
전화번호: **+82 10 4573 1281**  
앱의 **정보 / 문의** 탭에서 Telegram 버튼을 누르거나 https://t.me/+821045731281 을 사용합니다.

## 안전 범위
이 패키지는 Windows PC용 GUI입니다. ECU 코딩, 플래싱, SSH 잠금 해제, 펌웨어 변경 또는 차량에 쓰기 명령을 전송하지 않습니다.
