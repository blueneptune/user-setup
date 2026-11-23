# shellcheck shell=bash
# completions - tab completion for every CLI below that is installed.
#
# Each tool's completion script is generated once, cached until the tool
# is upgraded, and only loaded the first time you press Tab after it, so
# having dozens of these costs nothing at startup.
# To skip one tool: shellctl disable <tool>  (e.g. shellctl disable helm)
# To add one: append "name|command that prints bash completion" below,
# or call us_cached_source yourself in local.sh.

declare -ga _us_completion_gen=(
    'helm|helm completion bash'
    'flux|flux completion bash'
    'k9s|k9s completion bash'
    'kind|kind completion bash'
    'minikube|minikube completion bash'
    'kustomize|kustomize completion bash'
    'argocd|argocd completion bash'
    'istioctl|istioctl completion bash'
    'oc|oc completion bash'
    'stern|stern --completion bash'
    'cilium|cilium completion bash'
    'gh|gh completion -s bash'
    'glab|glab completion -s bash'
    'uv|uv generate-shell-completion bash'
    'uvx|uvx --generate-shell-completion bash'
    'ruff|ruff generate-shell-completion bash'
    'poetry|poetry completions bash'
    'pip|pip completion --bash'
    'gitleaks|gitleaks completion bash'
    'rustup|rustup completions bash'
    'cargo|rustup completions bash cargo'
    'deno|deno completions bash'
    'yq|yq shell-completion bash'
    'just|just --completions bash'
    'golangci-lint|golangci-lint completion bash'
)

# Tools that complete themselves: `complete -C TOOL TOOL`.
declare -ga _us_completion_self=(terraform tofu vault consul nomad packer)

# (Prefixed _us_cg_ so they stay clear of other modules' variables.)
for _us_cg_entry in "${_us_completion_gen[@]}"; do
    _us_cg_tool=${_us_cg_entry%%|*}
    us_enabled "$_us_cg_tool" || continue
    us_tool "$_us_cg_tool" || continue
    _us_cg_bin=$REPLY
    read -ra _us_cg_cmd <<<"${_us_cg_entry#*|}"
    # cargo's completion comes from rustup, so cache on rustup's binary.
    [[ ${_us_cg_cmd[0]} != "$_us_cg_tool" ]] && us_which "${_us_cg_cmd[0]}" && _us_cg_bin=$REPLY
    us_lazy_completion "$_us_cg_tool" "$_us_cg_bin" "${_us_cg_cmd[@]}"
done

for _us_cg_tool in "${_us_completion_self[@]}"; do
    us_enabled "$_us_cg_tool" && us_tool "$_us_cg_tool" && complete -C "$REPLY" "$_us_cg_tool"
done
us_tool aws_completer && us_enabled aws && complete -C "$REPLY" aws

unset _us_cg_entry _us_cg_tool _us_cg_bin _us_cg_cmd
