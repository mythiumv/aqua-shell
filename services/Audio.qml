pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Pipewire
import qs.config
import "pwconf.js" as P

Singleton {
    id: root
    // the real output and mic: while Audio Lab routes through its virtual devices, volume and mute
    // keep acting on the real ones
    readonly property PwNode sink: eqOn && realSink ? realSink : Pipewire.defaultAudioSink
    readonly property PwNode source: micRouted && realMic ? realMic : Pipewire.defaultAudioSource
    readonly property real micVolume: source?.audio?.volume ?? 0
    readonly property real micMax: Config.o.micBoost ? 5 : 1
    readonly property real volumeMax: Config.o.outBoost ? 1.5 : 1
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
        sink.audio.volume = Math.max(0, Math.min(volumeMax, v));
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
    // Boost off: bring a boosted mic / output back down to 100%
    Connections {
        target: Config.o
        function onMicBoostChanged() { if (!Config.o.micBoost && root.micVolume > 1) root.setMicVolume(1) }
        function onOutBoostChanged() { if (!Config.o.outBoost && root.volume > 1 && root.sink?.audio) root.sink.audio.volume = 1 }
    }
    // ═══ Audio Lab ═══ (Settings → Audio Lab; configs in services/pwconf.js, each its own pipewire)
    //   mic effect  real mic → filter chain → aqua_fx_mic
    //   share       mic (or the effect) + chosen apps → aqua_mic_in → aqua_mic (services/audio-share.py)
    //   EQ          apps → aqua_eq (10 bands) → the real output
    // The last virtual device in each chain becomes the default, so apps on "Default" get it. Volume,
    // mute and the device lists keep acting on the real mic and output (micReal, eqTarget).
    readonly property bool fxOn: !!P.MIC_FX[Config.o.micFx]
    readonly property bool shareOn: Config.o.shareOn
    readonly property bool eqOn: Config.o.eqOn
    readonly property bool micRouted: fxOn || shareOn
    readonly property PwNode realMic: _node(Config.o.micReal)
    readonly property PwNode realSink: _node(Config.o.eqTarget)
    function _node(name) { return name ? Pipewire.nodes.values.find(n => n.name === name && !n.isStream) ?? null : null }
    function isLabNode(n) { return (n?.name ?? "").startsWith("aqua_") }

    // remember the real devices before a virtual one takes over the default
    function _keepRealMic() { const d = Pipewire.defaultAudioSource; if (d && !isLabNode(d)) Config.o.micReal = d.name }
    function _keepRealSink() { const d = Pipewire.defaultAudioSink; if (d && !isLabNode(d)) Config.o.eqTarget = d.name }

    // pick a device; while routed, the chain switches to listening to (or playing on) it instead
    function useSource(node) {
        if (micRouted) Config.o.micReal = node.name;
        else Pipewire.preferredDefaultAudioSource = node;
    }
    function useSink(node) {
        if (eqOn) Config.o.eqTarget = node.name;
        else Pipewire.preferredDefaultAudioSink = node;
    }

    // ── which virtual device is the default ──
    readonly property string _wantSource: shareOn ? P.SHARE_MIC : fxOn ? P.FX_MIC : ""
    readonly property PwNode _wantSourceNode: _node(_wantSource)
    readonly property PwNode _wantSinkNode: eqOn ? _node(P.EQ_NAME) : null
    on_WantSourceNodeChanged: if (labReady && _wantSourceNode) Pipewire.preferredDefaultAudioSource = _wantSourceNode
    on_WantSinkNodeChanged: if (labReady && _wantSinkNode) Pipewire.preferredDefaultAudioSink = _wantSinkNode
    Connections {
        target: Config.o
        function onMicFxChanged() { if (P.MIC_FX[Config.o.micFx]) Config.o.micFxLast = Config.o.micFx; root._micRouteChanged() }
        function onShareOnChanged() { root._micRouteChanged() }
        function onEqOnChanged() {
            if (!root.labReady) return;
            if (root.eqOn) root._keepRealSink();
            else if (root.realSink) Pipewire.preferredDefaultAudioSink = root.realSink;
        }
        function onEqGainsChanged() { eqApply.restart() }
        function onShareAppsChanged() { root.syncShare() }
    }
    function _micRouteChanged() {
        if (!labReady) return;
        if (micRouted) _keepRealMic();
        else if (realMic) Pipewire.preferredDefaultAudioSource = realMic;
        syncShare();
    }

    // ── the processes ──
    // a crashed or SIGKILLed shell leaves them running: clear every aqua-*.conf pipewire first;
    // nothing starts before both that and the settings are done (else the cleanup kills it)
    property bool _cleaned: false
    readonly property bool labReady: _cleaned && Config.loaded
    onLabReadyChanged: if (labReady) { if (micRouted) _keepRealMic(); if (eqOn) _keepRealSink(); }
    Process {
        running: true
        command: ["sh", "-c", 'for p in $(pgrep -x pipewire -u "$(id -u)"); do tr "\\0" " " < /proc/$p/cmdline | grep -qE "/aqua-[a-z]+\\.conf" && kill $p; done; true']
        onExited: root._cleaned = true
    }
    PwChild {
        name: "fx"
        want: root.labReady && root.fxOn && !!Config.o.micReal
        conf: P.micFx(Config.o.micFx, Config.o.micReal)
    }
    PwChild {
        name: "share"
        want: root.labReady && root.shareOn
        conf: P.share()
    }
    PwChild {
        name: "eq"
        want: root.labReady && root.eqOn && !!Config.o.eqTarget
        conf: P.eq(Config.o.eqTarget)   // starts flat; the gains go in live (eqApply), so dragging never restarts it
    }

    // ── share: keep the links into the Aqua Mic in step with the apps you picked ──
    readonly property PwNode _shareMix: _node(P.SHARE_IN)
    readonly property PwNode _fxNode: _node(P.FX_MIC)
    readonly property string shareFeed: fxOn ? P.FX_MIC : Config.o.micReal
    on_ShareMixChanged: syncShare()
    on_FxNodeChanged: syncShare()
    onShareFeedChanged: syncShare()
    onAppsChanged: syncShare()
    function syncShare() { if (shareOn) shareTimer.restart() }
    // CC tile: effect on/off (the last one used), scroll steps through effects / EQ presets
    function toggleFx() { Config.o.micFx = fxOn ? "" : (P.MIC_FX[Config.o.micFxLast] ? Config.o.micFxLast : P.MIC_FX_ORDER[0]) }
    function stepFx(d) {
        const o = P.MIC_FX_ORDER, i = o.indexOf(fxOn ? Config.o.micFx : Config.o.micFxLast);
        Config.o.micFx = o[((i < 0 ? 0 : i + d) % o.length + o.length) % o.length];
    }
    function stepEq(d) {
        const o = P.EQ_ORDER, i = o.indexOf(P.presetOf(eqGains));
        setEqGains(P.EQ_PRESETS[o[((i < 0 ? 0 : i + d) % o.length + o.length) % o.length]].gains);
        Config.o.eqOn = true;
    }
    function toggleShareApp(key) {
        const a = (Config.o.shareApps ?? []).slice(), i = a.indexOf(key);
        if (i >= 0) a.splice(i, 1); else a.push(key);
        Config.o.shareApps = a;
    }
    Timer {
        id: shareTimer
        interval: 200
        onTriggered: if (shareSync.running) restart(); else shareSync.running = true
    }
    Process {
        id: shareSync
        command: ["python3", Qt.resolvedUrl("audio-share.py").toString().replace("file://", ""), root.shareFeed].concat(Config.o.shareApps ?? [])
    }

    // ── EQ: gains go to the running filter as live params ──
    readonly property PwNode _eqNode: _node(P.EQ_NAME)
    on_EqNodeChanged: if (_eqNode) eqApply.restart()
    function setEqGains(g) { Config.o.eqGains = g.map(x => Math.round(Math.max(-P.EQ_MAX_DB, Math.min(P.EQ_MAX_DB, x)) * 2) / 2) }
    function setEqBand(i, db) { const g = eqGains.slice(); g[i] = db; setEqGains(g) }
    readonly property var eqGains: (Config.o.eqGains?.length === 10) ? Config.o.eqGains : P.EQ_PRESETS.flat.gains
    Timer {
        id: eqApply
        interval: 40
        onTriggered: {
            if (!root._eqNode) return;
            if (eqSet.running) { restart(); return; }
            eqSet.command = ["pw-cli", "s", String(root._eqNode.id), "Props", P.eqParams(root.eqGains)];
            eqSet.running = true;
        }
    }
    Process { id: eqSet }

    function toggleMic() { if (source?.audio) source.audio.muted = !source.audio.muted }

    // ── Volume mixer: apps playing audio, grouped per app (a browser's tabs share one slider) ──
    readonly property var streams: Pipewire.nodes.values.filter(n => n.isStream && n.audio && isPlayback(n))
    // only bound streams: PipeWire empties a stream's properties just before it goes away, and an
    // unbound one has none yet; either would show up as a nameless 0% row
    function isPlayback(n) { return n.ready && !isLabNode(n) && (n.properties?.["media.class"] ?? "") === "Stream/Output/Audio" }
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
