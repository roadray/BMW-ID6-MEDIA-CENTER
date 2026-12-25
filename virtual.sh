#!/bin/sh
# virtual.sh - 가상 테스트: 실제 설치 스크립트를 이 PC 안의 가상 차량(폴더)에 돌린다. 실제 차에는 접속하지 않는다.
# 사용: virtual.sh <ok|untried|old> <map|nomap> <state | reset | gui.sh의 작업 ...>
#   ok = 시험된 버전, untried = 실차 기록이 없는 버전, old = 지원하지 않는 버전 / map|nomap = 가상 아이폰이 지도를 보내는지
# 스크립트는 따로 복사해서 쓴다: 실제 차의 기록(logs)과 보관 파일(carfiles)에는 손대지 않는다. ssh 명령은 막아 둔다.
# 화살표 설치 프로그램(st1ng)만 대역을 쓴다: 같은 파일을 같은 자리에 넣고 뺀다. 화면은 창 프로그램이 마지막 줄(VSTATE)로 그린다.
cd "$(dirname "$0")" || exit 1
SRC=$(pwd)
car=${1:-} phone=${2:-}
case "$car" in ok|untried|old) ;; *) echo "unknown car"; exit 1 ;; esac
case "$phone" in map|nomap) ;; *) echo "unknown phone"; exit 1 ;; esac
[ $# -ge 3 ] || exit 1
shift 2
V=${VIRTUAL_DIR:-/var/lib/bmw-id6-virtual}
W=$V/work U=$V/unit
UD=$U/fs/sda1/mapproject PL=$U/var/opt/hmi/data/rw/Plugins/CarPlayMenu CM=$U/var/opt/hmi/data/rw/carplaymenu
LIB=$U/opt/conn/lib/carplay/devctrl/libconn_carplay.so CONN=$U/fs/sda0/opt/conn/bin/Connectivity
sha() { sha256sum < "$1" | cut -d' ' -f1; }

make_work() {
    rm -rf "$W"; mkdir -p "$W/st1ng" "$W/build" "$W/shim" "$W/hudnav" || return 1
    cp ./*.sh VERSION "$W/" && cp -r tools car st1ng-switch "$W/" && cp -r build/out "$W/build/" \
        && cp hudnav/librghook-g30.so "$W/hudnav/" && cp -r st1ng/plugin "$W/st1ng/" || return 1
    for f in mapsvc.sh maptest-unit.sh boot.sh; do sed -i "s|^D=/fs/sda1/mapproject|D=$UD|" "$W/car/$f"; done
    sed -i 's/^  live) .*/  live) echo "LIVE_CHECK ok rpm=780 kph=0 (virtual)" ;;/' "$W/car/mapsvc.sh"  # no engine here
    for f in ssh scp sftp ssh-keyscan; do printf '#!/bin/sh\necho x >> "%s/ssh-called"\nexit 1\n' "$V" > "$W/shim/$f"; done
    chmod 755 "$W"/shim/*
    cat > "$W/st1ng/carplay-advanced.sh" <<'STAND_IN'
# 가상 테스트용 대역: 화살표 프로그램의 파일과 시작 줄을 가상 차량에 넣고 뺀다
R=$MAPTOOL_TEST_ROOT; [ -n "$R" ] || exit 1
P=$R/var/opt/hmi/data/rw/Plugins/CarPlayMenu; S=$R/bin/start_screen.sh
case "$1" in
    install)
        mkdir -p "$P" "$R/var/opt/hmi/data/rw/carplaymenu"; cp plugin/* "$P/"
        cp plugin/libCarPlayMenu-hud.so "$P/libCarPlayMenu.so"; cp plugin/CarPlayMenu-hud.xml "$P/CarPlayMenu.xml"; cp plugin/librghook-kombi.so "$P/librghook.so"
        grep -q 'CarPlayMenu boot hook' "$S" || sed -i '1a [ -f /virtual ] \&\& ksh /virtual   # CarPlayMenu boot hook (virtual)' "$S"
        echo "  (가상) 화살표 프로그램을 넣었습니다." ;;
    uninstall)
        rm -rf "$P" "$R/var/opt/hmi/data/rw/carplaymenu"; sed -i '/CarPlayMenu boot hook/d' "$S"
        echo "  (가상) 화살표 프로그램을 뺐습니다."; sh "$R/restart.sh" ;;
esac
STAND_IN
}
make_unit() {
    rm -rf "$U" "$W/carfiles"; mkdir -p "$(dirname "$LIB")" "$(dirname "$CONN")" "$U/bin" "$U/opt/conn/bin/carplay" "$U/fs/sda0/info" "$U/fs/sda1" \
        "$U/opt/hmi/ID5/data/ro" "$U/dev/shmem" "$U/var/opt/hmi/data/rw/Plugins" || return 1
    case "$car" in ok) v=ID5_2307 n=Y23236I ;; untried) v=ID5_2403 n=Y24073J ;; old) v=ID5_1903 n=Q18491I ;; esac
    echo "virtual library $([ "$car" = old ] && echo other)" > "$LIB"
    { printf '\177ELF\001\001\001\000\000\000\000\000\000\000\000\000\002\000\050\000'; echo "$car"; head -c 2000000 /dev/zero; } > "$CONN"
    echo "$v (VIRTUAL)" > "$U/opt/hmi/ID5/data/ro/version.txt"; : > "$U/fs/sda0/info/NBTevo_$n.txt"
    printf '#!/bin/ksh\necho virtual start screen\nexit 0\n' > "$U/bin/start_screen.sh"; cp "$U/bin/start_screen.sh" "$V/start_screen.first"
    # 가상 재시작: 시작 줄과 enable이 있을 때만 지도 프로그램이 연결된다 (차의 boot.sh와 같은 조건)
    cat > "$U/restart.sh" <<EOR
rm -f "$U/opt/conn/bin/Connectivity"
grep -q 'MapProject boot hook' "$U/bin/start_screen.sh" && [ -f "$UD/enable" ] && ln -s "$UD/Connectivity.sh" "$U/opt/conn/bin/Connectivity"
echo "  (가상) 헤드유닛을 다시 시작했습니다."
EOR
    echo "$car" > "$V/car"
}
phone_log() {  # 가상 아이폰의 기록 (지도 앱 진단이 읽는다)
    L=$U/dev/shmem/cpmap.log
    [ -L "$U/opt/conn/bin/Connectivity" ] || { rm -f "$L"; return; }
    {
        if [ -f "$CM/cluster_map" ]; then echo "cpmap: map row is ON (map)"; else echo "cpmap: map row is OFF (arrows)"; fi
        echo "cpmap: stream 111 connected after 900 ms"
        if [ "$phone" = map ]; then echo "cpmap: suggestUI for the cluster (maps:/car/instrumentcluster/map) at 1 ms: acknowledged, showUI follows"
        else echo "cpmap: suggestUI with no URLs at 5 ms: the iPhone withdrew the cluster map (arrows take over)"; fi
    } > "$L"
}
has() { [ -e "$1" ] && echo 1 || echo 0; }
state() {
    f=$(cat "$UD/mframe" 2>/dev/null) || f=
    h=$(cat "$UD/mhud" 2>/dev/null) || h=
    echo "VSTATE arrows=$(has "$PL/librghook.so") running=$(has "$U/opt/conn/bin/Connectivity") map=$(has "$CM/cluster_map") turns=$(has "$CM/cluster_turns") guide=$(has "$CM/hud_guidance") nav=$([ -e "$CM/kombi_g" ] && echo g30 || echo org) hud=${h:-map} frame=${f:-off}"
}

stamp=$(cat ./*.sh VERSION car/* build/out/* hudnav/*.so st1ng/plugin/* | sha256sum)
if [ "$(cat "$V/stamp" 2>/dev/null)" != "$stamp" ]; then
    mkdir -p "$V" && make_work && rm -rf "$U" && echo "$stamp" > "$V/stamp" || { echo "결과: 가상 차량을 만들지 못했습니다."; exit 1; }
fi
if [ "$1" = reset ] || [ ! -f "$U/restart.sh" ] || [ "$(cat "$V/car" 2>/dev/null)" != "$car" ]; then
    make_unit || { echo "결과: 가상 차량을 만들지 못했습니다."; exit 1; }
fi
rm -f "$V/ssh-called"
case "$1" in
    state) state; echo "결과: 가상 차량이 준비됐습니다. 2번 검사부터 눌러 보세요."; exit 0 ;;
    reset) state; echo "결과: 아무것도 설치하지 않은 새 가상 차량입니다. 2번 검사부터 눌러 보세요."; exit 0 ;;
esac
phone_log
export MAPTOOL_TEST_ROOT="$U" HU_HOST=virtual INSTALL_WAIT=0 INSTALL_SETTLE=0 RESTORE_WAIT=0 RESTORE_POLL=1 PATH="$W/shim:$PATH"
MAPTOOL_TEST_LIBCONN_SHA=$(echo "virtual library " | sha256sum | cut -c1-16); export MAPTOOL_TEST_LIBCONN_SHA
unset MAPTOOL_TEST_CONN_SHA; [ "$car" = ok ] && { MAPTOOL_TEST_CONN_SHA=$(sha "$CONN"); export MAPTOOL_TEST_CONN_SHA; }
echo "[가상 테스트] 실제 차에는 접속하지 않습니다."
(cd "$W" && sh ./gui.sh "$@"); rc=$?
[ ! -e "$V/ssh-called" ] || { echo "결과: 가상 테스트가 접속을 시도해 막았습니다. 화면을 찍어 알려 주세요."; rc=1; }
state
exit $rc
