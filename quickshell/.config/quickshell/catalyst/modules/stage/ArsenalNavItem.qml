import QtQuick
import QtQuick.Layouts
import qs.rice
import qs.kit

// Ligne de la barre latérale de l'Arsenal, façon macOS : icône en couleur
// d'accent, libellé, compteur discret ; sélection = pastille teintée.
Item {
    id: nav
    property string icon: ""
    property string label: ""
    property string count: ""
    property bool on: false
    signal picked
    implicitHeight: 30
    Layout.fillWidth: true

    Rectangle {
        anchors.fill: parent
        radius: Tokens.rSm
        color: nav.on ? Qt.alpha(Theme.accent, 0.20) : (navHover.hovered ? Theme.stateHover : "transparent")
        Behavior on color { ColorAnimation { duration: Motion.dur(Motion.fast) } }
    }
    HoverHandler { id: navHover }
    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: 10
        anchors.rightMargin: 10
        spacing: 9
        Icon { name: nav.icon; size: 17; fill: nav.on ? 1 : 0; color: Theme.accent }
        Txt { Layout.fillWidth: true; role: "label"; text: nav.label; elide: Text.ElideRight; color: Theme.text }
        Txt { role: "caption"; text: nav.count; color: Theme.textFaint }
    }
    TapHandler { onTapped: nav.picked() }
}
