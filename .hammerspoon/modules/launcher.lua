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

-- file があれば開き、form があれば実行する式を作る。
-- form は入力を待つことがあるので、emacsclient を待たせないように少し後で実行する
local function focusForm(file, form)
  local body = ""
  if file then
    local quoted = file:gsub("\\", "\\\\"):gsub('"', '\\"')
    body = ('(with-selected-window (frame-selected-window f) (find-file "%s"))'):format(quoted)
  elseif form then
    body = ("(run-at-time 0.1 nil (lambda () %s))"):format(form)
  end
  return FOCUS:format(body)
end

local function activateEmacs()
  local app = hs.application.applicationsForBundleID(settings.emacs.bundleID)[1]
  if app then app:activate() end
end

-- フレームがなければ開く。retried は、開いたあとの 2 回目かどうか
local function openEmacs(file, form, retried)
  local cfg = settings.emacs
  local function fail(detail)
    log.ef("Emacs を開けません: %s", detail)
    hs.alert.show("Emacs を開けません (Console を確認)")
  end
  run("Emacs", cfg.client, { "-e", focusForm(file, form) }, function(code, out, err)
    if code == 0 and out:match("^t") then return activateEmacs() end
    if retried then return fail(err) end
    run("Emacs", cfg.openScript, { file }, function(c, _, e)
      if c ~= 0 then return fail(e) end
      if form then openEmacs(nil, form, true) end   -- 開いたフレームで実行する
    end)
  end)
end

-- Emacs を前面に出して、Emacs Lisp の式を実行する
function M.emacs(form)
  return function() openEmacs(nil, form) end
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
