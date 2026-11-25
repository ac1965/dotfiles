#!/usr/bin/env zsh
#
# git-bundle-create.zsh
# 指定した Git リポジトリ（複数可）の bundle（全ブランチ・全タグを含む
# 単一ファイルのバックアップ）を作成し、`git bundle verify` で検証する。
#
# 使い方:
#   git-bundle-create.zsh [-o 出力先] [-n] <repo> [<repo> ...]
#
# 例:
#   git-bundle-create.zsh ~/Projects/dotfiles
#   git-bundle-create.zsh -o ~/Backups/bundles ~/Projects/ChatIndex ~/Projects/narou_dl
#   git-bundle-create.zsh -n ~/Projects/dotfiles     # 作成せず対象だけ確認
#
# 出力ファイル名:
#   <リポジトリ名>-YYYYMMDD-HHMMSS.bundle
#   復元: git clone <file>.bundle <dir>
#
# オプション:
#   -o, --output DIR  出力先ディレクトリ（既定: BUNDLE_DIR、未設定なら ./）
#   -n, --dry-run     bundle を作成せず、対象と出力先だけ表示する
#   -h, --help        ヘルプを表示する（終了コード 99）
#
# 任意環境変数:
#   BUNDLE_DIR  - 出力先ディレクトリの既定値
#
# 終了コード:
#   0 成功 / 1 引数エラー・一部リポジトリの失敗 / 99 ヘルプ表示 / 127 コマンド無し

set -o errexit
set -o nounset
set -o pipefail

# ---------------------------------------------------------------------------
# 定数
# ---------------------------------------------------------------------------
typeset -r SCRIPT_NAME="${0:t}"

# ---------------------------------------------------------------------------
# ユーティリティ
# ---------------------------------------------------------------------------
log_info()  { print -- "→ $*" }
log_error() { print -u2 -- "❌ [${SCRIPT_NAME}] $*" }

usage() {
    print -u2 -- "Usage: ${SCRIPT_NAME} [-o DIR] [-n] <repo> [<repo> ...]"
    print -u2 -- "  -o, --output DIR  出力先ディレクトリ（既定: \$BUNDLE_DIR または ./）"
    print -u2 -- "  -n, --dry-run     bundle を作成せず対象のみ表示"
    print -u2 -- "  -h, --help        このヘルプを表示"
}

require_command() {
    local cmd="$1"
    command -v "$cmd" >/dev/null 2>&1 || {
        log_error "コマンドが見つかりません: ${cmd}"
        exit 127
    }
}

# ---------------------------------------------------------------------------
# bundle 作成（成功: 0 / 失敗: 1）。エラー時も他のリポジトリの処理は続行する。
# ---------------------------------------------------------------------------
bundle_one() {
    local repo_arg="$1" out_dir="$2" dry_run="$3"
    local top name stamp out

    # 作業ツリーの途中（サブディレクトリ）が渡されても、リポジトリ最上位に解決する
    if ! top="$(git -C "$repo_arg" rev-parse --show-toplevel 2>/dev/null)"; then
        # bare リポジトリは --show-toplevel が失敗するため git-dir で再判定
        if [[ "$(git -C "$repo_arg" rev-parse --is-bare-repository 2>/dev/null)" == "true" ]]; then
            top="$(cd -- "$repo_arg" && git rev-parse --absolute-git-dir)"
        else
            log_error "Git リポジトリではありません: ${repo_arg}"
            return 1
        fi
    fi

    # コミットが 1 つも無いと bundle は作れない（"Refusing to create empty bundle"）
    if ! git -C "$top" rev-parse --verify --quiet HEAD >/dev/null \
        && [[ -z "$(git -C "$top" for-each-ref --count=1 refs/)" ]]; then
        log_error "コミットが存在しないためスキップ: ${top}"
        return 1
    fi

    name="${top:t}"
    name="${name%.git}"
    stamp="$(date +%Y%m%d-%H%M%S)"
    out="${out_dir}/${name}-${stamp}.bundle"

    if [[ "$dry_run" == "1" ]]; then
        log_info "[dry-run] ${top} → ${out}"
        return 0
    fi

    log_info "作成中: ${top} → ${out}"
    if ! git -C "$top" bundle create "$out" --all 2>&1; then
        log_error "bundle の作成に失敗: ${top}"
        rm -f -- "$out"
        return 1
    fi

    # 作成直後に検証し、壊れたファイルを成果物として残さない
    if ! git -C "$top" bundle verify "$out" >/dev/null 2>&1; then
        log_error "bundle の検証に失敗（削除）: ${out}"
        rm -f -- "$out"
        return 1
    fi

    log_info "完了: ${out} ($(du -h -- "$out" | awk '{print $1}'))"
}

# ---------------------------------------------------------------------------
# メイン
# ---------------------------------------------------------------------------
main() {
    local out_dir="${BUNDLE_DIR:-.}"
    local dry_run=0
    local -a repos=()

    while (( $# > 0 )); do
        case "$1" in
            -h|--help)    usage; exit 99 ;;
            -n|--dry-run) dry_run=1; shift ;;
            -o|--output)
                if (( $# < 2 )); then
                    log_error "$1 には出力先ディレクトリが必要です。"
                    usage; exit 1
                fi
                out_dir="$2"; shift 2 ;;
            --)           shift; repos+=("$@"); break ;;
            -*)           log_error "不明なオプション: $1"; usage; exit 1 ;;
            *)            repos+=("$1"); shift ;;
        esac
    done

    if (( ${#repos} == 0 )); then
        log_error "リポジトリを 1 つ以上指定してください。"
        usage; exit 1
    fi

    require_command git

    out_dir="${out_dir/#\~/$HOME}"
    if [[ "$dry_run" != "1" ]]; then
        mkdir -p -- "$out_dir"
    fi
    # 相対パスのままだと git -C 内で解決先が変わるため絶対パス化する
    [[ -d "$out_dir" ]] && out_dir="${out_dir:A}"

    local repo failed=0
    for repo in "${repos[@]}"; do
        bundle_one "${repo/#\~/$HOME}" "$out_dir" "$dry_run" || (( ++failed ))
    done

    if (( failed > 0 )); then
        log_error "${failed} 件のリポジトリで失敗しました。"
        exit 1
    fi
}

main "$@"
