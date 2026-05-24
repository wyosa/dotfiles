#!/usr/bin/env bash
set -euo pipefail

repo_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
backup_dir="$HOME/.dotfiles-backup/$(date +%Y%m%d-%H%M%S)"
backup_created=0

ensure_backup_dir() {
  if [[ "$backup_created" -eq 0 ]]; then
    mkdir -p "$backup_dir"
    backup_created=1
  fi
}

ensure_directory() {
  local rel="$1"
  local dest="$HOME/$rel"

  if [[ -L "$dest" || ( -e "$dest" && ! -d "$dest" ) ]]; then
    ensure_backup_dir
    local backup_path="$backup_dir/$rel"
    mkdir -p "$(dirname "$backup_path")"
    mv "$dest" "$backup_path"
    echo "Backed up existing $rel to $backup_path"
  fi

  mkdir -p "$dest"
}

link_path() {
  local rel="$1"
  local src="$repo_dir/$rel"
  local dest="$HOME/$rel"

  if [[ ! -e "$src" ]]; then
    return
  fi

  mkdir -p "$(dirname "$dest")"

  if [[ -L "$dest" && "$(readlink "$dest")" == "$src" ]]; then
    echo "Already linked: $rel"
    return
  fi

  if [[ -e "$dest" || -L "$dest" ]]; then
    ensure_backup_dir
    local backup_path="$backup_dir/$rel"
    mkdir -p "$(dirname "$backup_path")"
    mv "$dest" "$backup_path"
    echo "Backed up existing $rel to $backup_path"
  fi

  ln -s "$src" "$dest"
  echo "Linked: $rel"
}

dotfiles=(
  ".curlrc"
  ".tmux.conf"
  ".config/ghostty"
  ".config/git"
  ".config/mise"
)

for rel in "${dotfiles[@]}"; do
  link_path "$rel"
done

ensure_directory ".config/opencode"
opencode_paths=(
  ".config/opencode/opencode.json"
  ".config/opencode/tui.json"
)

for rel in "${opencode_paths[@]}"; do
  link_path "$rel"
done

if find "$repo_dir/.config/nvim" -mindepth 1 -maxdepth 1 2>/dev/null | grep -q .; then
  link_path ".config/nvim"
else
  echo "Skipping .config/nvim: submodule is not initialized."
fi

ensure_directory ".config/fish"
fish_paths=(
  ".config/fish/config.fish"
  ".config/fish/completions"
  ".config/fish/conf.d"
  ".config/fish/themes"
)

for rel in "${fish_paths[@]}"; do
  link_path "$rel"
done

if [[ "$backup_created" -eq 1 ]]; then
  echo "Backups were written to $backup_dir"
fi
