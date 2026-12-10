pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.config
import qs.widgets

// Apple Calendar-style month widget (Monday first)
Glass {
    id: root
    property date date: new Date()
    readonly property int year: date.getFullYear()
    readonly property int month: date.getMonth()
    readonly property int today: date.getDate()
    readonly property int offset: (new Date(year, month, 1).getDay() + 6) % 7
    readonly property int days: new Date(year, month + 1, 0).getDate()

    radius: 20
    implicitHeight: col.implicitHeight + 28

    ColumnLayout {
        id: col
        anchors.fill: parent
        anchors.margins: 14
        spacing: 8

        RowLayout {
            Label {
                text: Qt.formatDate(root.date, "MMMM").toUpperCase()
                color: Theme.red
                font.pixelSize: 12
                font.weight: Font.Bold
            }
            Label {
                text: root.year
                color: Theme.textDim
                font.pixelSize: 12
                font.weight: Font.Bold
            }
        }

        GridLayout {
            columns: 7
            rowSpacing: 2
            columnSpacing: 0
            Layout.fillWidth: true

            Repeater {
                model: ["M", "T", "W", "T", "F", "S", "S"]
                Label {
                    required property string modelData
                    required property int index
                    Layout.fillWidth: true
                    horizontalAlignment: Text.AlignHCenter
                    text: modelData
                    font.pixelSize: 11
                    font.weight: Font.Bold
                    color: index >= 5 ? Theme.textFaint : Theme.textDim
                }
            }
            Repeater {
                model: Math.ceil((root.offset + root.days) / 7) * 7
                Item {
                    id: cell
                    required property int index
                    readonly property int day: index - root.offset + 1
                    readonly property bool valid: day >= 1 && day <= root.days
                    readonly property bool isToday: day === root.today
                    Layout.fillWidth: true
                    implicitHeight: 26
                    Rectangle {
                        anchors.centerIn: parent
                        width: 24
                        height: 24
                        radius: 12
                        color: Theme.red
                        visible: cell.valid && cell.isToday
                    }
                    Label {
                        anchors.centerIn: parent
                        visible: cell.valid
                        text: cell.day
                        font.pixelSize: 12
                        font.weight: cell.isToday ? Font.Bold : Font.Medium
                        color: cell.isToday ? "white" : (cell.index % 7 >= 5 ? Theme.textDim : Theme.text)
                    }
                }
            }
        }
    }
}
