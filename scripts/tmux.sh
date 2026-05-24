#!/usr/bin/env bash
set -euo pipefail

tpm_dir="$HOME/.tmux/plugins/tpm"
tpm_repo="https://github.com/tmux-plugins/tpm"

verify_tpm_remote() {
  local remote

  remote="$(git -C "$tpm_dir" config --get remote.origin.url 2>/dev/null || true)"
  case "$remote" in
    "$tpm_repo"|"$tpm_repo.git")
      ;;
    *)
      echo "Skipping TPM: unexpected origin URL: ${remote:-missing}"
      exit 1
      ;;
  esac
}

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
  verify_tpm_remote
else
  verify_tpm_remote
  git -C "$tpm_dir" pull --ff-only
fi

if command -v tmux >/dev/null 2>&1 && [[ -x "$tpm_dir/bin/install_plugins" ]]; then
  "$tpm_dir/bin/install_plugins" || echo "Could not install tmux plugins automatically. Open tmux and press prefix + I."
fi
