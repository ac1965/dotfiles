-- クリップボードの履歴と整形
local cfg = require("config.settings").clipboard
local log = require("lib.util").logger("clipboard")

local M = {}

---------------------------------------------------------------- 履歴
local history = {}           -- メモリ上のみ。再読み込みや終了で消える

-- パスワード管理アプリなどが付ける「記録しないで」の目印
local SKIP = {
  ["org.nspasteboard.ConcealedType"] = true,
  ["org.nspasteboard.TransientType"] = true,
}
local function isSecret()
  for _, t in ipairs(hs.pasteboard.contentTypes() or {}) do
    if SKIP[t] then return true end
  end
  return false
end

local function remember(text)
  if not text or text == "" or #text > cfg.maxBytes or isSecret() then return end
  for i = #history, 1, -1 do
    if history[i] == text then table.remove(history, i) end
  end
  table.insert(history, 1, text)
  history[cfg.maxItems + 1] = nil
end

-- モジュールの表に保持しないと、監視が途中で止まることがある
M.watcher = hs.pasteboard.watcher.new(remember)
M.watcher:start()

local function preview(text)
  local line = text:gsub("%s+", " ")
  local n = utf8.len(line)
  if n and n > 80 then line = line:sub(1, utf8.offset(line, 81) - 1) .. "…" end
  return line
end

local historyChooser = hs.chooser.new(function(choice)
  if not choice then return end
  local text = history[choice.index]
  if not text then return end
  hs.pasteboard.setContents(text)
  hs.timer.doAfter(0.2, function() hs.eventtap.keyStroke({"cmd"}, "v") end)
end)

function M.showHistory()
  local choices = {}
  for i, text in ipairs(history) do
    choices[i] = {text = preview(text), subText = #text .. " bytes", index = i}
  end
  historyChooser:choices(choices)
  historyChooser:query("")
  historyChooser:show()
end

---------------------------------------------------------------- 整形
local function trimLines(s)
  s = s:gsub("\r\n?", "\n"):gsub("[ \t]+\n", "\n")
  return (s:gsub("^%s+", ""):gsub("%s+$", ""))
end

-- PDFなどの不要な改行を除く。英単語どうしの間は空白にする
local function joinLines(s)
  s = trimLines(s)
  s = s:gsub("([%w%p])[ \t]*\n[ \t]*%f[%w%p]", "%1 ")
  return (s:gsub("[ \t]*\n[ \t]*", ""))
end

-- 全角の英数字と全角空白を半角にする（かっこ等の記号は変えない）
local function toHalfWidth(s)
  local out = {}
  for _, c in utf8.codes(s) do
    if (c >= 0xFF10 and c <= 0xFF19) or (c >= 0xFF21 and c <= 0xFF3A)
       or (c >= 0xFF41 and c <= 0xFF5A) then
      c = c - 0xFEE0
    elseif c == 0x3000 then
      c = 0x20
    end
    out[#out + 1] = utf8.char(c)
  end
  return table.concat(out)
end

local function quote(s)
  return "> " .. trimLines(s):gsub("\n", "\n> ")
end

local formatters = {
  {text = "前後の空白・行末の空白を削除", fn = trimLines},
  {text = "改行を除いて1段落にする",     fn = joinLines},
  {text = "全角英数字を半角にする",       fn = toHalfWidth},
  {text = "引用記号 > を付ける",          fn = quote},
}

local formatChooser = hs.chooser.new(function(choice)
  if not choice then return end
  local text = hs.pasteboard.readString()
  if not text then return hs.alert.show("テキストがありません") end
  if isSecret() then return hs.alert.show("秘匿指定のため整形しません") end
  hs.pasteboard.setContents(formatters[choice.index].fn(text))
  log.df("整形しました: %s", formatters[choice.index].text)   -- 本文はログに残さない
  hs.alert.show("整形しました。⌘Vで貼り付けできます")
end)

function M.showFormatter()
  local choices = {}
  for i, f in ipairs(formatters) do choices[i] = {text = f.text, index = i} end
  formatChooser:choices(choices)
  formatChooser:show()
end

return M
