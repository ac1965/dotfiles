-- デスクトップ (操作スペース) の切り替えと、ウィンドウがどのデスクトップにあるかの確認
local delay = require("config.settings").spaceSwitchDelay
local log = require("lib.util").logger("spaces")

local M = {}

local function contains(list, value)
  for _, v in ipairs(list or {}) do
    if v == value then return true end
  end
  return false
end

-- 主モニターの n 番目のデスクトップ (全画面表示のアプリは数えない)
local function desktopID(n)
  local i = 0
  for _, id in ipairs(hs.spaces.spacesForScreen(hs.screen.primaryScreen()) or {}) do
    if hs.spaces.spaceType(id) == "user" then
      i = i + 1
      if i == n then return id end
    end
  end
end

local function indexOf(list, value)
  for i, v in ipairs(list) do
    if v == value then return i end
  end
end

-- Ctrl + 左右矢印を 1 回送る (Mission Control の「左右の操作スペースに移動」)
local function step(direction)
  local function post(flags, key, isDown)
    hs.eventtap.event.newKeyEvent(flags, key, isDown):post()
  end
  post({}, hs.keycodes.map.ctrl, true)
  post({ "ctrl", "fn" }, direction, true)
  post({ "ctrl", "fn" }, direction, false)
  post({}, hs.keycodes.map.ctrl, false)
end

-- n 番目のデスクトップに移り、移れたら fn(spaceID) を実行する。移れなければ何も開かない。
-- hs.spaces.gotoSpace はこの macOS で失敗するので、左右矢印で 1 つずつ移る
function M.go(n, fn)
  local function fail(reason)
    log.ef("デスクトップ %d に移れません: %s", n, reason)
    hs.alert.show("デスクトップ " .. n .. " に移れません (Console を確認)")
  end

  local target = desktopID(n)
  if not target then return fail("ありません。Mission Control で追加してください") end

  local screen = hs.screen.primaryScreen()
  local list = hs.spaces.spacesForScreen(screen)   -- 全画面表示も含む左からの順
  local goal = indexOf(list, target)

  local function move(rest)
    local now = hs.spaces.activeSpaceOnScreen(screen)
    if now == target then return fn(target) end
    local from = indexOf(list, now)
    if not from or rest == 0 then return fail("切り替わりませんでした") end
    step(goal > from and "right" or "left")
    M.timer = hs.timer.doAfter(delay, function() move(rest - 1) end)
  end
  move(#list)
end

-- "here": このデスクトップにある / "elsewhere": 別のデスクトップにだけある / "none": ない
function M.whereIs(app, space)
  for _, win in ipairs(app:allWindows()) do
    if win:isStandard() and contains(hs.spaces.windowSpaces(win), space) then return "here" end
  end
  -- allWindows には別のデスクトップのウィンドウが出ないことがあるので、全体の一覧も調べる
  for _, info in ipairs(hs.window.list(true) or {}) do
    local b = info.kCGWindowBounds
    if info.kCGWindowOwnerPID == app:pid() and info.kCGWindowLayer == 0
       and b and b.Width > 200 and b.Height > 200 then
      local list = hs.spaces.windowSpaces(info.kCGWindowNumber)
      if list and #list > 0 then
        return contains(list, space) and "here" or "elsewhere"
      end
    end
  end
  return "none"
end

return M
