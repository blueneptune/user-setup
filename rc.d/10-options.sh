# shellcheck shell=bash
# options - shell behaviour.

shopt -s checkwinsize   # keep LINES/COLUMNS right after a resize
shopt -s extglob        # +(…) @(…) !(…) patterns
shopt -s globstar       # ** matches across directories
shopt -s cdspell dirspell   # fix small typos in cd and completion
shopt -s autocd         # type a directory name to cd into it
shopt -s checkjobs      # warn before exiting with jobs running
shopt -s no_empty_cmd_completion

# Ctrl-S freezing the terminal surprises everyone: free it for
# forward history search (pairs with Ctrl-R).
[[ -t 0 ]] && stty -ixon 2>/dev/null
