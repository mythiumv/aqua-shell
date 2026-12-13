//@ pragma UseQApplication
//@ pragma IconTheme Papirus-Dark
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import qs.config
import qs.services
import "services/motion.js" as M
import qs.modules.bar
import qs.modules.island
import qs.modules.controlcenter
import qs.modules.notifications
import qs.modules.wallpaper
import qs.modules.launcher
import qs.modules.menu
import qs.modules.dock
import qs.modules.lock
import qs.modules.settings
import qs.modules.claude
import qs.modules.mission
import qs.modules.crt
import qs.config

ShellRoot {
    Variants {
        model: Quickshell.screens

        Scope {
            id: scope
            required property var modelData

            Wallpaper { screen: scope.modelData }
            Bar { id: bar; screen: scope.modelData; island: island }
            Island { id: island; screen: scope.modelData }
            Dock { id: dock; screen: scope.modelData }
            DockStack { screen: scope.modelData; grabWith: [dock] }
            ControlCenter { id: cc; screen: scope.modelData; grabWith: cc.moveOn("reveal") ? [bar, island, backdrop] : [bar, island] }
            Backdrop { id: backdrop; screen: scope.modelData; panels: [cc, mixer] }
            Mixer { id: mixer; screen: scope.modelData; grabWith: mixer.moveOn("reveal") ? [bar, island, backdrop] : [bar, island] }
            NotificationCenter { screen: scope.modelData; grabWith: [bar, island] }
            ShellMenu { screen: scope.modelData; grabWith: [bar] }
            WindowMenu { screen: scope.modelData; grabWith: [bar] }
            NotificationPopups { screen: scope.modelData }
            Launcher { screen: scope.modelData }
            MissionControl { screen: scope.modelData }
            Crt { screen: scope.modelData }
            About { screen: scope.modelData }
            ConfirmDialog { screen: scope.modelData }

            IdleInhibitor { window: bar; enabled: Ui.keepAwake }
        }
    }

    Lock {}
    ClaudePanel {}
    LazyLoader {
        active: Ui.claudeOpen && Ui.claudePopped
        ClaudeWindow {}
    }

    LazyLoader {
        active: Ui.settingsOpen
        SettingsWindow {}
    }

    // keep Hyprland's blur in sync with Appearance / Fun settings
    readonly property string _hyprSync: HyprSync.lua

    // qs -c aqua ipc call aqua <fn>
    IpcHandler {
        target: "aqua"
        function controlCenter(): void { Ui.toggleCC() }
        function notifications(): void { Ui.toggleNC() }
        function launcher(): void { Ui.toggleLauncher() }
        function clipboard(): void { Ui.openClipboard() }
        function claude(): void { Ui.toggleClaude() }
        function claudeDebug(): string { return Claude.debug() }
        function search(query: string): void { Ui.closeAll(); Ui.launcherQuery = query; Ui.launcherOpen = true }
        function menu(): void { Ui.toggleMenu() }
        function mixer(): void { Ui.toggleMixer() }
        // input volume in percent (up to 500 with Boost on); no argument reports it
        function micVolume(percent: int): string { if (percent >= 0) Audio.setMicVolume(percent / 100); return Math.round(Audio.micVolume * 100) + "%" }
        function micLock(): string { const on = !Config.o.micLock; Audio.setMicLock(on); return on ? "locked at " + Math.round(Audio.micVolume * 100) + "%" : "unlocked" }
        function potato(): string { Config.o.micPotato = !Config.o.micPotato; return Config.o.micPotato ? "on" : "off" }
        function mixerDebug(): string { return Audio.debugMixer() }
        // set an app's volume by (part of) its name, e.g. appVolume firefox 40
        function appVolume(app: string, percent: int): string {
            const a = Audio.apps.find(x => x.name.toLowerCase().includes(app.toLowerCase()) || x.key.toLowerCase().includes(app.toLowerCase()));
            if (!a) return "no app matching " + app;
            Audio.setAppVolume(a, percent / 100);
            return a.name + " " + percent + "%";
        }
        function island(): void { Ui.islandExpanded = !Ui.islandExpanded }
        function lyrics(): string { return Lyrics.debug() }
        function dnd(): void { Config.o.dnd = !Config.o.dnd }
        function lock(): void { Ui.lock() }
        function lockPreview(): void { Ui.lockPreview = !Ui.lockPreview }
        function settings(page: string): void { Ui.openSettings(page) }
        function about(): void { Ui.aboutOpen = !Ui.aboutOpen }
        function power(action: string): void { Ui.confirm = action }
        function wallpaper(path: string): void { Wall.set(path) }
        function playPause(): void { Media.active?.togglePlaying() }
        function next(): void { Media.active?.next() }
        // Animation style: no id lists the presets; a known id switches to it
        function motion(id: string): string {
            if (!id) return Config.o.motionStyle + " | " + Object.keys(M.PRESETS).join(" ");
            if (M.presetId(id) !== id) return "unknown: " + id;
            Config.o.motionStyle = id;
            return id;
        }
        function previous(): void { Media.active?.previous() }
    }

    // Hyprland: hl.dsp.global("aqua:<name>")
    GlobalShortcut { appid: "aqua"; name: "missionControl"; description: "Mission Control"; onPressed: Ui.toggleMission() }
    GlobalShortcut { appid: "aqua"; name: "launcher"; description: "Spotlight"; onPressed: Ui.toggleLauncher() }
    GlobalShortcut { appid: "aqua"; name: "clipboard"; description: "Clipboard history"; onPressed: Ui.openClipboard() }
    GlobalShortcut { appid: "aqua"; name: "claude"; description: "Claude panel"; onPressed: Ui.toggleClaude() }
    GlobalShortcut { appid: "aqua"; name: "controlcenter"; description: "Toggle Control Center"; onPressed: Ui.toggleCC() }
    GlobalShortcut { appid: "aqua"; name: "mixer"; description: "Toggle Volume Mixer"; onPressed: Ui.toggleMixer() }
    GlobalShortcut { appid: "aqua"; name: "notifications"; description: "Toggle Notification Center"; onPressed: Ui.toggleNC() }
    GlobalShortcut { appid: "aqua"; name: "island"; description: "Expand/collapse the Dynamic Island"; onPressed: Ui.islandExpanded = !Ui.islandExpanded }
    GlobalShortcut { appid: "aqua"; name: "lock"; description: "Lock screen"; onPressed: Ui.lock() }
    GlobalShortcut { appid: "aqua"; name: "settings"; description: "System Settings"; onPressed: Ui.settingsOpen ? (Ui.settingsOpen = false) : Ui.openSettings("") }
    GlobalShortcut { appid: "aqua"; name: "power"; description: "Shut down dialog"; onPressed: Ui.confirm = "shutdown" }
    GlobalShortcut { appid: "aqua"; name: "playpause"; description: "Media play/pause"; onPressed: Media.active?.togglePlaying() }
    GlobalShortcut { appid: "aqua"; name: "next"; description: "Media next"; onPressed: Media.active?.next() }
    GlobalShortcut { appid: "aqua"; name: "previous"; description: "Media previous"; onPressed: Media.active?.previous() }
}
