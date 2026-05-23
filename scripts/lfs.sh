#!/usr/bin/env bash
set -euo pipefail

repo_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

if ! command -v git >/dev/null 2>&1; then
  echo "Skipping Git LFS: git is not installed."
  exit 0
fi

if ! command -v git-lfs >/dev/null 2>&1 && ! git lfs version >/dev/null 2>&1; then
  echo "Skipping Git LFS: git-lfs is not installed."
  exit 0
fi

git -C "$repo_dir" lfs install --local
git -C "$repo_dir" lfs pull
