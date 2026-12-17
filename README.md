# user-setup

A modular bash setup you install once per machine and update with `git pull`.
Each feature is a small file you can read, turn off, or copy from.

```
╭─ you@host ~/development/project ⎇ main*+ ⎈ my-cluster:default (project) took 4.2s ✘ 1
╰─❯
```

## Install

```bash
git clone <this repo> ~/development/user-setup
~/development/user-setup/install.sh --dry-run   # see what it would change
~/development/user-setup/install.sh
exec bash -l                                    # or open a new terminal
shellctl doctor
```

The installer writes small stubs to `~/.bashrc`, `~/.bash_profile`,
`~/.bash_logout` and `~/.inputrc` that source this repo, so updating is just
`shellctl update`, which pulls the repo and reloads the shell. It backs up whatever it replaces to
`~/.local/state/user-setup/backups/<time>/`, prints any non-comment lines from
those files so you can check nothing is lost, and `./install.sh --uninstall`
puts them back. Re-running it is safe.

The stubs are plain files, not symlinks. Installers that append to
`~/.bashrc` (conda, sdkman, IDEs) therefore change your home file and never
the repo. `shellctl doctor` lists any such lines so you can move them into
`local.sh`.

Needs bash 4.4+ (RHEL/Rocky/Alma 8+, Fedora, Debian 10+, Ubuntu 18.04+). On bash
< 5.0 command durations count whole seconds and `shellctl timing` has no
per-module breakdown; everything else is the same.

## What you get

| | |
|---|---|
| **Prompt** | path, git branch and state, kube context:namespace, venv, how long slow commands took, exit status with signal name (`130 INT`) and every status of a failed pipeline. user@host turns orange over ssh, root turns red, and `prod` contexts are drawn in alarm colours. |
| **Python venvs** | `cd` into a project with a `.venv` and it activates. Leave and it deactivates. Move between projects and it switches. A venv you activated by hand is left alone, and if you run `deactivate` it stays off until you leave the project. |
| **Kubernetes** | Every file in `~/.kube` is merged into `KUBECONFIG`. You get `k` with completion, and `kctx`/`kns` to switch context and namespace (fzf picker if installed). `koff`/`kon` hide and show the prompt segment. At login it checks file permissions, that a context is set, that the context's auth plugin is installed, and when its client certificate expires. `doctor` also checks that the API server answers. |
| **Login checks** | password expiry (from `chage`, or your own command), expired Kerberos tickets, kube health, new commits in this repo, and a tip. They run in login shells and at most every 12h in other terminals, and print nothing when there is nothing to report. |
| **Tool discovery** | Tools are picked up when installed and skipped when not. That covers completion for ~25 CLIs (helm, flux, k9s, gh, uv, ruff, terraform, aws …) plus fzf, zoxide, direnv, pyenv, nvm, sdkman. Completion scripts are cached until the tool is upgraded and only load the first time you press Tab. |
| **Search paths** | `~/.local/bin`, `~/bin`, cargo, go, krew, pnpm, npm-global, deno, bun, dotnet and JetBrains Toolbox are each added only if the directory exists. Add your own with `USERSETUP_PATH_EXTRA`. |
| **Colour** | 5 themes (`shellctl theme` previews them). ls/grep/diff/ip/man pages are coloured. It falls back to 8 colours on terminals that need it and honours `NO_COLOR`. |
| **Tab title** | Terminal and IDE tabs are named `shell:<project>`: the git repo's name, else the directory. While a command runs it shows `shell:<project> › make test`. Over ssh the host is put in front. Set the format with `USERSETUP_TITLE_FORMAT` (`%p %d %w %h %u %k`). |
| **History** | 100k lines, timestamps, no duplicates, saved after every command. Up/Down search for lines starting with what you've typed. |
| **Shell type** | login/ssh/tmux/container/root/sudo/IDE are detected (`$USERSETUP_SHELL_KIND`, `us_is ssh`). Toolbox/podman containers get a badge in the prompt. |

## shellctl

```
shellctl list                 every module and whether it's on
shellctl disable hints helm   turn modules or single completions off
shellctl enable hints
shellctl theme [forest]       preview, or switch
shellctl set KEY VALUE        save a setting to config.sh
shellctl check                run the login checks now
shellctl doctor               install, tools, kube access, account, startup time
shellctl timing               per-module startup cost
shellctl edit [local|config|env]
shellctl update | reload
```

### Getting the tab title to show

It's the standard xterm title sequence, but some apps only show it after a setting change:

- **JetBrains IDEs (PyCharm, IntelliJ …):** Settings → Tools → Terminal → *Show application title*.
  Without it, tabs keep their own "Local" names.
- **VS Code:** set `"terminal.integrated.tabs.title": "${sequence}"` in settings.json.
- **tmux:** `set -g set-titles on` and `set -g set-titles-string '#T'` pass it to the outer terminal.
- GNOME Terminal, Konsole, kitty, WezTerm, Alacritty: on already.

`shellctl disable title` hands the title back to the system default (`user@host:dir`).

## Your files

These live in `~/.config/user-setup/`, outside the repo, so each machine keeps
its own:

| file | loaded | for |
|---|---|---|
| `config.sh` | every shell, first | settings (see the comments in it for all of them) |
| `env.sh` | every shell | exports, e.g. a fixed `KUBECONFIG` |
| `local.sh`, `local.d/*.sh` | interactive, last | aliases and functions for this machine |
| `disabled` | — | modules turned off (managed by `shellctl`) |
| `logout.sh` | login-shell exit | |

`~/.bashrc.d/*` is still loaded, as on Fedora/RHEL by default.

## Layout and load order

```
home/bashrc         the entry point (what the ~/.bashrc stub sources)
lib/core.sh         helpers: have, path_prepend, us_tool, us_add_hook, us_cached_source …
lib/colors.sh       colour depth + themes/*.sh
env.d/              every shell, scripts too: PATH, EDITOR, KUBECONFIG
rc.d/               interactive: options, history, aliases, git, venv, prompt, shellctl
tools.d/            interactive, only if the tool is installed
login.d/            login checks
tips.txt            tips shown at login
tests/run.sh        installs into a throwaway $HOME and checks it all works
```

Non-interactive shells (scripts, `scp`, `ssh host cmd`) stop after `env.d`
and print nothing.

## Adding a feature

Drop a file in the right directory. Its name (minus the `NN-` prefix and
`.sh`) is what `shellctl disable` takes. For example, `tools.d/terraform.sh`:

```bash
# shellcheck shell=bash
# terraform - tf alias and a workspace segment.
us_tool terraform || return 0          # not installed: skip quietly
alias tf=terraform
complete -C "$REPLY" tf
```

- Modules are sourced inside a function. Plain variables are global; use
  `declare -g`/`-gA` for global arrays, and prefix helper variables `_us_`.
- Keep startup fast: no network calls, no forks you can avoid.
  `us_cached_source` / `us_lazy_completion` cache slow `tool completion bash` output.
- Anything that must run before each prompt: `us_add_hook my_function`.
- Messages: `us_notice ok|info|warn|err|tip "text"`.
- Run `tests/run.sh` before pushing.
