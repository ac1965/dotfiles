-- 各モジュールで共通に使う小さな関数
local settings = require("config.settings")

local M = {}

-- ログは Hammerspoon の Console に出ます (メニューバーのアイコン → Console)
function M.logger(name)
  return hs.logger.new(name, settings.logLevel)
end

local log = M.logger("util")

-- 読み込みに失敗してもほかの機能は動くように、原因をログに残して nil を返す
function M.safeRequire(name)
  local ok, result = xpcall(require, debug.traceback, name)
  if ok then
    log.df("読み込みました: %s", name)
    return result
  end
  log.ef("読み込みに失敗しました: %s\n%s", name, result)
  hs.alert.show(name .. " を読み込めません (Console を確認)", 5)
  return nil
end

-- 対象のウィンドウがあるときだけ fn(win) を実行する関数を作る
function M.withWindow(fn)
  return function()
    local win = hs.window.focusedWindow()
    if win then fn(win) else hs.alert.show("対象ウィンドウがありません") end
  end
end

return M
