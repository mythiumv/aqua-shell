import QtQuick
import qs.config

// iOS home-screen jiggle: drop inside any item to make it wobble while Jiggle mode is on.
// Fast (~4 wobbles/s) small rotation plus a tiny out-of-phase bob, each item on its own phase.
Item {
    id: w
    property real amp: 2.2          // degrees
    property bool active: true      // per-item opt-out
    property bool force: false      // jiggle regardless of the Fun setting (Control Center edit mode)
    readonly property bool on: (Config.o.funJiggle || force) && active && !!parent && parent.visible
    readonly property real offset: Math.random() * Math.PI * 2
    readonly property int period: 230 + Math.floor(Math.random() * 50)
    width: 0; height: 0

    property real t: 0
    NumberAnimation on t {
        running: w.on
        from: 0; to: Math.PI * 2
        duration: w.period
        loops: Animation.Infinite
    }

    Binding {
        target: w.parent
        property: "rotation"
        value: w.amp * Math.sin(w.t + w.offset)
        when: w.on
        restoreMode: Binding.RestoreBindingOrValue
    }
    // smooth edges while tilted (Rectangles are aliased by default)
    Binding {
        target: w.parent
        property: "antialiasing"
        value: true
        when: w.on
        restoreMode: Binding.RestoreBindingOrValue
    }
    Binding {
        target: w.parent
        property: "transformOrigin"
        value: Item.Center
        when: w.on
        restoreMode: Binding.RestoreBindingOrValue
    }
}
