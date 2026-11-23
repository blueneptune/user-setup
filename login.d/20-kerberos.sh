# shellcheck shell=bash
# kerberos - say when your Kerberos ticket (IPA/AD logins) has expired.
have klist || return 0
# A credential cache exists but holds no valid ticket.
if klist >/dev/null 2>&1 && ! klist -s 2>/dev/null; then
    us_notice warn "Your Kerberos ticket has expired. Run: kinit"
fi
