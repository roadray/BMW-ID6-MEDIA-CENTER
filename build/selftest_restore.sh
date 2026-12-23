#!/bin/bash
# Self-test of the restore: real uninstall.sh + maptool.sh on a fake head unit; st1ng's own uninstaller is a stand-in that removes what
# it removes in the car (its own tests are in st1ng/tests). No car.
R=$(cd "$(dirname "$0")/.." && pwd); T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
pass=0 fail=0
chk() { if [ "$2" = "$3" ]; then echo "  ok   $1"; pass=$((pass+1)); else echo "  FAIL $1 (got '$2', want '$3')"; tail -5 "$T/out"; fail=$((fail+1)); fi; }
W=$T/w; U=$T/unit; mkdir -p "$W/st1ng" "$W/tools" "$W/car"; cp "$R/uninstall.sh" "$R/maptool.sh" "$W/"; cp -r "$R/st1ng-switch" "$W/"; : > "$W/tools/prereqs.sh"
export MAPTOOL_TEST_ROOT=$U HU_HOST=x HU_PASSWORD=x RESTORE_WAIT=0 RESTORE_POLL=0
PL=$U/var/opt/hmi/data/rw/Plugins/CarPlayMenu; CM=$U/var/opt/hmi/data/rw/carplaymenu; UD=$U/fs/sda1/mapproject; SS=$U/bin/start_screen.sh
cat > "$W/st1ng/carplay-advanced.sh" <<'S'
[ -n "$ST_FAIL" ] && exit 1
U=$MAPTOOL_TEST_ROOT; rm -rf $U/var/opt/hmi/data/rw/Plugins/CarPlayMenu $U/var/opt/hmi/data/rw/carplaymenu
grep -v 'CarPlayMenu boot hook' $U/bin/start_screen.sh > $U/s; mv $U/s $U/bin/start_screen.sh
[ -n "$NO_RESTART" ] || rm -f $U/opt/conn/bin/Connectivity; exit $ST_RC
S
fresh() { rm -rf "$U" "$W/carfiles"; mkdir -p "$U/bin" "$U/opt/conn/bin/carplay" "$U/fs/sda1"; printf '#!/bin/ksh\necho BMW start\nexit 0\n' > "$SS"; cp "$SS" "$T/before"; }
arrows() { mkdir -p "$PL" "$CM"; echo x > "$PL/librghook.so"; echo 1 > "$CM/kombi_g"; sed -i '1a [ -f x ] \&\& ksh x # CarPlayMenu boot hook' "$SS"; }
map() { mkdir -p "$UD/orig"; echo 1 > "$UD/enable"; sed -i '1a [ -f y ] \&\& ksh y   # MapProject boot hook (maptool.sh)' "$SS"; ln -s /fs/sda1/mapproject/Connectivity.sh "$U/opt/conn/bin/Connectivity"; }
un() { (cd "$W" && sh uninstall.sh --yes > "$T/out" 2>&1 < /dev/null); rc=$?; }
ck() { (cd "$W" && sh maptool.sh restore-check > "$T/out" 2>&1); rc=$?; }
same() { cmp -s "$SS" "$T/before" && echo same || echo differs; }
fresh; (cd "$W" && sh maptool.sh save-original >/dev/null); chk "original boot script kept before the install" "$(cmp "$W/carfiles/original/start_screen.sh" "$SS" && echo yes)" yes
ck; chk "untouched car: clean" "$rc" 0
arrows; map; ck; chk "installed: all six parts are found" "$rc $(grep -c '남아 있음' "$T/out")" "1 6"
(cd "$W" && sh maptool.sh save-original >/dev/null); chk "a second install does not overwrite the kept original" "$(cmp "$W/carfiles/original/start_screen.sh" "$T/before" && echo yes)" yes
un; chk "full install: restored, checked, boot script identical" "$rc $(same) $(grep -c 'RESTORE_CLEAN' "$T/out") $(ls -A "$U/fs/sda1" | wc -l)" "0 same 1 0"
un; chk "again on a clean car: still fine" "$rc $(same)" "0 same"
fresh; arrows; un; chk "install stopped after the arrows: restored" "$rc $(same)" "0 same"
fresh; map; un; chk "only the map there: restored" "$rc $(same)" "0 same"
fresh; mkdir -p "$UD"; un; chk "only an empty map folder: restored" "$rc $(same)" "0 same"
fresh; arrows; map; ST_FAIL=1 un; chk "arrows not removed: not called done, our folder kept" "$rc $(grep -c 'Uninstalled' "$T/out") $([ -d "$UD" ] && echo kept)" "1 0 kept"
un; chk "... and the next run finishes it" "$rc $(same)" "0 same"
fresh; arrows; map; ST_RC=3 un; chk "arrows removed but an odd exit code: goes on" "$rc $(same)" "0 same"
fresh; arrows; map; NO_RESTART=1 un; chk "not restarted: our files stay until it is" "$rc $([ -d "$UD" ] && echo kept) $(grep -c 'restart it first' "$T/out")" "1 kept 1"
rm "$U/opt/conn/bin/Connectivity"; un; chk "... after the restart: restored" "$rc $(same)" "0 same"
fresh; (cd "$W" && sh maptool.sh save-original >/dev/null); echo '# other' >> "$SS"; ck; chk "boot script changed by something else: reported" "$rc $(grep -c '다릅니다' "$T/out")" "1 1"
rm "$SS"; ck; chk "boot script unreadable: not called clean" "$rc $(grep -c RESTORE_CLEAN "$T/out")" "1 0"
echo "RESULT: $pass passed, $fail failed"; [ $fail = 0 ]
