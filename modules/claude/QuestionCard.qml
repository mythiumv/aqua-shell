import QtQuick
import QtQuick.Layouts
import qs.config
import qs.services
import qs.widgets

// AskUserQuestion: one block per question (option buttons, or your own answer), then Submit
Rectangle {
    id: root
    required property var req
    property var answers: ({})   // question text -> answer
    readonly property var questions: req.input.questions || []
    readonly property bool complete: questions.every(q => (answers[q.question] || "") !== "")
    function focusFirst() { nextItemInFocusChain(true).forceActiveFocus() }

    function setAnswer(q, value) {
        const a = Object.assign({}, answers);
        a[q] = value;
        answers = a;
    }
    function toggle(q, label) {
        const cur = (answers[q] || "").split(", ").filter(x => x);
        setAnswer(q, (cur.includes(label) ? cur.filter(x => x !== label) : cur.concat([label])).join(", "));
    }

    implicitHeight: col.implicitHeight + 24
    radius: Theme.radiusModule
    color: Theme.module
    border.width: 1
    border.color: Theme.accent

    ColumnLayout {
        id: col
        anchors.fill: parent
        anchors.margins: 12
        spacing: 10

        Repeater {
            model: root.questions
            delegate: ColumnLayout {
                id: qb
                required property var modelData
                readonly property string q: modelData.question
                Layout.fillWidth: true
                spacing: 6
                Label { Layout.fillWidth: true; text: qb.q; textFormat: Text.PlainText; wrapMode: Text.Wrap; elide: Text.ElideNone; font.weight: Font.DemiBold }
                Flow {
                    Layout.fillWidth: true
                    spacing: 6
                    Repeater {
                        model: qb.modelData.options || []
                        delegate: CardButton {
                            required property var modelData
                            text: modelData.label
                            selected: (root.answers[qb.q] || "").split(", ").includes(modelData.label)
                            onClicked: qb.modelData.multiSelect ? root.toggle(qb.q, modelData.label) : root.setAnswer(qb.q, modelData.label)
                        }
                    }
                }
                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: 30
                    radius: 8
                    color: Qt.rgba(0, 0, 0, 0.2)
                    TextInput {
                        id: other
                        anchors.fill: parent
                        anchors.leftMargin: 10
                        verticalAlignment: TextInput.AlignVCenter
                        activeFocusOnTab: true
                        color: Theme.text
                        font.family: Theme.font
                        font.pixelSize: 13
                        clip: true
                        onTextEdited: root.setAnswer(qb.q, text)
                        Text { anchors.verticalCenter: parent.verticalCenter; visible: !other.text; text: "Or type your own answer"; color: Theme.textFaint; font: other.font }
                    }
                }
            }
        }

        RowLayout {
            spacing: 8
            CardButton {
                text: "Submit"
                tint: root.complete ? Theme.accent : Theme.module
                opacity: root.complete ? 1 : 0.5
                onClicked: if (root.complete) Claude.answerQuestion(root.req.requestId, root.answers)
            }
            CardButton { text: "Skip"; onClicked: Claude.deny(root.req.requestId, "The user skipped the question.") }
        }
    }
}
