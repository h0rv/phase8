#!/usr/bin/env bash
# Exercise the public commands outside the checkout, without a real player.
set -euo pipefail
export LC_ALL=C
root=$(cd "$(dirname "$0")/.." && pwd)
work=$(mktemp -d "${TMPDIR:-/tmp}/phase8-project.XXXXXXXX")
trap 'rm -rf "$work"' EXIT
fail() { printf 'FAIL: %s\n' "$*" >&2; exit 1; }

# Stage the actual rock, rebuilding the dispatcher so this tests source edits
# even when the tracked standalone compiler has not yet been refreshed.
stage=$work/package
mkdir -p "$stage/dist" "$work/tools" "$work/project with spaces"
cp -R "$root/bin" "$root/scripts" "$root/phase8-scm-1.rockspec" "$stage/"
(cd "$root"; printf '#!/usr/bin/env lua\n'; fennel --require-as-include --compile src/cli.fnl) > "$stage/dist/phase8.lua"
chmod +x "$stage/dist/phase8.lua"
rocks=${LUAROCKS:-luarocks}
(
  cd "$stage"
  set -- --tree="$work/rock" make phase8-scm-1.rockspec
  if ! command -v "$rocks" >/dev/null && [[ -z ${LUAROCKS:-} ]]; then
    lua_dir=$(mise where lua@5.4.9)
    rocks=$lua_dir/luarocks/bin/luarocks
    set -- --lua-dir="$lua_dir" "$@"
  fi
  "$rocks" "$@"
)
export PATH="$work/tools:$work/rock/bin:$PATH"
[[ $(command -v phase8) == "$work/rock/bin/phase8" ]] || fail 'not testing the installed CLI'

cd "$work/project with spaces"
mkdir 'game src' 'build dir' 'my tools'
export PROJECT=$PWD TRACE=$work/events SNAPSHOT=$work/before.lua
SHRINK=$root/scripts/shrinko8
# Every source line does work. LOC therefore needs no policy about comments or
# blank lines. Fennel and math.floor make both compiler stages observable.
entry='game src/main game.fnl'
for ((i=1; i<=23; i++)); do printf '(printh (math.floor (+ (time)\n%s)))\n' "$i"; done > "$entry"
# This path must remain literal throughout the build.
# shellcheck disable=SC2016
cart='build dir/final $(touch INJECTED) game.p8'
processor='my tools/post process'
cat > "$processor" <<'SH'
#!/usr/bin/env bash
set -eu
[[ $# == 2 && $1 == *.lua && $2 == *.lua && $1 != "$2" ]]
grep -q 'flr' "$1"
! grep -q '__lua__' "$1" || exit 1
cp "$1" "$SNAPSHOT"
printf 'process\n' >> "$TRACE"
printf 'printh("post processed")\n' > "$2"
[[ ${BREAK_PROCESSOR:-0} != 1 ]]
SH
cat > "$work/tools/test player" <<'SH'
#!/usr/bin/env bash
set -eu
printf 'launch\n' >> "$TRACE"
[[ $# == 1 ]] && grep -qx '__lua__' "$1" || exit 1
if [[ -n ${EXPECTED_CART:-} ]]; then [[ $1 -ef $EXPECTED_CART ]]; fi
grep -Fq "$PLAYER_MARKER" "$1"
SH
ln -s "$SHRINK" "$work/tools/shrinko8"
chmod +x "$processor" "$work/tools/test player"
config() { printf '%s\n' 'return {' "  entry = [[$entry]]," "$@" '}' > phase8.config.lua; }
output_field="  output = [[$cart]],"
processor_field="  processor = [[./$processor]],"
assert_events() { printf '%s\n' "$@" | diff -u - "$TRACE"; }
: > "$TRACE"
export PHASE8_PLAYER="$work/no such player"
config
phase8 build > "$work/default" 2>&1 || { cat "$work/default" >&2; fail 'default build'; }
grep -qx '__lua__' game.p8 || fail 'default game.p8 is not a cart'
grep -q 'flr' game.p8 || fail 'default cart was not translated'
[[ ! -s $TRACE ]] || fail 'default build invoked a processor or player'

export PHASE8_PLAYER="$work/tools/test player" EXPECTED_CART="$PROJECT/$cart" PLAYER_MARKER='post processed'
config "$output_field" "$processor_field" '  stats = false,'
printf 'old\n' > "$cart"
phase8 run > "$work/quiet" 2>&1 || { cat "$work/quiet" >&2; fail 'project run'; }
assert_events process launch
grep -Fq "$PLAYER_MARKER" "$cart" || fail 'processed cart was not retained'

# Obtain token counts independently from the actual code, not word counts or
# snapshots of shrinko8 output. Do not couple this to CLI labels or layout.
tokens() {
  "$SHRINK" "$1" --input-count --parsable-count --no-count-compress |
    awk -F: '$1=="count" && $2=="input" && $3=="tokens" && $4~/^[0-9]+$/ {n++; value=$4} END {if(n!=1) exit 1; print value}'
}
config "$output_field" "$processor_field" '  stats = true,'
phase8 build > "$work/stats" 2>&1 || { cat "$work/stats" >&2; fail 'stats build'; }
before=$(tokens "$SNAPSHOT"); after=$(tokens "$cart")
[[ $before != "$after" && $before != 46 && $after != 46 ]] || fail 'stats fixture must yield distinct counts'
for n in 46 "$before" "$after"; do
  grep -Eq "(^|[^[:alnum:]_])$n([^[:alnum:]_]|$)" "$work/stats" || { cat "$work/stats" >&2; fail "missing statistic $n"; }
done
for log in "$work/default" "$work/quiet"; do
  if grep -Eq "(^|[^[:alnum:]_])$before([^[:alnum:]_]|$)" "$log" &&
     grep -Eq '(^|[^[:alnum:]_])46([^[:alnum:]_]|$)' "$log"; then fail 'disabled stats reported statistics'; fi
done
: > "$TRACE"
config "$output_field" '  processor = "shrinko8",'
phase8 build
grep -qx '__lua__' "$cart" || fail 'shrinko8 did not build a cart'
if cmp -s game.p8 "$cart"; then fail 'shrinko8 left compressible code unchanged'; fi

cp "$cart" "$work/old.p8"
reject_run() {
  if phase8 run > "$work/error" 2>&1; then fail 'invalid project run succeeded'; fi
  cmp "$work/old.p8" "$cart" || fail 'failed run replaced the previous cart'
  if grep -qx launch "$TRACE"; then fail 'launched player after failure'; fi
}
: > "$TRACE"
config "$output_field" "$processor_field"
BREAK_PROCESSOR=1 reject_run
assert_events process
: > "$TRACE"
rm phase8.config.lua
reject_run
config "$output_field" '  stats = "false",'
reject_run
config "$output_field" '  processor = false,'
reject_run
config "$output_field" '  unknown = true,'
reject_run
printf '%s\n' 'return {' "$output_field" '}' > phase8.config.lua # missing entry
reject_run
config "$output_field" '  stats = ,'
reject_run
printf '%s\n' 'return "not a table"' > phase8.config.lua
reject_run
[[ ! -e INJECTED ]] || fail 'a path was interpreted as shell code'
printf '%s\n' 'os.execute("touch INJECTED")' "return { entry = [[$entry]], $output_field }" > phase8.config.lua
reject_run
[[ ! -e INJECTED ]] || fail 'project config executed a shell command'

# An explicit entry ignores even a broken project config and uses its own cart.
unset EXPECTED_CART
export PLAYER_MARKER=standalone_entry
printf 'printh("standalone_entry")\n' > 'other entry.lua'
phase8 run 'other entry.lua'
assert_events launch
cmp "$work/old.p8" "$cart"
[[ ! -e INJECTED ]] || fail 'explicit run evaluated the project config'
# An invalid outer manifest makes choosing the nearest ancestor observable.
mkdir -p 'inner project/from/here'
cd 'inner project'
mkdir 'game src' 'first lib' 'second lib' 'my tools'
entry='game src/main.lua'
printf '%s\n' 'return "first"' > 'first lib/first.lua'
printf '%s\n' 'return "second"' > 'second lib/second.lua'
printf '%s\n' 'return "wrong search order"' > 'second lib/first.lua'
printf '%s\n' 'local MixedCase={require("first"),require("second")}; printh(table.concat(MixedCase))' > "$entry"
printf 'error("ordinary Lua source is not a manifest")\n' > from/here/phase8.lua
from_child() { (cd from/here && phase8 "$@"); }
cart=dist/game.p8
config 'output_dir="dist", paths={"first lib", "second lib"}, shims=true, lowercase=true,'
from_child build
# Compare just the source section to the installed compiler's public options.
assert_compilation() {
  phase8 "$entry" "$@" -o "$work/expected.lua"
  awk 'body {print} /^__lua__$/ {body=1}' "$cart" > "$work/body.lua"
  diff -u "$work/expected.lua" "$work/body.lua"
}
assert_compilation --path 'first lib' --path 'second lib' --shims --lowercase
[[ ! -e from/here/dist ]] || fail 'output_dir resolved at invocation directory'
cart='not yet created/deeper/out.p8'
output_field="output = [[$cart]],"
config "$output_field" 'bundle=false,'
printf 'printh(require(module_name))\n' > "$entry"
from_child build
assert_compilation --no-bundle

# Relative executable names with slashes are rooted at the manifest, even
# when the compiler itself runs in the entry directory. Bare names use PATH.
cat > 'my tools/test fennel' <<'SH'
#!/usr/bin/env bash
set -eu
printf 'fennel\n' >> "$TRACE"
exec fennel "$@"
SH
cp "$work/tools/test player" 'my tools/player with spaces'
chmod +x 'my tools/test fennel' 'my tools/player with spaces'
entry='game src/inner.fnl'
printf '%s\n' '(printh "inner_fennel")' 'nil' > "$entry"
config "$output_field" 'tools={fennel="my tools/test fennel",player="my tools/player with spaces"},'
export EXPECTED_CART="$PWD/$cart" PLAYER_MARKER=inner_fennel
: > "$TRACE"
(unset PHASE8_PLAYER PICO8 FAKE08; from_child run)
assert_events fennel launch
# A configured but unusable player must not supersede the environment.
config "$output_field" 'tools={player="my tools/missing"},'
: > "$TRACE"
from_child run
assert_events launch

cat > 'my tools/test tl' <<'SH'
#!/usr/bin/env bash
set -eu
while (($#)); do
  if [[ $1 == -o ]]; then printf 'printh("teal_override")\n' > "$2"; exit 0; fi
  shift
done
exit 1
SH
cat > 'my tools/test tstl' <<'SH'
#!/usr/bin/env bash
set -eu
while (($#)); do
  if [[ $1 == --outDir ]]; then
    mkdir -p "$2"; printf 'printh("typescript_override")\n' > "$2/inner.lua"
    node -e 'process.stdout.write(JSON.stringify({version:3,sources:[process.cwd()+"/inner.ts"],names:[],mappings:""}))' > "$2/inner.lua.map"
    exit 0
  fi
  shift
done
exit 1
SH
printf '{}\n' > 'game src/tsconfig.json'
chmod +x 'my tools/test tl' 'my tools/test tstl'
for spec in 'tl tl teal_override' 'ts tstl typescript_override'; do
  read -r ext tool marker <<< "$spec"
  entry="game src/inner.$ext"
  : > "$entry"
  ln -s "$PWD/my tools/test $tool" "$work/tools/alternate-$tool"
  for exe in "my tools/test $tool" "alternate-$tool"; do
    config "$output_field" "tools={ $tool=[[$exe]] },"
    from_child build
    grep -Fq "$marker" "$cart" || fail "did not use $exe"
  done
done

# Give the project a real shrinko8 executable and make any accidental use of
# the default uv launcher fail. Check the effects rather than the argv order.
shrink_bin=$(uv tool run --from shrinko==1.2.7.6 sh -c 'command -v shrinko8')
ln -s "$shrink_bin" 'my tools/shrink override'
export UV_TRACE=$work/uv-calls
cat > "$work/tools/uv" <<'SH'
#!/bin/sh
touch "$UV_TRACE"
exit 91
SH
chmod +x "$work/tools/uv"
entry='game src/shrink.pico.lua'
shrink_field='tools={shrinko8="my tools/shrink override"},'
clean_source() { printf '%s\n' '-- minify_probe' 'printh(1)' > "$entry"; }
check_shrink() {
  local minify=$1 lint=$2
  shift 2
  config "$output_field" "$shrink_field" "$@"
  clean_source
  from_child build
  if grep -q minify_probe "$cart"; then [[ $minify == false ]] || fail 'expected minification';
  else [[ $minify == true ]] || fail 'unexpected minification'; fi
  printf 'printh(undefined_probe)\n' >> "$entry"
  if [[ $lint == true ]]; then
    cp "$cart" "$work/old.p8"
    if from_child build > "$work/error" 2>&1; then fail 'lint accepted an undefined global'; fi
    cmp "$cart" "$work/old.p8" || fail 'failed lint replaced the cart'
  else
    from_child build
    grep -Fq printh "$cart" || fail 'missing source after build without lint'
  fi
}
check_shrink true false 'minify=true,'
check_shrink false true 'lint=true,'
check_shrink true true 'processor="shrinko8",'
check_shrink true false 'processor="shrinko8", lint=false,'
check_shrink false true 'processor="shrinko8", minify=false,'
check_shrink true true 'processor={preset="shrinko8"},'
clean_source
printf 'printh(undefined_probe)\n' >> "$entry"
config "$output_field" "$shrink_field" 'processor={preset="shrinko8",args={"{input}","--minify-safe-only","{output}"}},'
from_child build
"$shrink_bin" "$entry" --minify-safe-only "$work/expected.lua"
tail -n +4 "$cart" > "$work/body.lua"
diff -u "$work/expected.lua" "$work/body.lua"
clean_source
config "$output_field" "$shrink_field" 'stats=true,'
from_child build > "$work/override-stats"
count=$("$shrink_bin" "$entry" --input-count --parsable-count --no-count-compress | awk -F: '$1=="count" && $2=="input" && $3=="tokens" {print $4}')
[[ $count =~ ^[0-9]+$ ]] || fail 'invalid reference token count'
grep -Eq "(^|[^[:alnum:]_])$count([^[:alnum:]_]|$)" "$work/override-stats" || fail 'missing configured shrinko8 stats'
# Compare the complete argv, including empty arguments. The generated paths
# vary per build, so identify them by their roles rather than their names.
export ARGV_LOG=$work/argv
cat > 'my tools/argv probe' <<'SH'
#!/usr/bin/env bash
set -eu
printf 'process\n' >> "$TRACE"
if [[ ${DEFAULT_ARGS:-0} == 1 ]]; then input=$1 output=$2; else output=$2 input=$6; fi
[[ $input != "$output" && -f $input ]]
grep -q minify_probe "$input"
for arg do
  case $arg in
    "$input") arg='{input}' ;;
    "$output") arg='{output}' ;;
  esac
  printf '%s\0' "$arg"
done > "$ARGV_LOG"
printf 'printh("argv_probe")\n' > "$output"
[[ ${BREAK_PROCESSOR:-0} != 1 ]]
SH
chmod +x 'my tools/argv probe'
command_field="command=[[$PWD/my tools/argv probe]]"
config "$output_field" "processor={$command_field},"
DEFAULT_ARGS=1 from_child build
printf '%s\0' '{input}' '{output}' > "$work/expected-argv"
cmp "$work/expected-argv" "$ARGV_LOG" || fail 'incorrect default command argv'
# shellcheck disable=SC2016
literal='two words; $(touch INJECTED) * "quoted"'
args="args={\"--out\",\"{output}\",[[$literal]],\"\",\"--in\",\"{input}\",\"{output}\",\"{input}\"}"
printf '%s\0' --out '{output}' "$literal" '' --in '{input}' '{output}' '{input}' > "$work/expected-argv"
for selector in 'preset="shrinko8"' "$command_field"; do
  config "$output_field" 'tools={shrinko8="my tools/argv probe"},' "processor={$selector,$args},"
  from_child build
  cmp "$work/expected-argv" "$ARGV_LOG" || fail "incorrect override argv for $selector"
  grep -Fq argv_probe "$cart" || fail 'missing processor result'
done
# Statistics must still use the configured shrinko8, not the command that
# processes the source. The latter does not understand token count flags.
config "$output_field" "$shrink_field" "processor={$command_field,$args}, stats=true,"
: > "$TRACE"
from_child build > "$work/custom-stats"
assert_events process
grep -Eq "(^|[^[:alnum:]_])$count([^[:alnum:]_]|$)" "$work/custom-stats" || fail 'missing stats with custom command'
cp "$cart" "$work/old.p8"
if BREAK_PROCESSOR=1 from_child build > "$work/error" 2>&1; then fail 'ignored processor failure'; fi
cmp "$work/old.p8" "$cart" || fail 'processor failure replaced the cart'
[[ ! -e INJECTED && ! -e from/here/INJECTED ]] || fail 'processor arguments ran shell code'

: > "$TRACE"
entry='game src/valid.lua'
printf 'printh(1)\n' > "$entry"
cat > 'my tools/custom' <<'SH'
#!/bin/sh
printf 'process\n' >> "$TRACE"
cp "$1" "$2"
SH
chmod +x 'my tools/custom'
config 'output_dir=42,'
if from_child build > "$work/error" 2>&1; then fail 'accepted non-string output_dir'; fi
for bad in 'output_dir="elsewhere",' 'paths="lib",' 'paths={true},' \
           'paths={[1]="first lib",[3]="second lib"},' 'shims="true",' 'lowercase=1,' \
           'bundle="false",' 'minify=1,' 'lint="true",' 'tools=false,' 'tools={player=42},' \
           'tools={unknown_tool="fennel"},' 'processor="none", minify=false,' \
           'processor="none", lint=true,' 'processor="my tools/custom", minify=true,' \
           'processor="my tools/custom", lint=false,'; do
  config "$output_field" "$bad"
  if from_child build > "$work/error" 2>&1; then fail "accepted $bad"; fi
  cmp "$cart" "$work/old.p8" || fail "invalid config replaced the cart: $bad"
done
for bad in '{}' '{preset="unknown"}' '{preset=false}' '{command=42}' \
           "{$command_field,preset=\"shrinko8\"}" "{$command_field,unknown=true}" \
           "{$command_field,args=false}" "{$command_field,args={}}" \
           "{$command_field,args={\"{input}\",\"prefix{output}\"}}" \
           "{$command_field,args={\"{input}suffix\",\"{output}\"}}" \
           "{$command_field,args={[1]=\"{input}\",[3]=\"{output}\"}}" \
           "{$command_field,args={\"{input}\",\"{output}\",false}}" \
           "{$command_field,args={\"{input}\",\"{output}\",key=\"extra\"}}" \
           "{$command_field,args={\"{input}\",\"{output}\",\"bad\\0arg\"}}"; do
  config "$output_field" "processor=$bad,"
  if from_child build > "$work/error" 2>&1; then fail "accepted processor=$bad"; fi
  cmp "$cart" "$work/old.p8" || fail "invalid processor replaced the cart: $bad"
done
for selector in 'preset="shrinko8"' "$command_field"; do
  for flag in 'minify=true' 'minify=false' 'lint=true' 'lint=false'; do
    config "$output_field" 'tools={shrinko8="my tools/argv probe"},' "processor={$selector,$args}, $flag,"
    if from_child build > "$work/error" 2>&1; then fail "accepted $flag with $selector and args"; fi
    cmp "$cart" "$work/old.p8" || fail 'invalid flag combination replaced the cart'
  done
done
[[ ! -e $UV_TRACE ]] || fail 'unexpected uv invocation'
[[ ! -s $TRACE ]] || fail 'invalid configuration invoked a processor'
printf 'Project command tests passed.\n'
