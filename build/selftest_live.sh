#!/bin/bash
# Self-test of the moving ID7 frame against a pretended car gateway (no car). About 8 s: the gateways run side by side.
cd "$(dirname "$0")/.."; T=$(mktemp -d); trap 'kill $(jobs -p) 2>/dev/null; rm -rf "$T"' EXIT
pass=0 fail=0
chk() { if [ "$2" = "$3" ]; then echo "  ok   $1"; pass=$((pass+1)); else echo "  FAIL $1 (got '$2', want '$3')"; fail=$((fail+1)); fi; }
A=; echo "int main(){}" > "$T/a.cpp"; for x in address,undefined undefined; do for cc in g++ clang++; do [ -z "$A" ] && command -v $cc >/dev/null && $cc -fsanitize=$x -fno-sanitize-recover=all "$T/a.cpp" -o "$T/a" 2>/dev/null && A="$cc -fsanitize=$x -fno-sanitize-recover=all"; done; done
echo "  built with: ${A:=clang++ -fsanitize=undefined -fsanitize-trap=undefined}"
$A -std=gnu++11 -Wall -Werror -g -DNBT_FRAME_TEST -Isrc tests/live_host.cpp -o "$T/h" -lpthread || exit 1
chk "gateway told from other control units" "$("$T/h" tags)" 1000
chk "drawing: map untouched, bar rises with the value" "$("$T/h" paint ${PPM:-})" "map 0 past 0 rising 1 zero 0 full 1"
for v in "0 0" "88 2400" "176 5600" "250 7000" "255 16383" "-1 -1"; do
  for k in 0 1; do chk "cockpit $((k + 7)), $v: middle of the map free, repeatable, HUD map whole" "$("$T/h" cockpit $v "$T/c$k-${v% *}.ppm" $k)" "middle 0 past 0 alpha 0 repeat 1 hud 1"; done
done
chk "cockpit pictures differ with the values" "$(sha256sum "$T"/c[01]-*.ppm | cut -c1-64 | sort -u | wc -l)" 12
for v in "0 0" "88 2400" "250 7000" "255 16383" "-1 -1"; do for k in id7:replaced id8:replaced bar:kept; do
  chk "HUD ${k%:*}, $v: inside its window, opaque, repeatable, map ${k#*:}" "$("$T/h" hud ${k%:*} $v "$T/u-${k%:*}-${v% *}.ppm")" "outside 0 clear 0 repeat 1 map ${k#*:}"
done; done
chk "HUD pictures differ with the values" "$(sha256sum "$T"/u-*-{0,88,250,-1}.ppm | cut -c1-64 | sort -u | wc -l)" 12
modes="normal chatty silent refuse garbage stops drops"
for m in $modes; do python3 -I tests/fake_gateway.py $m "$T/$m.port" "$T/$m.log" & done; sleep 0.7
runs=
for m in $modes; do "$T/h" read "$(cat "$T/$m.port")" 5000 > "$T/$m.out" 2>&1 & runs="$runs $!"; done
"$T/h" read 1 2500 > "$T/none.out" 2>&1 & runs="$runs $!"
bad=0; for p in $runs; do wait $p || bad=1; done
chk "no crash" $bad 0
end() { tail -1 "$T/$1.out" | cut -d' ' -f3-; }
chk "3500 rpm and 125 km/h: both bars at half" "$(end normal)" "last bars 128 128 state 3"
chk "steady values are not drawn again" "$([ "$(tail -1 "$T/normal.out" | cut -d' ' -f2)" -le 2 ] && echo yes)" yes
chk "receipts, other units, late and split answers" "$(end chatty)" "last bars 128 128 state 3"
chk "no answer: dark" "$(end silent)" "last bars -1 -1 state 2"
chk "refused: dark" "$(end refuse)" "last bars -1 -1 state 2"
chk "nonsense: dark" "$(end garbage)" "last bars -1 -1 state 2"
chk "values stop: dark, not frozen" "$(grep -c 'bars 128 128' "$T/stops.out") $(end stops)" "1 last bars -1 -1 state 2"
chk "connection lost: read again" "$(end drops)" "last bars 128 128 state 3"
chk "no gateway" "$(end none)" "last bars -1 -1 state 1"
chk "only the two read requests are ever sent" "$(cat "$T"/*.log | grep '^1 ' | sort -u | tr '\n' ' ')" "1 f412010c 1 f412010d "
chk "requests per second stay low" "$([ "$(wc -l < "$T/normal.log")" -lt 100 ] && echo yes)" yes
echo "RESULT: $pass passed, $fail failed"; [ $fail = 0 ]
