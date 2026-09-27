```
         __      __  _____ __
    ____/ /___  / /_/ __(_) /__  _____
   / __  / __ \/ __/ /_/ / / _ \/ ___/
 _/ /_/ / /_/ / /_/ __/ / /  __(__  )
(_)__,_/\____/\__/_/ /_/_/\___/____/
```

Personal configuration and a repeatable Mac setup for macOS 26 or newer. The repository belongs in
`~/.dotfiles`; applications read their usual paths through symlinks.
Run the installer as your normal user, without `sudo` before the script.

## Install

On a clean Mac, finish `xcode-select --install`, restore your SSH access to GitHub,
and sign in to the App Store. Then:

```sh
git clone git@github.com:wyosa/.dotfiles.git "$HOME/.dotfiles"
cd "$HOME/.dotfiles"
./setup.sh
```

Setup installs Homebrew packages, Git LFS wallpapers, the Neovim submodule, config
links, tmux plugins, mise runtimes, Docker Compose, Rust stable and CommandShift.
It then installs App Store apps, configures Git, applies macOS/app preferences,
rebuilds the Dock and sets up login agents. Failed steps produce a nonzero exit
status; fix the cause and rerun. Existing configs are backed up under
`~/.dotfiles-backup`; local Neovim changes are preserved.

Running setup applies changes. Editing these files alone does not run the installer.
Wallpapers in `appearance/wallpapers` are only downloaded and stored, never applied.

## Files to edit

- `Brewfile`: applications, CLI tools, fonts and App Store IDs. mise itself comes
  from Homebrew; runtime versions are in `.config/mise/config.toml`.
- `setup.sh`: installation order, symlinks and individual steps.
- `scripts/macos.sh`: macOS settings, fish login shell and startup applications.
  `.config/macos/*.plist` contains selected app preferences; other keys are retained.
- `.config/macos/dock.txt`: Dock order from the reference screenshot. Finder and
  Trash are supplied by macOS. Missing apps prevent changes; failed updates roll back.
  `apps.json` lists app identities for checks and preference backups.
- `.config/`, `.local/` and root dotfiles: the actual application configs.
- `scripts/commandshift.sh`: CommandShift 1.07 from the official release, verified
  by SHA-256, bundle identity and developer signature.
- `scripts/check.py`: read-only installation checks.
- `scripts/recovery.py`: optional encrypted backup and recovery commands.

`~/.tmux.conf` links to `~/.dotfiles/.tmux.conf`, `~/.gitconfig` to
`~/.dotfiles/.gitconfig`, and the managed `~/.config` paths work the same way.
Git identity and machine-specific settings stay in **`~/.gitconfig.local`**, which
is included by the shared Git config. Setup preserves an existing personal
`.gitconfig` there before replacing it with a link. If both private files already
exist, merge them before running `link`; setup will not guess which values to keep.

ChatGPT uses the current `chatgpt` cask and is explicitly updated, including
self-updating releases. `codex` is the separate CLI. Tailscale uses `tailscale-app`;
its CLI wrapper is `~/.local/bin/tailscale`. An older installed `tailscale` formula
can still take precedence in PATH. BetterMouse, Blender, UTM, VS Code and Postman
are excluded; setup does not uninstall existing applications.

Homebrew disabled the old `tldr` formula; `tlrc` supplies the same `tldr` command.
The Task tap now publishes a cask, so its Brewfile entry uses `cask`.
**qBittorrent requires manual installation**: its Homebrew cask is disabled because
it fails Gatekeeper checks. Use the [official download page](https://www.qbittorrent.org/download)
and review the macOS warning before installing. Setup does not bypass Gatekeeper;
`check` continues to report a missing qBittorrent app until it is installed.

RunCat Neo replaces the unavailable legacy RunCat App Store entry. It requires
macOS 26 or newer. Purchased legacy runners cannot be transferred; keep a separate
backup of the old app if you need them. See the [developer's migration notice](https://kyome.io/runcat/index.html?lang=en).

## Individual commands

```sh
./setup.sh --help
./setup.sh brew                  # Homebrew packages and the latest ChatGPT
./setup.sh mas                   # Retry App Store installs after signing in
./setup.sh link                  # Connect configs, preserving replaced files
./setup.sh identity              # Set missing private Git identity after linking
./setup.sh macos                 # App/macOS preferences, Dock and login agents
./setup.sh check                 # Inspect the Mac without applying settings
./setup.sh check --before-reset  # Also check unpublished Git changes
```

Missing Git name/email are requested interactively; `DOTFILES_GIT_NAME` and
`DOTFILES_GIT_EMAIL` support unattended setup. `DOTFILES_WAKATIME_FILE` points to a
private file to restore as `~/.wakatime.cfg`. `INSTALL_WAILS=1 ./setup.sh tools`
adds Wails 2.15.0. `ENABLE_LOGIN_ITEMS=0` skips startup agents; `SKIP_SUDO=1` skips
privileged settings.

## Before erasing the Mac

1. Save the latest dotfiles **and** Neovim changes outside this Mac. A fresh clone
   only contains committed and pushed files; the parent repository must reference
   the pushed Neovim commit. The encrypted backup below also captures uncommitted
   files, both Git repositories and local LFS objects.
2. Close applications and export Raycast, LuLu rules, TablePlus connections, Bruno
   collections, OBS scenes and any other important app data to
   `~/Documents/dotfiles-exports`. Check cloud sync and export VM/container data.
3. Create an encrypted backup on another drive, extract it, and inspect the result:

```sh
./setup.sh backup /Volumes/Backup/mac.sparseimage --size 64g --extra "$HOME/dev"
./setup.sh extract /Volumes/Backup/mac.sparseimage --to "$HOME/RestoredMac"
```

Replace example paths with your own. Repeat `--extra` for projects, vaults, media
and VM/database exports. The AES-256 image requests a password in the terminal;
`--size` is its maximum growing size. Keep the password separately. Extraction
checks SHA-256 hashes and produces **unencrypted private data**.

This is a selected-file backup, not a full disk image. Review `HOME_PATHS` in
`scripts/recovery.py`: it includes SSH, private Git settings and selected app data.
Symlinks are preserved as links; targets outside the selected paths need their own
backup. Keychain, licenses, VM disks and all other folders need separate protection.
A Time Machine backup provides broader coverage. Confirm password-manager access,
2FA recovery codes and any local-only passwords before erasing the disk.

`check --before-reset` uses local upstream refs. Fetch both repositories first if
using it to assess published changes. It also checks the current installation, so
settings you intentionally have not applied can fail. **A passing check does not
prove that an off-Mac backup exists or contains everything you need.**

## Restore

After installing Command Line Tools on the clean Mac, extract the image using an
available copy of this repository, or open it in Finder and copy its `snapshot`
folder into a private directory. For the extraction path above:

```sh
bash "$HOME/RestoredMac/repository/setup.sh" restore "$HOME/RestoredMac"
cd "$HOME/.dotfiles"
./setup.sh
```

Restore writes the repository to `~/.dotfiles`, then restores selected home files
and app preferences. Previous files go into `~/.dotfiles-backup`. A failed copy
restores that item, but the entire operation is not atomic. Move `extras/` contents
back to their intended locations yourself. For a Finder copy, use the actual
`snapshot` path instead of `~/RestoredMac`. Normal setup never runs backup/restore.

Account sign-ins, App Store access, licenses, Accessibility/Input Monitoring,
screen/microphone permissions, LuLu/Tailscale approval and FileVault remain
interactive. Log in again after setup and check hotkeys and the default browser.
