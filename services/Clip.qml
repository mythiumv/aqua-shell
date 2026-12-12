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
    property bool loaded: false   // false until the first list arrives, so Spotlight doesn't flash "empty"
    // image previews, decoded to tmpfs so copied screenshots never land on disk
    readonly property string thumbDir: (Quickshell.env("XDG_RUNTIME_DIR") || "/tmp") + "/aqua-clip"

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
            onStreamFinished: {
                root.entries = text.split("\n").filter(l => l).slice(0, 50).map(Cliphist.parse);
                root.loaded = true;
                // ids become file names: cliphist ids are numeric, anything else is skipped
                const imgs = root.entries.filter(e => e.image && /^\d+$/.test(e.id));
                thumbs.command = ["sh", "-c",
                    'd="$1"; shift; mkdir -p -m 700 "$d"; ids=" "; '
                    + 'while [ $# -gt 1 ]; do ids="$ids$1 "; [ -s "$d/$1" ] || printf "%s" "$2" | cliphist decode > "$d/$1"; shift 2; done; '
                    + 'for f in "$d"/*; do n=${f##*/}; case "$ids" in *" $n "*) ;; *) rm -f "$f";; esac; done',
                    "_", root.thumbDir, ...[].concat(...imgs.map(e => [e.id, e.line]))];
                thumbs.running = true;
            }
        }
    }

    Process {
        id: thumbs
        onExited: root.entries = root.entries.map(e => Object.assign({}, e, { thumb: e.image && /^\d+$/.test(e.id) ? "file://" + root.thumbDir + "/" + e.id : "" }))
    }
}
