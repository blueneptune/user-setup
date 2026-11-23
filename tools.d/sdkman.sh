# shellcheck shell=bash
# sdkman - JVM toolchains (java, gradle, maven …).
export SDKMAN_DIR=${SDKMAN_DIR:-$HOME/.sdkman}
[[ -s $SDKMAN_DIR/bin/sdkman-init.sh ]] || return 0
_us_tools[sdkman]=$SDKMAN_DIR
# shellcheck source=/dev/null
. "$SDKMAN_DIR/bin/sdkman-init.sh"
