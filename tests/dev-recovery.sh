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
  stop
  if (( status )); then
    for f in "$work"/{watcher.log,launches,home/log.txt}; do
      if [[ -f $f ]]; then cat "$f" >&2; fi
    done
  fi
  rm -rf "$work"
}
trap cleanup EXIT
trap 'exit 130' INT
trap 'exit 143' TERM HUP
export HOME=$work/home TMPDIR=$work/tmp SDL_VIDEODRIVER=dummy SDL_AUDIODRIVER=dummy
export PICO8=$work/player LAUNCHES=$work/launches
unset PHASE8_PLAYER FAKE08
mkdir "$HOME" "$TMPDIR" "$work/project" "$work/bin"
ln -s "$repo/dist/phase8.lua" "$work/bin/phase8"
ln -s "$repo/scripts/shrinko8" "$work/bin/shrinko8"
export PATH="$work/bin:$PATH"
# exec preserves the PID in the launch log. Even the clean fallback gets
# its own -root_path; the watcher does not supply one for ordinary -run.
cat > "$PICO8" <<'PLAYER'
#!/usr/bin/env bash
set -eu
case "$1" in
  -root_path) root=$2; shift 2 ;;
  -run) root=${2%/*} ;;
  *) exit 2 ;;
esac
[[ $root == "$TMPDIR"/phase8-dev.* && $1 == -run && $# == 2 ]]
cd "$root"
# Inject one filesystem failure: the first startup cannot write its ack.
if [[ -f $HOME/block-first-ack && $2 == dev00000001.p8 ]]; then
  mkdir p8ack.txt
  rm "$HOME/block-first-ack"
elif [[ -d p8ack.txt ]]; then
  rmdir p8ack.txt
fi
printf '%s\t%s\t%s\n' "$$" "${2##*/}" "$root" >> "$LAUNCHES"
exec "$REAL_PICO" -home "$HOME" -desktop "$HOME" -root_path "$root" "$@"
PLAYER
chmod +x "$PICO8"
cd "$work/project"
printf '%s\n' 'return {entry="main.pico.lua", output="release.p8"}' > phase8.config.lua
fail() { echo "FAIL: $*" >&2; exit 1; }
await() {
  local end=$((SECONDS+24))
  until "$@"; do
    kill -0 "$watcher" 2>/dev/null || fail 'watcher exited'
    (( SECONDS < end )) || fail "timed out: $*"
    sleep .1
  done
}
start() {
  : > "$LAUNCHES"
  "$repo/bin/phase8-dev" >> "$work/watcher.log" 2>&1 & watcher=$!
}
launch() {
  local number=$1 name=$2
  IFS=$'\t' read -r pid cart root < <(awk -F '\t' -v n="$number" 'NR==n {print}' "$LAUNCHES") || return 1
  [[ $cart == "$name" ]] && kill -0 "$pid" 2>/dev/null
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
  while IFS=$'\t' read -r p _; do
    if kill -0 "$p" 2>/dev/null; then fail "test player $p survived watcher shutdown"; fi
  done < "$LAUNCHES"
  [[ -z $(find "$TMPDIR" -mindepth 1 -print -quit) ]] || fail 'watcher left staging files'
  [[ -z $(find . -mindepth 1 ! -path ./main.pico.lua ! -path ./phase8.config.lua -print -quit) ]] || fail 'project contains release output or residue'
}

# The first cart acknowledges, then hits an actual runtime error. Its PID
# is alive but cannot poll for the fix. Wait through the normal six seconds.
# Mention button in a comment so the runner exercises its native probe too.
save broken 'assert(false,"intentional runtime error") -- button'
start
await launch 1 dev00000001.p8
ack dev00000001.p8 broken
old=$pid
save corrected
await launch 2 dev00000002.p8
[[ $pid != "$old" ]] || fail 'expected one new player'
ack dev00000002.p8 corrected
save third;  ack dev00000003.p8 third
save fourth; ack dev00000004.p8 fourth
finish 2

# Leave real builds, launches and timers intact, but block the startup ack.
touch "$HOME/block-first-ack"
save clean_only
start
await launch 1 dev00000001.p8
await launch 2 game.p8
await line "$root/trace.txt" clean_only
printf 'PID %s ran the clean fallback\n' "$pid"
save retry
await launch 3 dev00000002.p8
ack dev00000002.p8 retry
save fifth; ack dev00000003.p8 fifth
finish 3
printf 'Recovery passed; no release output, staging files or surviving players.\n'
