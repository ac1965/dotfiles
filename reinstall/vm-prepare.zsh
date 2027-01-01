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
# 仮想マシンから読めるので、予定にないファイル(パスワードのメモなど)があれば知らせる
others=($share/*(ND:t))
others=(${others:#(private.tar.xz.enc|*.command|*.log|.DS_Store)})
(( ${#others} == 0 )) || print -u2 -- "確認: 予定にないファイルがあります。不要なら削除してください: ${others[*]}"
print -- "予行演習が終わったら、仮想マシンをスナップショットの状態に戻し、$share を削除してください(手順は PROCEDURE.md)。"
