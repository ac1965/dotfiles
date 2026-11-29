#!/usr/bin/env zsh
#
# pdf2org.sh
# テキスト埋め込み型の PDF を Org-mode ファイルに変換する（既定の出力先は .docs/）。
# pdftohtml -xml が返すテキスト断片（位置・フォント付き）を awk で整形する。
# スキャン画像 PDF（テキスト層なし）は対象外。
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
#   - 等幅フォント（Mono / Courier / Consolas / Menlo / Monaco）だけで組まれた行は
#     `#+begin_src` ブロックにする（連続行を 1 ブロック、字下げは保持）。
#     言語は sh / c / asm / cmake を簡易判定し、判定できなければ text。
#     PDF の幅で折り返されたコード行は 1 行に戻し、ページをまたぐコードは 1 ブロックにまとめる。
#     文中の等幅部分は =...= にする。
#   - 行頭の `*` と `#+` は Org の構文と衝突するため `,` を前置してエスケープ
#   - 通常の本文の折り返しはそのまま残す
#
# 必須: pdftohtml（poppler）  任意: pdfinfo（タイトル取得）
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

# 段階 A: pdftohtml の XML を「1 行 = 1 テキスト行」の中間テキストに変換する。
#   ページ区切りは \f。等幅だけの行は先頭に \001 を付ける。
#   行間が大きいところには空行を入れる（コード同士なら \001 のみの行）。
xml_to_layout() {
    awk -v maxR="$1" '
    function decode(s) {
        gsub(/&amp;/, "\\&", s); gsub(/&lt;/, "<", s); gsub(/&gt;/, ">", s)
        gsub(/&quot;/, "\"", s); gsub(/&apos;/, "\047", s); gsub(/&#39;/, "\047", s)
        gsub(/&#160;/, " ", s); gsub(/&#34;/, "\"", s)
        return s
    }
    function attr(s, name,    r) {
        if (match(s, name "=\"[^\"]*\"")) {
            r = substr(s, RSTART + length(name) + 2, RLENGTH - length(name) - 3)
            return r
        }
        return ""
    }
    # 1 クラスタ（同じ行の断片）を 1 行にまとめて PT/PL/PTop/PH/PC に追加する
    function buildline(first, cnt,    i, k, kl, code, allblank, line, gap, pad, seg, lead, trail, core, cw) {
        code = 1; allblank = 1
        for (i = 1; i <= cnt; i++) {
            k = O[first + i - 1]
            if (CT[k] ~ /[^ \t]/) { allblank = 0; if (!CM[k]) code = 0 }
        }
        k = O[first]
        if (allblank) {
            if (!CM[k]) return
            code = 1
        }
        line = ""
        for (i = 1; i <= cnt; i++) {
            k = O[first + i - 1]
            seg = CT[k]
            if (i > 1) {
                pk = O[first + i - 2]
                gap = CL[k] - (CL[pk] + CW[pk])
                if (gap > 2) {
                    cw = (CM[pk] && length(CT[pk]) > 0) ? CW[pk] / length(CT[pk]) : 7
                    pad = int(gap / cw + 0.5)
                    if (pad < 1) pad = 1
                    sub(/[ ]+$/, "", line)
                    line = line sprintf("%" pad "s", "")
                }
            }
            if (!code && CM[k] && seg ~ /[^ \t]/) {
                lead = seg; sub(/[^ \t].*$/, "", lead)
                trail = seg; sub(/^.*[^ \t]/, "", trail)
                core = seg; sub(/^[ \t]+/, "", core); sub(/[ \t]+$/, "", core)
                if (index(core, "=") > 0) seg = lead "~" core "~" trail
                else seg = lead "=" core "=" trail
            }
            line = line seg
        }
        sub(/[ ]+$/, "", line)
        k = O[first]
        kl = O[first + cnt - 1]
        np++
        PT[np] = line; PL[np] = CL[k]; PTop[np] = CTop[k]; PB[np] = CTop[k]; PH[np] = CH[k]; PC[np] = code
        PR[np] = CL[kl] + CW[kl]
        PCW[np] = (length(CT[kl]) > 0) ? CW[kl] / length(CT[kl]) : 8.4
    }
    function flushpage(    i, j, n2, t, w1, hard, soft, a, first, cnt, modeL, best, ind, gap, out, key) {
        # top 昇順（同値は出現順）に並べる。1 ページ数百要素なので挿入ソートで足りる
        for (i = 1; i <= nc; i++) O[i] = i
        for (i = 2; i <= nc; i++) {
            t = O[i]
            for (j = i - 1; j >= 1 && CTop[O[j]] > CTop[t]; j--) O[j + 1] = O[j]
            O[j + 1] = t
        }
        # top が 3px 以内のものを同じ行とみなし、行内を left 昇順に並べ直す
        np = 0; i = 1
        while (i <= nc) {
            first = i; cnt = 1
            while (i + cnt <= nc && CTop[O[i + cnt]] - CTop[O[first]] <= 3) cnt++
            for (a = first + 1; a < first + cnt; a++) {
                t = O[a]
                for (j = a - 1; j >= first && CL[O[j]] > CL[t]; j--) O[j + 1] = O[j]
                O[j + 1] = t
            }
            buildline(first, cnt)
            i = first + cnt
        }
        # 折り返されたコード行を結合する: 直前のコード行が最大幅(maxR)付近まで伸びていて、
        # 文の途中(; { } で終わらない)なら、PDF の幅で折り返されただけの続きとみなす。
        n2 = 0
        for (i = 1; i <= np; i++) {
            if (n2 > 0 && PC[i] && PC[n2] && PT[i] != "" && PT[n2] != "" \
                && maxR > 0 && PT[n2] !~ /[;{}][ ]*$/ \
                && PTop[i] - PB[n2] <= 1.6 * PH[n2]) {
                t = PT[i]; sub(/^[ ]+/, "", t)
                w1 = t; sub(/[ ].*$/, "", w1)
                hard = (PR[n2] >= maxR - 9)
                soft = (length(w1) <= 40 && PR[n2] + (1 + length(w1)) * PCW[n2] > maxR + 2)
                # 閉じ括弧で終わる完結した行や、表・プロンプトの新しい行は結合しない
                if (PT[n2] ~ /[)]$/ || t ~ /^[0-9]+[ ]+0x/ || t ~ /^\[0x/ || t ~ /^[A-Za-z0-9_.-]+@[A-Za-z0-9_-]+:/) { hard = 0; soft = 0 }
                if (!(hard || soft)) {
                    n2++
                    if (n2 != i) { PT[n2] = PT[i]; PL[n2] = PL[i]; PTop[n2] = PTop[i]; PB[n2] = PB[i]; PH[n2] = PH[i]; PC[n2] = PC[i]; PR[n2] = PR[i]; PCW[n2] = PCW[i] }
                    continue
                }
                if (PT[n2] ~ /-$/ || (PT[n2] !~ / / && PT[n2] !~ /[$#>]$/)) PT[n2] = PT[n2] t
                else PT[n2] = PT[n2] " " t
                PR[n2] = PR[i]; PB[n2] = PB[i]
                continue
            }
            n2++
            if (n2 != i) { PT[n2] = PT[i]; PL[n2] = PL[i]; PTop[n2] = PTop[i]; PB[n2] = PB[i]; PH[n2] = PH[i]; PC[n2] = PC[i]; PR[n2] = PR[i]; PCW[n2] = PCW[i] }
        }
        np = n2
        # 本文の基準位置 = 最も多い left（ページ番号などの外れ値に引きずられない）
        delete cnts; best = 0; modeL = 0
        for (i = 1; i <= np; i++) if (!PC[i] && PT[i] != "") {
            key = PL[i]; cnts[key]++
            if (cnts[key] > best) { best = cnts[key]; modeL = PL[i] }
        }
        for (i = 1; i <= np; i++) {
            if (i > 1) {
                gap = PTop[i] - PB[i - 1]
                if (gap > 1.6 * PH[i - 1]) {
                    if (PC[i] && PC[i - 1]) print "\001"
                    else print ""
                }
            }
            if (PC[i]) print "\001" PT[i]
            else {
                ind = int((PL[i] - modeL) / 7 + 0.5)
                out = ""
                while (ind-- > 0) out = out " "
                print out PT[i]
            }
        }
        np = 0; nc = 0
    }
    BEGIN { pages = 0; np = 0; nc = 0 }
    /<fontspec / {
        id = attr($0, "id"); fam = attr($0, "family")
        mono[id] = (fam ~ /(Mono|Courier|Consolas|Menlo|Monaco)/) ? 1 : 0
        next
    }
    /<page / {
        if (pages > 0) { flushpage(); printf "\f" }
        pages++; next
    }
    /<text / {
        nc++
        CTop[nc] = attr($0, "top") + 0; CL[nc] = attr($0, "left") + 0
        CW[nc] = attr($0, "width") + 0; CH[nc] = attr($0, "height") + 0
        CM[nc] = mono[attr($0, "font")] + 0
        c = $0
        sub(/^[^>]*>/, "", c); sub(/<\/text>[ \t]*$/, "", c)
        gsub(/<[^>]*>/, "", c)
        CT[nc] = decode(c)
        next
    }
    END { if (pages > 0) { flushpage(); printf "\f" } }
    '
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
    require_command pdftohtml "brew install poppler"

    if [[ -z "$title" ]] && command -v pdfinfo >/dev/null 2>&1; then
        title="$(pdfinfo "$input" 2>/dev/null | sed -n 's/^Title:[[:space:]]*//p')"
    fi
    [[ -n "$title" ]] || title="${input:t:r}"
    [[ -n "$output" ]] || output="$(default_docs_dir)/${input:t:r}.org"

    local work; work="$(mktemp -d)"
    trap "rm -rf -- ${(q)work}" EXIT

    pdftohtml -xml -i -stdout -q -enc UTF-8 "$input" > "${work}/raw.xml"
    # コード行の折り返し検出用に、等幅テキストの右端の最大値を求める
    local max_right
    max_right="$(awk '/<fontspec /{ match($0, /id="[0-9]+"/); id = substr($0, RSTART + 4, RLENGTH - 5); mono[id] = ($0 ~ /(Mono|Courier|Consolas|Menlo|Monaco)/) }
        /<text /{ match($0, /left="[0-9]+"/); l = substr($0, RSTART + 6, RLENGTH - 7) + 0
                  match($0, /width="[0-9]+"/); w = substr($0, RSTART + 7, RLENGTH - 8) + 0
                  match($0, /font="[0-9]+"/); f = substr($0, RSTART + 6, RLENGTH - 7)
                  if (mono[f] && l + w > m) m = l + w }
        END { print m + 0 }' "${work}/raw.xml")"
    xml_to_layout "$max_right" < "${work}/raw.xml" > "${work}/raw.txt"
    if [[ ! -s "${work}/raw.txt" ]] || ! grep -q '[^[:space:]]' "${work}/raw.txt"; then
        log_error "テキストを抽出できませんでした（スキャン画像 PDF の可能性があります。OCR は対象外です）。"
        exit 1
    fi

    # 全ページ先頭に繰り返し出るランニングヘッダ（全ページの 30% 以上）と、
    # 目次ページの最終ページ番号（先頭 15 ページ内で目次行が 3 行以上ある最後のページ）を検出
    local detect header toc_last
    detect="$(awk 'BEGIN { RS = "\f"; FS = "\n" }
        { n++; got = 0; toc = 0
          for (i = 1; i <= NF; i++) {
              t = $i; gsub(/^[ \t]+|[ \t]+$/, "", t)
              if (t == "" || substr($i, 1, 1) == "\001") continue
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

    # 整形して Org 本文を生成
    awk -v header="$header" -v headre="$heading_re" -v tocLast="$toc_last" '
    function codelang(    i, first, asm, cc, nn, ln, sh, sess) {
        first = ""
        for (i = 1; i <= nb; i++) if (B[i] != "") { first = B[i]; break }
        sub(/^[ \t]+/, "", first)
        asm = 0; cc = 0; nn = 0; sess = 0
        for (i = 1; i <= nb; i++) {
            if (B[i] == "") continue
            nn++
            ln = tolower(B[i]); sub(/^[ \t]+/, "", ln)
            if (ln ~ /^cmake_minimum_required/) return "cmake"
            if (ln ~ /^(\[0x[0-9a-f]+\]>|:>)/) sess++
            if (ln ~ /^(mov[a-z]*|ldr[a-z]*|str[a-z]*|ls[lr]s?|asrs?|adds?|subs?|adcs?|sbcs?|cmp|cmn|fmov|push|pop|bl?x?|call|lea|xor|and|orr|eor|not|inc|dec|mul|div|cbn?z|adrp?)[ \t]+[a-z0-9{\[$%@#-]/ \
                || ln ~ /^(jmp|je|jne|jz|jnz|jg|jge|jl|jle|ja|jae|jb|jbe|js|jns)[ \t]+[a-z0-9_.]/ \
                || ln ~ /^(ret|nop|syscall|leave)[ \t]*(;|@|$)/ \
                || ln ~ /^(section|global|bits)[ \t]+[.a-z0-9_]/) asm++
            if (B[i] ~ /^[ \t]*#include|^[ \t]*#define|;[ \t]*$|[{}][ \t]*$|^[ \t]*(int|void|char|float|double|bool|const|if|for|while|else|return|std::)([ (]|$)/) cc++
        }
        if (sess > 0 || first ~ /^radare2 [0-9]/) return "text"
        if (first ~ /^(\$ |sudo |apt |apt-get |gdb |arm-none-eabi-gdb |nasm |ld |as |gcc |g\+\+ |cc |make|cmake |cd |git |mkdir |cp |ls |export |vim |vi |screen |radare2 |r2 |src\/openocd |sys\/|\.\/|rm |mv |cat |python3? |pip3? |brew |chmod |objdump )/) return "sh"
        if (nn > 0 && asm * 2 >= nn && asm >= cc) return "asm"
        if (nn > 0 && cc * 2 >= nn) return "c"
        return "text"
    }
    function endblock(    i, min, ind, ln, pb) {
        while (nb > 0 && B[nb] == "") nb--
        if (nb == 0) { inblock = 0; return }
        min = -1
        for (i = 1; i <= nb; i++) if (B[i] != "") {
            match(B[i], /[^ ]/); ind = RSTART - 1
            if (min < 0 || ind < min) min = ind
        }
        if (!blank) print ""
        print "#+begin_src " codelang()
        pb = 1
        for (i = 1; i <= nb; i++) {
            if (B[i] == "") { if (!pb) print ""; pb = 1; continue }
            ln = substr(B[i], min + 1)
            if (ln ~ /^(\*|#\+)/) ln = "," ln
            print ln; pb = 0
        }
        print "#+end_src"
        print ""
        blank = 1; blocks++; inblock = 0; nb = 0
    }
    BEGIN { RS = "\f"; blank = 1; pages = 0; heads = 0; pg = 0; blocks = 0; inblock = 0; nb = 0; hold = "" }
    {
        pg++
        n = split($0, L, "\n")
        for (i = 1; i <= n; i++) {
            code[i] = (substr(L[i], 1, 1) == "\001")
            if (code[i]) L[i] = substr(L[i], 2)
            gsub(/[\001-\010\013\014\016-\037]/, "", L[i])
            sub(/[ \t]+$/, "", L[i])
        }
        first = 0; last = 0
        for (i = 1; i <= n; i++) if (L[i] != "" && !code[i]) { if (!first) first = i; last = i }
        if (!first && !blockline()) next
        pages++
        if (first) {
            t = L[first]; sub(/^[ \t]+/, "", t)
            if (header != "" && t == header) { L[first] = "" }
            if (L[last] ~ /^[ \t]*[0-9]+[ \t]*$/) { L[last] = "" }
        }
        min = -1
        for (i = 1; i <= n; i++) if (L[i] != "" && !code[i]) {
            match(L[i], /[^ ]/); ind = RSTART - 1
            if (min < 0 || ind < min) min = ind
        }
        if (min < 0) min = 0
        for (i = 1; i <= n; i++) {
            if (code[i]) {
                inblock = 1; B[++nb] = L[i]; continue
            }
            line = L[i]
            if (line == "") {
                if (!inblock && !blank) { print ""; blank = 1 }
                continue
            }
            if (inblock) endblock()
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
            if (hold != "") {
                # 折り返された見出しの 2 行目を結合する
                print "* " hold " " t; print ""; blank = 1; hold = ""; continue
            }
            if (t ~ headre && length(t) < 100 && t !~ /[.]$/) {
                if (!blank) print ""
                heads++
                if (t ~ /\[[^]]*$/ || t ~ /,$/) { hold = t; continue }
                print "* " t; print ""; blank = 1; continue
            }
            if (t ~ /^(•|●|▪|◦)[ ]*/) { sub(/^(•|●|▪|◦)[ ]*/, "", t); line = "- " t }
            else if (line ~ /^[ \t]*(\*|#\+)/) { line = "," line }
            print line; blank = 0
        }
        if (!inblock && !blank) { print ""; blank = 1 }
    }
    function blockline(    i) {
        for (i = 1; i <= n; i++) if (code[i]) return 1
        return 0
    }
    END { if (inblock) endblock()
          print pages " pages, " heads " headings, " blocks " code blocks" > "/dev/stderr" }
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
