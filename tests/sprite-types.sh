#!/usr/bin/env bash
# Run under mise with lua-language-server and luau-lsp on PATH. No player needed.
set -euo pipefail
export LC_ALL=C
root=$(cd "$(dirname "$0")/.." && pwd)
work=$(mktemp -d "${TMPDIR:-/tmp}/phase8-sprite-types.XXXXXXXX")
trap 'rm -rf "$work"' EXIT
work=$(cd "$work" && pwd -P)
fail() { printf 'sprite-types: %s\n' "$*" >&2; exit 1; }
for tool in lua-language-server luau-lsp fennel-ls tl npm fennel moonc yue darklua z8lua; do
  command -v "$tool" >/dev/null || fail "missing $tool"
done

# Use this checkout's CLI and helpers rather than a global phase8 install.
mkdir "$work/bin"
ln -s "$root/bin/"* "$work/bin/"
ln -s "$root/scripts" "$root/bindings" "$work/"
(cd "$root"; printf '#!/usr/bin/env lua\n'; fennel --require-as-include --compile src/cli.fnl) > "$work/bin/phase8"
chmod +x "$work/bin/phase8"
export PATH="$work/bin:$PATH"

# Each clean project has the same two 16x16 chests and one knight. Change
# only the manifest entry and game syntax; do not pass a language to types.
project() {
  mkdir "$work/$1"
  cd "$work/$1"
  cp "$root/examples/kenney-assets/"{hero,tiles}.png .
  cat > phase8.config.lua <<EOF
return {entry = 'main.$1', assets = {
  {name = 'tiles', file = 'tiles.png', region = {96, 112, 32, 16}, tile = 16},
  {name = 'hero', file = 'hero.png'},
}}
EOF
}

# Run the packaged PICO-8 code. The two 2x2 chests start at 0 and 2,
# then the knight at 4. In particular, TS array index 0 must not read nil.
cart() {
  phase8 build
  awk '/^__lua__$/ {code=1; next} /^__[[:alnum:]_]+__$/ {code=0} code' game.p8 > "$work/cart.lua"
  z8lua -E "$work/driver.lua" "$work/cart.lua"
}
cat > "$work/driver.lua" <<'LUA'
local drawn, sound, song = false, false, false
function spr(id, x, y) assert(id == 4 and x == 0 and y == 2); drawn = true end
function sfx(id) assert(id == 0); sound = true; return 0 end
function music(id) assert(id == 0); song = true end
dofile(arg[1])
assert(drawn and sound and song, 'cart did not call spr, sfx and music')
LUA

# A negative case must fail for the misspelled name, not just exit nonzero.
typo() {
  local file=$1 from=$2 to=$3
  shift 3
  sed "s/$from/$to/" "$file" > "$work/typo"
  mv "$work/typo" "$file"
  if "$@" > "$work/diagnostic" 2>&1; then fail "$*: accepted $to"; fi
  grep -F "$to" "$work/diagnostic" >/dev/null || { cat "$work/diagnostic" >&2; fail "missing $to diagnostic"; }
}
lua_source() { printf '%s\n' 'spr(sprites.hero, sprites.tiles[1], sprites.tiles[2])' 'sfx(0)' 'music(0)'; }

project lua
lua_source > main.lua
mkdir types
cp "$root/bindings/lua/pico8.lua" types/
printf '%s\n' '{"workspace.library":["./types"],"runtime.version":"Lua 5.2","runtime.builtin":{"basic":"disable"}}' > .luarc.json
if phase8 types main.lua > "$work/out" 2>&1; then fail 'types accepted an explicit entry'; fi
phase8 types > types/sprites.lua
luals() { lua-language-server --check="$PWD" --check_format=pretty --checklevel=Warning --logpath="$work/luals"; }
luals
cart
typo main.lua hero herro luals

# Check the manifest itself with the same LuaLS library users can download.
mkdir -p "$work/config/types"
cd "$work/config"
cp "$root/bindings/lua/phase8.config.d.lua" types/
printf '%s\n' '{"workspace.library":["./types"],"diagnostics.groupFileStatus":{"type-check":"Any"}}' > .luarc.json
{ printf '%s\n' '---@type Phase8Config'; cat "$root/examples/kenney-assets/phase8.config.lua"; } > phase8.config.lua
luals
printf '%s\n' '---@type Phase8Config' 'return { entry = false }' > phase8.config.lua
if luals > "$work/manifest-diagnostic" 2>&1; then fail 'LuaLS accepted a boolean entry'; fi
grep -Ei 'boolean|false' "$work/manifest-diagnostic" >/dev/null || fail 'missing entry type diagnostic'

project luau
cp "$root/examples/luau/darklua.json" .
{ printf '%s\n' '--!strict'; lua_source; } > main.luau
phase8 types > sprites.d.luau
analyze() { luau-lsp analyze --platform=standard --definitions="@pico8=$root/bindings/luau/pico8.d.luau" --definitions=@sprites=sprites.d.luau main.luau; }
analyze
luau-lsp analyze --platform=standard --definitions="@pico8=$root/bindings/luau/pico8.d.luau" "$root/bindings/luau/check.luau"
cart
typo main.luau hero herro analyze

project ts
cp "$root/examples/typescript/"{package.json,package-lock.json,tsconfig.json,pico8.d.ts} .
# The example uses an explicit files list, so opt in to the generated ambient declarations.
node -e 'const fs=require("fs"), c=require("./tsconfig.json"); c.files.push("sprites.d.ts"); fs.writeFileSync("tsconfig.json",JSON.stringify(c))'
printf '%s\n' 'spr(sprites.hero, sprites.tiles[0], sprites.tiles[1]);' 'sfx(0);' 'music(0);' > main.ts
npm ci --silent --ignore-scripts
phase8 types > sprites.d.ts
./node_modules/.bin/tsc --noEmit
cart
typo main.ts hero herro ./node_modules/.bin/tsc --noEmit

project tl
cp "$root/examples/teal/pico8.d.tl" .
lua_source > main.tl
# Teal loads one global environment. Combine the shipped and generated declarations.
phase8 types > sprites.d.tl
cat pico8.d.tl sprites.d.tl > game.d.tl
printf '%s\n' 'return {global_env_def="game"}' > tlconfig.lua
tl check main.tl
cart
typo main.tl hero herro tl check main.tl

project fnl
printf '%s\n' '(spr sprites.hero (. sprites.tiles 1) (. sprites.tiles 2))' '(sfx 0)' '(music 0)' 'nil' > main.fnl
phase8 types > flsproject.fnl
[[ -s flsproject.fnl ]] || fail 'no Fennel language server project'
fennel-ls --lint main.fnl
cart
# Fennel checks globals, not table fields.
typo main.fnl sprites spites fennel-ls --lint main.fnl

# MoonScript and YueScript have no sprite field checker. Exercise their
# compilers and runtime rather than treating a successful parse as a type check.
for ext in moon yue; do
  project "$ext"
  printf '%s\n' 'spr sprites.hero, sprites.tiles[1], sprites.tiles[2]' 'sfx 0' 'music 0' 'return' > "main.$ext"
  phase8 types > sprites.lua
  [[ -s sprites.lua ]] || fail "no declarations for $ext"
  luac -p sprites.lua
  cart
done
printf 'Sprite frontend checks passed.\n'
