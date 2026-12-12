pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Widgets
import Quickshell.Services.Notifications
import qs.config
import qs.services
import qs.widgets

// macOS/iOS notification banner
Glass {
    id: root
    required property var notif
    property real now: Date.now()
    readonly property bool hovered: hover.hovered
    readonly property var extraActions: (notif?.actions ?? []).filter(a => a.identifier !== "default")

    radius: 18
    implicitWidth: 360
    implicitHeight: content.implicitHeight + 24
    color: hovered ? Qt.rgba(0.17, 0.17, 0.18, 0.55) : Theme.glass
    Behavior on color { RoleColor { ms: 140; speedScaled: false } }

    Wiggle {}

    HoverHandler { id: hover }

    MouseArea {
        anchors.fill: parent
        z: -1
        acceptedButtons: Qt.LeftButton | Qt.MiddleButton
        onClicked: m => m.button === Qt.MiddleButton ? Notifs.dismiss(root.notif) : Notifs.invokeDefault(root.notif)
    }

    RowLayout {
        id: content
        anchors.fill: parent
        anchors.margins: 12
        spacing: 11

        AppIcon {
            Layout.alignment: Qt.AlignTop
            size: 36
            source: root.notif ? Notifs.iconFor(root.notif) : ""
        }

        ColumnLayout {
            Layout.fillWidth: true
            Layout.alignment: Qt.AlignTop
            spacing: 2

            RowLayout {
                Layout.fillWidth: true
                spacing: 6
                Label {
                    Layout.fillWidth: true
                    text: root.notif?.summary || root.notif?.appName || ""
                    font.pixelSize: 13
                    font.weight: Font.Bold
                }
                Label {
                    text: root.notif ? Notifs.ago(root.notif, root.now) : ""
                    font.pixelSize: 11
                    color: Theme.textFaint
                }
            }
            Label {
                Layout.fillWidth: true
                visible: text !== ""
                text: root.notif?.body ?? ""
                textFormat: Text.StyledText
                wrapMode: Text.Wrap
                maximumLineCount: 3
                font.pixelSize: 13
                font.weight: Font.Normal
                color: Qt.rgba(0.96, 0.96, 0.97, 0.85)
                linkColor: Theme.accent
                onLinkActivated: l => Qt.openUrlExternally(l)
            }
            RowLayout {
                Layout.topMargin: 6
                Layout.fillWidth: true
                visible: root.extraActions.length > 0
                spacing: 6
                Repeater {
                    model: root.extraActions
                    Rectangle {
                        id: act
                        required property var modelData
                        Layout.fillWidth: true
                        implicitHeight: 26
                        radius: 8
                        color: am.containsMouse ? Qt.rgba(1, 1, 1, 0.2) : Qt.rgba(1, 1, 1, 0.12)
                        Label {
                            anchors.centerIn: parent
                            width: parent.width - 12
                            horizontalAlignment: Text.AlignHCenter
                            text: act.modelData.text
                            font.pixelSize: 12
                        }
                        MouseArea {
                            id: am
                            anchors.fill: parent
                            hoverEnabled: true
                            onClicked: act.modelData.invoke()
                        }
                    }
                }
            }
        }

        ClippingRectangle {
            Layout.alignment: Qt.AlignTop
            visible: Notifs.thumbFor(root.notif) !== ""
            implicitWidth: 40
            implicitHeight: 40
            radius: 8
            color: "transparent"
            Image {
                anchors.fill: parent
                source: Notifs.thumbFor(root.notif)
                fillMode: Image.PreserveAspectCrop
                sourceSize: Qt.size(96, 96)
                asynchronous: true
            }
        }
    }

    // macOS-style close button in the top-left corner
    CircleButton {
        x: -7
        y: -7
        implicitWidth: 20
        implicitHeight: 20
        icon: "close"
        iconSize: 13
        color: Qt.rgba(0.25, 0.25, 0.27, 0.95)
        opacity: root.hovered ? 1 : 0
        visible: opacity > 0
        Behavior on opacity { RoleAnim { role: "fade"; ms: 120; speedScaled: false } }
        onClicked: Notifs.dismiss(root.notif)
    }

    Connections {
        target: root.notif ?? null
        function onClosed() { Notifs.removePopup(root.notif) }
    }
}
