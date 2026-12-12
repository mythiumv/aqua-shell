import QtQuick
import "../services/moves.js" as V

// One island content layer's pose under the island's signature move (islandMorph / islandSplit):
// bind the layer's opacity / scale / blur to it. Without a move: plain shown (1) / hidden (0), and
// the layer's own Behaviors animate as before.
QtObject {
    id: ip
    property var island            // needs: move (params or null), moveNow (ms), kick()
    property bool shown: false
    property var from: shown ? ({ opacity: 1, scale: 1, blur: 0 }) : ({ opacity: 0, scale: 1, blur: 0 })
    property real t0: -1e9
    // params for this layer: moveFn() (read fresh, so a mode change sees the new value) or island.move
    property var moveFn: null
    readonly property var move: moveFn ? moveFn() : (island ? island.move : null)
    function _t() { return V.elapsed(island.moveRunning, island.moveNow, t0); }   // stopped clock = settled
    readonly property var pose: move ? V.contentPose(shown, V.elapsed(island.moveRunning, island.moveNow, t0), move, from) : null
    readonly property real opacity: pose ? pose.opacity : (shown ? 1 : 0)
    readonly property real scale: pose ? pose.scale : 1
    readonly property real blur: pose ? pose.blur : 0

    onShownChanged: {
        const m = moveFn ? moveFn() : island.move;
        if (!m) return;
        // the pose it had a moment ago, with the old direction: the new move starts there
        const was = V.contentPose(!shown, _t(), m, from);
        from = { opacity: was.opacity, scale: was.scale, blur: was.blur };
        t0 = Date.now();
        island.kick();
    }
}
