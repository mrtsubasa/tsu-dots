import QtQuick
import qs.rice
import qs.kit

// Icône d'outil de l'Arsenal, façon Réglages macOS : squircle teinté en
// dégradé + monogramme blanc (ou nuage pour un outil à installer).
// Petit badge écran pour les outils graphiques.
Rectangle {
    id: g

    property string name: ""
    property color tone: Theme.accent
    property bool remote: false
    property bool gui: false
    property real size: 28

    implicitWidth: size
    implicitHeight: size
    radius: Math.round(size * 0.26)
    gradient: Gradient {
        GradientStop { position: 0.0; color: Qt.lighter(g.tone, 1.16) }
        GradientStop { position: 1.0; color: Qt.darker(g.tone, 1.18) }
    }

    // reflet supérieur
    Rectangle {
        anchors.fill: parent
        radius: parent.radius
        gradient: Gradient {
            GradientStop { position: 0.0; color: Qt.rgba(1, 1, 1, 0.18) }
            GradientStop { position: 0.5; color: Qt.rgba(1, 1, 1, 0.0) }
        }
    }

    Text {
        visible: !g.remote
        anchors.centerIn: parent
        text: g.name.replace(/[^a-z0-9]/gi, "").slice(0, 2).toUpperCase() || "?"
        color: Qt.rgba(1, 1, 1, 0.96)
        font.family: Theme.uiFont
        font.pixelSize: Math.round(g.size * 0.38)
        font.weight: Font.Bold
        font.letterSpacing: -0.3
    }
    Icon {
        visible: g.remote
        anchors.centerIn: parent
        name: "cloud_download"
        size: Math.round(g.size * 0.56)
        color: Qt.rgba(1, 1, 1, 0.96)
    }

    Rectangle {
        visible: g.gui
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.margins: -Math.round(g.size * 0.1)
        width: Math.round(g.size * 0.46)
        height: width
        radius: width / 2
        color: Theme.s3
        border.width: 1
        border.color: Theme.border
        Icon { anchors.centerIn: parent; name: "desktop_windows"; size: Math.round(parent.width * 0.62); color: Theme.textSub }
    }
}
