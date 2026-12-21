import QtQuick
import qs.rice
import qs.kit

// Visage d'un membre en vocal : avatar rond (ou initiales teintées), anneau
// qui s'allume quand il parle, pastille micro / casque coupé.
Item {
    id: root

    property var person: ({})
    property real size: 22
    property color ring: Theme.surface
    readonly property bool speaking: !!person.speaking

    width: size
    height: size

    // fond = séparateur entre avatars empilés
    Rectangle {
        anchors.centerIn: parent
        width: root.size + 2
        height: width
        radius: width / 2
        color: root.ring
    }

    Rectangle {
        id: initialsBg
        anchors.fill: parent
        radius: width / 2
        visible: !art.ready
        color: Qt.hsla(Voice.hue(root.person.name), 0.45, 0.42, 1)
        Txt {
            anchors.centerIn: parent
            text: Voice.initials(root.person.name)
            color: "white"
            font.pixelSize: Math.max(8, root.size * 0.38)
            font.weight: Font.DemiBold
        }
    }

    Art {
        id: art
        anchors.fill: parent
        source: root.person.avatar || ""
        radius: width / 2
        visible: (root.person.avatar || "").length > 0
        opacity: ready ? 1 : 0
    }

    // anneau de parole, posé sur le bord de l'avatar
    Rectangle {
        anchors.fill: parent
        anchors.margins: -1
        radius: width / 2
        color: "transparent"
        border.width: 2
        border.color: Theme.success
        opacity: root.speaking ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: Motion.dur(Motion.fast) } }
    }

    // micro / casque coupé
    Rectangle {
        visible: !!root.person.muted || !!root.person.deaf
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.margins: -2
        width: Math.max(10, root.size * 0.48)
        height: width
        radius: width / 2
        color: Theme.error
        border.width: 1.5
        border.color: root.ring
        Icon {
            anchors.centerIn: parent
            name: root.person.deaf ? "headset_off" : "mic_off"
            size: parent.width * 0.68
            fill: 1
            color: "white"
        }
    }
}
