# shellcheck shell=bash
# kubectl - completion, `k`, context/namespace helpers and the ⎈ prompt
# segment. Loaded only when kubectl is installed.
#
#   k ...          kubectl, with completion
#   kctx [NAME]    list contexts / switch (fzf picker when installed)
#   kns  [NAME]    list namespaces / set the current context's namespace
#   kon / koff     show / hide the ⎈ segment in this shell
#
# Settings (config.sh):
#   USERSETUP_KUBE_PROMPT=0                  # start with the segment hidden
#   USERSETUP_KUBE_PROD_PATTERN='prod|prd'   # contexts drawn in the alarm colour

us_tool kubectl || return 0
_us_kubectl=$REPLY

us_cached_source kubectl "$_us_kubectl" kubectl completion bash
alias k=kubectl
declare -F __start_kubectl >/dev/null && complete -o default -F __start_kubectl k

: "${USERSETUP_KUBE_PROD_PATTERN:=prod|prd|live}"
_us_kube_show=${USERSETUP_KUBE_PROMPT:-1}

kon() { _us_kube_show=1; _us_kube_sig=; }
koff() { _us_kube_show=0; }

kctx() {
    if [[ -n $1 ]]; then
        kubectl config use-context "$1"
    elif have fzf; then
        local pick
        pick=$(kubectl config get-contexts -o name | fzf --height=40% --reverse --prompt='context> ') &&
            kubectl config use-context "$pick"
    else
        kubectl config get-contexts
    fi
}

kns() {
    if [[ -n $1 ]]; then
        kubectl config set-context --current --namespace="$1"
    elif have fzf; then
        local pick
        pick=$(kubectl get namespaces -o name --request-timeout=5s | sed 's|^namespace/||' |
            fzf --height=40% --reverse --prompt='namespace> ') &&
            kubectl config set-context --current --namespace="$pick"
    else
        kubectl get namespaces --request-timeout=5s
    fi
}

_us_kctx_complete() {
    local cur=${COMP_WORDS[COMP_CWORD]}
    mapfile -t COMPREPLY < <(compgen -W "$(kubectl config get-contexts -o name 2>/dev/null)" -- "$cur")
}
_us_kns_complete() {
    local cur=${COMP_WORDS[COMP_CWORD]}
    mapfile -t COMPREPLY < <(compgen -W "$(kubectl get namespaces -o name --request-timeout=3s 2>/dev/null | sed 's|^namespace/||')" -- "$cur")
}
complete -F _us_kctx_complete kctx
complete -F _us_kns_complete kns

# Prompt segment. kubectl takes ~50-100ms to start, far too slow to run
# at every prompt, so it only runs when the kubeconfig files' contents
# (or KUBECONFIG itself) change. Reading a few KB each prompt is free.
_us_kube_sig=
_us_v_kube=
_us_kube_prod=
_us_kube_hook() {
    if [[ $_us_kube_show != 1 ]]; then
        _us_v_kube=
        return 0
    fi
    local cfg=${KUBECONFIG:-$HOME/.kube/config} f body sig=
    local -a files
    IFS=: read -ra files <<<"$cfg"
    for f in "${files[@]}"; do
        [[ -r $f ]] || continue
        IFS= read -rd '' body <"$f"
        sig+="$f"$'\n'"$body"
    done
    sig="$cfg"$'\n'"$sig"
    [[ $sig == "$_us_kube_sig" ]] && return 0
    _us_kube_sig=$sig

    _us_v_kube=
    _us_kube_prod=
    local out ctx ns
    out=$(kubectl config view --minify -o 'jsonpath={.current-context}{"\t"}{..namespace}' 2>/dev/null) || return 0
    IFS=$'\t' read -r ctx ns <<<"$out"
    [[ -n $ctx ]] || return 0
    [[ $ctx =~ $USERSETUP_KUBE_PROD_PATTERN ]] && _us_kube_prod=1
    ctx=${ctx##*/}                     # EKS: arn:aws:eks:…:cluster/NAME
    (( ${#ctx} > 32 )) && ctx="${ctx:0:31}…"
    _us_v_kube="$ctx:${ns:-default}"
}
us_add_hook _us_kube_hook
