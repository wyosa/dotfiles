#!/usr/bin/env bash
# Application preferences, macOS settings, Dock and login agents.
# ./setup.sh macos applies everything; settings and dock run individual parts.

set -euo pipefail
# shellcheck source=setup.sh
source "$(dirname "${BASH_SOURCE[0]}")/../setup.sh"
load_homebrew || die "Install Homebrew first."
[[ "$target_home" == "$HOME" ]] || die "macOS settings apply only to the current user."
login_failed=0

run_sudo=0
skip_privileged=0
privileged_path="/usr/bin:/bin:/usr/sbin:/sbin"

# System commands use a fixed PATH and respect SKIP_SUDO=1.
sudo_cmd() {
  if [[ "$skip_privileged" -eq 1 ]]; then
    echo "Skipping privileged command: $*"
    return 0
  fi

  if [[ "$run_sudo" -eq 1 ]]; then
    /usr/bin/sudo /usr/bin/env PATH="$privileged_path" "$@"
  else
    /usr/bin/env PATH="$privileged_path" "$@"
  fi
}

write_global() {
  /usr/bin/defaults write NSGlobalDomain "$@"
}

homebrew_cmd() {
  local name="$1"
  local path

  for path in "/opt/homebrew/bin/$name" "/usr/local/bin/$name"; do
    if [[ -x "$path" ]]; then
      printf '%s\n' "$path"
      return 0
    fi
  done

  return 1
}

# Merge only .config/macos/*.plist keys, preserving all other preferences.
apply_app_preferences() {
  python3 - "$repo_dir" <<'PREFERENCES'
import plistlib
import subprocess
import tempfile
from pathlib import Path
import sys


def merged_preferences(current, desired):
    return {**current, **desired}


def main():
    repo = Path(sys.argv[1])
    for path in sorted((repo / '.config/macos').glob('*.plist')):
        desired = plistlib.loads(path.read_bytes())
        domain = path.stem
        result = subprocess.run(['/usr/bin/defaults', 'export', domain, '-'], capture_output=True)
        current = plistlib.loads(result.stdout) if result.returncode == 0 else {}
        merged = merged_preferences(current, desired)
        if merged == current:
            print('Already configured: ' + domain)
            continue
        # The temporary directory is private: existing preferences may contain secrets.
        with tempfile.TemporaryDirectory(prefix='dotfiles-preferences-') as directory:
            staged = Path(directory) / 'preferences.plist'
            staged.write_bytes(plistlib.dumps(merged))
            staged.chmod(0o600)
            subprocess.run(['/usr/bin/defaults', 'import', domain, str(staged)], check=True)
        print('Configured: ' + domain)


if __name__ == '__main__':
    main()
PREFERENCES
}

set_macos_defaults() {
  echo "Applying personal macOS defaults."

  # File extensions, scrolling, keyboard and region.
  write_global AppleShowAllExtensions -bool true
  write_global AppleShowScrollBars -string "WhenScrolling"
  write_global InitialKeyRepeat -int 15
  write_global KeyRepeat -int 2
  write_global com.apple.keyboard.fnState -bool true
  write_global AppleLanguages -array "en-US" "ru-EE"
  write_global AppleLocale -string "en_US@rg=eezzzz"

  # Finder: show hidden files and hide disks on the desktop.
  /usr/bin/defaults write com.apple.finder AppleShowAllFiles -bool true
  /usr/bin/defaults write com.apple.finder FXPreferredViewStyle -string "Nlsv"
  /usr/bin/defaults write com.apple.finder NewWindowTarget -string "PfHm"
  /usr/bin/defaults write com.apple.finder ShowExternalHardDrivesOnDesktop -bool false
  /usr/bin/defaults write com.apple.finder ShowHardDrivesOnDesktop -bool false
  /usr/bin/defaults write com.apple.finder ShowMountedServersOnDesktop -bool false
  /usr/bin/defaults write com.apple.finder ShowRemovableMediaOnDesktop -bool false

  # Dock: bottom, auto-hide and the icon size from the reference screenshot.
  /usr/bin/defaults write com.apple.dock orientation -string bottom
  /usr/bin/defaults write com.apple.dock autohide -bool true
  /usr/bin/defaults write com.apple.dock mineffect -string "scale"
  /usr/bin/defaults write com.apple.dock minimize-to-application -bool true
  /usr/bin/defaults write com.apple.dock show-recents -bool false
  /usr/bin/defaults write com.apple.dock tilesize -int 42
  /usr/bin/defaults write com.apple.dock wvous-br-corner -int 14

  # Disable built-in edge tiling; Rectangle handles window placement.
  /usr/bin/defaults write com.apple.WindowManager EnableStandardClickToShowDesktop -bool false
  /usr/bin/defaults write com.apple.WindowManager EnableTiledWindowMargins -bool false
  /usr/bin/defaults write com.apple.WindowManager EnableTilingByEdgeDrag -bool false
  /usr/bin/defaults write com.apple.WindowManager EnableTilingOptionAccelerator -bool false
  /usr/bin/defaults write com.apple.WindowManager EnableTopTilingByEdgeDrag -bool false

  # Menu bar clock.
  /usr/bin/defaults write com.apple.menuextra.clock ShowAMPM -bool true
  /usr/bin/defaults write com.apple.menuextra.clock ShowDate -bool false
  /usr/bin/defaults write com.apple.menuextra.clock ShowDayOfWeek -bool true

  # ABC and Russian keyboard layouts, with ABC selected initially.
  /usr/bin/defaults write com.apple.HIToolbox AppleEnabledInputSources -array \
    '{ InputSourceKind = "Keyboard Layout"; "KeyboardLayout ID" = 252; "KeyboardLayout Name" = ABC; }' \
    '{ InputSourceKind = "Keyboard Layout"; "KeyboardLayout ID" = 19456; "KeyboardLayout Name" = Russian; }' \
    '{ "Bundle ID" = "com.apple.CharacterPaletteIM"; InputSourceKind = "Non Keyboard Input Method"; }' \
    '{ "Bundle ID" = "com.apple.PressAndHold"; InputSourceKind = "Non Keyboard Input Method"; }'
  /usr/bin/defaults write com.apple.HIToolbox AppleCurrentKeyboardLayoutInputSourceID -string "com.apple.keylayout.ABC"
}

set_power_defaults() {
  echo "Applying power and screen lock defaults."

  # pmset timers are measured in minutes.
  sudo_cmd /usr/bin/pmset -a displaysleep 10
  sudo_cmd /usr/bin/pmset -a sleep 30
  sudo_cmd /usr/bin/pmset -a disksleep 10
  sudo_cmd /usr/bin/pmset -a powernap 0

  # Require a password immediately after locking; start the screen saver after 300 seconds.
  /usr/bin/defaults write com.apple.screensaver askForPassword -int 1
  /usr/bin/defaults write com.apple.screensaver askForPasswordDelay -int 0
  /usr/bin/defaults -currentHost write com.apple.screensaver idleTime -int 300
}

set_security_defaults() {
  echo "Applying security defaults."

  sudo_cmd /usr/libexec/ApplicationFirewall/socketfilterfw --setglobalstate on

  if /usr/bin/fdesetup status | /usr/bin/grep -q "FileVault is Off"; then
    echo "FileVault is off. Enable it interactively with: sudo fdesetup enable"
  else
    /usr/bin/fdesetup status
  fi
}

set_default_browser() {
  echo "Setting Brave as the default browser."
  local duti_path

  if duti_path="$(homebrew_cmd duti)"; then
    if ! "$duti_path" -s com.brave.Browser http ||
      ! "$duti_path" -s com.brave.Browser https ||
      ! "$duti_path" -s com.brave.Browser public.html all; then
      echo "Manual action: select Brave as the default browser in System Settings."
    fi
    return
  fi

  if [[ -d "/Applications/Brave Browser.app" ]]; then
    /usr/bin/open -gja "Brave Browser" --args --make-default-browser || true
  fi
}

set_shell() {
  local fish_path
  fish_path="$(command -v fish)"
  local current_shell

  if [[ ! -x "$fish_path" ]]; then
    die "fish is not installed."
  fi

  if ! /usr/bin/grep -Fxq "$fish_path" /etc/shells; then
    printf '%s\n' "$fish_path" | sudo_cmd /usr/bin/tee -a /etc/shells >/dev/null
  fi

  current_shell="$(/usr/bin/dscl . -read "/Users/$USER" UserShell 2>/dev/null | /usr/bin/awk '{print $2}')"
  if [[ "$current_shell" != "$fish_path" ]]; then
    sudo_cmd /usr/bin/chsh -s "$fish_path" "$USER"
  fi
}

verify_app_identity() {
  local path="$1"
  local expected_bundle="$2"
  local expected_team="$3"
  local bundle
  local team

  if ! /usr/bin/codesign --verify --deep --strict "$path" >/dev/null 2>&1; then
    echo "Login item skipped, signature verification failed: $path"
    return 1
  fi

  bundle="$(/usr/libexec/PlistBuddy -c "Print :CFBundleIdentifier" "$path/Contents/Info.plist" 2>/dev/null || true)"
  if [[ "$bundle" != "$expected_bundle" ]]; then
    echo "Login item skipped, unexpected bundle id for $path: ${bundle:-missing}"
    return 1
  fi

  team="$(/usr/bin/codesign -dv "$path" 2>&1 | /usr/bin/sed -n "s/^TeamIdentifier=//p")"
  if [[ "$team" != "$expected_team" ]]; then
    echo "Login item skipped, unexpected Team ID for $path: ${team:-missing}"
    return 1
  fi
}

# Check every application before removing any existing Dock icons.
reset_dock() (
  require_command dockutil

  apps=()
  while IFS= read -r app; do
    [[ -z "$app" || "$app" == \#* ]] && continue
    [[ -d "$app" ]] || die "Dock left unchanged: install the missing app first: $app"
    apps+=("$app")
  done <"$repo_dir/.config/macos/dock.txt"
  [[ "${#apps[@]}" -gt 0 ]] || die 'The Dock manifest is empty.'
  [[ "$target_home" == "$HOME" ]] || die "Dock settings apply only to the current user."

  # Back up the Dock and restore it if adding icons fails.
  backup_dir="$target_home/.dotfiles-backup/$(date +%Y%m%d-%H%M%S)-dock"
  mkdir -p "$backup_dir"
  /usr/bin/defaults export com.apple.dock "$backup_dir/com.apple.dock.plist"
  # shellcheck disable=SC2329 # Invoked by the ERR trap below.
  restore_on_error() {
    /usr/bin/defaults import com.apple.dock "$backup_dir/com.apple.dock.plist"
    /usr/bin/killall Dock >/dev/null 2>&1 || true
    echo 'Dock update failed; restored its previous configuration.' >&2
  }
  trap restore_on_error ERR
  dockutil --remove all --no-restart
  for app in "${apps[@]}"; do
    dockutil --add "$app" --no-restart
  done
  /usr/bin/defaults write com.apple.dock show-recents -bool false
  /usr/bin/defaults write com.apple.dock tilesize -int 42
  /usr/bin/killall Dock >/dev/null 2>&1 || true
  trap - ERR
  echo 'Dock now matches .config/macos/dock.txt.'
)

# Each LaunchAgent opens one verified application at login.
add_launch_agent() {
  local slug="$1"
  local path="$2"
  local expected_bundle="$3"
  local expected_team="$4"
  local label="dev.dotfiles.login.$slug"
  local plist="$target_home/Library/LaunchAgents/$label.plist"

  if [[ ! -d "$path" ]]; then
    echo "Login item missing: $path" >&2
    login_failed=1
    return
  fi

  if ! verify_app_identity "$path" "$expected_bundle" "$expected_team"; then
    login_failed=1
    return
  fi

  mkdir -p "$HOME/Library/LaunchAgents"
  cat >"$plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>Label</key>
  <string>$label</string>
  <key>ProgramArguments</key>
  <array>
    <string>/usr/bin/open</string>
    <string>-gj</string>
    <string>$path</string>
  </array>
  <key>RunAtLoad</key>
  <true/>
</dict>
</plist>
PLIST

  local domain
  domain="gui/$(/usr/bin/id -u)"
  /bin/launchctl enable "$domain/$label"
  if ! /bin/launchctl print "$domain/$label" >/dev/null 2>&1; then
    if ! /bin/launchctl bootstrap "$domain" "$plist"; then
      echo "Failed to load login item: $label" >&2
      login_failed=1
    fi
  fi
}

set_login_items() {
  if [[ "${ENABLE_LOGIN_ITEMS:-1}" != "1" ]]; then
    echo "Login LaunchAgents disabled explicitly with ENABLE_LOGIN_ITEMS=0."
    return
  fi

  echo "Adding login LaunchAgents."

  # Arguments: agent name, application path, bundle ID and developer Team ID.
  add_launch_agent "alt-tab" "/Applications/AltTab.app" "com.lwouis.alt-tab-macos" "QXD7GW8FHY"
  add_launch_agent "raycast" "/Applications/Raycast.app" "com.raycast.macos" "SY64MV22J9"
  add_launch_agent "rectangle" "/Applications/Rectangle.app" "com.knollsoft.Rectangle" "XSYZ3E4B7D"
  add_launch_agent "mos" "/Applications/Mos.app" "com.caldis.Mos" "N7Z52F27XK"
  add_launch_agent "orbstack" "/Applications/OrbStack.app" "dev.kdrag0n.MacVirt" "HUAQ24HBR6"
  add_launch_agent "shottr" "/Applications/Shottr.app" "cc.ffitch.shottr" "2Y683PRQWN"
  add_launch_agent "barbee" "/Applications/Barbee.app" "com.HyperartFlow.Barbee" "9P895LY647"
  add_launch_agent "runcat" "/Applications/RunCatNeo.app" "com.kyome.Neo.RunCat" "VJ5N2X84K8"
  add_launch_agent "commandshift" "/Applications/CommandShift.app" "vasybaran.loveFromUkraine.CommandShift" "R4X4GLC56D"
  add_launch_agent "betterdisplay" "/Applications/BetterDisplay.app" "pro.betterdisplay.BetterDisplay" "299YSU96J7"
  [[ "$login_failed" -eq 0 ]] || die "Some login items failed. Resolve the errors and rerun scripts/macos.sh."
}

restart_affected_apps() {
  /usr/bin/killall Finder >/dev/null 2>&1 || true
  /usr/bin/killall Dock >/dev/null 2>&1 || true
  /usr/bin/killall SystemUIServer >/dev/null 2>&1 || true
}

# The settings-only and dock-only commands do not require sudo.
case "${1:-all}" in
  settings)
    apply_app_preferences
    ;;
  dock)
    reset_dock
    ;;
  all)
    if [[ "${SKIP_SUDO:-0}" != "1" ]]; then
      /usr/bin/sudo -v
      run_sudo=1
    else
      skip_privileged=1
    fi
    preferences_failed=0
    if ! apply_app_preferences; then
      preferences_failed=1
    fi
    set_macos_defaults
    set_power_defaults
    set_security_defaults
    set_default_browser
    set_shell
    reset_dock
    set_login_items
    restart_affected_apps

    [[ "$preferences_failed" -eq 0 ]] || die "Some application preferences failed to apply."
    echo "macOS setup complete. Some changes may require logout or reboot."
    ;;
  *)
    die 'Usage: scripts/macos.sh [all|settings|dock]'
    ;;
esac
