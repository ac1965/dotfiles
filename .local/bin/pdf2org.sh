#!/usr/bin/env zsh
#
# pdf2org.sh
# テキスト埋め込み型の PDF を Org-mode ファイルに変換する（既定の出力先は .docs/）。
# pdftotext -layout の結果を awk で整形する。スキャン画像 PDF（テキスト層なし）は対象外。
#
# 使い方:
#   pdf2org.sh INPUT.pdf                      # .docs/<入力名>.org へ出力
#   pdf2org.sh INPUT.pdf -o out.org
#   pdf2org.sh INPUT.pdf -t "タイトル" -s https://example.com/x.pdf \
#       --note "ライセンスや出典に関する注記"
#   pdf2org.sh INPUT.pdf -n                   # 書き込まず統計だけ表示（dry-run）
#
# オプション:
#   -o, --output FILE     出力先（既定: <リポジトリ>/.docs/<入力ファイル名>.org）
#   -t, --title TEXT      #+TITLE（既定: PDF のメタデータ、無ければファイル名）
#   -s, --source TEXT     #+SOURCE（出典 URL など）
#       --note TEXT       冒頭に引用ブロックとして入れる注記（複数可）
#       --heading-re ERE  見出しとみなす行の拡張正規表現（awk 用。バックスラッシュは使えない）
#                         既定: Part / Lesson / Chapter N に続く : - – — .
#   -n, --dry-run         書き込まず統計だけ表示する
#   -h, --help            このヘルプを表示する（終了コード 99）
#
# 整形の内容:
#   - 全ページの先頭に繰り返し現れるランニングヘッダと、ページ末尾の単独ページ番号を除去
#   - ページごとの共通インデントを除去し、連続する空行を 1 つにまとめる
#   - 見出し行を Org の `* ` 見出しに、目次行（末尾が 1.2.3 形式の番号）と「•」を `- ` リストに変換
#   - 行頭の `*` と `#+` は Org の構文と衝突するため `,` を前置してエスケープ
#   - 行の折り返しはそのまま残す（コードや表を壊さないため）。コードブロック化は行わない
#
# 必須: pdftotext（poppler）  任意: pdfinfo（タイトル取得）
#   macOS: brew install poppler

set -o errexit
set -o nounset
set -o pipefail

typeset -r SCRIPT_NAME="${0:t}"
typeset -r SCRIPT_DIR="${0:A:h}"
typeset -r DEFAULT_HEADING_RE='^(Part|Lesson|Chapter)[ ]+[0-9]+[ ]*(:|-|–|—|[.])'

log_info()  { print -- "→ $*" }
log_error() { print -u2 -- "❌ [${SCRIPT_NAME}] $*" }

usage() {
    sed -n '2,/^# 必須:/p' "${SCRIPT_DIR}/${SCRIPT_NAME}" | sed -e '$d' -e 's/^# \{0,1\}//' >&2
}

require_command() {
    command -v "$1" >/dev/null 2>&1 || {
        log_error "コマンドが見つかりません: $1（${2:-インストールしてください}）"
        exit 127
    }
}

# .docs の既定位置: スクリプトが <repo>/.local/bin にあれば <repo>/.docs、無ければカレント
default_docs_dir() {
    local repo="${SCRIPT_DIR:h:h}"
    if [[ -d "${repo}/.docs" ]]; then
        print -r -- "${repo}/.docs"
    else
        print -r -- "${PWD}"
    fi
}

main() {
    local input="" output="" title="" source_ref="" heading_re="$DEFAULT_HEADING_RE" dry=0
    local -a notes; notes=()

    while (( $# )); do
        case "$1" in
            -h|--help) usage; exit 99 ;;
            -o|--output) output="${2:?-o には出力先が必要です}"; shift ;;
            -t|--title) title="${2:?-t にはタイトルが必要です}"; shift ;;
            -s|--source) source_ref="${2:?-s には出典が必要です}"; shift ;;
            --note) notes+=("${2:?--note には本文が必要です}"); shift ;;
            --heading-re) heading_re="${2:?--heading-re には正規表現が必要です}"; shift ;;
            -n|--dry-run) dry=1 ;;
            -*) log_error "不明なオプション: $1"; exit 1 ;;
            *)  [[ -z "$input" ]] && input="$1" || { log_error "入力は 1 つだけ指定してください: $1"; exit 1; } ;;
        esac
        shift
    done

    [[ -n "$input" ]] || { usage; exit 1; }
    [[ -f "$input" ]] || { log_error "ファイルが見つかりません: ${input}"; exit 1; }
    require_command pdftotext "brew install poppler"

    if [[ -z "$title" ]] && command -v pdfinfo >/dev/null 2>&1; then
        title="$(pdfinfo "$input" 2>/dev/null | sed -n 's/^Title:[[:space:]]*//p')"
    fi
    [[ -n "$title" ]] || title="${input:t:r}"
    [[ -n "$output" ]] || output="$(default_docs_dir)/${input:t:r}.org"

    local work; work="$(mktemp -d)"
    trap "rm -rf -- ${(q)work}" EXIT

    pdftotext -layout "$input" "${work}/raw.txt"
    if [[ ! -s "${work}/raw.txt" ]] || ! grep -q '[^[:space:]]' "${work}/raw.txt"; then
        log_error "テキストを抽出できませんでした（スキャン画像 PDF の可能性があります。OCR は対象外です）。"
        exit 1
    fi

    # 1 回目: 全ページ先頭に繰り返し出るランニングヘッダ（全ページの 30% 以上）と、
    #         目次ページの最終ページ番号（先頭 15 ページ内で目次行が 3 行以上ある最後のページ）を検出
    local detect header toc_last
    detect="$(awk 'BEGIN { RS = "\f"; FS = "\n" }
        { n++; got = 0; toc = 0
          for (i = 1; i <= NF; i++) {
              t = $i; gsub(/^[ \t]+|[ \t]+$/, "", t)
              if (t == "") continue
              if (!got) { c[t]++; got = 1 }
              if (t ~ /^.+[ ]{3,}[0-9]+([.][0-9]+)+$/) toc++
          }
          if (n <= 15 && toc >= 3) last = n }
        END { best = ""; bc = 0
              for (k in c) if (c[k] > bc) { bc = c[k]; best = k }
              if (bc * 10 < n * 3) best = ""
              print last + 0; print best }' "${work}/raw.txt")"
    toc_last="${detect%%$'\n'*}"
    header="${detect#*$'\n'}"

    # 2 回目: 整形して Org 本文を生成
    awk -v header="$header" -v headre="$heading_re" -v tocLast="$toc_last" '
    BEGIN { RS = "\f"; blank = 1; pages = 0; heads = 0; pg = 0 }
    {
        pg++
        n = split($0, L, "\n")
        # 制御文字と行末の空白を除去
        for (i = 1; i <= n; i++) {
            gsub(/[\001-\010\013\014\016-\037]/, "", L[i])
            sub(/[ \t]+$/, "", L[i])
        }
        first = 0; last = 0
        for (i = 1; i <= n; i++) if (L[i] != "") { if (!first) first = i; last = i }
        if (!first) next
        pages++
        t = L[first]; sub(/^[ \t]+/, "", t)
        if (header != "" && t == header) { L[first] = ""; first = 0 }
        if (last && L[last] ~ /^[ \t]*[0-9]+[ \t]*$/) { L[last] = "" }
        # 共通インデント
        min = -1
        for (i = 1; i <= n; i++) if (L[i] != "") {
            match(L[i], /[^ ]/); ind = RSTART - 1
            if (min < 0 || ind < min) min = ind
        }
        if (min < 0) next
        for (i = 1; i <= n; i++) {
            line = L[i]
            if (line == "") {
                if (!blank) { print ""; blank = 1 }
                continue
            }
            line = substr(line, min + 1)
            t = line; sub(/^[ \t]+/, "", t)
            if (t == "") {
                if (!blank) { print ""; blank = 1 }
                continue
            }
            if (t ~ /^.+[ ]{3,}[0-9]+([.][0-9]+)+([ ]+[0-9]+([.][0-9]+)+)*$/) {
                sub(/[ ]{3,}[0-9]+([.][0-9]+)+([ ]+[0-9]+([.][0-9]+)+)*$/, "", t)
                print "- " t; blank = 0; continue
            }
            if (pg <= tocLast) {
                # 目次ページ内の折り返し行は直前の項目の続きとして扱う（見出しにしない）
                if (t ~ /^(Table of Contents|Contents|目次)$/) { print "* " t; print ""; blank = 1 }
                else { print "  " t; blank = 0 }
                continue
            }
            if (t ~ headre && length(t) < 100 && t !~ /[.]$/) {
                if (!blank) print ""
                print "* " t; print ""; blank = 1; heads++; continue
            }
            if (t ~ /^(•|●|▪|◦)[ ]*/) { sub(/^(•|●|▪|◦)[ ]*/, "", t); line = "- " t }
            else if (line ~ /^[ \t]*(\*|#\+)/) { line = "," line }
            print line; blank = 0
        }
        if (!blank) { print ""; blank = 1 }
    }
    END { print pages " pages, " heads " headings" > "/dev/stderr" }
    ' "${work}/raw.txt" > "${work}/body.org" 2> "${work}/stats.txt"

    local stats; stats="$(<"${work}/stats.txt")"
    [[ "$toc_last" != 0 ]] && stats+=", 目次 ${toc_last} ページ目まで"
    local lines; lines="$(wc -l < "${work}/body.org" | tr -d ' ')"
    log_info "変換結果: ${stats}, ${lines} 行（ランニングヘッダ: ${header:-なし}）"

    if (( dry )); then
        log_info "dry-run のため書き込みません。出力予定: ${output}"
        return 0
    fi

    {
        print -r -- "#+TITLE: ${title}"
        print -r -- "#+DATE: $(date +%Y-%m-%d)"
        [[ -n "$source_ref" ]] && print -r -- "#+SOURCE: ${source_ref}"
        print -r -- "#+STARTUP: overview"
        print
        local n
        for n in "${notes[@]}"; do
            print -r -- "#+begin_quote"
            print -r -- "$n"
            print -r -- "#+end_quote"
            print
        done
        cat "${work}/body.org"
    } > "${work}/out.org"

    mkdir -p -- "${output:h}"
    mv -- "${work}/out.org" "$output"
    log_info "出力しました: ${output}"
}

main "$@"
