#!/bin/zsh
# うまくいかないときの調査(仮想マシン内で実行する。鍵やファイルの中身は出力しない)
share="${0:A:h}"
[[ "$(sysctl -n hw.model)" == VirtualMac* ]] || { print -u2 -- "仮想マシンではないため、中止します。"; exit 1 }
[[ -x /opt/homebrew/bin/brew ]] && eval "$(/opt/homebrew/bin/brew shellenv)"
cd ~/Projects/dotfiles || exit 1
rm -f ~/ssh-debug.log
print -- "--- GitHub に接続します。パスフレーズを聞かれたら入力してください。"
ssh -E ~/ssh-debug.log -v -T git@github.com
{
  print -- "--- ~/Projects"; ls -la ~/Projects
  print -- "--- disk"; df -h /System/Volumes/Data
  print -- "--- tools"; which -a openssl tar xz; openssl version
  print -- "--- emacs"; ls -ld ~/.emacs.d ~/.emacs.d-stable; ls -l ~/.local/bin/emacs*
  print -- "--- daemon"; launchctl print gui/$UID/com.ac1965.emacs-daemon 2>&1 | grep -E 'state =|pid =|last exit|Could not'
  ~/.local/bin/emacsclient -e t 2>&1 | head -2
  print -- "--- ssh"; grep -E 'Offering public key|Server accepts|Authenticated to|Permission denied' ~/ssh-debug.log
  print -- "--- dotfiles の差分"
  for f in .Brewfile .config/zsh/.zshrc.d/aliases.zsh .config/zsh/.zsh_plugins.zsh .local/bin/decrypt Brewfile; do
    cmp -s $f ~/$f && print "same $f" || print "DIFF $f"
  done
} 2>&1 | tee ~/diag.log
cp ~/diag.log "$share/"
