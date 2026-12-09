#!/usr/bin/env bash
# Exercise the source CLI and runner outside the checkout. No real emulator.
set -euo pipefail
root=$(cd "$(dirname "$0")/.." && pwd)
work=$(mktemp -d "${TMPDIR:-/tmp}/phase8-dev-test.XXXXXXXX")
trap 'rm -rf "$work"' EXIT
mkdir "$work/bin" "$work/tmp"
cp -R "$root/bin/." "$work/bin/"
(cd "$root"; printf '#!/usr/bin/env lua\n'; fennel --require-as-include --compile src/cli.fnl) > "$work/bin/phase8"
cp "$root/tests/fixtures/dev/player.mjs" "$work/bin/FAKE08.mjs"
chmod +x "$work/bin/phase8" "$work/bin/FAKE08.mjs"
ln -s FAKE08.mjs "$work/bin/FAKE08"
ln -s "$root/scripts/shrinko8" "$work/bin/shrinko8"
unset PICO8 PHASE8_PLAYER
export PATH="$work/bin:$PATH" FAKE08="$work/bin/FAKE08" TMPDIR="$work/tmp" LC_ALL=C
cd "$work"
node "$root/tests/fixtures/dev/check.mjs"
