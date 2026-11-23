# shellcheck shell=bash
# editor - EDITOR, VISUAL and PAGER, from whatever is installed.

if [[ -z $EDITOR ]]; then
    for _us_e in nvim vim vi nano; do
        if have "$_us_e"; then export EDITOR=$_us_e; break; fi
    done
    unset _us_e
fi
[[ -n $EDITOR && -z $VISUAL ]] && export VISUAL=$EDITOR

if have less; then
    export PAGER=${PAGER:-less}
    # -R colours, -F quit if one screen, -i smart case search, -M long prompt
    export LESS=${LESS:--R -F -i -M}
fi
