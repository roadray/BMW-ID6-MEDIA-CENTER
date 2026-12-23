#!/bin/bash
# The Korean build's own guidance tests plus the map hand-over tests, on hudnav/src, against a fake cluster on this computer.
# Every test runs in its own process, a few at a time (each has its own ports and folders; the map tests share one folder: one by one).
# Not here: ProbeTest (libcpprobe.so is st1ng/src/probe.cpp, unchanged.
H=$(cd "$(dirname "$0")/.." && pwd); D=$(mktemp -d); trap 'rm -rf "$D"' EXIT; cp -r "$H/src" "$H/tests" "$D/"; mkdir "$D/plugin"; cd "$D" || exit 1
python3 - <<'PY'
import glob   # Linux instead of the Mac these were written for: in this copy only
r = open('src/rghook.c').read(); open('src/rghook.c', 'w').write(r.replace('0x301', '(01 | 0100 | 01000)'))
for t in glob.glob('tests/*.py'):
    s = open(t).read()
    s = s.replace("'clang', '-w', ", "'clang', '-w', '-D__stdinp=stdin', '-D__stdoutp=stdout', ").replace("0x601 /* O_WRONLY|O_CREAT|O_TRUNC */", "(01 | 0100 | 01000)")
    open(t, 'w').write(s)
PY
mkdir shm; sed -i "s|/dev/shmem|$D/shm|g" src/* tests/*.py   # no root needed
export PYTHONPATH=$D/tests:$D
python3 - > ids <<'PY'
import glob, os, unittest
def walk(s):
    for t in s:
        if isinstance(t, unittest.TestSuite): yield from walk(t)
        else: yield t.id()
seen = set()
for f in sorted(glob.glob('tests/test_*.py')):
    m = os.path.basename(f)[:-3]
    for i in walk(unittest.defaultTestLoader.loadTestsFromName(m)):
        if i.startswith(m + '.') and '.ProbeTest.' not in i and i not in seen: seen.add(i); print(i)
PY
one() { if timeout 100 python3 -m unittest "$1" > "o.$1" 2>&1; then if grep -q skipped "o.$1"; then echo "SKIP $1"; else echo "ok $1"; fi
        else echo "FAIL $1: $(grep -E 'Error|error:' "o.$1" | tail -1 | cut -c1-300)"; fi; }
export -f one
grep -v '^test_mapmode' ids | grep -E "${ONLY:-.}" | xargs -P "${JOBS:-12}" -I{} bash -c 'one {}' > res
[ -n "$ONLY" ] || grep '^test_mapmode' ids | while read -r i; do one "$i"; done > resmap   # after the others: timing
cat res resmap 2>/dev/null | grep -v '^ok'; echo "RESULT: $(cat res resmap 2>/dev/null | grep -c '^ok') passed, $(cat res resmap 2>/dev/null | grep -c '^FAIL') failed, $(cat res resmap 2>/dev/null | grep -c '^SKIP') skipped of $(wc -l < ids)"
! cat res resmap 2>/dev/null | grep -q '^FAIL'
