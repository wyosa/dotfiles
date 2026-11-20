# fish: environment and tool integrations.
# PATH is in conf.d/00-path.fish, the prompt and helpers in functions/.
# mise needs no line here: Homebrew's mise activates itself (vendor_conf.d/mise-activate.fish).
set -g fish_greeting
set -gx VIRTUAL_ENV_DISABLE_PROMPT 1 # fish_prompt shows the active venv itself
set -gx PYENV_ROOT $HOME/.pyenv

if command -q pyenv; and status --is-interactive
    pyenv init - | source
    # Hide pyenv shims from Homebrew (avoids `brew doctor` config-script warnings).
    function brew --wraps brew
        env PATH=(string join : (string match --invert -- (pyenv root)/shims $PATH)) brew $argv
    end
end
