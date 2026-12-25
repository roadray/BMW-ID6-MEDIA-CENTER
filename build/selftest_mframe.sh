#!/bin/bash
# Self-test of the optional M frame: the drawing (host build) and mapsvc.sh's choice of player (stand-in player, no car).
cd "$(dirname "$0")/.."; T=$(mktemp -d); trap 'ksh $T/mapsvc.sh stop >/dev/null 2>&1; rm -rf "$T"' EXIT
pass=0 fail=0
designs="m msport toro id8 gold pearl neon aurora ambient ocean sakura star id7 id7live"
chk() { if [ "$2" = "$3" ]; then echo "  ok   $1"; pass=$((pass+1)); else echo "  FAIL $1 (got '$2', want '$3')"; fail=$((fail+1)); fi; }
if command -v clang++ >/dev/null; then
  for m in plain NBT_M_FRAME; do
    clang++ -std=gnu++11 -Wall -Werror -fsanitize=undefined -fsanitize-trap=undefined -DNBT_FRAME_TEST -DNBT_CLUSTER_VIDEO -DNBT_CLUSTER_PROFILE_G30 -D$m -Isrc/aad tests/m_frame_host.cpp -o "$T/h-$m"
  done
  for m in plain $designs; do
    MAP_FRAME=$m "$T/h-$([ $m = plain ] && echo plain || echo NBT_M_FRAME)" "${PPM:-$T/pic}-$m.ppm" > "$T/$m.txt"
    chk "picture $m: map untouched, opaque, in bounds" $? 0; cat "$T/$m.txt"
  done
  chk "original player draws nothing beside the map" "$(grep -c 'side pixels drawn 0,' "$T/plain.txt")" 1
  MAP_FRAME=off "$T/h-NBT_M_FRAME" "$T/off.ppm" > "$T/off.txt"; chk "frame off: the same picture as the original player" "$? $(cmp "$T/off.ppm" "${PPM:-$T/pic}-plain.ppm" && echo same)" "0 same"
  chk "each design draws beside the map" "$(for m in $designs; do cat "$T/$m.txt"; done | grep -c 'side pixels drawn 0,')" 0
  chk "the fourteen designs differ" "$(for m in $designs; do sha256sum < "${PPM:-$T/pic}-$m.ppm"; done | sort -u | wc -l)" 14
else echo "  skipped the drawing (no clang++)"; fi
# mapsvc.sh with stand-ins: ifconfig, and a player that writes down which library it got
mkdir "$T/bin" "$T/d"; printf '#!/bin/sh\necho "inet 160.48.199.119 "\n' > "$T/bin/ifconfig"; chmod +x "$T/bin/ifconfig"; export PATH=$T/bin:$PATH
sed -e "s|^D=.*|D=$T/d|" -e "s|/dev/shmem|$T|g" -e 's|LD_PRELOAD=\$so exec /bin/cat|PLAYER=$so exec sh $D/player|' car/mapsvc.sh > "$T/mapsvc.sh"
printf 'echo "${PLAYER##*/}$MAP_FRAME$MAP_HUD" >> %s/ran\n[ -f %s/crash ] && [ "${PLAYER##*/}" = libmapplayer-m.so ] && kill -SEGV $$\ntrap "exit 0" TERM\nwhile :; do sleep 0.1; done\n' "$T" "$T" > "$T/d/player"
echo x > "$T/d/libmapplayer.so"; now() { sleep 2.5; tail -1 "$T/ran"; }
ksh "$T/mapsvc.sh" start 0 >/dev/null 2>&1;  chk "default: original player" "$(now)" libmapplayer.sooff
ksh "$T/mapsvc.sh" mframe m >/dev/null 2>&1; chk "M file missing: refused" "$?$(now)" 1libmapplayer.sooff
echo x > "$T/d/libmapplayer-m.so"
ksh "$T/mapsvc.sh" mframe m >/dev/null;      chk "m: frame player" "$(now)" libmapplayer-m.som
ksh "$T/mapsvc.sh" mframe id8 >/dev/null;    chk "id8: design handed over" "$(now)" libmapplayer-m.soid8
ksh "$T/mapsvc.sh" mframe nonsense >/dev/null; chk "unknown design refused" "$?$(cat "$T/d/mframe")" 2id8
ksh "$T/mapsvc.sh" mframe toro >/dev/null;   chk "toro: design handed over" "$(now)" libmapplayer-m.sotoro
chk "switching is not taken for a crash" "$(ls "$T/d/mframe" 2>/dev/null | wc -l)" 1
ksh "$T/mapsvc.sh" mframe off >/dev/null;    chk "off: original player" "$(now)" libmapplayer.sooff
ksh "$T/mapsvc.sh" mhud id7 >/dev/null;      chk "HUD instruments alone: no cluster frame" "$(now)" libmapplayer-m.sooffid7
ksh "$T/mapsvc.sh" mframe id8 >/dev/null;    chk "HUD instruments and a cluster frame" "$(now)" libmapplayer-m.soid8id7
ksh "$T/mapsvc.sh" mhud nonsense >/dev/null; chk "unknown HUD choice refused" "$?$(cat "$T/d/mhud")" 2id7
touch "$T/crash"; ksh "$T/mapsvc.sh" mframe m >/dev/null; now >/dev/null
chk "M player crashes: original player by itself" "$(now)" libmapplayer.sooff
chk "M player crashes: both choices are off" "$(ls "$T/d/mframe" "$T/d/mhud" 2>/dev/null | wc -l)" 0
chk "M player crashes: tried only once" "$(tail -2 "$T/ran" | tr '\n' ' ')" "libmapplayer-m.somid7 libmapplayer.sooff "
echo "RESULT: $pass passed, $fail failed"; [ $fail = 0 ]
