# shellcheck shell=bash
# zoxide - `z part-of-a-dir` jumps to the directory you mean; `zi` picks.
us_tool zoxide || return 0
us_cached_source zoxide "$REPLY" zoxide init bash
