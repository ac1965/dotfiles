#!/usr/bin/env zsh
# dotfiles.zsh — リポジトリの内容を $HOME へ配置する
#
# 直すのはリポジトリ側のファイルです。$HOME へは deploy で反映します。
# $HOME 側で変わった内容は、reverse で確認しながら手動で取り込みます。
# 自動で同期する仕組みはありません。
#
# 使い方:
#   dotfiles.zsh status                    - リポジトリと $HOME の違いを表示(書き込みなし)
#   dotfiles.zsh deploy   [-n]             - repo → $HOME(違いのあるファイルだけ)
#   dotfiles.zsh reverse  [-n] [--new] [--force]
#                                          - $HOME → repo(管理中のファイルだけ)
#       --new    $HOME にだけある新しいファイルも取り込む
#       --force  repo 側の未コミットの変更があっても上書きする
#     deploy と reverse はファイルの新旧を見ません。-n で向きを確かめてから実行します。
#   dotfiles.zsh rollback <relpath> [n] [-n] - n 個前の版に戻して commit(既定 1)
#   dotfiles.zsh prune    [-n]             - repo から削除したファイルを $HOME からも削除
#   dotfiles.zsh list                      - 管理しているファイルの一覧
#   (d / r / rb / p は deploy / reverse / rollback / prune の省略形)
#
# 上書き・削除する前のファイルは ~/.local/state/dotfiles/backup/<日時>/ に残ります。
#
# 対象は DOTFILES 配列の範囲のうち、.gitignore の許可リストに合うファイルと、
# 追跡中のファイルです(reverse が上書きするのは、許可リストに合うものだけです)。
# 範囲全体をコピーすると、管理していないアプリのデータ(~/.config/emacs など)や
# 認証情報がリポジトリに混ざるため、必ずファイル単位で判定します。

set -o errexit
set -o nounset
set -o pipefail

readonly DOTFILES=(
  .Brewfile
  .config
  .docker-alias
  .gitconfig_global
  .gitignore_global
  .hammerspoon
  .latexmkrc
  .local
  .vim
  .vimrc
  .zshenv
  Brewfile
)

readonly SCRIPT_NAME="${0:t}"
# カレントディレクトリではなく、このスクリプトの場所を基準にする。
readonly REPO_ROOT="${0:A:h}"
readonly BACKUP_DIR="${HOME}/.local/state/dotfiles/backup/$(date +%Y%m%d-%H%M%S)-$$"
readonly USAGE="usage: ${SCRIPT_NAME} status|list
       ${SCRIPT_NAME} deploy|d   [-n|--dry-run]
       ${SCRIPT_NAME} reverse|r  [-n|--dry-run] [--new] [--force]
       ${SCRIPT_NAME} rollback|rb <relpath> [n] [-n|--dry-run]
       ${SCRIPT_NAME} prune|p    [-n|--dry-run]"

typeset -i DRYRUN=0 ADD_NEW=0 FORCE=0 BACKED_UP=0

log_error() { print -u2 -r -- "❌ [${SCRIPT_NAME}] $*" }
die()       { log_error "$*"; exit 1 }

repo_git() { git -C "${REPO_ROOT}" -c core.quotepath=false "$@" }

# ---------------------------------------------------------------------------
# ファイル一覧
# 各関数は、結果を配列 reply に入れる。git が失敗したときは、そこで終了する
# (判定できないまま「対象外なし」とみなしてコピーしないため)。
# ---------------------------------------------------------------------------

# git の NUL 区切りの出力を reply に読み込む。
git_list() {
  local out
  out="$(mktemp)"
  if ! repo_git "$@" > "$out"; then
    command rm -f -- "$out"
    die "git $1 が失敗しました"
  fi
  reply=(${(0)"$(<"$out")"})
  command rm -f -- "$out"
}

# 引数の相対パスから、.gitignore の許可リストに合うものだけを残す。
# 追跡済みかどうかは見ない(--no-index)。
allowed_only() {
  reply=()
  (( $# )) || return 0
  local in out
  local -i rc=0
  local -a ignored
  in="$(mktemp)"
  out="$(mktemp)"
  printf '%s\0' "$@" > "$in"
  repo_git check-ignore --no-index -z --stdin < "$in" > "$out" || rc=$?
  ignored=(${(0)"$(<"$out")"})
  command rm -f -- "$in" "$out"
  # 0 = 除外あり、1 = 除外なし、それ以外は判定そのものの失敗
  (( rc <= 1 )) || die "git check-ignore が失敗しました(exit ${rc})"
  reply=("${(@)@:|ignored}")
}

# repo 側の管理ファイル(追跡中のもの、許可リストに合う未追跡のもの)。
managed_files() {
  git_list ls-files -z --cached --others --exclude-standard -- "${DOTFILES[@]}"
  local rel
  local -a files=()
  for rel in "${reply[@]}"; do
    [[ -f "${REPO_ROOT}/${rel}" || -L "${REPO_ROOT}/${rel}" ]] && files+=("$rel")
  done
  reply=("${files[@]}")
}

# repo 側で、まだコミットしていない変更があるファイル。
uncommitted_files() {
  git_list diff --name-only --no-renames -z HEAD --
  local -a changed=("${reply[@]}")
  git_list ls-files -z --others --exclude-standard
  reply=("${changed[@]}" "${reply[@]}")
}

# 過去にリポジトリから削除したパス。
deleted_files() {
  local out
  out="$(repo_git log --all --diff-filter=D --name-only --format= -- "${DOTFILES[@]}")" \
    || die "git log が失敗しました"
  reply=(${(u)${(f)out}})
}

# $HOME にだけある、許可リストに合うファイル。引数は repo 側の管理ファイル。
# 新しいファイルは reply に、repo から削除したパスは removed に入れる。
# 削除したパスは、--new で repo に戻らないように分ける。
typeset -a removed=()
home_only_files() {
  local -a known=("$@") found=()
  local entry file
  for entry in "${DOTFILES[@]}"; do
    if [[ -d "${HOME}/${entry}" && ! -L "${HOME}/${entry}" ]]; then
      while IFS= read -r -d '' file; do
        found+=("${file#${HOME}/}")
      done < <(find "${HOME}/${entry}" -name .git -prune -o -type f -print0)
    elif [[ -f "${HOME}/${entry}" ]]; then
      found+=("$entry")
    fi
  done
  found=("${(@)found:|known}")
  allowed_only "${found[@]}"
  found=("${reply[@]}")
  # 削除は、コミット済みのものと、まだコミットしていないものの両方を見る。
  git_list diff --name-only --no-renames --diff-filter=D -z HEAD --
  local -a uncommitted=("${reply[@]}")
  deleted_files
  local -a deleted=("${reply[@]}" "${uncommitted[@]}")
  removed=("${(@)found:*deleted}")
  reply=("${(@)found:|deleted}")
}

print_removed() {
  local rel
  for rel in "${removed[@]}"; do
    print -r -- "  removed  ${rel}  (repo から削除済み。コミット後に prune で消せます)"
  done
}

# ---------------------------------------------------------------------------
# ファイル操作
# ---------------------------------------------------------------------------

same_file() {
  if [[ -L "$1" || -L "$2" ]]; then
    [[ -L "$1" && -L "$2" && "$(readlink "$1")" == "$(readlink "$2")" ]]
  else
    cmp -s -- "$1" "$2"
  fi
}

# 上書き・削除の前に、今のファイルを BACKUP_DIR へ残す。
# backup <ファイル> <保存先の相対パス>
backup() {
  [[ -e "$1" || -L "$1" ]] || return 0
  local dest="${BACKUP_DIR}/$2"
  mkdir -p -- "${dest:h}" && command cp -pP -- "$1" "$dest" || return 1
  BACKED_UP=1
}

# copy_file <コピー元> <コピー先> <バックアップの相対パス>
copy_file() {
  if [[ -d "$2" && ! -L "$2" ]]; then
    log_error "コピー先がディレクトリです: $2"
    return 1
  fi
  backup "$2" "$3" || { log_error "バックアップできないため上書きしません: $2"; return 1 }
  # --ignore-times: サイズと更新時刻が同じでも、内容が違えばコピーする。
  mkdir -p -- "${2:h}" && rsync -ah --no-perms --ignore-times -- "$1" "$2"
}

report_backup() {
  (( BACKED_UP )) && print -r -- "上書き・削除前のファイル: ${BACKUP_DIR}"
  return 0
}

# ---------------------------------------------------------------------------
# サブコマンド
# ---------------------------------------------------------------------------

do_list() {
  managed_files
  (( ${#reply} )) && print -rl -- "${reply[@]}"
  return 0
}

do_status() {
  local rel mark
  local -a files dirty
  local -i differ=0 missing=0
  managed_files;     files=("${reply[@]}")
  uncommitted_files; dirty=("${reply[@]}")

  for rel in "${files[@]}"; do
    mark=""
    (( ${dirty[(Ie)$rel]} )) && mark="  (repo に未コミットの変更あり)"
    if [[ ! -e "${HOME}/${rel}" && ! -L "${HOME}/${rel}" ]]; then
      print -r -- "  missing  ${rel}${mark}"
      (( ++missing ))
    elif ! same_file "${REPO_ROOT}/${rel}" "${HOME}/${rel}"; then
      print -r -- "  differ   ${rel}${mark}"
      (( ++differ ))
    fi
  done

  home_only_files "${files[@]}"
  for rel in "${reply[@]}"; do
    print -r -- "  new      ${rel}"
  done
  print_removed

  print -r -- ""
  print -r -- "管理 ${#files} 件: 内容が違う ${differ} / \$HOME に無い ${missing} / \$HOME にだけある ${#reply}"
}

do_deploy() {
  local rel label
  local -i added=0 updated=0 same=0 failed=0
  managed_files
  (( ${#reply} )) || die "対象ファイルがありません: ${REPO_ROOT}"

  for rel in "${reply[@]}"; do
    if [[ ! -e "${HOME}/${rel}" && ! -L "${HOME}/${rel}" ]]; then
      label=add
    elif same_file "${REPO_ROOT}/${rel}" "${HOME}/${rel}"; then
      (( ++same ))
      continue
    else
      label=update
    fi
    if (( ! DRYRUN )) && ! copy_file "${REPO_ROOT}/${rel}" "${HOME}/${rel}" "$rel"; then
      print -u2 -r -- "  FAILED   ${rel}"
      (( ++failed ))
      continue
    fi
    print -r -- "  ${(r:8:)label} ${rel}"
    if [[ $label == add ]]; then (( ++added )); else (( ++updated )); fi
  done

  print -r -- ""
  print -r -- "deploy: 追加 ${added} / 更新 ${updated} / 変更なし ${same} / 失敗 ${failed}"
  report_backup
  (( failed == 0 ))
}

do_reverse() {
  local rel
  local -a files tracked dirty
  local -i updated=0 added=0 same=0 missing=0 blocked=0 failed=0
  managed_files; files=("${reply[@]}")
  (( ${#files} )) || die "対象ファイルがありません: ${REPO_ROOT}"
  # 追跡中でも許可リスト外のファイル(git add -f した固定ファイル。例:
  # .local/bin/proj-archive)は、$HOME の内容で上書きしない。
  allowed_only "${files[@]}"; tracked=("${reply[@]}")
  uncommitted_files;          dirty=("${reply[@]}")

  for rel in "${tracked[@]}"; do
    if [[ ! -e "${HOME}/${rel}" && ! -L "${HOME}/${rel}" ]]; then
      print -r -- "  missing  ${rel}  (\$HOME に無いため何もしません)"
      (( ++missing ))
    elif same_file "${HOME}/${rel}" "${REPO_ROOT}/${rel}"; then
      (( ++same ))
    elif [[ -L "${HOME}/${rel}" && ! -L "${REPO_ROOT}/${rel}" ]]; then
      # 別の場所(private 側など)を指すリンクを、公開する repo に入れない。
      print -r -- "  link     ${rel}  (\$HOME 側がリンクのため取り込みません)"
    elif (( ! FORCE && ${dirty[(Ie)$rel]} )); then
      print -r -- "  blocked  ${rel}  (repo に未コミットの変更あり)"
      (( ++blocked ))
    elif (( ! DRYRUN )) && ! copy_file "${HOME}/${rel}" "${REPO_ROOT}/${rel}" "repo/${rel}"; then
      print -u2 -r -- "  FAILED   ${rel}"
      (( ++failed ))
    else
      print -r -- "  update   ${rel}"
      (( ++updated ))
    fi
  done

  home_only_files "${files[@]}"
  for rel in "${reply[@]}"; do
    if (( ! ADD_NEW )); then
      print -r -- "  new      ${rel}  (取り込むには --new)"
    elif (( ! DRYRUN )) && ! copy_file "${HOME}/${rel}" "${REPO_ROOT}/${rel}" "repo/${rel}"; then
      print -u2 -r -- "  FAILED   ${rel}"
      (( ++failed ))
    else
      print -r -- "  add      ${rel}"
      (( ++added ))
    fi
  done
  print_removed

  print -r -- ""
  print -r -- "reverse: 追加 ${added} / 更新 ${updated} / 変更なし ${same} / \$HOME に無い ${missing} / 保留 ${blocked} / 失敗 ${failed}"
  report_backup
  (( blocked )) && log_error "保留したファイルは、コミットするか --force を付けて実行し直してください"
  (( updated + added > 0 && ! DRYRUN )) && print -r -- "取り込んだ内容は git diff で確認してからコミットしてください"
  (( failed == 0 && blocked == 0 ))
}

do_rollback() {
  local rel=$1 n=$2 target meta tmp entry dest
  local -a hashes
  [[ $n == <1-> ]] || die "n は 1 以上の整数を指定してください: ${n}"
  rel="${rel#${HOME}/}"
  rel="${rel#${REPO_ROOT}/}"
  rel="${rel#./}"

  managed_files
  (( ${reply[(Ie)$rel]} )) || die "管理しているファイルではありません: ${rel}"
  uncommitted_files
  (( ${reply[(Ie)$rel]} )) && die "未コミットの変更があります。先にコミットするか取り消してください: ${rel}"

  hashes=(${(f)"$(repo_git log --follow --format=%H -- "$rel")"})
  (( ${#hashes} > 1 )) || die "戻せる過去の版がありません: ${rel}"
  (( n < ${#hashes} )) || die "n は 1〜$(( ${#hashes} - 1 )) の範囲で指定してください(${rel} の履歴は ${#hashes} コミット)"
  target=${hashes[$(( n + 1 ))]}
  meta="$(repo_git show -s --format='%h %ad %s' --date=short "$target")"

  if (( DRYRUN )); then
    print -r -- "-- DRY RUN: ${rel} を ${n} 個前の版(${meta})に戻します(何も書き込みません) --"
    return 0
  fi

  # 一時ファイルに取り出してから書き込む(改名前の版などで取り出しに失敗しても、
  # 今のファイルを空にしないため)。
  tmp="$(mktemp)"
  if ! repo_git show "${target}:${rel}" > "$tmp" 2>/dev/null; then
    command rm -f -- "$tmp"
    die "${meta} には ${rel} がありません(改名前の版は戻せません)"
  fi
  # 先頭の 6 桁が種類(120000 = シンボリックリンク、100755 = 実行ファイル)。
  entry="$(repo_git ls-tree "$target" -- "$rel")"
  dest="${REPO_ROOT}/${rel}"
  # 今がリンクなら先に消す(そのまま書くと、リンク先の内容が変わるため)。
  if [[ -L $dest || $entry == 120000* ]]; then
    command rm -f -- "$dest"
  fi
  if [[ $entry == 120000* ]]; then
    ln -s -- "$(<"$tmp")" "$dest"
  else
    cat -- "$tmp" > "$dest"
    [[ $entry != 100755* ]] || chmod +x "$dest"
  fi
  command rm -f -- "$tmp"

  if ! same_file "${REPO_ROOT}/${rel}" "${HOME}/${rel}"; then
    copy_file "${REPO_ROOT}/${rel}" "${HOME}/${rel}" "$rel" || die "\$HOME への反映に失敗しました: ${rel}"
  fi

  if repo_git diff --quiet HEAD -- "$rel"; then
    print -r -- "rollback: ${rel} は ${meta} と同じ内容です(コミットはありません)"
  else
    repo_git commit -q -m "revert(rollback): ${rel} を ${meta} の内容に戻す" -- "$rel"
    print -r -- "✅ rollback: ${rel} を ${meta} の内容に戻し、\$HOME にも反映してコミットしました(push はしていません)"
  fi
  report_backup
}

# deploy はコピーするだけで削除しないため、repo から消したファイルは $HOME に
# 残る。「$HOME にあって repo に無い」では個人のファイルと区別できないので、
# git の履歴で一度削除されたパスだけを対象にする。
#
# 現在の .gitignore に合うパスは対象外にする。誤って追跡し、後から追跡を
# 外した実行時データ(zsh の履歴、認証情報のキャッシュなど)を消さないため。
do_prune() {
  local rel
  local -a candidates=()
  local -i orphan=0 failed=0 kept=0
  (( DRYRUN )) && print -r -- "-- DRY RUN: 削除は行いません --"

  deleted_files
  for rel in "${reply[@]}"; do
    [[ -e "${REPO_ROOT}/${rel}" ]] && continue   # 追加し直した
    [[ -f "${HOME}/${rel}" || -L "${HOME}/${rel}" ]] || continue
    candidates+=("$rel")
  done
  allowed_only "${candidates[@]}"
  kept=$(( ${#candidates} - ${#reply} ))

  for rel in "${reply[@]}"; do
    if (( ! DRYRUN )) && ! { backup "${HOME}/${rel}" "$rel" && command rm -f -- "${HOME}/${rel}" }; then
      print -u2 -r -- "  FAILED   ${rel}"
      (( ++failed ))
      continue
    fi
    print -r -- "  orphan   ${rel}"
    (( ++orphan ))
  done

  (( kept )) && print -r -- "  (.gitignore に合うため対象外: ${kept} 件)"
  if (( DRYRUN )); then
    print -r -- "prune: 削除対象 ${orphan} 件"
  else
    print -r -- "prune: 削除 ${orphan} 件 / 失敗 ${failed} 件"
  fi
  report_backup
  (( failed == 0 ))
}

# ---------------------------------------------------------------------------
# 引数
# ---------------------------------------------------------------------------

# 知らないオプションはエラーにする(-n の打ち間違いで本実行しないため)。
typeset -a args=()
for arg in "$@"; do
  case $arg in
    -n|--dry-run) DRYRUN=1 ;;
    --new)        ADD_NEW=1 ;;
    --force)      FORCE=1 ;;
    -h|--help)    print -r -- "$USAGE"; exit 0 ;;
    -*)           die "不明なオプション: ${arg}"$'\n'"${USAGE}" ;;
    *)            args+=("$arg") ;;
  esac
done
(( ${#args} )) || { print -u2 -r -- "$USAGE"; exit 1 }

readonly command_name="${args[1]}"
args=("${(@)args[2,-1]}")

case $command_name in
  d|deploy|r|reverse|p|prune|status|list)
    (( ${#args} == 0 )) || die "余分な引数があります: ${args[*]}" ;;
  rb|rollback)
    (( ${#args} >= 1 && ${#args} <= 2 )) || die "rollback の引数が正しくありません"$'\n'"${USAGE}" ;;
  *) die "不明なサブコマンド: ${command_name}"$'\n'"${USAGE}" ;;
esac
if (( ADD_NEW || FORCE )) && [[ $command_name != (r|reverse) ]]; then
  die "--new と --force は reverse だけで使えます"
fi

(( DRYRUN )) && [[ $command_name == (d|deploy|r|reverse) ]] \
  && print -r -- "-- DRY RUN: 何も書き込みません --"

case $command_name in
  status)      do_status ;;
  list)        do_list ;;
  d|deploy)    do_deploy ;;
  r|reverse)   do_reverse ;;
  rb|rollback) do_rollback "${args[1]}" "${args[2]:-1}" ;;
  p|prune)     do_prune ;;
esac
