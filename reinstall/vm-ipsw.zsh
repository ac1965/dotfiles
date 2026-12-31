#!/usr/bin/env zsh
# vm-ipsw.zsh — 仮想マシン用の macOS の復元イメージ(IPSW、約 20GB)を、先にダウンロードします。
# 使い方: vm-ipsw.zsh [-n] [保存先のフォルダ]   (既定は ~/Downloads。-n は確認だけ)
# Apple の配布一覧にある最新版を取得します。途中で止まった場合は、もう一度実行すると続きから始めます。
set -o nounset -o errexit -o pipefail

catalog=https://mesu.apple.com/assets/macos/com_apple_macOSIPSW/com_apple_macOSIPSW.xml
dry=0
[[ ${1:-} == -n ]] && { dry=1; shift }
dir=${1:-$HOME/Downloads}

url=$(curl -fsSL $catalog | grep -oE 'https://updates\.cdn-apple\.com/[^<]*UniversalMac_[^<]*_Restore\.ipsw' | sort -u | tail -1)
[[ -n $url ]] || { print -u2 -- "配布一覧から URL を取得できませんでした"; exit 1 }
file=$dir/${url:t}
size=$(curl -fsSIL $url | awk 'tolower($1)=="content-length:" {n=$2} END {print n+0}')
(( size > 0 )) || { print -u2 -- "大きさを取得できませんでした: $url"; exit 1 }
printf '%s\n大きさ: %.1f GB\n保存先: %s\n' $url $(( size / 1000000000.0 )) $file
(( dry )) && exit 0

if [[ ! -f $file || $(stat -f %z $file) -ne $size ]]; then
  curl -f -L -C - -o $file $url
fi
[[ $(stat -f %z $file) -eq $size ]] || { print -u2 -- "大きさが一致しません。もう一度実行してください。"; exit 1 }
print -- "ダウンロードが終わりました。UTM の作成画面で、IPSW に指定してください: $file"
