-- 環境に合わせて変える値 (アプリ名、秒数、上限など) はここに集めます。
local HOME = os.getenv("HOME")
local ORG = HOME .. "/Documents/org"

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
    { key = "c", name = "Claude",  bundleID = "com.anthropic.claudefordesktop" },
  },

  -- 呼び出し → key でまとめて開く。items は上から順に開き、最後のものが前面になる
  --   desktop   : 開くデスクトップの番号 (主モニターの左から数える)
  --   newWindow : 別のデスクトップにしかウィンドウがないとき、ここに新しく作る AppleScript
  --   dir  : そのアプリが起動していないときだけ、このディレクトリを開いて起動する
  --   file : Emacs で開くファイル (なければ、保存したときに作られる)
  workspaces = {
    { key = "w", name = "仕事", desktop = 1, items = {
      { name = "Safari", bundleID = "com.apple.Safari",
        newWindow = 'tell application id "com.apple.Safari" to make new document' },
      { name = "iTerm",  bundleID = "com.googlecode.iterm2", dir = HOME .. "/Projects",
        newWindow = 'tell application id "com.googlecode.iterm2" to create window with default profile' },
      { name = "Emacs",  emacs = true, file = ORG .. "/gtd.org" },
    } },
    { key = "h", name = "趣味", desktop = 2, items = {
      { name = "Music",  bundleID = "com.apple.Music" },
      { name = "Emacs",  emacs = true, file = ORG .. "/hobby.org" },   -- 読書・音楽・ウイスキーの記録
    } },
  },
  workspaceDelay = 1.0,       -- 次のアプリを開くまでの秒数
  spaceSwitchDelay = 0.6,     -- デスクトップを 1 つ移るたびに待つ秒数
  maximizeTries = 20,         -- 最大化するウィンドウが出るのを 0.5 秒おきに確認する回数

  emacs = {
    client = HOME .. "/.local/bin/emacsclient",
    -- フレームがないときに開くスクリプト (デーモンが止まっていても起動する)
    openScript = HOME .. "/.local/bin/open-emacs-client.sh",
    bundleID = "org.gnu.Emacs",
  },

  -- 呼び出し → E で実行する Emacs のコマンド。form は Emacs Lisp の式
  emacsCommands = {
    { key = "a", name = "アジェンダ", form = "(call-interactively 'org-agenda)" },
    { key = "c", name = "キャプチャ", form = "(call-interactively 'org-capture)" },
    { key = "j", name = "日誌",       form = "(call-interactively 'org-journal-new-entry)" },
    { key = "r", name = "org-roam",   form = "(call-interactively 'org-roam-node-find)" },
    { key = "p", name = "プロジェクト", form = "(call-interactively 'project-switch-project)" },
    { key = "d", name = "org の Dired", form = string.format("(dired %q)", ORG) },
  },

  -- イベントに応じた自動処理。使わないものは nil や false にする
  automation = {
    audioDevice = "JPRiDE QUEST",   -- この機器がつながったら出力先にする
    autoReload = true,              -- 設定の Lua ファイルが変わったら再読み込みする
    reloadDelay = 1.0,              -- 変更のあと、再読み込みまで待つ秒数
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
