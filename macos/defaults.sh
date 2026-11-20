#!/bin/bash
# Privacy defaults: analytics, Siri, ad tracking, network lookups, .DS_Store on shares.
# Works with SIP on. Idempotent: rerun any time. Undo with defaults-revert.sh.
# The first apply saves the previous values to ~/.local/state/dotfiles/defaults.state;
# the revert restores them (keys that did not exist before are deleted again).
set -euo pipefail
cd "$(dirname "$0")"
# shellcheck source=../scripts/lib.sh
source ../scripts/lib.sh

mode=apply
[[ "${1:-}" == --revert ]] && mode=revert
[[ $EUID -ne 0 ]] || { echo "Run as your user; the script calls sudo where needed."; exit 1; }
state_init defaults
sudo -v
failures=0

# pref <scope> <macOS> <domain> <key> <type> <value>
#   scope  user: current user | root: via sudo | sandbox: sandboxed app, needs Full Disk Access
#          for the terminal; a failed write there only warns
#   macOS  versions where the key exists (see os_supports in scripts/lib.sh); others are skipped.
#          Checked against macOS 26.7 by searching the system for the key name, e.g.
#          grep -alF DSDontWriteUSBStores /System/Volumes/Preboot/Cryptexes/OS/System/Library/dyld/dyld_shared_cache_arm64e*
#   type   bool | int | string
pref() {
  local scope="$1" os="$2" domain="$3" key="$4" type="$5" want="$6"
  local id="$domain|$key" name="${domain##*/} $key" current saved
  if ! os_supports "$os"; then
    log skip "$name: not used on macOS $(os_major) (only $os)"
    return
  fi
  [[ "$type" == bool ]] && { [[ "$want" == true ]] && want=1 || want=0; }
  current="$(pref_read "$scope" "$domain" "$key")"

  if [[ "$mode" == apply ]]; then
    if [[ "$current" == "$type $want" ]]; then
      state_save_once "$id" "$current" # already so before the first apply: revert keeps it
      log ok "$name = $want"
    elif pref_run "$scope" defaults write "$domain" "$key" "-$type" "$(pref_value "$type" "$want")" &>/dev/null; then
      state_save_once "$id" "$current"
      log set "$name = $want"
    else
      pref_failed "$scope" "$name"
    fi
    return
  fi

  if saved="$(state_get "$id")"; then
    if [[ "$saved" == "$current" ]]; then
      log ok "$name: already as before"
    elif [[ "$saved" == absent ]]; then
      if pref_run "$scope" defaults delete "$domain" "$key" &>/dev/null; then log restore "$name: removed"; else pref_failed "$scope" "$name"; fi
    elif pref_run "$scope" defaults write "$domain" "$key" "-${saved%% *}" "$(pref_value "${saved%% *}" "${saved#* }")" &>/dev/null; then
      log restore "$name = ${saved#* }"
    else
      pref_failed "$scope" "$name"
    fi
  elif [[ "$current" == "$type $want" ]]; then
    if pref_run "$scope" defaults delete "$domain" "$key" &>/dev/null; then
      log restore "$name: no saved value, removed (macOS default)"
    else
      pref_failed "$scope" "$name"
    fi
  else
    log skip "$name: not set by this script"
  fi
}

pref_run() {
  local scope="$1"
  shift
  if [[ "$scope" == root ]]; then sudo "$@"; else "$@"; fi
}

# `defaults read` shows booleans as 1/0, but `defaults write -bool` only takes true/false.
pref_value() {
  if [[ "$1" != bool ]]; then
    echo "$2"
  elif [[ "$2" == 1 ]]; then echo true; else echo false; fi
}

# Prints "<type> <value>", or "absent" when the key is not set (or cannot be read).
pref_read() {
  local type value
  type="$(pref_run "$1" defaults read-type "$2" "$3" 2>/dev/null)" || { echo absent; return; }
  value="$(pref_run "$1" defaults read "$2" "$3" 2>/dev/null)" || true
  case "$type" in
    *boolean) type=bool ;;
    *integer) type=int ;;
    *string) type=string ;;
    *) type=other ;;
  esac
  echo "$type $value"
}

pref_failed() {
  if [[ "$1" == sandbox ]]; then
    log warn "$2: no access. Give your terminal Full Disk Access (System Settings → Privacy & Security), then rerun"
  else
    log fail "$2"
    failures=$((failures + 1))
  fi
}

# Remote Apple Events (systemsetup). The state is saved like a defaults key.
remote_apple_events() {
  local current saved
  if ! grep -aq -- -setremoteappleevents /usr/sbin/systemsetup; then
    log skip "Remote Apple Events: systemsetup has no such option on macOS $(os_major)"
    return
  fi
  current="$(sudo systemsetup -getremoteappleevents 2>&1 | awk -F': ' '/Remote Apple Events/ { print tolower($2) }')" || true
  if [[ "$current" != on && "$current" != off ]]; then
    log warn "Remote Apple Events: cannot read the state (systemsetup may need Full Disk Access for the terminal)"
    return
  fi
  if [[ "$mode" == apply ]]; then
    [[ "$current" == off ]] && { state_save_once remote_apple_events off; log ok "Remote Apple Events = off"; return; }
    if sudo systemsetup -setremoteappleevents off >/dev/null; then
      state_save_once remote_apple_events on
      log set "Remote Apple Events = off"
    else
      pref_failed root "Remote Apple Events"
    fi
  elif saved="$(state_get remote_apple_events)" && [[ "$saved" != "$current" ]]; then
    if sudo systemsetup -setremoteappleevents "$saved" >/dev/null; then
      log restore "Remote Apple Events = $saved"
    else
      pref_failed root "Remote Apple Events"
    fi
  else
    log ok "Remote Apple Events: already as before"
  fi
}

# Security updates stay automatic: only report if something else turned them off.
check_security_updates() {
  local key
  for key in CriticalUpdateInstall ConfigDataInstall; do
    [[ "$(defaults read /Library/Preferences/com.apple.SoftwareUpdate "$key" 2>/dev/null || echo 1)" == 1 ]] ||
      log warn "SoftwareUpdate $key is off: security responses and XProtect are not installed automatically"
  done
}

echo "Analytics and diagnostics"
crash="/Library/Application Support/CrashReporter/DiagnosticMessagesHistory"
pref root '*' "$crash" AutoSubmit bool false
pref root '*' "$crash" ThirdPartyDataSubmit bool false
pref user '*' com.apple.CrashReporter DialogType string none
pref user '*' com.apple.appleseed.FeedbackAssistant Autogather bool false

echo "Siri"
pref user '*' com.apple.assistant.support "Assistant Enabled" bool false
pref user '*' com.apple.assistant.support "Siri Data Sharing Opt-In Status" int 2
pref user '*' com.apple.Siri StatusMenuVisible bool false
pref user '..15' com.apple.Siri UserHasDeclinedEnable bool true # not read by macOS 26

echo "Advertising"
pref user '*' com.apple.AdLib allowApplePersonalizedAdvertising bool false
pref user '*' com.apple.AdLib allowIdentifierForAdvertising bool false

echo "Network lookups"
pref user '*' com.apple.lookup.shared LookupSuggestionsDisabled bool true
pref sandbox '*' com.apple.Safari UniversalSearchEnabled bool false
pref sandbox '*' com.apple.Safari SuppressSearchSuggestions bool true

echo "No .DS_Store on network and USB volumes"
pref user '*' com.apple.desktopservices DSDontWriteNetworkStores bool true
pref user '..15' com.apple.desktopservices DSDontWriteUSBStores bool true # not read by macOS 26

echo "Remote access and updates"
remote_apple_events
# Only "install macOS updates automatically". Security responses and XProtect
# (CriticalUpdateInstall, ConfigDataInstall) are never touched.
pref root '*' /Library/Preferences/com.apple.SoftwareUpdate AutomaticallyInstallMacOSUpdates bool false
[[ "$mode" == apply ]] && check_security_updates

apply_changes
[[ $failures -eq 0 ]] || { echo "$failures setting(s) failed, see above."; exit 1; }
