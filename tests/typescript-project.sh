#!/usr/bin/env bash
# Run with mise exec -- bash tests/typescript-project.sh.
set -euo pipefail
export LC_ALL=C
root=$(cd "$(dirname "$0")/.." && pwd)
work=$(mktemp -d "${TMPDIR:-/tmp}/phase8-typescript.XXXXXXXX")
trap 'rm -rf "$work"' EXIT
fail() { printf 'FAIL: %s\n' "$*" >&2; exit 1; }

workspace="$work/workspace"
project="$workspace/game project"
mkdir -p "$work/bin" "$project"/{src/game,src/shared,unrelated/child,tools}
ln -s "$root/dist/phase8.lua" "$work/bin/phase8"
ln -s "$root/bin/phase8-run" "$work/bin/phase8-run"

# Install the starter's pinned dependencies once, reusing npm's normal cache.
cd "$project"
cp "$root/examples/typescript/"{package.json,package-lock.json} .
npm ci --ignore-scripts --no-audit --no-fund
export NO_NPM_LOG="$work/unexpected-installs"
cat > "$work/bin/npm" <<'SH'
#!/bin/sh
printf '%s\n' "$0" >> "$NO_NPM_LOG"
exit 99
SH
chmod +x "$work/bin/npm"
ln -s npm "$work/bin/npx"
export PATH="$work/bin:$PATH" npm_config_offline=true

manifest() {
  printf 'return {entry="src/game/main.ts", output="dist/cart.p8", %s}\n' "${1:-}" > phase8.config.lua
}
manifest
cat > tsconfig.json <<'JSON'
{
  "compilerOptions": {"rootDir": ".", "strict": true, "noEmitOnError": true, "types": [], "lib": ["ES2015"]},
  "tstl": {"luaTarget": "5.3", "noImplicitSelf": true, "noHeader": true},
  "include": ["src/**/*.ts", "main.ts"]
}
JSON
printf '%s\n' 'declare let _draw: () => void;' 'declare function cls(color: number): void;' > src/pico.d.ts
printf '%s\n' 'export const color = 7;' > src/shared/palette.ts
printf '%s\n' 'export const color = 3;' > src/game/palette.ts
cat > src/game/main.ts <<'TS'
import { color as background } from "../shared/palette";
import { color as accent } from "./palette";
_draw = () => cls(background + accent);
TS
# A basename-only lookup would successfully package a valid but wrong game.
printf '%s\n' '_draw = () => cls(1);' > main.ts
cat > "$work/driver.lua" <<'LUA'
local calls = 0
function cls(color)
  assert(color == 10, 'wrong entry or helper: got color ' .. color)
  calls = calls + 1
end
dofile(arg[1])
assert(calls == 0, 'drew before the frame')
_draw()
assert(calls == 1, 'expected exactly one draw')
LUA
build() { (cd "$project/unrelated/child" && phase8 build); }
cart="$project/dist/cart.p8"
check_game() {
  grep -qx '__lua__' "$cart" || fail 'missing cartridge code section'
  awk '/^__[[:alnum:]_]+__$/ {code=($0=="__lua__"); next} code' "$cart" > "$work/game.lua"
  env -i PATH="$PATH" LC_ALL=C z8lua "$work/driver.lua" "$work/game.lua"
}
build_game() { rm -f "$cart"; build; check_game; }

build_game
# Let TypeScript choose its default source root as well.
cp tsconfig.json "$work/explicit-root.json"
node -e 'const fs=require("fs"), c=JSON.parse(fs.readFileSync("tsconfig.json")); delete c.compilerOptions.rootDir; fs.writeFileSync("tsconfig.json",JSON.stringify(c));'
build_game
mv "$work/explicit-root.json" tsconfig.json
mv node_modules "$workspace/"
build_game

# An explicit project-relative tool takes precedence even with a hoisted tstl.
export REAL_TSTL="$workspace/node_modules/.bin/tstl" OVERRIDE_LOG="$work/used-override"
cat > 'tools/custom tstl' <<'SH'
#!/bin/sh
printf 'invoked\n' >> "$OVERRIDE_LOG"
exec "$REAL_TSTL" "$@"
SH
chmod +x 'tools/custom tstl'
manifest 'tools={tstl="tools/custom tstl"},'
build_game
[[ -s $OVERRIDE_LOG ]] || fail 'tools.tstl was ignored'

manifest
rm "$REAL_TSTL"
cp "$cart" "$work/previous.p8"
if build > "$work/error" 2>&1; then fail 'build succeeded without tstl'; fi
cmp "$work/previous.p8" "$cart" || fail 'failed build damaged the previous cart'
if ! grep -Eiq 'tstl|typescript-to-lua' "$work/error" ||
   ! grep -Eiq 'install|npm (ci|i)|tools\.tstl' "$work/error"; then
  cat "$work/error" >&2
  fail 'missing compiler diagnostic should identify the tool and suggest a fix'
fi
[[ ! -e $NO_NPM_LOG ]] || fail 'build invoked npm or npx'
printf 'TypeScript project integration tests passed.\n'
