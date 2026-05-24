#!/usr/bin/env bash
set -euo pipefail

repo_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
brewfile="${BREWFILE:-$repo_dir/Brewfile}"

install_xcode_tools() {
  if xcode-select -p >/dev/null 2>&1; then
    return
  fi

  echo "Command Line Tools are missing. Starting Apple's installer."
  xcode-select --install
  echo "Rerun ./setup.sh after Command Line Tools finish installing."
  exit 1
}

install_homebrew() {
  if command -v brew >/dev/null 2>&1; then
    return
  fi

  echo "Homebrew is not installed. Review and run the official installer manually, then rerun ./setup.sh:"
  echo "/bin/bash -c \"\$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)\""
  exit 1
}

load_homebrew() {
  if [[ -x /opt/homebrew/bin/brew ]]; then
    eval "$(/opt/homebrew/bin/brew shellenv)"
  elif [[ -x /usr/local/bin/brew ]]; then
    eval "$(/usr/local/bin/brew shellenv)"
  fi
}

install_brew_bundle_core() {
  local mas_skip
  mas_skip="$(brew bundle list --file "$brewfile" --mas 2>/dev/null | tr '\n' ' ' || true)"

  echo "Installing Homebrew taps, formulae, casks, and Go tools from $brewfile."
  HOMEBREW_BUNDLE_MAS_SKIP="$mas_skip" brew bundle --file "$brewfile"
}

install_mas_apps() {
  if ! command -v mas >/dev/null 2>&1; then
    echo "Skipping Mac App Store apps: mas is not installed."
    return
  fi

  local installed_ids
  if ! installed_ids="$(mas list 2>/dev/null | awk '{print $1}')"; then
    echo "Skipping Mac App Store apps: sign in to the App Store, then rerun ./scripts/brew.sh."
    return
  fi

  while IFS= read -r line; do
    local name id
    name="$(printf '%s\n' "$line" | sed -n 's/^mas "\([^"]*\)".*/\1/p')"
    id="$(printf '%s\n' "$line" | sed -n 's/.*id: \([0-9][0-9]*\).*/\1/p')"

    if [[ -z "$id" ]]; then
      continue
    fi

    if printf '%s\n' "$installed_ids" | grep -qx "$id"; then
      echo "Mac App Store app already installed: $name"
      continue
    fi

    echo "Installing Mac App Store app: $name ($id)"
    mas install "$id" || echo "Could not install $name. Check App Store sign-in and availability."
  done < <(grep '^mas ' "$brewfile" || true)
}

install_xcode_tools
install_homebrew
load_homebrew

if ! command -v brew >/dev/null 2>&1; then
  echo "Homebrew is still not available on PATH." >&2
  exit 1
fi

echo "Updating Homebrew."
brew update

install_brew_bundle_core
install_mas_apps
