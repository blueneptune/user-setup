# shellcheck shell=bash
# update-check - tell you when the user-setup repo has new commits.
#
# Fetches in the background at most once a day, so it never slows the
# shell down; the notice appears at the next check after a fetch finds
# something. `shellctl update` pulls and reloads.

_us_check_updates() {
    local repo=$USERSETUP_HOME behind
    [[ -d $repo/.git ]] && have git || return 0
    git -C "$repo" rev-parse --verify -q '@{upstream}' >/dev/null 2>&1 || return 0
    behind=$(git -C "$repo" rev-list --count 'HEAD..@{upstream}' 2>/dev/null)
    if (( behind > 0 )); then
        us_notice info "user-setup has $behind new commit$( (( behind == 1 )) || echo s). Run: shellctl update"
    fi
    if us_stamp_due update-fetch 86400; then
        us_stamp_set update-fetch
        (GIT_TERMINAL_PROMPT=0 git -C "$repo" fetch --quiet >/dev/null 2>&1 &)
    fi
}
_us_check_updates
