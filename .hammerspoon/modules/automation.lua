-- イベントに応じた自動処理 (キー操作は不要)
local cfg = require("config.settings").automation
local log = require("lib.util").logger("automation")

local M = {}   -- 監視は、この表に保持しないと途中で止まることがある

---------------------------------------------------------------- 音声出力
-- 指定の機器が「新しくつながったとき」だけ切り替える。手で選んだ出力先は変えない
local function connected(name)
  return hs.audiodevice.findOutputByName(name) ~= nil
end

local function switchTo(name)
  local device = hs.audiodevice.findOutputByName(name)
  if device and device:setDefaultOutputDevice() then
    device:setDefaultEffectDevice()
    log.f("出力を切り替えました: %s", name)
    hs.alert.show("出力: " .. name)
  else
    log.wf("出力を切り替えられません: %s", name)
  end
end

local name = cfg.audioDevice
if name then
  local present = connected(name)
  hs.audiodevice.watcher.setCallback(function(event)
    if event ~= "dev#" then return end   -- "dev#" は機器の増減
    local now = connected(name)
    if now and not present then
      -- つながった直後は切り替えに失敗することがあるので、少し待つ
      M.audioTimer = hs.timer.doAfter(1, function() switchTo(name) end)
    end
    present = now
  end)
  hs.audiodevice.watcher.start()
end

---------------------------------------------------------------- 再読み込み
-- 書き間違いのあるファイルを読み込むと全部の機能が止まるので、先に調べる
local function syntaxError(paths)
  for _, path in ipairs(paths) do
    if path:match("%.lua$") and hs.fs.attributes(path) then
      local ok, err = loadfile(path)
      if not ok then return path, err end
    end
  end
end

local changed = {}
local function onChange(paths)
  for _, path in ipairs(paths) do
    if path:match("%.lua$") then changed[path] = true end
  end
  if not next(changed) then return end

  -- 続けて書き換わることがあるので、落ち着いてから 1 回だけ読み込む
  if M.reloadTimer then M.reloadTimer:stop() end
  M.reloadTimer = hs.timer.doAfter(cfg.reloadDelay, function()
    local list = {}
    for path in pairs(changed) do list[#list + 1] = path end
    local bad, err = syntaxError(list)
    if bad then
      -- エラーの文には定型文などの中身が含まれ得るので、ファイル名だけ残す
      local file = bad:match("[^/]+$")
      log.ef("書き間違いがあるため再読み込みしません: %s", file)
      hs.alert.show("再読み込みしません: " .. file .. " に書き間違いがあります", 5)
      return
    end
    hs.reload()
  end)
end

if cfg.autoReload then
  M.pathWatcher = hs.pathwatcher.new(hs.configdir, onChange):start()
end

return M
