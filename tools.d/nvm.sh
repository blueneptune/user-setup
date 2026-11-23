# shellcheck shell=bash
# nvm - Node version manager. nvm.sh takes ~0.3s to load, so it loads the
# first time you run nvm, node, npm, npx or corepack.
export NVM_DIR=${NVM_DIR:-$HOME/.nvm}
[[ -s $NVM_DIR/nvm.sh ]] || return 0
_us_tools[nvm]=$NVM_DIR/nvm.sh

_us_nvm_load() {
    unset -f nvm node npm npx corepack _us_nvm_load
    # shellcheck source=/dev/null
    . "$NVM_DIR/nvm.sh"
    [[ -r $NVM_DIR/bash_completion ]] && . "$NVM_DIR/bash_completion"
}
for _us_c in nvm node npm npx corepack; do
    # Don't shadow a node that is already installed system-wide.
    [[ $_us_c != nvm ]] && have "$_us_c" && continue
    eval "$_us_c() { _us_nvm_load; $_us_c \"\$@\"; }"
done
unset _us_c
