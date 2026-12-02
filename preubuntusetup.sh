#!/usr/bin/env bash
set -euo pipefail

# Determine whether to use sudo (supports running as root or a sudo-enabled user)
if [ "$(id -u)" -eq 0 ]; then
  SUDO=""
elif command -v sudo >/dev/null 2>&1; then
  SUDO="sudo"
else
  echo "Error: This script requires root privileges or sudo." >&2
  exit 1
fi

echo "==> Updating apt and installing prerequisites (zsh, git, curl, tmux)..."
$SUDO apt-get update -y
$SUDO env DEBIAN_FRONTEND=noninteractive apt-get install -y zsh git curl tmux

# Ensure config and zsh cache directories exist
mkdir -p "$HOME/.config" "$HOME/.cache/zsh"

# 1. Install Oh My Zsh into ~/.config/.oh-my-zsh (non-interactive)
OMZ_DIR="$HOME/.config/.oh-my-zsh"
if [ -d "$OMZ_DIR" ]; then
  echo "==> Oh My Zsh already installed at $OMZ_DIR, skipping..."
else
  echo "==> Installing Oh My Zsh to $OMZ_DIR..."
  ZSH="$OMZ_DIR" RUNZSH=no CHSH=no KEEP_ZSHRC=yes \
    sh -c "$(curl -fsSL https://raw.githubusercontent.com/ohmyzsh/ohmyzsh/master/tools/install.sh)" "" --unattended
fi

# 2. Install zsh-syntax-highlighting into ~/.config/zshhighlighting
ZSH_HL_DIR="$HOME/.config/zshhighlighting"
if [ -d "$ZSH_HL_DIR/.git" ]; then
  echo "==> zsh-syntax-highlighting already installed at $ZSH_HL_DIR, updating..."
  git -C "$ZSH_HL_DIR" pull --ff-only
else
  echo "==> Installing zsh-syntax-highlighting to $ZSH_HL_DIR..."
  git clone https://github.com/zsh-users/zsh-syntax-highlighting.git "$ZSH_HL_DIR"
fi

# 3. Backup existing ~/.zshrc if present and write custom ~/.zshrc
if [ -f "$HOME/.zshrc" ]; then
  BACKUP_PATH="$HOME/.zshrc.bak.$(date +%Y%m%d%H%M%S)"
  cp "$HOME/.zshrc" "$BACKUP_PATH"
  echo "==> Backed up existing ~/.zshrc to $BACKUP_PATH"
fi

echo "==> Writing custom ~/.zshrc..."
cat <<'EOF' > "$HOME/.zshrc"
# If you come from bash you might have to change your $PATH.
export PATH="$HOME/bin:$HOME/.local/bin:/usr/local/bin:$PATH"

# Path to your oh-my-zsh installation.
export ZSH="$HOME/.config/.oh-my-zsh"

ZSH_THEME="robbyrussell"

# Uncomment the following line to disable bi-weekly auto-update checks.
DISABLE_AUTO_UPDATE="true"

# Uncomment the following line to automatically update without prompting.
# DISABLE_UPDATE_PROMPT="true"

# Uncomment the following line to change how often to auto-update (in days).
export UPDATE_ZSH_DAYS=13

plugins=(git)

source "$ZSH/oh-my-zsh.sh"

# History in cache directory:
HISTSIZE=10000
SAVEHIST=10000
HISTFILE="$HOME/.cache/zsh/history"

# Basic auto/tab complete:
autoload -U compinit
zstyle ':completion:*' menu select
zmodload zsh/complist
compinit
_comp_options+=(globdots)		# Include hidden files.

# vi mode
bindkey -v
export KEYTIMEOUT=1

# Use vim keys in tab complete menu:
bindkey -M menuselect 'h' vi-backward-char
bindkey -M menuselect 'k' vi-up-line-or-history
bindkey -M menuselect 'l' vi-forward-char
bindkey -M menuselect 'j' vi-down-line-or-history
bindkey -v '^?' backward-delete-char

# Change cursor shape for different vi modes.
function zle-keymap-select {
  if [[ ${KEYMAP} == vicmd ]] ||
     [[ $1 = 'block' ]]; then
    echo -ne '\e[1 q'
  elif [[ ${KEYMAP} == main ]] ||
       [[ ${KEYMAP} == viins ]] ||
       [[ ${KEYMAP} = '' ]] ||
       [[ $1 = 'beam' ]]; then
    echo -ne '\e[5 q'
  fi
}
zle -N zle-keymap-select
zle-line-init() {
    zle -K viins # initiate `vi insert` as keymap (can be removed if `bindkey -V` has been set elsewhere)
    echo -ne "\e[5 q"
}
zle -N zle-line-init
echo -ne '\e[5 q' # Use beam shape cursor on startup.
preexec() { echo -ne '\e[5 q' ;} # Use beam shape cursor for each new prompt.

# Use lf to switch directories and bind it to ctrl-o
lfcd () {
    tmp="$(mktemp)"
    lf -last-dir-path="$tmp" "$@"
    if [ -f "$tmp" ]; then
        dir="$(cat "$tmp")"
        rm -f "$tmp"
        [ -d "$dir" ] && [ "$dir" != "$(pwd)" ] && cd "$dir"
    fi
}
bindkey -s '^o' 'lfcd\n'

# Edit line in vim with ctrl-e:
autoload edit-command-line; zle -N edit-command-line
bindkey '^e' edit-command-line

source "$HOME/.config/zshhighlighting/zsh-syntax-highlighting.zsh"

bindkey '\e[A' history-beginning-search-backward
bindkey '\e[B' history-beginning-search-forward
EOF

# 4. Set zsh as the default shell
ZSH_BIN="$(command -v zsh)"
if [ "${SHELL:-}" != "$ZSH_BIN" ]; then
  echo "==> Setting default shell to $ZSH_BIN..."
  if [ "$(id -u)" -eq 0 ]; then
    chsh -s "$ZSH_BIN" || true
  else
    $SUDO chsh -s "$ZSH_BIN" "${USER:-$(whoami)}" || chsh -s "$ZSH_BIN" || true
  fi
fi

echo "==> Ubuntu setup complete! Run 'exec zsh' or reconnect to start using zsh."
