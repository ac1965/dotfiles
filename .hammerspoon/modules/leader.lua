-- 呼び出し方式の本体。キーの割り当ては config/keybindings.lua にあります
local timeout = require("config.settings").leaderTimeout

local M = {}

-- modal に、時間切れ・案内表示・Esc を付ける
local function wrap(modal, hintText)
  local idleTimer, hint

  local function restartTimer()
    if idleTimer then idleTimer:stop() end
    idleTimer = hs.timer.doAfter(timeout, function() modal:exit() end)
  end

  function modal:entered()
    hint = hs.alert.show(hintText, true)
    restartTimer()
  end

  function modal:exited()
    if idleTimer then idleTimer:stop() end
    if hint then hs.alert.closeSpecific(hint) end
  end

  modal:bind({}, "escape", function() modal:exit() end)

  local menu = {}

  -- stay が true のキーは、押したあとも続けて操作できる
  function menu.bind(key, fn, stay, keyMods)
    modal:bind(keyMods or {}, key, function()
      if stay then restartTimer() else modal:exit() end
      fn()
    end)
  end

  -- key を押すと、次のキーを待つ下の段に移る
  function menu.submenu(key, subHint)
    local sub = hs.hotkey.modal.new()
    menu.bind(key, function() sub:enter() end)
    return wrap(sub, subHint)
  end

  return menu
end

-- mods と key を押して呼び出す。hintText は呼び出し中に表示する案内
function M.new(mods, key, hintText)
  return wrap(hs.hotkey.modal.new(mods, key), hintText)
end

return M
