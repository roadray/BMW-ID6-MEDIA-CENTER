#!/bin/sh
# gui.sh - 창 프로그램(BMW-ID6-MEDIA-CENTER.exe)이 WSL에서 실행하는 다리 역할. 첫 줄 입력이 비밀번호다 (명령줄과 파일에는 남기지 않는다).
# 사용: gui.sh prep | check | fetch | install | remove | verify | diagnose | frame <디자인 이름|off> | show <map|both|turns|g30|org|hud7|hud8|hudbar|hudmap>
# 끝값: 0 성공, 1 실패/지원 안 함, 2 헤드유닛에 접속하지 못함
cd "$(dirname "$0")" || exit 1
action=${1:-}
IFS= read -r HU_PASSWORD || HU_PASSWORD=
. tools/prereqs.sh < /dev/null
if [ "$action" = prep ]; then echo "결과: 노트북 준비가 끝났습니다."; exit 0; fi
if [ -z "${MAPTOOL_TEST_ROOT:-}" ]; then
    echo "헤드유닛을 찾는 중입니다..."
    HU_HOST=$(sh tools/find_host.sh 2>/dev/null < /dev/null) || HU_HOST=
    [ -n "$HU_HOST" ] || { echo "결과: 헤드유닛을 찾지 못했습니다. 시동, ENET 케이블, iDrive 화면을 확인하세요. SSH가 닫혀 있어도 이렇게 나옵니다."; exit 2; }
    [ -n "$HU_PASSWORD" ] || { echo "결과: 헤드유닛 비밀번호를 입력하세요."; exit 2; }
    export HU_HOST
else HU_PASSWORD=${HU_PASSWORD:-virtual}   # no car: nothing to log in to
fi
export HU_PASSWORD
case "$action" in
    check) sh check.sh < /dev/null ;;
    fetch) sh maptool.sh fetch-check < /dev/null && echo "결과: 분석용 파일을 carfiles 폴더에 복사했습니다. BMW 파일이므로 인터넷에 올리지 마세요." ;;
    install)
        sh check.sh < /dev/null; rc=$?
        [ $rc = 0 ] || { echo "설치하지 않았습니다. 차는 그대로입니다."; exit $rc; }
        if sh install.sh < /dev/null; then echo "결과: 설치 과정이 끝났습니다. iPhone을 연결하고 지도가 나오는지 확인하세요."
        else echo "결과: 설치가 끝까지 되지 않았습니다. 로그를 보관하고, 되돌리려면 [원래대로 복구]를 누르세요."; exit 1; fi ;;
    remove)
        if sh uninstall.sh --yes < /dev/null; then echo "결과: 원래대로 복구했습니다. 설치한 내용이 남아 있지 않은 것을 확인했습니다."
        else echo "결과: 복구가 끝까지 되지 않았습니다. 헤드유닛이 켜진 뒤 [원래대로 복구]를 한 번 더 누르세요."; exit 1; fi ;;
    verify)
        o=$(sh maptool.sh restore-check 2>&1 < /dev/null); echo "$o"
        case "$o" in
            *RESTORE_CLEAN*) echo "결과: 원래 상태입니다. 설치한 내용이 남아 있지 않습니다." ;;
            *RESTORE_LEFT*) echo "결과: 설치한 내용이 남아 있습니다. 되돌리려면 [원래대로 복구]를 누르세요."; exit 1 ;;
            *) echo "결과: 접속하지 못했습니다. 비밀번호와 연결을 확인하세요."; exit 2 ;;
        esac ;;
    diagnose) DIAGNOSE_APPEND=1 sh diagnose.sh ;;
    frame)
        case "${2:-}" in m|msport|toro|id8|gold|pearl|neon|aurora|ambient|ocean|sakura|star|id7|id7live|id7cockpit|id8cockpit|off) ;; *) exit 1 ;; esac
        o=$(sh maptool.sh "mframe-$2" 2>&1 < /dev/null)
        case "$o" in
            *"LIVE_CHECK ok"*"MFRAME_$2"*) echo "$o" | grep "LIVE_CHECK ok"; echo "결과: 바꿨습니다. 차의 속도와 RPM을 읽었습니다." ;;
            *"MFRAME_id7live"*|*"MFRAME_id7cockpit"*|*"MFRAME_id8cockpit"*) echo "$o" | grep LIVE_CHECK; echo "결과: 바꿨지만 차의 속도와 RPM을 읽지 못했습니다. 시동을 켜고 다시 적용해 보세요. 값이 없으면 막대는 어둡고 숫자는 -- 로 나옵니다." ;;
            *"MFRAME_$2"*) echo "결과: 테두리를 바꿨습니다. 지도가 잠시 사라졌다가 다시 나올 수 있습니다." ;;
            *"cannot connect"*) echo "결과: 접속하지 못했습니다. 비밀번호와 연결을 확인하세요."; exit 2 ;;
            *) echo "결과: 바꾸지 못했습니다. 이 버전을 먼저 설치하세요."; exit 1 ;;
        esac ;;
    show)
        case "${2:-}" in map|both|turns) a=show-$2; ok=SHOW_$2 ;; g30|org) a=nav-$2; ok=NAV_$2 ;;
            hud7) a=mhud-id7 ok=MHUD_id7 ;; hud8) a=mhud-id8 ok=MHUD_id8 ;; hudbar) a=mhud-bar ok=MHUD_bar ;; hudmap) a=mhud-off ok=MHUD_off ;; *) exit 1 ;; esac
        o=$(sh maptool.sh "$a" 2>&1 < /dev/null)
        case "$o" in
            *"$ok"*) case "$2" in
                hudmap) echo "결과: HUD에 지도만 나오게 바꿨습니다." ;;
                hud*) case "$o" in
                    *"LIVE_CHECK ok"*) echo "$o" | grep "LIVE_CHECK ok"; echo "결과: HUD 화면을 바꿨습니다. 차의 속도와 RPM을 읽었습니다. 앱이 지도를 보내는 동안 HUD에 나옵니다." ;;
                    *) echo "$o" | grep LIVE_CHECK; echo "결과: HUD 화면을 바꿨지만 차의 속도와 RPM을 읽지 못했습니다. 시동을 켜고 다시 적용해 보세요. 값이 없으면 숫자는 -- 로 나옵니다." ;; esac ;;
                g30|org) echo "결과: 길 안내 방식을 바꿨습니다. iPhone 연결을 끊었다가 다시 연결하면 적용됩니다." ;;
                *) echo "결과: HUD와 계기판에 표시할 내용을 바꿨습니다." ;; esac ;;
            *"cannot connect"*) echo "결과: 접속하지 못했습니다. 비밀번호와 연결을 확인하세요."; exit 2 ;;
            *) echo "결과: 바꾸지 못했습니다. 이 버전을 먼저 설치하세요."; exit 1 ;;
        esac ;;
    *) echo "unknown action: $action"; exit 1 ;;
esac
