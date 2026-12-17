# shellcheck shell=bash
# lib/core.sh - helpers every module can use.
#
# Sourced first, by every bash that reads ~/.bashrc (scripts and
# `ssh host cmd` included), so nothing in here forks or prints.
#
# Writing a module:
#   - Modules are sourced from inside a function. Plain assignments are
#     global; `local` is scoped to the loader; use `declare -g`/`-gA` for
#     global arrays.
#   - `return 0` ends a module early, e.g. `us_tool helm || return 0`.
#   - The module's name is its file name without the NN- prefix and .sh,
#     and `shellctl disable <name>` turns it off.

USERSETUP_CONFIG_DIR="${USERSETUP_CONFIG_DIR:-${XDG_CONFIG_HOME:-$HOME/.config}/user-setup}"
USERSETUP_CACHE_DIR="${USERSETUP_CACHE_DIR:-${XDG_CACHE_HOME:-$HOME/.cache}/user-setup}"
USERSETUP_STATE_DIR="${USERSETUP_STATE_DIR:-${XDG_STATE_HOME:-$HOME/.local/state}/user-setup}"

# ---------------------------------------------------------------- lookups

# have NAME: true when NAME is an executable on PATH.
have() { type -P "$1" >/dev/null 2>&1; }

# us_which NAME: like `type -P` but sets REPLY instead of printing.
us_which() {
    REPLY=
    hash "$1" 2>/dev/null && REPLY=${BASH_CMDS[$1]}
    [[ -n $REPLY ]]
}

# us_tool NAME: us_which, and remember NAME as a discovered tool for
# `shellctl doctor`. Use at the top of tools.d modules.
declare -gA _us_tools=()
us_tool() {
    us_which "$1" || return 1
    _us_tools[$1]=$REPLY
}

# ------------------------------------------------------------------- PATH

# path_prepend DIR...: put existing DIRs at the front of PATH, in the
# order given. Directories already on PATH stay where they are.
path_prepend() {
    local i dir
    for (( i = $#; i > 0; i-- )); do
        dir=${!i}
        [[ -d $dir ]] || continue
        case ":$PATH:" in *":$dir:"*) continue ;; esac
        PATH="$dir${PATH:+:$PATH}"
    done
    export PATH
}

# path_append DIR...: put existing DIRs at the end of PATH.
path_append() {
    local dir
    for dir; do
        [[ -d $dir ]] || continue
        case ":$PATH:" in *":$dir:"*) continue ;; esac
        PATH="${PATH:+$PATH:}$dir"
    done
    export PATH
}

# -------------------------------------------------------- module toggles

# Disabled modules: one name per line in $USERSETUP_CONFIG_DIR/disabled
# (managed by `shellctl enable/disable`), plus USERSETUP_DISABLE="a b"
# from the environment for one-off experiments.
declare -gA _us_disabled=()
_us_read_disabled() {
    _us_disabled=()
    local line name
    if [[ -r $USERSETUP_CONFIG_DIR/disabled ]]; then
        while IFS= read -r line || [[ -n $line ]]; do
            line=${line%%#*}
            line=${line//[[:space:]]/}
            [[ -n $line ]] && _us_disabled[$line]=1
        done <"$USERSETUP_CONFIG_DIR/disabled"
    fi
    for name in $USERSETUP_DISABLE; do _us_disabled[$name]=1; done
}

us_enabled() { [[ -z ${_us_disabled[$1]+set} ]]; }

# _us_module_name FILE: module name in REPLY.
_us_module_name() {
    REPLY=${1##*/}
    REPLY=${REPLY%.sh}
    REPLY=${REPLY#[0-9][0-9]-}
}

# _us_source_dir DIR: source DIR/*.sh in order, skipping disabled modules.
# With USERSETUP_PROFILE set, records how long each one took.
# _us_now: REPLY = microseconds since the epoch. bash < 5.0 has no
# EPOCHREALTIME, so there it's whole seconds (fine for "took 12s").
if [[ -n $EPOCHREALTIME ]]; then
    _us_now() { REPLY=${EPOCHREALTIME//[!0-9]/}; }
else
    _us_now() { printf -v REPLY '%(%s)T000000' -1; }
fi

declare -ga _us_timings=()
_us_source_dir() {
    local __us_sd_file __us_sd_t0 __us_sd_name
    for __us_sd_file in "$1"/*.sh; do
        [[ -r $__us_sd_file ]] || continue
        _us_module_name "$__us_sd_file"
        __us_sd_name=$REPLY
        us_enabled "$__us_sd_name" || continue
        if [[ -n $USERSETUP_PROFILE ]]; then
            _us_now; __us_sd_t0=$REPLY
            # shellcheck source=/dev/null
            . "$__us_sd_file"
            _us_now
            _us_timings+=("$(( REPLY - __us_sd_t0 )) ${1##*/}/$__us_sd_name")
        else
            # shellcheck source=/dev/null
            . "$__us_sd_file"
        fi
    done
}

# ---------------------------------------------------------- cached output

# us_cache_gen FILE BINARY CMD...: make sure FILE holds CMD's output,
# re-running CMD only when BINARY is newer than FILE (i.e. upgraded).
us_cache_gen() {
    local file=$1 bin=$2
    shift 2
    [[ -s $file && ! $bin -nt $file ]] && return 0
    [[ -d ${file%/*} ]] || mkdir -p "${file%/*}" || return 1
    if "$@" >"$file.tmp" 2>/dev/null && [[ -s $file.tmp ]]; then
        mv -f "$file.tmp" "$file"
    else
        rm -f "$file.tmp"
        return 1
    fi
}

# us_cached_source NAME BINARY CMD...: source what CMD prints (completion
# scripts, `tool init bash`), cached until BINARY is replaced. Saves the
# 20-200ms many tools take to print it in every new shell.
us_cached_source() {
    local cache="$USERSETUP_CACHE_DIR/gen/$1.bash"
    us_cache_gen "$cache" "${@:2}" || return 1
    # shellcheck source=/dev/null
    . "$cache"
}

# us_lazy_completion NAME BINARY CMD...: like us_cached_source for a
# completion script, but it's only sourced the first time you press Tab
# after NAME, so dozens of tools cost nothing at startup.
declare -gA _us_lazy_comp=()
us_lazy_completion() {
    local cache="$USERSETUP_CACHE_DIR/gen/$1.bash"
    us_cache_gen "$cache" "${@:2}" || return 1
    _us_lazy_comp[$1]=$cache
    complete -o default -F _us_lazy_complete "$1"
}
_us_lazy_complete() {
    local cmd=${1##*/}
    local file=${_us_lazy_comp[$cmd]}
    complete -r "$cmd" 2>/dev/null
    # shellcheck source=/dev/null
    [[ -r $file ]] && . "$file" && return 124   # 124: bash retries with the real completion
    return 1
}

# --------------------------------------------------------------- stamps

# us_stamp_due NAME SECONDS: true when NAME was last set over SECONDS ago
# (or never). Pure bash: the stamp file holds an epoch time.
us_stamp_due() {
    local file="$USERSETUP_STATE_DIR/stamps/$1" last now
    [[ -r $file ]] || return 0
    read -r last <"$file" || return 0
    printf -v now '%(%s)T' -1
    (( now - ${last:-0} >= $2 ))
}

us_stamp_set() {
    local dir="$USERSETUP_STATE_DIR/stamps"
    [[ -d $dir ]] || mkdir -p "$dir" || return 1
    printf '%(%s)T\n' -1 >"$dir/$1"
}

# ------------------------------------------------------------- messages

# us_notice LEVEL TEXT...: one line for login checks and shellctl.
# LEVEL: ok info warn err tip. Colours come from the theme when loaded.
us_notice() {
    local level=$1 mark
    shift
    case $level in
        ok) mark='✓' ;; info) mark='•' ;; warn) mark='!' ;;
        err) mark='✗' ;; tip) mark='›' ;; *) mark='•' ;;
    esac
    [[ -n $_us_ascii ]] && case $level in ok) mark='+' ;; err) mark='x' ;; tip) mark='>' ;; *) [[ $mark == '•' ]] && mark='*' ;; esac
    printf '%s%s%s %s\n' "${_us_tc[$level]}" "$mark" "${_us_tc[reset]}" "$*"
}

# --------------------------------------------------------- prompt hooks

# us_add_hook FUNC: run FUNC before every prompt (after the last command's
# status is saved, before the prompt is drawn). Like PROMPT_COMMAND, but
# ordered and free to clobber $?.
declare -ga _us_hooks=()
us_add_hook() {
    local h
    for h in "${_us_hooks[@]}"; do [[ $h == "$1" ]] && return 0; done
    _us_hooks+=("$1")
}

# Set by the prompt module; drawn last.
_us_render=

# Exit status and timing of the last command, for the prompt.
_us_last_status=0
declare -ga _us_last_pipestatus=()
_us_last_ms=
_us_cmd_t0=

_us_precmd() {
    # Must be first: anything else overwrites PIPESTATUS.
    _us_last_pipestatus=("${PIPESTATUS[@]}")
    _us_last_status=${_us_last_pipestatus[-1]}
    if [[ -n $_us_cmd_t0 ]]; then
        _us_now
        _us_last_ms=$(( (REPLY - _us_cmd_t0) / 1000 ))
        _us_cmd_t0=
    else
        _us_last_ms=
        # Enter on an empty line: no command ran, so don't repeat the last
        # failure. (Only when the timing trap is ours to rely on.)
        if [[ -n $_us_timing_ok ]]; then
            _us_last_status=0
            _us_last_pipestatus=(0)
        fi
    fi
    local hook
    for hook in "${_us_hooks[@]}"; do "$hook"; done
    [[ -n $_us_render ]] && "$_us_render"
    return 0
}

# Command timing. A DEBUG trap runs before every simple command; it is
# armed by the last PROMPT_COMMAND entry, so it records only the first
# command you typed after a prompt, then disarms (one [[ ]] test per
# command after that). bash 5.2 can't do this from PS0: assignments made
# while expanding a prompt don't persist.
#
# us_add_preexec FUNC: run FUNC "the command" just before a command you
# typed starts (e.g. to put it in the terminal title).
declare -ga _us_preexec_hooks=()
us_add_preexec() {
    local h
    for h in "${_us_preexec_hooks[@]}"; do [[ $h == "$1" ]] && return 0; done
    _us_preexec_hooks+=("$1")
}
_us_armed=
_us_preexec() {
    [[ -n $_us_armed ]] || return 0
    _us_armed=
    _us_now; _us_cmd_t0=$REPLY
    local h
    # BASH_COMMAND stays the trapped command while the trap runs.
    for h in "${_us_preexec_hooks[@]}"; do "$h" "$BASH_COMMAND"; done
}
_us_arm() { _us_armed=1; }

_us_install_precmd() {
    local -a pc=()
    local e
    if [[ ${PROMPT_COMMAND@a} == *a* ]]; then
        pc=("${PROMPT_COMMAND[@]}")
    elif [[ -n $PROMPT_COMMAND ]]; then
        pc=("$PROMPT_COMMAND")
    fi
    local -a keep=()
    for e in "${pc[@]}"; do
        [[ $e == _us_precmd || $e == _us_arm ]] && continue
        # bash < 5.1 string form from an earlier install: unwrap it.
        e=${e#_us_precmd$'\n'}
        e=${e%$'\n'_us_arm}
        [[ -z $e ]] && continue
        # The title module sets the title; drop the system's own
        # (/etc/bashrc's printf), which would overwrite it.
        if [[ -n $_us_title ]]; then
            case $e in *'\033]0;'* | *$'\e]0;'* | /etc/sysconfig/bash-prompt-*) continue ;; esac
        fi
        keep+=("$e")
    done
    unset PROMPT_COMMAND
    if (( BASH_VERSINFO[0] > 5 || (BASH_VERSINFO[0] == 5 && BASH_VERSINFO[1] >= 1) )); then
        declare -ga PROMPT_COMMAND=(_us_precmd "${keep[@]}" _us_arm)
    else
        # bash < 5.1 runs only a string: one command per line, ours
        # first and last (newlines are safe after a trailing ';').
        local IFS=$'\n'
        declare -g PROMPT_COMMAND="_us_precmd"$'\n'"${keep[*]}"$'\n'"_us_arm"
    fi

    # Leave someone else's DEBUG trap alone (timing just stays off).
    local current
    current=$(trap -p DEBUG)
    if [[ -z $current || $current == *_us_preexec* ]]; then
        trap _us_preexec DEBUG
        _us_timing_ok=1
    fi
}
