#!/usr/bin/env bash
# Type-check every public name without executing console functions on the host.
set -euo pipefail
root=$(cd "$(dirname "$0")/.." && pwd)
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
cd "$work"
grep -E '^[a-z][a-z0-9]*$' "$root/bindings/api.txt" > names
LC_ALL=C sort -cu names
# Lowercasing a user name must not replace a console function, even unused ones.
awk '{ print toupper($0) " = 1" }' names > caps.lua
lua "$root/dist/phase8.lua" caps.lua --lowercase -o folded.lua
lua -e 'local env = {}; assert(loadfile("folded.lua", "t", env))(); for name in io.lines("names") do assert(env[name] == nil, name) end'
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
fennel --globals-only "math,$(paste -sd, names)" --compile "$root/examples/fennel/main.fnl" > main.lua
