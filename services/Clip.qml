pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import "cliphist.js" as Cliphist

// Clipboard history via cliphist (fed by wl-paste --watch from hyprland.lua).
// Entry lines only ever reach the shell as "$1", never spliced into the script.
Singleton {
    id: root
    property var entries: []

    function refresh() { list.running = true }

    // copy back, then type the paste keys once keyboard focus has returned to the previous window.
    // Spotlight is a layer surface, so activeToplevel is still the window we paste into.
    function paste(line) {
        const t = Hyprland.activeToplevel;
        const keys = Cliphist.pasteKeys(t?.wayland?.appId ?? t?.lastIpcObject?.class ?? "");
        Quickshell.execDetached(["sh", "-c", "printf '%s' \"$1\" | cliphist decode | wl-copy && sleep 0.15 && shift && wtype \"$@\"", "_", line, ...keys]);
    }

    function remove(line) {
        entries = entries.filter(e => e.line !== line);
        Quickshell.execDetached(["sh", "-c", "printf '%s' \"$1\" | cliphist delete", "_", line]);
    }

    Process {
        id: list
        command: ["cliphist", "list"]
        stdout: StdioCollector {
            onStreamFinished: root.entries = text.split("\n").filter(l => l).slice(0, 50).map(Cliphist.parse)
        }
    }
}
