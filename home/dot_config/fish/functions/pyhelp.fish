function pyhelp --description "Show a Python environment quick reference"
    printf '%s\n' \
        'Python environment quick reference' \
        '' \
        'Recommended workflow: pyenv + project-local .venv' \
        '  pyenv install <version>        Install a Python version' \
        '  pyenv local <version>          Select it for the current project' \
        '  python -m venv .venv           Create the virtual environment' \
        '  venv                           Activate .venv' \
        '  python -m pip install -U pip   Upgrade pip' \
        '  deactivate                     Leave the virtual environment' \
        '' \
        'Pyenv version management' \
        '  pyenv install --list           List available Python versions' \
        '  pyenv versions                 List installed Python versions' \
        '  pyenv version                  Show the active Python version' \
        '  pyenv global <version>         Set the default Python version' \
        '  pyenv local --unset            Remove the local version setting' \
        '  pyenv uninstall <version>      Uninstall a Python version' \
        '' \
        'Checks' \
        '  python --version               Show the active Python version' \
        '  command -v python              Show the active Python executable' \
        '  python -m pip --version        Show the active pip installation' \
        '' \
        'pyenv local creates a .python-version file in the current directory.'
end
