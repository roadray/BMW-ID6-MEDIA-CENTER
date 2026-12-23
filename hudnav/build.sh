#!/bin/bash
# Builds hudnav/librghook-g30.so: the arrow sender for G-series clusters (see hudnav/README.md). Needs clang and ld.lld.
# Same flags as st1ng/build.sh (librghook-kombi.so) and -DG30_CC as the Korean build.
set -e
cd "$(dirname "$0")"; T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
A=(-target armv7-none-eabi -march=armv7-a -mfloat-abi=soft -ffreestanding -fPIC -Os -mno-unaligned-access -DG30_CC)
LD=(ld.lld -shared -z max-page-size=4096 -z common-page-size=4096 -z norelro -z noseparate-code --no-rosegment --hash-style=sysv --no-eh-frame-hdr -z nognustack --allow-shlib-undefined)
echo > "$T/e.c"; clang "${A[@]}" -c "$T/e.c" -o "$T/e.o"; "${LD[@]}" -soname libc.so.3 -o "$T/libc.so.3" "$T/e.o"
clang "${A[@]}" -fno-exceptions -fno-rtti -nostdlib -Wno-everything -c src/rgkombi.cpp -o "$T/rgkombi.o"
clang "${A[@]}" -DRGHOOK_KOMBI -Wno-incompatible-library-redeclaration -Wno-builtin-requires-header -c src/rghook.c -o "$T/rghook.o"
"${LD[@]}" --allow-multiple-definition -soname librghook.so -o "${1:-librghook-g30.so}" "$T/rghook.o" "$T/rgkombi.o" -L"$T" -l:libc.so.3
