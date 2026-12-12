#!/bin/bash
# E tests of context7local. Each case names the spec id of README "Specification".
# Usage: tests/run.sh   (exit 0 = all pass)
set -uo pipefail
BIN="$(cd "$(dirname "$0")/.." && pwd)/bin/context7local"
W=$(cd "$(mktemp -d "${TMPDIR:-/tmp}/ctx7test.XXXXXX")" && pwd); trap 'rm -rf "$W"' EXIT
S="$W/src"; O="$W/out"; fails=0; n=0
ok()   { n=$((n+1)); echo "[OK] $1"; }
bad()  { n=$((n+1)); fails=$((fails+1)); echo "[FAILED] $1"; }
has()  { if grep -qF -- "$3" "$2" 2>/dev/null; then ok "$1"; else bad "$1: no '$3' in $2"; fi; }
hasnt(){ if [[ -f "$2" ]] && ! grep -qF -- "$3" "$2"; then ok "$1"; else bad "$1: '$3' in $2 (or no file)"; fi; }
exists(){ if [[ -e "$2" ]]; then ok "$1"; else bad "$1: no $2"; fi; }
absent(){ if [[ ! -e "$2" ]]; then ok "$1"; else bad "$1: $2 exists"; fi; }
sync() { "$BIN" sync --source-dir "$S" --output-dir "$O" "$@" >/dev/null || bad "sync exit code"; }
pkg()  { mkdir -p "$1/src"; printf 'description = "%s"\n' "${2:-a package}" > "$1/$(basename "$1").nimble"; }

pkg "$S/lib-a" "first library"
cat > "$S/lib-a/src/a.nim" <<'NIM'
## proc notReal*(x: int)
import std/json
export json, 
  tables
type
  Colour* = enum  ## a colour
    red, green   # two
    blue = "b"
  Hidden = object
    secret*: int
  Point*[T] = object
    x*, y*: T
    inner: int
    case kind*: Colour
    of red: r*: int
    else: discard
  Id* = distinct string
  Alias* = seq[Point[int]]
  Callback* = proc (a: int,
                    b: string): bool {.gcsafe.}
type Single* = ref object
  n*: int
const
  Limit* = 10
  Private = 3
  Text* = "ああああああああああああああああああああああああああああああああああああああああああああああああああああああああああああああああああああああ"
proc short*(x: int): int {.raises: [].} = x + 1
proc long*(a: int, sep = '=', name = "=(",
           b: string,
           c = 3): seq[string]
          {.raises: [].} =
  result = @[]
func `==`*(a, b: Id): bool {.borrow.}
proc forward*(x: int)
proc hidden(x: int) = discard
proc gen*[T: int or
    string](x: T) = discard
let text = """
proc inString*(x: int) =
""" & $Limit & """
proc inString*(y: int) =
"""
proc afterString*() = discard
when defined(js):
  proc branch*(x: cint): cint = x
iterator items*(p: Point[int]): int = yield p.x
NIM
sync
A="$O/lib-a.md"
# SPEC: CTX-01 — a declaration is one line and complete, its body is not kept
has CTX-01 "$A" 'proc short*(x: int): int {.raises: [].}'
hasnt CTX-01 "$A" 'x + 1'
has CTX-01 "$A" "proc long*(a: int, sep = '=', name = \"=(\", b: string, c = 3): seq[string] {.raises: [].}"
has CTX-01 "$A" 'proc gen*[T: int or string](x: T)'
has CTX-01 "$A" 'func `==`*(a, b: Id): bool {.borrow.}'
has CTX-01 "$A" 'proc forward*(x: int)'
has CTX-01 "$A" 'proc branch*(x: cint): cint'
has CTX-01 "$A" 'iterator items*(p: Point[int]): int'
hasnt CTX-01 "$A" 'hidden'
hasnt CTX-01 "$A" 'inString'
has CTX-01 "$A" 'proc afterString*()'
hasnt CTX-01 "$A" 'notReal'
# SPEC: CTX-02 — types come with what a caller can name: enum values, exported fields
has CTX-02 "$A" 'Colour* = enum'
has CTX-02 "$A" 'red, green'
has CTX-02 "$A" 'blue = "b"'
has CTX-02 "$A" 'Point*[T] = object'
has CTX-02 "$A" 'x*, y*: T'
has CTX-02 "$A" 'case kind*: Colour'
has CTX-02 "$A" 'r*: int'
hasnt CTX-02 "$A" 'inner'
hasnt CTX-02 "$A" 'secret'
has CTX-02 "$A" 'Id* = distinct string'
has CTX-02 "$A" 'Alias* = seq[Point[int]]'
has CTX-02 "$A" 'Callback* = proc (a: int, b: string): bool {.gcsafe.}'
has CTX-02 "$A" 'Single* = ref object'
has CTX-02 "$A" 'n*: int'
# SPEC: CTX-03 — exported constants and re-exported modules
has CTX-03 "$A" 'Limit* = 10'
hasnt CTX-03 "$A" 'Private'
if grep -F 'Text*' "$A" | iconv -f UTF-8 -t UTF-8 >/dev/null 2>&1; then ok CTX-03; else bad 'CTX-03: a long value is cut inside a character'; fi
has CTX-03 "$A" 'export json, tables'

# SPEC: CTX-04 — nested packages are found; tests, examples and vendored copies are not
pkg "$S/group/inner"; echo 'proc inner*() = discard' > "$S/group/inner/src/i.nim"
pkg "$S/lib-a/sub/deep"; echo 'proc deep*() = discard' > "$S/lib-a/sub/deep/src/d.nim"
pkg "$S/lib-a/examples/demo"; echo 'proc demo*() = discard' > "$S/lib-a/examples/demo/src/d.nim"
pkg "$S/lib-a/vendor/third"; echo 'proc third*() = discard' > "$S/lib-a/vendor/third/src/t.nim"
pkg "$S/flat"; rmdir "$S/flat/src"; echo 'proc flatOne*() = discard' > "$S/flat/flat.nim"; mkdir "$S/flat/tests"; echo 'proc t*() = discard' > "$S/flat/tests/t.nim"
# SPEC: CTX-05 — two packages of one name: the shallower keeps it, the other is <parent>-<name>
pkg "$S/group/lib-a"; echo 'proc other*() = discard' > "$S/group/lib-a/src/o.nim"
# A directory named after a language is called by its parent
pkg "$S/shop/nim"; echo 'proc buy*() = discard' > "$S/shop/nim/src/s.nim"
# (names that differ only in case are one file on some file systems)
pkg "$S/group/Flat"; echo 'proc cased*() = discard' > "$S/group/Flat/src/c.nim"
# SPEC: CTX-06 — a second working copy (jj workspace, git worktree) is not a package
pkg "$S/lib-a-ws"; echo 'proc ws*() = discard' > "$S/lib-a-ws/src/w.nim"; mkdir "$S/lib-a-ws/.jj"; echo ../lib-a/.jj/repo > "$S/lib-a-ws/.jj/repo"
pkg "$S/lib-a-wt"; echo 'proc wt*() = discard' > "$S/lib-a-wt/src/w.nim"; echo 'gitdir: /x/.git/worktrees/wt' > "$S/lib-a-wt/.git"
sync
has CTX-04 "$O/inner.md" 'proc inner*()'
has CTX-04 "$O/deep.md" 'proc deep*()'
has CTX-04 "$O/flat.md" 'proc flatOne*()'
hasnt CTX-04 "$O/flat.md" 'proc t*()'
absent CTX-04 "$O/demo.md"; absent CTX-04 "$O/third.md"
has CTX-05 "$O/lib-a.md" 'proc short*'
has CTX-05 "$O/group-lib-a.md" 'proc other*()'; has CTX-05 "$O/shop.md" 'proc buy*()'
has CTX-05 "$O/group-Flat.md" 'proc cased*()'; has CTX-05 "$O/flat.md" 'flatOne'
absent CTX-06 "$O/lib-a-ws.md"; absent CTX-06 "$O/lib-a-wt.md"
has CTX-06 "$O/lib-a.md" "Source: $S/lib-a"

# SPEC: CTX-07 — a first extraction is not a change; a moved line is not; the rest is recorded
absent CTX-07 "$O/.changes/lib-a.md"
touch_later() { touch -t "$(date -v+2M +%Y%m%d%H%M 2>/dev/null || date -d '+2 min' +%Y%m%d%H%M)" "$1"; }
{ echo; cat "$S/lib-a/src/a.nim"; } > "$W/t" && cp "$W/t" "$S/lib-a/src/a.nim"; touch_later "$S/lib-a/src/a.nim"; sync
absent CTX-07 "$O/.changes/lib-a.md"
sed 's/proc short\*(x: int)/proc short*(x: int64)/; s/red, green/red, green, black/' "$S/lib-a/src/a.nim" > "$W/t" && cp "$W/t" "$S/lib-a/src/a.nim"; touch_later "$S/lib-a/src/a.nim"; sync
L="$O/.changes/lib-a.md"
has CTX-07 "$L" '-a.nim: proc short*(x: int): int {.raises: [].}'
has CTX-07 "$L" '+a.nim: proc short*(x: int64): int {.raises: [].}'
has CTX-07 "$L" '+a.nim: Colour: red, green, black'
hasnt CTX-07 "$L" 'long'

# SPEC: CTX-08 — changes --for names only the packages a project depends on, and tells breaking ones
mkdir -p "$S/app/src" "$S/app2/src"; echo 'switch("path", "../lib-a/src")' > "$S/app/config.nims"; echo '--path:"../lib-a-ws/src"' > "$S/app2/nim.cfg"
"$BIN" changes --output-dir "$O" --for "$S/app" > "$W/c1"; has CTX-08 "$W/c1" 'lib-a'; has CTX-08 "$W/c1" 'removed or changed'
"$BIN" changes --output-dir "$O" --for "$S/app2" > "$W/c2"
if [[ -s "$W/c2" ]]; then bad "CTX-08: app2 does not depend on lib-a"; else ok CTX-08; fi
"$BIN" changes lib-a --output-dir "$O" > "$W/c3"; has CTX-08 "$W/c3" '+a.nim: proc short*(x: int64)'

# SPEC: CTX-09 — a package that is gone is set aside, not left as if current; others' files stay
rm -r "$S/group/inner"; echo '# by hand' > "$O/notes.md"
printf '# far (nim) — API Reference\nSource: /elsewhere/far\n' > "$O/far.md"
sync
absent CTX-09 "$O/inner.md"; exists CTX-09 "$O/.stale/inner.md"; exists CTX-09 "$O/notes.md"; exists CTX-09 "$O/far.md"

# SPEC: CTX-10 — a removed source file is noticed though no file is newer
echo 'proc gone*() = discard' > "$S/lib-a/src/g.nim"; touch_later "$S/lib-a/src/g.nim"; sync; has CTX-10 "$O/lib-a.md" 'proc gone*()'
rm "$S/lib-a/src/g.nim"; sync; hasnt CTX-10 "$O/lib-a.md" 'proc gone*()'
has CTX-10 "$L" '-g.nim: proc gone*()'

# SPEC: CTX-11 — one sync at a time; an abandoned lock does not block for ever
mkdir "$O/.lock"; echo 'proc late*() = discard' > "$S/lib-a/src/l.nim"
"$BIN" sync --source-dir "$S" --output-dir "$O" > "$W/l" 2>&1; has CTX-11 "$W/l" 'another sync'
hasnt CTX-11 "$O/lib-a.md" 'late'
touch -t 202001010000 "$O/.lock"; sync; has CTX-11 "$O/lib-a.md" 'proc late*()'; absent CTX-11 "$O/.lock"

# SPEC: CTX-12 — several source trees in one run share one set of names
mkdir -p "$W/src2"; pkg "$W/src2/far-lib"; echo 'proc farOne*() = discard' > "$W/src2/far-lib/src/f.nim"
sync --source-dir "$W/src2" --exclude 'sub/*'
has CTX-12 "$O/far-lib.md" 'proc farOne*()'; exists CTX-12 "$O/lib-a.md"; absent CTX-12 "$O/deep.md"

# SPEC: CTX-13 — the language is told the same way every time, also from many build files or none
mkdir -p "$W/src3/many/src" "$W/src3/bare/src/bare"
for i in $(seq 1 3000); do : > "$W/src3/many/a-rather-long-build-file-name-to-fill-the-pipe-$i.nimble"; done
echo 'proc manyOne*() = discard' > "$W/src3/many/src/m.nim"; echo 'proc bareOne*() = discard' > "$W/src3/bare/src/bare/b.nim"
mkdir -p "$W/src3/pyone/pyone"; : > "$W/src3/pyone/Makefile"; : > "$W/src3/pyone/pyproject.toml"; echo 'def py_one(x):' > "$W/src3/pyone/pyone/a.py"
"$BIN" sync --source-dir "$W/src3" --output-dir "$W/out3" > /dev/null
has CTX-13 "$W/out3/many.md" 'proc manyOne*()'; has CTX-13 "$W/out3/bare.md" 'proc bareOne*()'; has CTX-13 "$W/out3/pyone.md" 'def py_one(x)'

echo "$n checks, $fails failed"; [[ $fails -eq 0 ]]
