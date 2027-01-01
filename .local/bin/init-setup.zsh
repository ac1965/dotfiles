#!/usr/bin/env zsh

set -o errexit
set -o nounset
set -o pipefail

# Rosetta の下では Homebrew のインストーラーが Intel 版を入れるため、
# arm64 で実行し直す。
if [[ "$(sysctl -n sysctl.proc_translated 2>/dev/null)" == 1 ]]; then
    exec arch -arm64 /bin/zsh "${0:A}" "$@"
fi

# ハードウェアに合う Homebrew の場所(hw.optional.arm64 は Intel にはない)。
if [[ "$(sysctl -n hw.optional.arm64 2>/dev/null)" == 1 ]]; then
    readonly BREW_BIN="/opt/homebrew/bin/brew"
else
    readonly BREW_BIN="/usr/local/bin/brew"
fi

# Homebrew の PATH をこのシェルに反映する。
# インストーラーは実行中のシェルの PATH を変えないため、自分で読み込む。
function load_brew_env() {
    if [[ -x "$BREW_BIN" ]]; then
        eval "$("$BREW_BIN" shellenv)"
    fi
}

# Homebrew のインストール
function install_homebrew() {
    load_brew_env
    # PATH にもう一方のアーキテクチャの brew があっても、入っているとみなさない。
    if [[ ! -x "$BREW_BIN" ]]; then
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

# iterm2-colors の配色を、iTerm2 の Color Presets に登録する。
# 登録するだけで、プロファイルの配色は変えない(選び方は README.md を参照)。
# 同じ名前の登録があれば、リポジトリのファイルの内容に置き換える。
function import_iterm2_colors() {
    # リポジトリの外(~/.local/bin など)から実行した場合は、ファイルがないので飛ばす。
    local colors_dir="${SCRIPT_DIR:h:h}/iterm2-colors"
    local domain="com.googlecode.iterm2"
    local -a files
    files=("${colors_dir}"/*.itermcolors(N))
    if (( ${#files} == 0 )); then
        echo "⚠️ 配色ファイルがないため、読み込みを飛ばします: ${colors_dir}"
        return 0
    fi

    local file
    for file in "${files[@]}"; do
        if plutil -lint -s "$file" &&
           defaults write "$domain" "Custom Color Presets" -dict-add "${file:t:r}" "$(<"$file")"; then
            echo "🎨 配色を登録しました: ${file:t:r}"
        else
            echo "⚠️ 配色を登録できませんでした: ${file}" >&2
        fi
    done
    echo "ℹ️ iTerm2 を起動中の場合は、再起動すると Color Presets に表示されます"
}

# 実行
SCRIPT_DIR="${0:A:h}"
install_homebrew
install_cask_app "iterm2" "iTerm.app"
import_iterm2_colors
install_cask_app "claude" "Claude.app"
