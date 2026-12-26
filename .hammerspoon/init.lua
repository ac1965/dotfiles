-- ウインドウを隣のデスクトップへ送り、一緒に移る
--   Ctrl + Cmd + 左右矢印
-- タイトルバーを押さえたまま Ctrl + 矢印を押す操作を、自動で行う。
-- 前提: Hammerspoon にアクセシビリティの許可があり、
--       Mission Control の「左右の操作スペースに移動」が Ctrl + 矢印のままであること。

-- ログイン時に Hammerspoon を自動起動する
hs.autoLaunch(true)

local mods = { "ctrl", "cmd" }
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
hs.hotkey.bind(mods, "left", nil, function() moveWindow("left") end)
hs.hotkey.bind(mods, "right", nil, function() moveWindow("right") end)
