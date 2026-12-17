//@ pragma UseQApplication
// Aqua login screen: a greetd greeter with the same look as Aqua's lock screen.
// Standalone on purpose: it runs as the "greeter" user, which can't read ~/.config,
// so it uses no qs.* modules. Installed to /etc/greetd/aqua/ by greeter/install.sh.
//
// Preview inside your session (no login happens, quits itself after a while):
//   AQUA_GREETER_PREVIEW=1 qs -p ~/.config/quickshell/aqua/greeter/shell.qml
import QtQuick
import QtQuick.Layouts
import QtQuick.Effects
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Services.Greetd

ShellRoot {
    id: shell

    // ── settings ──
    readonly property string here: Quickshell.shellDir
    readonly property bool preview: Quickshell.env("AQUA_GREETER_PREVIEW") === "1"
    readonly property string defaultUser: "myth"
    readonly property var session: ["start-hyprland"]
    readonly property string font: "Adwaita Sans"
    readonly property string iconFont: "Material Symbols Rounded"

    PanelWindow {
        id: win
        anchors { top: true; bottom: true; left: true; right: true }
        exclusionMode: ExclusionMode.Ignore
        color: "black"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "aqua-greeter"
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

        Item {
            id: root
            anchors.fill: parent
            property string user: shell.defaultUser
            property string error: ""
            property bool busy: false
            property bool leaving: false

            function submit() {
                if (!input.text || busy || leaving) return;
                error = "";
                if (shell.preview || !Greetd.available) {
                    error = shell.preview ? "Preview — no login happens here" : "greetd is not running";
                    shake.restart();
                    return;
                }
                busy = true;
                Greetd.createSession(root.user);
            }
            function fail(msg) {
                busy = false;
                error = msg;
                input.text = "";
                shake.restart();
                if (Greetd.state !== GreetdState.Inactive) Greetd.cancelSession();
                input.forceActiveFocus();
            }

            Connections {
                target: Greetd
                function onAuthMessage(message, error, responseRequired, echoResponse) {
                    if (responseRequired) Greetd.respond(input.text);
                    else if (error) root.error = message;
                }
                function onAuthFailure(message) { root.fail("Incorrect password"); }
                function onError(e) { root.fail("Login error — " + e); }
                function onReadyToLaunch() {
                    root.leaving = true;
                    out.start();
                }
            }

            // ── background (same treatment as the lock screen) ──
            Rectangle {
                anchors.fill: parent
                visible: wall.status !== Image.Ready
                gradient: Gradient {
                    GradientStop { position: 0.0; color: "#1d3fa8" }
                    GradientStop { position: 0.55; color: "#5b21b6" }
                    GradientStop { position: 1.0; color: "#be185d" }
                }
            }
            Image {
                id: wall
                anchors.fill: parent
                source: "file://" + shell.here + "/wallpaper.jpg"
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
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

            Item {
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

                    Text {
                        Layout.alignment: Qt.AlignHCenter
                        text: Qt.formatDateTime(clock.date, "dddd, d MMMM")
                        font.family: shell.font
                        font.pixelSize: 22
                        font.weight: Font.DemiBold
                        color: Qt.rgba(1, 1, 1, 0.85)
                    }
                    Text {
                        Layout.alignment: Qt.AlignHCenter
                        text: Qt.formatDateTime(clock.date, "HH:mm")
                        font.family: shell.font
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

                    Rectangle {
                        Layout.alignment: Qt.AlignHCenter
                        implicitWidth: 76
                        implicitHeight: 76
                        radius: 38
                        gradient: Gradient {
                            GradientStop { position: 0.0; color: "#1d3fa8" }
                            GradientStop { position: 0.55; color: "#5b21b6" }
                            GradientStop { position: 1.0; color: "#be185d" }
                        }
                        Text {
                            anchors.centerIn: parent
                            text: root.user.charAt(0).toUpperCase()
                            font.family: shell.font
                            font.pixelSize: 34
                            font.weight: Font.DemiBold
                            color: "white"
                        }
                    }

                    // user name: click it to log in as someone else
                    Item {
                        Layout.alignment: Qt.AlignHCenter
                        implicitWidth: Math.max(120, nameText.implicitWidth + 24)
                        implicitHeight: 24
                        Text {
                            id: nameText
                            anchors.centerIn: parent
                            visible: !nameEdit.visible
                            text: root.user
                            font.family: shell.font
                            font.pixelSize: 16
                            font.weight: Font.DemiBold
                            color: "white"
                        }
                        MouseArea {
                            anchors.fill: parent
                            visible: !nameEdit.visible
                            cursorShape: Qt.PointingHandCursor
                            onClicked: { nameEdit.text = root.user; nameEdit.visible = true; nameEdit.forceActiveFocus(); nameEdit.selectAll() }
                        }
                        TextInput {
                            id: nameEdit
                            anchors.centerIn: parent
                            width: parent.width
                            visible: false
                            horizontalAlignment: TextInput.AlignHCenter
                            font.family: shell.font
                            font.pixelSize: 16
                            font.weight: Font.DemiBold
                            color: "white"
                            selectionColor: "#0a84ff"
                            function done() {
                                if (text.trim()) root.user = text.trim();
                                visible = false;
                                input.forceActiveFocus();
                            }
                            Keys.onReturnPressed: done()
                            Keys.onEnterPressed: done()
                            Keys.onEscapePressed: { visible = false; input.forceActiveFocus() }
                            onActiveFocusChanged: if (!activeFocus && visible) done()
                        }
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
                            font.family: shell.font
                            font.pixelSize: 14
                            font.letterSpacing: 1.5
                            focus: true
                            clip: true
                            enabled: !root.leaving
                            onTextChanged: if (text) root.error = ""
                            Keys.onReturnPressed: root.submit()
                            Keys.onEnterPressed: root.submit()
                            Keys.onEscapePressed: text = ""

                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                visible: !input.text
                                text: "Enter Password"
                                color: Qt.rgba(1, 1, 1, 0.55)
                                font.family: shell.font
                                font.pixelSize: 14
                            }
                        }
                        Rectangle {
                            id: go
                            anchors.right: parent.right
                            anchors.rightMargin: 4
                            anchors.verticalCenter: parent.verticalCenter
                            width: 26; height: 26; radius: 13
                            color: goMouse.containsMouse ? Qt.rgba(1, 1, 1, 0.34) : Qt.rgba(1, 1, 1, 0.24)
                            opacity: input.text ? 1 : 0
                            Behavior on opacity { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }
                            Text {
                                anchors.centerIn: parent
                                text: root.busy ? "progress_activity" : "arrow_forward"
                                font.family: shell.iconFont
                                font.pixelSize: 17
                                color: "white"
                                RotationAnimation on rotation { running: root.busy; from: 0; to: 360; duration: 900; loops: Animation.Infinite }
                            }
                            MouseArea { id: goMouse; anchors.fill: parent; hoverEnabled: true; onClicked: root.submit() }
                        }
                    }

                    Text {
                        Layout.alignment: Qt.AlignHCenter
                        text: root.error || "Press Enter to log in"
                        font.family: shell.font
                        font.pixelSize: 12
                        color: root.error ? "#ffd1cf" : Qt.rgba(1, 1, 1, 0.55)
                    }
                }

                // ── power ──
                Row {
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    anchors.margins: 28
                    spacing: 14
                    Repeater {
                        model: [
                            { icon: "bedtime", label: "Sleep", cmd: ["systemctl", "suspend"] },
                            { icon: "restart_alt", label: "Restart", cmd: ["systemctl", "reboot"] },
                            { icon: "power_settings_new", label: "Shut Down", cmd: ["systemctl", "poweroff"] }
                        ]
                        delegate: Column {
                            required property var modelData
                            spacing: 6
                            Rectangle {
                                anchors.horizontalCenter: parent.horizontalCenter
                                width: 44; height: 44; radius: 22
                                color: pm.containsMouse ? Qt.rgba(1, 1, 1, 0.26) : Qt.rgba(1, 1, 1, 0.14)
                                border.width: 1
                                border.color: Qt.rgba(1, 1, 1, 0.14)
                                scale: pm.pressed ? 0.92 : 1
                                Behavior on color { ColorAnimation { duration: 120 } }
                                Behavior on scale { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
                                Text {
                                    anchors.centerIn: parent
                                    text: modelData.icon
                                    font.family: shell.iconFont
                                    font.pixelSize: 22
                                    color: "white"
                                }
                                MouseArea {
                                    id: pm
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: if (!shell.preview) Quickshell.execDetached(modelData.cmd)
                                }
                            }
                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: modelData.label
                                font.family: shell.font
                                font.pixelSize: 11
                                font.weight: Font.Medium
                                color: Qt.rgba(1, 1, 1, pm.containsMouse ? 0.85 : 0.55)
                            }
                        }
                    }
                }
            }

            // ── motion ──
            Component.onCompleted: { input.forceActiveFocus(); intro.start() }

            ParallelAnimation {
                id: intro
                NumberAnimation { target: content; property: "opacity"; to: 1; duration: 300; easing.type: Easing.OutCubic }
                NumberAnimation { target: content; property: "scale"; to: 1; duration: 520; easing.type: Easing.OutBack; easing.overshoot: 1.0 }
            }
            ParallelAnimation {
                id: out
                NumberAnimation { target: content; property: "opacity"; to: 0; duration: 220; easing.type: Easing.OutCubic }
                NumberAnimation { target: content; property: "scale"; to: 1.08; duration: 260; easing.type: Easing.InCubic }
                onFinished: Greetd.launch(shell.session, [], true)
            }
            SequentialAnimation {
                id: shake
                NumberAnimation { target: shakeX; property: "x"; to: -14; duration: 50 }
                NumberAnimation { target: shakeX; property: "x"; to: 12; duration: 70 }
                NumberAnimation { target: shakeX; property: "x"; to: -8; duration: 70 }
                NumberAnimation { target: shakeX; property: "x"; to: 5; duration: 60 }
                NumberAnimation { target: shakeX; property: "x"; to: 0; duration: 60 }
            }

            // preview mode closes itself so it can't trap your keyboard
            Timer { running: shell.preview; interval: 15000; onTriggered: Qt.quit() }
        }
    }
}
