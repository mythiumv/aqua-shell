import QtQuick
import qs.config

// Crisp "hyperSnap" motion: fast decel, no visible overshoot
NumberAnimation {
    duration: Theme.durSnap
    easing.type: Easing.OutCubic
}
