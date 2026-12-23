#!/bin/sh
# check.sh - 설치 전 검사: 차에서 소프트웨어 버전을 읽어 와 지도 기능을 설치할 수 있는지 알려 준다. 헤드유닛에는 아무것도 쓰지 않는다.
cd "$(dirname "$0")" || exit 1
if [ -z "${MAPTOOL_TEST_ROOT:-}" ]; then
    . tools/prereqs.sh
    if [ -z "${HU_HOST:-}" ]; then
        for ip in 169.254.199.119 169.254.199.99; do
            if ssh-keyscan -T 3 "$ip" 2>/dev/null | grep -q ssh; then HU_HOST=root@$ip; break; fi
        done
    fi
    if [ -z "${HU_HOST:-}" ]; then
        echo "결과: 헤드유닛을 찾지 못했습니다."
        echo "시동, ENET 케이블, iDrive 화면을 확인하세요. SSH가 닫혀 있어도 이렇게 나옵니다."
        exit 2
    fi
    if [ -z "${HU_PASSWORD:-}" ]; then
        printf '헤드유닛 root 비밀번호 (화면에 보이지 않으며 저장하지 않습니다): ' > /dev/tty
        stty -echo < /dev/tty; IFS= read -r HU_PASSWORD < /dev/tty; stty echo < /dev/tty; echo > /dev/tty
    fi
    export HU_HOST HU_PASSWORD
fi
out=$(sh maptool.sh firmware-ok 2>&1); rc=$?
field() { v=$(printf '%s\n' "$out" | sed -n "s/^  $1: //p" | sed -n 1p); [ -n "$v" ] && [ "$v" != unknown ] && echo "$v" || echo "읽지 못함"; }
unsupported=0
case "$out" in
    *"cannot connect"*) verdict="접속하지 못했습니다. 비밀번호와 연결을 확인하세요."; rc=2 ;;
    *"Connectivity: the tested build"*) verdict="설치할 수 있습니다. 원작자가 실차에서 시험한 파일과 같습니다." ;;
    *"another build, complete program"*) verdict="설치할 수 있지만 실차 시험 기록이 없습니다. 핵심 파일은 같고 Connectivity만 다릅니다." ;;
    *"(062a20f49fc4f4ba)"*) unsupported=1; verdict="아직 지원하지 않습니다. 핵심 파일이 B형입니다 (1703/1803/1903/2103에서 확인된 파일)." ;;
    *"(bbdbae7df387c448)"*) unsupported=1; verdict="아직 지원하지 않습니다. 핵심 파일이 C형입니다 (1607에서 확인된 파일)." ;;
    *) unsupported=1; verdict="아직 지원하지 않습니다. 처음 보는 파일이거나 파일을 읽지 못했습니다." ;;
esac
mkdir -p logs
{
    echo "차량 버전 (HMI)     : $(field 'HMI version')"
    echo "차량 버전 (NBTevo_) : $(field 'Head unit version')"
    echo "결과: $verdict"
    echo
    echo "[자세한 내용]"
    printf '%s\n' "$out" | grep -vE '^(Connecting to|  connected to|TEST MODE)'
} > logs/check-result.txt
echo; cat logs/check-result.txt; echo
echo "이 내용은 logs/check-result.txt 에 저장했습니다. 비밀번호와 차대번호는 들어 있지 않습니다."
if [ $unsupported = 1 ] && [ -t 0 ]; then
    printf '분석에 필요한 파일 2개를 이 노트북으로 복사할까요? 차에는 쓰지 않습니다. (y/N) '
    read -r a
    case "$a" in y|Y) sh maptool.sh fetch-check && echo "carfiles 폴더에 저장했습니다. BMW 파일이므로 인터넷에 올리지 마세요." ;; esac
fi
exit $rc
