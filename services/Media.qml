pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Services.Mpris

Singleton {
    id: root
    readonly property var players: Mpris.players.values
    // remember the last player that was playing, so pausing doesn't jump to another one
    readonly property MprisPlayer playingPlayer: players.find(p => p.isPlaying) ?? null
    property MprisPlayer last: null
    onPlayingPlayerChanged: if (playingPlayer) last = playingPlayer
    readonly property MprisPlayer active: playingPlayer ?? (players.includes(last) ? last : null) ?? players[0] ?? null
    readonly property bool playing: active?.isPlaying ?? false

    function fmt(s) {
        if (!isFinite(s) || s < 0) return "0:00";
        s = Math.floor(s);
        return Math.floor(s / 60) + ":" + String(s % 60).padStart(2, "0");
    }

    // MPRIS position does not tick on its own
    Timer {
        running: root.playing
        interval: 1000
        repeat: true
        onTriggered: root.active?.positionChanged()
    }
}
