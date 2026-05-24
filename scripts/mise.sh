#!/usr/bin/env bash
set -euo pipefail

repo_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
repo_config="$repo_dir/.config/mise/config.toml"
home_config="$HOME/.config/mise/config.toml"

canonical_path() {
  local path="$1"
  local dir
  local base

  if [[ -x /bin/realpath ]]; then
    /bin/realpath "$path"
    return
  fi

  dir="$(cd "$(dirname "$path")" && pwd -P)"
  base="$(basename "$path")"
  printf '%s/%s\n' "$dir" "$base"
}

if ! command -v mise >/dev/null 2>&1; then
  echo "Skipping mise install: mise is not installed."
  exit 0
fi

if [[ ! -f "$repo_config" ]]; then
  echo "Skipping mise install: no .config/mise/config.toml found."
  exit 0
fi

if [[ "${MISE_TRUST_CONFIGS:-0}" != "1" ]]; then
  echo "Skipping mise install: review mise configs before trusting them."
  echo "After review, run: MISE_TRUST_CONFIGS=1 ./scripts/mise.sh"
  exit 0
fi

mise trust "$repo_config" >/dev/null
if [[ -f "$home_config" ]]; then
  if [[ "$(canonical_path "$home_config")" == "$(canonical_path "$repo_config")" ]]; then
    mise trust "$home_config" >/dev/null
  else
    echo "Skipping mise trust for $home_config: it is not linked to this repo."
  fi
fi
mise install --yes --cd "$repo_dir"
