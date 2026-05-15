```
       __      __  _____ __
  ____/ /___  / /_/ __(_) /__  _____
 / __  / __ \/ __/ /_/ / / _ \/ ___/
/ /_/ / /_/ / /_/ __/ / /  __(__  )
\__,_/\____/\__/_/ /_/_/\___/____/
```

## Fresh macOS Setup

Run this after a clean macOS install.

### 1. Install Apple Command Line Tools

```sh
xcode-select --install
```

Wait until the installer finishes. If this step was already done, macOS will say the tools are installed.

### 2. Prepare GitHub SSH Access

If your SSH key is already restored, just test it:

```sh
ssh -T git@github.com
```

If you need a new key:

```sh
ssh-keygen -t ed25519 -C "your-email@example.com"
eval "$(ssh-agent -s)"
ssh-add --apple-use-keychain ~/.ssh/id_ed25519
pbcopy < ~/.ssh/id_ed25519.pub
open https://github.com/settings/keys
```

Add the copied public key to GitHub, then verify:

```sh
ssh -T git@github.com
```

### 3. Clone Dotfiles

```sh
cd
git clone git@github.com:wyosa/dotfiles.git
cd dotfiles
```

### 4. Optional: Sign In To App Store

Do this before `./setup.sh` if you want `mas` apps installed in the same pass:

```sh
open -a "App Store"
```

Sign in manually.

### 5. Run Full Setup

```sh
./setup.sh
```

If Command Line Tools were missing, `setup.sh` starts Apple's installer and stops. After the installer finishes, run it again:

```sh
./setup.sh
```

## What `setup.sh` Runs

`setup.sh` runs these scripts in this order:

```sh
./brew.sh
./submodules.sh
./bootstrap.sh
./mise.sh
./.macos
```

The order matters:

1. `brew.sh` installs Homebrew, formulae, casks, Go tools, and App Store apps from `Brewfile`.
2. `submodules.sh` initializes git submodules such as `.config/nvim`.
3. `bootstrap.sh` links dotfiles into `$HOME` and backs up existing files to `~/.dotfiles-backup/<timestamp>`.
4. `mise.sh` trusts the repo-local mise config and installs configured tool versions.
5. `.macos` applies macOS settings, Dock layout, power settings, firewall, default shell, default browser, and login LaunchAgents.

## Run Steps Separately

Install or update Homebrew packages:

```sh
./brew.sh
```

Retry App Store apps after signing in:

```sh
./brew.sh
```

Retry git submodules after GitHub SSH is ready:

```sh
./submodules.sh
```

Relink dotfiles:

```sh
./bootstrap.sh
```

Install mise tools:

```sh
./mise.sh
```

Reapply macOS settings:

```sh
./.macos
```

## Verification Commands

Check shell script syntax:

```sh
bash -n setup.sh brew.sh bootstrap.sh .macos mise.sh submodules.sh
shellcheck setup.sh brew.sh bootstrap.sh .macos mise.sh submodules.sh
```

Check fish config syntax:

```sh
fish -n .config/fish/config.fish
```

Check OpenCode config JSON:

```sh
jq empty .config/opencode/opencode.json
```

Check Brewfile parsing:

```sh
brew bundle list --file Brewfile --formula
brew bundle list --file Brewfile --casks
brew bundle list --file Brewfile --mas
brew bundle list --file Brewfile --go
```

Check what Homebrew still needs to install:

```sh
brew bundle check --file Brewfile --verbose
```

Check mise tools:

```sh
mise install --dry-run --cd ~/dev/dotfiles
```

Check git submodules:

```sh
git submodule status --recursive
```

## Local Files Not Tracked

These files are intentionally ignored because they are machine-local or may contain secrets:

```sh
.gitconfig
.wakatime
.config/fish/fish_variables
```

Restore `.gitconfig` and `.wakatime` manually from your private backup if you need them.

## Notes

- Formulae are based on top-level `brew leaves`, plus bootstrap helpers such as `duti`, `shellcheck`, `stylua`, and Markdown lint CLIs. Transitive dependencies are not listed separately.
- Goodnotes is intentionally excluded from `mas`.
- Mac App Store installs are best-effort. If App Store sign-in is missing, setup continues and prints a rerun hint.
- Git submodules are best-effort. If GitHub SSH access is not ready yet, setup continues and skips linking an empty Neovim config.
- Fish universal variables are intentionally not tracked. Runtime PATH is generated from `config.fish`.
- App-specific preferences for AltTab, Raycast, Rectangle, Mos, OrbStack, Shottr, Barbee, RunCat, CommandShift, and BetterDisplay are not copied.
- CommandShift is added as a login item when `/Applications/CommandShift.app` exists, but it is not installed by Brew because there is no matching cask in the current Homebrew index.
- FileVault cannot be silently enabled by a script. If it is off, setup prints this command:

```sh
sudo fdesetup enable
```
