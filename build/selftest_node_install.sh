#!/bin/bash
# Self-test that the install/reboot path survives the two-processor wrapping. The install helpers
# (upload_one, ss_write, visit2-reboot) all touch hu-omap paths and reach the car through r()/r_in(),
# so on a two-node car every one of them is wrapped as "on -f hu-omap /bin/ksh -c '...'". These checks
# drive the real node_cmd/r/r_in from maptool.sh against a faithful fake (a stand-in "on" that runs the
# inner command, mapping /bin/ksh->sh): the exact install commands get the right wrapper, and a binary
# upload over stdin round-trips byte-for-byte through both shell hops. No car and no real ssh involved.
R=$(cd "$(dirname "$0")/.." && pwd); cd "$R" || exit 1
pass=0; fail=0
chk(){ if [ "$2" = "$3" ]; then echo "  ok   $1"; pass=$((pass+1)); else echo "  FAIL $1 (got '$2' want '$3')"; fail=$((fail+1)); fi; }

F=$(mktemp); trap 'rm -f "$F"; rm -rf "$STORE"' EXIT
sed -n '/^CARPLAY_NODE=\${HU_NODE/,/^CONNECTED=0/p' maptool.sh | sed '/^CONNECTED=0/d' > "$F"
[ -s "$F" ] || { echo "  FAIL could not extract node functions"; echo "RESULT: 0 passed, 1 failed"; exit 1; }
SOCK=/tmp/x; HOST=root@car
. "$F"
CARPLAY_NODE=hu-omap

echo "== each install command gets the hu-omap wrapper =="
chk "binary upload (stdin cat >)" \
  "$(node_cmd 'cat > /fs/sda1/mapproject/libcpmap.so.tmp')" \
  "on -f hu-omap /bin/ksh -c 'cat > /fs/sda1/mapproject/libcpmap.so.tmp'"
chk "Connectivity copy" \
  "$(node_cmd 'cp /fs/sda0/opt/conn/bin/Connectivity /fs/sda1/mapproject/bin/Connectivity.tmp')" \
  "on -f hu-omap /bin/ksh -c 'cp /fs/sda0/opt/conn/bin/Connectivity /fs/sda1/mapproject/bin/Connectivity.tmp'"
chk "start_screen.sh remount (with ; )" \
  "$(node_cmd 'mount -o remount rw /fs/sda0 2>/dev/null; true')" \
  "on -f hu-omap /bin/ksh -c 'mount -o remount rw /fs/sda0 2>/dev/null; true'"
chk "libcpreboot reboot (LD_PRELOAD)" \
  "$(node_cmd 'LD_PRELOAD=/var/opt/hmi/data/rw/Plugins/CarPlayMenu/libcpreboot.so /bin/cat < /dev/null')" \
  "on -f hu-omap /bin/ksh -c 'LD_PRELOAD=/var/opt/hmi/data/rw/Plugins/CarPlayMenu/libcpreboot.so /bin/cat < /dev/null'"

echo "== binary upload round-trips byte-for-byte through both shell hops =="
STORE=$(mktemp -d); bin="$STORE/payload.bin"
head -c 4096 /dev/urandom > "$bin"            # includes null bytes, like a real .so
# faithful fake: ssh runs the wire command; a stand-in "on" drops "-f <node>", maps /bin/ksh to sh,
# and runs the rest with stdin intact -- exactly what the real head unit does.
on(){ shift 2; p=$1; shift; [ "$p" = /bin/ksh ] && p=sh; "$p" "$@"; }
ssh(){ for c in "$@"; do :; done; eval "$c"; }
r_in "cat > $STORE/up.tmp" < "$bin"
want=$(sha256sum < "$bin" | cut -d' ' -f1)
got=$(r "cat $STORE/up.tmp" | sha256sum | cut -d' ' -f1)
chk "uploaded bytes identical after wrap" "$got" "$want"
chk "verify-by-readback matches (upload_one logic)" "$([ "$got" = "$want" ] && echo ok)" "ok"

echo "RESULT: $pass passed, $fail failed"; [ $fail = 0 ]
