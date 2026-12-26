-- 呼び出し方式の本体。キーの割り当ては config/keybindings.lua にあります
local timeout = require("config.settings").leaderTimeout

local M = {}

-- mods と key を押して呼び出す。hintText は呼び出し中に表示する案内
function M.new(mods, key, hintText)
  local modal = hs.hotkey.modal.new(mods, key)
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

  local leader = {}

  -- stay が true のキーは、押したあとも続けて操作できる
  function leader.bind(key, fn, stay, keyMods)
    modal:bind(keyMods or {}, key, function()
      if stay then restartTimer() else modal:exit() end
      fn()
    end)
  end

  return leader
end

return M
