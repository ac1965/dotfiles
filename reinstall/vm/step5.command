#!/bin/zsh
# 予行演習の手順 5(仮想マシン内で実行する)
share="${0:A:h}"
[[ "$(sysctl -n hw.model)" == VirtualMac* ]] || { print -u2 -- "仮想マシンではないため、中止します。"; exit 1 }

cd ~/Projects/dotfiles || exit 1
git pull --ff-only || exit 1
eval "$(/opt/homebrew/bin/brew shellenv)"

# パスワード管理アプリの控えを入力して、アーカイブを復号できるかで確かめる
if ! security find-generic-password -s com.encrypt.aes256gcm -a private-archive >/dev/null 2>&1; then
  print -- "パスワード管理アプリに控えた、private アーカイブのパスフレーズを入力してください。"
  zsh .local/bin/keychain_store.sh private-archive || exit 1
fi
until .local/bin/decrypt ~/Projects/private.tar.xz.enc >/dev/null; do
  print -u2 -- "復号できません。控えた値が違うか、アーカイブが壊れています。入力し直します(中止は Ctrl+C)。"
  zsh .local/bin/keychain_store.sh --force private-archive || exit 1
done
print -- "パスフレーズの控えは正しい値です。"

./bootstrap.zsh --with-private --skip-brew --skip-dotfiles 2>&1 | tee ~/bootstrap-2.log
rc=${pipestatus[1]}
print -- "終了コード: $rc" | tee -a ~/bootstrap-2.log
cp ~/bootstrap-2.log "$share/"

# 後回しにした項目を入れる(手順 5 の後半)
./bootstrap.zsh --later-only 2>&1 | tee ~/bootstrap-3.log
rc=${pipestatus[1]}
print -- "終了コード: $rc" | tee -a ~/bootstrap-3.log
cp ~/bootstrap-3.log "$share/"
