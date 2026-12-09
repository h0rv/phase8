#!/usr/bin/env bash
# Real PICO-8 smoke test. No visible window, keyboard input or shared cart data.
set -euo pipefail
repo=$(cd "$(dirname "$0")/.." && pwd -P)
pico=${PICO8:-/Applications/PICO-8.app/Contents/MacOS/pico8}
if [[ ! -x $pico ]]; then echo 'Skip: set PICO8 to an installed PICO-8 executable.'; exit 77; fi
work=$(mktemp -d)
work=$(cd "$work" && pwd -P)
player=
cleanup() {
  if [[ -n $player ]]; then kill "$player" 2>/dev/null || :; wait "$player" 2>/dev/null || :; fi
  rm -rf "$work"
}
trap cleanup EXIT
trap 'exit 130' INT
trap 'exit 143' TERM
mkdir "$work/home" "$work/carts"
cd "$work/carts"
cart() {
  { printf '%s\n' 'pico-8 cartridge // http://www.pico-8.com' 'version 42' '__lua__'; cat; printf '%s\r\n' '__gfx__' '9000000000000000'; } > "$work/clean.p8"
  lua "$repo/scripts/dev-reload.lua" instrument "$work/clean.p8" "$work/carts/$1"
  # Every byte in the non-Lua section, including its original CRLF, survives.
  cmp <(tail -n 2 "$work/clean.p8") <(tail -n 2 "$1")
}
saw() {
  for ((i=0;i<150;i++)); do
    if [[ -f $1 ]] && grep -Fxq "$2" "$1"; then return; fi
    kill -0 "$player" 2>/dev/null || break
    sleep .1
  done
  printf 'missing %s in %s\n' "$2" "$1" >&2
  cat "$work/home/log.txt" "$work/console" >&2 || :
  exit 1
}
cart dev00000001.p8 <<'CART'
local function _init() printh("init1","trace.txt") end
local function _update60()
 if not stepped then
  printh("update60","trace.txt")
  stepped=true
 end
end
local function _draw()
 if not painted then
  printh("draw1:"..sget(0,0),"trace.txt")
  painted=true
 end
end
CART
HOME="$work/home" SDL_VIDEODRIVER=dummy SDL_AUDIODRIVER=dummy "$pico" \
  -home "$work/home" -root_path "$work/carts" -desktop "$work/home" -run dev00000001.p8 > "$work/console" 2>&1 &
player=$!
saw p8ack.txt dev00000001.p8
saw trace.txt init1
saw trace.txt update60
saw trace.txt draw1:9
cart dev00000002.p8 <<'CART'
local advance=flip
printh("loop2","trace.txt")
while true do cls(2) advance() end
CART
saw p8ack.txt dev00000002.p8
saw trace.txt loop2
cart dev00000003.p8 <<'CART'
function _update()
 if not done then printh("update3","trace.txt") done=true end
end
CART
saw p8ack.txt dev00000003.p8
saw trace.txt update3
printf 'same PICO-8 PID %s, three generations:\n' "$player"
cat trace.txt
