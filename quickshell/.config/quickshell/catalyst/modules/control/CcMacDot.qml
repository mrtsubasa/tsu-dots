import QtQuick
import qs.rice
import qs.kit

// Pastille ronde des raccourcis macOS : pleine (accent) si actif, sinon
// translucide. Partagée par CcMacRow / CcMacPill / CcMacSquare.
Rectangle {
    id: dot
    property string icon: ""
    property bool active: false
    property color accent: Theme.accent
    property real size: 32

    implicitWidth: size
    implicitHeight: size
    radius: size / 2
    color: active ? accent : Qt.alpha(Theme.text, 0.12)
    Behavior on color { ColorAnimation { duration: Motion.dur(Motion.base) } }

    Icon {
        anchors.centerIn: parent
        name: dot.icon
        size: Math.round(dot.size * 0.56)
        fill: dot.active ? 1 : 0
        color: dot.active ? Theme.onAccent : Theme.text
    }
}
