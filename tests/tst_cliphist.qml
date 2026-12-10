import QtQuick
import QtTest
import "../services/cliphist.js" as Cliphist

// Run: QT_QPA_PLATFORM=offscreen /usr/lib/qt6/bin/qmltestrunner -input tests/tst_cliphist.qml
TestCase {
    name: "Cliphist"

    function test_text() { const e = Cliphist.parse("12\thello world"); compare(e.id, "12"); compare(e.preview, "hello world"); compare(e.image, false) }
    function test_tabInPreview() { compare(Cliphist.parse("3\ta\tb").preview, "a\tb") }
    function test_image() { const e = Cliphist.parse("7\t[[ binary data 12 KiB png 800x600 ]]"); compare(e.image, true); compare(e.meta, "png 800x600") }
    function test_keepsLine() { compare(Cliphist.parse("3\ta\tb").line, "3\ta\tb") }

    function test_pasteKeysTerminal() { compare(Cliphist.pasteKeys("kitty"), ["-M", "ctrl", "-M", "shift", "v", "-m", "shift", "-m", "ctrl"]) }
    function test_pasteKeysOther() { compare(Cliphist.pasteKeys("firefox"), ["-M", "ctrl", "v", "-m", "ctrl"]) }
    function test_pasteKeysUnknown() { compare(Cliphist.pasteKeys(""), ["-M", "ctrl", "v", "-m", "ctrl"]) }
}
