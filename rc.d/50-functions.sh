# shellcheck shell=bash
# functions - helpers too big to be aliases.

# mkcd DIR: make DIR and cd into it.
mkcd() { mkdir -p -- "$1" && cd -- "$1" || return; }

# up [N]: go up N directories (default 1).
up() {
    local n=${1:-1} p=
    [[ $n =~ ^[0-9]+$ ]] || { echo "usage: up [N]" >&2; return 2; }
    while (( n-- > 0 )); do p+=../; done
    cd -- "${p:-.}" || return
}

# bak FILE...: copy each FILE to FILE.YYYYmmdd-HHMMSS.bak
bak() {
    local f ts
    printf -v ts '%(%Y%m%d-%H%M%S)T' -1
    for f; do cp -a -- "$f" "$f.$ts.bak" && echo "$f -> $f.$ts.bak"; done
}

# extract ARCHIVE...: unpack whatever kind of archive it is.
extract() {
    local f
    for f; do
        [[ -f $f ]] || { echo "extract: $f: not a file" >&2; continue; }
        case $f in
            *.tar.gz | *.tgz) tar xzf "$f" ;;
            *.tar.bz2 | *.tbz2) tar xjf "$f" ;;
            *.tar.xz | *.txz) tar xJf "$f" ;;
            *.tar.zst) tar --zstd -xf "$f" ;;
            *.tar) tar xf "$f" ;;
            *.zip) unzip "$f" ;;
            *.gz) gunzip -k "$f" ;;
            *.bz2) bunzip2 -k "$f" ;;
            *.xz) unxz -k "$f" ;;
            *.zst) unzstd "$f" ;;
            *.7z) 7z x "$f" ;;
            *.rpm) rpm2cpio "$f" | cpio -idmv ;;
            *) echo "extract: $f: unknown archive type" >&2 ;;
        esac
    done
}

# serve [PORT]: share the current directory over HTTP (default 8000).
serve() { python3 -m http.server "${1:-8000}"; }

# path: PATH one entry per line, flagging entries that don't exist.
path() {
    local d i=0
    local IFS=:
    for d in $PATH; do
        (( ++i ))
        if [[ -d $d ]]; then printf '%3d  %s\n' "$i" "$d"
        else printf '%3d  %s  %s(missing)%s\n' "$i" "$d" "${_us_tc[warn]}" "${_us_tc[reset]}"; fi
    done
}
