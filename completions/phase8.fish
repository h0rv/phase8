function __phase8_context
    set -l words (commandline -opc)
    if not set -q words[2]
        contains -- root $argv; return
    end
    if test (count $words) -eq 3; and test "$words[2]" = dev; and test "$words[3]" = --terminal
        contains -- terminal_entry $argv; return
    end
    switch $words[2]
        case init editor build types run dev completions -h --help
            not set -q words[3]; and contains -- $words[2] $argv; return
    end
    contains -- compile $argv; and return 0
    contains -- entry $argv; or return 1
    set -l value 0
    for word in $words[2..]
        if test $value = 1
            set value 0
        else
            switch $word
                case -o --path
                    set value 1
                case '-*'
                case '*'
                    return 1
            end
        end
    end
    test $value = 0
end

complete -c phase8 -f
complete -c phase8 -n '__phase8_context root' -a 'init editor build types run dev completions'
complete -c phase8 -n '__phase8_context init' -a 'lua pico8 teal fennel moonscript yuescript typescript luau'
complete -c phase8 -n '__phase8_context completions' -a 'bash zsh fish'
complete -c phase8 -n '__phase8_context root init editor build types run dev completions' -s h -l help
complete -c phase8 -n '__phase8_context dev' -l terminal -d 'Play with Cartty in the terminal'
complete -c phase8 -n '__phase8_context root entry run dev terminal_entry' -F
complete -c phase8 -n '__phase8_context root compile' -s o -r -F
complete -c phase8 -n '__phase8_context root compile' -l path -x -a '(__fish_complete_directories)'
for opt in to-lua shims lowercase no-bundle
    complete -c phase8 -n '__phase8_context root compile' -l $opt
end
