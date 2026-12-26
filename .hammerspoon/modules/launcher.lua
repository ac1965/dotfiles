-- アプリの起動と切り替え。起動済みなら前面に出し、二重には起動しない
local settings = require("config.settings")
local log = require("lib.util").logger("launcher")

local M = {}
M.tasks = {}   -- 実行中の hs.task を保持する (保持しないと途中で止まることがある)

local function run(name, path, args, onExit)
  local task = hs.task.new(path, function(code, out, err)
    M.tasks[name] = nil
    onExit(code, out, err)
  end, args)
  if task and task:start() then
    M.tasks[name] = task
  else
    log.ef("実行できません: %s", path)
    hs.alert.show(name .. " を起動できません (Console を確認)")
  end
end

-- デーモンのウィンドウを持たないフレームや子フレームは除いて、1 つ選んで前面に出す
local FOCUS = [[(let ((f (seq-find (lambda (f) (and (display-graphic-p f) (not (frame-parent f)))) (frame-list)))) (when f (select-frame-set-input-focus f) t))]]

local function openEmacs()
  local cfg = settings.emacs
  run("Emacs", cfg.client, { "-e", FOCUS }, function(code, out)
    if code == 0 and out:match("^t") then
      local app = hs.application.applicationsForBundleID(cfg.bundleID)[1]
      if app then app:activate() end
      return
    end
    run("Emacs", cfg.openScript, {}, function(c, _, err)
      if c ~= 0 then
        log.ef("Emacs を開けません: %s", err)
        hs.alert.show("Emacs を開けません (Console を確認)")
      end
    end)
  end)
end

function M.open(app)
  return function()
    if app.emacs then return openEmacs() end
    if not hs.application.launchOrFocusByBundleID(app.bundleID) then
      log.ef("起動できません: %s (%s)", app.name, app.bundleID)
      hs.alert.show(app.name .. " を起動できません")
    end
  end
end

return M
