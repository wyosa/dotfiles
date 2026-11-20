# shellcheck shell=bash
# Shared helpers for the scripts in macos/ and shell/. Sourced, never run on its own.
# Written for macOS's /bin/bash 3.2.

# log <status> <message>: one aligned line per action.
log() { printf '  %-7s %s\n' "$1" "$2"; }

# macOS major version from sw_vers, e.g. 26.
os_major() { sw_vers -productVersion | cut -d. -f1; }

# os_supports <range>: "*" any version, "13.." 13 and newer, "..15" up to 15, "13..15" or "26" exact.
os_supports() {
  local range="$1" major min max
  major="$(os_major)"
  [[ -z "$range" || "$range" == "*" ]] && return 0
  min="${range%%..*}" max="${range##*..}"
  [[ -z "$min" || "$major" -ge "$min" ]] && [[ -z "$max" || "$major" -le "$max" ]]
}

# Values from before the first apply, so a revert can put them back.
# One file per script in ~/.local/state/dotfiles, "key<TAB>value" per line.
# The first apply wins: rerunning an apply never overwrites what was saved.
state_init() {
  STATE="${XDG_STATE_HOME:-$HOME/.local/state}/dotfiles/$1.state"
  mkdir -p "$(dirname "$STATE")"
  touch "$STATE"
}
state_get() { awk -F'\t' -v k="$1" '$1 == k { print $2; found = 1; exit } END { exit !found }' "$STATE"; }
state_save_once() { state_get "$1" >/dev/null || printf '%s\t%s\n' "$1" "$2" >>"$STATE"; }

# Reload preference caches and the UI processes that read them.
apply_changes() { killall cfprefsd Finder Dock SystemUIServer 2>/dev/null || true; }
