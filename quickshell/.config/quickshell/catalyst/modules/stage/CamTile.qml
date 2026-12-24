import QtQuick
import QtQuick.Layouts
import qs.rice
import qs.kit

// Tuile du panneau caméra (filtre, source, widget) : pastille ronde au-dessus
// du libellé, façon raccourcis macOS. Pleine (accent) quand elle est active.
Rectangle {
    id: root
    property string icon: ""
    property string label: ""
    property string badge: ""
    property bool active: false
    property color accent: Theme.accent
    signal clicked()

    implicitHeight: 70
    radius: Tokens.rLg
    color: active ? Qt.alpha(accent, 0.16) : Qt.alpha(Theme.text, 0.05)
    border.width: 1
    border.color: active ? Qt.alpha(accent, 0.55) : Qt.alpha(Theme.text, 0.06)
    scale: tap.pressed ? 0.95 : 1
    Behavior on color { ColorAnimation { duration: Motion.dur(Motion.base) } }
    Behavior on scale { NumberAnimation { duration: Motion.dur(Motion.instant) } }

    StateLayer {
        id: tap
        anchors.fill: parent
        radius: root.radius
        onClicked: root.clicked()
    }

    ColumnLayout {
        anchors.centerIn: parent
        width: parent.width - 8
        spacing: 5
        Rectangle {
            Layout.alignment: Qt.AlignHCenter
            implicitWidth: 30
            implicitHeight: 30
            radius: 15
            color: root.active ? root.accent : Qt.alpha(Theme.text, 0.1)
            Behavior on color { ColorAnimation { duration: Motion.dur(Motion.base) } }
            Icon {
                anchors.centerIn: parent
                name: root.icon
                size: 17
                fill: root.active ? 1 : 0
                color: root.active ? Theme.onAccent : Theme.text
            }
        }
        Txt {
            Layout.fillWidth: true
            horizontalAlignment: Text.AlignHCenter
            role: "caption"
            font.pixelSize: 11
            font.weight: Font.Medium
            elide: Text.ElideRight
            text: root.label
            color: root.active ? Theme.text : Theme.textSub
        }
    }

    Rectangle {
        visible: root.badge.length > 0
        anchors.top: parent.top
        anchors.right: parent.right
        anchors.margins: 6
        implicitWidth: badgeTxt.implicitWidth + 8
        implicitHeight: 14
        radius: 7
        color: Qt.alpha(Theme.signature, 0.85)
        Text {
            id: badgeTxt
            anchors.centerIn: parent
            text: root.badge
            font.family: Theme.monoFont
            font.pixelSize: 8
            font.weight: Font.Bold
            color: Theme.onAccent
        }
    }
}
