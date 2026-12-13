pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Services.Pipewire

Singleton {
    id: root
    readonly property PwNode sink: Pipewire.defaultAudioSink
    readonly property PwNode source: Pipewire.defaultAudioSource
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
