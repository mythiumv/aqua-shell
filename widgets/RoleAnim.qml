import QtQuick
import qs.config
import "../services/motion.js" as M

// A NumberAnimation driven by a motion role of the current Animation style (Theme.m).
//   role: open | close | fade | fadeOut | move | resize | press | tint | page
//   ms: this site's duration under HyperOS 4 (default: the role's), kept in proportion for
//       curve-based styles; spring styles use the spring's own time
//   speedScaled: false for sites that ignore the Speed setting
//   overshootOverride: this site's OutBack overshoot (Qt-easing styles only)
NumberAnimation {
    id: a
    property string role: "open"
    property real ms: NaN
    property bool speedScaled: true
    property real overshootOverride: NaN
    // fadeOut only: hold solid while the close motion runs, then fade (motion.js resolve)
    property bool held: false
    // a ready spring curve {duration, curve} (signature moves) instead of the role's
    property var custom: null
    readonly property var r: Theme.m[role] ?? Theme.m.open
    function _check() { if (!Theme.m[role]) console.warn("RoleAnim: unknown motion role", role) }
    onRoleChanged: _check()
    Component.onCompleted: _check()
    duration: custom ? custom.duration : held && r.heldDuration ? r.heldDuration : M.siteDuration(r, ms, speedScaled)
    easing.type: !custom && r.kind === "qt" ? Theme.easing(r.easing) : Easing.BezierSpline
    easing.bezierCurve: custom ? custom.curve : held && r.heldCurve ? r.heldCurve : r.curve
    easing.overshoot: isNaN(overshootOverride) ? r.overshoot : overshootOverride
}
