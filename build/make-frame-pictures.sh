#!/bin/bash
# Draws every design of src/ours/m_frame.hpp with the program's own code: windows/frames.png (side bars for the practice
# mode), docs/images/frames-test.png (overview) and the picture inside docs/mockups/cluster-frames.html.
cd "$(dirname "$0")/.."; T=$(mktemp -d); trap 'rm -rf "$T"' EXIT; set -e
N="m msport toro id8 gold pearl neon aurora ambient ocean sakura star id7 id7live"
clang++ -std=gnu++11 -Wall -Werror -fsanitize=undefined -fsanitize-trap=undefined -DNBT_FRAME_TEST -DNBT_CLUSTER_VIDEO -DNBT_CLUSTER_PROFILE_G30 -DNBT_M_FRAME -Isrc/aad tests/m_frame_host.cpp -o "$T/h"
for m in $N; do MAP_FRAME=$m "$T/h" "$T/$m.ppm" > /dev/null; done
python3 -I - "$T" $N <<'PY'
import sys, zlib, struct, base64, re
T, names, W, H = sys.argv[1], sys.argv[2:], 620, 313
def chunk(t, d): return struct.pack('>I', len(d)) + t + d + struct.pack('>I', zlib.crc32(t + d))
def png(rows): return (b'\x89PNG\r\n\x1a\n' + chunk(b'IHDR', struct.pack('>IIBBBBB', len(rows[0]) // 3, len(rows), 8, 2, 0, 0, 0))
                       + chunk(b'IDAT', zlib.compress(b''.join(b'\0' + r for r in rows), 9)) + chunk(b'IEND', b''))
pics = [open(f'{T}/{n}.ppm', 'rb').read()[-W * H * 3:] for n in names]
row = lambda p, y: p[y * W * 3:(y + 1) * W * 3]
bars = png([row(p, y)[:147] + row(p, y)[-147:] for p in pics for y in range(H)])
open('windows/frames.png', 'wb').write(bars)
out = []
for k in range(0, len(pics), 7):
    for y in range(H):
        r = b''.join(row(p, y)[:60 * 3] + row(p, y)[-60 * 3:] + b'\x50' * 24 for p in pics[k:k + 7]).ljust(7 * 128 * 3, b'\x50'); out.append(b''.join(r[i:i + 3] * 2 for i in range(0, len(r), 3)))
        out.append(out[-1])
    out += [b'\x50' * len(out[0])] * 8
open('docs/images/frames-test.png', 'wb').write(png(out))
f = 'docs/mockups/cluster-frames.html'; s = open(f, newline='', encoding='utf-8').read()
s, n = re.subn(r"const BARS = '[^']*'", "const BARS = 'data:image/png;base64," + base64.b64encode(bars).decode() + "'", s)
assert n == 1; open(f, 'w', newline='', encoding='utf-8').write(s)
PY
