# shellcheck shell=bash
# direnv - per-directory environment from .envrc (`direnv allow` once per file).
#
# direnv's own hook goes in PROMPT_COMMAND ahead of ours and would hide
# the last command's status from the prompt, so it runs as a hook instead.
us_tool direnv || return 0
_us_direnv_hook() { eval "$(direnv export bash)"; }
us_add_hook _us_direnv_hook
