# Dark fish palette. Select it with theme dark.

set -g fish_color_normal normal

# Commands and keywords
set -g fish_color_command normal
set -g fish_color_keyword normal

# Arguments and options
set -g fish_color_param normal
set -g fish_color_option normal

# Operators, redirections and escapes
set -g fish_color_operator normal
set -g fish_color_redirection normal
set -g fish_color_escape normal
set -g fish_color_end normal

# Comments and autosuggestions
set -g fish_color_comment 7a7a7a
set -g fish_color_autosuggestion 5f5f5f

# Errors
set -g fish_color_error ff5f5f

# Paths
set -g fish_color_cwd normal
set -g fish_color_cwd_root ff5f5f
set -g fish_color_valid_path --underline

# Selection and search matches
set -g fish_color_search_match --background=3a3a3a --bold
set -g fish_color_selection --background=3a3a3a --bold

# Completion pager
set -g fish_pager_color_completion normal
set -g fish_pager_color_description 7a7a7a
set -g fish_pager_color_prefix normal --bold --underline
set -g fish_pager_color_progress normal --bold --background=3a3a3a
set -g fish_pager_color_selected_background --background=3a3a3a
