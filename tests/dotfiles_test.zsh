#!/usr/bin/env zsh
# dotfiles_test.zsh — dotfiles.zsh のテスト
#
# 使い方: zsh tests/dotfiles_test.zsh
# 一時フォルダに仮のリポジトリと $HOME を作って確かめます。実際の $HOME には触れません。
# 終了コード: 0 = すべて成功 / 1 = 失敗あり

set -o nounset -o pipefail

readonly SCRIPT="${0:A:h:h}/dotfiles.zsh"
WORK="$(mktemp -d)" || exit 1
trap 'command rm -rf -- "$WORK"' EXIT
export HOME="$WORK/home" GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1
export GIT_AUTHOR_NAME=test GIT_AUTHOR_EMAIL=test@example.invalid
export GIT_COMMITTER_NAME=test GIT_COMMITTER_EMAIL=test@example.invalid
REPO="$WORK/repo"
typeset -i NG=0

# check <名前> <条件のコマンド...>
check() {
  local name=$1; shift
  if "$@"; then print -r -- "OK  $name"; else print -r -- "NG  $name"; (( ++NG )); fi
}
has()  { [[ "$out" == *"$1"* ]] }
is()   { [[ -f "$1" && "$(<"$1")" == "$2" ]] }
run()  { out="$(zsh "$REPO/dotfiles.zsh" "$@" 2>&1)"; rc=$? }
g()    { git -C "$REPO" "$@" }

mkdir -p "$HOME" "$REPO/.config/app"
cp "$SCRIPT" "$REPO/dotfiles.zsh"
print -l -- '*' '!*/' '!/.gitignore' '!/dotfiles.zsh' '!/.vimrc' '!.config/app/*.conf' > "$REPO/.gitignore"
print v1 > "$REPO/.vimrc"
print v1 > "$REPO/.config/app/a b.conf"
print old > "$REPO/.config/app/old.conf"
g init -q && g add -A && g commit -qm init

run deploy -n
check "deploy -n は書き込まない" test ! -e "$HOME/.vimrc"
run deploy --dryrun
check "知らないオプションはエラー" test $rc -ne 0 -a ! -e "$HOME/.vimrc"
run deploy
check "deploy が成功する" test $rc -eq 0
check "空白を含む名前も配置する" is "$HOME/.config/app/a b.conf" v1

print home > "$HOME/.vimrc"
run deploy
check "deploy は repo の内容にする" is "$HOME/.vimrc" v1
check "上書き前の控えが残る" grep -qx home "$HOME"/.local/state/dotfiles/backup/*/.vimrc

print v2 > "$HOME/.vimrc"
print secret > "$HOME/.config/app/token.json"
print new > "$HOME/.config/app/new.conf"
run reverse
check "reverse は変更を取り込む" is "$REPO/.vimrc" v2
check "許可リスト外は取り込まない" test ! -e "$REPO/.config/app/token.json"
check "新しいファイルは一覧に出すだけ" test ! -e "$REPO/.config/app/new.conf"
check "新しいファイルを表示する" has "new      .config/app/new.conf"

print v3 > "$HOME/.vimrc"
run reverse
check "未コミットの変更は保留して失敗" test $rc -ne 0
check "保留したファイルは変えない" is "$REPO/.vimrc" v2
run reverse --force --new
check "--force で上書きする" is "$REPO/.vimrc" v3
check "--new で取り込む" is "$REPO/.config/app/new.conf" new

g add -A && g commit -qm second
run rollback .vimrc -n
check "rollback -n は書き込まない" is "$REPO/.vimrc" v3
print staged > "$REPO/.config/app/old.conf" && g add .config/app/old.conf
run rollback .vimrc
check "rollback が成功する" test $rc -eq 0
check "rollback は repo と HOME を戻す" is "$HOME/.vimrc" v1
check "rollback はほかのステージを commit しない" test "$(g diff --cached --name-only)" = .config/app/old.conf
run rollback .gitignore
check "管理外のファイルは戻さない" test $rc -ne 0
g commit -qm third

g rm -q .config/app/old.conf && g commit -qm remove
run reverse --new
check "削除したファイルは reverse で戻さない" test ! -e "$REPO/.config/app/old.conf"
run prune -n
check "prune -n は削除しない" test -e "$HOME/.config/app/old.conf"
run prune
check "prune は削除する" test ! -e "$HOME/.config/app/old.conf"
check "個人のファイルは残す" test -e "$HOME/.config/app/token.json"

print gone > "$HOME/.config/app/old.conf"
run status
check "削除済みと同じ名前のファイルは removed と表示する" has "removed  .config/app/old.conf"

mv "$REPO/.config/app/new.conf" "$WORK/new.conf.off"
run reverse --new
check "未コミットの削除を reverse で戻さない" test ! -e "$REPO/.config/app/new.conf"
mv "$WORK/new.conf.off" "$REPO/.config/app/new.conf"

print outside > "$WORK/outside"
ln -sf "$WORK/outside" "$HOME/.config/app/new.conf"
run reverse
check "HOME 側のリンクは repo に取り込まない" test ! -L "$REPO/.config/app/new.conf"

# シンボリックリンクの rollback。リンク先の内容は変えず、リンク自体を戻す。
A="$REPO/.config/app/x.conf" B="$REPO/.config/app/y.conf" L="$REPO/.config/app/link.conf"
points_to() { [[ -L "$1" && "$(readlink "$1")" == "$2" ]] }
print X > "$A"; print Y > "$B"; ln -s x.conf "$L"
g add -A && g commit -qm link1
ln -sfn y.conf "$L" && g commit -qam link2
run deploy
run rollback .config/app/link.conf
check "リンクの rollback が成功する" test $rc -eq 0
check "repo のリンクを前の指し先に戻す" points_to "$L" x.conf
check "HOME のリンクも戻す" points_to "$HOME/.config/app/link.conf" x.conf
check "リンク先の内容は変えない" is "$B" Y
check "元のリンク先の内容も変えない" is "$A" X

# 通常のファイルとリンクが入れ替わった履歴
command rm -f "$L" && print plain > "$L" && g commit -qam plain
run rollback .config/app/link.conf
check "通常のファイルからリンクに戻す" points_to "$L" x.conf
check "そのときもリンク先の内容は変えない" is "$A" X
run rollback .config/app/link.conf
check "リンクから通常のファイルに戻す" test ! -L "$L" -a "$(<"$L")" = plain
check "HOME も通常のファイルになる" test ! -L "$HOME/.config/app/link.conf" -a "$(<"$HOME/.config/app/link.conf")" = plain
check "通常のファイルに戻してもリンク先は変えない" is "$A" X

mv "$REPO/.git" "$WORK/git-off"
print keep > "$HOME/.vimrc"
run deploy
check "git が使えないときはコピーしない" test $rc -ne 0 -a "$(<"$HOME/.vimrc")" = keep

print -r -- "失敗: $NG 件"
(( NG == 0 ))
