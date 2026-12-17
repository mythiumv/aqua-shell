pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Persisted settings: ~/.config/quickshell/aqua/settings.json (edited by System Settings, applies live)
Singleton {
    id: root
    readonly property alias o: adapter
    readonly property bool loaded: file.loaded

    // static
    readonly property string terminal: "kitty"
    readonly property string webSearch: "https://duckduckgo.com/?q="

    FileView {
        id: file
        path: Quickshell.shellPath("settings.json")
        watchChanges: true
        onFileChanged: reload()
        onAdapterUpdated: writeAdapter()
        onLoadFailed: err => { if (err === FileViewError.FileNotFound) writeAdapter() }

        JsonAdapter {
            id: adapter

            // ── Appearance ──
            property string accent: "#0a84ff"
            property real glassOpacity: 0.45
            property real barOpacity: 0.30
            property int radius: 22
            property string font: "Adwaita Sans"
            property string motion: "balanced"      // relaxed | balanced | fast
            property bool motionMoves: true         // Signature moves: per-style choreography (motion.js moves)
            property bool motionSmooth: false       // Extra smooth: slower, softer, windows included
            property string motionStyle: "hyperos-4" // Animation style: a services/motion.js PRESETS id

            // Mouse & cursor (defaults = hyprland.lua / libinput as of Phase 6b)
            property real mouseSpeed: -0.75
            property string mouseAccel: "adaptive"   // adaptive | flat
            property real scrollFactor: 1
            property bool naturalScroll: false
            property bool leftHanded: false
            property bool focusFollowsMouse: true
            property string cursorTheme: "Adwaita"
            property int cursorSize: 24
            property int blurSize: 8
            property int blurPasses: 3
            property real blurVibrancy: 0.25

            // ── Wallpaper ── ("" = built-in Aqua gradient)
            property string wallpaper: ""
            property bool wallTint: false            // time-of-day tint over the wallpaper
            property bool wallDrift: false           // slow pan and zoom
            property string wallhavenKey: ""         // optional; unlocks Sketchy / NSFW
            property bool wallhavenSketchy: false
            property bool wallhavenNsfw: false

            // ── Menu bar ──
            property bool barAppName: true
            property bool barWorkspaces: true
            property bool barNetwork: true
            property bool barSound: true
            property bool barTide: true
            property bool barControlCenter: true
            property bool barRecording: true
            property bool barTray: true
            property list<string> barHiddenTray: []   // tray app ids hidden from the bar
            property bool clock24h: true
            property bool clockSeconds: false
            property bool clockDate: true
            property bool statsEnabled: true
            property bool statCpu: true
            property bool statRam: true
            property bool statGpu: true
            property bool statTemp: true
            property bool statNet: false
            property int statsInterval: 2

            // ── Dynamic Island ──
            property bool islandEnabled: true
            property bool islandMedia: true
            property bool islandOsd: true
            property bool islandNotifs: true
            property bool islandLyrics: true
            property bool islandCutout: false
            property bool lockMedia: true           // now playing + lyrics on the lock screen
            property bool islandPrivacy: true
            property real timerEnd: 0          // epoch ms, 0 = no timer running
            property real timerTotal: 0        // seconds
            property real timerPausedLeft: 0   // seconds left while paused

            // ── Dock ──
            property bool dockEnabled: true
            property bool dockAutohide: true
            property int dockSize: 50
            property real dockMagnify: 1.5
            property bool dockStack: true            // Downloads stack at the dock's right end
            property var pinned: ["firefox", "kitty", "org.kde.dolphin", "vscodium", "app.unisic.Unisic", "btop"]

            // ── Sound ──
            property bool micBoost: false        // mic volume up to 500%
            property bool outBoost: false        // output volume up to 400%
            property bool boostAccent: false     // boost visuals in the accent color instead of orange
            property bool micLock: false         // put the input volume back when an app changes it
            property real micLockLevel: 0        // the locked level (set from Aqua's own slider)
            // Audio Lab (services/pwconf.js)
            property string micFx: ""            // mic effect id (pwconf MIC_FX), "" = off
            property string micFxLast: "potato"  // what the CC tile's Effect toggle turns on
            property string micReal: ""          // node.name of the real mic while it's routed
            property bool shareOn: false         // mix chosen apps into the mic (Aqua Mic)
            property var shareApps: []           // app keys (Audio.apps) to share
            property bool eqOn: false
            property var eqGains: [0, 0, 0, 0, 0, 0, 0, 0, 0, 0]   // dB per band, 31 Hz … 16 kHz
            property string eqTarget: ""         // node.name of the real output behind the EQ

            // ── Notifications ──
            property bool dnd: false
            property int bannerSeconds: 5
            property var mutedApps: []
            property string claudeModel: ""   // "" = Claude Code's default

            // Control Center tiles, in order (Edit mode)
            property var ccTiles: ["connectivity", "focus", "awake", "record", "power", "sound", "lab", "media"]

            // Screen recording
            property string recRes: "1080"
            property int recFps: 60
            property string recCodec: "av1"
            property bool recAutoBitrate: true
            property int recMbps: 40

            // ── Lock screen ──
            property int idleLockMinutes: 15
            property bool lockBeforeSleep: true
            property var lockStyle: ({})
            property bool loginSameWallpaper: true
            property string loginWallpaper: ""
            property string weatherCity: ""
            property real weatherLat: 0
            property real weatherLon: 0

            // ── Fun ──
            property bool funMotionBlur: false
            property bool funExaggerated: false
            property bool funClassicMac: false
            property bool funJiggle: false
            property bool funLiquidIsland: false
            property bool funKeySounds: false
            property bool funRainbow: false
            property bool funParallax: false
            property bool funPartyIsland: false
            property bool funSquash: false
            property bool funRimGlow: false
            property bool funCrt: false
            property int funBlurVariant: 0
        }
    }

    function set(key, value) { adapter[key] = value }
}
