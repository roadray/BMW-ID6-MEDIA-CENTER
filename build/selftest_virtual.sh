#!/bin/bash
# Self-test of the practice run without a car (virtual.sh): the real scripts from the check to the restore, and that nothing real is touched.
R=$(cd "$(dirname "$0")/.." && pwd); T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
pass=0 fail=0
chk() { if [ "$2" = "$3" ]; then echo "  ok   $1"; pass=$((pass+1)); else echo "  FAIL $1 (got '$2', want '$3')"; tail -8 "$T/out"; fail=$((fail+1)); fi; }
export VIRTUAL_DIR=$T/v; U=$T/v/unit
listing() { (cd "$R" && find logs carfiles st1ng/BACKUP -type f 2>/dev/null | sort | sha256sum); }
real=$(listing)
run() { printf '\n%b' "${IN:-}" | sh "$R/virtual.sh" "$@" > "$T/out" 2>&1; rc=$?; st=$(grep '^VSTATE' "$T/out" | tail -1); }
r1() { grep '결과: ' "$T/out" | tail -1; }
g() { grep -c -- "$1" "$T/out"; }
run ok map state;           chk "new car: nothing installed" "$rc $st" "0 VSTATE arrows=0 running=0 map=0 turns=0 guide=0 nav=org hud=map frame=off"
run ok map check;           chk "check: tested version" "$rc $(g '^결과: 설치할 수 있습니다') $(g '^차량 버전 (HMI).*ID5_2307')" "0 1 1"
run ok map show turns;      chk "display choice before the install: refused" "$rc" 1
run ok map frame m;         chk "frame before the install: refused" "$rc" 1
run ok map diagnose;        chk "diagnosis before the install: refused" "$rc" 1
run ok map install;         chk "install, restart: map running" "$rc $st" "0 VSTATE arrows=1 running=1 map=1 turns=0 guide=1 nav=g30 hud=map frame=off"
chk "both boot lines are in" "$(grep -c 'boot hook' "$U/bin/start_screen.sh")" 2
for f in m msport toro id8 gold pearl neon aurora ambient ocean sakura star id7 id7live id7cockpit id8cockpit off; do run ok map frame $f; chk "frame $f" "$rc ${st##* }" "0 frame=$f"; done
for h in 7:id7 8:id8 bar:bar map:map; do run ok map show hud${h%:*}; chk "HUD ${h#*:}" "$rc $(echo "$st" | cut -d' ' -f8)" "0 hud=${h#*:}"; done
run ok map show turns;      chk "turn guidance only" "$rc $(echo "$st" | cut -d' ' -f4,5)" "0 map=0 turns=0"
run ok map show both;       chk "map and turns" "$rc $(echo "$st" | cut -d' ' -f4,5)" "0 map=1 turns=1"
run ok map show org;        chk "original guidance" "$rc $(echo "$st" | cut -d' ' -f7)" "0 nav=org"
run ok map install;         chk "installed again: the choices stay" "$rc $st" "0 VSTATE arrows=1 running=1 map=1 turns=1 guide=1 nav=org hud=map frame=off"
IN='가상 앱\n\ny\n\n'  run ok map diagnose;   chk "diagnosis: map seen" "$rc $(g '^결과: 가상 앱 - 지도가 나옵니다')" "0 1"
IN='가상 앱\n\nn\n\n'  run ok nomap diagnose; chk "diagnosis: phone sends no map" "$rc $(g '아이폰이 계기판용 지도를 보내지 않습니다')" "0 1"
run ok map verify;          chk "verify: something is installed" "$rc" 1
run ok map remove;          chk "restore: clean" "$rc $(g RESTORE_CLEAN) $st" "0 1 VSTATE arrows=0 running=0 map=0 turns=0 guide=0 nav=org hud=map frame=off"
chk "restore: boot script as at first" "$(cmp "$U/bin/start_screen.sh" "$T/v/start_screen.first" && echo same)" same
run ok map verify;          chk "verify: clean" "$rc" 0
run untried map check;      chk "other car: untried version" "$rc $(g '실차 시험 기록이 없습니다')" "0 1"
run untried map install;    chk "untried version: installs" "$rc $(echo "$st" | cut -d' ' -f3)" "0 running=1"
run old map check;          chk "old version: not supported" "$rc $(g '^결과: 아직 지원하지 않습니다')" "1 1"
run old map install;        chk "old version: nothing written" "$rc $st $(ls -A "$U/fs/sda1" | wc -l)" "1 VSTATE arrows=0 running=0 map=0 turns=0 guide=0 nav=org hud=map frame=off 0"
run ok map install; run ok map reset; chk "reset: a new car" "$rc $(echo "$st" | cut -d' ' -f2,3)" "0 arrows=0 running=0"
run 'ok;id' map state;      chk "unknown car refused" "$rc" 1
chk "ssh is never called" "$(ls "$T/v/ssh-called" 2>/dev/null | wc -l)" 0
printf '\n' | env PATH="$T/v/work/shim:$PATH" ssh root@x; chk "... and would be blocked and noticed" "$? $(ls "$T/v/ssh-called" | wc -l)" "1 1"
chk "the records of a real car are untouched" "$(listing)" "$real"
chk "nothing written to this computer's own /fs" "$(ls -d /fs 2>/dev/null | wc -l)" 0
echo "RESULT: $pass passed, $fail failed"; [ $fail = 0 ]
