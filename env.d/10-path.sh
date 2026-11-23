# shellcheck shell=bash
# path - search paths for the tools people install in their home.
#
# Only directories that exist are added, so this list can name every
# common location: install Go or Rust later and its bin dir just appears.
# Add your own in config.sh:  USERSETUP_PATH_EXTRA=("$HOME/opt/foo/bin")

# Yours first, ahead of the system's.
path_prepend "$HOME/.local/bin" "$HOME/bin"

# Per-language and per-tool install locations.
path_append \
    "${CARGO_HOME:-$HOME/.cargo}/bin" \
    "${GOPATH:-$HOME/go}/bin" \
    "${KREW_ROOT:-$HOME/.krew}/bin" \
    "${PNPM_HOME:-$HOME/.local/share/pnpm}" \
    "$HOME/.npm-global/bin" \
    "$HOME/.deno/bin" \
    "$HOME/.bun/bin" \
    "$HOME/.dotnet/tools" \
    "$HOME/.local/share/JetBrains/Toolbox/scripts"

[[ ${#USERSETUP_PATH_EXTRA[@]} -gt 0 ]] && path_append "${USERSETUP_PATH_EXTRA[@]}"
