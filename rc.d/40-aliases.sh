# shellcheck shell=bash
# aliases - small conveniences. Add your own in ~/.config/user-setup/local.sh.

alias ll='ls -lhF'
alias la='ls -lAhF'
alias l='ls -CF'
alias ..='cd ..'
alias ...='cd ../..'
alias ....='cd ../../..'
alias -- -='cd -'

alias df='df -h'
alias du='du -h'
alias free='free -h'
alias mkdir='mkdir -p'
alias ports='ss -tulpn'
alias now='date "+%F %T %Z"'
alias h='history'
alias hg='history | grep -i'
alias reload='shellctl reload'

# Modern replacements, only when installed. The originals stay reachable
# with a backslash (\cat) or `command cat`.
if have eza; then
    alias ll='eza -lh --git --group-directories-first'
    alias la='eza -lah --git --group-directories-first'
    alias lt='eza --tree --level=2'
fi
have bat && alias cat='bat --paging=never --style=plain'
have batcat && ! have bat && alias bat='batcat'
have fdfind && ! have fd && alias fd='fdfind'
