# shellcheck shell=bash
# password - warn when your password is about to expire, or has.
#
# Reads `chage -l`, which covers local accounts (and LDAP/IPA ones when
# sssd exposes the shadow data). For anything else (Active Directory,
# a web portal) set a command that prints the expiry date, and this
# module uses that instead:
#   USERSETUP_PASSWORD_EXPIRY_CMD='my-ad-tool --pwd-expiry'
#
# USERSETUP_PASSWORD_WARN_DAYS (default 14, or chage's own warning period
# when that is longer) sets how early the warning starts.

_us_check_password() {
    local warn=${USERSETUP_PASSWORD_WARN_DAYS:-14} expires= last= key val out now when days
    if [[ -n $USERSETUP_PASSWORD_EXPIRY_CMD ]]; then
        expires=$(eval "$USERSETUP_PASSWORD_EXPIRY_CMD" 2>/dev/null) || return 0
    else
        have chage || return 0
        out=$(LC_ALL=C chage -l "$USER" 2>/dev/null) || return 0
        while IFS=: read -r key val; do
            key=${key%"${key##*[![:space:]]}"}
            val=${val#"${val%%[![:space:]]*}"}
            case $key in
                'Password expires') expires=$val ;;
                'Last password change') last=$val ;;
                'Number of days of warning before password expires')
                    [[ $val =~ ^[0-9]+$ ]] && (( val > warn )) && warn=$val ;;
            esac
        done <<<"$out"
    fi

    if [[ $last == 'password must be changed' || $expires == 'password must be changed' ]]; then
        us_notice err "Your password must be changed now. Run: passwd"
        return 0
    fi
    [[ -z $expires || $expires == never ]] && return 0

    when=$(date -d "$expires" +%s 2>/dev/null) || return 0
    printf -v now '%(%s)T' -1
    days=$(( (when - now + 86399) / 86400 ))
    if (( when <= now )); then
        us_notice err "Your password expired on $expires. Run: passwd"
    elif (( days <= warn )); then
        local level=warn
        (( days <= 3 )) && level=err
        us_notice "$level" "Your password expires in $days day$( (( days == 1 )) || echo s) ($expires). Run: passwd"
    fi
}
_us_check_password
