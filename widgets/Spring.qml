import QtQuick
import qs.config

// Bouncy "hyperBounce" motion: overshoots slightly, then settles
NumberAnimation {
    duration: Theme.durSpring
    easing.type: Easing.OutBack
    easing.overshoot: Theme.overshoot
}
