#!/bin/sh
# Self-test of maptool.sh's password login (connect / ssh_try): candidate order, auto default password, sshpass and
# askpass paths, and that the password never reaches a log. No real car and no real SSH: ssh and sshpass are stand-ins.
R=$(cd "$(dirname "$0")/.." && pwd); T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
pass=0 fail=0
chk() { if [ "$2" = "$3" ]; then echo "  ok   $1"; pass=$((pass+1)); else echo "  FAIL $1 (got '$2', want '$3')"; fail=$((fail+1)); fi; }

# A stand-in ssh: the -fN master "logs in" only when the password it is given equals $ACCEPT; a password comes from the
# stand-in sshpass (FED_PW) or, on the askpass path, from $SSH_ASKPASS. Remote commands work once the master is up.
mkdir "$T/bin"
cat > "$T/bin/ssh" <<'EOF'
#!/bin/sh
case " $* " in *" -O exit "*) exit 0 ;; esac
case " $* " in
  *" -fN "*)
    pw=
    if [ -n "${FED_PW+x}" ]; then pw=$FED_PW
    elif [ -n "${SSH_ASKPASS:-}" ]; then pw=$("$SSH_ASKPASS"); fi
    if [ "$pw" = "$ACCEPT" ]; then : > "$MASTER_FLAG"; exit 0; fi
    exit 5 ;;
esac
[ -f "$MASTER_FLAG" ] || exit 255
case "$*" in *"uname -n"*) echo fakecar ;; *) echo ok ;; esac
EOF
chmod +x "$T/bin/ssh"
cat > "$T/sshpass" <<'EOF'
#!/bin/sh
f=
[ "$1" = "-f" ] && { f=$2; shift 2; }
FED_PW=$(head -n1 "$f" 2>/dev/null); export FED_PW
exec "$@"
EOF
chmod +x "$T/sshpass"

# One run of `maptool.sh status`, which connects and then lists. $1 = "sshpass" or "askpass"; env ACCEPT/HU_PASSWORD set
# by the caller. Prints nothing; sets rc, out (the connect lines) and the password-leak count.
run() {
    rm -f "$MASTER_FLAG"; cp "$R/maptool.sh" "$T/maptool.sh"
    pb=$T/bin
    if [ "$1" = sshpass ]; then cp "$T/sshpass" "$T/bin/sshpass"; chmod +x "$T/bin/sshpass"; NO=
    else rm -f "$T/bin/sshpass"; NO=1; fi
    out=$(cd "$T" && MASTER_FLAG="$T/flag" ACCEPT="$ACCEPT" MAPTOOL_NO_SSHPASS="$NO" HU_HOST=root@fake HU_PASSWORD="${HU_PASSWORD:-}" \
        PATH="$pb:$PATH" sh maptool.sh status 2>&1); rc=$?
    leak=$(printf '%s' "$out"; cat "$T"/logs/*status* 2>/dev/null) ; leak=$(printf '%s\n' "$leak" | grep -c "ts&SK412\|typedsecret\|filesecret")
    rm -f "$T"/logs/*status* 2>/dev/null
}

MASTER_FLAG="$T/flag"
# 1. sshpass, no password given -> the published default is tried and works
ACCEPT='ts&SK412' HU_PASSWORD='' run sshpass
chk "sshpass: default password used when none given" "$rc $(printf '%s' "$out" | grep -c 'connected to fakecar')" "0 1"
chk "sshpass: default-password run leaks nothing" "$leak" "0"

# 2. sshpass, typed password correct
ACCEPT='typedsecret' HU_PASSWORD='typedsecret' run sshpass
chk "sshpass: typed password used" "$rc $(printf '%s' "$out" | grep -c 'connected')" "0 1"

# 3. sshpass, typed password wrong but default right -> falls back to default
ACCEPT='ts&SK412' HU_PASSWORD='wrongone' run sshpass
chk "sshpass: wrong typed, default still connects" "$rc" "0"

# 4. sshpass, nothing matches -> cannot connect, exit 1
ACCEPT='nomatch-xyz' HU_PASSWORD='wrongone' run sshpass
chk "sshpass: all wrong -> cannot connect" "$rc $(printf '%s' "$out" | grep -c 'cannot connect')" "1 1"

# 5. askpass fallback (no sshpass): default works through ssh's own askpass
ACCEPT='ts&SK412' HU_PASSWORD='' run askpass
chk "askpass: default password used when none given" "$rc $(printf '%s' "$out" | grep -c 'connected to fakecar')" "0 1"

# 6. askpass fallback, typed password correct
ACCEPT='typedsecret' HU_PASSWORD='typedsecret' run askpass
chk "askpass: typed password used" "$rc" "0"

# 7. a known-passwords.txt entry is tried (before the default)
printf 'filesecret\n' > "$T/known-passwords.txt"
ACCEPT='filesecret' HU_PASSWORD='' run sshpass
chk "passwords file: its entry connects" "$rc $(printf '%s' "$out" | grep -c 'connected')" "0 1"
chk "passwords file: run leaks nothing" "$leak" "0"
rm -f "$T/known-passwords.txt"

echo "RESULT: $pass passed, $fail failed"; [ $fail = 0 ]
