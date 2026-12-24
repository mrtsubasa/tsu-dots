import QtQuick
import QtQuick.Layouts
import qs.rice
import qs.kit
import "../stage"

// Module large du CC macOS (Nuit, True Tone, Visio…) : tuile de verre avec
// pastille, libellé et état. Clic = bascule ; clic droit / ⚙ au survol = page.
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

    pad: 12
    implicitHeight: 58
    tint: active ? Qt.alpha(Theme.text, 0.06) : "transparent"
    scale: tap.pressed ? 0.97 : 1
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

    RowLayout {
        anchors.fill: parent
        spacing: 10
        CcMacDot { icon: root.icon; active: root.active; accent: root.accent }
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 0
            Txt { Layout.fillWidth: true; role: "label"; strong: true; text: root.label; font.pixelSize: 12 }
            Txt {
                Layout.fillWidth: true
                visible: text.length > 0
                role: "caption"
                text: root.state_
                font.pixelSize: 11
                color: Theme.textSub
            }
        }
        IconButton {
            visible: root.expandable && (tap.containsMouse || hovered)
            icon: "tune"
            size: 24
            iconSize: 14
            tooltip: "Réglages (clic droit)"
            onClicked: root.expand()
        }
    }
}
