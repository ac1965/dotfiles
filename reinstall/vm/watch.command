#!/bin/zsh
# 手順 4 と 5 の進み具合を 5 秒ごとに表示する(仮想マシン内で実行する。中止は Ctrl+C)
[[ "$(sysctl -n hw.model)" == VirtualMac* ]] || { print -u2 -- "仮想マシンではないため、中止します。"; exit 1 }

while true; do
  clear
  log=(~/bootstrap-[123].log(N.om[1]))
  print -- "--- ログ: ${log:-まだありません}  $(date +%H:%M:%S)"
  [[ -n $log ]] && tail -n 8 $log
  print -- "\n--- 動いている処理(経過時間、CPU%)"
  ps -Ao etime,%cpu,comm | grep -E '/(brew|ruby|curl|installer|hdiutil|make|clang|cc1)$|(curl|installer|hdiutil|make|clang|cc1)$' | sort -k2 -rn | head -6
  print -- "\n--- ダウンロード(大きさが増えていれば進んでいます)"
  ls -lhtr ~/Library/Caches/Homebrew/downloads 2>/dev/null | tail -n 3 | awk '{print $5, $NF}'
  sleep 5
done
