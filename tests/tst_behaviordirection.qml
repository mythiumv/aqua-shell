import QtQuick
import QtTest

// Pins a Qt quirk the open/close Behaviors rely on: when a toggle changes a value that has a
// Behavior, the animation starts before its own `open ? …` bindings update, so it runs with the
// previous state's settings. Behavior.targetValue is already the new value, so direction is
// read from it (widgets/AnimatedPanel.qml and the other open/close panels).
TestCase {
    name: "BehaviorDirection"
    property bool open: false
    property var viaOpen: []
    property var viaTarget: []
    Item {
        scale: open ? 1 : 0.5
        Behavior on scale { NumberAnimation { duration: open ? 101 : 909; onRunningChanged: if (running) viaOpen.push(duration) } }
    }
    Item {
        scale: open ? 1 : 0.5
        Behavior on scale { id: b; NumberAnimation { duration: b.targetValue === 1 ? 101 : 909; onRunningChanged: if (running) viaTarget.push(duration) } }
    }
    function test_targetValueKnowsDirection() {
        for (let i = 0; i < 4; i++) { open = !open; wait(1000); }
        compare(viaTarget, [101, 909, 101, 909]);
        verify(JSON.stringify(viaOpen) !== JSON.stringify([101, 909, 101, 909]), "Qt fixed the lag: " + viaOpen);
    }
}
