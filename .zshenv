#!/bin/zsh
#
# .zshenv - Zsh environment file, loaded always.
#

# NOTE: .zshenv needs to live at ~/.zshenv, not in $ZDOTDIR!

# Set ZDOTDIR if you want to re-home Zsh.
export XDG_CONFIG_HOME=${XDG_CONFIG_HOME:-$HOME/.config}
export XDG_DATA_HOME=${XDG_DATA_HOME:-$HOME/.local/share}
export XDG_CACHE_HOME=${XDG_CACHE_HOME:-$HOME/.cache}
export ZDOTDIR=${ZDOTDIR:-$XDG_CONFIG_HOME/zsh}

# git-bundle-create.zsh の出力先。iCloud Drive 配下に置き、別の Mac へ
# 同期する(出力先が無ければスクリプトが作成する)。
export BUNDLE_DIR=${BUNDLE_DIR:-"$HOME/Library/Mobile Documents/com~apple~CloudDocs/bundles"}

# proj-archive の記録(clone 元・無視ファイルのアーカイブ)の保存先。
# iCloud Drive 配下に置き、別の Mac へ同期する。値は proj-archive の既定と同じ。
export ARCHIVE_DIR=${ARCHIVE_DIR:-"$HOME/Library/Mobile Documents/com~apple~CloudDocs/proj-archive"}

# brew bundle dump で Brewfile を作り直すとき、uv のツールを書き出さない。
# aider は bootstrap.zsh が Python の版を指定して入れるため、Brewfile に
# 行があると、新しい Mac で brew bundle が失敗する。
# ほかの uv のツールも書き出されないので、必要な分は手で追記する。
export HOMEBREW_BUNDLE_DUMP_NO_UV=1

# $ZDOTDIR/.zshenv is never picked up by zsh's own startup sequence
# (ZDOTDIR isn't known until this file has already been chosen), so
# chain into it explicitly now that ZDOTDIR is set.
[[ -f "$ZDOTDIR/.zshenv" ]] && source "$ZDOTDIR/.zshenv"

export DARWIN_USER=$(whoami)
export DARWIN_HOST=$(hostname -s)

[ -f "$HOME/.${USER}_rc" ] && source "$HOME/.${USER}_rc"

# Ensure path arrays do not contain duplicates.
typeset -gU path fpath

# Set the list of directories that zsh searches for commands.
path=(
  $HOME/{,s}bin(N)
  $HOME/.local/{,s}bin(N)
  /opt/{homebrew,local}/{,s}bin(N)
  /usr/local/{,s}bin(N)
  $path
)
