import QtQuick
import QtQuick.Layouts

// Flow centré de la carte de profil : sa largeur se ramène à celle de son
// contenu (recalculée après chaque placement), pour que le ColumnLayout
// parent puisse le centrer.
Flow {
    id: root
    property real natural: 0
    function measure() {
        let w = 0;
        for (let i = 0; i < children.length; i++)
            if (children[i].visible && children[i].width > 0)
                w += children[i].width + spacing;
        natural = Math.max(0, w - spacing);
    }
    onPositioningComplete: measure()
    Component.onCompleted: Qt.callLater(measure)
    Layout.alignment: Qt.AlignHCenter
    Layout.preferredWidth: Math.max(1, parent ? Math.min(parent.width, natural) : natural)
    spacing: 6
}
