#!/usr/bin/env bash
# Check the example's release cart and the instrumented cart used by phase8 dev.
set -euo pipefail
export LC_ALL=C
root=$(cd "$(dirname "$0")/.." && pwd -P)
work=$(mktemp -d)
work=$(cd "$work" && pwd -P)
trap 'rm -rf "$work"' EXIT
mkdir "$work/bin" "$work/stage"
cp -R "$root/examples/kenney-assets" "$work/game"
cp "$root/bin/phase8-run" "$work/bin/"
ln -s "$root/scripts" "$work/scripts"
ln -s "$root/scripts/shrinko8" "$work/bin/shrinko8"
(cd "$root"; printf '#!/usr/bin/env lua\n'; fennel --require-as-include --compile src/cli.fnl) > "$work/bin/phase8"
chmod +x "$work/bin/phase8"
export PATH="$work/bin:$PATH"
cd "$work/game"
phase8 build
phase8-run --dev-build '' "$work/stage"
dev="$work/dev00000001.p8"
lua "$root/scripts/dev-reload.lua" instrument "$work/stage/game.p8" "$dev"
grep -q 'p8ack.txt' "$dev"
section() { awk -v tag="__$1__" '/^__[a-z]+__$/ {copy=($0==tag)} copy' "$2"; }
for tag in sfx music; do
  section "$tag" audio.p8 > "$work/expected"
  [[ $(wc -l < "$work/expected") -gt 1 ]]
  for cart in game.p8 "$dev"; do
    diff -u "$work/expected" <(section "$tag" "$cart")
  done
done
printf 'Kenney audio sections match in release and instrumented dev carts.\n'
