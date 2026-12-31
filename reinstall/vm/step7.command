#!/bin/zsh
# 予行演習の手順 7(仮想マシン内で実行する。手順 6 の後、ログインし直してから)
share="${0:A:h}"
[[ "$(sysctl -n hw.model)" == VirtualMac* ]] || { print -u2 -- "仮想マシンではないため、中止します。"; exit 1 }

cd ~/Projects/dotfiles || exit 1
git pull --ff-only || exit 1
eval "$(/opt/homebrew/bin/brew shellenv)"
./dotfiles.zsh deploy || exit 1
zsh -i -c 'zsh ~/Projects/dotfiles/reinstall/verify.zsh --crypto'
print -- "終了コード: $?"
cp ~/reinstall-verify-*.log "$share/"
