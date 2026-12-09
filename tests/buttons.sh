#!/usr/bin/env bash
# Run with mise exec github:JohnnyMorganz/luau-lsp@1.70.1 -- bash tests/buttons.sh
set -euo pipefail
export LC_ALL=C
root=$(cd "$(dirname "$0")/.." && pwd)
work=$(mktemp -d "${TMPDIR:-/tmp}/phase8-buttons.XXXXXXXX")
trap 'rm -rf "$work"' EXIT
work=$(cd "$work" && pwd -P)
mkdir "$work/bin"
ln -s "$root/dist/phase8.lua" "$work/bin/phase8"
export PATH="$work/bin:$root/bin:$PATH"
fail() { printf 'buttons (%s): %s\n' "$ext" "$*" >&2; exit 1; }

# The cartridge gets native console functions, but deliberately no button or screen table.
cat > "$work/driver.lua" <<'LUA'
local calls = {}
local function record(name, ...)
  local call = name
  for i = 1, select('#', ...) do
    local value = select(i, ...)
    assert(type(value) == 'number', name .. ' expected numeric argument')
    call = call .. ':' .. value
  end
  calls[#calls + 1] = call
end
function btn(...) record('btn', ...); return false end
function btnp(...) record('btnp', ...); return false end
function printh(...) record('printh', ...) end
dofile(arg[1])
local actual = table.concat(calls, ',')
assert(actual == 'btn:0,btn:1,btn:2,btn:3,btn:4,btn:5,btn:3,btnp:5:1,printh:4,printh:128,printh:128', actual)
LUA

# Emit idiomatic calls for the frontend. printh tests a free constant outside
# btn/btnp, so rewriting just the arguments of those functions is not enough.
call() {
  local fn=$1; shift
  local IFS=,
  case $ext in
    fnl) IFS=' '; printf '(%s %s)\n' "$fn" "$*" ;;
    moon|yue) printf '%s %s\n' "$fn" "$*" ;;
    *) printf '%s(%s)\n' "$fn" "$*" ;;
  esac
}
source_calls() {
  local field
  for field in left right up down o x; do call btn "button.$field"; done
  call btn 3
  call btnp button.x 1
  call printh button.o
  # Require the declared types as well as the runtime values.
  local field_type
  case $ext in
    ts)   field_type=128 ;;
    tl)   field_type=integer ;;
    luau) field_type=number ;;
    *)    field_type='' ;;
  esac
  for field in width height; do
    if [[ -n $field_type ]]; then
      if [[ $ext == ts ]]; then
        printf 'const %s: %s = screen.%s;\n' "$field" "$field_type" "$field"
      else
        printf 'local %s: %s = screen.%s\n' "$field" "$field_type" "$field"
      fi
      call printh "$field"
    else
      call printh "screen.$field"
    fi
  done
  case $ext in fnl) printf 'nil\n';; moon|yue) printf 'return\n';; esac
}

extract() { awk '/^__lua__$/ {code=1;next} /^__[[:alnum:]_]+__$/ {code=0} code' game.p8; }

for ext in lua fnl moon yue tl ts luau pico.lua p8; do
  mkdir "$work/$ext"; cd "$work/$ext"
  entry=main.$ext
  printf "return {entry='%s'}\n" "$entry" > phase8.config.lua
  case $ext in
    p8) printf '%s\n' 'pico-8 cartridge // http://www.pico-8.com' 'version 42' '__lua__' > "$entry" ;;
    luau) printf '%s\n' '--!strict' > "$entry" ;;
  esac
  source_calls >> "$entry"
  case $ext in
    tl) cp "$root/examples/teal/"{tlconfig.lua,pico8.d.tl} .; tl check "$entry" ;;
    ts) cp "$root/examples/typescript/"{tsconfig.json,pico8.d.ts,package.json,package-lock.json} .
        npm ci --silent --ignore-scripts; ./node_modules/.bin/tsc --noEmit ;;
    luau) cp "$root/examples/luau/darklua.json" .
          luau-lsp analyze --platform=standard --definitions="@pico8=$root/bindings/luau/pico8.d.luau" "$entry" ;;
  esac
  phase8 build
  extract > cart.lua
  if grep -Eq '(^|[^[:alnum:]_])(button|screen)([^[:alnum:]_]|$)|[{}]' cart.lua; then
    fail 'generated Lua still references button or screen or constructs a table'
  fi
  z8lua -E "$work/driver.lua" cart.lua || fail 'incorrect native calls'

  # z8lua is not the PICO-8 player. Check glyphs in the cart text instead.
  case $ext in
    pico.lua|p8)
      glyphs=(⬅️ ➡️ ⬆️ ⬇️ 🅾️ ❎)
      printf 'btn(%s)\n' "${glyphs[@]}" >> "$entry"
      phase8 build; extract > cart.lua
      for glyph in "${glyphs[@]}"; do
        grep -Fq "$glyph" cart.lua || fail "native glyph $glyph was changed"
      done ;;
  esac
done
printf 'Button and screen frontend checks passed.\n'
