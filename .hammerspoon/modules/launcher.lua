-- アプリの起動と切り替え。起動済みなら前面に出し、二重には起動しない
local settings = require("config.settings")
local log = require("lib.util").logger("launcher")
local spaces = require("modules.spaces")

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

-- ワークスペース専用のフレームを選ぶ式。hs-workspace という目印で見分ける。
-- なければ、今のデスクトップに作る。claim は、開いたばかりのフレームに目印を付ける
local WORKSPACE_FRAME = [[(let ((f (or (seq-find (lambda (f) (equal (frame-parameter f 'hs-workspace) "%s")) (frame-list)) %s))) (when f (select-frame-set-input-focus f) %s t))]]
local NEW_FRAME = [[(make-frame '((window-system . ns) (hs-workspace . "%s")))]]
local CLAIM_FRAME = [[(let ((g (seq-find (lambda (f) (and (display-graphic-p f) (not (frame-parent f)))) (frame-list)))) (when g (set-frame-parameter g 'hs-workspace "%s") g))]]

-- file があれば開き、form があれば実行する式を作る。
-- form は入力を待つことがあるので、emacsclient を待たせないように少し後で実行する
local function focusForm(file, form, tag, claim)
  local body = ""
  if file then
    local quoted = file:gsub("\\", "\\\\"):gsub('"', '\\"')
    body = ('(with-selected-window (frame-selected-window f) (find-file "%s"))'):format(quoted)
  elseif form then
    body = ("(run-at-time 0.1 nil (lambda () %s))"):format(form)
  end
  if tag then
    return WORKSPACE_FRAME:format(tag, (claim and CLAIM_FRAME or NEW_FRAME):format(tag), body)
  end
  return FOCUS:format(body)
end

local function activateEmacs()
  local app = hs.application.applicationsForBundleID(settings.emacs.bundleID)[1]
  if app then app:activate() end
end

-- フレームがなければ開く。retried は、開いたあとの 2 回目かどうか。
-- onReady は、フレームを前面に出せたあとに実行する
local function openEmacs(file, form, retried, tag, onReady)
  local cfg = settings.emacs
  local function fail(detail)
    log.ef("Emacs を開けません: %s", detail)
    hs.alert.show("Emacs を開けません (Console を確認)")
  end
  run("Emacs", cfg.client, { "-e", focusForm(file, form, tag, retried) }, function(code, out, err)
    if code == 0 and out:match("^t") then
      activateEmacs()
      if onReady then onReady() end
      return
    end
    if retried then return fail(err) end
    run("Emacs", cfg.openScript, { not tag and file or nil }, function(c, _, e)
      if c ~= 0 then return fail(e) end
      -- 開いたフレームで実行する。専用フレームは、目印を付けてからファイルを開く
      if form or tag then openEmacs(file, form, true, tag, onReady) end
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

-- デスクトップ space にある、前面に近い通常のウィンドウを 1 つ返す
local function windowOn(app, space)
  local candidates = {}
  local function add(win) if win then candidates[#candidates + 1] = win end end
  add(app:focusedWindow())
  add(app:mainWindow())
  for _, win in ipairs(app:allWindows()) do add(win) end
  for _, win in ipairs(candidates) do
    if win:isStandard() and not win:isFullScreen() then
      for _, id in ipairs(hs.spaces.windowSpaces(win) or {}) do
        if id == space then return win end
      end
    end
  end
end

-- ウィンドウが出るのを待って、画面いっぱいに広げる (macOS の全画面表示ではない)
M.maxTimers = {}
local function maximize(bundleID, space, tries)
  M.maxTimers[bundleID] = hs.timer.doAfter(0.5, function()
    local app = hs.application.applicationsForBundleID(bundleID)[1]
    local win = app and windowOn(app, space)
    if win then return win:maximize() end
    if tries > 1 then return maximize(bundleID, space, tries - 1) end
    log.wf("最大化するウィンドウがありません: %s", bundleID)
  end)
end

-- ワークスペースの 1 件を、デスクトップ space に開く。
-- 別のデスクトップのウィンドウを前面に出すと画面が移ってしまうので、先に場所を調べる
local function openOn(item, ws, space)
  return function()
    if item.emacs then
      return openEmacs(item.file, nil, false, ws.key, function()
        maximize(settings.emacs.bundleID, space, settings.maximizeTries)
      end)
    end
    local app = hs.application.get(item.bundleID)
    if not app or spaces.whereIs(app, space) ~= "elsewhere" then
      M.open(item)()
      return maximize(item.bundleID, space, settings.maximizeTries)
    end
    if not item.newWindow then
      hs.alert.show(item.name .. " のウィンドウは別のデスクトップにあります", 4)
      return
    end
    local ok, _, err = hs.osascript.applescript(item.newWindow)
    if not ok then
      log.ef("新しいウィンドウを作れません: %s\n%s", item.name, hs.inspect(err))
      hs.alert.show(item.name .. " の新しいウィンドウを作れません")
      return
    end
    M.activateTimer = hs.timer.doAfter(0.5, function() app:activate() end)
    maximize(item.bundleID, space, settings.maximizeTries)
  end
end

-- デスクトップに移ってから、ワークスペースの items を上から順に開く
function M.openWorkspace(ws)
  return function()
    log.f("ワークスペースを開きます: %s", ws.name)
    spaces.go(ws.desktop, function(space)
      hs.alert.show(ws.name .. " を開きます")
      M.timers = {}
      for i, item in ipairs(ws.items) do
        M.timers[i] = hs.timer.doAfter((i - 1) * settings.workspaceDelay, openOn(item, ws, space))
      end
    end)
  end
end

return M
