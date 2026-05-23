#!/usr/bin/env bash
set -euo pipefail

repo_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
repo_config="$repo_dir/.config/mise/config.toml"
home_config="$HOME/.config/mise/config.toml"

if ! command -v mise >/dev/null 2>&1; then
  echo "Skipping mise install: mise is not installed."
  exit 0
fi

if [[ ! -f "$repo_config" ]]; then
  echo "Skipping mise install: no .config/mise/config.toml found."
  exit 0
fi

mise trust "$repo_config" >/dev/null
if [[ -f "$home_config" ]]; then
  mise trust "$home_config" >/dev/null
fi

mise install --yes --cd "$repo_dir"
