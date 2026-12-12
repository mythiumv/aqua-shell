pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import "island.js" as I

// Privacy indicator state: who has a microphone open (PipeWire via pactl), screen sharing
// (Hyprland screencast events) and Aqua's own screen recording.
Singleton {
    id: root
    property var micApps: []
    readonly property bool mic: micApps.length > 0
    // live shares: Hyprland sends one start/stop per share with no id, so count them
    property int casts: 0
    // screenshots (grim, Unisic) are a share that ends within a few ms: only light up once one has lasted
    property bool screencast: false
    onCastsChanged: if (casts > 0) settle.start(); else { settle.stop(); screencast = false; }
    Timer { id: settle; interval: 500; onTriggered: root.screencast = root.casts > 0 }
    // gpu-screen-recorder grabs the GPU directly, so Hyprland never reports it; look for the process
    property bool gsr: false
    readonly property bool screen: screencast || gsr || Recorder.recording
    Timer { interval: 3000; running: true; repeat: true; triggeredOnStart: true; onTriggered: gsrCheck.running = true }
    Process {
        id: gsrCheck
        command: ["pgrep", "-f", "^([^ ]*/)?gpu-screen-recorder( |$)"]
        onExited: code => root.gsr = code === 0
    }

    // live stream of PipeWire changes; any source-output change re-reads the list
    // restarted when it exits (pipewire-pulse not up yet at login, or restarted later)
    Process {
        id: sub
        running: true
        command: ["pactl", "subscribe"]
        stdout: SplitParser { onRead: line => { if (line.indexOf("source-output") >= 0) debounce.restart() } }
        onExited: { root.micApps = []; respawn.restart() }
    }
    Timer { id: respawn; interval: 3000; onTriggered: { sub.running = true; debounce.restart() } }
    Timer { id: debounce; interval: 200; onTriggered: { if (query.running) query.again = true; else query.running = true } }
    Process {
        id: query
        property bool again: false
        onExited: if (again) { again = false; running = true }
        running: true
        command: ["sh", "-c", 'printf "[%s,%s]" "$(pactl -f json list source-outputs)" "$(pactl -f json list sources)"']
        stdout: StdioCollector {
            onStreamFinished: {
                try { const j = JSON.parse(text); root.micApps = I.micApps(j[0], j[1]); }
                catch (e) { root.micApps = []; }
            }
        }
    }

    Connections {
        target: Hyprland
        // screencast>>STATE,OWNER — STATE 1 = started, 0 = stopped
        function onRawEvent(e) { if (e.name === "screencast") root.casts = Math.max(0, root.casts + (e.data.split(",")[0] === "1" ? 1 : -1)) }
    }
}
