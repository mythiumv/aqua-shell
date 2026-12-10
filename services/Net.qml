pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Networking

Singleton {
    id: root
    readonly property var devices: Networking.devices.values
    readonly property var wired: devices.find(d => d.type === DeviceType.Wired && d.connected) ?? null
    readonly property var wifi: devices.find(d => d.type === DeviceType.Wifi) ?? null
    readonly property var wifiNet: wifi ? (wifi.networks.values.find(n => n.connected) ?? null) : null
    readonly property bool wifiEnabled: Networking.wifiEnabled
    readonly property bool connected: !!wired || !!wifiNet
    readonly property string title: wired ? "Ethernet" : "Wi-Fi"
    readonly property string status: wired ? "Connected" : wifiNet ? wifiNet.name : wifi ? (wifiEnabled ? "Not Connected" : "Off") : "Unavailable"
    readonly property string icon: {
        if (wired) return "lan";
        if (wifiNet) {
            const s = wifiNet.signalStrength;
            return s > 0.66 ? "wifi" : s > 0.33 ? "wifi_2_bar" : "wifi_1_bar";
        }
        return wifi && wifiEnabled ? "wifi_find" : "wifi_off";
    }

    function toggleWifi() { Networking.wifiEnabled = !Networking.wifiEnabled }
}
