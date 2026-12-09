#!/usr/bin/env bash
# Exercise the source CLI and runner outside the checkout. No real emulator.
set -euo pipefail
root=$(cd "$(dirname "$0")/.." && pwd)
work=$(mktemp -d "${TMPDIR:-/tmp}/phase8-dev-test.XXXXXXXX")
trap 'rm -rf "$work"' EXIT
mkdir "$work/bin" "$work/tmp"
cp -R "$root/bin/." "$work/bin/"
cp "$root/scripts/phase8-cart.lua" "$work/bin/phase8-cart.lua"
chmod +x "$work/bin/phase8-cart.lua"
(cd "$root"; printf '#!/usr/bin/env lua\n'; fennel --require-as-include --compile src/cli.fnl) > "$work/bin/phase8"
cp "$root/tests/fixtures/dev/player.mjs" "$work/bin/FAKE08.mjs"
chmod +x "$work/bin/phase8" "$work/bin/FAKE08.mjs"
ln -s FAKE08.mjs "$work/bin/FAKE08"
ln -s "$root/scripts/shrinko8" "$work/bin/shrinko8"
unset PICO8 PHASE8_PLAYER
export PATH="$work/bin:$PATH" FAKE08="$work/bin/FAKE08" TMPDIR="$work/tmp" LC_ALL=C
cd "$work"
node "$root/tests/fixtures/dev/check.mjs"

phase8 --help | grep -F 'phase8 dev [--terminal] [entry]'
phase8 dev --help | grep -F 'Play with Cartty'
phase8 run -h | grep -F 'phase8 run [entry]'
phase8 build --help | grep -F 'phase8 build'
if phase8 dev a b > error 2>&1; then exit 1; else [[ $? == 2 ]]; fi
grep -F 'phase8 dev [--terminal] [entry]' error
if phase8 dev --terminal a b > error 2>&1; then exit 1; else [[ $? == 2 ]]; fi
if phase8 dev --terminal --terminal > error 2>&1; then exit 1; else [[ $? == 2 ]]; fi
if phase8 dev > error 2>&1; then exit 1; else [[ $? == 1 ]]; fi
grep -F 'no phase8.config.lua' error

mkdir -p outer/project/child external
printf 'return {entry="wrong.lua"}\n' > outer/phase8.config.lua
cd outer/project/child
manifest() { printf 'return {entry="%s"}\n' "$1" > ../phase8.config.lua; }
manifest first.lua
printf 'printh("manifest_first")\n' > ../first.lua
export LAUNCH_LOG=$work/manifest-launches
: > "$LAUNCH_LOG"
set -m
phase8 dev > "$work/dev.log" 2>&1 & cli=$!
set +m
cleanup() {
  kill -TERM -- "-$cli" 2>/dev/null || :
  wait "$cli" 2>/dev/null || :
  rm -rf "$work"
}
trap cleanup EXIT
await() {
  local i
  for ((i=0; i<200; i++)); do
    if grep -Fq -- "$1" "$2"; then return; fi
    kill -0 "$cli" 2>/dev/null || break
    sleep 0.1
  done
  printf 'Timed out waiting for %s\n' "$1" >&2
  cat "$work/dev.log" >&2; return 1
}
await manifest_first "$LAUNCH_LOG"
printf 'return {entry=false}\n' > ../phase8.config.lua
await 'entry must be a string' "$work/dev.log"
node -e '
  const fs = require("node:fs"), assert = require("node:assert/strict");
  const player = JSON.parse(fs.readFileSync(process.env.LAUNCH_LOG));
  process.kill(player.pid, 0);
  assert.equal(fs.readFileSync(player.path, "utf8"), player.cart);
'
manifest '../../external/new entry.lua'
await 'entry not found:' "$work/dev.log"
printf 'printh("manifest_second")\n' > "$work/external/new entry.lua"
await manifest_second "$LAUNCH_LOG"
printf 'printh("external_edit")\n' > "$work/external/new entry.lua"
await external_edit "$LAUNCH_LOG"

# An explicit entry overrides that same manifest rather than following it.
mkdir "$work/stage"
phase8-run --dev-build ../first.lua "$work/stage"
grep -Fq manifest_first "$work/stage/game.p8"
printf 'manifest dev integration passed\n'
