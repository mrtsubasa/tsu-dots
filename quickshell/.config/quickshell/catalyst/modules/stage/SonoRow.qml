import QtQuick
import QtQuick.Layouts
import qs.rice
import qs.kit

// Ligne d'une liste groupée de la sono, façon Réglages macOS : icône en
// squircle teinté, titre + explication, interrupteur (ou coche) à droite.
// Le contenu enfant (réglage dépendant) s'affiche sous la ligne quand elle
// est active. `last` masque le séparateur du bas.
Item {
    id: row
    property string icon: ""
    property color tone: Theme.accent
    property string title: ""
    property string hint: ""
    property bool warn: false
    property bool active: false
    property bool disabled: false
    property bool check: false          // coche au lieu d'un interrupteur (choix unique)
    property bool last: false
    default property alias content: extra.data
    signal toggled(bool value)

    Layout.fillWidth: true
    implicitHeight: col.implicitHeight
    opacity: disabled ? 0.5 : 1

    ColumnLayout {
        id: col
        anchors.left: parent.left
        anchors.right: parent.right
        spacing: 0

        Item {
            Layout.fillWidth: true
            implicitHeight: Math.max(46, line.implicitHeight + 16)

            StateLayer {
                anchors.fill: parent
                radius: Tokens.rSm
                disabled: row.disabled
                hoverAlpha: 0.04
                onClicked: row.toggled(row.check ? true : !row.active)
            }

            RowLayout {
                id: line
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                anchors.leftMargin: 12
                anchors.rightMargin: 12
                spacing: 12

                Rectangle {
                    Layout.alignment: Qt.AlignVCenter
                    implicitWidth: 28
                    implicitHeight: 28
                    radius: 7
                    gradient: Gradient {
                        GradientStop { position: 0.0; color: Qt.lighter(row.tone, 1.14) }
                        GradientStop { position: 1.0; color: Qt.darker(row.tone, 1.14) }
                    }
                    Icon { anchors.centerIn: parent; name: row.icon; size: 17; fill: 1; color: Qt.rgba(1, 1, 1, 0.96) }
                }
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 1
                    Txt { Layout.fillWidth: true; role: "label"; text: row.title; elide: Text.ElideRight }
                    Txt {
                        Layout.fillWidth: true
                        visible: row.hint.length > 0
                        role: "caption"
                        wrapMode: Text.WordWrap
                        maximumLineCount: 2
                        color: row.warn ? Theme.warning : Theme.textSub
                        text: row.hint
                    }
                }
                Toggle {
                    visible: !row.check
                    checked: row.active
                    disabled: row.disabled
                    onToggled: value => row.toggled(value)
                }
                Icon {
                    visible: row.check
                    Layout.preferredWidth: 20
                    name: "check"
                    size: 18
                    weight: 600
                    color: Theme.accent
                    opacity: row.active ? 1 : 0
                }
            }
        }

        // réglage dépendant (visible quand la ligne est active)
        ColumnLayout {
            id: extra
            Layout.fillWidth: true
            Layout.leftMargin: 52
            Layout.rightMargin: 14
            Layout.bottomMargin: visible ? 12 : 0
            visible: row.active && children.length > 0
            spacing: 8
        }

        Rectangle {
            Layout.fillWidth: true
            Layout.leftMargin: 52
            implicitHeight: 1
            color: Theme.divider
            visible: !row.last
        }
    }
}
