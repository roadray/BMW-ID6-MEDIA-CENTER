#!/bin/sh
# check.sh - 설치 전 검사 (읽기만 함): 이 차에 지도 기능을 설치할 수 있는지 알려 준다. 헤드유닛에는 아무것도 쓰지 않는다.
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
    export HU_HOST
fi
out=$(sh maptool.sh firmware-ok 2>&1); rc=$?
echo "$out"; echo
case "$out" in
    *"cannot connect"*) echo "결과: 접속하지 못했습니다. 비밀번호와 연결을 확인하세요."; exit 2 ;;
    *"Connectivity: the tested build"*) echo "결과: 원작자가 실차에서 시험한 파일과 같습니다. 설치할 수 있습니다." ;;
    *"another build, complete program"*) echo "결과: 핵심 파일은 같고 Connectivity만 다릅니다. 설치할 수 있지만 실차 시험 기록이 없습니다." ;;
    *"(062a20f49fc4f4ba)"*) echo "결과: 아직 지원하지 않습니다. 1703/1803/1903/2103 계열의 CarPlay 파일입니다." ;;
    *) echo "결과: 아직 지원하지 않거나 파일을 확인하지 못했습니다. 위 내용을 그대로 보관하세요." ;;
esac
exit $rc
