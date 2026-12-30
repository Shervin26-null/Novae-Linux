# ==========================================
#              NOVAE SHELL
#       Original custom Fish environment
# ==========================================

set -g fish_greeting

set -gx EDITOR nano
set -gx VISUAL nano
set -gx TERMINAL kitty

# Novae terminal colors
set -U fish_color_normal E6E6F0
set -U fish_color_command 8BE9FD
set -U fish_color_keyword BD93F9
set -U fish_color_quote F1FA8C
set -U fish_color_error FF5555
set -U fish_color_param E6E6F0
set -U fish_color_comment 6272A4
set -U fish_color_autosuggestion 6272A4
set -U fish_color_selection --background=44475A
set -U fish_color_search_match --background=44475A

# Novae aliases
alias ls='ls --color=auto'
alias ll='ls -lah'
alias la='ls -A'
alias c='clear'
alias ..='cd ..'
alias ...='cd ../..'
alias update='sudo pacman -Syu'
alias install='sudo pacman -S'
alias remove='sudo pacman -Rns'
alias search='pacman -Ss'
alias cleanup='sudo pacman -Sc'

# Git shortcuts
alias gs='git status'
alias ga='git add'
alias gc='git commit'
alias gp='git push'

# Create directory and enter it
function mkcd
    mkdir -p $argv[1]
    and cd $argv[1]
end

# Extract archives
function extract
    if test -f $argv[1]
        switch $argv[1]
            case '*.tar.gz' '*.tgz'
                tar -xzf $argv[1]
            case '*.tar.xz'
                tar -xJf $argv[1]
            case '*.tar.bz2'
                tar -xjf $argv[1]
            case '*.tar'
                tar -xf $argv[1]
            case '*.zip'
                unzip $argv[1]
            case '*'
                echo "Unsupported archive"
        end
    else
        echo "File not found"
    end
end

# Novae prompt
function fish_prompt
    set_color brmagenta
    printf '✦ '

    set_color brcyan
    printf '%s' (whoami)

    set_color normal
    printf '@'

    set_color brblue
    printf '%s' (prompt_hostname)

    set_color normal
    printf ' '

    set_color brwhite --bold
    printf '%s' (prompt_pwd)

    set_color normal

    if git rev-parse --is-inside-work-tree >/dev/null 2>&1
        set_color bryellow
        printf '  git:%s' (git branch --show-current)
        set_color normal
    end

    printf '\n'

    set_color brmagenta
    printf '❯ '
    set_color normal
end

# Novae startup identity
if status is-interactive
    if type -q fastfetch
        fastfetch
    end
end
