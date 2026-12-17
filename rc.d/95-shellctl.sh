# shellcheck shell=bash
# shellctl - manage this setup from the shell. `shellctl help` for the list.
# A function rather than a script so `reload` and `theme` can change the
# shell you're in.

_us_shellctl_help() {
    cat <<EOF
shellctl - manage your user-setup shell ($USERSETUP_HOME)

  reload               restart this shell with the latest files
  update               git pull the repo, then reload
  list                 every module and whether it's on
  enable NAME...       turn modules (or single completions) back on
  disable NAME...      turn modules (or single completions) off
  theme [NAME]         preview the themes, or switch to NAME
  set KEY VALUE        save a setting in config.sh (e.g. set USERSETUP_PROMPT_STYLE oneline)
  check                run the login checks now (password, kube, updates)
  doctor               health report: install, tools found, kube access, timing
  timing               how long each module takes to load
  edit [config|local|env|disabled]
                       open one of your files in \$EDITOR (default: local)
  cache clear          drop cached completion scripts (they regenerate)

Your files live in ${USERSETUP_CONFIG_DIR/#$HOME/\~}:
  config.sh  settings, every shell      env.sh    environment, every shell
  local.sh   aliases/functions, interactive   local.d/*.sh  same, split up
  disabled   modules turned off
EOF
}

# Every module name, with the directory it lives in, as "dir/name" lines.
_us_modules() {
    local d f
    for d in env.d rc.d tools.d login.d; do
        for f in "$USERSETUP_HOME/$d"/*.sh; do
            [[ -r $f ]] || continue
            _us_module_name "$f"
            printf '%s/%s\n' "$d" "$REPLY"
        done
    done
}

_us_known_name() {
    local m e
    while IFS= read -r m; do [[ ${m#*/} == "$1" ]] && return 0; done < <(_us_modules)
    for e in "${_us_completion_gen[@]}" "${_us_completion_self[@]}" aws bashrc.d; do
        [[ ${e%%|*} == "$1" ]] && return 0
    done
    return 1
}

_us_shellctl_toggle() {
    local action=$1 name file="$USERSETUP_CONFIG_DIR/disabled" line changed=
    shift
    [[ $# -gt 0 ]] || { echo "usage: shellctl $action NAME..." >&2; return 2; }
    mkdir -p "$USERSETUP_CONFIG_DIR"
    [[ -f $file ]] || : >"$file"
    for name; do
        if ! _us_known_name "$name"; then
            us_notice err "no module or completion called '$name' (see: shellctl list)"
            continue
        fi
        # The command that turns things back on can't be turned off.
        if [[ $name == shellctl ]]; then
            us_notice err "shellctl can't be disabled"
            continue
        fi
        # The file without NAME, and whether NAME was in it.
        local -a others=()
        local present=
        while IFS= read -r line || [[ -n $line ]]; do
            if [[ ${line//[[:space:]]/} == "$name" ]]; then present=1; else others+=("$line"); fi
        done <"$file"
        if [[ ($action == disable && -n $present) || ($action == enable && -z $present) ]]; then
            us_notice info "$name is already ${action}d"
            continue
        fi
        [[ $action == disable ]] && others+=("$name")
        if (( ${#others[@]} )); then printf '%s\n' "${others[@]}" >"$file"; else : >"$file"; fi
        us_notice ok "${action}d $name"
        changed=1
    done
    _us_read_disabled
    [[ -n $changed ]] && us_notice info "takes effect in new shells, or now: shellctl reload"
}

# shellctl set KEY VALUE: replace KEY=... in config.sh, or append it.
_us_shellctl_set() {
    local key=$1 value=$2 file="$USERSETUP_CONFIG_DIR/config.sh" line done= q
    [[ $key =~ ^[A-Za-z_][A-Za-z0-9_]*$ && $# -eq 2 ]] || { echo "usage: shellctl set KEY VALUE" >&2; return 2; }
    mkdir -p "$USERSETUP_CONFIG_DIR"
    [[ -f $file ]] || : >"$file"
    printf -v q '%q' "$value"
    local -a out=()
    while IFS= read -r line || [[ -n $line ]]; do
        if [[ -z $done && $line =~ ^[[:space:]]*(export[[:space:]]+)?$key= ]]; then
            out+=("$key=$q"); done=1
        else
            out+=("$line")
        fi
    done <"$file"
    [[ -n $done ]] || out+=("$key=$q")
    printf '%s\n' "${out[@]}" >"$file"
    printf -v "$key" '%s' "$value"
    us_notice ok "$key=$q saved in ${file/#$HOME/\~}"
}

_us_shellctl_theme() {
    local name f
    if [[ -n $1 ]]; then
        [[ -r $USERSETUP_HOME/themes/$1.sh ]] || { us_notice err "no theme '$1'"; _us_shellctl_theme; return 1; }
        _us_shellctl_set USERSETUP_THEME "$1" >/dev/null
        us_load_theme "$1"
        us_notice ok "theme $USERSETUP_THEME_ACTIVE (saved)"
        [[ $USERSETUP_THEME_ACTIVE != "$1" ]] && us_notice info "this terminal shows $USERSETUP_COLOR_DEPTH colours, so it falls back to $USERSETUP_THEME_ACTIVE"
        return 0
    fi
    for f in "$USERSETUP_HOME"/themes/*.sh; do
        name=${f##*/}; name=${name%.sh}
        (
            us_load_theme "$name" >/dev/null
            local -n T=_us_tc
            printf '%s %-7s%s  %suser%s@%shost%s %s~/dev/app%s %s⎇ main%s%s*%s %s⎈ ctx:ns%s %s(venv)%s %s✘ 1%s\n' \
                "$( [[ $name == "${USERSETUP_THEME:-ocean}" ]] && echo '*' || echo ' ')" "$name" '' \
                "${T[user]}" "${T[reset]}" "${T[host]}" "${T[reset]}" "${T[path]}" "${T[reset]}" \
                "${T[git]}" "${T[reset]}" "${T[git_dirty]}" "${T[reset]}" "${T[kube]}" "${T[reset]}" \
                "${T[venv]}" "${T[reset]}" "${T[err]}" "${T[reset]}"
        )
    done
    echo "switch with: shellctl theme NAME"
}

_us_shellctl_list() {
    local m dir name state
    while IFS= read -r m; do
        dir=${m%/*}; name=${m#*/}
        if us_enabled "$name"; then state="${_us_tc[ok]}on ${_us_tc[reset]}"; else state="${_us_tc[muted]}off${_us_tc[reset]}"; fi
        local extra=
        [[ $dir == tools.d && -n ${_us_tools[$name]} ]] && extra="${_us_tc[muted]}${_us_tools[$name]/#$HOME/\~}${_us_tc[reset]}"
        [[ $dir == tools.d && -z ${_us_tools[$name]} && $name != completions ]] && extra="${_us_tc[muted]}(not installed)${_us_tc[reset]}"
        printf '  %-8s %-14s %s %s\n' "$dir" "$name" "$state" "$extra"
    done < <(_us_modules)
    local t found=()
    for t in "${!_us_tools[@]}"; do found+=("$t"); done
    (( ${#found[@]} )) && printf '\n  completions/tools found: %s\n' "$(printf '%s\n' "${found[@]}" | sort | tr '\n' ' ')"
    local -a off=("${!_us_disabled[@]}")
    (( ${#off[@]} )) && printf '  disabled: %s\n' "${off[*]}"
}

_us_shellctl_timing() {
    local out
    out=$(USERSETUP_PROFILE=1 USERSETUP_CHECKS_DONE=1 bash -i -c '_us_print_timings' </dev/null 2>/dev/null)
    printf '%s\n' "$out"
}

_us_print_timings() {
    if [[ -z $EPOCHREALTIME ]]; then
        echo "  bash $BASH_VERSION has no sub-second clock: whole startup and per-module"
        echo "  times need bash 5.0+."
        return 0
    fi
    local e total=0
    for e in "${_us_timings[@]}"; do (( total += ${e%% *} )); done
    printf '%s\n' "${_us_timings[@]}" | sort -rn | while read -r us name; do
        printf '  %7.1f ms  %s\n' "$(( us / 100 ))e-1" "$name"
    done
    printf '  %7.1f ms  all modules\n' "$(( total / 100 ))e-1"
    _us_now
    printf '  %7.1f ms  whole startup, including /etc/bashrc\n' "$(( (REPLY - _us_t_start) / 100 ))e-1"
}

_us_shellctl_doctor() {
    local C_ok=${_us_tc[ok]} r=${_us_tc[reset]} b=${_us_tc[bold]}
    printf '%sshell%s\n' "$b" "$r"
    echo "  bash $BASH_VERSION, kind: $USERSETUP_SHELL_KIND"
    echo "  theme: $USERSETUP_THEME_ACTIVE ($USERSETUP_COLOR_DEPTH colours), TERM=$TERM"

    printf '\n%srepo%s  %s\n' "$b" "$r" "${USERSETUP_HOME/#$HOME/\~}"
    if have git && [[ -d $USERSETUP_HOME/.git ]]; then
        local branch dirty upstream
        branch=$(git -C "$USERSETUP_HOME" symbolic-ref --short -q HEAD)
        dirty=$(git -C "$USERSETUP_HOME" status --porcelain 2>/dev/null | wc -l)
        upstream=$(git -C "$USERSETUP_HOME" rev-parse --abbrev-ref --symbolic-full-name '@{upstream}' 2>/dev/null) || upstream=
        echo "  branch ${branch:-?}, ${upstream:+tracking $upstream, }$dirty uncommitted change(s)"
        [[ -z $upstream ]] && us_notice info "no upstream: push it somewhere (git remote add origin …) to share it between machines"
    fi

    printf '\n%sinstalled files%s\n' "$b" "$r"
    local f extra
    for f in .bashrc .bash_profile .bash_logout .inputrc; do
        if [[ ! -f $HOME/$f ]]; then us_notice warn "~/$f missing (run install.sh)"; continue; fi
        if ! grep -q 'managed by user-setup' "$HOME/$f"; then us_notice warn "~/$f isn't the user-setup stub (run install.sh)"; continue; fi
        extra=$(sed -n '/^# ---- user-setup: end ----/,$p' "$HOME/$f" | sed 1d | grep -cv '^[[:space:]]*\(#\|$\)')
        if (( extra > 0 )); then
            us_notice warn "~/$f: $extra line(s) added by another program. Move them to ~/.config/user-setup/local.sh:"
            sed -n '/^# ---- user-setup: end ----/,$p' "$HOME/$f" | sed 1d | grep -v '^[[:space:]]*\(#\|$\)' | sed 's/^/      /'
        else
            us_notice ok "~/$f"
        fi
    done

    printf '\n%stools%s\n' "$b" "$r"
    local t
    local -a found=() missing=()
    for t in "${!_us_tools[@]}"; do found+=("$t"); done
    echo "  found: $(printf '%s\n' "${found[@]}" | sort | tr '\n' ' ')"
    for t in fzf zoxide direnv bat eza rg fd jq yq helm kubectx stern; do
        have "$t" || missing+=("$t")
    done
    if (( ${#missing[@]} )); then
        us_notice tip "worth a look, not installed: ${missing[*]}"
        echo "      (each is picked up automatically once it's on PATH)"
    fi

    if have kubectl; then
        printf '\n%skubernetes%s\n' "$b" "$r"
        echo "  KUBECONFIG=${KUBECONFIG/#$HOME/\~}"
        local ctx
        ctx=$(kubectl config current-context 2>/dev/null)
        echo "  context: ${ctx:-(none)}"
        if [[ -n $ctx ]]; then
            if kubectl get --raw /readyz --request-timeout=4s >/dev/null 2>&1; then
                us_notice ok "API server answers"
            else
                us_notice err "API server for '$ctx' didn't answer within 4s (VPN? expired login?)"
            fi
        fi
        # shellcheck source=/dev/null
        . "$USERSETUP_HOME/login.d/30-kube.sh"
    fi

    printf '\n%saccount%s\n' "$b" "$r"
    local pw
    # shellcheck source=/dev/null
    pw=$(. "$USERSETUP_HOME/login.d/10-password.sh")
    if [[ -n $pw ]]; then printf '%s\n' "$pw"
    else
        local exp
        exp=$(LC_ALL=C chage -l "$USER" 2>/dev/null | sed -n 's/^Password expires[[:space:]]*:[[:space:]]*//p')
        us_notice ok "password expiry: ${exp:-unknown (set USERSETUP_PASSWORD_EXPIRY_CMD)}"
    fi

    printf '\n%sstartup time%s\n' "$b" "$r"
    local timing
    timing=$(_us_shellctl_timing | tail -2)
    printf '%s\n' "${timing:-  (measured once ~/.bashrc is the user-setup stub)}"
}

shellctl() {
    local cmd=${1:-help}
    shift 2>/dev/null
    case $cmd in
        help | -h | --help) _us_shellctl_help ;;
        reload)
            # Hand our auto-activated venv back first; the new shell re-picks it.
            [[ -n $_us_venv_auto && $VIRTUAL_ENV == "$_us_venv_auto" ]] && declare -F deactivate >/dev/null && deactivate
            history -a
            if shopt -q login_shell; then exec bash -l; else exec bash; fi
            ;;
        update)
            git -C "$USERSETUP_HOME" pull --ff-only || return
            shellctl reload
            ;;
        list | ls | status) _us_shellctl_list ;;
        enable | disable) _us_shellctl_toggle "$cmd" "$@" ;;
        theme) _us_shellctl_theme "$@" ;;
        set) _us_shellctl_set "$@" ;;
        check) _us_run_login_checks force ;;
        doctor) _us_shellctl_doctor ;;
        timing) _us_shellctl_timing ;;
        edit)
            local which=${1:-local}
            case $which in
                config | local | env) which=$which.sh ;;
                disabled) ;;
                *) echo "usage: shellctl edit [config|local|env|disabled]" >&2; return 2 ;;
            esac
            mkdir -p "$USERSETUP_CONFIG_DIR"
            "${VISUAL:-${EDITOR:-vi}}" "$USERSETUP_CONFIG_DIR/$which"
            ;;
        cache)
            [[ $1 == clear ]] || { echo "usage: shellctl cache clear" >&2; return 2; }
            rm -rf "$USERSETUP_CACHE_DIR/gen" && us_notice ok "cleared; regenerated as each tool next loads"
            ;;
        *) echo "shellctl: unknown command '$cmd'" >&2; _us_shellctl_help >&2; return 2 ;;
    esac
}

_us_shellctl_complete() {
    local cur=${COMP_WORDS[COMP_CWORD]} prev=${COMP_WORDS[1]} words
    if (( COMP_CWORD == 1 )); then
        words='help reload update list enable disable theme set check doctor timing edit cache'
    else
        case $prev in
            enable | disable) words="$(_us_modules | sed 's|.*/||') ${_us_completion_gen[*]%%|*}" ;;
            theme) words=$(cd "$USERSETUP_HOME/themes" && printf '%s ' *.sh | sed 's/\.sh//g') ;;
            edit) words='config local env disabled' ;;
            cache) words='clear' ;;
            set) words='USERSETUP_THEME USERSETUP_PROMPT_STYLE USERSETUP_PROMPT_USERHOST USERSETUP_PROMPT_DURATION_MIN USERSETUP_KUBE_PROMPT USERSETUP_KUBE_PROD_PATTERN USERSETUP_PASSWORD_WARN_DAYS USERSETUP_CHECK_INTERVAL_HOURS USERSETUP_HISTORY_SHARE USERSETUP_VENV_ANNOUNCE USERSETUP_TITLE_FORMAT USERSETUP_TITLE_SSH_FORMAT USERSETUP_TITLE_COMMAND' ;;
        esac
    fi
    mapfile -t COMPREPLY < <(compgen -W "$words" -- "$cur")
}
complete -F _us_shellctl_complete shellctl
