import QtQuick
import "../services/moves.js" as V

// One row's pose in a panel's cascade (signature move "cascade"): bind an item's scale / y /
// opacity to it. Rest pose (1, 0, 1) when the panel's style has no cascade.
QtObject {
    id: cp
    property var panel
    property int row: 0
    property var from: ({ scale: 1, y: 0, opacity: 1 })
    readonly property var pose: panel && panel.cas ? V.cascadePose(row, panel.cas, panel.casOpening, panel.casNow - panel.casT0, from) : null
    readonly property real scale: pose ? pose.scale : 1
    readonly property real y: pose ? pose.y : 0
    readonly property real opacity: pose ? pose.opacity : 1
    // the panel bumps casPhase just before switching direction: start from where we are
    property Connections _c: Connections {
        target: cp.panel
        function onCasPhaseChanged() { cp.from = cp.pose ?? { scale: 1, y: 0, opacity: 1 } }
    }
}
