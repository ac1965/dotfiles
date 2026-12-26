-- 定型文を一覧から選んで貼り付ける
local log = require("lib.util").logger("snippets")

local M = {}
local LOCAL_FILE = hs.configdir .. "/snippets_local.lua"
local items = {}

-- 共通の定型文に、この Mac だけの定型文 (あれば) を足す
local function load()
  local list = {}
  for _, s in ipairs(require("config.snippets")) do list[#list + 1] = s end
  local file = io.open(LOCAL_FILE, "r")
  if file then
    file:close()
    local ok, extra = pcall(dofile, LOCAL_FILE)
    if ok and type(extra) == "table" then
      for _, s in ipairs(extra) do list[#list + 1] = s end
    else
      -- エラーの文には定型文の中身が含まれ得るので、ログには出さない
      log.e("snippets_local.lua を読み込めません")
      hs.alert.show("snippets_local.lua を読み込めません")
    end
  end
  return list
end

local function textOf(s)
  if s.date then return os.date(s.date) end
  return s.text
end

local chooser = hs.chooser.new(function(choice)
  if not choice then return end
  local item = items[choice.index]
  if not item then return end
  hs.pasteboard.setContents(textOf(item))
  hs.timer.doAfter(0.2, function() hs.eventtap.keyStroke({"cmd"}, "v") end)
end)

function M.show()
  items = load()
  local choices = {}
  for i, s in ipairs(items) do
    choices[i] = { text = s.name, subText = textOf(s), index = i }
  end
  chooser:choices(choices)
  chooser:query("")
  chooser:show()
end

return M
