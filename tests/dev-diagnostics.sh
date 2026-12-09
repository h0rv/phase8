#!/usr/bin/env bash
set -euo pipefail
root=$(cd "$(dirname "$0")/.." && pwd)
run=$root/bin/phase8-run
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
cd -P "$work"; work=$PWD
mkdir stage bin
ln -s "$root/dist/phase8.lua" bin/phase8
export PATH="$work/bin:$PATH"
build() { "$run" --dev-build "$1" "$work/stage" >out 2>err; }
fail_build() {
  if build "$1"; then printf 'unexpected success: %s\n' "$1" >&2; exit 1; else [[ $? == "$2" ]]; fi
  [[ ! -e stage/game.p8 && ! -e stage/tokens ]]
}
# Compare both streams to the installed Fennel itself, including the filename.
printf '(fn [\n' > 'broken source.fnl'
status=0; fennel --compile "$work/broken source.fnl" >want.out 2>want.err || status=$?
[[ $status != 0 ]]; grep -Fq 'broken source.fnl' want.out want.err
fail_build 'broken source.fnl' "$status"
cmp want.out out; cmp want.err err

printf 'return {entry="broken.moon", tools={moonc="./frontend",tstl="./frontend",shrinko8="./counter"}}' >phase8.config.lua
touch broken.moon broken.ts; printf '{}\n' >tsconfig.json
printf '#!/bin/sh\nprintf "%%s" "stdout diagnostic"\nprintf "stderr diagnostic\\n\\n" >&2\nexit 37\n' >frontend
chmod +x frontend
printf 'stdout diagnostic' >want.out; printf 'stderr diagnostic\n\n' >want.err
for entry in broken.moon broken.ts; do
  fail_build "$entry" 37; cmp want.out out; cmp want.err err
done

printf 'printh("ok")\n' >main.pico.lua
cat >counter <<'SH'
#!/bin/sh
printf 'first warning\r\ncount:input:chars:20:65535\ncount:input:tokens:4:8192\nlast warning'
printf 'lint stderr\n' >&2
exit "${COUNT_STATUS:-0}"
SH
chmod +x counter
printf 'first warning\r\nlast warning' >want.out; printf 'lint stderr\n' >want.err
COUNT_STATUS=24 fail_build main.pico.lua 24; cmp want.out out; cmp want.err err
build main.pico.lua; cmp want.out out; cmp want.err err
printf '4\n' >want.tokens; cmp want.tokens stage/tokens; grep -Fq 'printh("ok")' stage/game.p8
