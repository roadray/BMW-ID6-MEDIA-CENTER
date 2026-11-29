# BMW ID6 MEDIA CENTER V0.1.0
Windows 10/11 x64용 Python/PySide6 초기 실행 프로젝트.

## 실행
Python 3.11 이상 설치 후 프로젝트 폴더에서:
```powershell
python -m venv .venv
.venv\Scripts\activate
python -m pip install -r requirements.txt
python main.py
```

## 포함
- PySide6 다크 대시보드 GUI
- 외부 SSH 프로그램 실행
- SSH TCP 포트 도달성 검사
- GitHub 최신 Release 조회
- 로컬 실행 로그
- 사용자가 선택한 파일의 로컬 백업 및 SHA-256 manifest
- 실제 진단 어댑터 연결 전 배터리 값 미표시
- 보수적인 차량 호환성 후보 판정

## 미구현/실차 검증 필요
실차 ECU/IBS 데이터 판독, FA/SVT/CAFD 자동 추출, 코딩/플래싱,
Telegram 운영 서버/라이선스 발급, 자동 업데이트 설치, YouTube/OTT 재생은
포함되지 않습니다. 이 버전은 차량 ECU에 쓰기 작업을 수행하지 않습니다.

GitHub: https://github.com/roadray/BMW-ID6-MEDIA-CENTER
