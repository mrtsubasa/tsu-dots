import QtQuick
import QtQuick.Layouts
import qs.rice
import qs.kit

// Grande tuile de bascule de la sono : médaillon, interrupteur, titre, explication.
// `active` reflète le moteur ; un clic émet `toggled(!active)`.
Item {
    id: tile
    property string icon: ""
    property string title: ""
    property string hint: ""
    property bool active: false
    property bool disabled: false
    property bool warn: false          // l'explication signale un souci
    property color accent: Theme.accent
    signal toggled(bool value)

    Layout.fillWidth: true
    Layout.preferredWidth: 1
    implicitHeight: Math.max(112, body.implicitHeight + 28)
    activeFocusOnTab: !disabled
    Accessible.role: Accessible.CheckBox
    Accessible.name: title
    Accessible.checked: active

    Keys.onPressed: event => {
        if (!tile.disabled && (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space)) {
            tile.toggled(!tile.active);
            event.accepted = true;
        }
    }

    Rectangle {
        id: bg
        anchors.fill: parent
        radius: Tokens.rLg
        color: tile.active && !Tokens.glassBlur ? Qt.tint(Tokens.groupFill, Qt.alpha(tile.accent, 0.14)) : Tokens.groupFill
        border.width: 1
        border.color: tile.activeFocus ? Theme.focusRing : (tile.active && !Tokens.glassBlur ? Qt.alpha(tile.accent, 0.45) : Theme.border)
        opacity: tile.disabled ? 0.5 : 1
        scale: layer.pressed ? 0.985 : 1
        Behavior on color { ColorAnimation { duration: Motion.dur(Motion.base) } }
        Behavior on border.color { ColorAnimation { duration: Motion.dur(Motion.base) } }
        Behavior on scale { NumberAnimation { duration: Motion.dur(Motion.instant) } }

        StateLayer {
            id: layer
            anchors.fill: parent
            radius: bg.radius
            disabled: tile.disabled
            onClicked: tile.toggled(!tile.active)
        }
    }

    ColumnLayout {
        id: body
        anchors.fill: parent
        anchors.margins: 14
        spacing: 8

        RowLayout {
            Layout.fillWidth: true
            Rectangle {
                Layout.preferredWidth: 34
                Layout.preferredHeight: 34
                radius: Tokens.glassBlur ? 17 : (tile.active ? Tokens.rMd : 17)
                color: tile.active ? tile.accent : (Tokens.glassBlur ? Qt.alpha(Theme.text, 0.12) : Theme.s4)
                Behavior on color { ColorAnimation { duration: Motion.dur(Motion.base) } }
                Behavior on radius { NumberAnimation { duration: Motion.dur(Motion.base) } }
                Icon {
                    anchors.centerIn: parent
                    name: tile.icon
                    size: 18
                    fill: tile.active ? 1 : 0
                    color: tile.active ? Theme.onAccent : Theme.textSub
                }
            }
            Item { Layout.fillWidth: true }
            // Interrupteur décoratif : c'est toute la tuile qui se clique.
            // (thèmes verre : la pastille ronde suffit, façon Centre de contrôle)
            Rectangle {
                visible: !Tokens.glassBlur
                Layout.preferredWidth: 34
                Layout.preferredHeight: 20
                radius: 10
                color: tile.active ? tile.accent : Theme.s4
                Behavior on color { ColorAnimation { duration: Motion.dur(Motion.base) } }
                Rectangle {
                    width: 14
                    height: 14
                    radius: 7
                    y: 3
                    x: tile.active ? 17 : 3
                    color: tile.active ? Theme.onAccent : Theme.textSub
                    Behavior on x { NumberAnimation { duration: Motion.dur(Motion.base); easing.type: Easing.OutCubic } }
                }
            }
        }
        Txt { Layout.fillWidth: true; role: "label"; font.weight: Font.DemiBold; elide: Text.ElideRight; text: tile.title }
        Txt {
            Layout.fillWidth: true
            role: "caption"
            wrapMode: Text.WordWrap
            maximumLineCount: 3
            elide: Text.ElideRight
            color: tile.warn ? Theme.warning : Theme.textSub
            text: tile.hint
        }
    }
}
