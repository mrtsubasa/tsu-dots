import QtQuick
import QtQuick.Layouts
import qs.rice
import qs.kit

// Entrée de navigation du Studio : médaillon d'icône, libellé, raccourci
// (visible au survol ou quand la page est active), filet d'accent à gauche.
// Thèmes verre : façon Réglages macOS — squircle coloré (`tone`) à glyphe
// blanc, ligne sélectionnée en accent plein, ni raccourci ni filet.
Item {
    id: root

    property string icon: ""
    property string label: ""
    property string shortcut: ""
    property bool on: false
    property color tone: Theme.accent
    readonly property bool mac: Tokens.glassBlur

    signal clicked()

    implicitHeight: mac ? 30 : 36

    Rectangle {
        anchors.fill: parent
        radius: root.mac ? Tokens.rSm + 1 : Tokens.rMd
        color: root.on ? (root.mac ? Theme.accent : Qt.alpha(Theme.accent, 0.11)) : "transparent"
        border.width: root.on && !root.mac ? 1 : 0
        border.color: Qt.alpha(Theme.accent, 0.20)
        // macOS : sélection instantanée (sinon l'ancienne et la nouvelle ligne
        // passent par des teintes intermédiaires pendant l'animation)
        Behavior on color { enabled: !root.mac; ColorAnimation { duration: Motion.dur(Motion.base) } }
    }
    // filet lumineux côté gauche
    Rectangle {
        visible: !root.mac
        x: -16
        anchors.verticalCenter: parent.verticalCenter
        width: 3
        height: root.on ? 22 : 0
        radius: 1.5
        color: Theme.accent
        Behavior on height { NumberAnimation { duration: Motion.dur(Motion.base); easing.type: Easing.OutCubic } }
    }

    StateLayer {
        id: tap
        anchors.fill: parent
        radius: Tokens.rMd
        hoverAlpha: root.on ? 0 : 0.05
        onClicked: root.clicked()
    }

    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: 6
        anchors.rightMargin: 8
        spacing: 10

        Rectangle {
            Layout.preferredWidth: root.mac ? 24 : 28
            Layout.preferredHeight: root.mac ? 24 : 28
            radius: root.mac ? 6 : Tokens.rSm + 2
            color: root.mac ? "transparent" : (root.on ? Theme.accent : (tap.containsMouse ? Theme.s4 : Qt.alpha(Theme.text, 0.04)))
            gradient: root.mac ? macGrad : null
            Behavior on color { ColorAnimation { duration: Motion.dur(Motion.base) } }
            Gradient {
                id: macGrad
                GradientStop { position: 0.0; color: Qt.lighter(root.tone, 1.14) }
                GradientStop { position: 1.0; color: Qt.darker(root.tone, 1.14) }
            }
            Icon {
                anchors.centerIn: parent
                name: root.icon
                size: root.mac ? 15 : 16
                fill: root.on || root.mac ? 1 : 0
                color: root.mac ? Qt.rgba(1, 1, 1, 0.96) : (root.on ? Theme.onAccent : Theme.textSub)
            }
        }
        Txt {
            Layout.fillWidth: true
            role: "label"
            text: root.label
            font.weight: root.on ? Font.DemiBold : Font.Medium
            color: root.mac ? (root.on ? Theme.onAccent : Theme.text) : (root.on || tap.containsMouse ? Theme.text : Theme.textSub)
        }
        Rectangle {
            visible: root.shortcut.length > 0 && !root.mac
            opacity: root.on || tap.containsMouse ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: Motion.dur(Motion.fast) } }
            Layout.preferredHeight: 18
            Layout.preferredWidth: kbd.implicitWidth + 10
            radius: 5
            color: Qt.alpha(Theme.text, 0.05)
            border.width: 1
            border.color: Theme.border
            Txt {
                id: kbd
                anchors.centerIn: parent
                role: "mono"
                font.pixelSize: 9
                text: root.shortcut
                color: Theme.textFaint
            }
        }
    }
}
