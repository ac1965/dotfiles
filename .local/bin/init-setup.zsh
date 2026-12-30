#!/usr/bin/env zsh

set -o errexit
set -o nounset
set -o pipefail

# コマンド存在チェック関数
function is_installed() {
    command -v "$1" &>/dev/null
}

# Homebrew の PATH をこのシェルに反映する(Apple Silicon / Intel)。
# インストーラーは実行中のシェルの PATH を変えないため、自分で読み込む。
function load_brew_env() {
    local brew_bin
    for brew_bin in /opt/homebrew/bin/brew /usr/local/bin/brew; do
        if [[ -x "$brew_bin" ]]; then
            eval "$("$brew_bin" shellenv)"
            return 0
        fi
    done
}

# Homebrew のインストール
function install_homebrew() {
    load_brew_env
    if ! is_installed brew; then
        echo "🧰 Command Line Tools をインストールします..."
        xcode-select --install || echo "すでにインストール済みかもしれません"

        echo "🍺 Homebrew をインストールします..."
        # 引数に直接 $(curl ...) を書くと取得の失敗が無視されるため、いったん変数に受ける。
        local installer
        if ! installer="$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"; then
            echo "❌ Homebrew のインストーラーを取得できませんでした" >&2
            return 1
        fi
        /bin/bash -c "$installer"
        load_brew_env
        echo "✅ Homebrew のインストール完了"
    else
        echo "✅ Homebrew はすでにインストール済みです"
    fi
}

# アプリケーションのインストール（--cask）
function install_cask_app() {
    local app_name="$1"
    local app_path="/Applications/${2}"

    if [[ ! -d "$app_path" ]]; then
        echo "📦 ${app_name} をインストールします..."
        brew install --cask "$app_name"
        echo "✅ ${app_name} のインストール完了"
    else
        echo "✅ ${app_name} はすでにインストール済みです"
    fi
}

# 実行
install_homebrew
install_cask_app "iterm2" "iTerm.app"
