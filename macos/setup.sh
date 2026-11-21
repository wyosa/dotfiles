#!/bin/bash
# macOS and app preferences, Dock, login items. Safe to re-run at any time.
# chezmoi runs it automatically whenever something in macos/ changes.
set -euo pipefail
cd "$(dirname "$0")"
eval "$(/opt/homebrew/bin/brew shellenv)"
sudo -v

# ── Appearance, keyboard, region ─────────────────────────────────────────────
defaults write -g AppleInterfaceStyle -string Dark
defaults write -g AppleShowAllExtensions -bool true
defaults write -g AppleShowScrollBars -string WhenScrolling
defaults write -g InitialKeyRepeat -int 15
defaults write -g KeyRepeat -int 2
defaults write -g com.apple.keyboard.fnState -bool true
defaults write -g AppleLanguages -array en-US ru-EE
defaults write -g AppleLocale -string "en_US@rg=eezzzz"

# Keyboard layouts: ABC and Russian, ABC selected.
defaults write com.apple.HIToolbox AppleEnabledInputSources -array \
  '{ InputSourceKind = "Keyboard Layout"; "KeyboardLayout ID" = 252; "KeyboardLayout Name" = ABC; }' \
  '{ InputSourceKind = "Keyboard Layout"; "KeyboardLayout ID" = 19456; "KeyboardLayout Name" = Russian; }' \
  '{ "Bundle ID" = "com.apple.CharacterPaletteIM"; InputSourceKind = "Non Keyboard Input Method"; }' \
  '{ "Bundle ID" = "com.apple.PressAndHold"; InputSourceKind = "Non Keyboard Input Method"; }'
defaults write com.apple.HIToolbox AppleCurrentKeyboardLayoutInputSourceID -string com.apple.keylayout.ABC

# Free system shortcuts for apps: ⌘Space → Raycast, ⇧⌘3/4/5 → Shottr,
# F11 (Show Desktop) → Neovim's debugger.
for id in 64 28 29 30 31 184 36 37; do
  defaults write com.apple.symbolichotkeys AppleSymbolicHotKeys -dict-add "$id" '<dict><key>enabled</key><false/></dict>'
done

# ── Finder ───────────────────────────────────────────────────────────────────
defaults write com.apple.finder AppleShowAllFiles -bool true
defaults write com.apple.finder FXPreferredViewStyle -string Nlsv
defaults write com.apple.finder NewWindowTarget -string PfHm
defaults write com.apple.finder ShowExternalHardDrivesOnDesktop -bool false
defaults write com.apple.finder ShowHardDrivesOnDesktop -bool false
defaults write com.apple.finder ShowMountedServersOnDesktop -bool false
defaults write com.apple.finder ShowRemovableMediaOnDesktop -bool false

# ── Dock, windows, menu bar ──────────────────────────────────────────────────
defaults write com.apple.dock orientation -string bottom
defaults write com.apple.dock autohide -bool true
defaults write com.apple.dock mineffect -string scale
defaults write com.apple.dock minimize-to-application -bool true
defaults write com.apple.dock show-recents -bool false
defaults write com.apple.dock tilesize -int 42
defaults write com.apple.dock wvous-br-corner -int 14 # bottom-right hot corner: Quick Note

# Built-in tiling off: Rectangle handles window placement.
defaults write com.apple.WindowManager EnableStandardClickToShowDesktop -bool false
defaults write com.apple.WindowManager EnableTiledWindowMargins -bool false
defaults write com.apple.WindowManager EnableTilingByEdgeDrag -bool false
defaults write com.apple.WindowManager EnableTilingOptionAccelerator -bool false
defaults write com.apple.WindowManager EnableTopTilingByEdgeDrag -bool false

defaults write com.apple.menuextra.clock ShowAMPM -bool true
defaults write com.apple.menuextra.clock ShowDate -bool false
defaults write com.apple.menuextra.clock ShowDayOfWeek -bool true

# ── Lock screen, power, security ─────────────────────────────────────────────
defaults write com.apple.screensaver askForPassword -int 1
defaults write com.apple.screensaver askForPasswordDelay -int 0
defaults -currentHost write com.apple.screensaver idleTime -int 300
sudo pmset -a displaysleep 10 sleep 30 disksleep 10 powernap 0
sudo /usr/libexec/ApplicationFirewall/socketfilterfw --setglobalstate on >/dev/null
fdesetup isactive >/dev/null || echo "FileVault is off: enable it with 'sudo fdesetup enable'."

# ── Shell and default browser ────────────────────────────────────────────────
fish="$(brew --prefix)/bin/fish"
grep -qx "$fish" /etc/shells || echo "$fish" | sudo tee -a /etc/shells >/dev/null
[[ "$(dscl . -read "/Users/$USER" UserShell)" == *" $fish" ]] || sudo chsh -s "$fish" "$USER"
duti -s com.brave.Browser http
duti -s com.brave.Browser https
duti -s com.brave.Browser public.html all

# ── App preferences: merge keys from prefs/*.plist, keep everything else ─────
python3 - prefs/*.plist <<'PY'
import pathlib, plistlib, subprocess, sys
for path in map(pathlib.Path, sys.argv[1:]):
    current = subprocess.run(["defaults", "export", path.stem, "-"], capture_output=True).stdout
    merged = {**(plistlib.loads(current) if current else {}), **plistlib.loads(path.read_bytes())}
    subprocess.run(["defaults", "import", path.stem, "-"], input=plistlib.dumps(merged), check=True)
PY

# ── Dock: these apps, left to right (macOS adds Finder and Trash) ────────────
dock=(
  /System/Applications/Calendar.app
  /System/Applications/Passwords.app
  /Applications/Bitwarden.app
  /System/Applications/Books.app
  /Applications/Obsidian.app
  /Applications/Spotify.app
  "/Applications/Brave Browser.app"
  /Applications/Discord.app
  /Applications/Telegram.app
  /Applications/OrbStack.app
  /Applications/TablePlus.app
  /Applications/Ghostty.app
)
dockutil --remove all --no-restart >/dev/null
for app in "${dock[@]}"; do
  if [[ -d "$app" ]]; then dockutil --add "$app" --no-restart >/dev/null; else echo "Dock: skipped missing $app"; fi
done

# ── Login items ──────────────────────────────────────────────────────────────
login=(AltTab Raycast Rectangle Mos OrbStack Shottr Barbee CommandShift BetterDisplay)
for name in "${login[@]}"; do
  app="/Applications/$name.app"
  [[ -d "$app" ]] || { echo "Login item: skipped missing $app"; continue; }
  osascript -e "tell application \"System Events\" to if not (exists (first login item whose path is \"$app\")) then make login item at end with properties {path:\"$app\", hidden:true}" >/dev/null
done

# ── Wallpaper (Git LFS) ──────────────────────────────────────────────────────
git lfs pull --include appearance/wallpapers/4.png
osascript -e "tell application \"System Events\" to tell every desktop to set picture to \"$(cd .. && pwd)/appearance/wallpapers/4.png\""

/System/Library/PrivateFrameworks/SystemAdministration.framework/Resources/activateSettings -u 2>/dev/null || true
killall Dock Finder SystemUIServer 2>/dev/null || true
echo "macOS settings applied. Some take effect after logging out."
