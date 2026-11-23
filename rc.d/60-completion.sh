# shellcheck shell=bash
# completion - make sure bash-completion is loaded (it lazily loads git,
# podman, systemctl … completions on first use).

if ! declare -F _init_completion >/dev/null && ! declare -F _comp_initialize >/dev/null; then
    for _us_f in /usr/share/bash-completion/bash_completion /etc/bash_completion /opt/homebrew/etc/profile.d/bash_completion.sh; do
        # shellcheck source=/dev/null
        [[ -r $_us_f ]] && { . "$_us_f"; break; }
    done
    unset _us_f
fi
