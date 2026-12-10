pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Bluetooth
import Quickshell.Networking
import Quickshell.Io
import qs.config
import qs.services
import qs.widgets

ColumnLayout {
    id: page
    spacing: 22
    property string connecting: ""
    property string password: ""

    // password goes in through stdin (nmcli --ask), never on the command line
    function join(ssid, pw) {
        nm.pw = pw;
        nm.command = ["nmcli", "--ask", "dev", "wifi", "connect", ssid];
        nm.running = true;
        connecting = "";
    }
    Process {
        id: nm
        property string pw
        stdinEnabled: true
        onStarted: { write(pw + "\n"); pw = ""; }
    }

    SGroup {
        title: "Network"
        SRow {
            title: Net.wired ? "Ethernet" : "Wi-Fi"
            subtitle: Net.wired ? "Connected" + (Net.wired.linkSpeed ? " · " + Net.wired.linkSpeed + " Mb/s" : "") : Net.status
            icon: Net.icon
            iconColor: Net.connected ? Theme.accent : "#636366"
        }
        SRow {
            visible: !!Net.wifi
            title: "Wi-Fi"
            SToggle { checked: Net.wifiEnabled; onToggled: Net.toggleWifi() }
        }
    }

    SGroup {
        visible: !!Net.wifi && Net.wifiEnabled
        title: "Wi-Fi networks"
        Repeater {
            model: Net.wifi ? Net.wifi.networks.values.filter(n => n.name).sort((a, b) => b.signalStrength - a.signalStrength).slice(0, 12) : []
            SRow {
                id: w
                required property var modelData
                title: modelData.name
                subtitle: modelData.connected ? "Connected" : modelData.known ? "Saved" : ""
                icon: modelData.signalStrength > 0.66 ? "wifi" : modelData.signalStrength > 0.33 ? "wifi_2_bar" : "wifi_1_bar"
                iconColor: modelData.connected ? Theme.accent : "#636366"
                STextField {
                    visible: page.connecting === w.modelData.name
                    implicitWidth: 160
                    placeholder: "Password"
                    onEdited: t => page.password = t
                    onAccepted: t => page.join(w.modelData.name, t)
                }
                SButton {
                    visible: !w.modelData.connected
                    text: "Connect"
                    onClicked: {
                        if (w.modelData.known) w.modelData.connect();
                        else page.connecting = w.modelData.name;
                    }
                }
                SButton { visible: w.modelData.connected; text: "Disconnect"; onClicked: w.modelData.disconnect() }
            }
        }
    }

    SGroup {
        title: "Bluetooth"
        footer: Bt.available ? "" : "No Bluetooth adapter found (is bluetooth.service running, and is there a dongle?)."
        SRow {
            title: "Bluetooth"
            subtitle: Bt.status
            icon: "bluetooth"
            iconColor: Bt.enabled ? Theme.accent : "#636366"
            SToggle { visible: Bt.available; checked: Bt.enabled; onToggled: Bt.toggle() }
        }
        Repeater {
            model: Bt.enabled ? Bluetooth.devices.values.filter(d => d.paired || d.connected) : []
            SRow {
                id: b
                required property var modelData
                title: modelData.name || modelData.address
                subtitle: modelData.connected ? "Connected" : "Not connected"
                SButton { text: b.modelData.connected ? "Disconnect" : "Connect"; onClicked: b.modelData.connected ? b.modelData.disconnect() : b.modelData.connect() }
            }
        }
    }
}
