import QtQuick
import QtQuick.Layouts
import qs.rice
import qs.kit

// Groupe d'une section de la sono. Thèmes verre : carte groupée translucide
// façon Réglages macOS. Autres thèmes : simple colonne sans marge ni fond
// (mise en page d'origine inchangée).
Rectangle {
    id: g
    default property alias content: inner.data
    property alias spacing: inner.spacing
    readonly property int pad: Tokens.glassBlur ? 14 : 0

    Layout.fillWidth: true
    implicitHeight: inner.implicitHeight + pad * 2
    radius: Tokens.rLg
    color: Tokens.glassBlur ? Tokens.groupFill : "transparent"
    border.width: Tokens.glassBlur ? 1 : 0
    border.color: Theme.border

    ColumnLayout {
        id: inner
        x: g.pad
        y: g.pad
        width: g.width - g.pad * 2
        spacing: 8
    }
}
