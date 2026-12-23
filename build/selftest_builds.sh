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
echo "RESULT: $pass passed, $fail failed"; [ $fail = 0 ]
