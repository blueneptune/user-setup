# shellcheck shell=bash
# lib/colors.sh - decide what the terminal can show and load a theme.
#
# A theme (themes/NAME.sh) maps roles to SGR codes. Modules use the roles,
# never raw colours, so `shellctl theme NAME` restyles everything:
#   _us_pc[role]  for PS1 (wrapped in \[ \] so readline counts width right)
#   _us_tc[role]  for printf/echo

declare -ga _us_roles=(
    user host root ssh path git git_dirty venv kube kube_prod
    ok info warn err tip muted accent duration jobs
)

# Colour depth in USERSETUP_COLOR_DEPTH: 0, 8 or 256. Honours NO_COLOR.
_us_color_depth() {
    if [[ -n ${NO_COLOR+set} || $TERM == dumb || -z $TERM ]]; then
        USERSETUP_COLOR_DEPTH=0
    elif [[ $COLORTERM == truecolor || $COLORTERM == 24bit || $TERM == *256color* || $TERM == *-direct ]]; then
        USERSETUP_COLOR_DEPTH=256
    else
        USERSETUP_COLOR_DEPTH=8
    fi
}

# us_load_theme [NAME]: NAME defaults to $USERSETUP_THEME, then ocean.
us_load_theme() {
    local name=${1:-${USERSETUP_THEME:-ocean}} role code
    _us_color_depth
    if (( USERSETUP_COLOR_DEPTH < 256 )) && [[ $name != basic && $name != mono ]]; then
        name=basic
    fi
    [[ -r $USERSETUP_HOME/themes/$name.sh ]] || name=ocean
    declare -gA US_THEME=()
    # shellcheck source=/dev/null
    . "$USERSETUP_HOME/themes/$name.sh"
    USERSETUP_THEME_ACTIVE=$name

    declare -gA _us_pc=() _us_tc=()
    if (( USERSETUP_COLOR_DEPTH == 0 )); then
        for role in "${_us_roles[@]}" reset bold; do _us_pc[$role]=; _us_tc[$role]=; done
        return 0
    fi
    for role in "${_us_roles[@]}"; do
        code=${US_THEME[$role]:-0}
        _us_tc[$role]=$'\e['"${code}m"
        _us_pc[$role]="\\[${_us_tc[$role]}\\]"
    done
    _us_tc[reset]=$'\e[0m'
    _us_pc[reset]="\\[${_us_tc[reset]}\\]"
    _us_tc[bold]=$'\e[1m'
    _us_pc[bold]="\\[${_us_tc[bold]}\\]"
}

# Glyphs need a UTF-8 locale; USERSETUP_ASCII=1 forces plain ASCII.
_us_ascii=
case "${LC_ALL:-${LC_CTYPE:-$LANG}}" in
    *[Uu][Tt][Ff]-8* | *[Uu][Tt][Ff]8*) [[ -n $USERSETUP_ASCII ]] && _us_ascii=1 ;;
    *) _us_ascii=1 ;;
esac
