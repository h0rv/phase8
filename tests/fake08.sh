#!/usr/bin/env bash
set -euo pipefail
root=$(cd "$(dirname "$0")/.." && pwd)
revision=${PHASE8_FAKE08_REVISION:?run via mise run fake08}
src=${FAKE08_SRC:-${XDG_CACHE_HOME:-$HOME/.cache}/phase8/fake-08/$revision}
fail() { printf 'ERROR: %s\n' "$*" >&2; exit 1; }
case $(uname -s) in
  Darwin) ext=dylib; flags=("ARCHFLAGS=-arch $(uname -m)") ;;
  Linux) ext=so; flags=(platform=unix) ;;
  *) fail 'this build supports native macOS and Linux' ;;
esac
for tool in cc c++ git make lua uv; do command -v "$tool" >/dev/null || fail "missing $tool"; done
shrink=$root/scripts/shrinko8
if [[ ! -e $src ]]; then
  git init -q "$src"
  git -C "$src" remote add origin https://github.com/jtothebell/fake-08.git
  git -C "$src" fetch --depth=1 origin "$revision"
  git -C "$src" checkout -q --detach FETCH_HEAD
fi
src=$(cd "$src" && pwd -P)
[[ $(git -C "$src" rev-parse HEAD) == "$revision" ]] || fail "wrong FAKE-08 revision at $src"
[[ -z $(git -C "$src" status --porcelain --untracked-files=no) ]] || fail 'FAKE-08 or its submodule has modified sources'
git -C "$src" submodule update --init --depth 1 -- libs/z8lua
core=$src/platform/libretro
work=$(mktemp -d "${TMPDIR:-/tmp}/phase8-fake08.XXXXXXXX")
trap 'if [[ ${KEEP_WORK:-0} == 1 ]]; then printf "Artifacts: %s\n" "$work"; else rm -rf "$work"; fi' EXIT
make -C "$core" -j"${JOBS:-4}" "${flags[@]}" >"$work/build.log" 2>&1 || { cat "$work/build.log" >&2; exit 1; }
fixture=$root/tests/fixtures/game
cc -std=c99 -Wall -Wextra -Werror -I"$core" "$fixture/replay.c" "$core/fake08_libretro.$ext" -o "$work/replay"
cd "$work"
# The macOS build records its bare filename as its dylib install name.
ln -s "$core/fake08_libretro.$ext" .
lua "$root/dist/phase8.lua" "$fixture/main.lua" -o game.lua
"$shrink" game.lua game.p8 --lint --count --minify-safe-only
./replay "$PWD/game.p8" game
# Paint the fixed-point fixture's results so the unmodified emulator, not
# a host Lua shim, evaluates the packaged code and reports each verdict.
{
  printf '%s\n' 'local results = {}' 'local function printh(ok) add(results, ok) end' 'local function extcmd(_) end'
  cat "$root/tests/fixtures/fixedpoint/main.lua"
  printf '%s\n' 'function _draw() cls(0) for i=1,#results do pset(i,1,results[i] and 11 or 8) end end'
} > probe.lua
lua "$root/dist/phase8.lua" probe.lua -o probe.out.lua
"$shrink" probe.out.lua probe.p8 --lint --count --minify-safe-only
./replay "$PWD/probe.p8" fixedpoint
./replay "$src/carts/ld45.p8" upstream
./replay "$root/examples/pico8/ball.p8" ball
# Test the installed runner from the user's own directory, not the checkout.
(cd "$root" && luarocks make --tree="$work/rocks" phase8-scm-1.rockspec)
unset PHASE8_PLAYER FAKE08
export PATH="$work/rocks/bin:$PATH" PICO8="$work/test-console" REPLAY_DIR="$work"
cat > "$PICO8" <<'CONSOLE'
#!/usr/bin/env bash
set -eu
test "$#" = 2 && test "$1" = -run || exit 1
cd "$REPLAY_DIR"
exec ./replay "$2" ball
CONSOLE
chmod +x "$PICO8"
for entry in "$root"/examples/{lua,teal,fennel,moonscript,yuescript,typescript,luau}/main.*; do
  printf 'Replaying %s\n' "${entry#"$root"/}"
  rm -f "$work/ball.p8"
  "$root/mise-tasks/cart" "$entry" "$work/ball.p8"
  ./replay "$work/ball.p8" ball
  project="$work/saved files/${entry##*.}"
  mkdir -p "$project"
  cp "$entry" "$project/"
  for extra in "${entry%/*}/"{phase8.config.lua,package.json,package-lock.json,tsconfig.json,pico8.d.ts,darklua.json,tlconfig.lua,pico8.d.tl}; do
    if [[ -f $extra ]]; then cp "$extra" "$project/"; fi
  done
  (cd "$project"; if [[ -f package.json ]]; then npm ci --ignore-scripts; fi; phase8 run; test -s game.p8)
done
# The SDL desktop player takes the cartridge path without PICO-8's -run flag.
cat > "$work/test-fake08" <<'PLAYER'
#!/usr/bin/env bash
set -eu
test "$#" = 1
cd "$REPLAY_DIR"
exec ./replay "$1" ball
PLAYER
chmod +x "$work/test-fake08"
cp "$root/examples/lua/main.lua" "$work/player's ball.lua"
unset PICO8 FAKE08
ln -s "$work/test-console" "$work/rocks/bin/pico8"
# An unusable fallback must not mask the preferred pico8 on PATH.
printf '#!/bin/sh\nexit 74\n' > "$work/rocks/bin/FAKE08"
chmod +x "$work/rocks/bin/FAKE08"
phase8 run "player's ball.lua"
# The preferred explicit player must not silently fall back to PATH.
rm "$work/rocks/bin/pico8"
cp "$work/rocks/bin/FAKE08" "$work/rocks/bin/pico8"
FAKE08="$work/test-fake08" phase8 run "player's ball.lua"
PHASE8_PLAYER="$work/test-fake08" PICO8=/invalid FAKE08=/invalid phase8 run "player's ball.lua"
rm "$work/rocks/bin/pico8" "$work/rocks/bin/FAKE08"
ln -s "$work/test-fake08" "$work/rocks/bin/FAKE08"
if ! command -v pico8 >/dev/null; then
  # Exercise macOS discovery without launching a developer's real player.
  mkdir -p "$work/home/Applications/PICO-8.app/Contents/MacOS"
  ln -s "$work/test-console" "$work/home/Applications/PICO-8.app/Contents/MacOS/pico8"
  printf '#!/bin/sh\necho Darwin\n' > "$work/rocks/bin/uname"
  chmod +x "$work/rocks/bin/uname"
  rm "$work/rocks/bin/FAKE08"
  HOME="$work/home" phase8 run "player's ball.lua"
  ln -s "$work/test-fake08" "$work/rocks/bin/FAKE08"
  printf '#!/bin/sh\necho Linux\n' > "$work/rocks/bin/uname"
  phase8 run "player's ball.lua"
fi
