pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Hyprland
import qs.config

// Pushes shell settings into Hyprland live, and re-applies them after a config reload:
//  - blur (Appearance + Fun → blur style)
//  - Fun → Over-exaggerated animations: jelly springs for windows, workspaces and layers.
//    Turning it off reloads hyprland.lua, which restores your own curves exactly.
Singleton {
    id: root
    readonly property var o: Config.o
    readonly property string lua: `function() hl.config({ decoration = { blur = { size = ${o.blurSize}, passes = ${o.blurPasses}, vibrancy = ${o.blurVibrancy}, variant = ${o.funBlurVariant} } } }) end`

    readonly property bool wild: o.funExaggerated
    // damping ratio ≈ 0.3–0.37 → 30–40 % overshoot (the normal curves sit at 3–5 %)
    readonly property string wildLua: `function()
        hl.curve("aquaWildPop",   { type = "spring", mass = 1, stiffness = 170, damping = 7.5 })
        hl.curve("aquaWildSlide", { type = "spring", mass = 1, stiffness = 150, damping = 9 })
        hl.curve("aquaWildMove",  { type = "spring", mass = 1, stiffness = 220, damping = 11 })
        hl.animation({ leaf = "windowsIn",   enabled = true, speed = 4.5, spring = "aquaWildPop",   style = "popin 30%" })
        hl.animation({ leaf = "windowsOut",  enabled = true, speed = 2.2, bezier = "hyperExit",     style = "popin 40%" })
        hl.animation({ leaf = "windows",     enabled = true, speed = 4.5, spring = "aquaWildMove" })
        hl.animation({ leaf = "windowsMove", enabled = true, speed = 4.5, spring = "aquaWildMove" })
        hl.animation({ leaf = "layersIn",    enabled = true, speed = 4,   spring = "aquaWildPop",   style = "popin 50%" })
        hl.animation({ leaf = "workspaces",  enabled = true, speed = 4,   spring = "aquaWildSlide", style = "slide" })
        hl.animation({ leaf = "specialWorkspace", enabled = true, speed = 4, spring = "aquaWildSlide", style = "slidevert" })
    end`

    function apply() {
        if (!Config.loaded) return;
        Quickshell.execDetached(["hyprctl", "dispatch", lua]);
        if (wild) Quickshell.execDetached(["hyprctl", "dispatch", wildLua]);
    }
    property bool _wasWild: false
    onWildChanged: {
        if (!Config.loaded) return;
        if (wild) debounce.restart();
        else if (_wasWild) Quickshell.execDetached(["hyprctl", "reload"]);   // back to hyprland.lua's curves
        _wasWild = wild;
    }
    onLuaChanged: debounce.restart()
    Timer { id: debounce; interval: 150; onTriggered: root.apply() }

    Connections {
        target: Config
        function onLoadedChanged() { root._wasWild = root.wild; debounce.restart() }
    }
    Connections {
        target: Hyprland
        function onRawEvent(e) { if (e.name === "configreloaded") debounce.restart() }
    }
}
