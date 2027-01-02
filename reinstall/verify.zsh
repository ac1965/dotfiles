#!/usr/bin/env zsh
# verify.zsh — 入れ直した「後」の Mac で、ツールが使えるかを確認します。
#
# 使い方: verify.zsh [--crypto] [REPO_DIR]   (REPO_DIR の既定: ~/Projects/dotfiles)
#   --crypto  暗号化と復号の往復も試します。Keychain に一時的な項目
#             (account=verify-temp-<PID>)を作り、終了時に削除します。
# それ以外の確認は、一時フォルダの中にだけ書き込みます。
# 結果は ~/reinstall-verify-<日時>.log にも残ります。
# 終了コード: 0 = NG なし / 1 = NG あり

set -o nounset -o pipefail

typeset -i CRYPTO=0
REPO="$HOME/Projects/dotfiles"
for a in "$@"; do
  case $a in
    --crypto) CRYPTO=1 ;;
    -h|--help) sed -n '2,9p' $0; exit 99 ;;
    *) REPO=$a ;;
  esac
done
[[ -f $REPO/dotfiles.zsh ]] || { print -u2 -- "リポジトリがありません: $REPO"; exit 1; }

LOG="$HOME/reinstall-verify-$(date +%Y%m%d-%H%M%S).log"
WORK=$(mktemp -d) || exit 1
ACCOUNT="verify-temp-$$"
typeset -i NG=0 MADE_KEY=0
cleanup() {
  (( MADE_KEY )) && security delete-generic-password -s com.encrypt.aes256gcm -a $ACCOUNT >/dev/null 2>&1
  command rm -rf -- "$WORK"
}
trap cleanup EXIT

say()  { print -r -- "$*" | tee -a $LOG }
ok()   { say "OK    $*" }
ng()   { say "NG    $*"; (( NG++ )) }
skip() { say "省略  $*" }
# check <名前> <コマンド...>: 成功なら OK、失敗なら NG と出力の末尾を表示
check() {
  local name=$1 out; shift
  if out=$("$@" 2>&1); then ok "$name"; else ng "$name"; print -r -- "$out" | tail -5 | tee -a $LOG; fi
}

say "== 0. 環境: $(sw_vers -productVersion) $(uname -m) / $(date)"

say $'\n'"== 1. Homebrew と Brewfile"
# 仮想マシン(UTM など)では Apple ID で App Store を使えないので、mas の項目を飛ばす
if [[ "$(sysctl -n hw.model)" == VirtualMac* ]]; then
  export HOMEBREW_BUNDLE_MAS_SKIP="$(sed -nE 's/^mas .*id: ([0-9]+).*/\1/p' "$REPO/Brewfile" | tr '\n' ' ')"
  print -- "  仮想マシンのため、Brewfile の mas の項目は飛ばします"
fi
if command -v brew >/dev/null; then
  ok "brew: $(command -v brew)"
  check "Brewfile をすべて満たしている" env HOMEBREW_NO_AUTO_UPDATE=1 brew bundle check --verbose --no-upgrade --file=$REPO/Brewfile
else
  ng "brew がありません"
fi

say $'\n'"== 2. 新しい zsh から見えるコマンド(.zshenv の PATH)"
for c in brew git jq gh fzf rg pandoc pdftohtml pv gdu xz uv emacs emacsclient \
         encrypt decrypt gen-commit-msg.sh private-archive.zsh claude; do
  if p=$(env -i HOME=$HOME USER=$USER PATH=/usr/bin:/bin:/usr/sbin:/sbin zsh -c "command -v $c" 2>/dev/null); then
    ok "$c -> $p"
  else
    ng "$c が PATH にありません"
  fi
done
errs=$(env -i HOME=$HOME USER=$USER TERM=xterm-256color PATH=/usr/bin:/bin:/usr/sbin:/sbin zsh -i -c exit 2>&1 </dev/null |
  grep -E 'no such file or directory|command not found|parse error')
if [[ -z $errs ]]; then ok "新しい対話シェルの起動でエラーが出ない"
else ng "新しい対話シェルの起動でエラーが出る"; print -r -- "$errs" | head -5 | tee -a $LOG; fi

say $'\n'"== 3. dotfiles の配置が、リポジトリと一致するか"
typeset -a rels diffs
rels=(${(f)"$(zsh $REPO/dotfiles.zsh list 2>/dev/null)"})
for r in $rels; do cmp -s -- $REPO/$r $HOME/$r || diffs+=($r); done
if (( ${#rels} == 0 )); then ng "対象ファイルを 1 件も取得できません"
elif (( ${#diffs} == 0 )); then ok "${#rels} 件すべて一致"
else ng "${#diffs}/${#rels} 件が不一致(private 側の上書きの可能性): ${diffs[*]}"; fi

say $'\n'"== 4. スクリプトの構文"
for f in $REPO/.local/bin/*(.N); do
  h=$(head -1 $f)
  case $h in
    *zsh*)    check "zsh  ${f:t}" zsh -n $f ;;
    *bash*)   check "bash ${f:t}" bash -n $f ;;
    *python*) check "py   ${f:t}" python3 -c 'import sys; compile(open(sys.argv[1],"rb").read(), sys.argv[1], "exec")' $f ;;
    *)        skip "${f:t}(インタプリタを判定できません)" ;;
  esac
done

say $'\n'"== 5. 実際に動かす(一時フォルダと dry-run)"
git init -q $WORK/r && git -C $WORK/r -c user.name=v -c user.email=v@example.invalid -c commit.gpgsign=false commit -q --allow-empty -m init
check "git-bundle-create.zsh で bundle を作成" zsh $REPO/.local/bin/git-bundle-create.zsh -o $WORK/out $WORK/r
print -- '# 見出し\n\n本文\n\n```bash\nls\n```' > $WORK/a.md
check "md2org.sh(dry-run)" $REPO/.local/bin/md2org.sh $WORK/a.md -n
check "proj-archive list" $REPO/.local/bin/proj-archive list
check "dotfiles.zsh prune -n" zsh -c "cd ${(q)REPO} && ./dotfiles.zsh prune -n"
mkdir -p $WORK/p/private && : > $WORK/p/private/x
check "private-archive.zsh(dry-run)" zsh $REPO/.local/bin/private-archive.zsh -d $WORK/p -n

if (( CRYPTO )); then
  print -- "verify-$$" > $WORK/plain; cp $WORK/plain $WORK/orig
  MADE_KEY=1
  if KEYCHAIN_ACCOUNT=$ACCOUNT $REPO/.local/bin/encrypt $WORK/plain >/dev/null 2>&1 \
     && KEYCHAIN_ACCOUNT=$ACCOUNT $REPO/.local/bin/decrypt $WORK/plain.enc 2>/dev/null | cmp -s - $WORK/orig; then
    ok "encrypt → decrypt の往復"
  else
    ng "encrypt → decrypt の往復"
  fi
else
  skip "encrypt/decrypt の往復(--crypto で実行)"
fi

say $'\n'"== 6. private の復元と Emacs"
for p in .gitconfig .ssh .gnupg .local/state/mac-defaults-backup \
         Library/LaunchAgents/com.ac1965.emacs-daemon.plist .emacs.d/.git .emacs.d/init.el; do
  if [[ -e $HOME/$p ]]; then ok "~/$p"; else ng "~/$p がありません"; fi
done
if [[ -x /Applications/Emacs.app/Contents/MacOS/Emacs ]]; then
  check "Emacs の起動と native-comp" /Applications/Emacs.app/Contents/MacOS/Emacs -Q --batch --eval '(unless (native-comp-available-p) (kill-emacs 1))'
else
  ng "/Applications/Emacs.app がありません"
fi
check "Emacs デーモンの応答" emacsclient -e t

if defaults read com.googlecode.iterm2 "Custom Color Presets" 2>/dev/null | grep -qE '^ +"?Untitled"? '; then
  ok "iTerm2 の Color Presets に Untitled が登録されている"
else
  ng "iTerm2 の Color Presets に Untitled がありません(.local/bin/init-setup.zsh を実行)"
fi

say $'\n'"== 7. 手で確認すること(結果を書き込んでください)"
for m in "iTerm2: 起動し、プロンプト(p10k)とフォントが崩れない" \
         "Hammerspoon: アクセシビリティを許可し、Ctrl+Cmd+; のメニューが出る" \
         "Emacs: 日本語入力とフォントが正しい" \
         "Dock / Finder / トラックパッド / キー操作の設定が戻っている" \
         "ssh -T git@github.com と gh auth status が成功する" \
         "gen-commit-msg.sh: ダミーの変更でメッセージが出る(ローカルの Magnitude)"; do
  say "[ ]   $m"
done

say $'\n'"NG: $NG 件 / ログ: $LOG"
(( NG == 0 ))
