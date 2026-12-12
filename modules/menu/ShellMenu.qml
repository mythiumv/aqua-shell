import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.config
import qs.services
import qs.widgets

// The "Apple menu": opened from the icon at the far left of the bar
AnimatedPanel {
    id: win
    anchors { top: true; left: true }
    margins { top: 3; left: 6 }
    contentWidth: 250
    contentHeight: card.height
    open: Ui.menuOpen && Ui.onScreen(screenName)
    origin: Item.TopLeft
    onDismissed: Ui.menuOpen = false

    function go(f) { Ui.menuOpen = false; f() }

    Glass {
        id: card
        width: parent.width
        height: col.implicitHeight + 12
        radius: 12

        ColumnLayout {
            id: col
            anchors.fill: parent
            anchors.margins: 6
            spacing: 0

            MenuItem { text: "About This PC"; onTriggered: win.go(() => Ui.aboutOpen = true) }
            MenuItem { text: "System Settings…"; hint: "Super ,"; onTriggered: win.go(() => Ui.openSettings("")) }
            MenuSeparator {}
            MenuItem { text: "Spotlight Search…"; hint: "Super Space"; onTriggered: win.go(() => Ui.launcherOpen = true) }
            MenuItem { text: "Control Center"; hint: "Super A"; onTriggered: win.go(() => { if (!Ui.ccOpen) Ui.toggleCC() }) }
            MenuSeparator {}
            MenuItem { text: "Sleep"; onTriggered: win.go(() => Power.sleep()) }
            MenuItem { text: "Restart…"; onTriggered: win.go(() => Ui.confirm = "restart") }
            MenuItem { text: "Shut Down…"; onTriggered: win.go(() => Ui.confirm = "shutdown") }
            MenuSeparator {}
            MenuItem { text: "Lock Screen"; hint: "Super L"; onTriggered: win.go(() => Ui.lock()) }
            MenuItem { text: "Log Out " + Quickshell.env("USER") + "…"; onTriggered: win.go(() => Ui.confirm = "logout") }
        }
    }
}
