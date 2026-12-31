#!/bin/zsh
# 予行演習の手順 6(仮想マシン内で実行する)
[[ "$(sysctl -n hw.model)" == VirtualMac* ]] || { print -u2 -- "仮想マシンではないため、中止します。"; exit 1 }

# ビルドで作られた ~/.emacs.d(eln-cache だけ)は名前を変える
if [[ -d ~/.emacs.d && ! -L ~/.emacs.d ]]; then
  [[ "$(ls -A ~/.emacs.d)" == eln-cache ]] || { print -u2 -- "~/.emacs.d の中身を確認してください。"; exit 1 }
  mv ~/.emacs.d ~/.emacs.d.build || exit 1
fi
[[ -d ~/.emacs.d-stable/.git ]] || git clone git@github.com:ac1965/.emacs.d.git ~/.emacs.d-stable || exit 1
[[ -L ~/.emacs.d ]] || ln -s ~/.emacs.d-stable ~/.emacs.d || exit 1
mkdir -p ~/.emacs.d/.var/log
print -- "手順 6 が終わりました。ログアウトして、ログインし直してください。"
