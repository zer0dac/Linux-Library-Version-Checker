#!/usr/bin/env bash
set -euo pipefail

OUT="/tmp/services_versions.txt"
echo "Kaynak,Paket,Versiyon,Ek" > "$OUT"

append_csv () {
  local src="${1:-}" name="${2:-}" ver="${3:-}" extra="${4:-}"
  name="${name//$'\n'/ }";  name="${name//,/ }"
  ver="${ver//$'\n'/ }";    ver="${ver//,/ }"
  extra="${extra//$'\n'/ }"; extra="${extra//,/ }"
  printf "%s,%s,%s,%s\n" "$src" "$name" "$ver" "$extra" >> "$OUT"
}

# APT
if command -v dpkg-query >/dev/null 2>&1; then
  dpkg-query -W -f='${binary:Package},${Version}\n' 2>/dev/null \
  | while IFS=, read -r pkg ver; do append_csv "apt" "$pkg" "$ver" ""; done
fi

# RPM
if command -v rpm >/dev/null 2>&1; then
  rpm -qa --qf '%{NAME},%{VERSION}-%{RELEASE}\n' 2>/dev/null \
  | while IFS=, read -r pkg ver; do append_csv "rpm" "$pkg" "$ver" ""; done
fi

# pacman
if command -v pacman >/dev/null 2>&1; then
  pacman -Q 2>/dev/null | awk '{print $1","$2}' \
  | while IFS=, read -r pkg ver; do append_csv "pacman" "$pkg" "$ver" ""; done
fi

# snap
if command -v snap >/dev/null 2>&1; then
  snap list --unicode=never 2>/dev/null | tail -n +2 \
  | awk '{print $1","$2","$3}' \
  | while IFS=, read -r name ver rev; do append_csv "snap" "$name" "$ver" "rev:$rev"; done
fi

# flatpak
if command -v flatpak >/dev/null 2>&1; then
  flatpak list --app --columns=application,branch,version,origin 2>/dev/null \
  | while IFS=$'\t' read -r app branch ver origin; do
      append_csv "flatpak" "$app" "${ver:-unknown}" "branch:${branch:-}-origin:${origin:-}"
    done
fi

# pip
if command -v pip >/dev/null 2>&1; then
  pip list --format=freeze 2>/dev/null | grep -v '^--' \
  | while IFS='==' read -r pkg ver; do
      [[ -n "${pkg:-}" && -n "${ver:-}" ]] && append_csv "pip" "$pkg" "$ver" ""
    done
fi

# pip3
if command -v pip3 >/dev/null 2>&1; then
  pip3 list --format=freeze 2>/dev/null | grep -v '^--' \
  | while IFS='==' read -r pkg ver; do
      [[ -n "${pkg:-}" && -n "${ver:-}" ]] && append_csv "pip3" "$pkg" "$ver" ""
    done
fi

# conda
if command -v conda >/dev/null 2>&1; then
  conda list 2>/dev/null | awk 'NR>3 && $1!~/#/ {print $1","$2","$3}' \
  | while IFS=, read -r pkg ver build; do append_csv "conda" "$pkg" "$ver" "build:$build"; done
fi

# npm global
if command -v npm >/dev/null 2>&1; then
  npm -g ls --depth=0 2>/dev/null \
  | grep '──' | sed 's/.*── //' \
  | while read -r line; do
      name="${line%@*}"; ver="${line##*@}"
      [[ "$name" != "$ver" ]] && append_csv "npm-g" "$name" "$ver" ""
    done
fi

# yarn global
if command -v yarn >/dev/null 2>&1; then
  yarn global list --depth=0 2>/dev/null \
  | grep 'info "' | sed 's/.*info "//; s/"$//' \
  | while read -r line; do
      name="${line%@*}"; ver="${line##*@}"
      [[ "$name" != "$ver" ]] && append_csv "yarn-g" "$name" "$ver" ""
    done
fi

# gem
if command -v gem >/dev/null 2>&1; then
  gem list --local 2>/dev/null \
  | while read -r line; do
      pkg="$(echo "$line" | awk '{print $1}')"
      vers="$(echo "$line" | sed -n 's/.*(\(.*\)).*/\1/p' | tr -d ' ' | cut -d',' -f1)"
      [[ -n "${pkg:-}" && -n "${vers:-}" ]] && append_csv "gem" "$pkg" "$vers" ""
    done
fi

# composer global
if command -v composer >/dev/null 2>&1; then
  composer global show 2>/dev/null \
  | awk '{print $1","$2}' \
  | while IFS=, read -r name ver; do
      [[ -n "${name:-}" && -n "${ver:-}" ]] && append_csv "composer-g" "$name" "$ver" ""
    done
fi

# cargo
if command -v cargo >/dev/null 2>&1; then
  cargo install --list 2>/dev/null \
  | grep -E '^\S+ v[0-9]' | sed 's/:.*$//' \
  | while read -r line; do
      name="$(echo "$line" | awk '{print $1}')"
      ver="$(echo "$line" | awk '{print $2}' | sed 's/^v//')"
      append_csv "cargo" "$name" "$ver" ""
    done
fi

# go
if command -v go >/dev/null 2>&1; then
  gov="$(go version 2>/dev/null | awk '{print $3}')"
  [[ -n "${gov:-}" ]] && append_csv "go" "go" "$gov" ""
fi

# docker images
if command -v docker >/dev/null 2>&1; then
  docker images --format '{{.Repository}},{{.Tag}},{{.ID}}' 2>/dev/null \
  | while IFS=, read -r repo tag id; do
      append_csv "docker-image" "$repo" "$tag" "id:${id}"
    done
fi

echo "[*] Çıktı dosyası hazır: $OUT"
