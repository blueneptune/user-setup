# shellcheck shell=bash
# hints - one tip about this setup or the shell. `shellctl disable hints`
# when you've seen them all. Tips live in tips.txt; add your own there.
[[ -r $USERSETUP_HOME/tips.txt ]] || return 0
declare -a _us_tips=()
while IFS= read -r _us_l; do
    [[ -n $_us_l && $_us_l != '#'* ]] && _us_tips+=("$_us_l")
done <"$USERSETUP_HOME/tips.txt"
(( ${#_us_tips[@]} )) && us_notice tip "${_us_tc[muted]}tip:${_us_tc[reset]} ${_us_tips[RANDOM % ${#_us_tips[@]}]}"
unset _us_tips _us_l
