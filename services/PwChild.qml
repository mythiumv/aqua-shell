import QtQuick
import Quickshell
import Quickshell.Io

// One Audio Lab PipeWire config (services/pwconf.js) run as its own `pipewire -c` process.
// The config is written to $XDG_RUNTIME_DIR/aqua-<name>.conf; a changed config restarts it.
// Audio.qml clears leftovers from a crashed shell (any aqua-*.conf process) before starting these.
Process {
    id: c
    property string name
    property string conf
    property bool want: false
    readonly property string path: Quickshell.env("XDG_RUNTIME_DIR") + "/aqua-" + name + ".conf"

    command: ["sh", "-c", 'printf "%s" "$1" > "$2" && exec pipewire -c "$2"', "sh", conf, path]
    running: false
    // a config change stops the old process; the new one starts once it has exited
    function _apply() {
        if (!want) running = false;
        else if (running) running = false;
        else running = true;
    }
    onWantChanged: { _fails = 0; _apply(); }
    onConfChanged: { _fails = 0; if (want) _apply(); }
    // a config that dies at once (bad device name, PipeWire down) is retried 3 times, not forever
    property int _fails: 0
    property real _started: 0
    onStarted: _started = Date.now()
    onExited: code => {
        if (!want) return;
        if (Date.now() - _started < 1500 && ++_fails >= 3) { console.warn("Audio Lab:", name, "keeps exiting (code", code + "), giving up"); return; }
        Qt.callLater(() => { if (c.want && !c.running) c.running = true });
    }
}
