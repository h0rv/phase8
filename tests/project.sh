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
config() { printf '%s\n' 'return {' "  entry = [[$entry]]," "$@" '}' > phase8.lua; }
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
rm phase8.lua
reject_run
config "$output_field" '  stats = "false",'
reject_run
config "$output_field" '  processor = false,'
reject_run
config "$output_field" '  unknown = true,'
reject_run
printf '%s\n' 'return {' "$output_field" '}' > phase8.lua # missing entry
reject_run
config "$output_field" '  stats = ,'
reject_run
printf '%s\n' 'return "not a table"' > phase8.lua
reject_run
[[ ! -e INJECTED ]] || fail 'a path was interpreted as shell code'
printf '%s\n' 'os.execute("touch INJECTED")' "return { entry = [[$entry]], $output_field }" > phase8.lua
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
printf 'Project command tests passed.\n'
