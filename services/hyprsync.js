.pragma library

// Settings → Hyprland Lua / hyprctl arguments. Values are whitelisted or clamped here, before
// they turn into Lua text.

function num(v, lo, hi, dflt) {
    const n = Number(v);
    if (v === "" || v === null || v === undefined || !isFinite(n)) return dflt;
    return Math.round(Math.max(lo, Math.min(hi, n)) * 100) / 100;
}

function inputLua(o) {
    const accel = o.mouseAccel === "flat" ? "flat" : "adaptive";
    const natural = !!o.naturalScroll;
    return "function() hl.config({ input = { "
        + "sensitivity = " + num(o.mouseSpeed, -1, 1, -0.75)
        + ', accel_profile = "' + accel + '"'
        + ", scroll_factor = " + num(o.scrollFactor, 0.25, 3, 1)
        + ", natural_scroll = " + natural
        + ", left_handed = " + !!o.leftHanded
        + ", follow_mouse = " + (o.focusFollowsMouse === false ? 0 : 1)
        + ", touchpad = { natural_scroll = " + natural + " } } }) end";
}

// themes: installed cursor themes; anything else falls back to Adwaita
function cursorArgs(o, themes) {
    const theme = themes.indexOf(o.cursorTheme) >= 0 ? o.cursorTheme : "Adwaita";
    return ["hyprctl", "setcursor", theme, String(Math.round(num(o.cursorSize, 16, 64, 24)))];
}

// Extra smooth: slower, softer, overshoot-free springs (damping ratio ≈ 1) for windows, layers
// and workspaces. Turning it off reloads hyprland.lua's own curves.
function smoothLua() {
    return `function()
        hl.curve("aquaSilk",     { type = "spring", mass = 1, stiffness = 140, damping = 23.7 })
        hl.curve("aquaSilkEase", { type = "bezier", points = { {0.25, 0.1}, {0.25, 1} } })
        hl.animation({ leaf = "windows",     enabled = true, speed = 7.5, spring = "aquaSilk" })
        hl.animation({ leaf = "windowsIn",   enabled = true, speed = 7.5, spring = "aquaSilk",     style = "popin 90%" })
        hl.animation({ leaf = "windowsOut",  enabled = true, speed = 3.8, bezier = "aquaSilkEase", style = "popin 92%" })
        hl.animation({ leaf = "windowsMove", enabled = true, speed = 7.5, spring = "aquaSilk" })
        hl.animation({ leaf = "fadeIn",      enabled = true, speed = 3.8, bezier = "aquaSilkEase" })
        hl.animation({ leaf = "fadeOut",     enabled = true, speed = 3,   bezier = "aquaSilkEase" })
        hl.animation({ leaf = "layers",      enabled = true, speed = 7,   spring = "aquaSilk" })
        hl.animation({ leaf = "layersIn",    enabled = true, speed = 7,   spring = "aquaSilk",     style = "popin 94%" })
        hl.animation({ leaf = "layersOut",   enabled = true, speed = 3.4, bezier = "aquaSilkEase", style = "popin 95%" })
        hl.animation({ leaf = "workspaces",  enabled = true, speed = 7,   spring = "aquaSilk",     style = "slide" })
        hl.animation({ leaf = "specialWorkspace", enabled = true, speed = 7, spring = "aquaSilk", style = "slidevert" })
    end`;
}
