#!/usr/bin/env bash
# Run with mise exec -- bash tests/to-lua.sh after priming the shrinko8 cache.
set -euo pipefail
export LC_ALL=C UV_OFFLINE=1
root=$(cd "$(dirname "$0")/.." && pwd)
cd "$root"
fixtures=$root/tests/fixtures/to-lua
cli=$root/dist/phase8.lua
shrink=$root/scripts/shrinko8
lua54=$(mise where lua@5.4.9)/bin/lua
lua55=$(mise where lua@5.5.1)/bin/lua
work=$(mktemp -d "${TMPDIR:-/tmp}/phase8-to-lua.XXXXXXXX")
trap 'rm -rf "$work"' EXIT
cd "$work"
fail() { printf 'ERROR: %s\n' "$*" >&2; exit 1; }
phase8() { "$lua54" -E "$cli" "$@"; }

phase8 "$root/examples/pico8/ball.p8" -o ball.lua
phase8 --to-lua "$fixtures/operators.lua" -o operators.out.lua
cp "$fixtures/operators.lua" operators.pico.lua
phase8 operators.pico.lua -o inferred.lua
phase8 "$fixtures/sections.p8" -o sections.lua
phase8 "$fixtures/sections.p8" > stdout.lua
cmp sections.lua stdout.lua
phase8 "$fixtures/sections.p8" -o - > stdout.lua
[[ ! -e ./- ]] || fail 'created a literal file named -'
cmp sections.lua stdout.lua
phase8 "$root/examples/lua/main.lua" -o forward.lua
phase8 "$root/examples/lua/main.lua" > stdout.lua
cmp forward.lua stdout.lua
printf '42\n' > sections.expected
for asset in 123456789abcdef0 0123456789abcdef; do
  if grep -Fq "$asset" sections.lua; then fail 'asset data leaked into Lua'; fi
done
for host in "$lua54" "$lua55"; do
  "$host" -E -e 'abs = math.abs' "$root/tests/fixtures/ball-driver.lua" ball.lua
  for out in operators.out.lua inferred.lua; do
    "$host" -E "$out" > operators.stdout
    diff -u "$fixtures/operators.stdout" operators.stdout
  done
  "$host" -E sections.lua > sections.stdout
  diff -u sections.expected sections.stdout
done

# Exercise the packaged code, not just the intermediate compiler output.
phase8 ball.lua -o compiled.lua
"$shrink" compiled.lua ball.p8 --lint --count --minify-safe-only
"$shrink" ball.p8 packaged.lua
env -i PATH="$PATH" LC_ALL=C z8lua "$root/tests/fixtures/ball-driver.lua" packaged.lua

# A valid top-level statement should survive conversion but not run until loaded.
printf '%s\n' 'local f = assert(io.open("executed", "w"))' 'f:close()' > effect.lua
phase8 effect.lua -o effect.out.lua --to-lua
[[ ! -e executed ]] || fail 'conversion executed its input'
"$lua54" -E effect.out.lua
[[ -f executed ]] || fail 'conversion discarded the input side effect'

printf 'keep existing output\n' > original
reject() {
  cp original destination.lua
  if phase8 "$@" -o destination.lua 2> diagnostic; then fail "accepted $*"; fi
  [[ -s diagnostic ]] || fail "no diagnostic for $*"
  cmp original destination.lua || fail "overwrote destination on error for $1"
}
cp "$root/assets/lua_pico_8.png" image.p8.png
printf 'local x = 8 >>> 1\n' > unsupported.pico.lua
printf 'print(42)\n' > included.lua
printf '#include included.lua\n' > include.lua
reject --no-bundle "$fixtures/sections.p8"
reject image.p8.png
grep -iq 'png' diagnostic || fail 'PNG diagnostic did not identify the input'
reject unsupported.pico.lua
reject --to-lua include.lua
printf 'to-lua CLI integration tests passed.\n'
