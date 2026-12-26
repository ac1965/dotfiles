-- キーの割り当てはすべてこのファイルに書きます。
local util = require("lib.util")
local Leader = util.safeRequire("modules.leader")
local window = util.safeRequire("modules.window")
local clipboard = util.safeRequire("modules.clipboard")
local launcher = util.safeRequire("modules.launcher")
local snippets = util.safeRequire("modules.snippets")
local audio = util.safeRequire("modules.audio")

local leader = Leader.new({ "ctrl", "cmd" }, ";",
  "矢印 [ ] ⇧[ ] 配置 / G S / 1 2 3 N / 0 / V T P / A / W H / E O / R / Esc")

-- 読み込みに失敗したモジュールのキーは割り当てない
if window then
  for _, side in ipairs({ "left", "right", "up", "down" }) do
    leader.bind(side, window.half(side), true)
  end
  leader.bind("[", window.width(-1), true)
  leader.bind("]", window.width(1), true)
  leader.bind("[", window.height(-1), true, { "shift" })
  leader.bind("]", window.height(1), true, { "shift" })
  leader.bind("g", window.showGrid)
  leader.bind("s", window.snap)
  for i = 1, 3 do leader.bind(tostring(i), window.toScreen(i)) end
  leader.bind("n", window.toNextScreen, true)
  leader.bind("0", window.applyPlacements)

  -- 呼び出しを使わないキー。押している修飾キーが混ざらないよう、離したときに実行する
  for _, side in ipairs({ "left", "right" }) do
    hs.hotkey.bind({ "ctrl", "cmd" }, side, nil, function() window.toSpace(side) end)
  end
end

if clipboard then
  leader.bind("v", clipboard.showHistory)
  leader.bind("t", clipboard.showFormatter)
end

if snippets then
  leader.bind("p", snippets.show)
end

if audio then
  leader.bind("o", audio.show)
end

-- 下の段を作る。entries の key を押すと action(entry) の関数を実行する
local function submenu(key, entries, action)
  local names = {}
  for _, e in ipairs(entries) do
    names[#names + 1] = e.key:upper() .. " " .. e.name
  end
  local menu = leader.submenu(key, table.concat(names, " / ") .. " / Esc")
  for _, e in ipairs(entries) do menu.bind(e.key, action(e)) end
end

if launcher then
  local settings = require("config.settings")
  submenu("a", settings.apps, launcher.open)
  submenu("e", settings.emacsCommands, function(c) return launcher.emacs(c.form) end)

  for _, ws in ipairs(settings.workspaces) do
    leader.bind(ws.key, launcher.openWorkspace(ws))
  end
end

leader.bind("r", hs.reload)
