import QtQuick

// Original 16x16 pixel-art smiling computer (Classic mode menu icon)
Item {
    id: root
    property color color: "white"
    property int size: 16
    implicitWidth: size
    implicitHeight: size
    readonly property real px: size / 16
    readonly property var bitmap: [
        "..############..",
        ".#............#.",
        ".#.##########.#.",
        ".#.#........#.#.",
        ".#.#.#....#.#.#.",
        ".#.#.#....#.#.#.",
        ".#.#........#.#.",
        ".#.#.#....#.#.#.",
        ".#.#..####..#.#.",
        ".#.#........#.#.",
        ".#.##########.#.",
        ".#............#.",
        ".#.##....####.#.",
        ".#............#.",
        ".##############.",
        ".#.##########.#."
    ]
    Repeater {
        model: 256
        Rectangle {
            required property int index
            readonly property int cx: index % 16
            readonly property int cy: Math.floor(index / 16)
            visible: root.bitmap[cy].charAt(cx) === "#"
            x: cx * root.px
            y: cy * root.px
            width: Math.ceil(root.px)
            height: Math.ceil(root.px)
            color: root.color
            antialiasing: false
        }
    }
}
