#!/usr/bin/env zsh
# preflight.zsh — 消去する「前」の Mac で実行する確認。何も変更しません。
#
# 使い方: preflight.zsh [PROJECTS_DIR]   (既定: ~/Projects)
# 終了コード: 0 = NG なし / 1 = NG あり

set -o nounset -o pipefail

PROJECTS="${1:-$HOME/Projects}"
ARCHIVE="$PROJECTS/private.tar.xz.enc"
typeset -i NG=0

ok()   { print -r -- "OK    $*" }
ng()   { print -r -- "NG    $*"; (( NG++ )) }
warn() { print -r -- "確認  $*" }

print -- "== 1. Git リポジトリの未保存の作業(消去すると失われます)"
typeset -i found=0
while IFS= read -r -d '' g; do
  d=${g:h}
  dirty=$(git -C $d status --porcelain 2>/dev/null | wc -l | tr -d ' ')
  unpushed=$(git -C $d log --branches --not --remotes --oneline 2>/dev/null | wc -l | tr -d ' ')
  stash=$(git -C $d stash list 2>/dev/null | wc -l | tr -d ' ')
  if [[ $dirty$unpushed$stash != 000 ]]; then
    ng "$d  未コミット=$dirty 未push=$unpushed stash=$stash"; found=1
  fi
done < <(
  find "$PROJECTS" -maxdepth 4 -name .git -print0 2>/dev/null
  for e in $HOME/.emacs.d-*(N/); do [[ -e $e/.git ]] && printf '%s\0' $e/.git; done
)
(( found )) || ok "未保存の作業はありません"

print -- "\n== 2. private アーカイブ"
if [[ ! -f $ARCHIVE ]]; then
  ng "$ARCHIVE がありません"
else
  ok "$(ls -lh $ARCHIVE | awk '{print $5, $6, $7, $8}')  $ARCHIVE"
  list=$(mktemp)
  if decrypt "$ARCHIVE" | tar -tJf - >$list 2>/dev/null; then
    ok "復号と一覧の取得に成功しました"
    for p in private/dotfiles.zsh private/.ssh private/.gitconfig private/.gnupg \
             private/.local/state/mac-defaults-backup \
             private/Library/LaunchAgents/com.ac1965.emacs-daemon.plist; do
      if grep -q -- "^$p" $list; then ok "含まれています: $p"; else ng "含まれていません: $p"; fi
    done
    # 公開の dotfiles で管理するファイルが private にもあると、復元で古い内容に戻る
    if grep -q -- '^private/\.zshrc\.d/' $list; then
      ng "private/.zshrc.d があります(公開の .config/zsh/.zshrc.d を上書きします)"
    fi
  else
    ng "復号または展開の確認に失敗しました"
  fi
  command rm -f -- $list
  print -- "SHA-256(コピー先でも同じ値になることを確認してください):"
  shasum -a 256 "$ARCHIVE"
fi

print -- "\n== 3. パスワードマネージャーの控えが正しいか"
if [[ -t 0 ]]; then
  read -rs "pp?パスワードマネージャーのパスフレーズを貼り付けて Enter: "; print
  cur=$(security find-generic-password -s com.encrypt.aes256gcm -a private-archive -w 2>/dev/null)
  if [[ -n $pp && $pp == "$cur" ]]; then ok "Keychain の値と一致します"; else ng "Keychain の値と一致しません"; fi
  unset pp cur
else
  warn "対話端末ではないため省略しました"
fi

print -- "\n== 4. Brewfile に無いアプリ(入れ直されません)"
if command -v brew >/dev/null; then
  repo="$PROJECTS/dotfiles"
  comm -23 <(HOMEBREW_NO_AUTO_UPDATE=1 brew list --cask 2>/dev/null | sort) \
           <(sed -nE 's/^cask "([^"]*\/)?([^"\/]*)".*/\2/p' $repo/Brewfile | sort) | sed 's/^/確認  cask: /'
fi

# Brewfile.later の名前が Brewfile にないと、後回しにできない
missing=()
while read -r line; do
  grep -qF -- "$line" $repo/Brewfile || missing+=($line)
done < <(sed -nE 's/^((brew|cask) "[^"]+").*/\1/p' $repo/Brewfile.later)
if (( ${#missing} )); then
  ng "Brewfile.later に、Brewfile にない項目があります: ${(j:、:)missing}"
else
  ok "Brewfile.later の項目はすべて Brewfile にあります"
fi

# aider は bootstrap.zsh が Python の版を指定して入れる。Brewfile にあると、
# 新しい Mac で brew bundle が失敗する(.zshenv の指定がないシェルで brew bundle dump を実行すると行が戻る)
if grep -q '^uv "aider-chat"' $PROJECTS/dotfiles/Brewfile; then
  ng 'Brewfile に uv "aider-chat" の行があります。削除してください'
else
  ok "Brewfile に aider-chat の行はありません"
fi

print -- "\n== 5. フルバックアップ(Time Machine)"
if latest=$(tmutil latestbackup 2>/dev/null) && [[ $latest =~ '([0-9]{4}-[0-9]{2}-[0-9]{2}-[0-9]{6})' ]]; then
  stamp=$match[1]
  age=$(( $(date +%s) - $(date -j -f %Y-%m-%d-%H%M%S $stamp +%s) ))
  if (( age < 86400 )); then ok "直近のバックアップ: $stamp"; else ng "直近のバックアップが 24 時間より前です: $stamp"; fi
else
  ng "バックアップを確認できません(未設定、ディスク未接続、またはフルディスクアクセスがありません)"
fi

print -- "\n== 6. 手で確認すること"
warn "Time Machine からファイルを 1 つ復元できた"
warn "private.tar.xz.enc と bundle を、外付けディスクなど Mac の外にコピーした"
warn "iCloud Drive の同期が完了している(bundles / proj-archive)"
warn "Apple ID と 2 段階認証の手段、有料アプリのライセンスがある"
warn "Git に無いデータ(書類・写真・仮想マシン・DB・Docker ボリューム)を退避した"

print -- "\nNG: $NG 件"
(( NG == 0 ))
