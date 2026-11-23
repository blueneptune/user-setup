# shellcheck shell=bash
# git - branch and state for the prompt.
#
# Uses git's own __git_ps1, which copes with detached HEADs, rebases and
# merges. It only runs inside a working copy (found without forking), so
# prompts elsewhere stay instant. In a huge repo where the dirty check is
# slow:  git config bash.showDirtyState false

have git || return 0

if ! declare -F __git_ps1 >/dev/null; then
    for _us_f in /usr/share/git-core/contrib/completion/git-prompt.sh \
                 /usr/lib/git-core/git-sh-prompt \
                 /usr/share/git/completion/git-prompt.sh \
                 /etc/bash_completion.d/git-prompt; do
        # shellcheck source=/dev/null
        [[ -r $_us_f ]] && { . "$_us_f"; break; }
    done
    unset _us_f
fi

# Marks after the branch: * unstaged, + staged, $ stash, % untracked,
# < behind, > ahead, <> diverged, = in sync with upstream.
GIT_PS1_SHOWDIRTYSTATE=${GIT_PS1_SHOWDIRTYSTATE-1}
GIT_PS1_SHOWSTASHSTATE=${GIT_PS1_SHOWSTASHSTATE-1}
GIT_PS1_SHOWUNTRACKEDFILES=${GIT_PS1_SHOWUNTRACKEDFILES-1}
GIT_PS1_SHOWUPSTREAM=${GIT_PS1_SHOWUPSTREAM-auto}
GIT_PS1_STATESEPARATOR=''

# _us_in_git: true when PWD is inside a git working copy (or GIT_DIR is set).
_us_in_git() {
    [[ -n $GIT_DIR ]] && return 0
    local d=$PWD
    while :; do
        [[ -e $d/.git ]] && return 0
        [[ -n $d ]] || return 1
        d=${d%/*}
    done
}

# For the prompt: branch and marks in _us_v_git, empty outside a repo.
_us_git_hook() {
    _us_v_git=
    _us_in_git || return 0
    if declare -F __git_ps1 >/dev/null; then
        _us_v_git=$(__git_ps1 '%s')
    else
        _us_v_git=$(git symbolic-ref --short -q HEAD 2>/dev/null || git rev-parse --short HEAD 2>/dev/null)
    fi
}
us_add_hook _us_git_hook
