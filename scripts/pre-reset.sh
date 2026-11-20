#!/bin/bash
# What would be lost if this Mac were erased now? Read-only: it reports, it changes nothing.
# Usage: scripts/pre-reset.sh [project dirs...]   (default: ~/dev/*)
set -uo pipefail
repo="$(cd "$(dirname "$0")/.." && pwd)"
export GIT_TERMINAL_PROMPT=0 GIT_SSH_COMMAND="ssh -o BatchMode=yes -o ConnectTimeout=5"
problems=0
bad() { printf '  ✗ %s\n' "$*"; problems=$((problems + 1)); }
ok() { printf '  ✓ %s\n' "$*"; }
indent() { sed 's/^/      /'; }

echo "Git: uncommitted, unpushed and stashed work"
[[ $# -gt 0 ]] || set -- ~/dev/*/
for dir in "$repo" ~/.config/nvim "$@"; do
  dir="${dir%/}"
  name="${dir/#$HOME/~}"
  if ! git -C "$dir" rev-parse --show-toplevel &>/dev/null; then
    [[ -d "$dir" ]] && [[ -n "$(ls -A "$dir")" ]] && bad "$name: not a Git repository"
    continue
  fi
  git -C "$dir" fetch --quiet --all 2>/dev/null || echo "  ! $name: fetch failed, using cached remote refs"
  dirty=$(git -C "$dir" status --porcelain | wc -l | tr -d ' ')
  unpushed=$(git -C "$dir" log --oneline --branches --not --remotes | wc -l | tr -d ' ')
  stashes=$(git -C "$dir" stash list | wc -l | tr -d ' ')
  if [[ "$dirty$unpushed$stashes" == 000 ]]; then
    ok "$name"
  else
    bad "$name: $dirty changed files, $unpushed unpushed commits, $stashes stashes"
  fi
done

echo
echo "Homebrew: installed but missing from the Brewfile"
# Keep only things you installed yourself (not their dependencies), plus taps.
# shellcheck disable=SC2016
extra="$(brew bundle cleanup --file="$repo/Brewfile" 2>/dev/null | sed '/^Would `brew cleanup`/,$d' |
  grep -Fxf <({ brew leaves --installed-on-request; brew list --cask; brew tap; } 2>/dev/null))"
if [[ -n "$extra" ]]; then bad "add these to the Brewfile or accept losing them:"; indent <<<"$extra"; else ok "Brewfile is complete"; fi

echo
echo "chezmoi: files edited outside the repository"
drift="$(chezmoi status --exclude scripts,externals 2>/dev/null)"
if [[ "$(chezmoi source-path 2>/dev/null)" != "$repo/home" ]]; then
  bad "chezmoi is not set up for $repo"
elif [[ -n "$drift" ]]; then bad "run 'chezmoi diff', then 're-add' or 'apply':"; indent <<<"$drift"; else ok "home matches the repository"; fi

echo
echo "Secrets: copy these off the Mac by hand (they are not in the repository)"
for path in ~/.ssh ~/.config/sops/age ~/.gnupg ~/.kube/config ~/.wakatime.cfg; do
  [[ -e "$path" ]] && printf '  • %s\n' "${path/#$HOME/~}"
done

if command -v docker &>/dev/null && docker info &>/dev/null; then
  echo
  echo "Docker volumes: dump the databases you still need"
  docker volume ls --quiet | grep -vE '^[0-9a-f]{64}$' | sed 's/^/  • /'
fi

cat <<'EOF'

By hand, before erasing:
  • Brave: turn on Brave Sync or export bookmarks; the profile is not synced otherwise
  • Raycast: Settings → Advanced → Export (.rayconfig)
  • TablePlus connections, Bruno collections, OBS scenes
  • ~/Movies, ~/Downloads, ~/superwhisper
  • Bitwarden and 2FA recovery codes reachable from another device
EOF
echo
[[ $problems -eq 0 ]] && echo "No blocking problems found." || echo "$problems problem(s) above."
exit $((problems > 0))
