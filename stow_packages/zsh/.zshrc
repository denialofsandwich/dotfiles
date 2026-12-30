# Initialize homebrew if it's installed
export HOMEBREW_CASK_OPTS="--appdir=~/Applications"
[[ -f "/opt/homebrew/bin/brew" ]] && eval "$(/opt/homebrew/bin/brew shellenv)"
[[ -f "/home/linuxbrew/.linuxbrew/bin/brew" ]] && eval "$(/home/linuxbrew/.linuxbrew/bin/brew shellenv bash)"


# Set the directory to store zinit and plugins
ZINIT_HOME="${XDG_DATA_HOME:-${HOME}/.local/share}/zinit/zinit.git"

# Download Zinit, if it's not there yet
if [ ! -d "$ZINIT_HOME" ]; then
   mkdir -p "$(dirname $ZINIT_HOME)"
   git clone https://github.com/zdharma-continuum/zinit.git "$ZINIT_HOME"
fi

source "${ZINIT_HOME}/zinit.zsh"

fpath+=~/.zfunc
autoload -Uz compinit
# Only run the full (slow) compaudit + dump rebuild once a day; otherwise
# trust the existing dump and skip straight to loading it.
zcompdump="${ZDOTDIR:-$HOME}/.zcompdump"
if () {
  setopt local_options extendedglob
  [[ -n "$zcompdump"(#qN.mh+24) || ! -s "$zcompdump" ]]
}; then
  compinit
else
  compinit -C
fi

zinit light zsh-users/zsh-completions
zinit light zsh-users/zsh-autosuggestions
zinit light Aloxaf/fzf-tab

zinit ice wait lucid
zinit for OMZP::sudo OMZP::command-not-found

zinit ice wait lucid atload"zicdreplay"
zinit snippet OMZP::gcloud

source ~/.zsh_syntax_highlighting.zsh
zinit ice wait'0b' lucid atinit'zpcompinit'
zinit light zsh-users/zsh-syntax-highlighting

zinit cdreplay -q

export PATH="$PATH:$HOME/.local/bin"
# Installed from coreutils on macos and the export allows using it without prefix
command -v gcat &> /dev/null && export PATH="/opt/homebrew/opt/coreutils/libexec/gnubin:$PATH"

# FZF
[[ -d ~/.local/fzf/bin ]] && PATH="$HOME/.local/fzf/bin:$PATH"
export FZF_DEFAULT_OPTS='--height 40% --layout reverse --border top'
command -v fzf &> /dev/null && eval "$(fzf --zsh)"

# zoxide
# NOTICE: The sed part is a hack to make zoxide work with zsh group-names.
command -v zoxide &> /dev/null && eval "$(zoxide init --cmd cd zsh | sed 's/_files/_cd/g')"

# java openjdk
[[ -d "/opt/homebrew/opt/openjdk@11/bin" ]] && export PATH="/opt/homebrew/opt/openjdk@11/bin:$PATH"

# pnpm
command -v pnpm >/dev/null || export PATH="$PATH:$HOME/.local/share/pnpm"

# Aliases
alias ls='ls --color=auto'
alias ll='lsd -l'
alias la='lsd -la'
alias lt='lsd --tree -la'

# A fancy df replacement
alias odf='/bin/df'
command -v dysk >/dev/null && alias df='dysk'

alias ocat='/bin/cat'
if command -v bat &> /dev/null; then
  alias cat='bat -pp'
elif command -v batcat &> /dev/null; then
  alias cat='batcat -pp'
  alias bat='batcat'
fi

alias cl="cd $@ ; ls -lh"
alias ipy='ipython'
[[ -n "$KITTY_SSH" ]] && alias nv='kitten edit-in-kitty'
command -v nvim >/dev/null && alias nv='nvim'
alias lg='lazygit'
alias d='devc'

delhist() {
  local entries=$(fc -ln 1 | fzf -m --query="$1")
  if [ -n "$entries" ]; then
    echo "$entries" | sed 's/^[[:space:]]*//' > /tmp/to_delete
    grep -vxFf /tmp/to_delete "$HISTFILE" > "${HISTFILE}.tmp"
    mv "${HISTFILE}.tmp" "$HISTFILE"
    fc -R "$HISTFILE"
    local count=$(echo "$entries" | wc -l)
    echo "$count entry(ies) removed from history."
    rm /tmp/to_delete
  fi
}

# Kittys TERM string is not widely available by default this is leading
# to problems on other machines, this alias injects the required infos
if [[ "$TERM" == "xterm-kitty" ]]; then
  alias ossh='TERM=xterm-color ssh'
  alias ssh='kitten ssh'
fi

if command -v yazi &> /dev/null; then
  function y() {
    local tmp="$(mktemp -t "yazi-cwd.XXXXXX")" cwd
    command yazi "$@" --cwd-file="$tmp"
    IFS= read -r -d '' cwd < "$tmp"
    [ "$cwd" != "$PWD" ] && [ -d "$cwd" ] && builtin cd -- "$cwd"
    rm -f -- "$tmp"
  }
fi

# Browse a remote dir in the local yazi via sshfs, like `kitten edit-in-kitty`
# Keep in sync with the bash version in .bashrc
if [[ -n "$KITTY_SSH" ]]; then
  function y() {
    local target saved line
    target="$(realpath -- "${1:-.}")" || return 1
    # Picked up by the local kitty watcher yazi_in_kitty.py, then unset again
    printf '\e]1337;SetUserVar=yazi_in_kitty=%s\a\e]1337;SetUserVar=yazi_in_kitty\a' \
      "$(printf %s "$target" | base64 | tr -d '\n')"

    # While yazi runs, kitty types status lines into this terminal:
    #   p <base64 dir>  yazi changed dir: report it, so new kitty windows open there
    #   c <base64 dir>  yazi quit with this dir: cd into it
    #   x               done
    saved="$(stty -g)"
    {
      stty -echo
      while IFS= read -r line; do
        case "$line" in
        "p "*) printf '\e]7;kitty-shell-cwd://%s%s\a' "$HOST" "$(printf %s "${line#p }" | base64 -d)" ;;
        "c "*) builtin cd -- "$(printf %s "${line#c }" | base64 -d)" ;;
        x) break ;;
        esac
      done
    } always {
      # Also runs on Ctrl+C
      stty "$saved"
      printf '\e]7;kitty-shell-cwd://%s%s\a' "$HOST" "$PWD"
    }
  }
fi

# Start or load SSH Agent if not done already
SSH_ENV="$HOME/.ssh/ssh-agent.env"
function start_agent {
  mkdir -p "$(dirname "$SSH_ENV")"
  ssh-agent -s >"${SSH_ENV}"
  chmod 600 "${SSH_ENV}"
  . "${SSH_ENV}"
}

if [ -n "${SSH_AUTH_SOCK-}" ] && [ -S "${SSH_AUTH_SOCK}" ]; then
  :
elif [ -f "${SSH_ENV}" ]; then
  . "${SSH_ENV}" >/dev/null
  if [ ! -S "${SSH_AUTH_SOCK}" ]; then
    start_agent
  fi
else
  start_agent
fi

# Optional scripts: the ones of the env_scripts stow package and host specific ones
if [[ -d ~/.env_scripts ]]; then
  for script in ~/.env_scripts/*.sh; do
    source $script
  done
fi

# Enable kitty-scrollback.nvim command line edit feature
# Press <C-e> to trigger
autoload -Uz edit-command-line
zle -N edit-command-line

function kitty_scrollback_edit_command_line() {
  local VISUAL="$HOME/.local/share/nvim/lazy/kitty-scrollback.nvim/scripts/edit_command_line.sh"
  zle edit-command-line
  zle kill-whole-line
}
zle -N kitty_scrollback_edit_command_line

export VISUAL=nvim
export EDITOR="$VISUAL"
CASE_SENSITIVE="true"

# History
HISTSIZE=5000
HISTFILE="${OVERRIDE_HISTDIR:-$HOME}/.zsh_history"
SAVEHIST=$HISTSIZE
HISTDUP=erase
setopt appendhistory
setopt sharehistory
setopt hist_ignore_space
setopt hist_ignore_all_dups
setopt hist_save_no_dups
setopt hist_ignore_dups
setopt hist_find_no_dups
setopt interactivecomments

zstyle ':completion:*:git-checkout:*' sort false
zstyle ':completion:*:descriptions' format '[%d]'
zstyle ':completion:*' list-colors ${(s.:.)LS_COLORS}
zstyle ':completion:*' menu no
zstyle ':fzf-tab:*' fzf-flags --bind "tab:down,btab:up"
zstyle ':fzf-tab:*' switch-group '<' '>'
zstyle ':fzf-tab:complete:cd:*' fzf-preview 'ls --color $realpath'
zstyle ':fzf-tab:complete:__zoxide_z:*' fzf-preview 'ls --color $realpath'

# key bindings
bindkey "\e[H" beginning-of-line
bindkey "\e[F" end-of-line
bindkey "\e[3~" delete-char
bindkey "^H" backward-delete-word
bindkey "^[[1;5C" forward-word
bindkey "^[[1;5D" backward-word
bindkey "\e[1;5C" forward-word
bindkey "\e[1;5D" backward-word
bindkey "\e[1;3C" forward-word
bindkey "\e[1;3D" backward-word
bindkey "\e\x7f" backward-delete-word
bindkey "^[^?" backward-delete-word
bindkey '^e' kitty_scrollback_edit_command_line

# Ignore stray modifier sequence sent by remapped keyboard
_noop() { :; }
zle -N _noop
bindkey "\e[57381;9u" _noop
bindkey "^[[57381;9u" _noop

# Show fastfetch once per tab start in kitty
if [[ "$TERM" == "xterm-kitty" && -n "$KITTY_WINDOW_ID" && "$SHLVL" -eq 1 ]] \
  && command -v fastfetch &> /dev/null && command -v jq &> /dev/null; then
  windows_in_tab="$(kitty @ ls --match-tab "window_id:$KITTY_WINDOW_ID" 2>/dev/null \
    | jq -r '.[0].tabs[0].windows | length' 2>/dev/null)"
  [[ "$windows_in_tab" == "1" ]] && fastfetch
  unset windows_in_tab
fi

# Fancy prompt
if [[ ! -z "$KITTY_SSH" ]]; then
  export OMP_CONFIG_PATH=~/.kitty_dotfiles/.omp-main.yml
else
  export OMP_CONFIG_PATH=~/.omp-main.yml
fi

test -v SSH_CONNECTION && export OMP_SHOW_SESSION=1
eval "$(oh-my-posh init zsh --config "$OMP_CONFIG_PATH")"
