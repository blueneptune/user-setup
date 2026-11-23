# shellcheck shell=bash
# venv - activate a project's Python virtualenv when you cd into it, and
# deactivate it when you leave.
#
#   - The nearest .venv (or venv) going up from the current directory is
#     used, as long as it is below one of USERSETUP_VENV_ROOTS (default:
#     your home). Moving to another project switches to its venv.
#   - A venv you activated by hand is left alone.
#   - Run `deactivate` inside a project and it stays off until you leave.
#
# Settings (config.sh):
#   USERSETUP_VENV_ROOTS=("$HOME/development")
#   USERSETUP_VENV_DIRS=(.venv venv .env-py)
#   USERSETUP_VENV_ANNOUNCE=1   # print a line on each switch

[[ -n ${USERSETUP_VENV_ROOTS+set} ]] || USERSETUP_VENV_ROOTS=("$HOME")
[[ -n ${USERSETUP_VENV_DIRS+set} ]] || USERSETUP_VENV_DIRS=(.venv venv)

# The prompt shows the venv; stop activate scripts adding their own.
export VIRTUAL_ENV_DISABLE_PROMPT=1

_us_venv_auto=      # the venv this module activated
_us_venv_skip=      # a venv you deactivated by hand: not re-activated

# Nearest venv for PWD in REPLY (empty when none).
_us_venv_find() {
    REPLY=
    local root dir name
    for root in "${USERSETUP_VENV_ROOTS[@]}"; do
        root=${root%/}
        [[ $PWD/ == "$root"/?* ]] || continue
        dir=$PWD
        while [[ $dir != "$root" && -n $dir ]]; do
            for name in "${USERSETUP_VENV_DIRS[@]}"; do
                if [[ -f $dir/$name/bin/activate ]]; then
                    REPLY=$dir/$name
                    return 0
                fi
            done
            dir=${dir%/*}
        done
        return 1
    done
    return 1
}

_us_venv_hook() {
    _us_venv_find
    local found=$REPLY

    # You ran `deactivate` on ours: stay off until you leave that project.
    if [[ -n $_us_venv_auto && -z $VIRTUAL_ENV ]]; then
        _us_venv_skip=$_us_venv_auto
        _us_venv_auto=
    fi
    [[ -n $_us_venv_skip && $found != "$_us_venv_skip" ]] && _us_venv_skip=

    # Someone else's venv (activated by hand, `poetry shell` …): hands off.
    if [[ -n $VIRTUAL_ENV && $VIRTUAL_ENV != "$_us_venv_auto" ]]; then
        _us_venv_auto=
        return 0
    fi

    [[ $found == "$VIRTUAL_ENV" ]] && return 0

    # Leaving a project, or moving to another: drop ours.
    if [[ -n $_us_venv_auto ]]; then
        declare -F deactivate >/dev/null && deactivate
        _us_venv_auto=
        [[ $USERSETUP_VENV_ANNOUNCE == 1 && -z $found ]] && us_notice muted "venv off"
    fi

    [[ -z $found || $found == "$_us_venv_skip" ]] && return 0
    # shellcheck source=/dev/null
    if . "$found/bin/activate"; then
        _us_venv_auto=$found
        [[ $USERSETUP_VENV_ANNOUNCE == 1 ]] && us_notice ok "venv ${found/#$HOME/\~}"
    fi
}
us_add_hook _us_venv_hook

# Venv name for the prompt in _us_v_venv. uv/venv dirs are usually all
# called .venv, so those are named after their project instead.
_us_venv_name_hook() {
    _us_v_venv=
    [[ -n $VIRTUAL_ENV ]] || return 0
    _us_v_venv=${VIRTUAL_ENV##*/}
    if [[ $_us_v_venv == .venv || $_us_v_venv == venv ]]; then
        _us_v_venv=${VIRTUAL_ENV%/*}
        _us_v_venv=${_us_v_venv##*/}
    fi
}
us_add_hook _us_venv_name_hook
