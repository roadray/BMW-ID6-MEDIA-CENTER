#!/bin/sh
# start.sh - 한글 시작 메뉴: 검사(check.sh), 검사 후 설치(install.sh), 제거(uninstall.sh), 지도 앱 진단(diagnose.sh), 지도 테두리. 비밀번호는 한 번만 묻고 저장하지 않는다.
cd "$(dirname "$0")" || exit 1

connect_info() {  # 헤드유닛 주소와 비밀번호를 준비한다
    [ -n "${START_TEST:-}" ] && return 0   # 자체 시험용
    . tools/prereqs.sh
    if [ -z "${HU_HOST:-}" ]; then
        echo "헤드유닛을 찾는 중입니다..."
        HU_HOST=$(sh tools/find_host.sh 2>/dev/null) || HU_HOST=
    fi
    if [ -z "$HU_HOST" ]; then
        echo "헤드유닛을 찾지 못했습니다. 시동, ENET 케이블, iDrive 화면을 확인하세요."
        echo "SSH가 닫혀 있어도 이렇게 나옵니다. 집에서 미리 실행했다면 정상입니다."
        return 1
    fi
    if [ -z "${HU_PASSWORD:-}" ]; then
        printf '헤드유닛 root 비밀번호 (화면에 보이지 않으며 저장하지 않습니다): ' > /dev/tty
        stty -echo < /dev/tty; IFS= read -r HU_PASSWORD < /dev/tty; stty echo < /dev/tty; echo > /dev/tty
    fi
    export HU_HOST HU_PASSWORD
}

do_check() {
    connect_info || return 2
    sh check.sh; rc=$?
    [ $rc = 2 ] && HU_PASSWORD=   # 틀린 비밀번호일 수 있으니 다음에 다시 묻는다
    return $rc
}

do_install() {
    do_check || { echo; echo "설치하지 않았습니다. 차는 그대로입니다."; return 1; }
    echo
    if grep -q '실차 시험 기록이 없습니다' logs/check-result.txt; then
        echo "주의: 이 파일 조합은 실제 차에서 시험한 기록이 없습니다."
    fi
    echo "설치하면 헤드유닛이 다시 시작됩니다. 주차하고 시동을 켠 뒤 기어를 P에 두세요."
    printf '설치하려면 YES 를 입력하세요. 그 밖의 입력은 취소합니다: '
    read -r a; [ "$a" = YES ] || { echo "취소했습니다. 차는 그대로입니다."; return 1; }
    echo "설치 중에는 케이블을 뽑거나 시동을 끄지 마세요."
    if sh install.sh; then echo; echo "설치 과정이 끝났습니다. iDrive의 CarPlay Advanced Settings에서 켜고 끌 수 있습니다."
    else echo; echo "설치가 끝까지 되지 않았습니다. 위 화면을 찍어 두고, 되돌리려면 3번을 실행하세요."; return 1; fi
}

do_remove() {
    connect_info || return 1
    echo "설치한 내용을 제거하고 헤드유닛을 다시 시작합니다. 다음 질문에 YES 를 입력하면 진행합니다."
    if sh uninstall.sh; then echo "끝났습니다. 원래 상태인지 다시 보려면 7번을 실행하세요."
    else echo "복구가 끝까지 되지 않았습니다. 헤드유닛이 켜진 뒤 3번을 한 번 더 실행하세요."; return 1; fi
}

do_mframe() {
    connect_info || return 1
    echo "테두리는 계기판 지도 양옆에만 나옵니다."
    echo "  레이싱   1 = M 리본   2 = M Sport 곡선   3 = Toro 불꽃   13 = ID7 블레이드"
    echo "          14 = ID7 라이브 (왼쪽 속도, 오른쪽 RPM에 따라 움직임)   15 = ID7 콕핏 (지도 칸 안에 속도계와 RPM)"
    echo "          16 = ID8 콕핏 (구리빛 꺾인 속도계와 RPM)"
    echo "  럭셔리   4 = ID8 구리빛   5 = 골드 트위스트   6 = 진주"
    echo "  빛     7 = 네온   8 = 오로라   9 = 앰비언트 조명"
    echo "  자연    10 = 바다 물결   11 = 벚꽃   12 = 별밤"
    printf '번호 (0 = 끄기): '
    read -r m
    case "$m" in 1) m=m ;; 2) m=msport ;; 3) m=toro ;; 4) m=id8 ;; 5) m=gold ;; 6) m=pearl ;; 7) m=neon ;; 8) m=aurora ;; 9) m=ambient ;; 10) m=ocean ;; 11) m=sakura ;; 12) m=star ;; 13) m=id7 ;; 14) m=id7live ;; 15) m=id7cockpit ;; 16) m=id8cockpit ;; 0) m=off ;; *) echo "취소했습니다."; return 1 ;; esac
    o=$(sh maptool.sh mframe-$m 2>&1)
    case "$o" in
        *"LIVE_CHECK ok"*"MFRAME_$m"*) echo "바꿨습니다. 차의 속도와 RPM을 읽었습니다." ;;
        *"MFRAME_id7live"*|*"MFRAME_id7cockpit"*|*"MFRAME_id8cockpit"*) echo "바꿨지만 차의 속도와 RPM을 읽지 못했습니다. 시동을 켜고 다시 해 보세요. 값이 없으면 막대는 어둡고 숫자는 -- 로 나옵니다." ;;
        *"MFRAME_$m"*) echo "바꿨습니다. 지도가 잠시 사라졌다가 다시 나올 수 있습니다." ;;
        *"cannot connect"*) HU_PASSWORD=; echo "접속하지 못했습니다. 비밀번호와 연결을 확인하세요."; return 1 ;;
        *) echo "바꾸지 못했습니다. 이 버전을 먼저 2번으로 설치하세요."; return 1 ;;
    esac
}

do_show() {
    echo "HUD와 계기판에 무엇을 표시할지 고릅니다. HUD에 나오려면 차의 HUD 설정에서 내비게이션 표시를 켜 두세요."
    echo "1 = 지도, 2 = 지도 + 회전 안내, 3 = 회전 안내만 (순정 내비 방식)"
    echo "HUD 지도 칸:  4 = ID7 속도·RPM (지도 대신)   5 = ID8 속도·RPM (지도 대신)   6 = 지도 + RPM 막대   7 = 지도만"
    printf '8 = 길 안내를 원본으로 되돌리기, 9 = G30용 길 안내 쓰기: '
    read -r m
    case "$m" in 1) m=map ;; 2) m=both ;; 3) m=turns ;; 4) m=hud7 ;; 5) m=hud8 ;; 6) m=hudbar ;; 7) m=hudmap ;; 8) m=org ;; 9) m=g30 ;; *) echo "취소했습니다."; return 1 ;; esac
    connect_info || return 1
    printf '%s\n' "${HU_PASSWORD:-}" | sh gui.sh show $m
}

while :; do
    echo
    echo "==== BMW ID6 MEDIA CENTER $(cat VERSION) ===="
    echo "  1. 검사만 하기 (차에는 쓰지 않음)"
    echo "  2. 검사한 뒤 설치하기"
    echo "  3. 원래대로 복구하기 (설치한 내용 모두 제거)"
    echo "  4. 지도 앱 진단 (티맵, 네이버지도, 카카오내비 등. 설치한 뒤 사용)"
    echo "  5. 지도 테두리 고르기 (16종, 끄기. 설치한 뒤 사용)"
    echo "  6. HUD 표시 고르기 (지도, 회전 안내, 속도·RPM. 설치한 뒤 사용)"
    echo "  7. 복구 확인 (원래 상태인지 보기. 차에는 쓰지 않음)"
    echo "  0. 끝내기"
    printf '번호를 입력하세요: '
    read -r n || exit 0
    echo
    case "$n" in
        1) do_check ;;
        2) do_install ;;
        3) do_remove ;;
        4) connect_info && { sh diagnose.sh; [ $? = 2 ] && HU_PASSWORD=; } ;;
        5) do_mframe ;;
        6) do_show ;;
        7) connect_info && printf '%s\n' "${HU_PASSWORD:-}" | sh gui.sh verify ;;
        0) exit 0 ;;
        *) echo "0, 1, 2, 3, 4, 5, 6, 7 가운데 하나를 입력하세요." ;;
    esac
done
