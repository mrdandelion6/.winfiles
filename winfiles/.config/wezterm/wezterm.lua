local wezterm = require 'wezterm'
local config = {}

-- use the config_builder which will help provide clearer error messages
if wezterm.config_builder then
  config = wezterm.config_builder()
end

config.window_decorations = 'INTEGRATED_BUTTONS|TITLE'
config.enable_tab_bar = true

config.colors = {
    cursor_bg = '#ffffff',
    cursor_fg = '#0C0C0C',
    cursor_border = '#ffffff',
    tab_bar = {
        background = '#0d0e12',
        new_tab = {
            bg_color = '#040505',
            fg_color = '#e8e9eb',
        },
    }
}

local home = os.getenv("USERPROFILE") -- used by the git bash launch menu entry

config.window_background_opacity = 1.0

config.window_padding = {
    left = 8,
    right = 8,
    top = 8,
    bottom = 8,
}

-- terminal size on launch
config.initial_cols = 102
config.initial_rows = 30

config.font = wezterm.font("3270 Nerd Font", { weight = 400 })
config.font_size = 13.0
config.font_rasterizer = "FreeType"
config.freetype_render_target = "HorizontalLcd"

config.window_frame = {
    active_titlebar_bg = "#ffffff",
}

config.use_fancy_tab_bar = false
config.hide_tab_bar_if_only_one_tab = false

config.cursor_blink_rate = 500
config.cursor_blink_ease_in = "Linear"
config.cursor_blink_ease_out = "Linear"
config.default_cursor_style = "BlinkingBlock"
config.window_close_confirmation = "NeverPrompt"

config.skip_close_confirmation_for_processes_named = {
    "bash",
    "sh",
    "zsh",
    "fish",
    "tmux",
    "nu",
    "cmd",
    "powershell",
}

config.launch_menu = {
    {
        label = "PowerShell",
        args = { "powershell.exe" },
    },
    {
        label = "CMD",
        args = { "cmd.exe" },
    },
    {
        label = "UCRT64",
        args = {"C:/msys64/msys2_shell.cmd", "-ucrt64", "-no-start", "-defterm"}
    },
    {
        label = "GitBash",
        args = { home .. "/AppData/Local/Programs/Git/bin/bash.exe", "-i", "-l" },
    }
}

local msys = "C:/msys64/msys2_shell.cmd"
local f = io.open(msys, "r")
if f then
    f:close()
    config.default_prog = { msys, "-ucrt64", "-no-start", "-defterm", "-here" }
else
    config.default_prog = { "powershell.exe" }
end


config.hide_tab_bar_if_only_one_tab = false
config.freetype_load_flags = 'NO_HINTING'
config.max_fps = 144

-- hide tab bar in full screen , except in a wmux session (its status bar stays)
function fullscreen_toggle(window, pane)
    local overrides = window:get_config_overrides() or {}
    local is_fullscreen = window:get_dimensions().is_full_screen

    if is_fullscreen then
        overrides.enable_tab_bar = require('wmux').in_session(pane)
        wezterm.sleep_ms(10)
	overrides.window_decorations = 'NONE'
        wezterm.log_info("Setting to fullscreen mode")
    else
        overrides.enable_tab_bar = true
	overrides.window_decorations = "INTEGRATED_BUTTONS|TITLE"
    end

    window:set_config_overrides(overrides)
end

wezterm.on('window-resized', fullscreen_toggle)

-- tmux style sessions (wmux): the background mux server , ctrl+b keys and the session bar.
-- all in wmux.lua next to this file
require('wmux').apply(config)

-- ~/.config/wezterm/*.lua are links into ~/.winfiles , and wezterm doesn't notice the real
-- files changing. watching them makes saving either one reload the config
local winfiles = wezterm.home_dir .. '/.winfiles/winfiles/.config/wezterm/'
wezterm.add_to_config_reload_watch_list(winfiles .. 'wezterm.lua')
wezterm.add_to_config_reload_watch_list(winfiles .. 'wmux.lua')

return config
