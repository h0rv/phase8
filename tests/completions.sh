#!/usr/bin/env bash
set -eu
root=$(cd "$(dirname "$0")/.." && pwd)
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
cd "$work"
mkdir 'asset dir'
touch artifact.lua
export PHASE8_COMPLETIONS="$root/completions" TERM=xterm HOME="$work" INPUTRC=/dev/null

# Drive real Tab completion. A shell function records the resulting arguments
# instead of running the CLI; the fixture names also check quoting and filtering.
if (($# == 0)); then
    set -- bash zsh
    if command -v fish >/dev/null; then set -- "$@" fish; else echo 'skip: fish not on PATH'; fi
fi
for shell do
    SHELL_UNDER_TEST=$shell expect <<'TCL'
log_user [info exists env(DEBUG_COMPLETIONS)]
set timeout 5
set shell $env(SHELL_UNDER_TEST)
switch -- $shell {
    bash {
        spawn bash --noprofile --norc -i
        set setup {source "$PHASE8_COMPLETIONS/phase8.bash"; PS1='ready> '}
    }
    zsh {
        spawn zsh -f -i
        set setup {fpath=("$PHASE8_COMPLETIONS" $fpath); autoload -Uz compinit; compinit -D; PROMPT='ready> '}
    }
    fish {
        set env(TERM) dumb
        spawn fish --no-config -i
        set setup {source "$PHASE8_COMPLETIONS/phase8.fish"; function fish_prompt; printf 'ready> '; end}
    }
    default {error "unknown shell: $shell"}
}
if {$shell eq "fish"} {
    append setup {; function phase8; printf '\nRESULT'; printf '<%s>' $argv; printf '\n'; end}
} else {
    append setup {; phase8() { printf '\nRESULT'; printf '<%s>' "$@"; printf '\n'; };}
}
send -- "$setup\r"
proc prompt {} {
    expect {
        -exact "ready> " {}
        timeout {error "shell prompt not found"}
        eof {error "shell exited"}
    }
}
prompt
proc check {input result} {
    global shell
    send -- "phase8 $input\t\r"
    expect {
        -re {\nRESULT([^\r\n]*)\r?\n} {
            set actual $expect_out(1,string)
            if {$actual ne $result} {error "$shell: $input: expected $result, got $actual"}
        }
        timeout {error "$shell: no result for $input"}
    }
    prompt
}
foreach cmd {init editor build types run dev completions} {
    check [string range $cmd 0 1] "<$cmd>"
}
foreach {prefix language} {lu lua pi pico8 te teal fe fennel mo moonscript yu yuescript ty typescript} {
    check "init $prefix" "<init><$language>"
}
foreach name {bash zsh fish} {check "completions [string index $name 0]" "<completions><$name>"}
check --he <--help>
foreach cmd {init editor build types run dev completions} {check "$cmd --he" "<$cmd><--help>"}
foreach opt {--shims --lowercase --no-bundle --to-lua --path} {check [string range $opt 0 3] "<$opt>"}
if {$shell eq "zsh"} {set dir {asset dir}} else {set dir {asset dir/}}
check {--path a} "<--path><$dir>"
check {--path art} <--path><art>
check {--path . art} <--path><.><artifact.lua>
check {artifact.lua --shi} <artifact.lua><--shims>
check {-o art} <-o><artifact.lua>
check {--to-lua art} <--to-lua><artifact.lua>
check art <artifact.lua>
foreach cmd {dev run} {check "$cmd art" "<$cmd><artifact.lua>"}
check {dev --ter} <dev><--terminal>
check {dev --terminal art} <dev><--terminal><artifact.lua>
check {run --ter} <run><--ter>
check {editor art} <editor><art>
check {init art} <init><art>
check {completions fish --he} <completions><fish><--he>
send -- "exit\r"
expect eof
puts "passed: $shell completions"
TCL
done
