#!/usr/bin/env bash
# Install CommandShift: verify the download, back up and replace the application.
# Run with ./setup.sh commandshift.

set -euo pipefail
# shellcheck source=setup.sh
source "$(dirname "${BASH_SOURCE[0]}")/../setup.sh"

# Official release version and SHA-256, verified on 2026-09-27.
version=1.07
digest=ea2e8d932d6bb301716496bb9bafa2690d296a126e992db63798585fcf932eac
url="https://github.com/VasylBaran/CommandShift/releases/download/$version/CommandShift-universal.dmg"
app=/Applications/CommandShift.app
bundle=vasybaran.loveFromUkraine.CommandShift
team=R4X4GLC56D

if [[ -d "$app" ]]; then
  verify_app "$app" "$bundle" "$team" || die 'Existing CommandShift has an unexpected identity or invalid signature.'
  installed="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$app/Contents/Info.plist" 2>/dev/null || true)"
  # Keep a newer signed version if one is already installed.
  if [[ -n "$installed" ]] && python3 - "$installed" "$version" <<'PYVERSION'; then
import re
import sys


def version_parts(version):
    return tuple(int(part) for part in re.findall(r"\d+", version))


installed_version = version_parts(sys.argv[1])
required_version = version_parts(sys.argv[2])
raise SystemExit(0 if installed_version >= required_version else 1)
PYVERSION
    echo "CommandShift $installed is already installed."
    exit 0
  fi
  if /usr/bin/pgrep -x CommandShift >/dev/null; then
    die 'Quit CommandShift before replacing it, then rerun scripts/commandshift.sh.'
  fi
fi

# Download the DMG into a temporary directory and detach it on exit.
temp_dir="$(mktemp -d -t dotfiles-commandshift)"
mounted=0
cleanup() {
  if [[ "$mounted" -eq 1 ]]; then
    /usr/bin/hdiutil detach "$temp_dir/mount" -quiet || return
  fi
  rm -rf "$temp_dir"
}
trap cleanup EXIT
mkdir "$temp_dir/mount"
/usr/bin/curl --disable --fail --show-error --silent --location --proto '=https' --tlsv1.2 "$url" -o "$temp_dir/app.dmg"
# Verify the DMG checksum first, then the application's signature.
actual="$(/usr/bin/shasum -a 256 "$temp_dir/app.dmg" | awk '{print $1}')"
[[ "$actual" == "$digest" ]] || die 'CommandShift download failed SHA-256 verification.'
/usr/bin/hdiutil attach -readonly -nobrowse -quiet -mountpoint "$temp_dir/mount" "$temp_dir/app.dmg"
mounted=1
verify_app "$temp_dir/mount/CommandShift.app" "$bundle" "$team" || die 'Downloaded CommandShift failed signature or identity verification.'

# Verify the staged copy before moving the installed application.
staging="/Applications/.dotfiles-CommandShift-$$.app"
[[ ! -e "$staging" && ! -L "$staging" ]] || die "Staging path already exists: $staging"
backup=""
if [[ -w /Applications ]]; then
  /usr/bin/ditto "$temp_dir/mount/CommandShift.app" "$staging"
else
  sudo /usr/bin/ditto "$temp_dir/mount/CommandShift.app" "$staging"
fi
verify_app "$staging" "$bundle" "$team" || die "Staged app failed verification: $staging"
# Keep the previous version in backup and restore it if the final move fails.
if [[ -e "$app" ]]; then
  backup="$target_home/.dotfiles-backup/$(date +%Y%m%d-%H%M%S)-commandshift"
  mkdir -p "$backup"
  sudo /bin/mv "$app" "$backup/CommandShift.app"
fi
if [[ -w /Applications ]]; then
  if ! /bin/mv "$staging" "$app"; then
    [[ -z "$backup" ]] || sudo /bin/mv "$backup/CommandShift.app" "$app"
    die 'Failed to move the staged CommandShift into place.'
  fi
else
  if ! sudo /bin/mv "$staging" "$app"; then
    [[ -z "$backup" ]] || sudo /bin/mv "$backup/CommandShift.app" "$app"
    die 'Failed to move the staged CommandShift into place.'
  fi
fi
echo "Installed CommandShift $version. Allow Input Monitoring when first prompted."
