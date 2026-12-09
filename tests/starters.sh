#!/usr/bin/env bash
# Run each packaged starter from a game directory outside the checkout.
set -euo pipefail
repo=$(cd "$(dirname "$0")/.." && pwd)
cli=${1:?supply the absolute path to the installed phase8}
export PATH="${cli%/*}:$PATH"
for shell in bash zsh fish; do
  script="phase8.$shell"; [[ $shell != zsh ]] || script=_phase8
  "$cli" completions "$shell" | cmp - "$repo/completions/$script"
done
work=$(mktemp -d); trap 'rm -rf "$work"' EXIT
export XDG_DATA_HOME="$work/editor data" PHASE8_PLAYER="$work/player" PHASE8_BALL_DRIVER="$repo/tests/fixtures/ball-driver.lua"
cat > "$PHASE8_PLAYER" <<'SH'
#!/bin/sh
set -eu
awk '/^__lua__\r?$/{code=1;next} /^__[a-z0-9]+__\r?$/{code=0} code' "$1" > played.lua
env -i PATH="$PATH" LC_ALL=C z8lua "$PHASE8_BALL_DRIVER" played.lua
SH
chmod +x "$PHASE8_PLAYER"
for lang in pico8 lua teal fennel moonscript yuescript typescript luau; do
  mkdir "$work/$lang game"; cd "$work/$lang game"
  "$cli" init "$lang"
  if [[ $lang == typescript ]]; then npm ci --no-audit --no-fund; fi
  "$cli" run
  [[ -s played.lua ]]
  printf 'Played %s starter\n' "$lang"
done

mkdir "$work/mouse"; cd "$work/mouse"
cp "$repo"/examples/mouse/{phase8.config.lua,main.fnl} .
"$cli" build
"$cli" game.p8 -o game.lua
lua - game.lua <<'LUA'
local buttons, color, enabled
function poke(address, value) assert(address == 0x5f2d and value == 1); enabled=true end
function cls() end
function stat(id) return ({[32]=10, [33]=25, [34]=buttons})[id] end
function band(a,b) return a & b end
function circfill(x,y,r,c) assert(x==10 and y==25 and r==2); color=c end
dofile(arg[1]); _init(); assert(enabled)
for mask=0,7 do buttons=mask; color=nil; _draw(); assert(color==(mask%2==1 and 8 or 7)) end
LUA
