import QtQuick
import Quickshell
import qs.rice
import qs.kit

// Tuile du Glance façon widget macOS : carte de verre flottante avec son
// propre flou (`blur`, rassemblé par DashMac.blurRegions). La région est en
// coordonnées fenêtre et rognée sur `clipTo` (la zone qui défile) : DashMac
// appelle syncBlur() au défilement, à l'ouverture et quand la mise en page change.
Pane {
    id: t
    property real pad: 14
    property Item clipTo: null
    default property alias body: hold.data

    level: 1
    glass: true
    fillAlpha: Math.min(0.62, Theme.glassAlpha)
    radius: Tokens.rXl
    highlight: true
    shadow: true
    glow: false

    property Region blur: Region {
        x: 0
        y: 0
        width: 1
        height: 1
        radius: t.radius
    }

    function syncBlur() {
        const b = blur;
        if (!Tokens.glassBlur || !visible || opacity < 0.05 || !clipTo) {
            b.x = 0; b.y = 0; b.width = 1; b.height = 1;
            return;
        }
        const p = mapToItem(null, 0, 0);
        const q = mapToItem(null, width, height);
        const v = clipTo.mapToItem(null, 0, 0);
        const w = clipTo.mapToItem(null, clipTo.width, clipTo.height);
        const x1 = Math.max(p.x, v.x), y1 = Math.max(p.y, v.y);
        const x2 = Math.min(q.x, w.x), y2 = Math.min(q.y, w.y);
        if (x2 - x1 < 2 || y2 - y1 < 2) {
            b.x = 0; b.y = 0; b.width = 1; b.height = 1;
            return;
        }
        b.x = Math.round(x1);
        b.y = Math.round(y1);
        b.width = Math.round(x2 - x1);
        b.height = Math.round(y2 - y1);
    }

    Item {
        id: hold
        anchors.fill: parent
        anchors.margins: t.pad
    }
}
