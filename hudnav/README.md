# hudnav: G30용 길 안내

`librghook-g30.so`는 CarPlay의 회전 안내(화살표, 차선, 남은 거리, 길 이름)를 G 시리즈 계기판에 보냅니다. 그림은 순정 내비 때처럼 계기판이 직접 그리며, 차의 HUD 설정에서 내비게이션 표시를 켜면 HUD에도 나옵니다.

- 바탕: [한국 수정판 v2.3](https://github.com/roadray/bmw-evo-id6-carplay-advanced-6wb)의 `rghook.c`, `rgkombi.cpp`, `kombi.h`, `kombitemplate.h`, `rgview.h`. G30 보정은 대구ll오사방 님의 작업입니다.
- 이 저장소에서 바꾼 것: `rgkombi.cpp`에 CarPlay 지도와 번갈아 쓰는 부분을 옮겨 넣었습니다 (`st1ng/src/rgkombi.cpp`와 같은 규칙).
- `kombi_g` 스위치가 있을 때 G30 보정이 켜집니다. `maptool.sh nav-g30`이 켜고 `nav-org`가 원본으로 되돌립니다.
- 빌드: `bash hudnav/build.sh` / 시험: `bash hudnav/tests/run.sh` (가짜 계기판. 실제 차 시험은 아닙니다)

라이선스: PolyForm Noncommercial 1.0.0 (`LICENSE`)
