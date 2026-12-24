import QtQuick
import QtQuick.Layouts
import qs.rice
import qs.kit

// Ligne du module connectivité (CC macOS) : pastille, titre, état. Clic sur
// la pastille ou la ligne = bascule ; chevron au survol / clic droit = page.
Item {
    id: root
    property string icon: ""
    property string title: ""
    property string subtitle: ""
    property bool active: false
    property bool expandable: true
    property color accent: Theme.accent

    signal clicked()
    signal expand()

    implicitHeight: 42

    StateLayer {
        id: tap
        anchors.fill: parent
        anchors.margins: -4
        radius: Tokens.rMd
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
        CcMacDot {
            icon: root.icon
            active: root.active
            accent: root.accent
            scale: tap.pressed ? 0.92 : 1
            Behavior on scale { NumberAnimation { duration: Motion.dur(Motion.instant) } }
        }
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 0
            Txt { Layout.fillWidth: true; role: "label"; strong: true; text: root.title; font.pixelSize: 12 }
            Txt { Layout.fillWidth: true; role: "caption"; text: root.subtitle; color: Theme.textSub; font.pixelSize: 11 }
        }
        IconButton {
            visible: root.expandable && (tap.containsMouse || hovered)
            icon: "chevron_right"
            size: 22
            iconSize: 16
            onClicked: root.expand()
        }
    }
}
