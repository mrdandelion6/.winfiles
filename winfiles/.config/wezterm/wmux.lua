-- wmux: tmux style sessions for wezterm. a background wezterm-mux-server keeps tabs and
-- panes alive after the window closes, like a tmux server. nothing uses it unless asked
-- for. the wmux script (from .dotfiles) talks to this file through user vars , escape
-- codes a program prints that wezterm hands to the user-var-changed event below.
-- wezterm.lua loads it with require('wmux').apply(config)
local wezterm = require 'wezterm'
local act = wezterm.action

local M = {}

-- true if the pane belongs to a session (the mux server's domain)
function M.in_session(pane)
  return pane:get_domain_name() == 'unix'
end

-- the shell a session was attached from is kept (hidden) while the session is shown , so
-- detaching goes back to it like tmux. saved per session as "<workspace>|<pane id>"
local function origin_key(ws)
  return 'wmux_origin_' .. ws
end

-- origin: the pane detaching comes back to , when it isn't the one that sent the user var
-- (from nvim's terminal a helper tab sends it for nvim's pane)
local function attach(window, pane, ws, origin)
  local here = window:active_workspace()
  -- the helper tab closes right away , so actions later on go through the origin pane
  local actor = pane
  if M.in_session(pane) then
    -- switching from one session to another: the shell to go back to moves along
    wezterm.GLOBAL[origin_key(ws)] = wezterm.GLOBAL[origin_key(here)]
    wezterm.GLOBAL[origin_key(here)] = nil
  else
    -- origin is a pane of this window here (in a session it'd be the server's pane id)
    local ok, p = pcall(wezterm.mux.get_pane, origin or -1)
    if ok and p then
      actor = p
    end
    if here == ws then
      -- this window's workspace has the session's name , move it out of the way
      wezterm.mux.rename_workspace(here, 'local')
      here = 'local'
    end
    wezterm.GLOBAL[origin_key(ws)] = here .. '|' .. actor:pane_id()
  end
  local show = function()
    window:perform_action(
      act.SwitchToWorkspace { name = ws, spawn = { domain = { DomainName = 'unix' } } },
      actor
    )
  end
  if wezterm.mux.get_domain('unix'):state() == 'Attached' then
    show()
  else
    -- attaching finishes in the background , so wait a moment before switching to it
    window:perform_action(act.AttachDomain 'unix', actor)
    wezterm.time.call_after(1, show)
  end
end

-- back to the shell the session was attached from , the session keeps running
local function detach(window, pane)
  if not M.in_session(pane) then
    return
  end
  local ws = window:active_workspace()
  local origin = wezterm.GLOBAL[origin_key(ws)] or ''
  wezterm.GLOBAL[origin_key(ws)] = nil
  local back, id = origin:match '^(.*)|(%d+)$'
  local ok, shell = pcall(wezterm.mux.get_pane, tonumber(id or -1))
  if ok and shell then
    pcall(function()
      shell:tab():activate()
    end)
    pcall(function()
      shell:activate()
    end)
  else
    -- that shell is gone , a fresh one instead
    back = 'local'
  end
  -- if back has no windows left a shell gets made there , locally (not on the server)
  window:perform_action(act.SwitchToWorkspace { name = back, spawn = { domain = 'DefaultDomain' } }, pane)
  -- through the pane shown by then , pane may be a helper tab that has closed
  wezterm.time.call_after(0.2, function()
    window:perform_action(act.DetachDomain { DomainName = 'unix' }, window:active_pane())
  end)
end

-- wmux_attach is "<session>|<origin pane id or empty>|<random>" , wmux_detach is
-- "x|<random>". the random part makes it change every time , since the event only fires
-- when a value changes
wezterm.on('user-var-changed', function(window, pane, name, value)
  if name == 'wmux_attach' then
    local ws, origin = value:match '^(.-)|(%d*)|'
    attach(window, pane, ws or value, tonumber(origin))
  elseif name == 'wmux_detach' then
    detach(window, pane)
  end
end)

-- in a session the tab bar moves to the bottom and shows the session and pane number ,
-- like tmux's status line. it stays in full screen too
wezterm.on('update-status', function(window, pane)
  local in_session = M.in_session(pane)
  local overrides = window:get_config_overrides() or {}
  local dims = window:get_dimensions()
  local show_bar = in_session or not dims.is_full_screen
  if
    (overrides.tab_bar_at_bottom or false) ~= in_session
    or (overrides.enable_tab_bar ~= false) ~= show_bar
  then
    overrides.tab_bar_at_bottom = in_session
    overrides.enable_tab_bar = show_bar
    window:set_config_overrides(overrides)
    -- in full screen wezterm doesn't fit the terminal to the bar appearing or going ,
    -- so the bottom line ends up under it. a config reload makes it lay out again
    -- (setting the window size doesn't , full screen ignores it)
    if dims.is_full_screen then
      wezterm.time.call_after(0.5, function()
        wezterm.reload_configuration()
      end)
    end
  end
  if not in_session then
    window:set_left_status ''
    window:set_right_status ''
    return
  end
  -- remember the last session used , plain wmux a goes back to it like tmux a
  local ws = window:active_workspace()
  if wezterm.GLOBAL.wmux_last ~= ws then
    wezterm.GLOBAL.wmux_last = ws
    local file = io.open(wezterm.home_dir .. '/.local/share/wezterm/wmux-last', 'w')
    if file then
      file:write(ws)
      file:close()
    end
  end
  local index, count = 1, 0
  for _, p in ipairs(window:active_tab():panes_with_info()) do
    count = count + 1
    if p.is_active then
      index = p.index + 1
    end
  end
  window:set_left_status(wezterm.format {
    { Background = { Color = '#5faf5f' } },
    { Foreground = { Color = '#0d0e12' } },
    { Text = ' wmux ' .. ws .. ' ' },
  })
  window:set_right_status(wezterm.format {
    { Foreground = { Color = '#e8e9eb' } },
    { Text = ' pane ' .. index .. '/' .. count .. ' ' },
  })
end)

function M.apply(config)
  config.unix_domains = {
    { name = 'unix' },
  }

  -- normal windows get their own workspace name , so a session called default doesn't
  -- end up mixed into them. only the gui , the mux server keeps default for its first
  -- session
  if wezterm.gui then
    config.default_workspace = 'local'
  end

  -- tmux's keys with ctrl+b as the prefix. they work in every window , in a session or
  -- not. ctrl+b twice sends a real ctrl+b (page up in nvim). added to config.keys , so
  -- other keys set before this stay
  config.leader = { key = 'b', mods = 'CTRL', timeout_milliseconds = 1000 }
  config.keys = config.keys or {}
  for _, key in ipairs {
    { key = 'b', mods = 'LEADER|CTRL', action = act.SendKey { key = 'b', mods = 'CTRL' } },
    {
      key = '%',
      mods = 'LEADER|SHIFT',
      action = act.SplitHorizontal { domain = 'CurrentPaneDomain' },
    },
    {
      key = '"',
      mods = 'LEADER|SHIFT',
      action = act.SplitVertical { domain = 'CurrentPaneDomain' },
    },
    { key = 'LeftArrow', mods = 'LEADER', action = act.ActivatePaneDirection 'Left' },
    { key = 'DownArrow', mods = 'LEADER', action = act.ActivatePaneDirection 'Down' },
    { key = 'UpArrow', mods = 'LEADER', action = act.ActivatePaneDirection 'Up' },
    { key = 'RightArrow', mods = 'LEADER', action = act.ActivatePaneDirection 'Right' },
    { key = 'x', mods = 'LEADER', action = act.CloseCurrentPane { confirm = true } },
    { key = 'd', mods = 'LEADER', action = wezterm.action_callback(detach) },
    { key = 's', mods = 'LEADER', action = act.ShowLauncherArgs { flags = 'FUZZY|WORKSPACES' } },
  } do
    table.insert(config.keys, key)
  end
end

return M
