#!/bin/bash
# Self-test of the Korean start menu with stand-ins for check / install / uninstall (no car).
R=$(cd "$(dirname "$0")/.." && pwd); T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
pass=0 fail=0
chk() { if [ "$2" = "$3" ]; then echo "  ok   $1"; pass=$((pass+1)); else echo "  FAIL $1 (got '$2', want '$3')"; fail=$((fail+1)); fi; }
cp "$R/start.sh" "$R/VERSION" "$T/"; mkdir "$T/logs"; export START_TEST=1
printf 'echo CHECK >> ran; echo "$V" > logs/check-result.txt; exit $CRC\n' > "$T/check.sh"
printf 'echo INSTALL >> ran; exit $IRC\n' > "$T/install.sh"; printf 'echo REMOVE >> ran\n' > "$T/uninstall.sh"
run() { rm -f "$T/ran"; printf "$1" | V=$2 CRC=$3 IRC=${4:-0} sh "$T/start.sh" > "$T/out" 2>&1; ran=$(tr '\n' ' ' < "$T/ran" 2>/dev/null); }
run '1\n0\n' ok 0;              chk "1: check only" "$ran" "CHECK "
run '2\nYES\n0\n' ok 0;         chk "2 + YES: check, then install" "$ran" "CHECK INSTALL "
run '2\nyes\n0\n' ok 0;         chk "2 + anything else: not installed" "$ran" "CHECK "
run '2\nYES\n0\n' no 1;         chk "unsupported car: never installed" "$ran" "CHECK "
run '2\nYES\n0\n' no 2;         chk "no connection: never installed" "$ran" "CHECK "
run '2\nno\n0\n' '실차 시험 기록이 없습니다' 0; chk "untried files: warned" "$(grep -c '^주의:' "$T/out")" 1
run '2\nYES\n0\n' ok 0 1;       chk "failed install is not called done" "$(grep -c '설치 과정이 끝났습니다' "$T/out")$(grep -c '끝까지 되지' "$T/out")" 01
run '3\n0\n' ok 0;              chk "3: uninstall" "$ran" "REMOVE "
run '9\n' ok 0;                 chk "wrong number, then end of input: nothing run" "$ran" ""
printf 'echo DIAG >> ran\n' > "$T/diagnose.sh"; run '4\n0\n' ok 0; chk "4: map app check" "$ran" "DIAG "
printf 'echo "$1" >> ran; case $1 in mframe-id7live|mframe-id7cockpit|mframe-id8cockpit) true ;; *) false ;; esac && echo "LIVE_CHECK ok rpm=780 kph=0"; echo "MFRAME_${1#mframe-}"\n' > "$T/maptool.sh"
for c in 1:m 2:msport 3:toro 4:id8 5:gold 6:pearl 7:neon 8:aurora 9:ambient 10:ocean 11:sakura 12:star 13:id7 14:id7live 15:id7cockpit 16:id8cockpit 0:off; do
  run "5\\n${c%:*}\\n0\\n" ok 0; chk "5, ${c%:*}: ${c#*:}" "$ran$(grep -c '바꿨습니다' "$T/out")" "mframe-${c#*:} 1"
done
run '5\n\n0\n' ok 0; chk "5, nothing: unchanged" "$ran" ""
printf 'read -r p; echo "GUI $*" >> ran\n' > "$T/gui.sh"
for c in 1:map 2:both 3:turns 4:hud7 5:hud8 6:hudbar 7:hudmap 8:org 9:g30; do run "6\\n${c%:*}\\n0\\n" ok 0; chk "6, ${c%:*}: ${c#*:}" "$ran" "GUI show ${c#*:} "; done
run '7\n0\n' ok 0; chk "7: restore check" "$ran" "GUI verify "
# diagnose.sh with the real maptool.sh on a fake unit
K=$T/k; U=$T/unit; mkdir -p "$K/build" "$U/dev/shmem"; cp "$R/diagnose.sh" "$R/maptool.sh" "$R/VERSION" "$K/"; L=$U/dev/shmem/cpmap.log; export MAPTOOL_TEST_ROOT=$U
d() { printf "$1" | sh "$K/diagnose.sh" > "$T/out" 2>&1; }
d ''; chk "no log: told to install first" "$(grep -c '^결과: 지도 기능의 기록이 없습니다' "$T/out")" 1
base='cpmap: map row is ON (map)\ncpmap: stream 111 connected after 900 ms\ncpmap: suggestUI for the cluster (maps:/car/instrumentcluster/map) at 1 ms: acknowledged, showUI follows\n'
printf "$base" > "$L"; d '앱\n\ny\n\n'; chk "map seen" "$(grep -c '^결과: 앱 - 지도가 나옵니다' "$T/out")" 1
d '앱\n\nn\n\n'; chk "signal but not seen" "$(grep -c '^결과: 앱 - 지도 신호는 있지만' "$T/out")" 1
printf "${base}cpmap: suggestUI with no URLs at 5 ms: the iPhone withdrew the cluster map (arrows take over)\n" > "$L"
d '앱\n\nn\n\n'; chk "app sends no map" "$(grep -c '^결과: 앱 - 지도가 나오지 않음' "$T/out")" 1
printf "${base}cpmap: map row is OFF (arrows)\n" > "$L"; d '앱\n\nn\n\n'; chk "menu row off" "$(grep -c '메뉴가 꺼져' "$T/out")" 1
printf 'cpmap: map row is ON (map)\n' > "$L"; d '앱\n\nn\n\n'; chk "no cluster stream" "$(grep -c '연결이 만들어지지 않았습니다' "$T/out")" 1
printf "${base}cpmap: SETUP request: name=SECRET\n" > "$L"; d '앱\n\nn\n\n'; chk "other log lines are not copied" "$(grep -c SECRET "$K/logs/map-apps.txt")" 0
echo "RESULT: $pass passed, $fail failed"; [ $fail = 0 ]
