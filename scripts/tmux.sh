#!/usr/bin/env bash
set -euo pipefail

tpm_dir="$HOME/.tmux/plugins/tpm"
tpm_repo="https://github.com/tmux-plugins/tpm"

if ! command -v git >/dev/null 2>&1; then
  echo "Skipping TPM: git is not installed."
  exit 0
fi

if [[ ! -d "$tpm_dir/.git" ]]; then
  if [[ -e "$tpm_dir" ]]; then
    echo "Skipping TPM: $tpm_dir exists but is not a git checkout."
    exit 0
  fi

  mkdir -p "$(dirname "$tpm_dir")"
  git clone "$tpm_repo" "$tpm_dir"
else
  git -C "$tpm_dir" pull --ff-only
fi

if command -v tmux >/dev/null 2>&1 && [[ -x "$tpm_dir/bin/install_plugins" ]]; then
  "$tpm_dir/bin/install_plugins" || echo "Could not install tmux plugins automatically. Open tmux and press prefix + I."
fi
