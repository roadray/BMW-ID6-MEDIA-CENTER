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
echo "RESULT: $pass passed, $fail failed"; [ $fail = 0 ]
