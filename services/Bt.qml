pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Bluetooth

Singleton {
    readonly property var adapter: Bluetooth.defaultAdapter
    readonly property bool available: !!adapter
    readonly property bool enabled: adapter?.enabled ?? false
    readonly property var connected: Bluetooth.devices.values.filter(d => d.connected)
    readonly property string status: !available ? "Unavailable" : !enabled ? "Off" : connected.length ? connected[0].name : "On"

    function toggle() { if (adapter) adapter.enabled = !adapter.enabled }
}
