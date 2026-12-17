#!/usr/bin/env bash
# install.sh - point your shell at this repo. Safe to run again any time.
#
#   ./install.sh               install, backing up whatever it replaces
#   ./install.sh --dry-run     show what it would do, change nothing
#   ./install.sh --uninstall   put the most recent backup back
#
# It writes small stubs to ~/.bashrc, ~/.bash_profile, ~/.bash_logout and
# ~/.inputrc that source the files in this repo, so a `git pull` here is
# all an update takes. The stubs (rather than symlinks) mean installers
# that append to ~/.bashrc - conda, sdkman, IDEs - change your home
# file, never the repo; `shellctl doctor` points those lines out.

set -euo pipefail

repo=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)
config_dir=${XDG_CONFIG_HOME:-$HOME/.config}/user-setup
state_dir=${XDG_STATE_HOME:-$HOME/.local/state}/user-setup
backup_root=$state_dir/backups
marker='# ---- user-setup: end ----'
managed=(.bashrc .bash_profile .bash_logout .inputrc)

dry=
mode=install
for arg; do
    case $arg in
        -n | --dry-run) dry=1 ;;
        --uninstall) mode=uninstall ;;
        -h | --help) sed -n '2,13s/^# \{0,1\}//p' "$0"; exit 0 ;;
        *) echo "install.sh: unknown option $arg" >&2; exit 2 ;;
    esac
done

say() { printf '  %s\n' "$*"; }
run() {
    if [[ -n $dry ]]; then printf '  [dry-run] %s\n' "$*"; else "$@"; fi
}

is_stub() { [[ -f $1 ]] && grep -q 'managed by user-setup' "$1"; }

# Lines another program appended below the marker in an existing stub,
# carried over when the stub is rewritten.
tail_of() {
    if is_stub "$1"; then sed -n "/^$marker\$/,\$p" "$1" | sed 1d; fi
}

stub_body() {
    local q
    printf -v q '%q' "$repo"
    case $1 in
        .bashrc)
            cat <<EOF
# ~/.bashrc - managed by user-setup ($repo)
# Rewritten by install.sh: put your own settings in ~/.config/user-setup/
# (run: shellctl help), not here.
USERSETUP_HOME=$q
if [ -r "\$USERSETUP_HOME/home/bashrc" ]; then
    . "\$USERSETUP_HOME/home/bashrc"
elif [ -f /etc/bashrc ]; then
    . /etc/bashrc    # repo gone: fall back to the system defaults
    case \$- in *i*) echo "user-setup: not loaded: \$USERSETUP_HOME is missing. Re-clone it, or run install.sh from its new place." >&2 ;; esac
fi
EOF
            ;;
        .bash_profile)
            cat <<EOF
# ~/.bash_profile - managed by user-setup ($repo)
# Login shells. Everything is set up in ~/.bashrc so that terminal tabs,
# which aren't login shells, match.
if [ -r $q/home/bash_profile ]; then
    . $q/home/bash_profile
elif [ -f ~/.bashrc ]; then
    . ~/.bashrc
fi
EOF
            ;;
        .bash_logout)
            cat <<EOF
# ~/.bash_logout - managed by user-setup ($repo)
[ -r $q/home/bash_logout ] && . $q/home/bash_logout
EOF
            ;;
        .inputrc)
            echo "# ~/.inputrc - managed by user-setup ($repo)"
            [[ -r /etc/inputrc ]] && echo "\$include /etc/inputrc"
            echo "\$include $repo/home/inputrc"
            ;;
    esac
    echo "$marker"
    echo "# Lines below were added by other programs. They still work; consider"
    echo "# moving them to ~/.config/user-setup/local.sh (shellctl doctor lists them)."
}

# Problems that would leave the setup installed but never loaded.
preflight() {
    local shell ver problems=0
    shell=$(getent passwd "$(id -un)" 2>/dev/null | cut -d: -f7)
    shell=${shell:-$SHELL}
    if [[ ${shell##*/} != bash ]]; then
        say "WARNING: your login shell is $shell, so bash's startup files are never read."
        say "         Switch with: chsh -s $(command -v bash)   (then log out and back in)"
        problems=1
    fi
    ver=$(bash -c 'echo "${BASH_VERSINFO[0]}.${BASH_VERSINFO[1]}"')
    if [[ ${ver%%.*} -lt 4 || ( ${ver%%.*} -eq 4 && ${ver#*.} -lt 4 ) ]]; then
        say "WARNING: bash here is $ver; user-setup needs 4.4+, so shells will only get the"
        say "         system defaults (and say so at startup)."
        problems=1
    fi
    (( problems )) && echo
    return 0
}

install() {
    local stamp backup f target old_tail
    stamp=$(date +%Y%m%d-%H%M%S)
    backup="$backup_root/$stamp"

    echo "user-setup: installing from $repo"
    preflight
    for f in "${managed[@]}"; do
        target="$HOME/$f"
        old_tail=$(tail_of "$target" | sed '1,2{/^# Lines below were added\|^# moving them to/d}')
        if [[ -e $target || -L $target ]] && ! is_stub "$target"; then
            run mkdir -p "$backup"
            run mv "$target" "$backup/$f"
            say "backed up ~/$f -> ${backup/#$HOME/\~}/$f"
        fi
        if [[ -n $dry ]]; then
            say "[dry-run] write stub ~/$f"
        else
            { stub_body "$f"; [[ -n $old_tail ]] && printf '%s\n' "$old_tail"; } >"$target.user-setup.tmp"
            mv "$target.user-setup.tmp" "$target"
            say "wrote ~/$f"
        fi
    done

    # Superseded by rc.d/75-venv.sh and rc.d/70-git.sh: keeping both would
    # run two venv switchers.
    if [[ -f $HOME/.bashrc.d/dev-prompt.sh ]] && grep -q '_dev_venv' "$HOME/.bashrc.d/dev-prompt.sh"; then
        run mkdir -p "$backup/.bashrc.d"
        run mv "$HOME/.bashrc.d/dev-prompt.sh" "$backup/.bashrc.d/"
        say "moved ~/.bashrc.d/dev-prompt.sh to the backup (its venv + git prompt are built in now)"
    fi

    run mkdir -p "$config_dir/local.d"
    for f in config.sh env.sh local.sh; do
        if [[ ! -e $config_dir/$f ]]; then
            run cp "$repo/templates/$f" "$config_dir/$f"
            say "created ${config_dir/#$HOME/\~}/$f"
        fi
    done
    [[ -e $config_dir/disabled ]] || run touch "$config_dir/disabled"

    if [[ -d $backup ]]; then
        echo
        echo "Your previous files are in ${backup/#$HOME/\~}. Lines in them that weren't"
        echo "comments - check each is covered, or copy it to ~/.config/user-setup/local.sh:"
        for f in "${managed[@]}"; do
            [[ -f $backup/$f ]] || continue
            grep -v '^[[:space:]]*\(#\|$\)' "$backup/$f" | sed "s|^|    $f: |" || true
        done
    fi
    echo
    echo "Done. Open a new terminal (or: exec bash -l), then try: shellctl doctor"
}

uninstall() {
    local latest f
    latest=$(ls -1d "$backup_root"/*/ 2>/dev/null | sort | tail -1 || true)
    echo "user-setup: uninstalling"
    for f in "${managed[@]}"; do
        if [[ -n $latest && -e $latest$f ]]; then
            run cp -a "$latest$f" "$HOME/$f"
            say "restored ~/$f from ${latest/#$HOME/\~}"
        elif is_stub "$HOME/$f"; then
            run rm "$HOME/$f"
            say "removed ~/$f (there was none before)"
        fi
    done
    if [[ -n $latest && -f $latest.bashrc.d/dev-prompt.sh ]]; then
        run mkdir -p "$HOME/.bashrc.d"
        run cp -a "$latest.bashrc.d/dev-prompt.sh" "$HOME/.bashrc.d/"
        say "restored ~/.bashrc.d/dev-prompt.sh"
    fi
    echo "Your settings in ${config_dir/#$HOME/\~} were kept. Open a new terminal."
}

"$mode"
