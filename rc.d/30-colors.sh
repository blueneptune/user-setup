# shellcheck shell=bash
# colors - colour for ls, grep, diff, ip, man pages and gcc.
(( USERSETUP_COLOR_DEPTH > 0 )) || return 0

# LS_COLORS: Fedora/RHEL set it in /etc/profile.d/colorls.sh; elsewhere ask dircolors.
if [[ -z $LS_COLORS ]] && us_which dircolors; then
    us_cached_source dircolors "$REPLY" dircolors -b
fi
alias ls='ls --color=auto'
alias grep='grep --color=auto'
alias egrep='grep -E --color=auto'
alias fgrep='grep -F --color=auto'
alias diff='diff --color=auto'
have ip && alias ip='ip -color=auto'

# Man pages through less, with colour for bold/underline.
export LESS_TERMCAP_md=${_us_tc[accent]}$'\e[1m'      # bold: headings
export LESS_TERMCAP_us=${_us_tc[git]}$'\e[4m'         # underline: arguments
export LESS_TERMCAP_so=$'\e[7m'                       # standout: status line, search hits
export LESS_TERMCAP_me=$'\e[0m' LESS_TERMCAP_ue=$'\e[0m' LESS_TERMCAP_se=$'\e[0m'
export GROFF_NO_SGR=1
export GCC_COLORS='error=01;31:warning=01;35:note=01;36:caret=01;32:locus=01:quote=01'
