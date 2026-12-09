#!/usr/bin/env bash
# Mock Cartty; when available, use a real tmux server on a private socket.
set -euo pipefail
repo=$(cd "$(dirname "$0")/.." && pwd -P)
work=$(mktemp -d); work=$(cd "$work" && pwd -P)
watcher='' server='' original=''
unset TMUX TMUX_PANE PHASE8_PLAYER PICO8 FAKE08
real_tmux=$(type -P tmux || :)
mux() { "$real_tmux" -S "$work/socket" "$@"; }
cleanup() {
  if [[ -n $watcher ]]; then kill -TERM "$watcher" 2>/dev/null || :; wait "$watcher" || :; fi
  if [[ -n $server ]]; then mux kill-server 2>/dev/null || :; fi
  rm -rf "$work"
}
trap cleanup EXIT
trap 'exit 1' HUP INT TERM
fail() { cat "$work/dev.log" >&2 2>/dev/null || :; printf 'FAIL: %s\n' "$*" >&2; exit 1; }
export TMPDIR="$work/tmp ' \$(false)" TEST_LOG=$work/player.log
bin="$work/tools ; \$(false)"
mkdir "$TMPDIR" "$bin" "$work/project" "$work/stage"
export PATH="$bin:$PATH"
cd "$work/project"
cat > "$bin/cartty" <<'PLAYER'
#!/usr/bin/env bash
set -eu
if [[ $# == 1 && -f $1 ]]; then printf 'run:%s\n' "$1" >> "$TEST_LOG"; exit 0; fi
[[ $# == 2 && $1 == --watch && -f $2 && -t 0 ]]
printf 'watch:%s\n' "$2" >> "$TEST_LOG"
exec sleep 180
PLAYER
cat > "$bin/shrinko8" <<'COUNT'
#!/usr/bin/env bash
if grep -q BROKEN "${!#}"; then echo 'invalid source'; exit 1; fi
echo 'count:input:tokens:3'
COUNT
chmod +x "$bin/cartty" "$bin/shrinko8"
printf '%s\n' 'return {entry="main.pico.lua", output="release.p8", tools={player="cartty"}}' > phase8.config.lua
save() { printf 'print("%s")\n' "$1" > "$work/edit"; mv "$work/edit" main.pico.lua; }
save first
PHASE8_PLAYER=cartty "$repo/bin/phase8-run" main.pico.lua
"$repo/bin/phase8-run" --project run
[[ $(wc -l < "$TEST_LOG") -eq 2 && $(tail -1 "$TEST_LOG") == "run:$PWD/release.p8" ]]
cp release.p8 "$work/release"

# Isolate discovery from host GUI players (including the macOS app bundle).
discovery=$work/discovery
mkdir "$discovery"
for cmd in bash dirname lua mktemp rm; do ln -s "$(type -P "$cmd")" "$discovery/$cmd"; done
printf '#!/bin/sh\necho Linux\n' > "$discovery/uname"; chmod +x "$discovery/uname"
ln -s "$bin/cartty" "$discovery/cartty"
mkdir "$work/standalone"; cp main.pico.lua "$work/standalone/entry.pico.lua"
selected() {
  PATH="$discovery" "$repo/bin/phase8-run" --dev-player "$work/standalone/entry.pico.lua" "$work/stage"
  { IFS= read -r -d '' player; IFS= read -r -d '' kind; } < "$work/stage/player"
  [[ $player == "$discovery/$1" && $kind == "$2" ]]
}
selected cartty cartty
ln -s "$bin/cartty" "$discovery/FAKE08"; selected FAKE08 other
ln -s "$bin/cartty" "$discovery/pico8"; selected pico8 pico8

await() {
  local end=$((SECONDS+15))
  until "$@"; do
    kill -0 "$watcher" 2>/dev/null || fail 'watcher exited'
    (( SECONDS < end )) || fail "timed out: $*"
    sleep .1
  done
}
contains() { [[ -f $1 ]] && grep -Fq "$2" "$1"; }
built_twice() { [[ $(grep -Fc 'Built main.pico.lua' "$work/dev.log") -ge 2 ]]; }
exercise() {
  local mode=$1 cart command panes
  save first
  : > "$TEST_LOG"
  "$repo/bin/phase8-dev" > "$work/dev.log" 2>&1 & watcher=$!
  await contains "$work/dev.log" 'Built main.pico.lua'
  local carts=("$TMPDIR"/phase8-dev.*/game.p8)
  cart=${carts[0]}; [[ ${#carts[@]} == 1 && -f $cart ]]; grep -Fq 'print("first")' "$cart"
  if [[ $mode == tmux ]]; then
    await contains "$TEST_LOG" "watch:$cart"
    panes=$(mux list-panes -t cartty-test -F '#{pane_id}')
    [[ $(printf '%s\n' "$panes" | wc -l) -eq 2 ]]
    [[ $(mux display-message -p -t cartty-test '#{pane_id}') == "$original" ]]
  else
    command=$(printf '%q --watch %q' "$bin/cartty" "$cart")
    grep -Fxq "In a second terminal, run: $command" "$work/dev.log"
  fi
  cp "$cart" "$work/good"
  save BROKEN
  await contains "$work/dev.log" 'Build failed'
  cmp "$work/good" "$cart"; cmp "$work/release" release.p8
  save recovered
  await contains "$cart" 'print("recovered")'
  await built_twice
  if [[ $mode == tmux ]]; then
    [[ $(mux list-panes -t cartty-test -F '#{pane_id}') == "$panes" ]]
    [[ $(mux display-message -p -t cartty-test '#{pane_id}') == "$original" ]]
  fi
  kill -TERM "$watcher"; wait "$watcher"; watcher=
  cmp "$work/release" release.p8
  [[ ! -e ${cart%/*} ]]
  if [[ $mode == tmux ]]; then
    [[ $(mux list-panes -t cartty-test -F '#{pane_id}') == "$original" ]]
    [[ $(wc -l < "$TEST_LOG") -eq 1 ]]
  else
    [[ ! -s $TEST_LOG && $(grep -Fc -- '--watch' "$work/dev.log") == 1 ]]
  fi
}
exercise manual
if [[ -n $real_tmux ]]; then
  # Never address the caller's server, even if the test itself runs in tmux.
  original=$(mux -f /dev/null new-session -d -P -F '#{pane_id}' -s cartty-test 'exec sleep 180')
  server=1
  export TMUX_PANE=$original TMUX="$work/socket,0,0"
  exercise tmux
else
  printf 'Skipped isolated split test (tmux unavailable).\n'
fi
printf 'Cartty checks passed.\n'
