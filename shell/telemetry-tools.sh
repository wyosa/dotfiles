#!/bin/bash
# Turn off telemetry and update nags in Homebrew, Go, npm, VS Code and Cursor.
# Idempotent. Undo with telemetry-tools-revert.sh: the first run saves the previous
# values to ~/.local/state/dotfiles/telemetry-tools.state and the revert restores them.
set -euo pipefail
cd "$(dirname "$0")"
# shellcheck source=../scripts/lib.sh
source ../scripts/lib.sh

mode=apply
[[ "${1:-}" == --revert ]] && mode=revert
state_init telemetry-tools
failures=0
[[ -x /opt/homebrew/bin/brew ]] && eval "$(/opt/homebrew/bin/brew shellenv)"
command -v mise >/dev/null && eval "$(mise activate bash --shims)" # npm from mise's Node

# setting <name> <wanted value> <getter> <setter>: getter prints the current value,
# setter takes the value to write ("absent" means remove the setting).
setting() {
  local name="$1" want="$2" getter="$3" setter="$4" current saved
  current="$($getter)" || { log warn "$name: cannot read the current value, skipped"; return; }
  if [[ $mode == apply ]]; then
    state_save_once "$name" "$current"
    if [[ "$current" == "$want" ]]; then
      log ok "$name = $want"
    elif $setter "$want"; then log set "$name = $want"; else log fail "$name"; failures=$((failures + 1)); fi
  elif saved="$(state_get "$name")" && [[ "$saved" != "$current" ]]; then
    if $setter "$saved"; then log restore "$name = $saved"; else log fail "$name"; failures=$((failures + 1)); fi
  else
    log ok "$name: already as before"
  fi
}

installed() { command -v "$1" >/dev/null || { log skip "$1: not installed"; return 1; }; }

# Homebrew: read the stored setting, not the HOMEBREW_NO_ANALYTICS override.
brew_get() { [[ "$(env -u HOMEBREW_NO_ANALYTICS brew analytics state)" == *disabled* ]] && echo off || echo on; }
brew_set() { brew analytics "$1" >/dev/null; }
installed brew && setting "brew analytics" off brew_get brew_set

# Go (1.23+): modes are on, local (the default) and off.
go_get() { go telemetry; }
go_set() { go telemetry "$1"; }
installed go && setting "go telemetry" off go_get go_set

# npm: values as written in ~/.npmrc, "absent" when npm uses its default.
npmrc="${NPM_CONFIG_USERCONFIG:-$HOME/.npmrc}"
npm_get() { local v; v="$(sed -n "s/^$npm_key *= *//p" "$npmrc" 2>/dev/null)"; echo "${v:-absent}"; }
npm_set() { if [[ "$1" == absent ]]; then npm config delete "$npm_key"; else npm config set "$npm_key" "$1"; fi; }
if installed npm; then
  for npm_key in fund update-notifier; do setting "npm $npm_key" false npm_get npm_set; done
fi

# VS Code and Cursor settings.json; values are JSON. Files with comments (JSONC) are left alone.
editor_json() {
  python3 - "$editor_file" telemetry.telemetryLevel "$@" <<'PY'
import json, pathlib, sys
path, key = pathlib.Path(sys.argv[1]), sys.argv[2]
try:
    data = json.loads(path.read_text() or "{}") if path.exists() else {}
except ValueError:
    sys.exit(3)  # comments or trailing commas (JSONC): leave the file alone
if len(sys.argv) == 3:
    print(json.dumps(data[key]) if key in data else "absent")
    sys.exit()
if sys.argv[3] == "absent":
    data.pop(key, None)
else:
    data[key] = json.loads(sys.argv[3])
path.write_text(json.dumps(data, indent=4) + "\n")
PY
}
editor_get() { editor_json; }
editor_set() { editor_json "$1"; }
for editor in Code Cursor; do
  editor_file="$HOME/Library/Application Support/$editor/User/settings.json"
  if [[ ! -d "$(dirname "$editor_file")" ]]; then
    log skip "$editor: not installed (no settings folder yet)"
    continue
  fi
  if ! editor_get >/dev/null; then
    log warn "$editor: settings.json has comments; add \"telemetry.telemetryLevel\": \"off\" by hand"
    continue
  fi
  setting "$editor telemetry.telemetryLevel" '"off"' editor_get editor_set
done

[[ $failures -eq 0 ]] || { echo "$failures setting(s) failed, see above."; exit 1; }
