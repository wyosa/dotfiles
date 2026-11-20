# PATH: earlier entries win; directories that do not exist are skipped.
# Runs before Homebrew's mise-activate.fish (conf.d files load in name order),
# so mise builds its PATH on top of this one.
fish_add_path --global --path --move \
    /opt/homebrew/bin \
    /opt/homebrew/sbin \
    /opt/homebrew/opt/rustup/bin \
    ~/.local/bin \
    ~/go/bin \
    ~/.cargo/bin
fish_add_path --global --path --append ~/.orbstack/bin
