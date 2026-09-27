#!/usr/bin/env bash
# Set up the Mac with ./setup.sh. List individual steps with ./setup.sh --help.
# main() at the bottom lists the installation order; individual steps are defined above.

set -Eeuo pipefail
repo_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# An alternate home directory is used only by isolated fixture tests.
target_home="${DOTFILES_TARGET_HOME:-$HOME}"

# Shared helpers for setup.sh and the two shell scripts in scripts/.
die() {
  printf 'ERROR: %s\n' "$*" >&2
  exit 1
}

require_command() {
  command -v "$1" > /dev/null 2>&1 || die "Required command is missing: $1"
}

# Homebrew uses different locations on Apple Silicon and Intel.
load_homebrew() {
  local executable
  local shell_environment
  for executable in "${DOTFILES_BREW:-}" /opt/homebrew/bin/brew /usr/local/bin/brew; do
    if [[ -n "$executable" && -x "$executable" ]]; then
      # Request Bash syntax explicitly: the user's login shell may be fish.
      shell_environment="$("$executable" shellenv bash)" || return 1
      eval "$shell_environment" || return 1
      return 0
    fi
  done
  command -v brew > /dev/null 2>&1
}

# Verify the bundle ID, signature and developer before replacing an application.
verify_app() {
  local path="$1"
  local bundle_id="$2"
  local team_id="$3"
  local actual_team
  [[ -d "$path" ]] || return 1
  [[ "$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$path/Contents/Info.plist" 2> /dev/null)" == "$bundle_id" ]] || return 1
  /usr/bin/codesign --verify --deep --strict "$path" || return 1
  actual_team="$(/usr/bin/codesign -dv "$path" 2>&1 | /usr/bin/sed -n 's/^TeamIdentifier=//p')"
  [[ "$actual_team" == "$team_id" ]]
}

# 1. Prepare macOS, Command Line Tools and Homebrew.
# Subshells (...) keep temporary variables and traps local to each step.
preflight() (
  [[ "$(uname -s)" == Darwin ]] || die 'This setup supports macOS only.'
  [[ "$EUID" -ne 0 ]] || die 'Run as your normal user, not with sudo.'
  if ! xcode-select -p > /dev/null 2>&1; then
    xcode-select --install || true
    die 'Finish the Apple Command Line Tools dialog, then rerun ./setup.sh.'
  fi

  if ! load_homebrew; then
    installer="$(mktemp -t dotfiles-homebrew)"
    trap 'rm -f "$installer"' EXIT
    /usr/bin/curl --disable --fail --show-error --silent --location --proto '=https' --tlsv1.2 \
      https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh -o "$installer"
    /bin/bash "$installer"
    load_homebrew || die 'Homebrew installation did not complete.'
  fi
  printf 'Homebrew ready: %s\n' "$(command -v brew)"
)

# 2. Install Brewfile packages. App Store applications run in a separate step.
brew_packages() (
  brewfile="${BREWFILE:-$repo_dir/Brewfile}"
  brew update
  # tlrc provides the same command and conflicts with the discontinued tldr formula.
  if brew list --formula tldr > /dev/null 2>&1; then
    brew unlink tldr
  fi
  # Skip App Store IDs here so brew does not depend on an account sign-in.
  mas_skip="$(sed -n '/^mas /s/.*id: \([0-9][0-9]*\).*/\1/p' "$brewfile" | tr '\n' ' ')"
  HOMEBREW_BUNDLE_MAS_SKIP="$mas_skip" brew bundle install --no-upgrade --file "$brewfile"
  # --greedy checks ChatGPT even when the cask is marked as auto-updating.
  brew upgrade --cask --greedy chatgpt
)

# 3. Download wallpapers through Git LFS without applying them.
lfs() (
  git -C "$repo_dir" lfs install --local
  git -C "$repo_dir" lfs pull
)

# 4. Initialize Neovim only when its working configuration is missing.
submodules() (
  [[ -f "$repo_dir/.gitmodules" ]] || exit 0
  if [[ -f "$repo_dir/.config/nvim/init.lua" ]]; then
    echo 'Keeping the existing Neovim checkout and local changes.'
    exit 0
  fi
  export GIT_TERMINAL_PROMPT=0
  export GIT_SSH_COMMAND="${GIT_SSH_COMMAND:-ssh -o BatchMode=yes}"
  git -C "$repo_dir" submodule sync --recursive
  git -C "$repo_dir" submodule update --init --recursive
)

# 5. Create links, moving replaced files to ~/.dotfiles-backup first.
link() (
  backup_dir="$target_home/.dotfiles-backup/$(date +%Y%m%d-%H%M%S)-$$"
  backup_path() {
    local rel="$1"
    mkdir -p "$backup_dir/$(dirname "$rel")"
    mv "$target_home/$rel" "$backup_dir/$rel"
    echo "Backed up: $rel -> $backup_dir/$rel"
  }
  ensure_directory() {
    local rel="$1"
    local dest="$target_home/$1"
    if [[ -L "$dest" || (-e "$dest" && ! -d "$dest") ]]; then
      backup_path "$rel"
    fi
    mkdir -p "$dest"
  }
  link_path() {
    local rel="$1"
    local src="$repo_dir/$1"
    local dest="$target_home/$1"
    [[ -e "$src" ]] || return 0
    [[ ! -L "$dest" || "$(readlink "$dest")" != "$src" ]] || return 0
    mkdir -p "$(dirname "$dest")"
    if [[ -e "$dest" || -L "$dest" ]]; then
      backup_path "$rel"
    fi
    ln -s "$src" "$dest"
    echo "Linked: $rel"
  }
  [[ -f "$repo_dir/.config/nvim/init.lua" ]] || die 'Initialize the Neovim submodule first: ./setup.sh submodules'
  # Preserve an existing personal Git config before linking the shared defaults.
  # Refuse to guess how two independently maintained private configs should merge.
  if [[ -f "$target_home/.gitconfig" && ! "$target_home/.gitconfig" -ef "$repo_dir/.gitconfig" ]]; then
    [[ ! -e "$target_home/.gitconfig.local" && ! -L "$target_home/.gitconfig.local" ]] ||
      die 'Both .gitconfig and .gitconfig.local exist. Merge personal settings into .gitconfig.local, move the old .gitconfig aside, then rerun link.'
    /usr/bin/install -m 600 "$target_home/.gitconfig" "$target_home/.gitconfig.local"
  fi
  # Keep local fish functions and OpenCode data alongside the managed links.
  for rel in .config .local .local/bin .config/fish .config/opencode; do
    ensure_directory "$rel"
  done
  for rel in .curlrc .gitconfig .tmux.conf .local/bin/tailscale .config/commandShift.ini \
    .config/ghostty .config/git .config/mise .config/nvim \
    .config/opencode/opencode.json .config/opencode/tui.json \
    .config/fish/config.fish .config/fish/completions .config/fish/conf.d .config/fish/themes; do
    link_path "$rel"
  done
)

# 6. Keep the existing TPM checkout or clone the official repository.
tmux_plugins() (
  tpm_dir="$target_home/.tmux/plugins/tpm"
  tpm_repo=https://github.com/tmux-plugins/tpm
  if [[ ! -d "$tpm_dir/.git" ]]; then
    [[ ! -e "$tpm_dir" && ! -L "$tpm_dir" ]] || die "TPM path is not a Git checkout: $tpm_dir"
    mkdir -p "$(dirname "$tpm_dir")"
    git clone "$tpm_repo" "$tpm_dir"
  fi
  remote="$(git -C "$tpm_dir" config --get remote.origin.url)"
  case "$remote" in
    "$tpm_repo" | "$tpm_repo.git") ;;
    *)
      die "Unexpected TPM origin: $remote"
      ;;
  esac
  require_command tmux
  [[ -x "$tpm_dir/bin/install_plugins" ]] || die 'The TPM installer is missing.'
  "$tpm_dir/bin/install_plugins"
)

# 7. Install the tool versions declared in .config/mise/config.toml.
mise_tools() (
  # Docker discovers plugins here without modifying its private config.json.
  compose="$(brew --prefix)/lib/docker/cli-plugins/docker-compose"
  plugin="$target_home/.docker/cli-plugins/docker-compose"
  [[ -x "$compose" ]] || die 'Homebrew Docker Compose is missing.'
  if [[ ! -x "$plugin" ]]; then
    [[ ! -e "$plugin" && ! -L "$plugin" ]] || die "Repair the existing Docker Compose plugin: $plugin"
    mkdir -p "$(dirname "$plugin")"
    ln -s "$compose" "$plugin"
  fi
  require_command mise
  repo_config="$repo_dir/.config/mise/config.toml"
  home_config="$target_home/.config/mise/config.toml"
  [[ -f "$repo_config" ]] || die 'The mise manifest is missing.'
  [[ "$home_config" -ef "$repo_config" ]] || die 'Run ./setup.sh link before installing mise tools.'
  # Trust only this repository's mise configuration and its home-directory link.
  mise trust "$repo_config"
  mise trust "$home_config"
  mise install --yes --cd "$repo_dir"
)

# 8. Connect Docker Compose, install Rust stable and optionally Wails.
tools() (
  # Docker discovers plugins here without modifying its private config.json.
  compose="$(brew --prefix)/lib/docker/cli-plugins/docker-compose"
  plugin="$target_home/.docker/cli-plugins/docker-compose"
  [[ -x "$compose" ]] || die 'Homebrew Docker Compose is missing.'
  if [[ ! -x "$plugin" ]]; then
    [[ ! -e "$plugin" && ! -L "$plugin" ]] || die "Repair the existing Docker Compose plugin: $plugin"
    mkdir -p "$(dirname "$plugin")"
    ln -s "$compose" "$plugin"
  fi
  rustup_bin="$(brew --prefix rustup)/bin/rustup"
  [[ -x "$rustup_bin" ]] || die 'Homebrew rustup is missing.'
  "$rustup_bin" toolchain install stable --profile default
  "$rustup_bin" default stable
  [[ "${INSTALL_WAILS:-0}" == 1 ]] || exit 0
  require_command go
  wails="$target_home/go/bin/wails"
  if [[ ! -x "$wails" ]] || ! go version -m "$wails" | grep -Eq 'github.com/wailsapp/wails/v2[[:space:]]+v2\.15\.0([[:space:]]|$)'; then
    GOBIN="$target_home/go/bin" go install github.com/wailsapp/wails/v2/cmd/wails@v2.15.0
  fi
)

# 9. App Store: one failed application does not stop the remaining installs.
mas_apps() (
  require_command mas
  mas_failed=0
  # mas list depends on Spotlight; installation only needs the IDs in Brewfile.
  while IFS= read -r line; do
    id="$(printf '%s\n' "$line" | sed -n 's/.*id: \([0-9][0-9]*\).*/\1/p')"
    [[ -n "$id" ]] || die "Invalid App Store entry: $line"
    if ! mas install "$id"; then
      printf 'App Store install failed: %s. Sign in to the App Store and rerun ./setup.sh mas.\n' "$line" >&2
      mas_failed=1
    fi
  done < <(grep '^mas ' "${BREWFILE:-$repo_dir/Brewfile}" || true)
  exit "$mas_failed"
)

# 10. Personal Git identity and the private WakaTime configuration.
identity() (
  require_command git
  umask 077
  [[ "$target_home/.gitconfig" -ef "$repo_dir/.gitconfig" ]] || die 'Run ./setup.sh link before configuring Git identity.'
  config="$target_home/.gitconfig.local"
  mkdir -p "$target_home"
  for key in name email; do
    value="$(git config --file "$config" --get "user.$key" 2> /dev/null || true)"
    if [[ -z "$value" ]]; then
      if [[ "$key" == name ]]; then
        value="${DOTFILES_GIT_NAME:-}"
      else
        value="${DOTFILES_GIT_EMAIL:-}"
      fi
      if [[ -z "$value" && -t 0 ]]; then
        read -r -p "Git user.$key: " value
      fi
      [[ -n "$value" ]] || die "Set DOTFILES_GIT_NAME / DOTFILES_GIT_EMAIL or run ./setup.sh identity interactively."
      git config --file "$config" "user.$key" "$value"
    fi
  done
  chmod 600 "$config"

  # Read WakaTime credentials from a private file, never from the repository.
  if [[ ! -f "$target_home/.wakatime.cfg" && -n "${DOTFILES_WAKATIME_FILE:-}" ]]; then
    [[ -f "$DOTFILES_WAKATIME_FILE" ]] || die 'DOTFILES_WAKATIME_FILE does not exist.'
    /usr/bin/install -m 600 "$DOTFILES_WAKATIME_FILE" "$target_home/.wakatime.cfg"
  fi
  if [[ ! -f "$target_home/.wakatime.cfg" ]]; then
    echo 'WakaTime: restore ~/.wakatime.cfg from your private backup if you use it.'
  fi
)

# Step execution and error handling.
# A separate bash process preserves set -e when the caller uses an if statement.
required_step() {
  step="$1"
  printf '\n==> %s\n' "$step"
  /bin/bash "$repo_dir/setup.sh" "$step"
}
attempt_step() {
  step="$1"
  printf '\n==> %s\n' "$step"
  if /bin/bash "$repo_dir/setup.sh" "$step"; then
    printf 'OK: %s\n' "$step"
  else
    failed+=("$step")
    printf 'FAILED: %s (continuing independent steps)\n' "$step" >&2
  fi
}

# User commands and the complete installation order.
main() {
  local action="${1:-all}"
  [[ "$#" -eq 0 ]] || shift
  case "$action" in
    --help | -h)
      echo 'Usage: ./setup.sh [all | check [--before-reset] | backup | extract | restore]'
      echo 'Individual steps: preflight brew lfs submodules link tmux mise tools commandshift mas identity settings dock macos'
      echo 'Backup/extract/restore: add --help for arguments. Only an explicit command changes the Mac.'
      return
      ;;
    backup | extract | restore)
      [[ "$action" != restore ]] || action=apply
      exec python3 "$repo_dir/scripts/recovery.py" "$action" "$@"
      ;;
    preflight)
      preflight
      return
      ;;
  esac
  if [[ "$action" == all ]]; then
    preflight
  fi
  load_homebrew || die 'Homebrew is missing. Run ./setup.sh preflight.'
  case "$action" in
    all)
      failed=()
      step=preflight
      trap 'printf "Setup stopped during: %s. Fix the error and rerun ./setup.sh.\n" "$step" >&2' ERR
      # Dependent steps stop the installation as soon as one fails.
      for step in brew lfs submodules link tmux mise; do
        required_step "$step"
      done
      # Independent steps all run; their failures are reported together at the end.
      for step in tools commandshift mas identity macos check; do
        attempt_step "$step"
      done
      if [[ "${#failed[@]}" -gt 0 ]]; then
        printf '\nSetup incomplete. Failed steps: %s\n' "${failed[*]}" >&2
        return 1
      fi
      printf '\nSetup verified. Finish the account and permission steps in README.md.\n'
      ;;
    brew)
      brew_packages
      ;;
    link)
      link
      ;;
    tmux)
      tmux_plugins
      ;;
    mise)
      mise_tools
      ;;
    mas)
      mas_apps
      ;;
    lfs | submodules | tools | identity)
      "$action"
      ;;
    settings | dock)
      exec /bin/bash "$repo_dir/scripts/macos.sh" "$action"
      ;;
    macos | commandshift)
      exec /bin/bash "$repo_dir/scripts/$action.sh" "$@"
      ;;
    check)
      exec python3 "$repo_dir/scripts/check.py" "$@"
      ;;
    *)
      die "Unknown command: $action. See ./setup.sh --help."
      ;;
  esac
}

# The two shell helpers source these functions without running the installer.
if [[ "${BASH_SOURCE[0]}" == "$0" ]]; then
  main "$@"
fi
