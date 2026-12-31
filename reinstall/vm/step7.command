#!/bin/zsh
# 予行演習の手順 7(仮想マシン内で実行する。手順 6 の後、ログインし直してから)
share="${0:A:h}"
[[ "$(sysctl -n hw.model)" == VirtualMac* ]] || { print -u2 -- "仮想マシンではないため、中止します。"; exit 1 }

cd ~/Projects/dotfiles || exit 1
git pull --ff-only || exit 1
eval "$(/opt/homebrew/bin/brew shellenv)"
./dotfiles.zsh deploy || exit 1
# App Store にサインインできないので、mas の項目は飛ばす
export HOMEBREW_BUNDLE_MAS_SKIP="$(sed -nE 's/^mas .*id: ([0-9]+).*/\1/p' ~/Projects/dotfiles/Brewfile | tr '\n' ' ')"
if ! launchctl print gui/$UID/com.ac1965.emacs-daemon >/dev/null 2>&1; then
  print -u2 -- "Emacs デーモンが未登録です。ログアウトしてログインし直し、2〜3 分待ってから実行してください。"
  exit 1
fi
zsh -i -c 'zsh ~/Projects/dotfiles/reinstall/verify.zsh --crypto'
print -- "終了コード: $?"
cp ~/reinstall-verify-*.log "$share/"
