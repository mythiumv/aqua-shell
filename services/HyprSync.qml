pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import qs.config
import "hyprsync.js" as H
import "motion.js" as M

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

    // Settings → Mouse
    readonly property string inputLua: H.inputLua(o)
    property var cursorThemes: ["Adwaita"]
    readonly property var cursorArgs: H.cursorArgs(o, cursorThemes)
    Process {
        running: true
        command: ["sh", "-c", 'for d in /usr/share/icons/* "$HOME"/.local/share/icons/* "$HOME"/.icons/*; do [ -d "$d/cursors" ] && basename "$d"; done; true']
        stdout: StdioCollector { onStreamFinished: { const t = text.split("\n").filter(x => x); if (t.length) root.cursorThemes = Array.from(new Set(t)).sort(); } }
    }

    // window animation override: Over-exaggerated > Extra smooth > animation style preset;
    // none = hyprland.lua's own (HyperOS 4)
    readonly property string presetId: M.presetId(o.motionStyle)
    readonly property string animMode: wild ? "wild" : o.motionSmooth ? "smooth" : M.hyprLua(presetId) ? "preset:" + presetId : ""

    function apply() {
        if (!Config.loaded) return;
        Quickshell.execDetached(["hyprctl", "dispatch", lua]);
        Quickshell.execDetached(["hyprctl", "dispatch", inputLua]);
        Quickshell.execDetached(cursorArgs);
        if (animMode === "wild") Quickshell.execDetached(["hyprctl", "dispatch", wildLua]);
        else if (animMode === "smooth") Quickshell.execDetached(["hyprctl", "dispatch", H.smoothLua()]);
        else if (animMode.startsWith("preset:")) Quickshell.execDetached(["hyprctl", "dispatch", M.hyprLua(animMode.slice(7))]);
    }
    property string _lastMode: ""
    onAnimModeChanged: {
        if (!Config.loaded) return;
        // leaving a mode: reload hyprland.lua (restores its curves exactly); configreloaded re-applies the new one
        if (_lastMode) Quickshell.execDetached(["hyprctl", "reload"]);
        else debounce.restart();
        _lastMode = animMode;
    }
    onLuaChanged: debounce.restart()
    onInputLuaChanged: debounce.restart()
    onCursorArgsChanged: debounce.restart()
    Timer { id: debounce; interval: 150; onTriggered: root.apply() }

    Connections {
        target: Config
        function onLoadedChanged() { root._lastMode = root.animMode; debounce.restart() }
    }
    Connections {
        target: Hyprland
        function onRawEvent(e) { if (e.name === "configreloaded") debounce.restart() }
    }
}
