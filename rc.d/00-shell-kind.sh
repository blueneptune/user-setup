# shellcheck shell=bash
# shell-kind - work out what sort of shell this is, once, for the other
# modules and the prompt. `shellctl doctor` prints the result.
#
#   USERSETUP_SHELL_KIND  words, e.g. "login ssh tmux" or "nonlogin container"
#   us_is WORD            test for one of them

declare -ga _us_kind=()
if shopt -q login_shell; then _us_kind+=(login); else _us_kind+=(nonlogin); fi
[[ -n $SSH_CONNECTION || -n $SSH_TTY ]] && _us_kind+=(ssh)
[[ -n $TMUX ]] && _us_kind+=(tmux)
[[ -n $STY ]] && _us_kind+=(screen)
(( EUID == 0 )) && _us_kind+=(root)
[[ -n $SUDO_USER ]] && _us_kind+=(sudo)
(( SHLVL > 1 )) && [[ -z $TMUX && -z $STY ]] && _us_kind+=(nested)

# Containers: toolbox/distrobox/podman write /run/.containerenv, docker /.dockerenv.
USERSETUP_CONTAINER=
if [[ -f /run/.containerenv ]]; then
    _us_kind+=(container)
    while IFS= read -r _us_l; do
        [[ $_us_l == name=* ]] && { _us_l=${_us_l#name=}; USERSETUP_CONTAINER=${_us_l//\"/}; }
    done </run/.containerenv 2>/dev/null
    : "${USERSETUP_CONTAINER:=container}"
    unset _us_l
elif [[ -f /.dockerenv ]]; then
    _us_kind+=(container)
    USERSETUP_CONTAINER=docker
fi

case "$TERM_PROGRAM:$TERMINAL_EMULATOR" in
    vscode:*) _us_kind+=(ide) ;;
    *:JetBrains*) _us_kind+=(ide) ;;
esac

USERSETUP_SHELL_KIND="${_us_kind[*]}"
us_is() { [[ " $USERSETUP_SHELL_KIND " == *" $1 "* ]]; }
