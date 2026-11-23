# shellcheck shell=bash
# kubeconfig - merge every kubeconfig in ~/.kube into KUBECONFIG.
#
# Picks up ~/.kube/config, ~/.kube/*.yaml, ~/.kube/*.yml and
# ~/.kube/configs/*, so dropping a new cluster's file in ~/.kube is all it
# takes. A KUBECONFIG you set yourself (config.sh, env.sh, or the shell
# you started from) is left alone. Turn off: USERSETUP_KUBECONFIG_AUTOMERGE=0

[[ ${USERSETUP_KUBECONFIG_AUTOMERGE:-1} == 1 ]] || return 0
# Set by someone other than us: hands off.
[[ -n $KUBECONFIG && $KUBECONFIG != "$_US_KUBECONFIG_AUTO" ]] && return 0

_us_kc=()
for _us_f in "$HOME/.kube/config" "$HOME"/.kube/*.yaml "$HOME"/.kube/*.yml "$HOME"/.kube/configs/*; do
    [[ -f $_us_f ]] && _us_kc+=("$_us_f")
done
if (( ${#_us_kc[@]} )); then
    IFS=: eval 'KUBECONFIG="${_us_kc[*]}"'
    export KUBECONFIG _US_KUBECONFIG_AUTO=$KUBECONFIG
fi
unset _us_kc _us_f
