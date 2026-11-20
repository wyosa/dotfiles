#!/bin/bash
# Disable the Apple telemetry, ad and AI services in launchd-disable.list.
# Needs SIP off (csrutil disable in Recovery); with SIP on it changes nothing and exits 0.
# Idempotent. Undo with launchd-disable-revert.sh, then reboot.
# Usage: launchd-disable.sh [--dry-run] [--revert]
#   --dry-run  show what would change; works with SIP on
set -euo pipefail
cd "$(dirname "$0")"
# shellcheck source=../scripts/lib.sh
source ../scripts/lib.sh

# Never touched, whatever the list says: iCloud, keychain and identity, networking,
# Bluetooth, software updates, the window server and login.
# DENY_NAMES match the start of a dot-separated part of the label, so com.apple.secd and
# com.apple.trustd.agent are protected but com.apple.parsecd is not. DENY_ANYWHERE match anywhere.
DENY_NAMES="cloudd secd trustd sharingd softwareupdated mDNSResponder bluetoothd WindowServer loginwindow"
DENY_ANYWHERE="opendirectory securityd keychain"

mode=disable dry=0
for arg in "$@"; do
  case "$arg" in
    --revert) mode=enable ;;
    --dry-run) dry=1 ;;
    *) echo "Usage: $0 [--dry-run] [--revert]" >&2; exit 2 ;;
  esac
done
[[ $EUID -ne 0 ]] || { echo "Run as your user; the script calls sudo for system services."; exit 1; }

# Disabling requires SIP off. Re-enabling is attempted either way: SIP may be back on by then.
if [[ $mode == disable && $dry -eq 0 ]] && ! csrutil status | grep -q 'status: disabled'; then
  echo "SIP is enabled, so launchd services are left alone. Preview with --dry-run."
  exit 0
fi
[[ $dry -eq 1 ]] || sudo -v

denied() {
  local word found=1
  shopt -s nocasematch
  for word in $DENY_NAMES; do [[ ".$1" == *".$word"* ]] && found=0; done
  for word in $DENY_ANYWHERE; do [[ "$1" == *"$word"* ]] && found=0; done
  shopt -u nocasematch
  return $found
}

# Run a launchctl command, with sudo for the system domain; in --dry-run just print it.
lctl() {
  if [[ $dry -eq 1 ]]; then return 0; fi
  if [[ "$domain" == system ]]; then sudo launchctl "$@"; else launchctl "$@"; fi
}

failures=0
uid="$(id -u)"
# Read once: piping launchctl straight into `grep -q` can SIGPIPE under pipefail.
disabled_system="$(launchctl print-disabled system)"
disabled_gui="$(launchctl print-disabled "gui/$uid")"
while read -r kind label _; do
  [[ -z "$kind" || "$kind" == \#* ]] && continue
  case "$kind" in
    system) domain=system disabled_now="$disabled_system" ;;
    gui) domain="gui/$uid" disabled_now="$disabled_gui" ;;
    *) log fail "$label: unknown domain '$kind' (use system or gui)"; failures=$((failures + 1)); continue ;;
  esac
  target="$domain/$label"

  if denied "$label"; then
    log refuse "$label: on the denylist, never touched"
    continue
  fi
  loaded=0 disabled=0 present=0
  launchctl print "$target" &>/dev/null && loaded=1
  grep -qF "\"$label\" => disabled" <<<"$disabled_now" && disabled=1
  if [[ $loaded -eq 1 || $disabled -eq 1 ]] ||
    [[ -f "/System/Library/LaunchDaemons/$label.plist" || -f "/System/Library/LaunchAgents/$label.plist" ]]; then
    present=1
  fi
  if [[ $present -eq 0 ]]; then
    log skip "$label: not on macOS $(os_major)"
    continue
  fi

  verb=""
  if [[ $mode == disable ]]; then
    if [[ $disabled -eq 1 && $loaded -eq 0 ]]; then log ok "$target: already disabled"; continue; fi
    [[ $loaded -eq 1 ]] && { lctl bootout "$target" 2>/dev/null || true; }
    [[ $disabled -eq 1 ]] || lctl disable "$target" || { log fail "$target"; failures=$((failures + 1)); continue; }
    verb=disabled
  else
    if [[ $disabled -eq 0 ]]; then log ok "$target: already enabled"; continue; fi
    lctl enable "$target" || { log fail "$target (with SIP on, turn it off temporarily)"; failures=$((failures + 1)); continue; }
    verb=enabled
  fi
  if [[ $dry -eq 1 ]]; then log would "$target: $verb"; else log "$verb" "$target"; fi
done <launchd-disable.list

[[ $mode == enable && $dry -eq 0 ]] && echo "Reboot so the re-enabled services start again."
[[ $failures -eq 0 ]] || { echo "$failures service(s) failed, see above."; exit 1; }
