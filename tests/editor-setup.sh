#!/usr/bin/env bash
# Exercise destination safety and generated declarations using an installed CLI.
set -euo pipefail
cli=${1:?supply the absolute path to the installed phase8}
export PATH="${cli%/*}:$PATH"
work=$(mktemp -d); trap 'rm -rf "$work"' EXIT
export XDG_DATA_HOME="$work/data home"
mkdir "$work/game space"; cd "$work/game space"
reject() { if "$@"; then printf 'unexpected success: %s\n' "$*" >&2; exit 1; fi; }
ln -s missing pico8.d.ts
reject phase8 init typescript
[[ -L pico8.d.ts && ! -e main.ts && ! -e tsconfig.json && ! -e phase8.config.lua ]]
rm pico8.d.ts
printf 'my cart\n' > game.p8
reject phase8 init lua
[[ ! -e main.lua && ! -e phase8.config.lua ]]
rm game.p8
phase8 init luau
ln -s "$work" .vscode
reject phase8 editor
[[ ! -e types && ! -e pico8.d.luau && ! -e "$work/settings.json" ]]
rm .vscode; mkdir .vscode
printf 'my settings\n' > .vscode/settings.json
printf '{}\n' > .luarc.jsonc
asset() { printf 'return {entry="main.luau", assets={{name="%s", file="hero.png"}}}\n' "$1" > phase8.config.lua; }
asset hero
mkdir nested
(cd nested; phase8 editor)
[[ ! -e nested/types ]]
[[ ! -e .luarc.json && -s types/phase8.config.d.lua && -s pico8.d.luau ]]
grep -Fx 'my settings' .vscode/settings.json
grep -F 'hero: number' sprites.d.luau
asset knight
phase8 editor
grep -F 'knight: number' sprites.d.luau
printf '%s\n' '-- hand edited' >> sprites.d.luau
cp sprites.d.luau "$work/custom"
asset player
phase8 editor
cmp "$work/custom" sprites.d.luau
mkdir "$work/fennel"; cd "$work/fennel"; phase8 init fennel
phase8 editor
grep -F ':libraries {:phase8 true}' flsproject.fnl
lua -E -e 'local d = dofile(os.getenv("XDG_DATA_HOME") .. "/fennel-ls/docsets/phase8.lua"); assert(d.button.fields.left.binding == "button.left")'
printf 'Editor installation checks passed.\n'
