# shellcheck shell=bash
# fzf - fuzzy Ctrl-R history, Ctrl-T files, Alt-C cd, and **<Tab>.
us_tool fzf || return 0
_us_fzf=$REPLY

export FZF_DEFAULT_OPTS=${FZF_DEFAULT_OPTS:---height=40% --layout=reverse --border --info=inline}
have fd && export FZF_DEFAULT_COMMAND=${FZF_DEFAULT_COMMAND:-fd --type f --hidden --exclude .git}

# fzf 0.48+ prints its own integration; older ones ship the files.
if ! us_cached_source fzf "$_us_fzf" fzf --bash; then
    for _us_f in /usr/share/fzf/shell/key-bindings.bash /usr/share/doc/fzf/examples/key-bindings.bash \
                 /usr/share/fzf/completion.bash /usr/share/bash-completion/completions/fzf; do
        # shellcheck source=/dev/null
        [[ -r $_us_f ]] && . "$_us_f"
    done
    unset _us_f
fi
unset _us_fzf
