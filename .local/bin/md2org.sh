#!/usr/bin/env zsh
#
# md2org.sh
# Markdown(GFM)を Org-mode ファイルに変換する(既定の出力先は .docs/)。
# pandoc で変換し、Org として扱いやすいように整える。複数ファイルは 1 つの Org にまとめる。
#
# 使い方:
#   md2org.sh README.md                       # .docs/README.org へ出力
#   md2org.sh lessons/*/lesson.md -o assembler.org -t "Assembler" -s https://github.com/OWNER/REPO
#   md2org.sh page.md --note "出典やライセンスの注記" --note "翻訳である旨"
#   md2org.sh page.md -n                      # 書き込まず統計だけ表示(dry-run)
#   cat page.md | md2org.sh - -o out.org      # 標準入力から
#
# オプション:
#   -o, --output FILE   出力先(既定: <リポジトリ>/.docs/<最初の入力名>.org)
#   -t, --title TEXT    #+TITLE(既定: 最初の入力のファイル名)
#   -s, --source TEXT   #+SOURCE(出典 URL など)
#       --note TEXT     冒頭に引用ブロックとして入れる注記(複数可)
#       --license FILE  末尾に「License」節としてライセンス全文を載せる
#   -n, --dry-run       書き込まず統計だけ表示する
#   -h, --help          このヘルプを表示する(終了コード 99)
#
# 整形の内容:
#   - HTML の <pre>...</pre> を、HTML エンティティを戻したうえでコードブロックにする
#   - <br> を取り除き、GitBook 由来の <div><img ...></div> を画像リンクにする。空の HTML ブロックも取り除く
#   - pandoc が付ける :PROPERTIES: ドロワーを取り除く
#   - コードの言語名を Org の babel 名に寄せる(assembly→asm、bash/shell/zsh→sh)。
#     言語指定のないコードは、`#+begin_src text` にする
#   - 水平線を `-----` に、見出し・コードブロックの前後に空行を入れる
#   - 複数ファイルは、入力順に連結する(各ファイルの先頭の見出しはそのまま残る)
#
# 必須: pandoc  perl
#   macOS: brew install pandoc(perl は標準で入っている)

set -o errexit
set -o nounset
set -o pipefail

typeset -r SCRIPT_NAME="${0:t}"
typeset -r SCRIPT_DIR="${0:A:h}"
typeset -r SCRIPT_PATH="${0:A}"

log_info()  { print -- "→ $*" }
log_error() { print -u2 -- "❌ [${SCRIPT_NAME}] $*" }

usage() {
    sed -n '2,/^# 必須:/p' "$SCRIPT_PATH" | sed -e '$d' -e 's/^# \{0,1\}//' >&2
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

# 1 つの Markdown を、整えた Org にして標準出力へ出す。
# $1: 入力ファイル("-" なら標準入力)
convert_one() {
    local src="$1"
    # <pre> をコードブロックにし、<br> を落とす。pandoc には、素の GFM として渡す
    perl -0777 -pe '
        s{<pre[^>]*>(.*?)</pre>}{
            my $c = $1;
            $c =~ s/&nbsp;/ /g; $c =~ s/&lt;/</g; $c =~ s/&gt;/>/g;
            $c =~ s/&quot;/"/g; $c =~ s/&#0?39;/\x27/g; $c =~ s/&amp;/&/g;
            $c =~ s/\r//g; $c =~ s/^\n+//; $c =~ s/\s+$//;
            "\n\n```\n$c\n```\n\n"
        }gse;
        s{^[ \t]*<br\s*/?>[ \t]*$}{}gm;
        s{<div[^>]*>\s*<img[^>]*src="([^"]+)"[^>]*/?>\s*</div>}{![]($1)}gs;
    ' -- "$src" \
        | pandoc -f gfm+raw_html -t org --wrap=none \
        | awk '
            # :PROPERTIES: ドロワーと、空の export ブロックを取り除く
            /^[ \t]*:PROPERTIES:[ \t]*$/ { skip = 1; next }
            skip { if ($0 ~ /^[ \t]*:END:[ \t]*$/) skip = 0; next }
            /^#\+begin_export html[ \t]*$/ { buf = $0; ex = 1; next }
            ex {
                if ($0 ~ /^#\+end_export[ \t]*$/) { ex = 0; if (nonblank) { print buf; print body; print $0 } ; buf = ""; body = ""; nonblank = 0; next }
                if ($0 ~ /[^ \t]/) { nonblank = 1; body = body (body == "" ? "" : "\n") $0 }
                next
            }
            { print }
        ' \
        | awk '
            # 言語名・水平線を整える
            /^#\+begin_src[ \t]*$/ { print "#+begin_src text"; next }
            /^#\+begin_example[ \t]*$/ { print "#+begin_src text"; inex = 1; next }
            inex && /^#\+end_example[ \t]*$/ { print "#+end_src"; inex = 0; next }
            /^#\+begin_src[ \t]+/ {
                lang = $2
                if (lang == "assembly" || lang == "asm" || lang == "avr") lang = "asm"
                else if (lang == "bash" || lang == "shell" || lang == "zsh" || lang == "console") lang = "sh"
                $2 = lang; print; next
            }
            /^-{5,}[ \t]*$/ { print "-----"; next }
            { print }
        ' \
        | awk '
            # 見出し・コードブロックの前後に空行を入れ、連続する空行を 1 つにする
            function put(s) { if (s == "") { if (!blank) { print ""; blank = 1 } } else { print s; blank = 0 } }
            BEGIN { blank = 1; code = 0; pending_blank_after = 0 }
            {
                if (pending_blank_after) { if ($0 != "") put(""); pending_blank_after = 0 }
                if (code) {
                    print; blank = ($0 == "")
                    if ($0 ~ /^#\+end_(src|example)/) { code = 0; pending_blank_after = 1 }
                    next
                }
                if ($0 ~ /^#\+begin_(src|example)/) { if (!blank) put(""); print; blank = 0; code = 1; next }
                if ($0 ~ /^\*+ /) { if (!blank) put(""); put($0); pending_blank_after = 1; next }
                put($0)
            }
        '
}

main() {
    local output="" title="" source_ref="" license_file="" dry=0
    local -a inputs notes; inputs=(); notes=()

    while (( $# )); do
        case "$1" in
            -h|--help) usage; exit 99 ;;
            -o|--output) output="${2:?-o には出力先が必要です}"; shift ;;
            -t|--title) title="${2:?-t にはタイトルが必要です}"; shift ;;
            -s|--source) source_ref="${2:?-s には出典が必要です}"; shift ;;
            --note) notes+=("${2:?--note には本文が必要です}"); shift ;;
            --license) license_file="${2:?--license にはファイルが必要です}"; shift ;;
            -n|--dry-run) dry=1 ;;
            -) inputs+=("-") ;;
            -*) log_error "不明なオプション: $1"; exit 1 ;;
            *) inputs+=("$1") ;;
        esac
        shift
    done

    (( ${#inputs} )) || { usage; exit 1; }
    local f
    for f in "${inputs[@]}"; do
        [[ "$f" == "-" || -f "$f" ]] || { log_error "ファイルが見つかりません: ${f}"; exit 1; }
    done
    [[ -z "$license_file" || -f "$license_file" ]] || { log_error "ライセンスのファイルが見つかりません: ${license_file}"; exit 1; }
    require_command pandoc "brew install pandoc"
    require_command perl

    local base="${inputs[1]:t:r}"
    [[ "${inputs[1]}" == "-" ]] && base="stdin"
    [[ -n "$title" ]] || title="$base"
    [[ -n "$output" ]] || output="$(default_docs_dir)/${base}.org"

    local work; work="$(mktemp -d)"
    trap "rm -rf -- ${(q)work}" EXIT

    for f in "${inputs[@]}"; do
        convert_one "$f" >> "${work}/body.org"
        print >> "${work}/body.org"
    done
    # 末尾の空行を整える
    awk 'NF { for (i = 0; i < n; i++) print ""; n = 0; print; next } { n++ }' "${work}/body.org" > "${work}/body2.org"

    local nsrc nhead nlines
    nsrc="$(grep -c '^#+begin_src' "${work}/body2.org" || true)"
    nhead="$(grep -c '^\*\+ ' "${work}/body2.org" || true)"
    nlines="$(wc -l < "${work}/body2.org" | tr -d ' ')"
    log_info "変換結果: 入力 ${#inputs} 件、見出し ${nhead}、コードブロック ${nsrc}、${nlines} 行"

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
        cat "${work}/body2.org"
        if [[ -n "$license_file" ]]; then
            print
            print -r -- "* License"
            print
            print -r -- "元のリポジトリの LICENSE を、そのまま載せたもの。"
            print
            print -r -- "#+begin_example"
            sed -e 's/^\*/,*/' -e 's/^#+/,#+/' "$license_file"
            print -r -- "#+end_example"
        fi
    } > "${work}/out.org"

    mkdir -p -- "${output:h}"
    mv -- "${work}/out.org" "$output"
    log_info "出力しました: ${output}"
}

main "$@"
