# shellcheck shell=bash
# ~/.config/user-setup/config.sh - your settings for user-setup.
#
# Sourced first, in every bash (scripts too), so only set variables here:
# no output, no commands that take time. `shellctl set KEY VALUE` edits
# this file for you. Everything is optional; defaults are shown.

# Look
#USERSETUP_THEME=ocean               # ocean forest sunset mono basic (preview: shellctl theme)
#USERSETUP_PROMPT_STYLE=twoline      # or oneline
#USERSETUP_PROMPT_USERHOST=always    # never, or auto (ssh/root/container only)
#USERSETUP_PROMPT_DURATION_MIN=3     # seconds before "took Ns" appears
#USERSETUP_ASCII=1                   # no Unicode glyphs

# Terminal/IDE tab title: %p project  %d dir  %w path  %h host  %u user  %k kube context
#USERSETUP_TITLE_FORMAT='shell:%p'
#USERSETUP_TITLE_SSH_FORMAT='%h shell:%p'
#USERSETUP_TITLE_COMMAND=1           # show the running command while it runs

# Python venvs: auto-activate below these directories
#USERSETUP_VENV_ROOTS=("$HOME")
#USERSETUP_VENV_DIRS=(.venv venv)
#USERSETUP_VENV_ANNOUNCE=1

# Kubernetes
#USERSETUP_KUBECONFIG_AUTOMERGE=1    # KUBECONFIG = every file in ~/.kube
#USERSETUP_KUBE_PROMPT=1             # show ⎈ context:namespace
#USERSETUP_KUBE_PROD_PATTERN='prod|prd|live'
#USERSETUP_KUBE_CERT_WARN_DAYS=30

# Login checks
#USERSETUP_CHECK_INTERVAL_HOURS=12   # how often non-login terminals run them
#USERSETUP_PASSWORD_WARN_DAYS=14
#USERSETUP_PASSWORD_EXPIRY_CMD=''    # for AD/other accounts: prints the expiry date

# History
#USERSETUP_HISTORY_SHARE=1           # see other terminals' commands at each prompt

# Extra PATH entries (appended, only if they exist)
#USERSETUP_PATH_EXTRA=("$HOME/opt/bin")
