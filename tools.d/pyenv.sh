# shellcheck shell=bash
# pyenv - per-project Python versions (.python-version).
export PYENV_ROOT=${PYENV_ROOT:-$HOME/.pyenv}
path_prepend "$PYENV_ROOT/bin"
us_tool pyenv || return 0
us_cached_source pyenv "$REPLY" pyenv init - bash
