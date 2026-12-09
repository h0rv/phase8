_phase8() {
    local cur=${COMP_WORDS[COMP_CWORD]} commands='init editor build types run dev completions'
    local help='-h --help' opts='-o --path --shims --lowercase --no-bundle --to-lua'
    local words='' files='' entry='' value='' word i
    COMPREPLY=()
    if (( COMP_CWORD == 1 )); then
        words="$commands $help $opts"; files=-f
    else
        case ${COMP_WORDS[1]} in
            dev)
                if (( COMP_CWORD == 2 )); then words="$help --terminal"; files=-f
                elif (( COMP_CWORD == 3 )) && [[ ${COMP_WORDS[2]} == --terminal ]]; then files=-f
                fi ;;
            init|editor|build|types|run|completions)
                (( COMP_CWORD == 2 )) || return 0
                words=$help
                case ${COMP_WORDS[1]} in
                    init) words+=' lua pico8 teal fennel moonscript yuescript typescript luau' ;;
                    completions) words+=' bash zsh fish' ;;
                    run) files=-f ;;
                esac ;;
            -h|--help) return 0 ;;
            *)
                for ((i=1; i<COMP_CWORD; i++)); do
                    word=${COMP_WORDS[i]}
                    if [[ $value ]]; then value=''; continue; fi
                    case $word in
                        --path) value=-d ;;
                        -o) value=-f ;;
                        -*) ;;
                        *) entry=1 ;;
                    esac
                done
                if [[ $value ]]; then files=$value
                else words=$opts; [[ $entry ]] || files=-f
                fi ;;
        esac
    fi
    for word in $words; do
        [[ $word == "$cur"* ]] && COMPREPLY+=("$word")
    done
    if [[ $files && $cur != -* ]]; then
        while IFS= read -r word; do COMPREPLY+=("$word"); done < <(compgen "$files" -- "$cur")
    fi
}
complete -o filenames -F _phase8 phase8
