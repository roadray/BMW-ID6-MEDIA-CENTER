#!/bin/sh
# diagnose.sh - 지도 앱 진단: 앱마다 아이폰이 계기판/HUD용 지도를 보내는지 차의 기록(cpmap.log)으로 확인한다. 차에는 쓰지 않는다.
# start.sh 의 4번에서 실행한다 (HU_HOST / HU_PASSWORD 필요). 지도 기능이 설치되어 있어야 한다.
cd "$(dirname "$0")" || exit 1
get() { sh maptool.sh map-log 2>&1 < /dev/null; }
events() { printf '%s\n' "$1" | grep '^cpmap: '; }
last() { printf '%s\n' "$1" | grep -E "$2" | tail -1; }

echo "먼저 준비하세요: 차를 주차하고 기어를 P에 둔 뒤, 아이폰을 CarPlay로 연결하고 지도 메뉴를 켭니다."
all=$(get)
case "$all" in
    *"cannot connect"*) echo "결과: 접속하지 못했습니다. 비밀번호와 연결을 확인하세요."; exit 2 ;;
    *NO_MAP_LOG*) echo "결과: 지도 기능의 기록이 없습니다. 먼저 2번으로 설치하고 CarPlay를 연결한 뒤 다시 하세요."; exit 1 ;;
esac
mkdir -p logs; out=logs/map-apps.txt
[ -n "${DIAGNOSE_APPEND:-}" ] && [ -f "$out" ] || echo "지도 앱 진단 ($(cat VERSION))" > "$out"
while :; do
    echo
    printf '시험할 앱 이름 (예: 티맵). 끝내려면 그냥 Enter: '
    read -r app || break
    [ -n "$app" ] || break
    before=$(events "$(get)" | wc -l | tr -d ' ')
    echo "1) 아이폰에서 다른 지도 앱을 모두 종료합니다."
    echo "2) CarPlay에서 $app 을(를) 열고 목적지를 정해 길 안내를 시작합니다."
    printf '3) 30초쯤 기다린 뒤 Enter 를 누르세요: '
    read -r _ || break
    all=$(get)
    case "$all" in *"cannot connect"*|*NO_MAP_LOG*) echo "기록을 읽지 못했습니다. 연결을 확인하고 다시 하세요."; continue ;; esac
    ev=$(events "$all")
    now=$(printf '%s\n' "$ev" | wc -l | tr -d ' ')
    if [ "$now" -ge "$before" ]; then new=$(printf '%s\n' "$ev" | tail -n +$((before + 1))); else new=$ev; fi   # 줄었으면 새 기록
    printf '계기판이나 HUD에 %s 의 지도가 보입니까? (y/N) ' "$app"
    read -r seen || seen=
    row=$(last "$ev" 'map row is'); ui=$(last "$ev" 'suggestUI'); st=$(last "$ev" 'stream 111 (connected|finished)')
    case "$seen" in
        y|Y) v="지도가 나옵니다 (눈으로 확인)" ;;
        *)  case "$row|$ui|$st" in
                *"OFF (arrows)"*) v="판단할 수 없음: iDrive의 지도 메뉴가 꺼져 있습니다" ;;
                *"with no URLs"*) v="지도가 나오지 않음: 아이폰이 계기판용 지도를 보내지 않습니다 (화살표 안내만 가능)" ;;
                *"connected after"*) v="지도 신호는 있지만 이 앱의 지도는 보이지 않음: 다른 앱의 지도이거나 표시 문제입니다" ;;
                *) v="판단할 수 없음: 계기판용 연결이 만들어지지 않았습니다. 아이폰을 다시 연결해 보세요" ;;
            esac ;;
    esac
    echo; echo "결과: $app - $v"
    { echo; echo "[$app] $v"; echo "새 기록:"; printf '%s\n' "${new:-(없음)}" | tail -20; } >> "$out"
done
echo; echo "결과를 $out 에 저장했습니다. 목적지와 길 이름은 들어 있지 않습니다."
