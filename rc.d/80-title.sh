# shellcheck shell=bash
# title - name the terminal tab/window after where you are:
#
#   shell:user-setup             at the prompt: the git project, else the directory
#   shell:user-setup › make test while a command runs
#   myhost shell:user-setup      over ssh, so remote tabs stand out
#
# Uses the standard xterm title sequence (OSC 0), which VS Code, JetBrains
# IDEs, GNOME Terminal, Konsole, kitty, tmux … understand. Some only show it
# after a setting change; see the README.
#
# Settings (config.sh):
#   USERSETUP_TITLE_FORMAT='shell:%p'
#   USERSETUP_TITLE_SSH_FORMAT='%h shell:%p'
#       %p project (git root's name, else the directory's)   %d directory name
#       %w path (~/…)   %h host   %u user   %k kube context
#   USERSETUP_TITLE_COMMAND=0     don't show the running command

[[ -t 1 ]] || return 0
case $TERM in
    xterm* | vte* | gnome* | alacritty* | foot* | kitty* | wezterm* | rxvt* | \
    tmux* | screen* | konsole* | st-* | contour* | ghostty*) ;;
    *) return 0 ;;
esac

: "${USERSETUP_TITLE_FORMAT:=shell:%p}"
: "${USERSETUP_TITLE_SSH_FORMAT:=%h shell:%p}"
: "${USERSETUP_TITLE_COMMAND:=1}"
_us_title=1    # core drops /etc/bashrc's title printf when this is set

# Project name in REPLY: the directory holding .git, else the current one.
# A git repo at ~ itself (dotfiles) doesn't count as a project.
_us_title_project() {
    local d=$PWD
    while [[ -n $d && $d != "$HOME" ]]; do
        [[ -e $d/.git ]] && break
        d=${d%/*}
    done
    [[ -n $d && $d != "$HOME" ]] || d=$PWD
    if [[ $d == "$HOME" ]]; then REPLY='~'
    elif [[ $d == / ]]; then REPLY=/
    else REPLY=${d##*/}; fi
}

# The title for the current directory, in REPLY.
_us_title_text() {
    local fmt=$USERSETUP_TITLE_FORMAT p d w k
    [[ -n $SSH_CONNECTION ]] && fmt=$USERSETUP_TITLE_SSH_FORMAT
    _us_title_project
    p=$REPLY
    d=${PWD##*/}
    [[ $PWD == "$HOME" ]] && d='~'
    [[ -n $d ]] || d=/
    w=${PWD/#"$HOME"/\~}
    k=${_us_v_kube%%:*}
    # Quoted replacements: bash 5.2 would otherwise read & as "the match".
    fmt=${fmt//'%p'/"$p"}
    fmt=${fmt//'%d'/"$d"}
    fmt=${fmt//'%w'/"$w"}
    fmt=${fmt//'%h'/"${HOSTNAME%%.*}"}
    fmt=${fmt//'%u'/"$USER"}
    fmt=${fmt//'%k'/"$k"}
    # Control characters in a directory name must not reach the terminal.
    REPLY=${fmt//[[:cntrl:]]/}
}

_us_title_set() { printf '\e]0;%s\a' "$1"; }

_us_title_hook() {
    _us_title_text
    _us_title_set "$REPLY"
}
us_add_hook _us_title_hook

_us_title_preexec() {
    [[ $USERSETUP_TITLE_COMMAND == 1 ]] || return 0
    local cmd=${1//[[:cntrl:]]/ }
    (( ${#cmd} > 40 )) && cmd="${cmd:0:39}…"
    _us_title_text
    _us_title_set "$REPLY › $cmd"
}
us_add_preexec _us_title_preexec
