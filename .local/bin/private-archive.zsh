#!/usr/bin/env zsh
#
# private-archive.zsh
# private/ を tar → xz → 暗号化(encrypt)して private.tar.xz.enc を作り、
# 世代管理する。作成のたびに古い世代を 1 つずつ後ろへずらし、N 世代だけ残す。
#
#   private.tar.xz.enc     最新
#   private.tar.xz.enc.1   1 つ前
#   private.tar.xz.enc.2   2 つ前   (N=3 の場合はここまで)
#
# 使い方:
#   private-archive.zsh [-d DIR] [-g N] [-n]
#
# 例:
#   cd ~/Projects && private-archive.zsh        # private/ をアーカイブして 3 世代で管理
#   private-archive.zsh -d ~/Projects -g 5      # 5 世代にする
#   private-archive.zsh -n                      # 作成せず、世代の移動予定だけ表示
#
# 古い世代の復号は、世代ファイル名をそのまま decrypt に渡す:
#   decrypt private.tar.xz.enc.1 | tar -xvJ
#
# オプション:
#   -d, --dir DIR   private/ のある親ディレクトリ(既定: カレント)
#   -g, --gen N     残す世代数(既定: 3 = 最新 + 旧 2 世代。1 以上)
#   -n, --dry-run   何も変更せず、実行内容だけ表示する
#   -h, --help      ヘルプを表示する(終了コード 99)
#
# 必須コマンド: tar, pv, gdu(brew install pv coreutils), xz, encrypt
#
# 世代の入れ替えは、新しい暗号化アーカイブができる直前に行い、encrypt が
# 失敗したら元の世代へ戻す(古い世代は暗号化に成功するまで消さない)。
# 暗号化に失敗したときは、平文の private.tar.xz が残る(encrypt の仕様)。
# 内容を確認して手で消すこと。
#
# 終了コード: 0 成功 / 1 失敗・引数エラー / 99 ヘルプ表示 / 127 コマンド無し

set -o errexit
set -o nounset
set -o pipefail

typeset -r SCRIPT_NAME="${0:t}"
typeset -r BASE="private.tar.xz.enc"
typeset -r PLAIN="private.tar.xz"

log_info()  { print -- "→ $*" }
log_error() { print -u2 -- "❌ [${SCRIPT_NAME}] $*" }

usage() {
    print -u2 -- "Usage: ${SCRIPT_NAME} [-d DIR] [-g N] [-n]"
    print -u2 -- "  -d, --dir DIR   private/ のある親ディレクトリ(既定: カレント)"
    print -u2 -- "  -g, --gen N     残す世代数(既定: 3)"
    print -u2 -- "  -n, --dry-run   何も変更せず実行内容だけ表示"
    print -u2 -- "  -h, --help      このヘルプを表示"
}

require_command() {
    command -v "$1" >/dev/null 2>&1 || {
        log_error "コマンドが見つかりません: $1(${2:-インストールしてください})"
        exit 127
    }
}

typeset -i GENS=3
typeset DIR="$PWD"
typeset -i DRY_RUN=0

while (( $# > 0 )); do
    case "$1" in
        -d|--dir)     [[ $# -ge 2 ]] || { log_error "$1 には引数が必要です"; usage; exit 1; }
                      DIR="$2"; shift 2 ;;
        -g|--gen)     [[ $# -ge 2 ]] || { log_error "$1 には引数が必要です"; usage; exit 1; }
                      GENS="$2"; shift 2 ;;
        -n|--dry-run) DRY_RUN=1; shift ;;
        -h|--help)    usage; exit 99 ;;
        *)            log_error "不明な引数: $1"; usage; exit 1 ;;
    esac
done

(( GENS >= 1 )) || { log_error "世代数は 1 以上にしてください: ${GENS}"; exit 1; }
[[ -d "$DIR" ]] || { log_error "ディレクトリがありません: ${DIR}"; exit 1; }
cd -- "$DIR"
[[ -d private ]] || { log_error "private/ がありません: ${DIR}"; exit 1; }
[[ ! -e "$PLAIN" ]] || { log_error "平文の ${PLAIN} が残っています。内容を確認して削除してから再実行してください"; exit 1; }

# ---------------------------------------------------------------------------
# 世代の入れ替え。最古の世代だけ .old に退避し、暗号化に成功してから消す。
#   GENS=3: .enc.2 → .enc.2.old、.enc.1 → .enc.2、.enc → .enc.1
# ---------------------------------------------------------------------------
oldest_name() { print -r -- "${BASE}.$(( GENS - 1 ))" }

rotate() {
    (( GENS >= 2 )) || return 0
    local oldest; oldest="$(oldest_name)"
    local i
    if [[ -e "$oldest" ]]; then mv -- "$oldest" "${oldest}.old"; fi
    for (( i = GENS - 1; i >= 2; i-- )); do
        if [[ -e "${BASE}.$(( i - 1 ))" ]]; then mv -- "${BASE}.$(( i - 1 ))" "${BASE}.${i}"; fi
    done
    if [[ -e "$BASE" ]]; then mv -- "$BASE" "${BASE}.1"; fi
}

rollback() {
    (( GENS >= 2 )) || return 0
    local oldest; oldest="$(oldest_name)"
    local i
    rm -f -- "$BASE"
    if [[ -e "${BASE}.1" ]]; then mv -- "${BASE}.1" "$BASE"; fi
    for (( i = 2; i <= GENS - 1; i++ )); do
        if [[ -e "${BASE}.${i}" ]]; then mv -- "${BASE}.${i}" "${BASE}.$(( i - 1 ))"; fi
    done
    if [[ -e "${oldest}.old" ]]; then mv -- "${oldest}.old" "$oldest"; fi
}

if (( DRY_RUN )); then
    log_info "dry-run: ${DIR} の private/ を ${GENS} 世代で管理します"
    typeset -a existing=( ${BASE}(N) ${BASE}.<->(N) )
    log_info "現在の世代: ${existing[*]:-(なし)}"
    log_info "1) tar → xz で ${PLAIN} を作成"
    if (( GENS >= 2 )); then
        log_info "2) $(oldest_name) を退避し、${BASE} … を 1 つずつ後ろへずらす"
    else
        log_info "2) 世代管理なし(${BASE} を上書き)"
    fi
    log_info "3) encrypt で ${BASE} を作成(失敗したら世代を元へ戻す)"
    exit 0
fi

require_command tar
require_command pv "brew install pv"
require_command gdu "brew install coreutils"
require_command xz
require_command encrypt

# 1) アーカイブ作成(.ssh/agent はソケットのため除外)
log_info "private/ を ${PLAIN} にアーカイブしています..."
if ! COPYFILE_DISABLE=1 tar --exclude='private/.ssh/agent' -cf - private \
        | pv -s "$(gdu -sb private | awk '{print $1}')" \
        | xz -9 > "$PLAIN"; then
    log_error "アーカイブの作成に失敗しました(世代は変更していません)"
    rm -f -- "$PLAIN"
    exit 1
fi
[[ -s "$PLAIN" ]] || { log_error "${PLAIN} が空です(世代は変更していません)"; rm -f -- "$PLAIN"; exit 1; }

# 2) 世代の入れ替え → 3) 暗号化。失敗したら元に戻す
rotate
if encrypt "$PLAIN" && [[ -s "$BASE" ]]; then
    if (( GENS >= 2 )); then rm -f -- "$(oldest_name).old"; fi
else
    log_error "暗号化に失敗しました。世代を元に戻します(平文の ${PLAIN} は残っています)"
    rollback
    exit 1
fi

log_info "完了:"
ls -lh -- ${BASE}(N) ${BASE}.<->(N) | awk '{print "  " $5 "  " $9}'
