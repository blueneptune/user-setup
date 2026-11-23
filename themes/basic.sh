# shellcheck shell=bash
# basic - the 8/16 ANSI colours; picked automatically on terminals
# without 256-colour support.
US_THEME=(
    [user]='32'    [host]='32'     [root]='1;31'   [ssh]='1;33'
    [path]='1;34'  [git]='35'      [git_dirty]='33' [venv]='36'
    [kube]='34'    [kube_prod]='1;37;41'
    [ok]='32'      [info]='36'     [warn]='33'     [err]='31'
    [tip]='36'     [muted]='90'    [accent]='36'   [duration]='33'
    [jobs]='35'
)
