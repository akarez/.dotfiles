-- ---------------------------------------------------------------------------
-- hyprland.lua — ported from hyprland.conf (hyprlang) for Hyprland >= 0.57.
-- Wiki: https://wiki.hypr.land/configuring/
-- LSP stubs for the `hl` API live in /usr/share/hypr/stubs/hl.meta.lua.
-- ---------------------------------------------------------------------------

local home    = os.getenv("HOME")
local scripts = home .. "/.config/hypr/scripts"
local monmgr  = scripts .. "/monitor-manager.sh"


------------------
---- MONITORS ----
------------------

-- Monitors are managed dynamically by scripts/monitor-manager.sh — do NOT
-- hardcode per-monitor rules here. This single fallback gives every monitor a
-- sane default at startup (preferred mode, auto-placed, scale 1) before the
-- manager runs and applies the proper geometry/scale + workspace mapping.
hl.monitor({
    output   = "",
    mode     = "preferred",
    position = "auto",
    scale    = 1,
})


---------------------
---- MY PROGRAMS ----
---------------------

local terminal    = "kitty"
local fileManager = "yazi"
local menu        = "rofi -show drun"


-------------------
---- AUTOSTART ----
-------------------

-- hl.exec_cmd() runs `sh -c` asynchronously; no trailing `&` needed.
hl.on("hyprland.start", function()
    hl.exec_cmd("waybar")
    hl.exec_cmd("zsh -c 'source ~/.zshrc; hyprpaper'")
    hl.exec_cmd("gammastep -P -O 6000")
    -- Apply the monitor/workspace layout for whatever is plugged in at boot.
    hl.exec_cmd(monmgr .. " apply")
end)

-- Monitor hotplug: re-run the manager whenever an output comes or goes.
-- (Replaces scripts/monitor-listener.py, which watched socket2 for the same
-- events. The script serializes itself with flock, so bursts are safe.)
hl.on("monitor.added",   function() hl.exec_cmd(monmgr .. " apply") end)
hl.on("monitor.removed", function() hl.exec_cmd(monmgr .. " apply") end)


-------------------------------
---- ENVIRONMENT VARIABLES ----
-------------------------------

hl.env("XCURSOR_SIZE", "24")
hl.env("HYPRCURSOR_SIZE", "24")
hl.env("GDK_SCALE", "2")

-- Carried over from the old config, but this machine has an Intel Arc iGPU and
-- no NVIDIA device (lspci). Forcing the nvidia VA-API / GLX vendor libraries
-- on Intel breaks hardware video decode and GLX in XWayland apps, so they are
-- left disabled. Re-enable if you move this config to an NVIDIA box.
-- hl.env("LIBVA_DRIVER_NAME", "nvidia")
-- hl.env("__GLX_VENDOR_LIBRARY_NAME", "nvidia")


-----------------------
---- LOOK AND FEEL ----
-----------------------

hl.config({
    general = {
        gaps_in  = 5,
        gaps_out = 10,

        border_size = 0,

        col = {
            active_border   = { colors = { "rgba(33ccffee)", "rgba(00ff99ee)" }, angle = 45 },
            inactive_border = "rgba(595959aa)",
        },

        -- Set to true to enable resizing windows by clicking and dragging on borders and gaps
        resize_on_border = false,

        -- Please see https://wiki.hypr.land/configuring/extra/tearing/ before you turn this on
        allow_tearing = false,

        layout = "dwindle",
    },

    decoration = {
        rounding = 0,

        -- Change transparency of focused and unfocused windows
        active_opacity   = 1.0,
        inactive_opacity = 1.0,

        blur = {
            enabled  = true,
            size     = 3,
            passes   = 1,
            vibrancy = 0.1696,
        },

        shadow = {
            enabled      = true,
            range        = 40,
            render_power = 4,
            sharp        = false,
            color        = 0x30000000,
            offset       = { 0, 0 },
            scale        = 1.0,
        },
    },

    animations = {
        enabled = true,
    },
})

-- Animations: see https://wiki.hypr.land/configuring/core/animations/
-- Old: bezier = myBezier, 0.05, 0.9, 0.1, 1.05
hl.curve("myBezier", { type = "bezier", points = { { 0.05, 0.9 }, { 0.1, 1.05 } } })

hl.animation({ leaf = "windows",     enabled = true, speed = 7,  bezier = "myBezier" })
hl.animation({ leaf = "windowsOut",  enabled = true, speed = 7,  bezier = "default", style = "popin 80%" })
hl.animation({ leaf = "border",      enabled = true, speed = 10, bezier = "default" })
hl.animation({ leaf = "borderangle", enabled = true, speed = 8,  bezier = "default" })
hl.animation({ leaf = "fade",        enabled = true, speed = 7,  bezier = "default" })
hl.animation({ leaf = "workspaces",  enabled = true, speed = 6,  bezier = "default" })

-- See https://wiki.hypr.land/configuring/layouts/dwindle-layout/
hl.config({
    dwindle = {
        preserve_split = true,
    },
})

-- See https://wiki.hypr.land/configuring/layouts/master-layout/
hl.config({
    master = {
        new_status = "master",
    },
})

hl.config({
    misc = {
        force_default_wallpaper = 0,    -- Set to 0 or 1 to disable the anime mascot wallpapers
        disable_hyprland_logo   = true, -- If true disables the random hyprland logo / anime girl background. :(
    },
})


---------------
---- INPUT ----
---------------

hl.config({
    input = {
        kb_layout  = "us",
        kb_variant = "",
        kb_model   = "",
        kb_options = "",
        kb_rules   = "",

        follow_mouse = 1,

        sensitivity = 0, -- -1.0 - 1.0, 0 means no modification.

        touchpad = {
            natural_scroll = true,
        },
    },
})

-- Example per-device config
-- See https://wiki.hypr.land/configuring/core/devices/
hl.device({
    name        = "epic-mouse-v1",
    sensitivity = -0.5,
})

-- unscale XWayland
hl.config({
    xwayland = {
        force_zero_scaling = true,
    },
})


---------------------
---- KEYBINDINGS ----
---------------------

local mainMod = "SUPER" -- Sets "Windows" key as main modifier

hl.bind(mainMod .. " + Return", hl.dsp.exec_cmd(terminal))
hl.bind(mainMod .. " + Q",      hl.dsp.window.close())
hl.bind(mainMod .. " + R",      hl.dsp.exec_cmd(fileManager))
hl.bind(mainMod .. " + S",      hl.dsp.window.float({ action = "toggle" }))
hl.bind(mainMod .. " + Space",  hl.dsp.exec_cmd(menu))
hl.bind(mainMod .. " + P",      hl.dsp.window.pseudo())
hl.bind(mainMod .. " + J",      hl.dsp.layout("togglesplit")) -- dwindle only
hl.bind(mainMod .. " + Escape", hl.dsp.exec_cmd("hyprlock"))

-- Laptop lid: closing it hands 1-9 to the external (laptop screen off); opening
-- it restores the laptop as the extra screen. `switch:on` = lid closed.
-- Switch name from `hyprctl devices`.
hl.bind("switch:on:Lid Switch",  hl.dsp.exec_cmd(monmgr .. " lid-close"), { locked = true })
hl.bind("switch:off:Lid Switch", hl.dsp.exec_cmd(monmgr .. " lid-open"),  { locked = true })

-- Move focus with mainMod + hjkl
hl.bind(mainMod .. " + h", hl.dsp.focus({ direction = "left" }))
hl.bind(mainMod .. " + l", hl.dsp.focus({ direction = "right" }))
hl.bind(mainMod .. " + k", hl.dsp.focus({ direction = "up" }))
hl.bind(mainMod .. " + j", hl.dsp.focus({ direction = "down" }))

-- Switch workspaces with mainMod + [0-9]
-- Move active window to a workspace with mainMod + SHIFT + [0-9]
for i = 1, 10 do
    local key = i % 10 -- 10 maps to key 0
    hl.bind(mainMod .. " + " .. key,         hl.dsp.focus({ workspace = i }))
    hl.bind(mainMod .. " + SHIFT + " .. key, hl.dsp.window.move({ workspace = i }))
end

-- Scroll through existing workspaces with mainMod + scroll
hl.bind(mainMod .. " + mouse_down", hl.dsp.focus({ workspace = "e+1" }))
hl.bind(mainMod .. " + mouse_up",   hl.dsp.focus({ workspace = "e-1" }))

-- Move/resize windows with mainMod + LMB/RMB and dragging
hl.bind(mainMod .. " + mouse:272", hl.dsp.window.drag(),   { mouse = true })
hl.bind(mainMod .. " + mouse:273", hl.dsp.window.resize(), { mouse = true })

-- Laptop multimedia keys for volume and LCD brightness (old `bindel`)
hl.bind("XF86AudioRaiseVolume", hl.dsp.exec_cmd("wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%+"),    { locked = true, repeating = true })
hl.bind("XF86AudioLowerVolume", hl.dsp.exec_cmd("wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%-"),    { locked = true, repeating = true })
hl.bind("XF86AudioMute",        hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle"),   { locked = true, repeating = true })
hl.bind("XF86AudioMicMute",     hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle"), { locked = true, repeating = true })

-- Routes to the Apple Studio Display (asdcontrol) when connected, else laptop panel.
hl.bind("XF86MonBrightnessUp",   hl.dsp.exec_cmd(scripts .. "/brightness.sh up"),   { locked = true, repeating = true })
hl.bind("XF86MonBrightnessDown", hl.dsp.exec_cmd(scripts .. "/brightness.sh down"), { locked = true, repeating = true })

hl.bind("XF86KbdBrightnessUp",   hl.dsp.exec_cmd("brightnessctl --device='smc::kbd_backlight' set 5%+"), { locked = true, repeating = true })
hl.bind("XF86KbdBrightnessDown", hl.dsp.exec_cmd("brightnessctl --device='smc::kbd_backlight' set 5%-"), { locked = true, repeating = true })

-- Screenshot a region
hl.bind(mainMod .. " + SHIFT + S", hl.dsp.exec_cmd("hyprshot -m region"))

-- Scratchpad terminal (rules below float/center/size it)
hl.bind(mainMod .. " + SHIFT + Return", hl.dsp.exec_cmd("kitty --class scratchpad-term --title scratchpad-term"))


--------------------------------
---- WINDOWS AND WORKSPACES ----
--------------------------------

-- See https://wiki.hypr.land/configuring/core/rules/

-- Monitor workspace assignments are applied dynamically by
-- scripts/monitor-manager.sh — do not hardcode hl.workspace_rule({ monitor = ... })
-- here, they would fight the manager.

-- Default App Workspaces
hl.window_rule({ name = "ws-discord", match = { class = "^(discord)$" },         workspace = "5" })
hl.window_rule({ name = "ws-spotify", match = { class = "^(Spotify)$" },         workspace = "6" })
hl.window_rule({ name = "ws-teams",   match = { class = "^(teams-for-linux)$" }, workspace = "7" })

-- Default App Size and Mode
hl.window_rule({ name = "dolphin-float", match = { class = "org.kde.dolphin" }, float = true, size = { 1200, 700 } })
hl.window_rule({ name = "yazi-float",    match = { class = "yazi" },            float = true, size = { 1200, 700 } })
hl.window_rule({ name = "discord-size",  match = { class = "discord" },         pseudo = true, size = { 1600, 900 } })
hl.window_rule({ name = "teams-size",    match = { class = "teams-for-linux" }, pseudo = true, size = { 1600, 900 } })
hl.window_rule({ name = "spotify-size",  match = { class = "Spotify" },         pseudo = true, size = { 1600, 900 } })

-- Make Rofi appear on top of Waybar -- DOES NOT WORK
hl.layer_rule({ match = { namespace = "waybar" }, order = 5 })
hl.layer_rule({ match = { namespace = "rofi" },   order = 10 })

-- Scratchpad terminal
hl.window_rule({
    name   = "scratchpad-term",
    match  = { title = "^(scratchpad-term)$" },
    float  = true,
    size   = { 800, 500 },
    center = true,
})

-- matplotlib figure windows (fsr-cal plots): floating + open fullscreen
hl.window_rule({
    name       = "matplotlib-figures",
    match      = { title = "^(Figure \\d+.*)$" },
    float      = true,
    fullscreen = true,
})
