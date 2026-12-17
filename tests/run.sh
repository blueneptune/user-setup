#!/usr/bin/env bash
# tests/run.sh - install into a throwaway $HOME and exercise the shell.
# Never touches your real home. Usage: tests/run.sh [-v]
set -uo pipefail

repo=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd -P)
verbose=${1:-}
sandbox=$(mktemp -d "${TMPDIR:-/tmp}/user-setup-test.XXXXXX")
trap 'rm -rf "$sandbox"' EXIT
H=$sandbox/home
mkdir -p "$H"

pass=0 fail=0
ok() { pass=$((pass + 1)); printf '  \e[32mok\e[0m   %s\n' "$1"; }
bad() { fail=$((fail + 1)); printf '  \e[31mFAIL\e[0m %s\n' "$1"; [[ -n ${2:-} ]] && printf '%s\n' "$2" | sed 's/^/       /'; }
check() { local name=$1; shift; if "$@"; then ok "$name"; else bad "$name"; fi; }

# A clean environment: nothing from the shell running the tests leaks in.
: "${USER:=$(id -un)}"
sh_env=(env -i HOME="$H" USER="$USER" LOGNAME="${USER:-tester}" TERM=xterm-256color
    LANG=C.UTF-8 PATH="$H/bin:/usr/local/bin:/usr/bin:/bin" XDG_RUNTIME_DIR="$sandbox/run")
mkdir -p "$sandbox/run"

# Run an interactive shell fed from stdin; stdout+stderr to $out.
ish() { "${sh_env[@]}" bash -i "$@" 2>&1; }

echo "syntax"
for f in "$repo"/lib/*.sh "$repo"/{env,rc,tools,login}.d/*.sh "$repo"/themes/*.sh \
         "$repo"/home/bash{rc,_profile,_logout} "$repo"/install.sh "$repo"/templates/*.sh; do
    if ! err=$(bash -n "$f" 2>&1); then bad "bash -n ${f#"$repo"/}" "$err"; fi
done
ok "bash -n on every file"

echo "install"
printf '# old\nexport FOO=bar\n' >"$H/.bashrc"
mkdir -p "$H/.bashrc.d"
printf '_dev_venv() { :; }\n' >"$H/.bashrc.d/dev-prompt.sh"
out=$(HOME="$H" "$repo/install.sh" 2>&1)
[[ -n $verbose ]] && echo "$out"
check "stub written" grep -q 'managed by user-setup' "$H/.bashrc"
check "old .bashrc backed up" bash -c "ls '$H'/.local/state/user-setup/backups/*/.bashrc >/dev/null"
check "installer lists old custom lines" grep -q 'export FOO=bar' <<<"$out"
check "dev-prompt.sh moved aside" test ! -e "$H/.bashrc.d/dev-prompt.sh"
check "config templates created" test -f "$H/.config/user-setup/config.sh"
echo 'conda-style-line=1' >>"$H/.bashrc"
HOME="$H" "$repo/install.sh" >/dev/null 2>&1
check "reinstall keeps lines other programs appended" grep -q '^conda-style-line=1' "$H/.bashrc"
check "reinstall makes no second backup" test "$(ls "$H/.local/state/user-setup/backups" | wc -l)" -eq 1
sed -i '/conda-style-line/d' "$H/.bashrc"

# Fakes: a chage reporting expiry in 5 days, kubectl, a kubeconfig whose
# client cert expires in 10 days, a project with a venv.
mkdir -p "$H/bin" "$H/.local/bin" "$H/.kube"
exp=$(LC_ALL=C date -d '+5 days' '+%b %d, %Y')
cat >"$H/bin/chage" <<EOF
#!/bin/sh
cat <<X
Last password change					: Jan 01, 2026
Password expires					: $exp
Number of days of warning before password expires	: 7
X
EOF
chmod +x "$H/bin/chage"
if command -v kubectl >/dev/null; then
    ln -s "$(command -v kubectl)" "$H/.local/bin/kubectl"
    openssl req -x509 -newkey rsa:2048 -nodes -keyout "$sandbox/k.key" -out "$sandbox/k.crt" \
        -days 10 -subj /CN=tester >/dev/null 2>&1
    cat >"$H/.kube/config" <<EOF
apiVersion: v1
kind: Config
clusters:
- name: c1
  cluster: {server: https://127.0.0.1:1}
users:
- name: u1
  user:
    client-certificate-data: $(base64 -w0 "$sandbox/k.crt")
    client-key-data: $(base64 -w0 "$sandbox/k.key")
contexts:
- name: prod-east
  context: {cluster: c1, user: u1, namespace: payments}
- name: dev
  context: {cluster: c1, user: u1}
current-context: prod-east
EOF
    chmod 644 "$H/.kube/config"
fi
mkdir -p "$H/dev/proj/sub/.venv/bin" "$H/dev/other/.venv/bin"
for v in proj other; do
    d=$H/dev/$v
    [[ $v == proj ]] && d=$H/dev/proj/sub
    cat >"$d/.venv/bin/activate" <<EOF
VIRTUAL_ENV=$d/.venv; export VIRTUAL_ENV
deactivate() { unset VIRTUAL_ENV; unset -f deactivate; }
EOF
done

echo "non-interactive shell"
out=$("${sh_env[@]}" bash -c '. ~/.bashrc; echo "PATH=$PATH"; echo "KUBECONFIG=$KUBECONFIG"; type -t shellctl || echo no-shellctl' 2>&1)
check "silent, no errors" bash -c '! grep -qiE "error|command not found|syntax" <<<"$1"' _ "$out"
check "~/.local/bin on PATH" grep -q "PATH=$H/.local/bin:" <<<"$out"
check "interactive parts skipped" grep -q no-shellctl <<<"$out"
[[ -e $H/.kube/config ]] && check "KUBECONFIG auto-merged" grep -q "KUBECONFIG=$H/.kube/config" <<<"$out"

echo "login shell"
out=$(ish -l <<<'echo "KIND=$USERSETUP_SHELL_KIND"; exit')
[[ -n $verbose ]] && echo "$out"
check "no errors at startup" bash -c '! grep -qiE "error|command not found|syntax|unbound|bad substitution" <<<"$1"' _ "$out"
check "shell kind detected" grep -q 'KIND=login' <<<"$out"
# Login checks need a terminal; run them explicitly here.
out=$(ish <<<'shellctl check; exit')
[[ -n $verbose ]] && echo "$out"
check "password expiry warning" grep -q 'password expires in 5 days' <<<"$out"
if [[ -e $H/.kube/config ]]; then
    check "kubeconfig permission warning" grep -q 'readable by others' <<<"$out"
    check "kube client cert expiry warning" grep -qE "client certificate expires in (9|10) days" <<<"$out"
fi
check "a tip is shown" grep -q 'tip:' <<<"$out"

echo "prompt"
out=$(ish <<'EOF'
cd ~/dev/proj/sub
_us_precmd; echo "V1=$VIRTUAL_ENV N=$_us_v_venv"
cd ~/dev/other
_us_precmd; echo "V2=$VIRTUAL_ENV"
deactivate
_us_precmd; echo "V3=[$VIRTUAL_ENV]"
cd ~/dev/proj/sub; _us_precmd; echo "V4=$VIRTUAL_ENV"
cd ~; _us_precmd; echo "V5=[$VIRTUAL_ENV]"
_us_precmd; printf 'K=%s P=%s\n' "$_us_v_kube" "$_us_kube_prod"
git init -q ~/repo && cd ~/repo && touch f && git add f
_us_precmd; echo "G=$_us_v_git"
cd ~ ; mkdir -p "$HOME/\$(touch pwned)" && cd "$HOME/\$(touch pwned)" && git init -q . && git checkout -q -b 'x$(touch pwned2)'
_us_precmd; echo "GX=${PS1@P}"
exit
EOF
)
[[ -n $verbose ]] && echo "$out"
check "venv activates in a subdirectory of the project" grep -q "V1=$H/dev/proj/sub/.venv N=sub" <<<"$out"
check "venv switches between projects" grep -q "V2=$H/dev/other/.venv" <<<"$out"
check "manual deactivate is respected" grep -q 'V3=\[\]' <<<"$out"
check "venv comes back in its project" grep -q "V4=$H/dev/proj/sub/.venv" <<<"$out"
check "venv deactivates on leaving" grep -q 'V5=\[\]' <<<"$out"
if [[ -e $H/.kube/config ]]; then
    check "kube segment: context, namespace, prod flag" grep -q 'K=prod-east:payments P=1' <<<"$out"
fi
check "git branch and staged mark" grep -qE 'G=(master|main)\+' <<<"$out"
check "hostile branch/dir names aren't executed" test ! -e "$H/pwned" -a ! -e "$H/\$(touch pwned)/pwned2"

echo "prompt under a real terminal (status, duration)"
if command -v script >/dev/null; then
    cmds=$'false\necho "S=$_us_last_status"\nsleep 3.2\necho "PS1=${PS1@P}"\n(exit 130)\necho "PS1err=${PS1@P}"\n\necho "S2=$_us_last_status"\nmkdir -p ~/repo/sub; cd ~/repo/sub\nsleep 0.1\nexit'
    raw=$( (sleep 1.5; while IFS= read -r l; do printf '%s\n' "$l"; sleep 0.4; done <<<"$cmds"; sleep 4) |
        "${sh_env[@]}" script -qec "bash -i" /dev/null 2>&1 | tr -d '\r' | sed 's/\x1b\[?2004[hl]//g')
    # Without the title sequences, so output lines start where they should.
    out=$(sed 's/\x1b\][^\x07]*\x07//g' <<<"$raw")
    [[ -n $verbose ]] && echo "$out"
    check "exit status captured" grep -qa '^S=1' <<<"$out"
    check "slow command shows duration" grep -qaE '^PS1=.*took (3\.[0-9]|[34])s' <<<"$out"
    check "failure shows status and signal" grep -qaE '^PS1err=.*130 INT' <<<"$out"
    check "empty Enter clears the failure" grep -qa '^S2=0' <<<"$out"
    check "title names the git project" grep -qaF $'\e]0;shell:repo\a' <<<"$raw"
    check "title shows the running command" grep -qaF $'\e]0;shell:repo › sleep 0.1\a' <<<"$raw"
    check "system title printf removed" bash -c '! grep -qaF $'"'"'\e]0;'"'"'"$1@" <<<"$2"' _ "$USER" "$raw"
else
    echo "  (skipped: no script(1))"
fi

echo "shellctl"
out=$(ish <<'EOF'
shellctl disable hints helm nosuchthing
cat ~/.config/user-setup/disabled
shellctl enable helm
shellctl theme forest
grep USERSETUP_THEME ~/.config/user-setup/config.sh
shellctl list
exit
EOF
)
[[ -n $verbose ]] && echo "$out"
check "disable writes the file" grep -qx 'hints' <<<"$out"
check "unknown names rejected" grep -q "no module or completion called 'nosuchthing'" <<<"$out"
check "enable removes from file" bash -c "! grep -qx helm '$H/.config/user-setup/disabled'"
check "theme saved to config.sh" grep -q 'USERSETUP_THEME=forest' <<<"$out"
check "list marks disabled module off" grep -qE 'login.d +hints +.*off' <<<"$out"
out=$(ish <<<'shellctl check; exit')
check "disabled module doesn't run" bash -c '! grep -q "tip:" <<<"$1"' _ "$out"
out=$(ish <<<'shellctl timing; exit')
[[ -n $verbose ]] && echo "$out"
check "timing reports" grep -q 'whole startup' <<<"$out"
out=$(ish <<<'shellctl doctor; exit')
[[ -n $verbose ]] && echo "$out"
check "doctor runs" grep -q 'installed files' <<<"$out"

if command -v gh >/dev/null; then
    out=$(ish <<'X'
complete -p gh
_us_lazy_complete gh; echo "rc=$?"
complete -p gh
exit
X
)
    check "completion registered lazily" grep -q '_us_lazy_complete gh' <<<"$out"
    check "first Tab loads the real completion" grep -q 'rc=124' <<<"$out"
fi

echo "repo moved or deleted"
cp -a "$repo" "$sandbox/copy"
HOME="$H" "$sandbox/copy/install.sh" >/dev/null 2>&1
rm -rf "$sandbox/copy"
out=$(ish <<<'type -t shellctl || echo no-shellctl; exit')
check "says why it didn't load" grep -q 'user-setup: not loaded: .* is missing' <<<"$out"
check "still a working shell" grep -q no-shellctl <<<"$out"
HOME="$H" "$repo/install.sh" >/dev/null 2>&1

echo "uninstall"
HOME="$H" "$repo/install.sh" --uninstall >/dev/null 2>&1
check "original .bashrc restored" grep -q 'export FOO=bar' "$H/.bashrc"
check "dev-prompt.sh restored" test -f "$H/.bashrc.d/dev-prompt.sh"

echo
echo "$pass passed, $fail failed"
(( fail == 0 ))
