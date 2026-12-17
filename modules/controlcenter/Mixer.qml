pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell.Services.Pipewire
import Quickshell.Wayland
import qs.config
import qs.services
import qs.widgets
import qs.modules.menu
import qs.modules.settings

// Volume Mixer: output device, master volume and one slider per app playing audio.
// Opened from the CC Sound tile's chevron or a right-click on the bar's volume icon.
AnimatedPanel {
    id: win
    anchors { top: true; right: true }
    margins { top: 6; right: 8 }
    contentWidth: 336
    contentHeight: card.height
    open: Ui.mixerOpen && Ui.onScreen(screenName)
    origin: Item.TopRight
    onDismissed: Ui.mixerOpen = false
    // the style's CC moves: rows cascade in, the screen behind dims and blurs (shared Backdrop)
    moves: ["cascade", "reveal"]
    WlrLayershell.layer: moveOn("reveal") ? WlrLayer.Overlay : WlrLayer.Top
    rowCount: 5   // header, master, "Apps", apps, settings link

    // ── app rows: keyed by app, so a row survives list changes and can animate out ──
    // A row whose app stopped is marked leaving, collapses, then removes itself. Hidden: no animation.
    function sync() {
        const keys = Audio.apps.map(a => a.key);
        const at = k => { for (let j = 0; j < rowModel.count; j++) if (rowModel.get(j).key === k) return j; return -1; };
        for (let i = rowModel.count - 1; i >= 0; i--) {
            const r = rowModel.get(i);
            if (keys.indexOf(r.key) >= 0) continue;
            if (!win.visible) rowModel.remove(i);
            else if (!r.leaving) rowModel.setProperty(i, "leaving", true);
        }
        keys.forEach((k, i) => {
            const j = at(k);
            if (j >= 0) { if (rowModel.get(j).leaving) rowModel.setProperty(j, "leaving", false); return; }
            const prev = i > 0 ? at(keys[i - 1]) : -1;   // keep Audio.apps' order around leaving rows
            rowModel.insert(prev + 1, { key: k, leaving: false });
        });
    }
    ListModel { id: rowModel }
    Connections { target: Audio; function onAppsChanged() { win.sync() } }
    Component.onCompleted: sync()
    onVisibleChanged: if (!visible) sync()   // drop rows that were still on their way out

    readonly property var sinks: Pipewire.nodes.values.filter(n => n.audio && !n.isStream && n.isSink && !Audio.isLabNode(n))

    Glass {
        id: card
        width: parent.width
        height: col.implicitHeight + 24   // follows the app rows as they grow in and collapse out
        radius: Theme.classic ? Theme.radiusPanel : Theme.radiusPanel + 6

        ColumnLayout {
            id: col
            anchors.fill: parent
            anchors.margins: 12
            spacing: 10

            // ── header: back to the Control Center ──
            RowLayout {
                Layout.fillWidth: true
                spacing: 4
                CascadePose { id: cp0; panel: win; row: 0 }
                opacity: cp0.opacity
                transform: [Scale { origin.x: 156; origin.y: 14; xScale: cp0.scale; yScale: cp0.scale }, Translate { y: cp0.y }]
                CircleButton { flat: true; icon: "chevron_left"; iconSize: 22; implicitWidth: 28; implicitHeight: 28
                               onClicked: { Ui.mixerOpen = false; Ui.toggleCC() } }
                Label { text: "Sound"; font.pixelSize: 15; font.weight: Font.DemiBold; Layout.fillWidth: true }
                // pops in on the style's resize spring while the output is past 100%
                Rectangle {
                    id: boostPill
                    readonly property bool on: Audio.volume > 1.001 && !Audio.muted
                    implicitWidth: on ? boostRow.implicitWidth + 12 : 0
                    implicitHeight: 18
                    radius: 9
                    color: Qt.alpha(Theme.boost, 0.2)
                    border.width: 1
                    border.color: Qt.alpha(Theme.boost, 0.45)
                    clip: true
                    opacity: on ? 1 : 0
                    scale: on ? 1 : 0.6
                    Behavior on implicitWidth { RoleAnim { role: "resize" } }
                    Behavior on opacity { RoleAnim { role: boostPill.on ? "fade" : "fadeOut" } }
                    Behavior on scale { RoleAnim { role: "resize" } }
                    Row {
                        id: boostRow
                        anchors.centerIn: parent
                        spacing: 2
                        Icon { icon: "bolt"; size: 12; fill: 1; color: Theme.boost; anchors.verticalCenter: parent.verticalCenter }
                        Label { text: "Boost"; font.pixelSize: 10; font.weight: Font.DemiBold; color: Theme.boost; anchors.verticalCenter: parent.verticalCenter }
                    }
                }
                Label {
                    text: Audio.muted ? "Muted" : Math.round(Audio.volume * 100) + "%"
                    font.pixelSize: 12; font.features: ({ "tnum": 1 })
                    color: boostPill.on ? Theme.boost : Theme.textDim
                    Behavior on color { RoleColor { role: "tint"; ms: 200 } }
                }
            }

            // ── master ──
            Module {
                Layout.fillWidth: true
                implicitHeight: master.implicitHeight + 20
                CascadePose { id: cp1; panel: win; row: 1 }
                opacity: cp1.opacity
                transform: [Scale { origin.x: width / 2; origin.y: height / 2; xScale: cp1.scale; yScale: cp1.scale }, Translate { y: cp1.y }]
                ColumnLayout {
                    id: master
                    anchors.fill: parent
                    anchors.margins: 10
                    spacing: 8
                    Slider {
                        Layout.fillWidth: true
                        icon: Audio.icon
                        to: Audio.volumeMax
                        value: Audio.muted ? 0 : Audio.volume
                        live: win.visible
                        onMoved: v => Audio.setVolume(v)
                    }
                    // Boost: output volume up to 400% (same switch as Audio Lab → Output)
                    Rectangle {
                        id: boostRowItem
                        readonly property bool on: Config.o.outBoost
                        Layout.fillWidth: true
                        implicitHeight: 28
                        radius: 8
                        color: bma.containsMouse ? Theme.hover : "transparent"
                        Behavior on color { RoleColor { role: "tint"; ms: 120; speedScaled: false } }
                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 6
                            anchors.rightMargin: 4
                            spacing: 8
                            Rectangle {
                                implicitWidth: 22; implicitHeight: 22; radius: 11
                                color: boostRowItem.on ? Theme.boost : Qt.rgba(1, 1, 1, 0.14)
                                Behavior on color { RoleColor { role: "tint"; ms: 200 } }
                                Icon {
                                    anchors.centerIn: parent; icon: "bolt"; size: 14; fill: 1
                                    scale: boostRowItem.on ? 1 : 0.85
                                    Behavior on scale { RoleAnim { role: "resize" } }
                                }
                            }
                            Label { text: "Boost"; font.pixelSize: 12; Layout.fillWidth: true }
                            Label {
                                text: "Up to 400%"; font.pixelSize: 11; color: Theme.textDim
                                opacity: boostRowItem.on ? 1 : 0
                                Behavior on opacity { RoleAnim { role: boostRowItem.on ? "fade" : "fadeOut" } }
                            }
                            SToggle {
                                checked: boostRowItem.on
                                color: checked ? Theme.boost : Qt.rgba(1, 1, 1, 0.16)
                                onToggled: Config.o.outBoost = !Config.o.outBoost
                            }
                        }
                        MouseArea {
                            id: bma
                            anchors.fill: parent
                            hoverEnabled: true
                            z: -1
                            onClicked: Config.o.outBoost = !Config.o.outBoost
                        }
                    }
                    // output devices (only worth a list with more than one)
                    Repeater {
                        model: win.sinks.length > 1 ? win.sinks : []
                        Rectangle {
                            id: dev
                            required property var modelData
                            readonly property bool current: Audio.sink === modelData
                            Layout.fillWidth: true
                            implicitHeight: 28
                            radius: 8
                            color: dma.containsMouse ? Theme.hover : "transparent"
                            Behavior on color { RoleColor { role: "tint"; ms: 120; speedScaled: false } }
                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 6
                                anchors.rightMargin: 6
                                spacing: 8
                                Rectangle {
                                    implicitWidth: 22; implicitHeight: 22; radius: 11
                                    color: dev.current ? Theme.accent : Qt.rgba(1, 1, 1, 0.14)
                                    Behavior on color { RoleColor { role: "tint"; ms: 200 } }
                                    Icon { anchors.centerIn: parent; icon: "speaker"; size: 14; fill: 1 }
                                }
                                Label {
                                    text: dev.modelData.description || dev.modelData.nickname || dev.modelData.name
                                    font.pixelSize: 12; elide: Text.ElideRight; Layout.fillWidth: true
                                }
                                Icon {
                                    icon: "check"; size: 16; color: Theme.accent
                                    opacity: dev.current ? 1 : 0
                                    scale: dev.current ? 1 : 0.5
                                    Behavior on opacity { RoleAnim { role: dev.current ? "fade" : "fadeOut" } }
                                    Behavior on scale { RoleAnim { role: "resize" } }
                                }
                            }
                            MouseArea {
                                id: dma
                                anchors.fill: parent
                                hoverEnabled: true
                                onClicked: Audio.useSink(dev.modelData)
                            }
                        }
                    }
                }
            }

            // ── apps ──
            Label {
                text: "Apps"; font.pixelSize: 12; font.weight: Font.DemiBold; color: Theme.textDim; Layout.leftMargin: 4
                CascadePose { id: cp2; panel: win; row: 2 }
                opacity: cp2.opacity
                transform: [Scale { origin.x: 0; origin.y: height / 2; xScale: cp2.scale; yScale: cp2.scale }, Translate { y: cp2.y }]
            }
            Module {
                Layout.fillWidth: true
                implicitHeight: appsCol.implicitHeight + 20
                CascadePose { id: cp3; panel: win; row: 3 }
                opacity: cp3.opacity
                transform: [Scale { origin.x: width / 2; origin.y: height / 2; xScale: cp3.scale; yScale: cp3.scale }, Translate { y: cp3.y }]
                ColumnLayout {
                    id: appsCol
                    anchors.fill: parent
                    anchors.margins: 10
                    anchors.topMargin: -2   // every row brings its own 12 px gap above it
                    spacing: 0
                    Label {
                        visible: rowModel.count === 0
                        opacity: visible ? 1 : 0
                        Behavior on opacity { RoleAnim { role: "fade" } }
                        text: "No apps are playing audio"
                        font.pixelSize: 12; color: Theme.textDim
                        Layout.alignment: Qt.AlignHCenter
                        Layout.topMargin: 16; Layout.bottomMargin: 4
                    }
                    Repeater {
                        model: rowModel
                        Item {
                            id: slot
                            required property string key
                            required property bool leaving
                            required property int index
                            readonly property var live: Audio.apps.find(a => a.key === slot.key) ?? null
                            property var app: null
                            onLiveChanged: if (live) app = live
                            // 0 → 1: grows in on the style's resize spring, collapses on its close spring
                            property real k: 0
                            Component.onCompleted: { if (live) app = live; k = 1; }
                            onLeavingChanged: k = leaving ? 0 : 1
                            Behavior on k {
                                id: bk
                                RoleAnim {
                                    role: bk.targetValue === 0 ? "close" : "resize"
                                    onFinished: if (slot.leaving && slot.k === 0) rowModel.remove(slot.index)
                                }
                            }
                            readonly property real kc: Math.max(0, Math.min(1, k))
                            Layout.fillWidth: true
                            implicitHeight: Math.max(0, (avr.implicitHeight + 12) * k)
                            AppVolumeRow {
                                id: avr
                                y: 12
                                width: parent.width
                                app: slot.app
                                frozen: slot.leaving
                                metering: win.visible
                                opacity: slot.kc
                                transform: Scale {
                                    origin.x: avr.width / 2; origin.y: avr.height / 2
                                    xScale: Theme.popFrom + (1 - Theme.popFrom) * slot.k; yScale: xScale
                                }
                            }
                        }
                    }
                }
            }

            MenuItem {
                text: "Sound Settings…"; onTriggered: { Ui.mixerOpen = false; Ui.openSettings("sound") }
                CascadePose { id: cp4; panel: win; row: 4 }
                opacity: cp4.opacity
                transform: [Scale { origin.x: width / 2; origin.y: height / 2; xScale: cp4.scale; yScale: cp4.scale }, Translate { y: cp4.y }]
            }
        }
    }
}
