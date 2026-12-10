import QtQuick
import QtQuick.Layouts
import QtQuick.Effects
import Quickshell
import Quickshell.Services.Pam
import Quickshell.Widgets
import qs.config
import qs.services
import qs.widgets
import qs.modules.wallpaper

// iOS / macOS lock screen: blurred wallpaper, big clock, password pill
Item {
    id: root
    signal unlocked()
    property string error: ""
    property bool unlocking: false
    readonly property string user: Quickshell.env("USER") ?? ""

    function submit() {
        if (!input.text || pam.active || unlocking) return;
        error = "";
        pam.start();
    }

    PamContext {
        id: pam
        // our own minimal PAM file: just checks your normal login password
        configDirectory: Quickshell.shellPath("pam")
        config: "password.conf"
        onResponseRequiredChanged: if (responseRequired) respond(input.text)
        onCompleted: result => {
            if (result === PamResult.Success) {
                root.unlocking = true;
                out.start();
            } else {
                root.error = "Incorrect password";
                input.text = "";
                shake.restart();
            }
        }
        onError: e => {
            root.error = "Authentication error — " + PamError.toString(e);
            shake.restart();
        }
    }

    // ── background ──
    WallpaperImage {
        anchors.fill: parent
        layer.enabled: true
        layer.effect: MultiEffect {
            blurEnabled: true
            blur: 1.0
            blurMax: 64
            brightness: -0.08
            saturation: 0.2
            autoPaddingEnabled: false
        }
    }
    Rectangle {
        anchors.fill: parent
        gradient: Gradient {
            GradientStop { position: 0; color: Qt.rgba(0, 0, 0, 0.1) }
            GradientStop { position: 1; color: Qt.rgba(0, 0, 0, 0.35) }
        }
    }

    FxItem {
        id: content
        anchors.fill: parent
        opacity: 0
        scale: 1.06

        // ── date + time ──
        ColumnLayout {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.top: parent.top
            anchors.topMargin: parent.height * 0.1
            spacing: -6

            SystemClock { id: clock; precision: SystemClock.Minutes }

            Label {
                Layout.alignment: Qt.AlignHCenter
                text: Qt.formatDateTime(clock.date, "dddd, d MMMM")
                font.pixelSize: 22
                font.weight: Font.DemiBold
                color: Qt.rgba(1, 1, 1, 0.85)
            }
            Label {
                Layout.alignment: Qt.AlignHCenter
                text: Qt.formatDateTime(clock.date, "HH:mm")
                font.pixelSize: 132
                font.weight: Font.Bold
                font.letterSpacing: -3
                color: Qt.rgba(1, 1, 1, 0.9)
            }
        }

        // ── user + password ──
        ColumnLayout {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            anchors.bottomMargin: parent.height * 0.12
            spacing: 10

            ClippingRectangle {
                Layout.alignment: Qt.AlignHCenter
                implicitWidth: 76
                implicitHeight: 76
                radius: 38
                AquaMini { anchors.fill: parent }
                Label {
                    anchors.centerIn: parent
                    text: root.user.charAt(0).toUpperCase()
                    font.pixelSize: 34
                    font.weight: Font.DemiBold
                }
            }
            Label {
                Layout.alignment: Qt.AlignHCenter
                text: root.user
                font.pixelSize: 16
                font.weight: Font.DemiBold
            }

            Item {
                Layout.alignment: Qt.AlignHCenter
                Layout.topMargin: 4
                implicitWidth: 230
                implicitHeight: 34
                transform: Translate { id: shakeX }

                Rectangle {
                    anchors.fill: parent
                    radius: height / 2
                    color: Qt.rgba(1, 1, 1, 0.16)
                    border.width: 1
                    border.color: Qt.rgba(1, 1, 1, 0.18)
                }
                TextInput {
                    id: input
                    anchors.left: parent.left
                    anchors.right: go.left
                    anchors.leftMargin: 16
                    anchors.rightMargin: 6
                    anchors.verticalCenter: parent.verticalCenter
                    echoMode: TextInput.Password
                    passwordCharacter: "●"
                    color: "white"
                    font.family: Theme.font
                    font.pixelSize: 14
                    font.letterSpacing: 1.5
                    focus: true
                    clip: true
                    enabled: !root.unlocking
                    onTextChanged: if (text) root.error = ""
                    Keys.onPressed: e => Sfx.type(e)
                    Keys.onReturnPressed: root.submit()
                    Keys.onEnterPressed: root.submit()
                    Keys.onEscapePressed: e => { if (text) text = ""; else e.accepted = false }

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        visible: !input.text
                        text: "Enter Password"
                        color: Qt.rgba(1, 1, 1, 0.55)
                        font.family: Theme.font
                        font.pixelSize: 14
                    }
                }
                CircleButton {
                    id: go
                    anchors.right: parent.right
                    anchors.rightMargin: 4
                    anchors.verticalCenter: parent.verticalCenter
                    implicitWidth: 26
                    implicitHeight: 26
                    icon: pam.active ? "progress_activity" : "arrow_forward"
                    iconSize: 17
                    opacity: input.text ? 1 : 0
                    Behavior on opacity { NumberAnimation { duration: 150 } }
                    onClicked: root.submit()
                }
            }

            Label {
                Layout.alignment: Qt.AlignHCenter
                text: root.error || "Press Enter to unlock"
                font.pixelSize: 12
                font.weight: Font.Normal
                color: root.error ? "#ffd1cf" : Qt.rgba(1, 1, 1, 0.55)
            }
        }
    }

    // ── motion ──
    Component.onCompleted: { input.forceActiveFocus(); intro.start() }

    ParallelAnimation {
        id: intro
        NumberAnimation { target: content; property: "opacity"; to: 1; duration: 300 }
        NumberAnimation { target: content; property: "scale"; to: 1; duration: Theme.durSpring; easing.type: Easing.OutBack; easing.overshoot: 1.0 }
    }
    ParallelAnimation {
        id: out
        NumberAnimation { target: content; property: "opacity"; to: 0; duration: 220 }
        NumberAnimation { target: content; property: "scale"; to: 1.08; duration: 260; easing.type: Easing.InCubic }
        onFinished: root.unlocked()
    }
    SequentialAnimation {
        id: shake
        NumberAnimation { target: shakeX; property: "x"; to: -14; duration: 50 }
        NumberAnimation { target: shakeX; property: "x"; to: 12; duration: 70 }
        NumberAnimation { target: shakeX; property: "x"; to: -8; duration: 70 }
        NumberAnimation { target: shakeX; property: "x"; to: 5; duration: 60 }
        NumberAnimation { target: shakeX; property: "x"; to: 0; duration: 60 }
    }
}
