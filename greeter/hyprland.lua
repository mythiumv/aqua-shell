-- Minimal Hyprland that only hosts the Aqua login screen (runs as the greetd "greeter" user).
-- Installed to /etc/greetd/aqua/hyprland.lua by greeter/install.sh.

hl.monitor({
    output   = "",
    mode     = "1920x1080@170",
    position = "auto",
    scale    = "auto",
})

hl.env("XCURSOR_SIZE", "24")
hl.env("HYPRCURSOR_SIZE", "24")
hl.env("XDG_CACHE_HOME", "/var/cache/aqua-greeter")

hl.config({
    misc = {
        force_default_wallpaper = 0,
        disable_hyprland_logo   = true,
        disable_splash_rendering = true,
    },
    animations = { enabled = false },
})

-- Run the greeter; when it quits (session launched, or crashed) close this compositor
-- so greetd can start the real session.
hl.on("hyprland.start", function ()
    hl.exec_cmd([[sh -c "qs -p /etc/greetd/aqua/shell.qml; hyprctl eval 'hl.dispatch(hl.dsp.exit())'"]])
end)
