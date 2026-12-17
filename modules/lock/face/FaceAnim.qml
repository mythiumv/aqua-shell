import QtQuick

// NumberAnimation driven by the face's motion table (style.js motionTable), the lock/login
// counterpart of widgets/RoleAnim.
//   motion: the table; role: one of its roles; mult: per-site duration multiplier
//   custom: a ready {duration, curve} (signature moves) instead of the role's
NumberAnimation {
    property var motion: null
    property string role: "open"
    property real mult: 1
    property var custom: null
    readonly property var r: (motion && (motion[role] ?? motion.open)) || null
    duration: custom ? custom.duration : r ? Math.max(1, Math.round(r.duration * mult)) : 250
    easing.type: !custom && r ? r.type : Easing.BezierSpline
    easing.bezierCurve: custom ? custom.curve : r && r.curve.length ? r.curve : [0.25, 0.1, 0.25, 1, 1, 1]
    easing.overshoot: r ? r.overshoot : 1.25
}
