#!/usr/bin/env bash
set -euo pipefail

run_sudo=0
skip_privileged=0
privileged_path="/usr/bin:/bin:/usr/sbin:/sbin"

if [[ "${SKIP_SUDO:-0}" != "1" ]]; then
  /usr/bin/sudo -v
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

set_macos_defaults() {
  echo "Applying personal macOS defaults."

  write_global AppleShowAllExtensions -bool true
  write_global AppleShowScrollBars -string "WhenScrolling"
  write_global InitialKeyRepeat -int 15
  write_global KeyRepeat -int 2
  write_global com.apple.keyboard.fnState -bool true
  write_global AppleLanguages -array "en-US" "ru-EE"
  write_global AppleLocale -string "en_US@rg=eezzzz"

  /usr/bin/defaults write com.apple.finder AppleShowAllFiles -bool true
  /usr/bin/defaults write com.apple.finder FXPreferredViewStyle -string "Nlsv"
  /usr/bin/defaults write com.apple.finder NewWindowTarget -string "PfHm"
  /usr/bin/defaults write com.apple.finder ShowExternalHardDrivesOnDesktop -bool false
  /usr/bin/defaults write com.apple.finder ShowHardDrivesOnDesktop -bool false
  /usr/bin/defaults write com.apple.finder ShowMountedServersOnDesktop -bool false
  /usr/bin/defaults write com.apple.finder ShowRemovableMediaOnDesktop -bool false

  /usr/bin/defaults write com.apple.dock autohide -bool true
  /usr/bin/defaults write com.apple.dock mineffect -string "scale"
  /usr/bin/defaults write com.apple.dock minimize-to-application -bool true
  /usr/bin/defaults write com.apple.dock show-recents -bool false
  /usr/bin/defaults write com.apple.dock tilesize -int 40
  /usr/bin/defaults write com.apple.dock wvous-br-corner -int 14

  /usr/bin/defaults write com.apple.WindowManager EnableStandardClickToShowDesktop -bool false
  /usr/bin/defaults write com.apple.WindowManager EnableTiledWindowMargins -bool false
  /usr/bin/defaults write com.apple.WindowManager EnableTilingByEdgeDrag -bool false
  /usr/bin/defaults write com.apple.WindowManager EnableTilingOptionAccelerator -bool false
  /usr/bin/defaults write com.apple.WindowManager EnableTopTilingByEdgeDrag -bool false

  /usr/bin/defaults write com.apple.menuextra.clock ShowAMPM -bool true
  /usr/bin/defaults write com.apple.menuextra.clock ShowDate -bool false
  /usr/bin/defaults write com.apple.menuextra.clock ShowDayOfWeek -bool true

  /usr/bin/defaults write com.apple.HIToolbox AppleEnabledInputSources -array \
    '{ InputSourceKind = "Keyboard Layout"; "KeyboardLayout ID" = 252; "KeyboardLayout Name" = ABC; }' \
    '{ InputSourceKind = "Keyboard Layout"; "KeyboardLayout ID" = 19456; "KeyboardLayout Name" = Russian; }' \
    '{ "Bundle ID" = "com.apple.CharacterPaletteIM"; InputSourceKind = "Non Keyboard Input Method"; }' \
    '{ "Bundle ID" = "com.apple.PressAndHold"; InputSourceKind = "Non Keyboard Input Method"; }'
  /usr/bin/defaults write com.apple.HIToolbox AppleCurrentKeyboardLayoutInputSourceID -string "com.apple.keylayout.ABC"
}

set_power_defaults() {
  echo "Applying power and screen lock defaults."

  sudo_cmd /usr/bin/pmset -a displaysleep 10
  sudo_cmd /usr/bin/pmset -a sleep 30
  sudo_cmd /usr/bin/pmset -a disksleep 10
  sudo_cmd /usr/bin/pmset -a powernap 0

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
    "$duti_path" -s com.brave.Browser http || true
    "$duti_path" -s com.brave.Browser https || true
    "$duti_path" -s com.brave.Browser public.html all || true
    return
  fi

  if [[ -d "/Applications/Brave Browser.app" ]]; then
    /usr/bin/open -gja "Brave Browser" --args --make-default-browser || true
  fi
}

set_shell() {
  local fish_path="/opt/homebrew/bin/fish"
  local current_shell

  if [[ ! -x "$fish_path" ]]; then
    echo "Skipping default shell: $fish_path is not installed."
    return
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

reset_dock() {
  local dockutil_path

  if ! dockutil_path="$(homebrew_cmd dockutil)"; then
    echo "Skipping Dock layout: dockutil is not installed."
    return
  fi

  echo "Applying minimal Dock layout."
  "$dockutil_path" --remove all --no-restart >/dev/null 2>&1 || true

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
      "$dockutil_path" --add "$app" --no-restart >/dev/null
    else
      echo "Dock app is not installed yet: $app"
    fi
  done
}

add_launch_agent() {
  local slug="$1"
  local path="$2"
  local expected_bundle="$3"
  local expected_team="$4"
  local label="dev.dotfiles.login.$slug"
  local plist="$HOME/Library/LaunchAgents/$label.plist"

  if [[ ! -d "$path" ]]; then
    echo "Login item skipped, app missing: $path"
    return
  fi

  if ! verify_app_identity "$path" "$expected_bundle" "$expected_team"; then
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

  /bin/launchctl enable "gui/$(/usr/bin/id -u)/$label" >/dev/null 2>&1 || true
}

set_login_items() {
  if [[ "${ENABLE_LOGIN_ITEMS:-0}" != "1" ]]; then
    echo "Skipping login LaunchAgents: set ENABLE_LOGIN_ITEMS=1 to enable after reviewing installed apps."
    return
  fi

  echo "Adding login LaunchAgents."

  add_launch_agent "alt-tab" "/Applications/AltTab.app" "com.lwouis.alt-tab-macos" "QXD7GW8FHY"
  add_launch_agent "raycast" "/Applications/Raycast.app" "com.raycast.macos" "SY64MV22J9"
  add_launch_agent "rectangle" "/Applications/Rectangle.app" "com.knollsoft.Rectangle" "XSYZ3E4B7D"
  add_launch_agent "mos" "/Applications/Mos.app" "com.caldis.Mos" "N7Z52F27XK"
  add_launch_agent "orbstack" "/Applications/OrbStack.app" "dev.kdrag0n.MacVirt" "HUAQ24HBR6"
  add_launch_agent "shottr" "/Applications/Shottr.app" "cc.ffitch.shottr" "2Y683PRQWN"
  add_launch_agent "barbee" "/Applications/Barbee.app" "com.HyperartFlow.Barbee" "9P895LY647"
  add_launch_agent "runcat" "/Applications/RunCat.app" "com.kyome.RunCat" "VJ5N2X84K8"
  add_launch_agent "commandshift" "/Applications/CommandShift.app" "vasybaran.loveFromUkraine.CommandShift" "R4X4GLC56D"
  add_launch_agent "betterdisplay" "/Applications/BetterDisplay.app" "pro.betterdisplay.BetterDisplay" "299YSU96J7"
}

restart_affected_apps() {
  /usr/bin/killall Finder >/dev/null 2>&1 || true
  /usr/bin/killall Dock >/dev/null 2>&1 || true
  /usr/bin/killall SystemUIServer >/dev/null 2>&1 || true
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
