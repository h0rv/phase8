#!/usr/bin/env bash
set -euo pipefail
export LC_ALL=C
root=$(cd "$(dirname "$0")/.." && pwd)
cd "$root"
fixtures=$root/tests/fixtures
work=$(mktemp -d "${TMPDIR:-/tmp}/phase8-e2e.XXXXXXXX")
trap 'if [[ ${KEEP_WORK:-0} == 1 ]]; then printf "Artifacts: %s\n" "$work"; else rm -rf "$work"; fi' EXIT
fail() { printf 'ERROR: %s\n' "$*" >&2; exit 1; }
mode=${1:-all}
[[ $mode == all || $mode == --fixtures-only ]] || fail "usage: $0 [--fixtures-only]"
fennel=${FENNEL:-fennel}; lua=${LUA:-lua}; tl=${TL:-tl}
moonc=${MOONC:-moonc}
for tool in "$fennel" "$tl" "$moonc"; do command -v "$tool" >/dev/null || fail "missing $tool"; done
names=(teal fennel moon runtime stress golden operators fixedpoint)
for name in "${names[@]}"; do mkdir -p "$work/input/$name"; done
for src in "$fixtures"/teal/*.tl; do
  dest=$(basename "$src" .tl)
  (cd "$fixtures/teal" && "$tl" gen --gen-target 5.3 --gen-compat off "$(basename "$src")" -o "$work/input/teal/$dest.lua")
done
for src in "$fixtures"/fennel/*.fnl; do
  "$fennel" --compile "$src" > "$work/input/fennel/$(basename "$src" .fnl).lua"
done
for src in "$fixtures"/moon/*.moon; do
  "$moonc" -p "$src" > "$work/input/moon/$(basename "$src" .moon).lua"
done
cp -R "$fixtures/runtime/game" "$fixtures/runtime/main.lua" "$work/input/runtime/"
cp "$fixtures/golden/main.lua" "$work/input/golden/"
cp "$fixtures/operators/main.lua" "$work/input/operators/"
cp "$fixtures/fixedpoint/main.lua" "$work/input/fixedpoint/"
# All 168 bindings stay in scope until return. Every binding is read.
for m in 1 2 3 4; do
  printf 'local m%d = require("part%d")\n' "$m" "$m" >> "$work/input/stress/main.lua"
  {
    printf 'local x1 = %d\n' "$m"
    for ((i=2;i<=42;i++)); do printf 'local x%d = x%d + 1\n' "$i" "$((i-1))"; done
    printf 'return x42\n'
  } > "$work/input/stress/part$m.lua"
done
printf 'function _init() print(m1+m2+m3+m4) end\n' >> "$work/input/stress/main.lua"
printf 'Prepared fixtures: %s\n' "${names[*]}"
[[ $mode != --fixtures-only ]] || exit 0
shrink=$root/scripts/shrinko8
[[ -f src/cli.fnl ]] || fail 'missing src/cli.fnl'
for tool in "$lua" uv z8lua; do command -v "$tool" >/dev/null || fail "missing $tool"; done
package() {
  local log=$3 count
  "$shrink" "$1" "$2" --lint --count --minify-safe-only --parsable-count > "$log" || { cat "$log" >&2; return 1; }
  count=$(awk -F: '$1=="count" && $3=="tokens" && $5==8192 {print $4}' "$log")
  [[ $count =~ ^[0-9]+$ && $count -gt 0 && $count -lt 4096 && -s $2 ]] || fail "bad cart or token count: $2 ($count)"
  printf '%s: %s tokens\n' "$2" "$count"
}
env -i PATH="$PATH" LC_ALL=C "$lua" "$fixtures/runtime/z8driver.lua" "$fixtures/operators/main.lua" > "$work/operators.oracle"
[[ -s $work/operators.oracle ]] || fail 'operator fixture produced no reference output'
package "$fixtures/golden/expected.lua" "$work/expected.p8" "$work/expected.count"
package "$fixtures/runtime/expected.lua" "$work/runtime-expected.p8" "$work/runtime-expected.count"
for host in fennel standalone; do
  mkdir "$work/$host"
  if [[ $host == standalone ]]; then
    # Rebuild in isolation and require byte equality to the shipped artifact.
    { printf '%s\n' '#!/usr/bin/env lua'; "$fennel" --require-as-include --compile src/cli.fnl; } > "$work/rebuilt.lua"
    cmp "$work/rebuilt.lua" dist/phase8.lua || fail 'rebuild dist/phase8.lua from current source'
  fi
  for name in "${names[@]}"; do
    out=$work/$host/$name; entry=$work/input/$name/main.lua
    if [[ $host == fennel ]]; then "$fennel" src/cli.fnl "$entry" -o "$out.lua"
    else
      (cd "$work/standalone" && env -i PATH="$PATH" HOME="$work" LC_ALL=C LUA_PATH='' LUA_CPATH='' "$lua" "$root/dist/phase8.lua" "$entry" -o "$out.lua")
      diff -u "$work/fennel/$name.lua" "$out.lua"
    fi
    if [[ $name == stress ]]; then
      # Check before shrinko8 folds the 168 constant bindings away.
      awk '
        /^ *local +_m_part[1-4] *= *\(function *\(\)/ { if (inside) exit 1; inside=1; wrappers++; n=0 }
        /^ *local +x[0-9]+ *=/ { if (!inside) exit 1; n++ }
        /^ *end *\) *\( *\)/ { if (!inside || n!=42) exit 1; inside=0 }
        END { if (wrappers!=4 || inside) exit 1 }
      ' "$out.lua" || fail 'stress locals are not isolated in four module closures'
    fi
    package "$out.lua" "$out.p8" "$out.count"
    case $name in
      teal|fennel|moon)
        env -i PATH="$PATH" LC_ALL=C z8lua "$fixtures/bounce-driver.lua" "$out.lua" > "$out.stdout"
        diff -u "$fixtures/bounce.stdout" "$out.stdout";;
      fixedpoint)
        env -i PATH="$PATH" LC_ALL=C z8lua "$fixtures/runtime/z8driver.lua" "$out.lua" > "$out.stdout"
        diff -u "$fixtures/fixedpoint/expected.stdout" "$out.stdout";;
      operators)
        env -i PATH="$PATH" LC_ALL=C z8lua "$fixtures/runtime/z8driver.lua" "$out.lua" > "$out.stdout"
        diff -u "$work/operators.oracle" "$out.stdout";;
      stress)
        "$shrink" "$out.p8" "$out.packaged.lua"
        env -i PATH="$PATH" LC_ALL=C z8lua - "$out.packaged.lua" > "$out.stdout" <<'LUA'
dofile(arg[1])
_init()
LUA
        # part m returns m + 41, so the four modules sum to 174.
        printf '174\n' | diff -u - "$out.stdout";;
      golden) diff -u "$work/expected.p8" "$out.p8";;
      runtime)
        diff -u "$work/runtime-expected.p8" "$out.p8"
        if command -v pico8 >/dev/null; then perl -e 'alarm 30; exec @ARGV or die $!' pico8 -x "$out.p8" > "$out.stdout"
        else env -i PATH="$PATH" LC_ALL=C z8lua "$fixtures/runtime/z8driver.lua" "$out.lua" > "$out.stdout"; fi
        diff -u "$fixtures/runtime/expected.stdout" "$out.stdout";;
    esac
  done
done
# Run every guide's cartridge for two complete trips across the screen.
for entry in examples/{lua,teal,fennel,moonscript,yuescript,typescript,luau}/main.*; do
  rm -f "$work/ball.p8" "$work/ball.lua"
  "$root/mise-tasks/cart" "$entry" "$work/ball.p8"
  "$shrink" "$work/ball.p8" "$work/ball.lua"
  env -i PATH="$PATH" LC_ALL=C z8lua "$fixtures/ball-driver.lua" "$work/ball.lua"
done
bash "$root/tests/bindings.sh"
printf 'Cartridge tests and language declarations passed.\n'
