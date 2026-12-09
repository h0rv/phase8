#!/usr/bin/env bash
# Source-byte and scope regressions across all native build paths.
set -euo pipefail
root=$(cd "$(dirname "$0")/.." && pwd)
work=$(mktemp -d); trap 'rm -rf "$work"' EXIT
cd "$work"; mkdir bin dev
ln -s "$root/dist/phase8.lua" bin/phase8
ln -s "$root/scripts/shrinko8" bin/shrinko8
export PATH="$PWD/bin:$root/bin:$PATH"
printf '%s\n' 'pico-8 cartridge // http://www.pico-8.com' 'version 42' '__lua__' > header
printf '__gff__\n0200\n' > assets
config() { printf 'return {entry="%s"%s}\n' "$1" "${2:-}" > phase8.config.lua; }
# Both the UTF-8 glyph with its variation selector and a literal P8SCII
# byte must survive verbatim in CRLF source without includes.
source_bytes() {
  printf 'btn(⬅️) // button.left\r\nprinth("\213")\r\n'
  printf 'local t={}\r\nt.button=42\r\n'
  printf 'if (btn(%s)) t.button+=1\r\n' "$1"
  printf 'local button={left=9}\r\nprinth(button.left)\r\n'
}
source_bytes 'button--[[ comment ]]["x"]' > main.pico.lua
{ cat header main.pico.lua assets; } > main.p8
source_bytes '5--[[ comment ]]' > expected.lua
# shellcheck disable=SC2016
printf '#!/bin/sh\ncp "$1" "$CAPTURE"\n' > bin/player; chmod +x bin/player
export CAPTURE="$PWD/played.p8" PHASE8_PLAYER="$PWD/bin/player"
for entry in main.pico.lua main.p8; do
  { cat header expected.lua; if [[ $entry == *.p8 ]]; then cat assets; fi; } > expected.p8
  config "$entry"
  phase8 build; cmp expected.p8 game.p8
  rm game.p8  # run must build from the entry, not play the preceding build.
  phase8 run "$entry"; cmp expected.p8 played.p8
  phase8-run --dev-build "$entry" "$PWD/dev"; cmp expected.p8 dev/game.p8
done
# Expand first: a local declared by an include shadows later parent reads.
printf 'btn(button.x)\nlocal button={left=9}\n' > 'inner file.lua'
printf '#include inner file.lua\n' > nested.lua
printf '#include nested.lua\nprinth(button.left)\nbtn(⬅️)\n' > main.pico.lua
config main.pico.lua
phase8-run --dev-build main.pico.lua "$PWD/dev"
for marker in 'btn(5)' 'printh(button.left)' 'btn(⬅️)'; do grep -Fq "$marker" dev/game.p8; done
# Screen-only input must reach the bridge even without a button or include.
cat > main.pico.lua <<'LUA'
function size() return(screen).width..screen--[[note]]["height"]end
function f(screen) return screen.unknown end
LUA
phase8 build
{ cat header; printf '%s\n' 'function size() return 128 .. 128--[[note]] end' 'function f(screen) return screen.unknown end'; } | cmp - game.p8
# Palette-only input lowers to numbers while preserving native calls and locals.
printf '%s\n' 'color(n)' 'pal(palette.black,(palette)["dark_blue"])' 'local palette={custom=palette.peach}' 'color(palette.custom)' > main.pico.lua
phase8 build
{ cat header; printf '%s\n' 'color(n)' 'pal(0,1)' 'local palette={custom=15}' 'color(palette.custom)'; } | cmp - game.p8
# A game-owned global opts out even for earlier closures, but only by name.
for spec in 'screen button.x 5' 'button screen.width 128' 'palette screen.height 128' 'button palette.dark_gray 5'; do
  read -r owned field value <<< "$spec"
  printf 'function f() return %s.custom,%s end\n%s={}\n' "$owned" "$field" "$owned" > main.pico.lua
  phase8 build
  { cat header; printf 'function f() return %s.custom,%s end\n%s={}\n' "$owned" "$value" "$owned"; } | cmp - game.p8
done
while IFS='|' read -r code message; do
  printf '%s\n' "$code" > main.pico.lua
  if phase8 build > log 2>&1; then printf 'unexpected success: %s\n' "$code" >&2; exit 1; fi
  grep -Fq "$message" log
done <<'CASES'
return palette.Red|unknown palette field: Red
return palette[k]|palette requires a static field name
return palette|namespace, not a value
palette.peach=1|cannot write a palette constant
return palette.orange()|not a table or function
return screen.Width|unknown screen field: Width
return screen[k]|requires a static
return screen|namespace, not a value
screen.height=1|cannot write a screen constant
return screen.width()|not a table or function
return screen.height.x|not a table or function
CASES
# No shrinko8 invocation for comments, strings, glyph identifiers, or a
# field called button. An include inside a long string is not a directive.
config main.pico.lua ',tools={shrinko8="/no-such-shrinko8"}'
printf '%s\n' 'printh([=[' '#include missing.lua' 'button.x screen.width]=])' 'obj.button.x=1 -- button.left' 'obj.screen.height=1 // screen.width' 'printh("screen.height palette.red")' 'obj.palette.red=1 // palette.black' 'btn(⬅️)' > main.pico.lua
phase8 build; cat header main.pico.lua | cmp - game.p8
printf 'Native button, screen, and palette checks passed.\n'
