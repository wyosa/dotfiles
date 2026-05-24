```
       __      __  _____ __
  ____/ /___  / /_/ __(_) /__  _____
 / __  / __ \/ __/ /_/ / / _ \/ ___/
/ /_/ / /_/ / /_/ __/ / /  __(__  )
\__,_/\____/\__/_/ /_/_/\___/____/
```

# dotfiles

Personal macOS dotfiles and setup scripts.

## Fresh install

```sh
xcode-select --install
```

Set up GitHub SSH, then clone:

```sh
cd
git clone git@github.com:wyosa/dotfiles.git
cd dotfiles
```

Install Homebrew manually if `brew` is missing:

```sh
/bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
```

Run setup:

```sh
./setup.sh
```

## Scripts

```sh
./scripts/brew.sh        # Homebrew, casks, mas apps
./scripts/lfs.sh         # Git LFS assets
./scripts/submodules.sh  # Git submodules
./scripts/bootstrap.sh   # Symlink dotfiles into $HOME
./scripts/tmux.sh        # TPM and tmux plugins
./scripts/mise.sh        # mise tools, opt-in trust
./scripts/macos.sh       # macOS defaults
```

`scripts/mise.sh` only installs tools when explicitly trusted:

```sh
MISE_TRUST_CONFIGS=1 ./scripts/mise.sh
```

Login items are also opt-in:

```sh
ENABLE_LOGIN_ITEMS=1 ./scripts/macos.sh
```

## Checks

```sh
bash -n setup.sh scripts/*.sh
shellcheck setup.sh scripts/*.sh
fish -n .config/fish/config.fish .config/fish/conf.d/theme.fish
jq empty .config/opencode/opencode.json .config/opencode/tui.json
brew bundle check --file Brewfile --verbose
npm --prefix .config/opencode audit --package-lock-only --omit=dev
git submodule status --recursive
git status --short --ignored
git ls-files --others --ignored --exclude-standard
find . -path ./.git -prune -o -type f -perm -111 -print
```

## Local files

Ignored because they are machine-local or may contain secrets:

```sh
.gitconfig
.wakatime
.config/fish/fish_variables
.config/opencode/node_modules
.config/opencode/package.json
.config/opencode/package-lock.json
```

Notes:

- `setup.sh` does not run the remote Homebrew installer.
- `.config/opencode` is linked file-by-file, so ignored npm files stay local.
- Git LFS stores icons and wallpapers.
- FileVault must be enabled interactively with `sudo fdesetup enable`.
