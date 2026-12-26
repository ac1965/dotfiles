-- 環境に合わせて変える値 (アプリ名、秒数、上限など) はここに集めます。
return {
  autoLaunch = true,          -- ログイン時に Hammerspoon を自動起動する
  logLevel = "info",          -- "error" "warning" "info" "debug" "verbose"

  leaderTimeout = 3,          -- 呼び出し後、何も押さないと終わるまでの秒数

  -- 呼び出し → A で起動するアプリ。key は押すキー、name は案内に出す名前
  apps = {
    { key = "e", name = "Emacs",   emacs = true },   -- デーモンのフレームを開く
    { key = "s", name = "Safari",  bundleID = "com.apple.Safari" },
    { key = "t", name = "iTerm",   bundleID = "com.googlecode.iterm2" },
    { key = "m", name = "Music",   bundleID = "com.apple.Music" },
  },

  emacs = {
    client = os.getenv("HOME") .. "/.local/bin/emacsclient",
    -- フレームがないときに開くスクリプト (デーモンが止まっていても起動する)
    openScript = os.getenv("HOME") .. "/.local/bin/open-emacs-client.sh",
    bundleID = "org.gnu.Emacs",
  },

  window = {
    step = 0.1,               -- 幅・高さを 1 回で変える量 (画面に対する割合)
    min = 0.2,                -- 幅・高さの下限 (画面に対する割合)
    grid = "6x4",             -- 横6 x 縦4
    -- アプリごとの定位置
    placements = {
      { app = "Emacs",         screen = 1, unit = hs.layout.left50 },
      { app = "Safari",        screen = 1, unit = hs.layout.right50 },
      { app = "Google Chrome", screen = 2, unit = hs.layout.maximized },
    },
  },

  clipboard = {
    maxItems = 50,
    maxBytes = 100000,
  },
}
