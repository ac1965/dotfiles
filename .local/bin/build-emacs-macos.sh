#!/usr/bin/env zsh
#
# build-emacs-macos.sh
#
# Deterministic GNU Emacs build for macOS
# - Apple Silicon / Intel 対応
# - Cocoa (Nextstep) 安定ビルド
# - Clang toolchain 使用
# - Homebrew libgccjit による native-comp
# - fingerprint 安定
# - forward-safe (Emacs 30/31)
# - out-of-tree ビルド + 毎回ソースツリーの無視対象ファイルを掃除 (git clean -fdX)
# - CLI ラッパー生成 (self-contained NS ビルドの $prefix/bin/emacs 問題への対処)
#

set -Eeuo pipefail

# zsh は関数に入ると $0 を関数名に差し替える(FUNCTION_ARGZERO 既定 on)ため、
# usage() 内で "$0" を直接参照するとスクリプト名ではなく "usage" になる。
# トップレベルのうちに退避しておく。
typeset -r SCRIPT_NAME="${0:t}"

# ============================================================
# Options
# ============================================================

NATIVE_COMP="--with-native-compilation=aot"
DEBUG=false
FORCE=false

# デフォルト値（従来の挙動と同じ）
BUILD_DIR="$HOME/.local"
REPO_DIR="$HOME/Projects/github.com/emacs-mirror/emacs"
# OBJ_DIR は未指定なら REPO_DIR 正規化後に "${REPO_DIR}-build" を既定値にする。
# (usage 表示の都合上ここでは空のままにしておく)
OBJ_DIR=""

usage() {
	cat <<EOF
Usage: ${SCRIPT_NAME} [OPTIONS]

Options:
  -b, --build-dir DIR         インストール先 (--prefix) を指定 (default: $HOME/.local)
  -r, --repository-dir DIR    git clone 先ディレクトリを指定 (default: $HOME/Projects/github.com/emacs-mirror/emacs)
  -o, --obj-dir DIR           configure/make の実行先(out-of-tree ビルドディレクトリ)を指定
                               (default: "<repository-dir>-build")
                               このディレクトリは毎回 rm -rf されるため、
                               他の用途と共有しないこと。
      --no-native, --no-native-compilation
                               native-comp を無効化
  -f, --force                 インストール済み Emacs の commit が git pull 後の HEAD と
                               同一でもビルドする (通常はコンパイルをスキップ)
      --debug                  デバッグ出力 (set -x) を有効化
  -h, --help                   このヘルプを表示

Note:
  ソースツリー ($REPO_DIR 相当) に対しては、git clone / git pull --rebase /
  git clean -fdX / autogen.sh のみを行う。
  git clean -fdX は .gitignore で無視されているファイル(.elc / .eln /
  過去の configure 生成物など)だけを削除する。追跡中のファイルと、
  無視されていない未追跡ファイルは削除しない。
  このディレクトリをビルド専用の clone として使うこと。
  configure・make・make install は --obj-dir で指定した別ディレクトリで
  実行されるが、Emacs は .elc をソースツリー側に出力するため、
  ソースツリーを掃除しないと前回の .elc が次回のビルドに残る。

  インストール後、\$BUILD_DIR/bin/emacs は /Applications/Emacs.app 内の
  バイナリを呼ぶシェルラッパーに差し替えられる (理由は該当セクションを参照)。
EOF
}

# 値を取る長短オプションの両対応 ( --opt VALUE / --opt=VALUE / -o VALUE )
while [[ $# -gt 0 ]]; do
	case "$1" in
	-b | --build-dir)
		[[ $# -ge 2 ]] || {
			echo "❌ $1 requires an argument" >&2
			exit 1
		}
		BUILD_DIR="$2"
		shift 2
		;;
	--build-dir=*)
		BUILD_DIR="${1#*=}"
		shift
		;;
	-r | --repository-dir)
		[[ $# -ge 2 ]] || {
			echo "❌ $1 requires an argument" >&2
			exit 1
		}
		REPO_DIR="$2"
		shift 2
		;;
	--repository-dir=*)
		REPO_DIR="${1#*=}"
		shift
		;;
	-o | --obj-dir)
		[[ $# -ge 2 ]] || {
			echo "❌ $1 requires an argument" >&2
			exit 1
		}
		OBJ_DIR="$2"
		shift 2
		;;
	--obj-dir=*)
		OBJ_DIR="${1#*=}"
		shift
		;;
	--debug)
		DEBUG=true
		shift
		;;
	-f | --force)
		FORCE=true
		shift
		;;
	--no-native | --no-native-compilation)
		NATIVE_COMP="--without-native-compilation"
		shift
		;;
	-h | --help)
		usage
		exit 0
		;;
	*)
		echo "Unknown option: $1" >&2
		usage
		exit 1
		;;
	esac
done

# 長い処理の途中でスリープしないようにする(-i は無操作、-s は電源接続中の
# スリープを防ぐ)。-w により、このスクリプトが終わると caffeinate も終わる。
# 呼び出し元がすでに起動していれば(CAFFEINATE_PID)、二重に起動しない。
if [[ -z "${CAFFEINATE_PID:-}" ]] || ! kill -0 "$CAFFEINATE_PID" 2>/dev/null; then
	caffeinate -is -w $$ &
	export CAFFEINATE_PID=$!
fi

# 相対パス・"~" を含む可能性があるので絶対パスに正規化
BUILD_DIR="$(mkdir -p "$BUILD_DIR" && cd "$BUILD_DIR" && pwd)"

# REPO_DIR も同様に絶対パス化する。
# ただし REPO_DIR 自体はまだ存在しない場合がある(初回 git clone 前)ため、
# 親ディレクトリを絶対パス化してからファイル名部分を連結する。
# これを怠ると、相対パスで -r/--repository-dir を渡した際に
# 後段の `cd "$SRC_DIR"` でカレントディレクトリが変わった後も
# $REPO_DIR が相対パスのままになり、パス組み立てが
# 意図しない場所を指してしまう(過去に実際に踏んだ不具合)。
mkdir -p "$(dirname "$REPO_DIR")"
REPO_PARENT="$(cd "$(dirname "$REPO_DIR")" && pwd)"
REPO_DIR="$REPO_PARENT/$(basename "$REPO_DIR")"

# OBJ_DIR 未指定なら、REPO_DIR の兄弟ディレクトリ "<repo>-build" を既定値にする。
# ソースツリーの外に置くことで、ソース側と Makefile/.o 等を分離する
# (.elc はソース側に出力されるため、下の git clean -fdX で掃除する)
# ビルド生成物(Makefile, .o, .elc, .texi, info/, ダンプファイル等)を
# 完全に分離する(out-of-tree build)。
[[ -n "$OBJ_DIR" ]] || OBJ_DIR="${REPO_DIR}-build"
mkdir -p "$(dirname "$OBJ_DIR")"
OBJ_PARENT="$(cd "$(dirname "$OBJ_DIR")" && pwd)"
OBJ_DIR="$OBJ_PARENT/$(basename "$OBJ_DIR")"

# OBJ_DIR は後段で無条件に rm -rf される。--obj-dir に $HOME・/・ソースツリー・
# インストール先などを指定すると、それらを丸ごと消してしまうため、
# 「消してはいけないパス自身、またはその祖先」を事前に拒否する。
# ("$p/" が "$OBJ_DIR/" で始まる ⇔ OBJ_DIR は p 自身か p の祖先)
for _protected in "/" "$HOME" "$REPO_DIR" "$BUILD_DIR" "/Applications" "/Applications/Emacs.app"; do
	[[ "${_protected%/}/" == "${OBJ_DIR%/}/"* ]] && {
		echo "❌ --obj-dir が危険なパスです (毎回 rm -rf されます): $OBJ_DIR" >&2
		echo "   $_protected を含む/一致するパスは指定できません。専用の空きディレクトリを指定してください。" >&2
		exit 1
	}
done
unset _protected

# ビルドログは OBJ_DIR とは独立した永続ディレクトリに保存する。
# OBJ_DIR は毎回 rm -rf して作り直すため、OBJ_DIR 配下に置くと
# 失敗時のログが次回実行時に失われてしまうことを避けるため。
LOG_DIR="$HOME/.cache/build-emacs-macos"
mkdir -p "$LOG_DIR"

# ============================================================
# 二重起動防止 (排他ロック)
# ============================================================
#
# このスクリプトは OBJ_DIR / REPO_DIR / $APP_DST / $BUILD_DIR を
# 毎回 rm -rf または上書きするため、2つ同時に動くと互いのビルド途中の
# 成果物を破壊する。実行開始時に排他ロックを取り、取れなければ終了する。
#
# ロックはシンボリックリンク ($LOG_DIR/.lock -> 所有者PID) で実装する。
# `ln -s` は「作成」と「PIDの記録」を1回のアトミック操作で行えるため、
# mkdir + PIDファイル書き込みの2段階方式にある
# 「ロックはあるがPID未記録」の隙間が存在しない。
# (macOS には flock が標準で無いための代替)
#
# 所有プロセスが存在しない(kill -9 / 電源断等で残った)ロックは
# stale とみなして自動回収する。PID 再利用による誤判定を避けるため、
# 生存確認ではコマンドライン中のスクリプト名も照合する。

LOCK_LINK="$LOG_DIR/.lock"

acquire_lock() {
	local owner
	ln -s "$$" "$LOCK_LINK" 2>/dev/null && return 0

	owner="$(readlink "$LOCK_LINK" 2>/dev/null || true)"
	if [[ "$owner" == <-> ]] \
		&& kill -0 "$owner" 2>/dev/null \
		&& [[ "$(ps -p "$owner" -o command= 2>/dev/null || true)" == *"$SCRIPT_NAME"* ]]; then
		echo "❌ ${SCRIPT_NAME} は既に実行中です (PID $owner)。二重起動はできません。" >&2
		echo "   lock: $LOCK_LINK" >&2
		return 1
	fi

	echo "⚠️  stale lock を検出しました (owner PID: ${owner:-unknown})。回収して続行します。" >&2
	rm -f "$LOCK_LINK"
	ln -s "$$" "$LOCK_LINK" 2>/dev/null
}

release_lock() {
	# サブシェル ($(...) やパイプ左辺) では解放しない
	(( ZSH_SUBSHELL == 0 )) || return 0
	if [[ "$(readlink "$LOCK_LINK" 2>/dev/null || true)" == "$$" ]]; then
		rm -f "$LOCK_LINK"
	fi
	return 0
}

acquire_lock || exit 1
trap release_lock EXIT
trap 'exit 130' INT
trap 'exit 143' TERM

# インストール先の .app バンドル。
# CLI ラッパー生成でも参照するため、ここで一度だけ定義する。
APP_DST="/Applications/Emacs.app"

$DEBUG && set -x

# ============================================================
# Helpers
# ============================================================

heading() {
	printf "\n\033[38;5;39m==> %s\033[0m\n\n" "$*"
}

require_cmd() {
	command -v "$1" >/dev/null 2>&1 || {
		echo "❌ required command not found: $1" >&2
		exit 1
	}
}

# ============================================================
# Platform Detection
# ============================================================

[[ "$(uname -s)" == "Darwin" ]] || {
	echo "❌ macOS only"
	exit 1
}

ARCH="$(uname -m)"

case "$ARCH" in
arm64) BREW_PREFIX="/opt/homebrew" ;;
x86_64) BREW_PREFIX="/usr/local" ;;
*)
	echo "❌ Unsupported arch: $ARCH"
	exit 1
	;;
esac

echo "Architecture: $ARCH"
echo "Homebrew prefix: $BREW_PREFIX"
echo "Build dir (--prefix): $BUILD_DIR"
echo "Repository dir (source, always kept clean): $REPO_DIR"
echo "Obj dir (configure/make, rebuilt every run): $OBJ_DIR"
echo "Log dir (persistent): $LOG_DIR"
echo "App bundle: $APP_DST"

# ============================================================
# Requirements
# ============================================================

require_cmd brew
require_cmd git
require_cmd pkg-config
require_cmd xcrun
require_cmd clang

# gcc: libgccjit が JIT のコードを組み立てるときに、gcc のドライバと
# libemutls_w（gcc の formula にある）を使う。無いと configure の libgccjit の
# テストが "ld: library 'emutls_w' not found" で失敗する
# （gcc を入れていない新しい Mac や GitHub Actions の runner で起きる）。
BREW_FORMULAS=(
	autoconf texinfo pkg-config
	gcc libgccjit gnutls jansson libxml2
	tree-sitter gmp
)

heading "Installing required Homebrew packages"

for f in "${BREW_FORMULAS[@]}"; do
	brew list --versions "$f" >/dev/null 2>&1 || brew install "$f"
done

# ============================================================
# Apple Clang Toolchain (Stable Cocoa build)
# ============================================================

heading "Configuring Apple Clang toolchain"

# SC2155: `export VAR="$(cmd)"` は set -e 下でも cmd の失敗を握りつぶす
# (export 自体が成功するため)。宣言と代入を分け、xcrun の失敗を検知する。
CC="$(xcrun --find clang)"
CXX="$(xcrun --find clang++)"
AR="$(xcrun --find ar)"
RANLIB="$(xcrun --find ranlib)"
NM="$(xcrun --find nm)"
LD="$CC"
export CC CXX AR RANLIB NM LD

echo "Using Clang: $CC"

# ============================================================
# SDK and Flags
# ============================================================

heading "Configuring SDK and compiler flags"

SDKROOT="$(xcrun --show-sdk-path)"
export SDKROOT

if [[ "$ARCH" == "arm64" ]]; then
	export CFLAGS="-O3 -arch arm64 -isysroot $SDKROOT"
else
	export CFLAGS="-O3 -arch x86_64 -isysroot $SDKROOT"
fi

export CPPFLAGS="-isysroot $SDKROOT -I$BREW_PREFIX/include"
export LDFLAGS="-isysroot $SDKROOT -L$BREW_PREFIX/lib -framework AppKit"
export PKG_CONFIG_PATH="$BREW_PREFIX/lib/pkgconfig"

# ============================================================
# libgccjit for native-comp
# ============================================================

heading "Configuring libgccjit"

LIBGCCJIT_PREFIX="$(brew --prefix libgccjit)"
export CPPFLAGS="-I$LIBGCCJIT_PREFIX/include $CPPFLAGS"
export LDFLAGS="-L$LIBGCCJIT_PREFIX/lib $LDFLAGS"

# ============================================================
# Source (clone/pull の後、無視対象ファイルを git clean -fdX で掃除する:
# autogen.sh による configure スクリプト生成のみ行う)
# ============================================================

heading "Preparing source"

SRC_REPO="https://github.com/emacs-mirror/emacs.git"
SRC_DIR="$REPO_DIR"

if [[ -d "$SRC_DIR/.git" ]]; then
	cd "$SRC_DIR"
	# ソースは常にきれいに保つ方針。追跡ファイルの削除・変更が残っていると
	# pull --rebase が失敗するため、先に HEAD へ戻す (無視ファイルは後段の clean が掃除する)
	git reset --hard HEAD
	git pull --rebase
else
	git clone "$SRC_REPO" "$SRC_DIR"
	cd "$SRC_DIR"
fi

# ============================================================
# Compile guard (インストール済み Emacs と pull 後の HEAD が同一なら中断)
# ============================================================
#
# インストール済みバイナリは自身がビルドされた commit を
# emacs-repository-version (40桁 SHA) として保持している。
# これが git pull 後の HEAD と一致すれば、再ビルドしても同じ成果物に
# なるだけなので、clean / configure / make を行わずに終了する。
# バイナリが無い・起動できない・バージョンが取得できない場合は
# 比較不能として通常どおりビルドを続行する。--force で常にビルドできる。

heading "Checking installed Emacs commit"

HEAD_COMMIT="$(git rev-parse HEAD)"
INSTALLED_COMMIT=""
if [[ -x "$APP_DST/Contents/MacOS/Emacs" ]]; then
	INSTALLED_COMMIT="$("$APP_DST/Contents/MacOS/Emacs" -Q --batch \
		--eval '(princ (or emacs-repository-version ""))' 2>/dev/null || true)"
fi

echo "Installed commit: ${INSTALLED_COMMIT:-(unknown)}"
echo "Source HEAD:      $HEAD_COMMIT"

if [[ "$INSTALLED_COMMIT" == "$HEAD_COMMIT" ]]; then
	if $FORCE; then
		echo "⚠️  commit は同一ですが --force 指定のためビルドを続行します。"
	else
		echo "✅ インストール済みの Emacs は最新 commit と同一です。ビルドをスキップします。"
		echo "   (強制的に再ビルドするには --force を指定)"
		exit 0
	fi
fi

heading "Cleaning source tree (git clean -fdX)"

# Emacs は out-of-tree ビルドでも、バイトコンパイル結果の .elc を
# ソースツリー側の lisp/ 等に出力する。OBJ_DIR を rm -rf しても
# これらは消えず、前回のビルド(過去の in-tree ビルドを含む)の
# 生成物が次回のビルドに引き継がれて、ログの内容や再コンパイル対象が
# 実行ごとに変わる(2026-10-06 に実機で確認: lisp/faces.elc が
# 1回目の実行で作られ、2回目が再利用した)。
# -X は .gitignore で無視されているファイルだけを削除する。
# 追跡中のファイルと、無視されていない未追跡ファイルは削除しない。
# configure や autom4te.cache も消えるが、直後の autogen.sh が再生成する。
# 誤って別のディレクトリを掃除しないよう、カレントが git の
# トップレベルであることを確認してから実行する。

[[ "$(git rev-parse --show-toplevel)" == "$(pwd -P)" ]] || {
	echo "❌ $SRC_DIR is not a git top-level directory; refusing to run git clean" >&2
	exit 1
}

git clean -fdX

# ============================================================
# Autogen (./configure スクリプトの生成には必須)
# ============================================================

heading "Running autogen"

./autogen.sh

# ============================================================
# Clean (out-of-tree ビルドディレクトリを作り直す。
# ソースツリー側は上の git clean -fdX で掃除済み)
# ============================================================

heading "Cleaning previous build (obj dir)"

rm -rf "$OBJ_DIR"
mkdir -p "$OBJ_DIR"

# ============================================================
# Configure (obj dir 側で実行し、ソースツリーの configure を参照する)
# ============================================================

heading "Configuring Emacs (out-of-tree)"

cd "$OBJ_DIR"

# --with-ns は既定で self-contained (ns-self-contained) となり、
# lisp/etc/libexec は Emacs.app バンドル内に配置される。
# その代償として $prefix/bin/emacs は「バンドル内から起動される」
# 前提の相対パス解決を行うため単体では動かない。
# ここでは自己完結性を優先し、CLI 側は後段でラッパーを生成して解決する
# (--disable-ns-self-contained を選ぶと逆に .app が $prefix に依存し、
#  $prefix を消すと GUI まで壊れるため、こちらは採用しない)。
# --without-imagemagick: image-dired のサムネイル生成程度にしか使っておらず、
# 画像表示自体は Emacs 組み込みの create-image (libpng/librsvg 等) で足りる。
# --with-imagemagick は Emacs バイナリに ABI バージョン付きの dylib パス
# (libMagickWand-7.Q16HDRI.<N>.dylib) を直接埋め込むため、`brew upgrade` で
# imagemagick の ABI バージョンが上がり旧 Cellar が削除されると、
# 再ビルドするまで dyld レベルで起動不能になる(2026-07 に実際に発生)。
# ImageMagick を使う個別コマンド(convert 等)はこのビルドオプションと無関係に
# 引き続き PATH 経由で呼び出せるため、Emacs 側で --with-imagemagick を
# 要求する必要はない。
"$SRC_DIR/configure" \
	CC="$CC" \
	CXX="$CXX" \
	AR="$AR" \
	RANLIB="$RANLIB" \
	NM="$NM" \
	--with-ns \
	"$NATIVE_COMP" \
	--with-tree-sitter \
	--with-gnutls \
	--without-imagemagick \
	--with-modules \
	--prefix="$BUILD_DIR"

# ============================================================
# Build
# ============================================================

heading "Building Emacs"

# hw.logicalcpu だとApple Siliconの効率/性能コア混在や
# ハイパースレッディング相当の過剰な並列度により、
# gnulib/lisp生成物の依存順序でごく稀にレース由来の
# ビルド失敗(Error 2)を誘発することがあるため物理コア数を使う。
CORES="$(sysctl -n hw.physicalcpu)"

# 失敗時にエラー内容を追跡できるよう、必ずログをファイルに残す。
# OBJ_DIR は次回実行時に rm -rf されるため、ログは独立した
# 永続ディレクトリ(LOG_DIR)に保存する。
# tee を pipefail 下で使うため、make の終了コードは
# pipestatus[1] で明示的に拾い、失敗時はログの場所を案内して即終了する。
# (zsh の pipestatus は 1-indexed。bash の PIPESTATUS[0] 相当)
LOGFILE="$LOG_DIR/build-$(date +%Y%m%d-%H%M%S).log"
echo "Build log: $LOGFILE"

# doc/misc の .org -> .texi -> .info 変換 (org-texinfo-export-to-texinfo-batch)
# は $(abs_top_builddir)/src/emacs (ビルド済みバイナリ) を要求する。
# 一方、トップレベルの "info/dir" 集約ルールは doc/misc/*.texi を
# 「既に存在するファイル」として前提条件チェックするだけで、
# 自身では生成方法を知らない。
# -j 並列ビルドで src のコンパイルと doc/misc の処理タイミングが
# 保証されないため、src/emacs が未完成のまま doc/misc 側の処理が
# 走るとレースで "No rule to make target ...texi" が発生しうる
# (2026-07-11 実機で再現・確認済み)。
# lib -> lib-src -> src -> doc/misc の順に直列で完成させ、
# modus-themes.texi 等の生成物を先に確定させてから
# 残りを並列ビルドすることでレースを回避する。
heading "Building lib / lib-src / src / doc-misc serially (race avoidance)"

{
	make -C lib
	make -C lib-src
	make -C src
	make -C doc/misc info
} 2>&1 | tee "$LOGFILE"
PRELIM_STATUS="${pipestatus[1]}"

if [[ "$PRELIM_STATUS" -ne 0 ]]; then
	echo "❌ preliminary serial build failed (exit $PRELIM_STATUS). See log: $LOGFILE" >&2
	exit "$PRELIM_STATUS"
fi

heading "Building the rest in parallel"

make -j"$CORES" 2>&1 | tee -a "$LOGFILE"
BUILD_STATUS="${pipestatus[1]}"

if [[ "$BUILD_STATUS" -ne 0 ]]; then
	echo "❌ make failed (exit $BUILD_STATUS). See log: $LOGFILE" >&2
	exit "$BUILD_STATUS"
fi

# ============================================================
# Install
# ============================================================

heading "Installing"

# nextstep/Emacs.app への Resources/lisp・MacOS/libexec の配置は
# 「make install」内(install-arch-dep / install-arch-indep)で行われる。
# 「make」(all)だけではバイナリとplist骨格しか作られないため、
# この install ステップは省略できない。
make install 2>&1 | tee -a "$LOGFILE"
INSTALL_STATUS="${pipestatus[1]}"

if [[ "$INSTALL_STATUS" -ne 0 ]]; then
	echo "❌ make install failed (exit $INSTALL_STATUS). See log: $LOGFILE" >&2
	exit "$INSTALL_STATUS"
fi

# 注意: self-contained NS ビルドの emacs はバンドル外では動作せず、
# emacsclient は Emacs.app/Contents/MacOS/bin にだけインストールされる。
# どちらも後段の CLI wrapper セクションで $BUILD_DIR/bin に用意する。

heading "Installing Emacs.app to $APP_DST"

rm -rf "$APP_DST"
# ditto の -L (シンボリックリンク実体化)相当オプションは
# macOSのバージョンによって存在しないことがあるため、
# 同じ目的で標準的に使える `cp -R -L` を使う。
# -L: nextstep/Emacs.app 内にシンボリックリンクが含まれていても
# 実体としてコピーし、リンク切れを防ぐ。
cp -R -L "$OBJ_DIR/nextstep/Emacs.app" "$APP_DST"

# native-comp(--with-native-compilation=aot)有効時、実行ファイルは
# 実行時に Contents/MacOS/../native-lisp (= Contents/native-lisp) を
# 相対パスで探すが、.eln の実体は Contents/Frameworks/native-lisp に
# 配置される。本来は Contents/native-lisp -> Frameworks/native-lisp の
# シンボリックリンクで橋渡しされる想定だが、out-of-tree ビルドの
# nextstep/Emacs.app にはこのリンクが作られないことを実機で確認済み
# (2026-07-11)。無いと `dlopen` が .eln を見つけられず起動時に失敗するため、
# 欠けている場合のみここで明示的に作成する。
if [[ "$NATIVE_COMP" == "--with-native-compilation=aot" ]] \
	&& [[ -d "$APP_DST/Contents/Frameworks/native-lisp" ]] \
	&& [[ ! -e "$APP_DST/Contents/native-lisp" ]]; then
	heading "Linking Contents/native-lisp -> Contents/Frameworks/native-lisp"
	ln -s Frameworks/native-lisp "$APP_DST/Contents/native-lisp"
fi

# ============================================================
# CLI wrapper
# ============================================================
#
# --with-ns は既定で self-contained ビルドになる。この構成では
# lisp / etc / libexec は Emacs.app バンドル内にのみ配置され、
# 実行ファイルは自分が
#
#   <bundle>/Contents/MacOS/Emacs
#
# として起動される前提で、Contents/Resources/lisp や
# Contents/MacOS/libexec を「実行ファイルからの相対パス」で解決する。
#
# ところが "make install" は $prefix/bin/emacs にも同じ実体を置く。
# これはバンドルの外にあるため相対解決に失敗し、カレントディレクトリを
# 起点に Contents/... を探しにいく。結果として、例えば ~/.emacs.d で
# 実行すると次のように壊れる (2026-07-12 実機で確認):
#
#   Warning: Lisp directory 'Contents/Resources/lisp': No such file or directory
#   Error: /Users/<user>/.emacs.d/Contents/Resources/etc/charsets: No such file or directory
#
# Homebrew の emacs-plus 等が持つ Contents/MacOS/bin/emacs ラッパーは
# ソースビルドでは生成されない。したがってここで自前のラッパーを置き、
# CLI からの `emacs` が常に .app 内のバイナリを叩くようにする。
#
# make install は毎回この壊れたバイナリを書き戻すため、
# ラッパー生成は「インストール後に必ず実行する」必要がある。
# 手作業で置き換えても次回ビルドで失われる。
#
# emacsclient はバンドル相対パスに依存しないので差し替えない。

heading "Installing CLI wrapper: $BUILD_DIR/bin/emacs -> $APP_DST"

APP_BIN="$APP_DST/Contents/MacOS/Emacs"

[[ -x "$APP_BIN" ]] || {
	echo "❌ app binary not found: $APP_BIN" >&2
	exit 1
}

mkdir -p "$BUILD_DIR/bin"

# ヒアドキュメントは非クォートで展開する ($APP_BIN を埋め込むため)。
# "$@" だけは実行時に評価させたいのでエスケープする。
cat >"$BUILD_DIR/bin/emacs" <<WRAPPER
#!/bin/sh
# Generated by build-emacs-macos.sh -- DO NOT EDIT.
# self-contained NS ビルドの実体はバンドル外では動作しないため、
# CLI からは常に .app 内のバイナリを起動する。
exec "$APP_BIN" "\$@"
WRAPPER

chmod 755 "$BUILD_DIR/bin/emacs"

# emacsclient はバンドル内の実体へのシンボリックリンクにする(古いビルドの
# 実体が残っていても置き換える)。
ln -sf "$APP_DST/Contents/MacOS/bin/emacsclient" "$BUILD_DIR/bin/emacsclient"

# 生成したラッパーが実際に起動できることを確認する。
# ここで失敗するなら .app 側の配置(lisp/etc/native-lisp)が壊れている。
heading "Verifying CLI wrapper"

if ! "$BUILD_DIR/bin/emacs" -Q --batch \
	--eval '(message "emacs=%s native-comp=%s" emacs-version (if (and (fboundp (quote native-comp-available-p)) (native-comp-available-p)) "yes" "no"))'; then
	echo "❌ wrapper verification failed: $BUILD_DIR/bin/emacs" >&2
	exit 1
fi

# ============================================================
# Restart the Emacs daemon
# ============================================================
#
# 古い本体のまま動き続ける daemon は、native-comp の保存先
# (eln-cache/<version>-<hash>/) の名前が新しい本体と食い違う。
# その状態で advice を付けると、食い違った subr--trampoline-*.eln が作られ、
# "eln file inconsistent with current runtime configuration" で失敗する。
# ビルドのたびに launchd の daemon を新しい本体で起動し直す。
# daemon が無い、または再起動に失敗しても、ビルド自体は失敗にしない。

DAEMON_LABEL="com.ac1965.emacs-daemon"
DAEMON_TARGET="gui/$(id -u)/$DAEMON_LABEL"

heading "Restarting Emacs daemon ($DAEMON_LABEL)"

if launchctl print "$DAEMON_TARGET" >/dev/null 2>&1; then
	if launchctl kickstart -k "$DAEMON_TARGET"; then
		echo "restarted: $DAEMON_TARGET"
	else
		echo "⚠️  daemon restart failed: $DAEMON_TARGET" >&2
		echo "    手で再起動してください: launchctl kickstart -k $DAEMON_TARGET" >&2
	fi
else
	echo "skip: $DAEMON_LABEL は launchd に登録されていません"
fi

# ============================================================
# Cleanup (正常終了時のみ obj dir を削除する。
# ここに来るのは全工程が成功した場合だけ。失敗時は調査用に残す)
# ============================================================

heading "Removing obj dir"

cd "$SRC_DIR"
rm -rf "$OBJ_DIR"
echo "removed: $OBJ_DIR"

# ============================================================
# Summary
# ============================================================

echo
echo "======================================="
echo "Build complete"
echo "Arch:        $ARCH"
echo "CC:          $CC"
echo "Repository:  $REPO_DIR   (source, unmodified by build)"
echo "Obj dir:     $OBJ_DIR   (removed after successful build)"
echo "Prefix:      $BUILD_DIR"
echo "App bundle:  $APP_DST"
echo "CLI wrapper: $BUILD_DIR/bin/emacs -> $APP_DST/Contents/MacOS/Emacs"
echo "Build log:   $LOGFILE"
echo "======================================="
echo
echo "Note: \$BUILD_DIR/bin/emacs はラッパーです。"
echo "      PATH に $BUILD_DIR/bin が含まれていることを確認してください:"
echo "        type -a emacs"
