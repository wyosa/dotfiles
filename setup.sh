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

run_step "Install Homebrew packages and apps" bash "$repo_dir/brew.sh"
run_step "Initialize git submodules" bash "$repo_dir/submodules.sh"
run_step "Link dotfiles" bash "$repo_dir/bootstrap.sh"
run_step "Install mise tool versions" bash "$repo_dir/mise.sh"
run_step "Apply macOS settings" bash "$repo_dir/.macos"

echo
echo "Setup complete."
