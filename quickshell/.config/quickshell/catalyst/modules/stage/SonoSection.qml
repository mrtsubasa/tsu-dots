import QtQuick
import QtQuick.Layouts
import qs.rice
import qs.kit

// Carte d'un effet de la sono : titre, explication, interrupteur facultatif, réglages dessous.
Rectangle {
    id: sec
    property string title: ""
    property string hint: ""
    property bool switchable: false
    property bool active: false
    property bool disabled: false
    default property alias content: inner.data
    signal toggled(bool value)

    Layout.fillWidth: true
    implicitHeight: col.implicitHeight + 32
    radius: Tokens.rLg
    color: Qt.alpha(Theme.s1, 0.96)
    border.width: 1
    border.color: sec.switchable && sec.active ? Qt.alpha(Theme.accent, 0.4) : Theme.border
    Behavior on border.color { ColorAnimation { duration: Motion.dur(Motion.base) } }

    ColumnLayout {
        id: col
        anchors.fill: parent
        anchors.margins: 16
        spacing: 10

        RowLayout {
            Layout.fillWidth: true
            spacing: 10
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 2
                Txt { role: "label"; font.weight: Font.DemiBold; text: sec.title }
                Txt { Layout.fillWidth: true; visible: sec.hint.length > 0; role: "caption"; color: Theme.textSub; wrapMode: Text.WordWrap; text: sec.hint }
            }
            Toggle {
                visible: sec.switchable
                checked: sec.active
                disabled: sec.disabled
                onToggled: value => sec.toggled(value)
            }
        }
        ColumnLayout {
            id: inner
            Layout.fillWidth: true
            spacing: 10
        }
    }
}
