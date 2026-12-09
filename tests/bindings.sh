#!/usr/bin/env bash
# Check inventory names in TypeScript, Teal and the LuaLS declaration file.
set -euo pipefail
root=$(cd "$(dirname "$0")/.." && pwd)
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
cd "$work"
grep -E '^[a-z][a-z0-9]*$' "$root/bindings/api.txt" > names
LC_ALL=C sort -cu names
# Lowercasing a user name must not replace a console function, even unused ones.
awk '{ print toupper($0) " = " NR } END { print "FOLDCONTROL = 0" }' names > caps.lua
lua "$root/dist/phase8.lua" caps.lua --lowercase -o folded.lua
lua -e '
  local env, assigned = {}, {}
  assert(loadfile("folded.lua", "t", env))()
  assert(env.foldcontrol == 0, "lowercase was not applied")
  for _, value in pairs(env) do assigned[value] = true end
  local i = 0
  for name in io.lines("names") do
    i = i + 1
    assert(env[name] == nil and assigned[i], name)
  end'
cp "$root/examples/typescript/"{tsconfig.json,package.json,package-lock.json,pico8.d.ts} .
cp "$root/examples/teal/"{pico8.d.tl,tlconfig.lua} .
while read -r name; do
  sym=$name
  [[ $sym != yield ]] || sym=pico8Yield
  printf 'type Api_%s = typeof %s;\n' "$name" "$sym" >> main.ts
  printf 'do local _fn = %s end\n' "$name" >> main.tl
  grep -Eq "^function $name\\(" "$root/bindings/lua/pico8.lua"
done < names
npm ci --silent --ignore-scripts
npx --no-install tstl
tl check main.tl
fennel --globals-only "math,palette,$(paste -sd, names)" --compile "$root/examples/fennel/main.fnl" > main.lua
