#!/bin/zsh
# 予行演習の手順 6(仮想マシン内で実行する)
[[ "$(sysctl -n hw.model)" == VirtualMac* ]] || { print -u2 -- "仮想マシンではないため、中止します。"; exit 1 }

# ビルドやデーモンが作った ~/.emacs.d は名前を変える(消さない)。git の clone なら手を付けない
if [[ -d ~/.emacs.d && ! -L ~/.emacs.d ]]; then
  [[ ! -e ~/.emacs.d/.git ]] || { print -u2 -- "~/.emacs.d は git の clone です。中身を確認してください。"; exit 1 }
  backup=~/.emacs.d.build-$(date +%Y%m%d-%H%M%S)
  print -- "~/.emacs.d の中身: $(ls -A ~/.emacs.d | tr '\n' ' ')"
  mv ~/.emacs.d $backup || exit 1
  print -- "$backup に名前を変えました。"
fi
[[ -d ~/.emacs.d-stable/.git ]] || git clone git@github.com:ac1965/.emacs.d.git ~/.emacs.d-stable || exit 1
[[ -L ~/.emacs.d ]] || ln -s ~/.emacs.d-stable ~/.emacs.d || exit 1
mkdir -p ~/.emacs.d/.var/log
# clone した直後は Org 文書しかないので、tangle して init.el や lisp/ を作る
( cd ~/.emacs.d &&
/Applications/Emacs.app/Contents/MacOS/Emacs -Q --batch --eval '(require (quote ob-tangle))' \
  --eval '(dolist (f (append (list "README.org") (directory-files "org" t "[.]org$"))) (org-babel-tangle-file f))' ) || exit 1
[[ -f ~/.emacs.d/init.el ]] || { print -u2 -- "tangle しても ~/.emacs.d/init.el がありません。"; exit 1 }
print -- "手順 6 が終わりました。ログアウトして、ログインし直してください。"
