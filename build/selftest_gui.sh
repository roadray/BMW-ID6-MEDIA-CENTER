#!/bin/bash
# Self-test of gui.sh, the bridge between the Windows program and the scripts (stand-ins, no car).
R=$(cd "$(dirname "$0")/.." && pwd); T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
pass=0 fail=0
chk() { if [ "$2" = "$3" ]; then echo "  ok   $1"; pass=$((pass+1)); else echo "  FAIL $1 (got '$2', want '$3')"; fail=$((fail+1)); fi; }
mkdir "$T/tools"; cp "$R/gui.sh" "$T/"; : > "$T/tools/prereqs.sh"; export MAPTOOL_TEST_ROOT=$T/unit
printf 'echo "CHECK $HU_PASSWORD" >> ran; cat >> ate; exit ${CRC:-0}\n' > "$T/check.sh"
printf 'echo INSTALL >> ran; exit ${IRC:-0}\n' > "$T/install.sh"; printf 'echo "REMOVE $*" >> ran\n' > "$T/uninstall.sh"
printf 'read -r a; echo "DIAG $a" >> ran\n' > "$T/diagnose.sh"; printf 'echo "MAPTOOL $1" >> ran; echo "MFRAME_${1#mframe-} SHOW_${1#show-} NAV_${1#nav-} MHUD_${1#mhud-}"\n' > "$T/maptool.sh"
run() { rm -f "$T/ran"; printf 'p w$1\n티맵\n' | sh "$T/gui.sh" "$@" > "$T/out" 2>&1; rc=$?; ran=$(cat "$T/ran" 2>/dev/null | tr '\n' ' '); }
run check;            chk "check: password handed over exactly" "$rc $ran" '0 CHECK p w$1 '
CRC=1 run install;    chk "install: stops when the check fails" "$rc $ran" '1 CHECK p w$1 '
CRC=2 run install;    chk "install: no connection" "$rc $ran" '2 CHECK p w$1 '
run install;          chk "install: after the check" "$rc $ran" '0 CHECK p w$1 INSTALL '
IRC=1 run install;    chk "install: failure is reported" "$rc $(grep -c '끝까지 되지' "$T/out")$(grep -c '과정이 끝났' "$T/out")" "1 10"
run remove;           chk "remove: confirmed in the window" "$rc $ran" "0 REMOVE --yes "
printf 'echo RESTORE_CLEAN\n' > "$T/maptool.sh"; run verify; chk "verify: clean" "$rc $(grep -c '원래 상태입니다' "$T/out")" "0 1"
printf 'echo RESTORE_LEFT; exit 1\n' > "$T/maptool.sh"; run verify; chk "verify: something left" "$rc $(grep -c '남아 있습니다' "$T/out")" "1 1"
printf 'echo "STOPPED: cannot connect"; exit 1\n' > "$T/maptool.sh"; run verify; chk "verify: no connection is not called clean" "$rc $(grep -c '접속하지 못' "$T/out")" "2 1"
printf 'echo "MAPTOOL $1" >> ran; echo "MFRAME_${1#mframe-} SHOW_${1#show-} NAV_${1#nav-} MHUD_${1#mhud-}"\n' > "$T/maptool.sh"
run diagnose;         chk "diagnose: gets the app name" "$rc $ran" "0 DIAG 티맵 "
run frame id8;        chk "frame: design" "$rc $ran" "0 MAPTOOL mframe-id8 "
run frame id7live;    chk "live frame, values not read: said so" "$rc $(grep -c '읽지 못했습니다' "$T/out")" "0 1"
run frame id7cockpit; chk "cockpit, values not read: said so" "$rc $(grep -c '읽지 못했습니다' "$T/out")" "0 1"
run frame id8cockpit; chk "ID8 cockpit, values not read: said so" "$rc $(grep -c '읽지 못했습니다' "$T/out")" "0 1"
run frame 'x;id';     chk "frame: unknown design refused" "$rc $ran" "1 "
run show turns;       chk "HUD: turn guidance only" "$rc $ran" "0 MAPTOOL show-turns "
run show g30;         chk "HUD: G30 guidance" "$rc $ran$(grep -c '다시 연결하면' "$T/out")" "0 MAPTOOL nav-g30 1"
run show hud7;        chk "HUD instruments, values not read: said so" "$rc $ran$(grep -c '읽지 못했습니다' "$T/out")" "0 MAPTOOL mhud-id7 1"
run show hudmap;      chk "HUD: map alone" "$rc $ran$(grep -c '지도만 나오게' "$T/out")" "0 MAPTOOL mhud-off 1"
run show 'map;id';    chk "HUD: unknown choice refused" "$rc $ran" "1 "
chk "password is not in the output" "$(grep -c 'p w' "$T/out")" 0
chk "uninstall.sh --yes needs no terminal" "$(grep -c -- '--yes) YES=1' "$R/uninstall.sh")" 1
echo "RESULT: $pass passed, $fail failed"; [ $fail = 0 ]
