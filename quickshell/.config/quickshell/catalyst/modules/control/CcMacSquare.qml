import QtQuick
import QtQuick.Layouts
import qs.rice
import qs.kit
import "../stage"

// Petit module carré du CC macOS (Énergie, Jeu…) : pastille centrée, libellé
// dessous, état en infobulle. Clic = bascule ; clic droit = page de réglages.
GlanceTile {
    id: root
    property string icon: ""
    property string label: ""
    property string state_: ""
    property bool active: false
    property bool expandable: false
    property color accent: Theme.accent

    signal clicked()
    signal expand()

    pad: 8
    tint: active ? Qt.alpha(Theme.text, 0.06) : "transparent"
    scale: tap.pressed ? 0.95 : 1
    Behavior on scale { NumberAnimation { duration: Motion.dur(Motion.instant) } }

    StateLayer {
        id: tap
        anchors.fill: parent
        anchors.margins: -root.pad
        radius: root.radius
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onClicked: mouse => {
            if (mouse.button === Qt.RightButton && root.expandable)
                root.expand();
            else if (mouse.button === Qt.LeftButton)
                root.clicked();
        }
    }

    ColumnLayout {
        anchors.centerIn: parent
        width: parent.width
        spacing: 4
        CcMacDot { Layout.alignment: Qt.AlignHCenter; icon: root.icon; active: root.active; accent: root.accent; size: 30 }
        Txt {
            Layout.fillWidth: true
            horizontalAlignment: Text.AlignHCenter
            role: "caption"
            font.pixelSize: 11
            font.weight: Font.Medium
            text: root.active && root.state_.length ? root.state_ : root.label
            color: root.active ? Theme.text : Theme.textSub
        }
    }
}
