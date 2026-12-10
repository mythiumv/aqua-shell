pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs.config
import "lyricscore.js" as Core

// Synced lyrics from Riff (extras/riff-aqua-lyrics.js) for the Dynamic Island.
// The plugin posts to services/lyrics-bridge.py, which prints JSON lines here.
Singleton {
    id: root

    property var sheet: null       // { id, title, artist, lines: [{ t, end, text, words: [{ w, t, d }] }] }
    property var anchor: null      // { pos, rate, playing, receivedAt }
    property bool _fresh: false    // a sync arrived in the last 5 s

    readonly property bool available: Config.o.islandLyrics && sheet !== null && anchor !== null
        && _fresh && Media.active?.identity === "Riff"
    readonly property bool playing: anchor?.playing ?? false

    function now() { return Core.clockNow(anchor, Date.now()) }

    function handle(line) {
        let m;
        try { m = JSON.parse(line) } catch (e) { return }
        if (m.type === "sheet") {
            sheet = m;
            anchor = null;
            _fresh = false;
        } else if (m.type === "sync") {
            if (!sheet || m.id !== sheet.id) return;
            anchor = { pos: m.pos, rate: m.rate || 1, playing: !!m.playing, receivedAt: Date.now() };
            _fresh = true;
        } else if (m.type === "clear") {
            sheet = null;
            anchor = null;
            _fresh = false;
        }
    }

    // staleness: Riff closed or plugin turned off → hide within ~5 s
    Timer {
        running: root.anchor !== null
        interval: 1000
        repeat: true
        onTriggered: root._fresh = Date.now() - root.anchor.receivedAt < 5000
    }

    property int _backoff: 2000
    property real _startedAt: 0

    Process {
        id: bridge
        running: true
        command: ["python3", "-u", Quickshell.shellPath("services/lyrics-bridge.py")]
        stdout: SplitParser { onRead: data => root.handle(data) }
        stderr: SplitParser { onRead: data => console.warn("lyrics-bridge:", data) }
        onRunningChanged: {
            if (running) {
                root._startedAt = Date.now();
            } else {
                // restart with back-off, so a taken port can't spin
                if (Date.now() - root._startedAt > 30000) root._backoff = 2000;
                restart.interval = root._backoff;
                root._backoff = Math.min(60000, root._backoff * 2);
                restart.start();
            }
        }
    }
    Timer { id: restart; onTriggered: bridge.running = true }

    function debug() {
        return JSON.stringify({
            available: available,
            id: sheet?.id ?? null,
            lines: sheet?.lines.length ?? 0,
            words: sheet?.lines.reduce((n, l) => n + l.words.length, 0) ?? 0,
            now: anchor ? Math.round(now() * 100) / 100 : null,
            playing: playing,
            fresh: _fresh,
            player: Media.active?.identity ?? null
        });
    }
}
