import QtQuick
import QtTest
import "../services/search.js" as Search

// Run: QT_QPA_PLATFORM=offscreen /usr/lib/qt6/bin/qmltestrunner -input tests/tst_search.qml
TestCase {
    name: "Search"

    readonly property var term: ({ title: "~/.config/quickshell", appId: "kitty" })
    function test_appIdPrefix() { verify(Search.windowMatches(term, "kit")) }
    function test_shortTitleNoMatch() { verify(!Search.windowMatches(term, "co")) }
    function test_longTitleMatch() { verify(Search.windowMatches(term, "quickshell")) }
    function test_noMatch() { verify(!Search.windowMatches(term, "firefox")) }
    function test_clampSel() { compare(Search.clampSel(5, 3), 2); compare(Search.clampSel(1, 3), 1); compare(Search.clampSel(4, 0), 0) }
}
