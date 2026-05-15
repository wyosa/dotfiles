#!/usr/bin/env bash
set -euo pipefail

run_sudo=0
skip_privileged=0

if [[ "${SKIP_SUDO:-0}" != "1" ]]; then
  sudo -v
  run_sudo=1
else
  skip_privileged=1
fi

sudo_cmd() {
  if [[ "$skip_privileged" -eq 1 ]]; then
    echo "Skipping privileged command: $*"
    return 0
  fi

  if [[ "$run_sudo" -eq 1 ]]; then
    sudo "$@"
  else
    "$@"
  fi
}

write_global() {
  defaults write NSGlobalDomain "$@"
}

set_macos_defaults() {
  echo "Applying personal macOS defaults."

  write_global AppleShowAllExtensions -bool true
  write_global AppleShowScrollBars -string "WhenScrolling"
  write_global InitialKeyRepeat -int 15
  write_global KeyRepeat -int 2
  write_global com.apple.keyboard.fnState -bool true
  write_global AppleLanguages -array "en-US" "ru-EE"
  write_global AppleLocale -string "en_US@rg=eezzzz"

  defaults write com.apple.finder AppleShowAllFiles -bool true
  defaults write com.apple.finder FXPreferredViewStyle -string "Nlsv"
  defaults write com.apple.finder NewWindowTarget -string "PfHm"
  defaults write com.apple.finder ShowExternalHardDrivesOnDesktop -bool false
  defaults write com.apple.finder ShowHardDrivesOnDesktop -bool false
  defaults write com.apple.finder ShowMountedServersOnDesktop -bool false
  defaults write com.apple.finder ShowRemovableMediaOnDesktop -bool false

  defaults write com.apple.dock autohide -bool true
  defaults write com.apple.dock mineffect -string "scale"
  defaults write com.apple.dock minimize-to-application -bool true
  defaults write com.apple.dock show-recents -bool false
  defaults write com.apple.dock tilesize -int 40
  defaults write com.apple.dock wvous-br-corner -int 14

  defaults write com.apple.WindowManager EnableStandardClickToShowDesktop -bool false
  defaults write com.apple.WindowManager EnableTiledWindowMargins -bool false
  defaults write com.apple.WindowManager EnableTilingByEdgeDrag -bool false
  defaults write com.apple.WindowManager EnableTilingOptionAccelerator -bool false
  defaults write com.apple.WindowManager EnableTopTilingByEdgeDrag -bool false

  defaults write com.apple.menuextra.clock ShowAMPM -bool true
  defaults write com.apple.menuextra.clock ShowDate -bool false
  defaults write com.apple.menuextra.clock ShowDayOfWeek -bool true

  defaults write com.apple.HIToolbox AppleEnabledInputSources -array \
    '{ InputSourceKind = "Keyboard Layout"; "KeyboardLayout ID" = 252; "KeyboardLayout Name" = ABC; }' \
    '{ InputSourceKind = "Keyboard Layout"; "KeyboardLayout ID" = 19456; "KeyboardLayout Name" = Russian; }' \
    '{ "Bundle ID" = "com.apple.CharacterPaletteIM"; InputSourceKind = "Non Keyboard Input Method"; }' \
    '{ "Bundle ID" = "com.apple.PressAndHold"; InputSourceKind = "Non Keyboard Input Method"; }'
  defaults write com.apple.HIToolbox AppleCurrentKeyboardLayoutInputSourceID -string "com.apple.keylayout.ABC"
}

set_power_defaults() {
  echo "Disabling automatic display sleep, system sleep, and screen lock."

  sudo_cmd pmset -a displaysleep 0
  sudo_cmd pmset -a sleep 0
  sudo_cmd pmset -a disksleep 0
  sudo_cmd pmset -a powernap 0

  defaults write com.apple.screensaver askForPassword -int 0
  defaults -currentHost write com.apple.screensaver idleTime -int 0
}

set_security_defaults() {
  echo "Applying security defaults."

  sudo_cmd /usr/libexec/ApplicationFirewall/socketfilterfw --setglobalstate on

  if fdesetup status | grep -q "FileVault is Off"; then
    echo "FileVault is off. Enable it interactively with: sudo fdesetup enable"
  else
    fdesetup status
  fi
}

set_default_browser() {
  echo "Setting Brave as the default browser."

  if command -v duti >/dev/null 2>&1; then
    duti -s com.brave.Browser http || true
    duti -s com.brave.Browser https || true
    duti -s com.brave.Browser public.html all || true
    return
  fi

  if [[ -d "/Applications/Brave Browser.app" ]]; then
    open -gja "Brave Browser" --args --make-default-browser || true
  fi
}

set_shell() {
  local fish_path="/opt/homebrew/bin/fish"
  local current_shell

  if [[ ! -x "$fish_path" ]]; then
    echo "Skipping default shell: $fish_path is not installed."
    return
  fi

  if ! grep -Fxq "$fish_path" /etc/shells; then
    echo "$fish_path" | sudo_cmd tee -a /etc/shells >/dev/null
  fi

  current_shell="$(dscl . -read "/Users/$USER" UserShell 2>/dev/null | awk '{print $2}')"
  if [[ "$current_shell" != "$fish_path" ]]; then
    sudo_cmd chsh -s "$fish_path" "$USER"
  fi
}

reset_dock() {
  if ! command -v dockutil >/dev/null 2>&1; then
    echo "Skipping Dock layout: dockutil is not installed."
    return
  fi

  echo "Applying minimal Dock layout."
  dockutil --remove all --no-restart >/dev/null 2>&1 || true

  local apps=(
    "/Applications/Brave Browser.app"
    "/Applications/Telegram.app"
    "/Applications/Discord.app"
    "/Applications/Obsidian.app"
    "/Applications/Codex.app"
    "/Applications/Postman.app"
    "/Applications/TablePlus.app"
    "/Applications/Ghostty.app"
  )

  local app
  for app in "${apps[@]}"; do
    if [[ -d "$app" ]]; then
      dockutil --add "$app" --no-restart >/dev/null
    else
      echo "Dock app is not installed yet: $app"
    fi
  done
}

add_launch_agent() {
  local slug="$1"
  local path="$2"
  local label="dev.dotfiles.login.$slug"
  local plist="$HOME/Library/LaunchAgents/$label.plist"

  if [[ ! -d "$path" ]]; then
    echo "Login item skipped, app missing: $path"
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

  launchctl enable "gui/$(id -u)/$label" >/dev/null 2>&1 || true
}

set_login_items() {
  echo "Adding login LaunchAgents."

  add_launch_agent "alt-tab" "/Applications/AltTab.app"
  add_launch_agent "raycast" "/Applications/Raycast.app"
  add_launch_agent "rectangle" "/Applications/Rectangle.app"
  add_launch_agent "mos" "/Applications/Mos.app"
  add_launch_agent "orbstack" "/Applications/OrbStack.app"
  add_launch_agent "shottr" "/Applications/Shottr.app"
  add_launch_agent "barbee" "/Applications/Barbee.app"
  add_launch_agent "runcat" "/Applications/RunCat.app"
  add_launch_agent "commandshift" "/Applications/CommandShift.app"
  add_launch_agent "betterdisplay" "/Applications/BetterDisplay.app"
}

restart_affected_apps() {
  killall Finder >/dev/null 2>&1 || true
  killall Dock >/dev/null 2>&1 || true
  killall SystemUIServer >/dev/null 2>&1 || true
}

set_macos_defaults
set_power_defaults
set_security_defaults
set_default_browser
set_shell
reset_dock
set_login_items
restart_affected_apps

echo "macOS setup complete. Some changes may require logout or reboot."
