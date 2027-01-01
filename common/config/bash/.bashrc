#
# ~/.bashrc — repo-owned login shell configuration (D-13, D-241).
#
# Deployed from the repo via GNU stow (stow package `bash`, D-13). Do not edit
# ~/.bashrc by hand; edit common/config/bash/.bashrc and re-run
# common/scripts/hyprland.sh.
#

# If not running interactively, don't do anything
[[ $- != *i* ]] && return

alias ls='ls --color=auto'
alias grep='grep --color=auto'
PS1='[\u@\h \W]\$ '

# Starship prompt (D-241): config in ~/.config/starship.toml (stow package
# `starship`). Skip the Linux console where the Nerd Font glyphs do not render.
if [[ "${TERM}" != "linux" ]] && command -v starship >/dev/null 2>&1; then
    eval "$(starship init bash)"
fi
export PATH="$HOME/.local/bin:$PATH"
