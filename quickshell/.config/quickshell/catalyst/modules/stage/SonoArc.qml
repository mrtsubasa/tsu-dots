import QtQuick
import qs.rice
import qs.kit

// Jauge de la sono : deux arcs de 270° (gauche dehors, droite dedans) qui suivent
// les crêtes du bus A1, et le volume au centre.
Item {
    id: arc
    property real peakL: 0          // amplitude linéaire 0..1+
    property real peakR: 0
    property string valueText: ""
    property string caption: "VOLUME"
    property bool live: true

    implicitWidth: 220
    implicitHeight: 220

    // -60..0 dB, comme les vumètres du mixeur
    function frac(p) {
        return Math.max(0, Math.min(1, (20 * Math.log(Math.max(p, 1e-6)) / Math.LN10 + 60) / 60));
    }
    property real fl: live ? frac(peakL) : 0
    property real fr: live ? frac(peakR) : 0
    Behavior on fl { NumberAnimation { duration: Motion.dur(90); easing.type: Easing.OutCubic } }
    Behavior on fr { NumberAnimation { duration: Motion.dur(90); easing.type: Easing.OutCubic } }
    onFlChanged: canvas.requestPaint()
    onFrChanged: canvas.requestPaint()

    Canvas {
        id: canvas
        anchors.fill: parent
        renderStrategy: Canvas.Cooperative
        readonly property color track: Theme.s3
        readonly property color inkL: Theme.accent
        readonly property color inkR: Theme.accent2
        readonly property color hot: Theme.warning
        onTrackChanged: requestPaint()
        onInkLChanged: requestPaint()
        onInkRChanged: requestPaint()

        function ring(ctx, r, w, f, color) {
            const c = width / 2;
            const start = Math.PI * 0.75;
            const sweep = Math.PI * 1.5;
            ctx.lineCap = "round";
            ctx.lineWidth = w;
            ctx.strokeStyle = track;
            ctx.beginPath();
            ctx.arc(c, c, r, start, start + sweep, false);
            ctx.stroke();
            if (f <= 0.005)
                return;
            ctx.strokeStyle = f > 0.92 ? hot : color;
            ctx.beginPath();
            ctx.arc(c, c, r, start, start + sweep * f, false);
            ctx.stroke();
        }

        onPaint: {
            const ctx = getContext("2d");
            ctx.reset();
            const s = Math.min(width, height);
            ring(ctx, s * 0.42, s * 0.055, arc.fl, inkL);
            ring(ctx, s * 0.335, s * 0.036, arc.fr, inkR);
        }
    }

    Column {
        anchors.centerIn: parent
        spacing: 0
        Txt {
            anchors.horizontalCenter: parent.horizontalCenter
            role: "hero"
            color: arc.live ? Theme.text : Theme.textSub
            text: arc.valueText
        }
        Txt {
            anchors.horizontalCenter: parent.horizontalCenter
            role: "overline"
            text: arc.caption
        }
    }

    Txt { anchors.left: parent.left; anchors.leftMargin: parent.width * 0.2; anchors.bottom: parent.bottom; anchors.bottomMargin: 6; role: "overline"; text: "G" }
    Txt { anchors.right: parent.right; anchors.rightMargin: parent.width * 0.2; anchors.bottom: parent.bottom; anchors.bottomMargin: 6; role: "overline"; text: "D" }
}
