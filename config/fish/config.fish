# Kitty Neon fish config
# CachyOS ships extra defaults (aliases, fastfetch greeting …) – use them when available
test -f /usr/share/cachyos-fish-config/cachyos-config.fish; and source /usr/share/cachyos-fish-config/cachyos-config.fish

if status is-interactive
    starship init fish | source
    zoxide init fish | source

    # fzf: fd for file search, bat preview; colors come from kittyneon (conf.d/kittyneon.fish)
    set -gx FZF_DEFAULT_COMMAND "fd --type f --hidden --exclude .git"
    set -gx FZF_CTRL_T_COMMAND "$FZF_DEFAULT_COMMAND"
    set -gx FZF_ALT_C_COMMAND "fd --type d --hidden --exclude .git"
    set -gx FZF_CTRL_T_OPTS "--preview 'bat --color=always --style=numbers --line-range=:200 {}'"
    fzf --fish | source

    set -gx BAT_THEME ansi   # bat follows the terminal (kittyneon) colors
    alias cat 'bat --paging=never --style=plain'
    # syntax highlighting / autosuggestion colors are universal variables set by kittyneon
end
