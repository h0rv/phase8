#!/usr/bin/env bash
# Exercise Cartty's terminal UI and separate log input without a multiplexer.
set -euo pipefail
repo=$(cd "$(dirname "$0")/.." && pwd -P)
work=$(mktemp -d); work=$(cd "$work" && pwd -P)
watcher=''
unset TMUX TMUX_PANE REX_BLOCK REX_PANE REX_SESSION DISPLAY WAYLAND_DISPLAY PHASE8_PLAYER PICO8 FAKE08
cleanup() {
  if [[ -n $watcher ]]; then kill -TERM "$watcher" 2>/dev/null || :; wait "$watcher" || :; fi
  rm -rf "$work"
}
trap cleanup EXIT
trap 'exit 1' HUP INT TERM
fail() { cat "$work/dev.log" >&2 2>/dev/null || :; printf 'FAIL: %s\n' "$*" >&2; exit 1; }
export TMPDIR="$work/tmp ' \$(false)" TEST_LOG=$work/player.log
bin="$work/tools ; \$(false)"
project="$work/project ; \$(false)"
mkdir "$TMPDIR" "$bin" "$project" "$work/stage"
export PATH="$bin:$repo/bin:$PATH"
cd "$project"
cat > "$bin/cartty" <<'PLAYER'
#!/usr/bin/env bash
set -eu
if [[ $# == 1 && -f $1 ]]; then printf 'run:%s\n' "$1" >> "$TEST_LOG"; exit 0; fi
[[ $# == 4 && $1 == --watch && $2 == --logs && $3 == - && -f $4 && ! -t 0 ]]
printf 'watch:%s\n' "$$" >> "$TEST_LOG"
printf 'cartty game screen\n' > /dev/tty
if [[ ! -t 1 ]]; then printf 'cartty stdout message\n'; fi
if [[ ! -t 2 ]]; then printf 'cartty stderr message\n' >&2; fi
# Accept Ctrl-Q from the controlling terminal rather than from the log pipe.
stty -ixon < /dev/tty
last=''
while :; do
  if IFS= read -r -t 1 line; then printf 'pane:%s\n' "$line" > /dev/tty; fi
  image=$(cksum < "$4")
  if [[ $image != "$last" ]]; then
    last=$image
    grep 'print("' "$4" >> "$TEST_LOG"
  fi
  if IFS= read -r -n 1 -t 1 key < /dev/tty && [[ $key == $'\021' ]]; then exit 0; fi
done
PLAYER
cat > "$bin/shrinko8" <<'COUNT'
#!/usr/bin/env bash
if grep -q BROKEN "${!#}"; then echo 'invalid source'; exit 1; fi
echo 'count:input:tokens:3'
COUNT
cat > "$bin/tmux" <<'UNEXPECTED'
#!/bin/sh
touch "$TEST_LOG.tmux"; exit 1
UNEXPECTED
chmod +x "$bin/cartty" "$bin/shrinko8" "$bin/tmux"
printf '%s\n' 'return {entry="main.pico.lua", output="release.p8", tools={player="cartty"}}' > phase8.config.lua
printf 'print("first")\n' > main.pico.lua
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

# Terminal mode ignores GUI overrides, but honors Cartty-specific environment
# and manifest paths with their usual caller/project-relative anchoring.
mkdir -p child/tools custom
ln -s "$bin/cartty" child/tools/cartty; ln -s "$bin/cartty" custom/cartty
cd child
terminal_player() {
  PATH="$discovery" "$repo/bin/phase8-run" --dev-terminal '' "$work/stage" || return
  { IFS= read -r -d '' player; IFS= read -r -d '' kind; } < "$work/stage/player"
  [[ $player == "$1" && $kind == cartty ]]
}
printf 'return {entry="main.pico.lua", tools={player="custom/cartty"}}\n' > ../phase8.config.lua
PHASE8_PLAYER=tools/cartty terminal_player "$PWD/tools/cartty"
PHASE8_PLAYER=other terminal_player "$project/custom/cartty"
printf 'return {entry="main.pico.lua", output="release.p8", tools={player="FAKE08"}}\n' > ../phase8.config.lua
PICO8=pico8 FAKE08=FAKE08 terminal_player "$discovery/cartty"
rm "$discovery/cartty"
if terminal_player unused 2> "$work/error"; then fail 'missing Cartty unexpectedly succeeded'; fi
grep -Fq 'Install Cartty and put cartty on PATH: https://horv.co/cartty/' "$work/error" || fail 'missing install hint'
cd ..

: > "$TEST_LOG"
# Detach from the controlling terminal even when the test itself has one.
perl -MPOSIX -e 'POSIX::setsid() >= 0 or die $!; exec @ARGV or die $!' "$repo/bin/phase8-dev" --terminal </dev/null > "$work/dev.log" 2>&1 & watcher=$!
end=$((SECONDS+15))
while kill -0 "$watcher" 2>/dev/null; do
  (( SECONDS < end )) || fail 'headless Cartty did not exit'
  sleep .1
done
if wait "$watcher"; then fail 'headless Cartty unexpectedly succeeded'; fi
watcher=''
grep -Fq 'interactive terminal' "$work/dev.log" || fail 'missing headless diagnostic'
[[ ! -s $TEST_LOG ]]
no_workspace() { ! compgen -G "$TMPDIR/phase8-dev.*" >/dev/null; }
no_workspace || fail 'headless watcher left a work directory'
for mode in terminal redirected; do
  printf 'print("first")\n' > main.pico.lua
  : > "$TEST_LOG"; : > "$work/dev.out"; : > "$work/dev.log"
  args=(dev --terminal); if [[ $mode == redirected ]]; then args+=(main.pico.lua); fi
  PHASE8_PLAYER=other TERM=xterm NO_COLOR=1 expect -f "$repo/tests/fixtures/cartty.exp" "$work" "$mode" "$repo/dist/phase8.lua" "${args[@]}" || fail "PTY test failed: $mode"
  [[ $(grep -c '^watch:' "$TEST_LOG") -eq 1 ]] || fail 'Cartty restarted'
  pid=$(grep '^watch:' "$TEST_LOG"); if kill -0 "${pid#watch:}" 2>/dev/null; then fail 'Cartty survived watcher shutdown'; fi
  cmp "$work/release" release.p8
  no_workspace || fail 'watcher left a work directory'
done
[[ ! -e $TEST_LOG.tmux ]] || fail 'watcher invoked tmux'
printf 'Cartty checks passed.\n'
