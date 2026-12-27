-- Hammerspoon の設定 (~/.hammerspoon/init.lua)
--
-- ウィンドウ操作は「呼び出し方式」。Ctrl + Cmd + ; を 1 回押してから、
-- 次のキーを単独で押す。常に押さえるキーがなく、Emacs のキー操作とも重ならない。
--
--   矢印       左半分 / 右半分 / 上半分 / 下半分 *
--   [ ]        幅を狭くする / 広くする *
--   Shift+[ ]  高さを低くする / 高くする *
--   G / S      グリッドで配置 / 最寄りのマス目へ
--   1 2 3      左から数えたモニターへ送る
--   N          次のモニターへ送る *
--   0          アプリを定位置に並べる
--   A          アプリ起動。続けて E Emacs / S Safari / T iTerm / M Music / C Claude
--   W          デスクトップ 1 で仕事を開く (Safari / iTerm / Emacs の gtd.org)
--   H          デスクトップ 2 で趣味を開く (Music / Emacs の hobby.org)
--              W と H で開いたウィンドウは、画面いっぱいに広げる
--   E          Emacs。続けて A アジェンダ / C キャプチャ / J 日誌 / R org-roam /
--              P プロジェクト / D org の Dired
--   O          音声の出力先を選ぶ
--   P          定型文を選んで貼り付け
--   V          クリップボード履歴
--   T          クリップボード整形
--   R          設定の再読み込み (クリップボード履歴は消えます)
--   Esc        やめる
--
-- * の操作は続けて押せる。3 秒間何も押さないと自動で終わる。
--
-- これとは別に、Ctrl + Cmd + 左右矢印で、隣のデスクトップへ送り、一緒に移る。
--
-- 前提: Hammerspoon にアクセシビリティの許可があること。
-- デスクトップの移動は、Mission Control の「左右の操作スペースに移動」が
-- Ctrl + 矢印のままであること。
--
-- キー操作のほかに、次のことを自動で行います (config/settings.lua の automation)。
--   指定の音声機器がつながったら、出力先にする
--   設定の Lua ファイルが変わったら、再読み込みする (クリップボード履歴は消えます)
--
-- このファイルは読み込みの順番だけを決めます。
--   config/settings.lua     アプリ名、秒数などの値
--   config/keybindings.lua  キーの割り当て
--   modules/                機能ごとの処理
--   lib/                    共通の関数
--
-- エラーは Hammerspoon の Console で確認します。

local settings = require("config.settings")
local util = require("lib.util")

hs.autoLaunch(settings.autoLaunch)

util.safeRequire("modules.automation")

if util.safeRequire("config.keybindings") then
  hs.alert.show("Hammerspoon 設定を読み込みました")
end
