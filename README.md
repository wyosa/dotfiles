```
         __      __  _____ __
    ____/ /___  / /_/ __(_) /__  _____
   / __  / __ \/ __/ /_/ / / _ \/ ___/
 _/ /_/ / /_/ / /_/ __/ / /  __(__  )
(_)__,_/\____/\__/_/ /_/_/\___/____/
```

Personal macOS setup, managed with [chezmoi](https://www.chezmoi.io). Configs in `home/` are
symlinked into `~`, packages come from the `Brewfile`, and `macos/setup.sh` applies system settings.

## Layout

| Path | Contents |
| --- | --- |
| `Brewfile` | Every Homebrew formula, cask and App Store app |
| `home/` | Files that land in `~`: `home/dot_config/fish` → `~/.config/fish` |
| `home/dot_config/mise/config.toml` | Node, Bun, Go tools and global npm packages |
| `home/.chezmoiexternal.toml` | Neovim config, cloned from its own repository |
| `home/.chezmoiscripts/` | Re-run when `Brewfile`, the mise config or `macos/` change |
| `macos/setup.sh` | macOS defaults, app preferences, Dock, login items, wallpaper |
| `macos/prefs/*.plist` | Keys merged into each app's preferences; other keys are kept |
| `macos/defaults.sh` | Privacy: analytics, Siri, ad tracking, network lookups (undo: `defaults-revert.sh`) |
| `macos/launchd-disable.sh` | Disables the services in `launchd-disable.list`, only with SIP off (undo: `launchd-disable-revert.sh`) |
| `shell/telemetry.env` | Telemetry opt-out variables, loaded by zsh and fish |
| `shell/telemetry-tools.sh` | Telemetry off in Homebrew, Go, npm, VS Code, Cursor (undo: `telemetry-tools-revert.sh`) |
| `MANUAL.md` | Privacy steps that cannot be scripted: System Settings, LuLu, DNS, SIP |
| `scripts/pre-reset.sh` | Read-only report of what erasing this Mac would lose |

## New Mac

1. Sign in to iCloud and the App Store, then run `xcode-select --install`.
2. Restore `~/.ssh` and `~/.config/sops/age` from your private backup, then
   `chmod 700 ~/.ssh && chmod 600 ~/.ssh/id_ed25519`.
3. Install Homebrew and apply everything:

   ```sh
   /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
   eval "$(/opt/homebrew/bin/brew shellenv)"
   brew install chezmoi git-lfs && git lfs install
   chezmoi init --apply --source ~/.dotfiles git@github.com:wyosa/.dotfiles.git
   ```

   chezmoi asks for your Git name and email once, links the configs and clones Neovim. It then runs
   `brew bundle`, `mise install`, `macos/setup.sh` and the privacy scripts, which ask for your sudo
   password. If a step fails, fix the cause and run `chezmoi apply` again. Steps that already
   succeeded are skipped.
4. Finish by hand:
   - install the apps that have no cask: qBittorrent (Homebrew disabled its cask), Orca,
     Dolphin Anty and GeeLark;
   - grant Accessibility, Input Monitoring and Screen Recording when apps ask;
   - approve LuLu and Tailscale, turn on FileVault;
   - go through [MANUAL.md](MANUAL.md) for the privacy settings;
   - log out and back in.

## Everyday use

| Task | How |
| --- | --- |
| Edit a config | Edit it in place: `~/.config/…` files are symlinks into this repository |
| Track a new file | `chezmoi add ~/.config/foo/bar` |
| Add a package | Add it to `Brewfile` or the mise config, then `chezmoi apply` |
| Change a macOS setting | Edit `macos/setup.sh`, then `chezmoi apply` (or run the script directly) |
| See what is out of sync | `chezmoi status`, `chezmoi diff` |
| Update Neovim from its remote | `git -C ~/.config/nvim pull`, or `chezmoi apply --refresh-externals` |

`~/.gitconfig` is rendered from `home/dot_gitconfig.tmpl`, so it is a regular file, not a symlink.
Copy any manual changes into the template. Name and email are stored in
`~/.config/chezmoi/chezmoi.toml`.

## Before erasing this Mac

```sh
~/.dotfiles/scripts/pre-reset.sh
```

The report covers:

- uncommitted, unpushed and stashed work in this repository, `~/.config/nvim` and every
  repository in `~/dev`;
- Homebrew packages that are missing from the Brewfile;
- configs edited outside chezmoi;
- Docker volumes;
- secrets and app data that must be copied by hand.

Secrets such as `~/.ssh` and `~/.config/sops/age` are never stored in this repository. Copy them
to an encrypted drive or a password manager yourself.
