#!/usr/bin/env bash
# Real watcher and real PICO-8. Never find a player by name or send window input.
set -euo pipefail
repo=$(cd "$(dirname "$0")/.." && pwd -P)
REAL_PICO=${PICO8:-/Applications/PICO-8.app/Contents/MacOS/pico8}
if [[ ! -x $REAL_PICO || ! -f $REAL_PICO ]]; then
  echo 'Skip: set PICO8 to an installed PICO-8 executable.'; exit 77
fi
[[ $REAL_PICO == /* ]] || REAL_PICO=$PWD/$REAL_PICO
export REAL_PICO
work=$(mktemp -d); work=$(cd "$work" && pwd -P)
watcher=
stop() {
  if [[ -n $watcher ]]; then
    kill -TERM "$watcher" 2>/dev/null || :
    wait "$watcher" || :
    watcher=
  fi
}
cleanup() {
  local status=$?
  if (( status )); then
    for f in "$work"/{watcher.log,game.log,launches} "$TMPDIR"/phase8-dev.*/pico8/log.txt; do
      if [[ -f $f ]]; then cat "$f" >&2; fi
    done
  fi
  stop
  rm -rf "$work"
}
trap cleanup EXIT
trap 'exit 130' INT
trap 'exit 143' TERM HUP
export HOME=$work/home TMPDIR=$work/tmp SDL_VIDEODRIVER=dummy SDL_AUDIODRIVER=dummy
export PICO8=$work/player LAUNCHES=$work/launches
unset PHASE8_PLAYER FAKE08
case $(uname -s) in
  Darwin) config_dir="$HOME/Library/Application Support/pico-8" ;;
  Linux) config_dir=$HOME/.lexaloffle/pico-8 ;;
  *) echo 'Skip: PICO-8 preference location unknown.'; exit 77 ;;
esac
custom_carts="$HOME/my pico carts"
mkdir -p "$config_dir" "$custom_carts" "$TMPDIR" "$work/project" "$work/bin"
printf '%s\n' '// canary: preserve these exact bytes' 'windowed 1' "root_path $custom_carts" > "$work/original-config"
cp "$work/original-config" "$config_dir/config.txt"
ln -s "$repo/dist/phase8.lua" "$work/bin/phase8"
ln -s "$repo/scripts/shrinko8" "$work/bin/shrinko8"
export PATH="$work/bin:$PATH"
# Validate both invocations before starting the licensed binary. exec keeps its PID.
cat > "$PICO8" <<'PLAYER'
#!/usr/bin/env bash
set -eu
[[ $1 == -home && $2 == "$TMPDIR"/phase8-dev.*/pico8 ]]
stage=${2%/pico8}
[[ ${stage%/*} == "$TMPDIR" ]]
root=$stage/carts
case $3 in
  -root_path)
    [[ $# == 6 && $4 == "$root" && $5 == -run && $6 == dev????????.p8 ]]
    cart=$6
    # Inject one filesystem failure: the first startup cannot write its ack.
    if [[ -f $HOME/block-first-ack && $cart == dev00000001.p8 ]]; then
      mkdir "$root/p8ack.txt"
      rm "$HOME/block-first-ack"
    elif [[ -d $root/p8ack.txt ]]; then
      rmdir "$root/p8ack.txt"
    fi ;;
  -run)
    [[ $# == 4 && $4 == "$stage/game.p8" ]]
    cart=game.p8
    # The failed instrumented launch ran the same source. Discard its trace.
    rm -f "$root/trace.txt" ;;
  *) exit 2 ;;
esac
# Never let the next launch pass a preference check on an earlier player's log.
rm -f "$2/log.txt"
printf '%s\t%s\t%s\n' "$$" "$cart" "$root" >> "$LAUNCHES"
exec "$REAL_PICO" -desktop "$HOME" "$@"
PLAYER
chmod +x "$PICO8"
cd "$work/project"
printf '%s\n' 'return {entry="main.pico.lua", output="release.p8"}' > phase8.config.lua
fail() { echo "FAIL: $*" >&2; exit 1; }
await() {
  local end=$((SECONDS+24))
  until "$@"; do
    config_unchanged
    kill -0 "$watcher" 2>/dev/null || fail 'watcher exited'
    (( SECONDS < end )) || fail "timed out: $*"
    sleep .1
  done
}
start() {
  : > "$LAUNCHES"
  "$repo/bin/phase8-dev" >> "$work/game.log" 2>> "$work/watcher.log" & watcher=$!
}
config_unchanged() { cmp "$work/original-config" "$config_dir/config.txt" || fail 'user config changed'; }
launch() {
  local number=$1 name=$2
  IFS=$'\t' read -r pid cart root < <(awk -F '\t' -v n="$number" 'NR==n {print}' "$LAUNCHES") || return 1
  [[ $cart == "$name" ]] && kill -0 "$pid" 2>/dev/null || return 1
  player_log=${root%/carts}/pico8/log.txt
  [[ -f $player_log ]] && grep -Eq '[[:space:]][0-9]+[[:space:]]+windowed 1([[:space:]]|$)' "$player_log"
}
save() {
  printf 'printh("%s","trace.txt")\n%s\n' "$1" "${2:-function _draw() end}" > "$work/edit"
  mv "$work/edit" main.pico.lua
}
line() { [[ -f $1 ]] && grep -Fxq "$2" "$1"; }
ack() {
  await line "$root/p8ack.txt" "$1"
  await line "$root/trace.txt" "$2"
  kill -0 "$pid" || fail "lost player $pid"
  printf 'PID %s acknowledged %s and ran %s\n' "$pid" "$1" "$2"
}
finish() {
  [[ $(wc -l < "$LAUNCHES") -eq $1 ]] || fail 'unexpected extra player launch'
  stop
  config_unchanged
  if grep -Fq $'\033[' "$work/watcher.log" "$work/game.log"; then fail 'terminal codes in redirected output'; fi
  if grep -Eq 'PICO-8 runtime error|^Built |^Watching ' "$work/game.log"; then fail 'diagnostic on stdout'; fi
  if grep -Eq '^(ordinary host message|screen text|echo this)$' "$work/watcher.log"; then fail 'game message on stderr'; fi
  while IFS=$'\t' read -r p _; do
    if kill -0 "$p" 2>/dev/null; then fail "test player $p survived watcher shutdown"; fi
  done < "$LAUNCHES"
  [[ -z $(find "$TMPDIR" -mindepth 1 -print -quit) ]] || fail 'watcher left staging files'
  [[ -z $(find . -mindepth 1 ! -path ./main.pico.lua ! -path ./phase8.config.lua -print -quit) ]] || fail 'project contains release output or residue'
}

# The first cart acknowledges, then hits an actual runtime error. Its PID
# is alive but cannot poll for the fix. Wait through the normal six seconds.
# Mention button in a comment so the runner exercises its native probe too.
save broken 'printh("ordinary host message")
print("screen text")
function _draw() local dir=true; local dir_x=dir.x end -- button'
start
await launch 1 dev00000001.p8
ack dev00000001.p8 broken
await grep -Fq 'PICO-8 runtime error' "$work/watcher.log"
await grep -Fq "_draw: attempt to index local 'dir' (a boolean value)" "$work/watcher.log"
await grep -Fq 'stack traceback:' "$work/watcher.log"
await line "$work/game.log" 'ordinary host message'
await line "$work/game.log" 'screen text'
old=$pid
save corrected
await launch 2 dev00000002.p8
[[ $pid != "$old" ]] || fail 'expected one new player'
ack dev00000002.p8 corrected
save third;  ack dev00000003.p8 third
save fourth; ack dev00000004.p8 fourth
[[ $(grep -Fc 'PICO-8 runtime error' "$work/watcher.log") == 1 ]] || fail 'expected one crash report'
# TERM asks SDL to quit normally. Check that PICO-8 saved config before the
# watcher deletes the private home. The second run tests watcher-driven shutdown.
kill -TERM "$pid"
await grep -q codo_config_save "$player_log"
config_unchanged
finish 2

# Leave real builds, launches and timers intact, but block the startup ack.
touch "$HOME/block-first-ack"
save clean_only
start
await launch 1 dev00000001.p8
await launch 2 game.p8
await line "$root/trace.txt" clean_only
printf 'PID %s ran the clean fallback\n' "$pid"
save retry 'function _init()
 cls(0)
 local x,y=print("echo this",10,12,7)
 assert(x>10 and type(y)=="number")
 local drawn=false
 for i=10,x-1 do for j=12,17 do if pget(i,j)==7 then drawn=true end end end
 assert(drawn)
 printh("print returned its coordinates")
end'
await launch 3 dev00000002.p8
ack dev00000002.p8 retry
await line "$work/game.log" 'echo this'
await line "$work/game.log" 'print returned its coordinates'
save fifth; ack dev00000003.p8 fifth
finish 3
printf 'Recovery passed; user config unchanged, no release output, staging files or surviving players.\n'
