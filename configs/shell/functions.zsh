mkcd() { mkdir -p -- "$1" && cd -- "$1"; }
extract() {
  [[ -f "$1" ]] || { print -u2 "not a file: $1"; return 1; }
  case "$1" in
    *.tar.gz|*.tgz) tar xzf -- "$1" ;;
    *.tar.xz) tar xJf -- "$1" ;;
    *.zip) unzip -- "$1" ;;
    *) print -u2 "unsupported archive: $1"; return 2 ;;
  esac
}

