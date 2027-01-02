#!/usr/bin/env zsh
# bootstrap.zsh — macOS クリーンインストール/リカバリ直後の一括セットアップ
#
# このリポジトリ内の既存スクリプトを決まった順序で呼び出す入口。
# 各ステップの主な処理は以下に委譲する:
#   1) Xcode Command Line Tools / Homebrew / iTerm2 / Claude Desktop  ... .local/bin/init-setup.zsh
#   2) Brewfile のうち優先するもののインストール      ... brew bundle
#      (Brewfile.later の項目と mas の項目は飛ばし、7 で入れる)
#   3) 公開 dotfiles の配置                           ... dotfiles.zsh deploy
#   4) private アーカイブの復号・配置(あれば)         ... private/dotfiles.zsh deploy
#   5) macOS システム環境設定(defaults)の復元(あれば) ... .local/bin/defaults.zsh restore-all
#   6) Emacs のビルド                                 ... .local/bin/build-emacs-macos.sh
#   7) 後回しにした項目のインストール                  ... brew bundle
#      (このスクリプトで、aider-chat を Python 3.12 を指定して入れ、
#       仮想マシンでは mas の項目を飛ばす)
#
# 7 は --skip-later で飛ばし、後から --later-only で 7 だけを実行できる。
# --skip-brew は、1、2、7 を飛ばす。
#
# 各ステップは元々冪等なので、失敗した/不要なステップだけ --skip-* で
# 飛ばして途中から再実行してよい。private アーカイブ(private.tar.xz.enc)
# は git 管理外かつリポジトリのディレクトリツリーにも置かない方針のため、
# iCloud Drive / NAS 等からリポジトリの「親ディレクトリ」(dotfiles/ の
# 隣)に配置してから実行すること(README.md「プライベートファイルの管理」
# 参照)。4)・5) は既定でスキップされ、--with-private を付けたときだけ
# 実行する(その場合も未配置なら自動的にスキップする)。
#
# private アーカイブの復号パスフレーズは macOS Keychain 管理(README.md
# 「プライベートファイルの管理」参照)のため、クリーンインストール後の
# Keychain には存在しない。アーカイブは配置したがパスフレーズが未登録の
# 場合も 4)・5) は中断せず自動的にスキップするので、`zsh .local/bin/
# keychain_store.sh private-archive` で登録してから --with-private 付きで
# 再実行すること。
#
# ステップ2、5、7は、失敗しても後続のステップを続ける。失敗があった場合は、
# 最後に警告を表示して終了コード 1 で終わる。
#
# Apple Silicon と Intel のどちらでも動く。Homebrew はハードウェアに合う
# 場所(Apple Silicon は /opt/homebrew、Intel は /usr/local)のものを使う。
# Apple Silicon で Rosetta のターミナルから実行した場合は、arm64 で実行し直す。
# Intel の Homebrew の入れ方は init-setup.zsh を参照(公式の案内にない方法)。
set -euo pipefail

# Rosetta の下では uname -m が x86_64 になり、Intel 版の Homebrew と Emacs が
# 入ってしまう。子プロセスも arm64 になるように、自分自身を起動し直す。
if [[ "$(sysctl -n sysctl.proc_translated 2>/dev/null)" == 1 ]]; then
  exec arch -arm64 /bin/zsh "${0:A}" "$@"
fi

# カレントディレクトリではなく、このスクリプトの場所を基準にする。
readonly REPO_ROOT="${0:A:h}"
# hw.optional.arm64 は Apple Silicon では 1、Intel では項目そのものがない。
if [[ "$(sysctl -n hw.optional.arm64 2>/dev/null)" == 1 ]]; then
  readonly MAC_ARCH="Apple Silicon" BREW_PREFIX="/opt/homebrew"
else
  readonly MAC_ARCH="Intel" BREW_PREFIX="/usr/local"
fi
readonly USAGE="usage: ${0:t} [-n|--dry-run] [--skip-brew] [--skip-dotfiles] [--with-private] [--skip-defaults] [--skip-emacs] [--skip-later] [--later-only] [-h|--help]"

# private アーカイブ(4)・defaults 復元(5)は既定でスキップし、--with-private で有効化する。
integer DRYRUN=0 SKIP_BREW=0 SKIP_DOTFILES=0 SKIP_PRIVATE=1 SKIP_DEFAULTS=0 SKIP_EMACS=0 SKIP_LATER=0 LATER_ONLY=0
for arg in "$@"; do
  case $arg in
    -n|--dry-run)     DRYRUN=1 ;;
    --skip-brew)      SKIP_BREW=1 ;;
    --skip-dotfiles)  SKIP_DOTFILES=1 ;;
    --with-private)   SKIP_PRIVATE=0 ;;
    --skip-private)   SKIP_PRIVATE=1 ;;  # 既定と同じ(後方互換)
    --skip-defaults)  SKIP_DEFAULTS=1 ;;
    --skip-emacs)     SKIP_EMACS=1 ;;
    --skip-later)     SKIP_LATER=1 ;;
    --later-only)     LATER_ONLY=1 ;;
    -h|--help)        print -- "$USAGE"; exit 0 ;;
    *) print -u2 -- "unknown option: $arg"; print -u2 -- "$USAGE"; exit 1 ;;
  esac
done
if (( LATER_ONLY )); then
  if (( SKIP_LATER || SKIP_BREW )); then
    print -u2 -- "--later-only は、--skip-later や --skip-brew と一緒に指定できません"
    exit 1
  fi
  SKIP_DOTFILES=1 SKIP_PRIVATE=1 SKIP_DEFAULTS=1 SKIP_EMACS=1
fi
(( SKIP_BREW )) && SKIP_LATER=1
readonly -i DRYRUN SKIP_BREW SKIP_DOTFILES SKIP_PRIVATE SKIP_DEFAULTS SKIP_EMACS SKIP_LATER LATER_ONLY
(( DRYRUN )) && print -- "-- DRY RUN: 副作用のあるコマンドは実行せず表示のみ --"
print -- "アーキテクチャ: ${MAC_ARCH} (Homebrew: ${BREW_PREFIX})"

if (( ! DRYRUN )); then
  # 長い処理の途中でスリープしないようにする(-i は無操作、-s は電源接続中の
  # スリープを防ぐ)。-w により、このスクリプトが終わると caffeinate も終わる。
  # 呼び出し元がすでに起動していれば(CAFFEINATE_PID)、二重に起動しない。
  if [[ -z "${CAFFEINATE_PID:-}" ]] || ! kill -0 "$CAFFEINATE_PID" 2>/dev/null; then
    caffeinate -is -w $$ &
    export CAFFEINATE_PID=$!
  fi
fi

log_step() { print -- "\n==> $1"; }

log_step "1/7 Xcode Command Line Tools / Homebrew / iTerm2 / Claude Desktop"
if (( LATER_ONLY )); then
  print -- "  skip (--later-only)"
elif (( SKIP_BREW )); then
  print -- "  skip (--skip-brew)"
elif (( DRYRUN )); then
  print -- "  (dry-run) zsh ${REPO_ROOT}/.local/bin/init-setup.zsh"
else
  zsh "${REPO_ROOT}/.local/bin/init-setup.zsh"
fi

# init-setup.zsh は別プロセスのため、そこで通した PATH はここに引き継がれない。
# 以降のステップで brew を使えるように読み込む。もう一方のアーキテクチャの
# Homebrew が残っていても(移行アシスタントなど)、そちらは使わない。
if [[ -x "${BREW_PREFIX}/bin/brew" ]]; then
  eval "$("${BREW_PREFIX}/bin/brew" shellenv)"
fi

# 仮想マシン(UTM など)では Apple ID で App Store を使えない
integer IS_VM=0
[[ "$(sysctl -n hw.model)" == VirtualMac* ]] && IS_VM=1
readonly -i IS_VM

# 指定した種類(brew、cask)の名前を Brewfile.later から取り出す
later_names() {
  sed -nE "s/^$1 \"([^\"]+)\".*/\1/p" "${REPO_ROOT}/Brewfile.later" | tr '\n' ' '
}
mas_ids() {
  sed -nE 's/^mas .*id: ([0-9]+).*/\1/p' "${REPO_ROOT}/Brewfile" | tr '\n' ' '
}

log_step "2/7 Brewfile のインストール(優先するもの)"
integer BREW_FAILED=0 LATER_FAILED=0
if (( LATER_ONLY )); then
  print -- "  skip (--later-only)"
elif (( SKIP_BREW )); then
  print -- "  skip (--skip-brew)"
elif (( DRYRUN )); then
  print -- "  (dry-run) brew bundle --file=${REPO_ROOT}/Brewfile"
  print -- "  (dry-run) 後回し(brew): $(later_names brew)"
  print -- "  (dry-run) 後回し(cask): $(later_names cask)"
  print -- "  (dry-run) 後回し: mas の全項目"
else
  # 一部のパッケージが失敗しても、dotfiles/private/emacs の後続ステップは
  # 価値があるので続行する。
  if ! HOMEBREW_BUNDLE_BREW_SKIP="$(later_names brew)" \
       HOMEBREW_BUNDLE_CASK_SKIP="$(later_names cask)" \
       HOMEBREW_BUNDLE_MAS_SKIP="$(mas_ids)" \
       brew bundle --file="${REPO_ROOT}/Brewfile"; then
    BREW_FAILED=1
    print -u2 -- "  ⚠️ brew bundle で一部失敗しました。後続ステップは続行します。"
  fi
fi

log_step "3/7 公開 dotfiles の配置"
if (( SKIP_DOTFILES )); then
  print -- "  skip (--skip-dotfiles)"
elif (( DRYRUN )); then
  zsh "${REPO_ROOT}/dotfiles.zsh" deploy -n
else
  zsh "${REPO_ROOT}/dotfiles.zsh" deploy
fi

log_step "4/7 private アーカイブの復号・配置"
# dotfiles リポジトリの「外」(親ディレクトリ)に置く前提。git 管理外なの
# はもちろん、リポジトリのディレクトリツリー自体にも実体を持ち込まない。
readonly ARCHIVE_DIR="${REPO_ROOT:h}"
readonly ARCHIVE="${ARCHIVE_DIR}/private.tar.xz.enc"
readonly PRIVATE_DIR="${ARCHIVE_DIR}/private"
integer PRIVATE_DEPLOYED=0
if (( SKIP_PRIVATE )); then
  print -- "  skip (既定。実行するには --with-private)"
elif [[ ! -f "$ARCHIVE" ]]; then
  print -- "  skip (${ARCHIVE} が見つかりません。iCloud Drive / NAS 等から配置してから再実行してください)"
elif (( DRYRUN )); then
  print -- "  (dry-run) decrypt ${ARCHIVE} | tar -xJ  (展開先: ${ARCHIVE_DIR})"
  print -- "  (dry-run) (cd ${PRIVATE_DIR} && zsh dotfiles.zsh deploy)"
  PRIVATE_DEPLOYED=1
elif ! ( cd -- "$ARCHIVE_DIR" && "${REPO_ROOT}/.local/bin/decrypt" "$ARCHIVE" | tar -xJ ); then
  # decrypt はパスフレーズ未登録・改ざん検知いずれの場合もここで失敗する。
  # クリーンインストール直後は Keychain が空なのが通常なので、bootstrap
  # 全体を中断せずスキップし、後で該当ステップだけ再実行できるようにする。
  print -u2 -- "  skip (復号に失敗しました。Keychain にパスフレーズが未登録の可能性があります。"
  print -u2 -- "        'zsh ${REPO_ROOT}/.local/bin/keychain_store.sh private-archive' で登録してから、"
  print -u2 -- "        ${0:t} --with-private --skip-brew --skip-dotfiles --skip-emacs で該当ステップのみ再実行してください)"
else
  # 古いアーカイブの private/dotfiles.zsh は $(pwd) を基準にするため、展開先
  # ディレクトリ自身に cd してから呼び出す。
  ( cd -- "$PRIVATE_DIR" && zsh dotfiles.zsh deploy )
  PRIVATE_DEPLOYED=1
fi
readonly -i PRIVATE_DEPLOYED

log_step "5/7 macOS システム環境設定(defaults)の復元"
integer DEFAULTS_FAILED=0
# 復元対象は private アーカイブに含まれる .local/state/mac-defaults-backup
# (ステップ4で $HOME に配置される)なので、ステップ4が実際にデータを
# 配置しなかった場合(未配置/スキップ/パスフレーズ未登録による復号失敗)
# はここも一緒にスキップする。
if (( SKIP_DEFAULTS )); then
  print -- "  skip (--skip-defaults)"
elif (( ! PRIVATE_DEPLOYED )); then
  print -- "  skip (private アーカイブが未配置/未復号のため対象データがありません)"
elif (( DRYRUN )); then
  print -- "  (dry-run) zsh ${REPO_ROOT}/.local/bin/defaults.zsh restore-all"
else
  # 一部のドメインは復元できないことがある。失敗しても Emacs のビルドは続ける。
  if ! zsh "${REPO_ROOT}/.local/bin/defaults.zsh" restore-all; then
    DEFAULTS_FAILED=1
    print -u2 -- "  ⚠️ 一部の設定を復元できませんでした。後続ステップは続行します。"
  fi
fi

log_step "6/7 Emacs ビルド"
if (( SKIP_EMACS )); then
  print -- "  skip (--skip-emacs)"
elif (( DRYRUN )); then
  print -- "  (dry-run) zsh ${REPO_ROOT}/.local/bin/build-emacs-macos.sh"
else
  zsh "${REPO_ROOT}/.local/bin/build-emacs-macos.sh"
fi

log_step "7/7 後回しにした項目のインストール"
if (( SKIP_LATER )); then
  print -- "  skip (--skip-later または --skip-brew)"
elif (( DRYRUN )); then
  print -- "  (dry-run) brew bundle --no-upgrade --file=${REPO_ROOT}/Brewfile"
  print -- "  (dry-run) uv tool install --python 3.12 --with pip aider-chat"
else
  (( IS_VM )) && print -- "  仮想マシンのため、Brewfile の mas の項目は飛ばします"
  # 入っているものは飛ばされる。手順 2 で入れたものは更新しない。
  if ! HOMEBREW_BUNDLE_MAS_SKIP="$( (( IS_VM )) && mas_ids )" \
       brew bundle --no-upgrade --file="${REPO_ROOT}/Brewfile"; then
    LATER_FAILED=1
    print -u2 -- "  ⚠️ brew bundle で一部失敗しました(mas 未サインイン等の可能性)。"
  fi
  # aider は Brewfile に書かず、Python の版を指定して入れる。版を指定しないと
  # 新しい Python が使われ、依存の tiktoken のビルドに失敗する。
  if ! uv tool install --python 3.12 --with pip aider-chat; then
    LATER_FAILED=1
    print -u2 -- "  ⚠️ aider-chat を入れられませんでした。"
  fi
fi

typeset -a failed_steps=()
(( BREW_FAILED )) && failed_steps+=("ステップ2")
(( DEFAULTS_FAILED )) && failed_steps+=("ステップ5")
(( LATER_FAILED )) && failed_steps+=("ステップ7")
if (( ${#failed_steps} )); then
  print -u2 -- "\n⚠️ bootstrap は最後まで実行しましたが、${(j:、:)failed_steps}で失敗がありました。上のログを確認してください。"
  exit 1
fi
print -- "\n✅ bootstrap 完了"
