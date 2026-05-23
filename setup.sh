#!/usr/bin/env bash
set -euo pipefail

repo_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

run_step() {
  local name="$1"
  shift

  echo
  echo "==> $name"
  "$@"
}

run_step "Install Homebrew packages and apps" bash "$repo_dir/scripts/brew.sh"
run_step "Install Git LFS assets" bash "$repo_dir/scripts/lfs.sh"
run_step "Initialize git submodules" bash "$repo_dir/scripts/submodules.sh"
run_step "Link dotfiles" bash "$repo_dir/scripts/bootstrap.sh"
run_step "Install tmux plugins" bash "$repo_dir/scripts/tmux.sh"
run_step "Install mise tool versions" bash "$repo_dir/scripts/mise.sh"
run_step "Apply macOS settings" bash "$repo_dir/scripts/macos.sh"

echo
echo "Setup complete."
