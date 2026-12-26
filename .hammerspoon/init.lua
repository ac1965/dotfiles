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
--   V          クリップボード履歴
--   T          クリップボード整形
--   Esc        やめる
--
-- * の操作は続けて押せる。3 秒間何も押さないと自動で終わる。
--
-- これとは別に、Ctrl + Cmd + 左右矢印で、隣のデスクトップへ送り、一緒に移る。
--
-- 前提: Hammerspoon にアクセシビリティの許可があること。
-- デスクトップの移動は、Mission Control の「左右の操作スペースに移動」が
-- Ctrl + 矢印のままであること。

-- ログイン時に Hammerspoon を自動起動する
hs.autoLaunch(true)

hs.window.animationDuration = 0

local function withWindow(fn)
  return function()
    local win = hs.window.focusedWindow()
    if win then fn(win) else hs.alert.show("対象ウィンドウがありません") end
  end
end

---------------------------------------------------------------- 呼び出し
local TIMEOUT = 3   -- 何も押さないと終わるまでの秒数
local leader = hs.hotkey.modal.new({ "ctrl", "cmd" }, ";")
local idleTimer, hint

local function restartTimer()
  if idleTimer then idleTimer:stop() end
  idleTimer = hs.timer.doAfter(TIMEOUT, function() leader:exit() end)
end

function leader:entered()
  hint = hs.alert.show("矢印 [ ] ⇧[ ] 配置 / G S / 1 2 3 N / 0 / V T / Esc", true)
  restartTimer()
end

function leader:exited()
  if idleTimer then idleTimer:stop() end
  if hint then hs.alert.closeSpecific(hint) end
end

-- stay が true のキーは、押したあとも続けて操作できる
local function bindKey(key, fn, stay, mods)
  leader:bind(mods or {}, key, function()
    if stay then restartTimer() else leader:exit() end
    fn()
  end)
end

leader:bind({}, "escape", function() leader:exit() end)

---------------------------------------------------------------- 半分配置
local halves = {
  left  = {0,   0,   0.5, 1},
  right = {0.5, 0,   0.5, 1},
  up    = {0,   0,   1,   0.5},
  down  = {0,   0.5, 1,   0.5},
}
for key, u in pairs(halves) do
  bindKey(key, withWindow(function(win)
    win:moveToUnit({x = u[1], y = u[2], w = u[3], h = u[4]})
  end), true)
end

---------------------------------------------------------------- 幅と高さをずらす
local STEP, MIN = 0.1, 0.2   -- 画面の幅・高さに対する割合

-- pos, size は、幅なら "x", "w"、高さなら "y", "h"
local function resize(pos, size, dir)
  return withWindow(function(win)
    local f, s = win:frame(), win:screen():frame()
    local last = s[pos] + s[size]   -- 画面の右端または下端
    -- 右端(下端)に接している窓は、その端を固定して反対側を伸び縮みさせる
    local anchorLast = math.abs((f[pos] + f[size]) - last) < 10
                       and math.abs(f[pos] - s[pos]) >= 10
    f[size] = math.max(s[size] * MIN, math.min(s[size], f[size] + dir * s[size] * STEP))
    if anchorLast or f[pos] + f[size] > last then f[pos] = last - f[size] end
    win:setFrame(f)
  end)
end
bindKey("[", resize("x", "w", -1), true)
bindKey("]", resize("x", "w", 1), true)
bindKey("[", resize("y", "h", -1), true, { "shift" })
bindKey("]", resize("y", "h", 1), true, { "shift" })

---------------------------------------------------------------- グリッド
hs.grid.setGrid("6x4")       -- 横6 x 縦4
hs.grid.setMargins({0, 0})
bindKey("g", function() hs.grid.show() end)          -- マス目を選んで配置
bindKey("s", withWindow(function(win) hs.grid.snap(win) end)) -- 最寄りのマス目へ

---------------------------------------------------------------- モニター
-- 左から順に 1, 2, 3
local function screensByX()
  local list = hs.screen.allScreens()
  table.sort(list, function(a, b) return a:frame().x < b:frame().x end)
  return list
end

for i = 1, 3 do
  bindKey(tostring(i), withWindow(function(win)
    local scr = screensByX()[i]
    if scr then win:moveToScreen(scr, false, true)
    else hs.alert.show("モニター" .. i .. "はありません") end
  end))
end
bindKey("n", withWindow(function(win)
  win:moveToScreen(win:screen():next(), false, true)
end), true)

-- アプリごとの定位置。{アプリ名, モニター番号, 位置} を自分の環境に合わせて編集
local placements = {
  {"Emacs",         1, hs.layout.left50},
  {"Safari",        1, hs.layout.right50},
  {"Google Chrome", 2, hs.layout.maximized},
}
bindKey("0", function()
  local screens, layout = screensByX(), {}
  for _, p in ipairs(placements) do
    local scr = screens[p[2]] or hs.screen.primaryScreen()
    if hs.application.get(p[1]) then
      table.insert(layout, {p[1], nil, scr, p[3], nil, nil})
    end
  end
  hs.layout.apply(layout)
end)

---------------------------------------------------------------- デスクトップ
-- タイトルバーを押さえたまま Ctrl + 矢印を押す操作を、自動で行う
local spaceMods = { "ctrl", "cmd" }
local busy = false

local function postKey(flags, key, isDown)
  hs.eventtap.event.newKeyEvent(flags, key, isDown):post()
end

local function moveWindow(direction)
  if busy then return end

  local win = hs.window.focusedWindow()
  if not win or win:isFullScreen() then
    hs.alert.show("移動できるウインドウがありません")
    return
  end

  -- ズームボタンの少し右を、タイトルバーをつかむ位置にする
  local button = win:zoomButtonRect()
  if not button or button.w == 0 then
    hs.alert.show("このウインドウはタイトルバーをつかめません")
    return
  end
  local grab = { x = button.x + button.w + 5, y = button.y + button.h / 2 }
  local original = hs.mouse.absolutePosition()
  local types = hs.eventtap.event.types

  busy = true
  hs.eventtap.event.newMouseEvent(types.leftMouseDown, grab):setFlags({}):post()

  hs.timer.doAfter(0.15, function()
    postKey({}, hs.keycodes.map.ctrl, true)
    postKey({ "ctrl", "fn" }, direction, true)
    postKey({ "ctrl", "fn" }, direction, false)
    postKey({}, hs.keycodes.map.ctrl, false)

    hs.timer.doAfter(0.5, function()
      hs.eventtap.event.newMouseEvent(types.leftMouseUp, grab):setFlags({}):post()
      hs.mouse.absolutePosition(original)
      busy = false
    end)
  end)
end

-- 押している修飾キーが混ざらないよう、キーを離したときに実行する
hs.hotkey.bind(spaceMods, "left", nil, function() moveWindow("left") end)
hs.hotkey.bind(spaceMods, "right", nil, function() moveWindow("right") end)

---------------------------------------------------------------- クリップボード履歴
local MAX_ITEMS, MAX_BYTES = 50, 100000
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
  if not text or text == "" or #text > MAX_BYTES or isSecret() then return end
  for i = #history, 1, -1 do
    if history[i] == text then table.remove(history, i) end
  end
  table.insert(history, 1, text)
  history[MAX_ITEMS + 1] = nil
end

-- グローバル変数に保持しないと、監視が途中で止まることがある
clipWatcher = hs.pasteboard.watcher.new(remember)
clipWatcher:start()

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

bindKey("v", function()
  local choices = {}
  for i, text in ipairs(history) do
    choices[i] = {text = preview(text), subText = #text .. " bytes", index = i}
  end
  historyChooser:choices(choices)
  historyChooser:query("")
  historyChooser:show()
end)

---------------------------------------------------------------- クリップボード整形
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
  hs.alert.show("整形しました。⌘Vで貼り付けできます")
end)

bindKey("t", function()
  local choices = {}
  for i, f in ipairs(formatters) do choices[i] = {text = f.text, index = i} end
  formatChooser:choices(choices)
  formatChooser:show()
end)

hs.alert.show("Hammerspoon 設定を読み込みました")
