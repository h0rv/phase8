#!/usr/bin/env bash
set -euo pipefail
root=$(cd "$(dirname "$0")/.." && pwd)
out=${1:?expected a preview output directory}

count_tokens() {
  "$root/scripts/shrinko8" "$1" --input-count --parsable-count --no-count-compress |
    awk -F: '$1 == "count" && $2 == "input" && $3 == "tokens" && $4 ~ /^[0-9]+$/ { count=$4; found++ }
             END { if (found != 1) exit 1; print count }' > "$2" || {
      echo "Could not count input tokens for $1" >&2
      return 1
    }
}

lua "$root/dist/phase8.lua" "$root/site/snippets/floor.lua" -o "$out/floor.pico.lua"
for entry in lua/main.lua fennel/main.fnl teal/main.tl moonscript/main.moon \
             yuescript/main.yue typescript/main.ts luau/main.luau; do
  dir=${entry%/*}
  PHASE8_PREVIEW_DIR="$out" "$root/mise-tasks/cart" "$root/examples/$entry" "$out/$dir.p8"
  count_tokens "$out/$dir.lua" "$out/$dir.tokens"
  # cart already applied shrinko8's safe minification. Count the finished cart.
  count_tokens "$out/$dir.p8" "$out/$dir.min.tokens"
done
native=$root/examples/pico8/ball.p8
"$root/scripts/shrinko8" "$native" "$out/pico8.p8" --minify-safe-only
count_tokens "$native" "$out/pico8.tokens"
count_tokens "$out/pico8.p8" "$out/pico8.min.tokens"
