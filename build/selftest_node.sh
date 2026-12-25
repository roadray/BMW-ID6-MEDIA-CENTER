#!/bin/bash
# Self-test of maptool.sh's node routing: on a two-processor NBT Evo, sshd runs on hu-jacinto but the
# CarPlay files are on hu-omap, reached with "on -f hu-omap /bin/ksh -c '...'". These checks drive the
# real node_cmd / detect_node / r functions (extracted from maptool.sh) against a simulated head unit:
# detection picks the right node, commands are wrapped for it, single-quoted payloads survive intact,
# and a single-processor image (or HU_NODE override) still behaves. No car and no real ssh involved.
R=$(cd "$(dirname "$0")/.." && pwd); cd "$R" || exit 1
pass=0; fail=0
chk(){ if [ "$2" = "$3" ]; then echo "  ok   $1"; pass=$((pass+1)); else echo "  FAIL $1 (got '$2' want '$3')"; fail=$((fail+1)); fi; }

F=$(mktemp); trap 'rm -f "$F"' EXIT
sed -n '/^CARPLAY_NODE=\${HU_NODE/,/^CONNECTED=0/p' maptool.sh | sed '/^CONNECTED=0/d' > "$F"
[ -s "$F" ] || { echo "  FAIL could not extract node functions from maptool.sh"; echo "RESULT: 0 passed, 1 failed"; exit 1; }
SOCK=/tmp/x; HOST=root@car
. "$F"

# fake ssh: the last argument is the command the SSH login shell (hu-jacinto) would run
ssh(){ for c in "$@"; do :; done
  case "$c" in
    "test -d /opt/conn") return ${JAC_HAS_CONN:-1} ;;
    "on -f hu-omap /bin/ksh -c 'test -d /opt/conn'") return ${OMAP_HAS_CONN:-0} ;;
    "uname -n") echo hu-jacinto ;;
    "on -f hu-omap /bin/ksh -c '"*) inner=${c#on -f hu-omap /bin/ksh -c \'}; inner=${inner%\'}
        case "$inner" in
          "cat /opt/hmi/ID5/data/ro/version.txt") echo "NBTEvo_ID5_2403_Release-ID5_2403-525" ;;
          *) echo "OMAP[$inner]" ;;
        esac ;;
    *) echo "JAC[$c]" ;;
  esac; }

echo "== two-processor car: sshd on hu-jacinto, CarPlay files on hu-omap =="
CARPLAY_NODE=; JAC_HAS_CONN=1 OMAP_HAS_CONN=0; detect_node
chk "detects hu-omap" "$CARPLAY_NODE" "hu-omap"
chk "version read routes to hu-omap" "$(r 'cat /opt/hmi/ID5/data/ro/version.txt')" "NBTEvo_ID5_2403_Release-ID5_2403-525"
CARPLAY_NODE=hu-omap
chk "single-quoted payload wrapped correctly" "$(node_cmd "grep -E 'x|y' f")" "on -f hu-omap /bin/ksh -c 'grep -E '\''x|y'\'' f'"

echo "== single-processor image: CarPlay files on the SSH node =="
CARPLAY_NODE=; JAC_HAS_CONN=0; detect_node
chk "no node wrapping" "${CARPLAY_NODE:-<empty>}" "<empty>"
chk "command passes through unwrapped" "$(node_cmd 'echo hi')" "echo hi"
chk "runs directly on the SSH node" "$(r 'echo hello')" "JAC[echo hello]"

echo "== HU_NODE override =="
CARPLAY_NODE=hu-weird; detect_node
chk "override kept, no auto-detect" "$CARPLAY_NODE" "hu-weird"

echo "RESULT: $pass passed, $fail failed"; [ $fail = 0 ]
