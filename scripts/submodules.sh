#!/usr/bin/env bash
set -euo pipefail

repo_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

if [[ ! -f "$repo_dir/.gitmodules" ]]; then
  exit 0
fi

if ! command -v git >/dev/null 2>&1; then
  echo "Skipping submodules: git is not installed."
  exit 0
fi

export GIT_TERMINAL_PROMPT=0
export GIT_SSH_COMMAND="${GIT_SSH_COMMAND:-ssh -o BatchMode=yes}"

git -C "$repo_dir" submodule sync --recursive

if ! git -C "$repo_dir" submodule update --init --recursive; then
  echo "Could not initialize all submodules. Check GitHub SSH access and rerun ./scripts/submodules.sh or ./setup.sh."
  exit 0
fi
