#!/bin/zsh
# 予行演習の手順 4(仮想マシン内で実行する)
share="${0:A:h}"
[[ "$(sysctl -n hw.model)" == VirtualMac* ]] || { print -u2 -- "仮想マシンではないため、中止します。"; exit 1 }

# git を使うので、先にコマンドラインデベロッパツールを入れて、終わるまで待つ
if ! xcode-select -p >/dev/null 2>&1; then
  xcode-select --install 2>/dev/null
  print -- "「インストール」を押して、使用許諾に同意してください。終わるまで待ちます(中止は Ctrl+C)。"
  until xcode-select -p >/dev/null 2>&1; do sleep 10; done
fi

mkdir -p ~/Projects
[[ -f ~/Projects/private.tar.xz.enc ]] || cp -p "$share/private.tar.xz.enc" ~/Projects/ || exit 1
[[ -x ~/Projects/dotfiles/bootstrap.zsh ]] || git clone https://github.com/ac1965/dotfiles.git ~/Projects/dotfiles || exit 1
cd ~/Projects/dotfiles || exit 1
# 前の実行で clone が残っていても、最新のスクリプトで実行する
git pull --ff-only || exit 1
./bootstrap.zsh --skip-emacs --skip-later 2>&1 | tee ~/bootstrap-1.log
rc=${pipestatus[1]}
print -- "終了コード: $rc" | tee -a ~/bootstrap-1.log
cp ~/bootstrap-1.log "$share/"
