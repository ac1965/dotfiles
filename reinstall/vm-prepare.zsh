#!/usr/bin/env zsh
# vm-prepare.zsh — 予行演習の前に、実機で共有ディレクトリ(~/utm-share)を用意します。
# private アーカイブと reinstall/vm/ のスクリプトをコピーし、内容が一致することを確かめます。
set -o nounset -o errexit -o pipefail

src=${0:A:h}/vm
archive=${PROJECTS_DIR:-$HOME/Projects}/private.tar.xz.enc
share=$HOME/utm-share

[[ -f $archive ]] || { print -u2 -- "$archive がありません"; exit 1 }
# 仮想マシンは、IPSW とディスクで約 90GB を使う
free=$(df -g /System/Volumes/Data | awk 'NR==2 {print $4}')
(( free >= 100 )) || { print -u2 -- "空き容量が足りません(${free}GB。100GB 以上が必要です)"; exit 1 }

mkdir -p $share
chmod 700 $share
cp -p $archive $src/*.command $share/
cmp $archive $share/private.tar.xz.enc
print -- "$share を用意しました。"
print -- "予行演習が終わったら、仮想マシンと $share を削除してください。"
