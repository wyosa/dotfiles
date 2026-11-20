# Prompt: active venv, shortened directory and Git branch, e.g. "(.venv) ~/…/app [main] ) ".
function fish_prompt
    # Prompt color.
    set -l normal (set_color normal)

    # Active Python environment.
    set -l venv_info ""
    if test -n "$VIRTUAL_ENV"
        set -l venv_name (basename "$VIRTUAL_ENV")
        set venv_info "($venv_name) "
    end

    # Shortened current directory.
    set -l pwd_info ""
    set -l current_dir (pwd)

    if test "$current_dir" = "$HOME"
        set -l username (whoami)
        set pwd_info "$username"
    else
        set -l dir_name (basename "$current_dir")
        set -l relative_path (string replace "$HOME/" "" "$current_dir")

        if test "$relative_path" != (basename "$relative_path")
            set pwd_info "~/…/$dir_name"
        else
            set pwd_info "~/$dir_name"
        end
    end

    # Git branch, when the current directory belongs to a repository.
    set -l git_branch ""
    if git rev-parse --git-dir >/dev/null 2>&1
        set git_branch (git branch --show-current 2>/dev/null)
        if test -n "$git_branch"
            set git_branch " [$git_branch]"
        end
    end

    echo -n "$normal$venv_info$pwd_info$git_branch ) "
end
