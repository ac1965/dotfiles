#!/bin/zsh
# 予行演習の手順 5(仮想マシン内で実行する)
share="${0:A:h}"
[[ "$(sysctl -n hw.model)" == VirtualMac* ]] || { print -u2 -- "仮想マシンではないため、中止します。"; exit 1 }

cd ~/Projects/dotfiles || exit 1
git pull --ff-only || exit 1
eval "$(/opt/homebrew/bin/brew shellenv)"

if security find-generic-password -s com.encrypt.aes256gcm -a private-archive >/dev/null 2>&1; then
  print -- "パスフレーズは登録済みです。"
else
  print -- "private アーカイブのパスフレーズを登録します。"
  zsh .local/bin/keychain_store.sh private-archive || exit 1
fi

./bootstrap.zsh --with-private --skip-brew --skip-dotfiles 2>&1 | tee ~/bootstrap-2.log
rc=${pipestatus[1]}
print -- "終了コード: $rc" | tee -a ~/bootstrap-2.log
cp ~/bootstrap-2.log "$share/"
