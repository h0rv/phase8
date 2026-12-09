#!/usr/bin/env bash
# Exercise the current source CLI with generated PNGs and a recording player.
# Set PHASE8_ASSET_PICO8=/path/to/pico8 to also sample the imported pixels in PICO-8.
set -euo pipefail
export LC_ALL=C
root=$(cd "$(dirname "$0")/.." && pwd)
work=$(mktemp -d "${TMPDIR:-/tmp}/phase8-assets.XXXXXXXX")
trap 'rm -rf "$work"' EXIT
work=$(cd "$work" && pwd -P)
mkdir -p "$work/bin" "$work/tmp" "$work/game project"
cp "$root/bin/phase8-run" "$root/bin/phase8-dev" "$work/bin/"
ln -s "$root/scripts" "$work/scripts"
for helper in phase8-assets.py phase8-cart.lua; do
  ln -s "$root/scripts/$helper" "$work/bin/$helper"
done
ln -s "$root/scripts/shrinko8" "$work/bin/shrinko8"
(cd "$root"; printf '#!/usr/bin/env lua\n'; fennel --require-as-include --compile src/cli.fnl) > "$work/bin/phase8"
chmod +x "$work/bin/phase8"
unset PICO8 FAKE08
export PATH="$work/bin:$PATH" TMPDIR="$work/tmp" PHASE8_PLAYER="$root/tests/fixtures/assets/player.sh" PLAYER_CART="$work/player.p8"
cp -R "$root/examples/kenney-assets" "$work/kenney"
(cd "$work/kenney" && phase8 build && grep -q '^__gfx__$' game.p8)
cd "$work/game project"
uv run --no-project --python '>=3.11' --with pillow python "$root/tests/fixtures/assets/check.py"
