#!/usr/bin/env bash
# Mock Cartty; when available, use a real tmux server on a private socket.
set -euo pipefail
repo=$(cd "$(dirname "$0")/.." && pwd -P)
work=$(mktemp -d); work=$(cd "$work" && pwd -P)
watcher='' server='' original=''
unset TMUX TMUX_PANE REX_BLOCK REX_PANE REX_SESSION DISPLAY WAYLAND_DISPLAY PHASE8_PLAYER PICO8 FAKE08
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
printf 'cartty game screen\n' > /dev/tty
printf 'cartty stdout message\n'
printf 'cartty stderr message\n' >&2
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
exercise_tmux() {
  local cart panes game
  save first
  : > "$TEST_LOG"
  "$repo/bin/phase8-dev" > "$work/dev.out" 2> "$work/dev.log" & watcher=$!
  await contains "$work/dev.log" 'Built main.pico.lua'
  local carts=("$TMPDIR"/phase8-dev.*/game.p8)
  cart=${carts[0]}; [[ ${#carts[@]} == 1 && -f $cart ]]; grep -Fq 'print("first")' "$cart"
  await contains "$TEST_LOG" "watch:$cart"
  panes=$(mux list-panes -t cartty-test -F '#{pane_id}')
  [[ $(printf '%s\n' "$panes" | wc -l) -eq 2 ]]
  [[ $(mux display-message -p -t cartty-test '#{pane_id}') == "$original" ]]
  game=$(printf '%s\n' "$panes" | grep -Fxv "$original")
  [[ $(mux display-message -p -t "$original" '#{pane_left}') == 0 ]]
  [[ $(mux display-message -p -t "$game" '#{pane_left}') -gt 0 ]]
  mux capture-pane -p -t "$game" > "$work/screen"
  contains "$work/screen" 'cartty game screen' || fail 'game did not draw on its tty'
  await contains "$work/dev.out" 'cartty stdout message'
  await contains "$work/dev.log" 'cartty stderr message'
  if contains "$work/dev.out" 'cartty stderr' || contains "$work/dev.log" 'cartty stdout' ||
     contains "$work/screen" 'cartty stdout' || contains "$work/screen" 'cartty stderr' ||
     contains "$work/dev.out" 'cartty game screen' || contains "$work/dev.log" 'cartty game screen'; then
    fail 'Cartty streams reached the wrong destination'
  fi
  cp "$cart" "$work/good"
  save BROKEN
  await contains "$work/dev.log" 'Build failed'
  cmp "$work/good" "$cart"; cmp "$work/release" release.p8
  save recovered
  await contains "$cart" 'print("recovered")'
  await built_twice
  [[ $(mux list-panes -t cartty-test -F '#{pane_id}') == "$panes" ]]
  [[ $(mux display-message -p -t cartty-test '#{pane_id}') == "$original" ]]
  # Switching players must retire the pane and streams before using them again.
  printf '#!/bin/sh\nexec sleep 180\n' > "$bin/other-player"
  chmod +x "$bin/other-player"
  cp phase8.config.lua "$work/original-config"
  printf '%s\n' 'return {entry="main.pico.lua", output="release.p8", tools={player="other-player"}}' > phase8.config.lua
  await test ! -e "${cart%/*}/cartty.out"
  [[ ! -e ${cart%/*}/cartty.err && $(mux list-panes -t cartty-test -F '#{pane_id}') == "$original" ]]
  : > "$TEST_LOG"
  mv "$work/original-config" phase8.config.lua
  await contains "$TEST_LOG" "watch:$cart"
  kill -TERM "$watcher"; wait "$watcher"; watcher=
  cmp "$work/release" release.p8
  [[ ! -e ${cart%/*} ]]
  [[ $(mux list-panes -t cartty-test -F '#{pane_id}') == "$original" ]]
  [[ $(wc -l < "$TEST_LOG") -eq 1 ]]
}
: > "$TEST_LOG"
"$repo/bin/phase8-dev" </dev/null > "$work/dev.log" 2>&1 & watcher=$!
end=$((SECONDS+15))
while kill -0 "$watcher" 2>/dev/null; do
  (( SECONDS < end )) || fail 'headless Cartty did not exit'
  sleep .1
done
if wait "$watcher"; then fail 'headless Cartty unexpectedly succeeded'; fi
watcher=''
contains "$work/dev.log" 'needs an interactive terminal' || fail 'missing headless diagnostic'
[[ ! -s $TEST_LOG ]]
if compgen -G "$TMPDIR/phase8-dev.*" > /dev/null; then fail 'headless watcher left a work directory'; fi
if [[ -n $real_tmux ]]; then
  # Never address the caller's server, even if the test itself runs in tmux.
  original=$(mux -f /dev/null new-session -d -P -F '#{pane_id}' -s cartty-test 'exec sleep 180')
  server=1
  export TMUX_PANE=$original TMUX="$work/socket,0,0"
  exercise_tmux
  # A second PTY simulates an ordinary shell outside tmux. Redirect both
  # streams to prove the private workspace keeps the original shell's fds.
  : > "$TEST_LOG"; : > "$work/dev.log"; : > "$work/dev.out"
  # shellcheck disable=SC2016 # Expand arguments in the simulated terminal.
  mux new-window -d -c "$PWD" sh -c 'unset TMUX TMUX_PANE; echo $$ > "$1/pid"; exec "$2" >"$1/dev.out" 2>"$1/dev.log"' sh "$work" "$repo/bin/phase8-dev"
  for _ in {1..50}; do [[ -s $work/pid ]] && break; sleep .1; done
  watcher=$(<"$work/pid")
  await contains "$work/dev.out" 'cartty stdout message'
  await contains "$work/dev.log" 'cartty stderr message'
  fifos=("$TMPDIR"/phase8-dev.*/fd1); workspace=${fifos[0]%/*}; socket=${workspace##*/}
  inside() { env -u TMUX tmux -L "$socket" "$@"; }
  [[ $(inside list-panes -F '#{pane_left}' | grep -cx 0) == 1 ]]
  [[ $(inside list-panes | wc -l) -eq 2 ]]
  save 'plain terminal edit'; await built_twice
  [[ $(wc -l < "$TEST_LOG") -eq 1 ]]
  inside send-keys -t %0 C-c
  end=$((SECONDS+10)); while [[ -e $workspace ]]; do (( SECONDS < end )) || fail 'workspace survived Ctrl-C'; sleep .1; done
  watcher=''
else
  printf 'Skipped isolated split test (tmux unavailable).\n'
fi
printf 'Cartty checks passed.\n'
