# shellcheck shell=bash
# kube - is Kubernetes access set up right? Checks (no network):
#   - every file in KUBECONFIG exists and isn't readable by others
#   - a current context is set
#   - the auth plugin it needs (aws, gke-gcloud-auth-plugin, kubelogin …) is installed
#   - its client certificate isn't expiring
# `shellctl doctor` also checks the API server answers.
#
# USERSETUP_KUBE_CERT_WARN_DAYS (default 30) sets how early the
# certificate warning starts.

_us_check_kube() {
    have kubectl || return 0
    local cfg=${KUBECONFIG:-$HOME/.kube/config} f mode
    local -a files
    IFS=: read -ra files <<<"$cfg"
    local any=
    for f in "${files[@]}"; do
        [[ -n $f ]] || continue
        if [[ ! -e $f ]]; then
            [[ -n $KUBECONFIG ]] && us_notice warn "KUBECONFIG names a missing file: ${f/#$HOME/\~}"
            continue
        fi
        any=1
        mode=$(stat -c %a "$f" 2>/dev/null)
        if [[ $mode =~ [0-7]([1-7][0-7]|[0-7][1-7])$ ]]; then
            us_notice warn "${f/#$HOME/\~} is readable by others (mode $mode). Run: chmod 600 ${f/#$HOME/\~}"
        fi
    done
    [[ -n $any ]] || return 0

    local ctx
    ctx=$(kubectl config current-context 2>/dev/null)
    if [[ -z $ctx ]]; then
        us_notice info "kubectl has no current context. Pick one: kctx"
        return 0
    fi

    local exec_cmd
    exec_cmd=$(kubectl config view --minify -o 'jsonpath={.users[0].user.exec.command}' 2>/dev/null)
    if [[ -n $exec_cmd ]] && ! have "$exec_cmd" && [[ ! -x $exec_cmd ]]; then
        us_notice warn "Kube context '$ctx' logs in with '$exec_cmd', which isn't installed."
    fi

    local cert end when now days warn=${USERSETUP_KUBE_CERT_WARN_DAYS:-30}
    cert=$(kubectl config view --raw --minify -o 'jsonpath={.users[0].user.client-certificate-data}' 2>/dev/null)
    if [[ -n $cert ]] && have openssl; then
        end=$(base64 -d <<<"$cert" 2>/dev/null | openssl x509 -noout -enddate 2>/dev/null)
        end=${end#notAfter=}
        if [[ -n $end ]] && when=$(date -d "$end" +%s 2>/dev/null); then
            printf -v now '%(%s)T' -1
            days=$(( (when - now) / 86400 ))
            if (( when <= now )); then
                us_notice err "Kube context '$ctx': client certificate expired on $end."
            elif (( days <= warn )); then
                us_notice warn "Kube context '$ctx': client certificate expires in $days days ($end)."
            fi
        fi
    fi
}
_us_check_kube
