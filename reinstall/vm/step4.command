#!/bin/zsh
# 予行演習の手順 4(仮想マシン内で実行する)
share="${0:A:h}"
[[ "$(sysctl -n hw.model)" == VirtualMac* ]] || { print -u2 -- "仮想マシンではないため、中止します。"; exit 1 }

mkdir -p ~/Projects
[[ -f ~/Projects/private.tar.xz.enc ]] || cp -p "$share/private.tar.xz.enc" ~/Projects/ || exit 1
[[ -x ~/Projects/dotfiles/bootstrap.zsh ]] || git clone https://github.com/ac1965/dotfiles.git ~/Projects/dotfiles || exit 1
cd ~/Projects/dotfiles || exit 1
./bootstrap.zsh --skip-emacs 2>&1 | tee ~/bootstrap-1.log
rc=${pipestatus[1]}
print -- "終了コード: $rc" | tee -a ~/bootstrap-1.log
cp ~/bootstrap-1.log "$share/"
