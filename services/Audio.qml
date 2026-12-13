pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Pipewire
import qs.config

Singleton {
    id: root
    readonly property PwNode sink: Pipewire.defaultAudioSink
    // the real mic: while Potato mode is on the default source is the Potato Mic, but volume and
    // mute keep acting on the mic it listens to
    readonly property PwNode source: potatoOn && realMic ? realMic : Pipewire.defaultAudioSource
    readonly property real micVolume: source?.audio?.volume ?? 0
    readonly property real micMax: Config.o.micBoost ? 5 : 1
    readonly property real volume: sink?.audio?.volume ?? 0
    readonly property bool muted: sink?.audio?.muted ?? false
    readonly property bool micMuted: source?.audio?.muted ?? true
    readonly property string icon: muted || volume <= 0.001 ? "volume_off" : volume < 0.34 ? "volume_mute" : volume < 0.67 ? "volume_down" : "volume_up"

    // fires when the user changes volume/mute (for the island OSD)
    signal touched()
    property bool ready: false

    function setVolume(v) {
        if (!sink?.audio) return;
        sink.audio.muted = false;
        sink.audio.volume = Math.max(0, Math.min(1, v));
    }
    function toggleMute() { if (sink?.audio) sink.audio.muted = !sink.audio.muted }
    function setMicVolume(v) {
        if (!source?.audio) return;
        v = Math.max(0, Math.min(micMax, v));
        if (Config.o.micLock) Config.o.micLockLevel = v;   // Aqua's own changes move the lock with them
        source.audio.volume = v;
    }
    // ── Lock input volume: apps with automatic gain control (Discord, browsers) keep moving the
    // mic level; while locked, any change not made through setMicVolume is put straight back ──
    function setMicLock(on) {
        if (on) Config.o.micLockLevel = micVolume;
        Config.o.micLock = on;
    }
    function _enforceMicLock() {
        if (!Config.o.micLock || !Config.loaded || !source?.audio) return;
        if (Math.abs(source.audio.volume - Config.o.micLockLevel) > 0.002) source.audio.volume = Config.o.micLockLevel;
    }
    Connections {
        target: root.source?.audio ?? null
        function onVolumesChanged() { root._enforceMicLock() }
    }
    // a new mic (device switch, reconnect) gets the locked level too
    onSourceChanged: Qt.callLater(_enforceMicLock)
    Connections { target: Config; function onLoadedChanged() { root._enforceMicLock() } }
    // Boost off: bring a boosted mic back down to 100%
    Connections {
        target: Config.o
        function onMicBoostChanged() { if (!Config.o.micBoost && root.micVolume > 1) root.setMicVolume(1) }
        function onMicPotatoChanged() { if (root._potatoReady) Config.o.micPotato ? root._potatoStart() : root._potatoStop() }
    }
    // pick an input device; with Potato mode on, the Potato Mic switches to listening to it
    function useSource(node) {
        if (!potatoOn) { Pipewire.preferredDefaultAudioSource = node; return; }
        Config.o.micPotatoFrom = node.name;
        potato.running = false;
        Qt.callLater(() => potato.running = Config.o.micPotato);
    }

    // ── Potato mode: services/potato-mic.conf run as its own `pipewire -c`, a virtual source ──
    readonly property string potatoName: "aqua_potato_mic"
    readonly property bool potatoOn: Config.o.micPotato
    readonly property PwNode potatoNode: Pipewire.nodes.values.find(n => n.name === potatoName) ?? null
    readonly property PwNode realMic: Pipewire.nodes.values.find(n => n.name === Config.o.micPotatoFrom && !n.isStream) ?? null
    function _potatoStart() {
        const cur = Pipewire.defaultAudioSource;
        if (cur && cur.name !== potatoName) Config.o.micPotatoFrom = cur.name;
        if (!Config.o.micPotatoFrom) { Config.o.micPotato = false; return; }
        potato.running = true;
    }
    function _potatoStop() {
        potato.running = false;
        if (realMic) Pipewire.preferredDefaultAudioSource = realMic;
    }
    // once the Potato Mic exists, apps get it as the default input
    onPotatoNodeChanged: if (potatoNode && potatoOn) Pipewire.preferredDefaultAudioSource = potatoNode
    Process {
        id: potato
        command: ["sh", "-c", 'out="$XDG_RUNTIME_DIR/aqua-potato.conf"; sed "s|@TARGET@|$1|" "$2" > "$out" && exec pipewire -c "$out"',
                  "sh", Config.o.micPotatoFrom, Qt.resolvedUrl("potato-mic.conf").toString().replace("file://", "")]
        onExited: code => { if (root.potatoOn && code !== 0) console.warn("Potato Mic exited with code", code) }
    }
    // a crashed or SIGKILLed shell leaves its Potato Mic running: clear it, then start fresh if on.
    // Nothing starts before both the cleanup and the settings are done (else the cleanup kills it).
    property bool _cleaned: false
    readonly property bool _potatoReady: _cleaned && Config.loaded
    on_PotatoReadyChanged: if (_potatoReady && potatoOn) _potatoStart()
    Process {
        id: potatoCleanup
        running: true
        command: ["sh", "-c", 'for p in $(pgrep -x pipewire -u "$(id -u)"); do tr "\\0" " " < /proc/$p/cmdline | grep -q aqua-potato.conf && kill $p; done; true']
        onExited: root._cleaned = true
    }

    function toggleMic() { if (source?.audio) source.audio.muted = !source.audio.muted }

    // ── Volume mixer: apps playing audio, grouped per app (a browser's tabs share one slider) ──
    readonly property var streams: Pipewire.nodes.values.filter(n => n.isStream && n.audio && isPlayback(n))
    // only bound streams: PipeWire empties a stream's properties just before it goes away, and an
    // unbound one has none yet; either would show up as a nameless 0% row
    function isPlayback(n) { return n.ready && (n.properties?.["media.class"] ?? "") === "Stream/Output/Audio" }
    // our own UI sounds (pw-play) and peak monitors aren't apps
    readonly property var _skip: ["pw-play", "pw-cat", "quickshell", "qs"]
    readonly property var apps: {
        const groups = {}, out = [];
        for (const n of streams) {
            const p = n.properties ?? {};
            const bin = p["application.process.binary"] ?? "";
            if (_skip.indexOf(bin) >= 0) continue;
            const key = bin || p["application.name"] || n.name;
            if (!groups[key]) { groups[key] = { key: key, nodes: [], name: appName(p, n), icon: appIcon(p) }; out.push(groups[key]); }
            groups[key].nodes.push(n);
        }
        return out.sort((a, b) => a.name.localeCompare(b.name));
    }
    function _entry(p) {
        for (const id of [p["application.id"], p["pipewire.access.portal.app_id"], p["application.process.binary"], p["application.name"]])
            if (id) { const e = DesktopEntries.heuristicLookup(id); if (e) return e; }
        return null;
    }
    function appName(p, n) {
        const e = _entry(p);
        if (e?.name) return e.name;
        let a = p["application.name"] || p["application.process.binary"] || n.description || n.name || "App";
        const m = /^ALSA plug-in \[(.+)\]$/.exec(a);
        if (m) a = m[1];
        return a.charAt(0).toUpperCase() + a.slice(1);
    }
    function appIcon(p) {
        const ic = p["application.icon-name"];
        if (ic) return Quickshell.iconPath(ic, true);
        const e = _entry(p);
        return e ? Quickshell.iconPath(e.icon, true) : "";
    }
    function appVolume(app) { return app.nodes.reduce((m, n) => Math.max(m, n.audio?.volume ?? 0), 0) }
    function appMuted(app) { return app.nodes.every(n => n.audio?.muted ?? false) }
    function setAppVolume(app, v) {
        v = Math.max(0, Math.min(1, v));
        for (const n of app.nodes) if (n.audio) { n.audio.muted = false; n.audio.volume = v; }
    }
    function toggleAppMute(app) {
        const m = !appMuted(app);
        for (const n of app.nodes) if (n.audio) n.audio.muted = m;
    }
    function debugMixer() {
        return apps.map(a => a.name + " [" + a.key + "] " + Math.round(appVolume(a) * 100) + "%" + (appMuted(a) ? " muted" : "")
                             + " x" + a.nodes.length + " icon=" + a.icon).join("\n") || "no apps";
    }

    PwObjectTracker { objects: [root.sink, root.source] }
    // stream nodes need tracking for their properties and volume to be bound
    PwObjectTracker { objects: Pipewire.nodes.values.filter(n => n.isStream) }

    Connections {
        target: root.sink?.audio ?? null
        function onVolumesChanged() { if (root.ready) root.touched() }
        function onMutedChanged() { if (root.ready) root.touched() }
    }
    Timer { running: true; interval: 1500; onTriggered: root.ready = true }
}
