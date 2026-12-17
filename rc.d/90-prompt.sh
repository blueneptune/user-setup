# shellcheck shell=bash
# prompt - a two-line prompt built fresh before every command:
#
#   ╭─ you@host ~/dev/project ⎇ main*+ ⎈ ctx:ns (venv) took 4.2s ✘ 1
#   ╰─❯
#
# Segments only appear when they have something to say. user@host turns
# the ssh colour over ssh and the root colour as root; the ❯ turns red
# when the last command failed; "took" shows for commands over
# USERSETUP_PROMPT_DURATION_MIN seconds.
#
# Settings (config.sh):
#   USERSETUP_PROMPT_STYLE=oneline      # everything on one line
#   USERSETUP_PROMPT_USERHOST=auto      # always (default) / never /
#                                       # auto: only over ssh, as root or in a container
#   USERSETUP_PROMPT_DURATION_MIN=3
#   PROMPT_DIRTRIM=4                    # keep the last N path components

: "${USERSETUP_PROMPT_STYLE:=twoline}"
: "${USERSETUP_PROMPT_USERHOST:=always}"
: "${USERSETUP_PROMPT_DURATION_MIN:=3}"
: "${PROMPT_DIRTRIM:=4}"

if [[ -n $_us_ascii ]]; then
    declare -gA _us_glyph=([git]='git:' [kube]='k8s:' [err]='x' [char]='>' [top]='' [bot]='' [box]='[]')
else
    declare -gA _us_glyph=([git]='⎇ ' [kube]='⎈ ' [err]='✘' [char]='❯' [top]='╭─ ' [bot]='╰─' [box]='⬢ ')
fi

# " jobs:N" indexed by \j, so the job count shows without a fork.
declare -ga _us_jobs_str=('')
for (( _us_i = 1; _us_i <= 64; _us_i++ )); do _us_jobs_str[_us_i]=" jobs:$_us_i"; done
unset _us_i

# Common signals, so a Ctrl-C shows as "130 INT".
declare -gA _us_signals=([129]=HUP [130]=INT [131]=QUIT [134]=ABRT [137]=KILL [139]=SEGV [141]=PIPE [143]=TERM)

# 4.2s, 1m03s, 2h05m
_us_fmt_ms() {
    local ms=$1 s
    if [[ -z $EPOCHREALTIME ]] && (( ms < 60000 )); then
        REPLY="$(( ms / 1000 ))s"   # bash < 5.0: whole seconds only
    elif (( ms < 60000 )); then
        printf -v REPLY '%d.%ds' $(( ms / 1000 )) $(( ms % 1000 / 100 ))
    else
        s=$(( ms / 1000 ))
        if (( s < 3600 )); then printf -v REPLY '%dm%02ds' $(( s / 60 )) $(( s % 60 ))
        else printf -v REPLY '%dh%02dm' $(( s / 3600 )) $(( s % 3600 / 60 )); fi
    fi
}

# Text (branch names, venv and context names) is never pasted into PS1:
# PS1 holds ${_us_v_*} references, so a branch called `$(rm -rf ~)` or
# `a\b!` prints as itself instead of being expanded.
_us_prompt_render() {
    local -n C=_us_pc G=_us_glyph
    local r=${C[reset]} p= s=$_us_last_status pc uc hc

    if [[ -n $USERSETUP_CONTAINER ]]; then
        p+="${C[accent]}${G[box]}\${USERSETUP_CONTAINER}$r "
    fi

    local show_uh=$USERSETUP_PROMPT_USERHOST
    if [[ $show_uh == auto ]]; then
        show_uh=never
        [[ -n $SSH_CONNECTION || -n $USERSETUP_CONTAINER ]] || (( EUID == 0 )) && show_uh=always
    fi
    if [[ $show_uh == always ]]; then
        uc=${C[user]}; (( EUID == 0 )) && uc=${C[root]}
        hc=${C[host]}; [[ -n $SSH_CONNECTION ]] && hc=${C[ssh]}
        p+="$uc\\u$r${C[muted]}@$r$hc\\h$r "
    fi

    p+="${C[path]}\\w$r"

    if [[ -n $_us_v_git ]]; then
        local gc=${C[git]}
        [[ $_us_v_git == *[*+]* ]] && gc=${C[git_dirty]}
        p+=" $gc${G[git]}\${_us_v_git}$r"
    fi

    if [[ -n $_us_v_kube ]]; then
        local kc=${C[kube]}
        [[ -n $_us_kube_prod ]] && kc=${C[kube_prod]}
        p+=" $kc${G[kube]}\${_us_v_kube}$r"
    fi

    [[ -n $_us_v_venv ]] && p+=" ${C[venv]}(\${_us_v_venv})$r"

    if [[ -n $_us_last_ms ]] && (( _us_last_ms >= USERSETUP_PROMPT_DURATION_MIN * 1000 )); then
        _us_fmt_ms "$_us_last_ms"
        p+=" ${C[duration]}took $REPLY$r"
    fi

    p+="${C[jobs]}\${_us_jobs_str[\\j]}$r"

    # Failure: the status, its signal name, and every status of a pipeline.
    local failed= st
    for st in "${_us_last_pipestatus[@]}"; do (( st )) && failed=1; done
    if [[ -n $failed ]]; then
        local msg=$s
        [[ -n ${_us_signals[$s]} ]] && msg+=" ${_us_signals[$s]}"
        if (( ${#_us_last_pipestatus[@]} > 1 )); then
            local IFS='|'
            msg="${_us_last_pipestatus[*]}"
        fi
        p+=" ${C[err]}${G[err]} $msg$r"
    fi

    pc=${C[ok]}; (( s )) && pc=${C[err]}
    local char=${G[char]}
    (( EUID == 0 )) && char='#'

    if [[ $USERSETUP_PROMPT_STYLE == oneline ]]; then
        PS1="$p $pc$char$r "
    else
        PS1="${C[muted]}${G[top]}$r$p\\n${C[muted]}${G[bot]}$r$pc$char$r "
    fi
    PS2="${C[muted]}  … $r"
}
_us_render=_us_prompt_render
