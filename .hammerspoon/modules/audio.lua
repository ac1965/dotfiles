-- 音声の出力先を一覧から選んで切り替える
local log = require("lib.util").logger("audio")

local M = {}

local chooser = hs.chooser.new(function(choice)
  if not choice then return end
  local device = hs.audiodevice.findDeviceByUID(choice.uid)
  if device and device:setDefaultOutputDevice() then
    device:setDefaultEffectDevice()   -- 通知音などの出力先もそろえる
    hs.alert.show("出力: " .. device:name())
  else
    log.ef("切り替えられません: %s", choice.text)
    hs.alert.show("出力先を切り替えられません")
  end
end)

function M.show()
  local current = hs.audiodevice.defaultOutputDevice()
  local choices = {}
  for _, d in ipairs(hs.audiodevice.allOutputDevices()) do
    choices[#choices + 1] = {
      text = d:name(),
      subText = (current and current:uid() == d:uid()) and "使用中" or "",
      uid = d:uid(),
    }
  end
  chooser:choices(choices)
  chooser:query("")
  chooser:show()
end

return M
