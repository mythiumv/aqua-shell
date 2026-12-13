import QtQuick
import QtQuick.Layouts
import qs.config
import qs.services
import qs.widgets

// The whole Claude UI; hosted by ClaudePanel (floating) or ClaudeWindow (popped out). State lives in Claude.
Item {
    id: root
    property bool popped: false
    property bool sidebarOpen: true
    property var confirmFn: null   // switching chats mid-task waits for "Stop the current task?"

    function guarded(fn) {
        if (Claude.state.busy || Claude.state.pending.length) confirmFn = fn;
        else fn();
    }

    // back to typing once a card is answered
    readonly property int pendingCount: Claude.state.pending.length
    onPendingCountChanged: if (pendingCount === 0) composer.focusInput()

    // the text box takes the keyboard whenever the Claude UI is shown
    onVisibleChanged: if (visible) composer.focusInput()
    Connections {
        target: Ui
        function onClaudeOpenChanged() { if (Ui.claudeOpen) composer.focusInput() }
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 10
        spacing: 8

        // header
        RowLayout {
            Layout.fillWidth: true
            spacing: 4
            CircleButton { flat: true; icon: root.popped ? "dock_to_right" : "expand_less"; onClicked: root.popped ? (Ui.claudePopped = false) : (Ui.claudeOpen = false) }
            CircleButton { flat: true; icon: "side_navigation"; on: root.sidebarOpen; onClicked: root.sidebarOpen = !root.sidebarOpen }
            Image {
                Layout.leftMargin: 6
                source: "../../assets/claude.svg"
                sourceSize: Qt.size(18, 18)
                opacity: 0.9
            }
            Label {
                Layout.fillWidth: true
                Layout.leftMargin: 4
                text: (Claude.sessions.find(s => s.id === Claude.state.sessionId)?.title) || "New chat"
                font.pixelSize: 15
                font.weight: Font.DemiBold
                textFormat: Text.PlainText
            }
            CircleButton { flat: true; icon: "edit_square"; onClicked: root.guarded(() => Claude.newChat()) }
            CircleButton { flat: true; visible: !root.popped; icon: "open_in_new"; onClicked: Ui.claudePopped = true }
        }

        RowLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 10

            Sidebar {
                Layout.preferredWidth: 220
                Layout.maximumWidth: 220
                Layout.fillWidth: false
                Layout.fillHeight: true
                visible: root.sidebarOpen
                onPick: (id, cwd) => root.guarded(() => Claude.resume(id, cwd))
                onNewChat: root.guarded(() => Claude.newChat())
            }

            ColumnLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: 8

                RubberBand { flick: messages }
                MessageList {
                    id: messages
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                }

                // a turn that ended in an error says why
                Label {
                    Layout.fillWidth: true
                    visible: Claude.state.error !== ""
                    text: Claude.state.error
                    textFormat: Text.PlainText
                    wrapMode: Text.Wrap
                    elide: Text.ElideNone
                    color: Theme.red
                }

                // "Stop the current task?" before leaving a running chat
                Rectangle {
                    Layout.fillWidth: true
                    visible: root.confirmFn !== null
                    implicitHeight: 48
                    radius: Theme.radiusModule
                    color: Theme.module
                    RowLayout {
                        anchors.fill: parent
                        anchors.margins: 10
                        Label { Layout.fillWidth: true; text: "Stop the current task?" }
                        Text {
                            text: "Cancel"; color: Theme.textDim; font.family: Theme.font; font.pixelSize: 13
                            MouseArea { anchors.fill: parent; anchors.margins: -6; onClicked: root.confirmFn = null }
                        }
                        Text {
                            Layout.leftMargin: 14
                            text: "Stop"; color: Theme.red; font.family: Theme.font; font.pixelSize: 13; font.weight: Font.DemiBold
                            MouseArea { anchors.fill: parent; anchors.margins: -6; onClicked: { const f = root.confirmFn; root.confirmFn = null; f(); } }
                        }
                    }
                }

                Composer {
                    id: composer
                    Layout.fillWidth: true
                    onTabToCard: messages.focusCard()

                    Chip {
                        options: [{ value: "default", label: "Ask" }, { value: "acceptEdits", label: "Auto-edit" }, { value: "plan", label: "Plan" }, { value: "bypassPermissions", label: "Bypass" }]
                        value: Claude.state.mode
                        onPicked: v => { Claude.setMode(v); composer.focusInput(); }
                    }
                    Chip {
                        options: [{ value: "", label: "Default model" }, { value: "claude-fable-5-2", label: "Fable" }, { value: "claude-opus-5-5", label: "Opus" }, { value: "claude-sonnet-5-5", label: "Sonnet" }, { value: "claude-haiku-5-5", label: "Haiku" }]
                        value: Config.o.claudeModel
                        onPicked: v => { Claude.setModel(v); composer.focusInput(); }
                    }
                    Item { Layout.fillWidth: true }
                }
            }
        }
    }
}
