pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Hyprland
import qs.config

// Global UI state
Singleton {
    property bool ccOpen: false
    property bool ncOpen: false
    property bool launcherOpen: false
    property bool menuOpen: false
    property bool missionOpen: false
    property string missionMonitor: ""
    property bool windowMenuOpen: false
    property real windowMenuX: 0
    property bool stackOpen: false
    property real stackX: 0
    property bool aboutOpen: false
    property bool mixerOpen: false
    property bool keepAwake: false
    property bool islandExpanded: false
    property bool locked: false
    property bool lockPreview: false
    property string launcherQuery: ""
    property bool settingsOpen: false
    property string settingsPage: "appearance"
    property bool claudeOpen: false     // Claude panel/window shown (not part of closeAll: it stays while you work)
    property bool claudePopped: false   // shown as a real window instead of the floating panel
    property string confirm: ""   // "", "restart", "shutdown", "logout"

    // panels open on the monitor that had focus when they opened, not on every screen
    property string panelMonitor: ""
    function onScreen(name) { return !panelMonitor || name === panelMonitor }
    function _here() { panelMonitor = Hyprland.focusedMonitor?.name ?? "" }
    onCcOpenChanged: if (ccOpen) _here()
    onNcOpenChanged: if (ncOpen) _here()
    onLauncherOpenChanged: if (launcherOpen) _here()
    onMenuOpenChanged: if (menuOpen) _here()
    onWindowMenuOpenChanged: if (windowMenuOpen) _here()
    onStackOpenChanged: if (stackOpen) _here()
    onAboutOpenChanged: if (aboutOpen) _here()
    onMixerOpenChanged: if (mixerOpen) _here()
    onConfirmChanged: if (confirm) _here()

    function closeAll() { ccOpen = false; ncOpen = false; launcherOpen = false; menuOpen = false; missionOpen = false; windowMenuOpen = false; stackOpen = false; mixerOpen = false }
    function toggleMixer() { const o = !mixerOpen; closeAll(); mixerOpen = o }
    function toggleStack(x) { const o = !stackOpen; closeAll(); stackX = x; stackOpen = o }
    function toggleWindowMenu(x) { const o = !windowMenuOpen; closeAll(); windowMenuX = x; windowMenuOpen = o }
    function toggleMission() { const o = !missionOpen; closeAll(); missionMonitor = Hyprland.focusedMonitor?.name ?? ""; missionOpen = o }
    // where the CC was opened from (screen coords), for signature moves that grow from it
    property var ccSource: null
    property string ccSourceScreen: ""   // the screen ccSource was clicked on
    property var ccButtonRect: ({})   // screen name → visible CC bar button rect (opens without a click)
    function toggleCC(src, screen) {
        const o = !ccOpen; closeAll();
        if (o) { ccSource = src ?? null; ccSourceScreen = src ? screen ?? "" : ""; }
        ccOpen = o
    }
    function toggleNC() { const o = !ncOpen; closeAll(); ncOpen = o }
    function toggleLauncher() { const o = !launcherOpen; closeAll(); launcherOpen = o }
    // Spotlight in clipboard mode; Launcher picks up launcherQuery even when already open
    function openClipboard() { if (!launcherOpen) { closeAll(); launcherOpen = true; } launcherQuery = "clip "; }
    // popped out and showing: bring the window forward instead of closing it
    function toggleClaude() {
        if (claudeOpen && claudePopped) Quickshell.execDetached(["hyprctl", "dispatch", 'hl.dsp.focus({ window = "title:^Tide$" })']);
        else claudeOpen = !claudeOpen;
    }
    function toggleMenu() { const o = !menuOpen; closeAll(); menuOpen = o }
    function openSettings(page) { closeAll(); if (page) settingsPage = page; settingsOpen = true }
    function lock() { closeAll(); confirm = ""; locked = true }
}
