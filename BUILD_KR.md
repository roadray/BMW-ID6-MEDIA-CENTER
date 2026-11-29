# Windows EXE 빌드 안내 (v0.1.1)

## 준비물
- Windows 10 또는 Windows 11 64비트
- Python 3.11 x64
- 인터넷 연결(최초 의존성 설치 시)

Visual Studio 2022는 소스 편집용으로 사용할 수 있지만 EXE 빌드에 필수는 아닙니다.

## 가장 쉬운 방법
1. 저장소 ZIP을 내려받아 압축을 풉니다.
2. Python 3.11 x64를 설치합니다. 설치 화면에서 **Add Python to PATH**를 선택합니다.
3. 압축 해제 폴더에서 `build.bat`를 더블클릭합니다.
4. 완료되면 `dist\BMW-ID6-MEDIA-CENTER.exe`가 생성됩니다.

## PowerShell로 빌드
PowerShell을 열고 프로젝트 폴더에서 다음 명령을 실행합니다.

```powershell
Set-ExecutionPolicy -Scope Process Bypass
.\build.ps1 -Clean
```

## 소스 실행
`run_from_source.bat`를 실행하면 가상환경을 만들고 런타임 패키지를 설치한 뒤 GUI를 실행합니다.

## 빌드 문제 확인
- 빌드 로그는 `build-logs` 폴더에 저장됩니다.
- Python이 인식되지 않으면 Python 3.11 x64를 재설치하고 PATH 옵션을 확인합니다.
- 회사/기관 네트워크에서 PyPI 접속이 차단되면 패키지 설치가 실패할 수 있습니다.
- EXE 실행 시 Windows SmartScreen 경고가 나타날 수 있습니다. 배포 전 코드 서명은 별도 작업입니다.

## GitHub Actions
저장소의 **Actions → Windows Build**에서 실행 상태를 확인합니다. 성공한 실행의 Artifacts에서 `BMW-ID6-MEDIA-CENTER-Windows-x64`를 내려받을 수 있습니다.

## 주의
이 빌드 패키지는 Windows PC용 GUI만 생성합니다. BMW 차량 ECU 코딩, 플래싱, SSH 변경 또는 차량에 명령을 전송하는 기능을 생성하지 않습니다.
