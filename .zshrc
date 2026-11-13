# Exit if not running interactively
[[ $- != *i* ]] && return

# History settings
setopt appendhistory inc_append_history hist_ignore_dups hist_ignore_space autocd
HISTSIZE=10000000
SAVEHIST=10000000
HISTFILE=~/.cache/history

# Prompt and Git branch info
autoload -U colors vcs_info
colors
precmd() { vcs_info }
zstyle ':vcs_info:git:*' formats ' g:(%b)'
setopt prompt_subst
PS1='%B%{$fg[blue]%}%1d%{$fg[yellow]%}${vcs_info_msg_0_}%{$reset_color%}~> %b'

# Custom functions & completion
fpath+=(${XDG_CONFIG_HOME:-~}/shell/comp)

# Completion
autoload -U compinit
zmodload zsh/complist
compinit
zstyle ':completion:*' menu select
_comp_options+=(globdots)

# Vi mode + cursor shape
bindkey -v

export KEYTIMEOUT=1

bindkey -M menuselect 'h' vi-backward-char
bindkey -M menuselect 'j' vi-down-line-or-history
bindkey -M menuselect 'k' vi-up-line-or-history
bindkey -M menuselect 'l' vi-forward-char
bindkey -M menuselect '^?' backward-delete-char

bindkey -M viins '^?' backward-delete-char
bindkey -M viins '^H' backward-delete-char      
bindkey -M viins '^W' backward-kill-word        
bindkey -M viins '^U' backward-kill-line        

function zle-keymap-select {
    case $KEYMAP in
        vicmd) echo -ne '\e[1 q';;
        viins|main) echo -ne '\e[5 q';;
    esac
}
function zle-line-init {
    zle -K viins
    echo -ne '\e[5 q'
}
zle -N zle-keymap-select
zle -N zle-line-init
preexec() { echo -ne '\e[5 q' }
echo -ne '\e[5 q'

# Ctrl+E to open command in Vim
autoload edit-command-line
zle -N edit-command-line
bindkey '^E' edit-command-line

# Aliases
alias ls='ls --color=auto' \
  grep='grep --color=auto' \
  pacc='[[ -n $(pacman -Qtdq) ]] && sudo pacman -R $(pacman -Qtdq) || echo "clean"' \
  vim='nvim' \
  vimdiff='nvim -d' \
  oil='nvim -c Oil' \
  neogit='nvim -c Neogit' \
  dbui='nvim -c DBUI'

# completion and activation
command -v fzf &> /dev/null && source /usr/share/fzf/completion.zsh && source /usr/share/fzf/key-bindings.zsh || echo "fzf not found"
command -v pyenv &> /dev/null && eval "$(pyenv init -)" || echo "pyenv not found"
[[ -f /usr/share/nvm/init-nvm.sh ]] && source /usr/share/nvm/init-nvm.sh || echo "nvm not found"
