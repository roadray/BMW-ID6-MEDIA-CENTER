# BMW ID6 MEDIA CENTER

iDrive 6(NBT Evo) G 시리즈 BMW에서 아이폰 CarPlay의 **길 안내 화살표와 지도**를 디지털 계기판과 HUD에 띄우는 프로그램입니다.

[Klepic95/id6-g-series-hud-arrow-and-maps](https://github.com/Klepic95/id6-g-series-hud-arrow-and-maps)를 바탕으로 한 **비공식 개인 수정판**입니다. BMW, Apple과 관계가 없습니다. 원본 설명은 [README_EN.md](README_EN.md)에 있습니다.

> **이 수정판은 아직 실제 차에서 시험하지 않았습니다.** PC의 가짜 헤드유닛에서 설치 과정만 시험했습니다. 사용에 따른 책임은 사용자에게 있습니다.

## 원본과 다른 점
- **검사를 먼저 합니다.** 지도를 설치할 수 없는 차에서는 아무것도 쓰지 않고 멈춥니다. 원본은 화살표를 먼저 설치한 뒤 검사합니다.
- **`Connectivity` 파일이 달라도 설치할 수 있습니다.** 핵심 파일 `libconn_carplay.so`가 분석된 것과 같고 `Connectivity`가 온전한 프로그램일 때만입니다.
- **한글 시작 메뉴** `start.cmd`를 추가했습니다.
- **설치 전 검사 도구** `check.cmd`를 추가했습니다. 차에서 소프트웨어 버전을 읽어 와 설치할 수 있는지 한글로 알려 줍니다. 차에는 쓰지 않습니다.

기본으로 쓰는 지도 기능(`libcpmap.so`, `libmapplayer.so`)은 원본 파일 그대로입니다. 테두리를 켤 때만 새로 빌드한 `libmapplayer-m.so`를 씁니다.

## 화면 시안
> PC에서 그린 **예시 그림**이며 실제 차를 찍은 사진이 아닙니다. 속도계와 RPM은 순정 화면이 그대로 나오고, 지도 모양과 색은 지도 앱이 정합니다. 지도 칸의 위치와 크기도 차마다 다를 수 있습니다.

**계기판 지도와 테두리** (한 번에 계기판이나 HUD 중 한 곳에만 지도가 나옵니다)

| M 삼색 | ID8 구리색 | Toro 주황 |
|---|---|---|
| ![M 삼색 시안](docs/mockups/cluster-m.png) | ![ID8 구리색 시안](docs/mockups/cluster-id8.png) | ![Toro 주황 시안](docs/mockups/cluster-toro.png) |

**HUD** (순정 HUD가 있는 차)

| 지도 (낮) | 지도 (밤) | 앱이 지도를 안 보낼 때 |
|---|---|---|
| ![HUD 지도 낮 시안](docs/mockups/hud-map-day.png) | ![HUD 지도 밤 시안](docs/mockups/hud-map-night.png) | ![HUD 화살표 시안](docs/mockups/hud-arrow-day.png) |

ZIP을 받은 뒤 `docs/mockups/cluster-frames.html`과 `docs/mockups/hud-map.html`을 더블클릭하면 버튼으로 바꿔 가며 볼 수 있습니다.

## 지원 버전
| 헤드유닛 버전 | 지도 | 근거 |
|---|---|---|
| ID5_2307 | 설치 가능 | 원작자가 2018년식 G30에서 시험 |
| ID5_2403 | 설치 가능할 것으로 예상 | 핵심 파일이 같다는 신고 1건. 실차 시험 전 |
| ID5_1703, 1803, 1903, 2103 | 지원 안 함 | 핵심 파일이 다름. 분석 필요 |
| 그 밖의 버전 | 모름 | `check.cmd`로 확인 |

지도는 앱이 계기판용 지도를 보내 줄 때만 나옵니다. 원작자는 애플 지도와 구글 지도로 시험했습니다. 티맵, 네이버지도, 카카오내비의 지도는 확인되지 않았습니다.

## 준비물
- SSH가 열린 헤드유닛과 root 비밀번호 (이 프로그램은 SSH를 열어 주지 않습니다)
- BMW ENET 케이블과 Windows 10/11 노트북
- WSL(Ubuntu). 없으면 `install.cmd`가 설치를 안내합니다

## 설치 프로그램 (EXE)
**[BMW-ID6-MEDIA-CENTER.exe 내려받기](https://github.com/roadray/BMW-ID6-MEDIA-CENTER/raw/main/dist/BMW-ID6-MEDIA-CENTER.exe)** (Windows 10/11)

![설치 프로그램 화면. 가짜 헤드유닛으로 시험한 모습](docs/mockups/installer.png)

1. 집에서 인터넷에 연결하고 **노트북 준비**를 누릅니다. WSL(Ubuntu)이 없으면 설치를 안내합니다.
2. 차에서 비밀번호를 입력하고 **차량 버전 검사**를 누릅니다. 차에는 쓰지 않습니다.
3. 검사를 통과한 차에서만 **설치** 버튼이 켜집니다.
4. 설치한 뒤 **지도 앱 진단**과 **테두리**를 쓸 수 있습니다. **제거하고 원래대로**를 누르면 되돌립니다.

- 코드 서명이 없는 개인 프로그램이라 Windows가 "알 수 없는 게시자" 경고를 띄울 수 있습니다.
- 비밀번호는 저장하지 않습니다. 로그와 백업은 `%LOCALAPPDATA%\BMW-ID6-MEDIA-CENTER`에 보관합니다.
- 직접 만들려면 PowerShell에서 `build\build-exe.ps1`을 실행합니다. Windows에 있는 컴파일러만 씁니다.

## 사용 순서 (EXE 없이)
**`start.cmd`를 더블클릭**하면 한글 메뉴가 나옵니다.

1. **검사만 하기**: 차의 버전을 읽어 설치할 수 있는지 알려 주고 `logs/check-result.txt`에 저장합니다. 차에는 쓰지 않습니다.
2. **검사한 뒤 설치하기**: 설치할 수 있는 차에서만 진행합니다. `YES`를 입력해야 설치하며, 바꾸는 파일은 먼저 백업합니다.
3. **제거하고 원래대로 되돌리기**
4. **지도 앱 진단**: 설치한 뒤 티맵, 네이버지도, 카카오내비 등이 계기판용 지도를 보내는지 앱마다 확인하고 `logs/map-apps.txt`에 저장합니다. 차에는 쓰지 않습니다.
5. **지도 테두리 고르기**: 계기판 지도 양옆의 빈 띠에 **M 삼색, ID8 구리색, Toro 주황** 중 하나를 넣습니다. 기본은 꺼짐이고 HUD에는 나오지 않습니다. 켰을 때 문제가 생기면 원본 표시 방식으로 자동으로 돌아갑니다. ([PC에서 그린 시험 그림](docs/images/frames-test.png))

- 집에서 인터넷에 연결하고 1번을 한 번 실행해 두세요. 필요한 도구가 노트북(WSL)에 설치됩니다. 이때 "헤드유닛을 찾지 못했습니다"는 정상입니다.
- 차에서는 주차하고 시동을 켠 뒤 기어를 P에 두고 실행합니다.
- 설치 후 iDrive의 **CarPlay Advanced Settings**에서 화살표와 지도를 켜고 끕니다.
- `check.cmd`, `install.cmd`, `uninstall.cmd`는 각 기능을 따로 실행할 때 씁니다.

CarPlay가 정상으로 시작하지 못한 부팅이 3번 이어지면 지도 기능은 스스로 꺼집니다.

## 주의
- 비밀번호, `logs/`, `carfiles/`를 인터넷에 올리지 마세요. 차에서 복사한 파일은 BMW의 저작물입니다.
- 화면 설정은 주차 중에만 하세요.

## 라이선스
[PolyForm Noncommercial 1.0.0](LICENSE). **개인용·비상업용으로만** 쓸 수 있습니다. 출처와 필수 고지는 [NOTICE](NOTICE)에 있습니다.
