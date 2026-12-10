import QtQuick
import QtTest
import "../services/convert.js" as Convert

// Run: QT_QPA_PLATFORM=offscreen /usr/lib/qt6/bin/qmltestrunner -input tests/tst_convert.qml
TestCase {
    name: "Convert"

    function test_km_mi() { compare(Convert.convert("5 km to mi").value, "3.10686") }
    function test_temp() { compare(Convert.convert("100 f in c").value, "37.7778") }
    function test_data() { compare(Convert.convert("2 gb to mb").value, "2000") }
    function test_hexIn() { compare(Convert.convert("0xff").value, "255") }
    function test_toBin() { compare(Convert.convert("255 to bin").value, "0b11111111") }
    function test_toHex() { compare(Convert.convert("255 to hex").value, "0xff") }
    function test_incompatible() { compare(Convert.convert("5 m to kg"), null) }
    function test_notConversion() { compare(Convert.convert("todo"), null); compare(Convert.convert("firefox in"), null) }
    function test_plainNumber() { compare(Convert.convert("42"), null) }
    function test_label() { compare(Convert.convert("5 km to mi").label, "5 km → mi") }
    function test_badDigits() { compare(Convert.convert("0b12"), null); compare(Convert.convert("0o78"), null); compare(Convert.convert("0b1f"), null) }
    function test_unsafeInt() { compare(Convert.convert("0xffffffffffffffff"), null); compare(Convert.convert("99999999999999999999 to hex"), null) }
    function test_caseAndNoSpace() { compare(Convert.convert("5KM TO MI").value, "3.10686"); compare(Convert.convert("10kg in lb").value, "22.0462") }
}
