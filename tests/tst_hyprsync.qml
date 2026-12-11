import QtQuick
import QtTest
import "../services/hyprsync.js" as H

TestCase {
    name: "HyprSync"
    readonly property var d: ({ mouseSpeed: -0.75, mouseAccel: "adaptive", scrollFactor: 1, naturalScroll: false, leftHanded: false, focusFollowsMouse: true, cursorTheme: "Adwaita", cursorSize: 24 })
    function test_inputDefaults() {
        compare(H.inputLua(d), 'function() hl.config({ input = { sensitivity = -0.75, accel_profile = "adaptive", scroll_factor = 1, natural_scroll = false, left_handed = false, follow_mouse = 1, touchpad = { natural_scroll = false } } }) end')
    }
    function test_inputClampAndWhitelist() {
        const s = H.inputLua(Object.assign({}, d, { mouseSpeed: 5, mouseAccel: '" } os.execute("x") --', scrollFactor: 0, naturalScroll: "yes", focusFollowsMouse: false }));
        verify(s.indexOf("sensitivity = 1,") > 0);
        verify(s.indexOf('accel_profile = "adaptive"') > 0);
        verify(s.indexOf("scroll_factor = 0.25,") > 0);
        verify(s.indexOf("natural_scroll = true,") > 0);
        verify(s.indexOf("follow_mouse = 0,") > 0);
        verify(s.indexOf("os.execute") < 0);
    }
    function test_inputFlat() { verify(H.inputLua(Object.assign({}, d, { mouseAccel: "flat" })).indexOf('accel_profile = "flat"') > 0) }
    function test_inputNaN() { verify(H.inputLua(Object.assign({}, d, { mouseSpeed: "abc", scrollFactor: undefined })).indexOf("sensitivity = -0.75, accel_profile") > 0) }
    function test_cursor() { compare(H.cursorArgs(d, ["Adwaita", "Bibata"]), ["hyprctl", "setcursor", "Adwaita", "24"]) }
    function test_cursorUnknownTheme() { compare(H.cursorArgs(Object.assign({}, d, { cursorTheme: "Nope; rm" }), ["Adwaita"]), ["hyprctl", "setcursor", "Adwaita", "24"]) }
    function test_cursorSizeClamp() { compare(H.cursorArgs(Object.assign({}, d, { cursorSize: 500 }), ["Adwaita"])[3], "64") }
    function test_smoothLua() { const s = H.smoothLua(); verify(s.indexOf('leaf = "windows"') > 0 && s.indexOf('leaf = "workspaces"') > 0 && s.startsWith("function()") && s.endsWith("end")) }
}
