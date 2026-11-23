# shellcheck shell=bash
# history - a long, timestamped history that survives many terminals.

HISTSIZE=100000
HISTFILESIZE=200000
HISTCONTROL=ignoreboth:erasedups        # no dups, no lines starting with a space
HISTIGNORE='ls:ll:la:bg:fg:jobs:history:clear:exit'
HISTTIMEFORMAT='%F %T  '
shopt -s histappend cmdhist lithist

# Write each command as it finishes, so a crashed or closed terminal
# doesn't lose its history. USERSETUP_HISTORY_SHARE=1 also reads other
# terminals' commands into this one at every prompt.
_us_history_hook() {
    history -a
    [[ $USERSETUP_HISTORY_SHARE == 1 ]] && history -n
}
us_add_hook _us_history_hook
