#!/bin/bash
# Self-test of the CarPlay build check (maptool.sh fw_check) on a fake head unit: which files are accepted, and that a refusal
# writes nothing.
R=$(cd "$(dirname "$0")/.." && pwd); cd "$R" || exit 1
pass=0 fail=0
chk() { if [ "$2" = "$3" ]; then echo "  ok   $1"; pass=$((pass+1)); else echo "  FAIL $1 (got '$2', want '$3')"; fail=$((fail+1)); fi; }
T=$(mktemp -d); trap 'rm -rf "$T"' EXIT; export MAPTOOL_TEST_ROOT=$T
L=$T/opt/conn/lib/carplay/devctrl/libconn_carplay.so; N=$T/fs/sda0/opt/conn/bin/Connectivity; O=$T/out
elf() { printf '\177ELF\001\001\001\000\000\000\000\000\000\000\000\000\002\000'"$1"'\000' > "$N"; head -c "$2" /dev/zero >> "$N"; }
mk() { rm -rf "$T"/*; mkdir -p "$(dirname "$L")" "$(dirname "$N")" "$T/bin" "$T/fs/sda1"; echo lib > "$L"; printf '#!/bin/sh\necho a\necho b\n' > "$T/bin/start_screen.sh"; }
mk; MAPTOOL_TEST_LIBCONN_SHA=$(sha256sum < "$L" | cut -c1-16); export MAPTOOL_TEST_LIBCONN_SHA
sum() { sha256sum < "$T/bin/start_screen.sh"; }
refused() { b=$(sum); sh maptool.sh firmware-ok > "$O" 2>&1; chk "$1: check refuses" $? 1
  sh maptool.sh visit2-install > "$O" 2>&1; chk "$1: install refuses" $? 1
  chk "$1: nothing written" "$([ -e "$T/fs/sda1/mapproject" ] && echo files)$(sum)" "$b"; }
elf '\050' 2000000
sh maptool.sh firmware-ok > "$O" 2>&1; chk "another complete Connectivity: accepted" $? 0
chk "and said to be untried" "$(grep -c 'not tried in a car' "$O")" 1
sh maptool.sh visit2-install > "$O" 2>&1; chk "install runs" $? 0
chk "the car's own program is copied" "$(cmp "$N" "$T/fs/sda1/mapproject/bin/Connectivity" && echo same)" same
chk "boot line added once" "$(grep -c 'MapProject boot hook' "$T/bin/start_screen.sh")" 1
mk; elf '\050' 2000000; echo other > "$L"; refused "another CarPlay library"
mk; elf '\050' 1000; refused "cut Connectivity"
mk; elf '\003' 2000000; refused "program for another processor"
mk; { echo '#!/bin/ksh'; head -c 2000000 /dev/zero; } > "$N"; refused "script instead of the program"
mk; refused "missing Connectivity"
mk; elf '\050' 2000000; sh maptool.sh firmware-ok > "$O" 2>&1
chk "no version file: said to be unknown" "$(grep -c 'version: unknown' "$O")" 2
mkdir -p "$T/opt/hmi/ID5/data/ro" "$T/fs/sda0/info"; echo 'NBTevo_ID5_1903_Release ID5_1903-490-1837J Build 41' > "$T/opt/hmi/ID5/data/ro/version.txt"
touch "$T/fs/sda0/info/NBTevo_Q18491I.txt"; sh maptool.sh firmware-ok > "$O" 2>&1
chk "HMI version read" "$(grep -c 'HMI version: NBTevo_ID5_1903_Release ID5_1903-490-1837J Build 41$' "$O")" 1
chk "head unit version read" "$(grep -c 'Head unit version: NBTevo_Q18491I$' "$O")" 1
before=$(cd "$T" && find . -type f ! -name out -exec sha256sum {} + | sort)
sh maptool.sh fetch-check > "$O" 2>&1; chk "copy for analysis" $? 0
D=$(sed -n 's/^  saved in //p' "$O"); chk "copies are identical" "$(cmp "$L" "$D/libconn_carplay.so" && cmp "$N" "$D/Connectivity" && echo same)" same
case "$D" in carfiles/check-*) rm -rf "$D" ;; esac
rm "$N"; sh maptool.sh fetch-check > "$O" 2>&1; chk "copy refused when a file is missing" $? 1
elf '\050' 2000000; chk "nothing on the unit changed" "$(cd "$T" && find . -type f ! -name out -exec sha256sum {} + | sort)" "$before"
rmdir carfiles/check-*/ 2>/dev/null; for d in carfiles/check-*/; do [ -d "$d" ] && [ ! -e "$d/version.txt" ] && rm -rf "$d"; done; rmdir carfiles 2>/dev/null
# check.sh: the Korean verdict for each answer of maptool.sh (stand-in maptool.sh)
K=$T/k; mkdir -p "$K"; cp check.sh "$K/"
say_() { printf '#!/bin/sh\necho "  HMI version: NBTevo_ID5_X"\necho "%s"\nexit %s\n' "$1" "$2" > "$K/maptool.sh"; sh "$K/check.sh" < /dev/null > "$O" 2>&1; }
say_ "  Connectivity: the tested build" 0; chk "check.sh: tested" "$(grep -c '^결과: 설치할 수 있습니다' "$O")" 1
chk "check.sh: version shown" "$(grep -c '^차량 버전.*NBTevo_ID5_X' "$O")" 1
say_ "  Connectivity abc: another build, complete program: accepted" 0; chk "check.sh: untried" "$(grep -c '^결과: 설치할 수 있지만' "$O")" 1
say_ "  this car's libconn_carplay.so (062a20f49fc4f4ba) is not" 1; chk "check.sh: type B" "$(grep -c '^결과: 아직 지원하지.*B형' "$O")" 1
say_ "  this car's libconn_carplay.so (bbdbae7df387c448) is not" 1; chk "check.sh: type C" "$(grep -c '^결과: 아직 지원하지.*C형' "$O")" 1
say_ "STOPPED: cannot connect" 1; chk "check.sh: no connection" "$(grep -c '^결과: 접속하지 못했습니다' "$O")" 1
echo "RESULT: $pass passed, $fail failed"; [ $fail = 0 ]
