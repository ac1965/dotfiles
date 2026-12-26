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
local FOCUS = [[(let ((f (seq-find (lambda (f) (and (display-graphic-p f) (not (frame-parent f)))) (frame-list)))) (when f (select-frame-set-input-focus f) %s t))]]

-- file があれば、前面に出したフレームでそのファイルを開く
local function focusForm(file)
  if not file then return FOCUS:format("") end
  local quoted = file:gsub("\\", "\\\\"):gsub('"', '\\"')
  return FOCUS:format(('(with-selected-window (frame-selected-window f) (find-file "%s")) '):format(quoted))
end

local function openEmacs(file)
  local cfg = settings.emacs
  run("Emacs", cfg.client, { "-e", focusForm(file) }, function(code, out)
    if code == 0 and out:match("^t") then
      local app = hs.application.applicationsForBundleID(cfg.bundleID)[1]
      if app then app:activate() end
      return
    end
    run("Emacs", cfg.openScript, { file }, function(c, _, err)
      if c ~= 0 then
        log.ef("Emacs を開けません: %s", err)
        hs.alert.show("Emacs を開けません (Console を確認)")
      end
    end)
  end)
end

function M.open(app)
  return function()
    if app.emacs then return openEmacs(app.file) end
    if app.dir and not hs.application.get(app.bundleID) then
      return run(app.name, "/usr/bin/open", { "-b", app.bundleID, app.dir }, function(code, _, err)
        if code ~= 0 then
          log.ef("起動できません: %s\n%s", app.name, err)
          hs.alert.show(app.name .. " を起動できません")
        end
      end)
    end
    if not hs.application.launchOrFocusByBundleID(app.bundleID) then
      log.ef("起動できません: %s (%s)", app.name, app.bundleID)
      hs.alert.show(app.name .. " を起動できません")
    end
  end
end

-- ワークスペースの items を上から順に開く
function M.openWorkspace(ws)
  return function()
    log.f("ワークスペースを開きます: %s", ws.name)
    hs.alert.show(ws.name .. " を開きます")
    M.timers = {}
    for i, item in ipairs(ws.items) do
      M.timers[i] = hs.timer.doAfter((i - 1) * settings.workspaceDelay, M.open(item))
    end
  end
end

return M
