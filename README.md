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

```
Brewfile    apps and CLI tools
home/       files linked into ~
macos/      system settings and privacy
shell/      telemetry opt-outs
scripts/    pre-reset check
```

## Usage

```sh
chezmoi apply                        # sync everything
chezmoi diff                         # preview changes
chezmoi add <file>                   # track a new file
~/.dotfiles/scripts/pre-reset.sh     # what erasing this Mac would lose
```
