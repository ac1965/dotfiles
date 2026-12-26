-- ウィンドウの配置、大きさ、モニターとデスクトップの移動
local cfg = require("config.settings").window
local withWindow = require("lib.util").withWindow
local log = require("lib.util").logger("window")

local M = {}

hs.window.animationDuration = 0

---------------------------------------------------------------- 半分配置
local halves = {
  left  = {x = 0,   y = 0,   w = 0.5, h = 1},
  right = {x = 0.5, y = 0,   w = 0.5, h = 1},
  up    = {x = 0,   y = 0,   w = 1,   h = 0.5},
  down  = {x = 0,   y = 0.5, w = 1,   h = 0.5},
}
function M.half(side)
  return withWindow(function(win) win:moveToUnit(halves[side]) end)
end

---------------------------------------------------------------- 幅と高さをずらす
-- pos, size は、幅なら "x", "w"、高さなら "y", "h"
local function resize(pos, size, dir)
  return withWindow(function(win)
    local f, s = win:frame(), win:screen():frame()
    local last = s[pos] + s[size]   -- 画面の右端または下端
    -- 右端(下端)に接している窓は、その端を固定して反対側を伸び縮みさせる
    local anchorLast = math.abs((f[pos] + f[size]) - last) < 10
                       and math.abs(f[pos] - s[pos]) >= 10
    f[size] = math.max(s[size] * cfg.min, math.min(s[size], f[size] + dir * s[size] * cfg.step))
    if anchorLast or f[pos] + f[size] > last then f[pos] = last - f[size] end
    win:setFrame(f)
  end)
end
function M.width(dir)  return resize("x", "w", dir) end
function M.height(dir) return resize("y", "h", dir) end

---------------------------------------------------------------- グリッド
hs.grid.setGrid(cfg.grid)
hs.grid.setMargins({0, 0})
function M.showGrid() hs.grid.show() end                                  -- マス目を選んで配置
M.snap = withWindow(function(win) hs.grid.snap(win) end)                  -- 最寄りのマス目へ

---------------------------------------------------------------- モニター
-- 左から順に 1, 2, 3
local function screensByX()
  local list = hs.screen.allScreens()
  table.sort(list, function(a, b) return a:frame().x < b:frame().x end)
  return list
end

function M.toScreen(i)
  return withWindow(function(win)
    local scr = screensByX()[i]
    if scr then win:moveToScreen(scr, false, true)
    else hs.alert.show("モニター" .. i .. "はありません") end
  end)
end

M.toNextScreen = withWindow(function(win)
  win:moveToScreen(win:screen():next(), false, true)
end)

---------------------------------------------------------------- 定位置
function M.applyPlacements()
  local screens, layout = screensByX(), {}
  for _, p in ipairs(cfg.placements) do
    local scr = screens[p.screen] or hs.screen.primaryScreen()
    if hs.application.get(p.app) then
      table.insert(layout, {p.app, nil, scr, p.unit, nil, nil})
    end
  end
  hs.layout.apply(layout)
end

---------------------------------------------------------------- デスクトップ
-- タイトルバーを押さえたまま Ctrl + 矢印を押す操作を、自動で行う
local busy = false

local function postKey(flags, key, isDown)
  hs.eventtap.event.newKeyEvent(flags, key, isDown):post()
end

function M.toSpace(direction)
  if busy then return end

  local win = hs.window.focusedWindow()
  if not win or win:isFullScreen() then
    log.w("移動できるウインドウがありません")
    hs.alert.show("移動できるウインドウがありません")
    return
  end

  -- ズームボタンの少し右を、タイトルバーをつかむ位置にする
  local button = win:zoomButtonRect()
  if not button or button.w == 0 then
    log.wf("タイトルバーをつかめません: %s", win:application():name())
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

return M
