```
         __      __  _____ __
    ____/ /___  / /_/ __(_) /__  _____
   / __  / __ \/ __/ /_/ / / _ \/ ___/
 _/ /_/ / /_/ / /_/ __/ / /  __(__  )
(_)__,_/\____/\__/_/ /_/_/\___/____/
```

macOS setup, managed with [chezmoi](https://www.chezmoi.io).

## Install

Sign in to the App Store and restore `~/.ssh` and `~/.config/sops/age` from your backup. Then:

```sh
chmod 700 ~/.ssh && chmod 600 ~/.ssh/id_ed25519
/bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
eval "$(/opt/homebrew/bin/brew shellenv)"
brew install chezmoi git-lfs && git lfs install
chezmoi init --apply --source ~/.dotfiles git@github.com:wyosa/.dotfiles.git
```

If a step fails, fix it and run `chezmoi apply` again. The rest is in [MANUAL.md](MANUAL.md).

## Layout

| Path | Contents |
| --- | --- |
| `Brewfile` | Every Homebrew formula, cask and App Store app |
| `home/` | Files that land in `~`: `home/dot_config/fish` → `~/.config/fish` |
| `home/dot_config/mise/config.toml` | Node, Bun, Go tools and global npm packages |
| `home/.chezmoiexternal.toml` | Neovim config, cloned from its own repository |
| `home/.chezmoiscripts/` | Re-run when the `Brewfile`, mise config, macOS or privacy scripts change |
| `macos/setup.sh` | macOS defaults, app preferences, Dock, login items, wallpaper |
| `macos/prefs/*.plist` | Keys merged into each app's preferences; other keys are kept |
| `macos/defaults.sh` | Privacy: analytics, Siri, ad tracking, network lookups (undo: `defaults-revert.sh`) |
| `macos/launchd-disable.sh` | Disables the services in `launchd-disable.list`, only with SIP off (undo: `launchd-disable-revert.sh`) |
| `shell/telemetry.env` | Telemetry opt-out variables, loaded by zsh and fish |
| `shell/telemetry-tools.sh` | Telemetry off in Homebrew, Go, npm, VS Code, Cursor (undo: `telemetry-tools-revert.sh`) |
| `MANUAL.md` | Steps that cannot be scripted: apps without casks, permissions, System Settings, LuLu, DNS, SIP |
| `scripts/pre-reset.sh` | Read-only report of what erasing this Mac would lose |

## Usage

```sh
chezmoi apply                        # sync everything
chezmoi diff                         # preview changes
chezmoi add <file>                   # track a new file
~/.dotfiles/scripts/pre-reset.sh     # what erasing this Mac would lose
```
