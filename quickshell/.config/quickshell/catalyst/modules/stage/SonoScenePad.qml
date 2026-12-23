import QtQuick
import QtQuick.Layouts
import qs.rice
import qs.kit

// Pad d'ambiance : tracé de signal propre à chaque scène, nom, petite description.
// La scène active a son tracé en accent qui ondule tant que la sono joue.
Item {
    id: pad
    property string name: ""
    property string hint: ""
    property bool active: false
    property bool disabled: false
    property bool playing: false
    property bool compact: false
    signal picked()

    Layout.fillWidth: true
    Layout.preferredWidth: 1
    implicitHeight: compact ? 64 : 108
    activeFocusOnTab: !disabled
    Accessible.role: Accessible.Button
    Accessible.name: "Ambiance " + name
    Accessible.checked: active

    Keys.onPressed: event => {
        if (!pad.disabled && (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space)) {
            pad.picked();
            event.accepted = true;
        }
    }

    // Graine stable par nom : chaque scène garde la même silhouette.
    readonly property int seed: {
        let h = 7;
        for (let i = 0; i < name.length; i++)
            h = (h * 31 + name.charCodeAt(i)) % 9973;
        return h;
    }
    property real phase: 0
    NumberAnimation on phase {
        running: pad.active && pad.playing && !Motion.reduced && pad.visible
        from: 0
        to: Math.PI * 2
        duration: 2400
        loops: Animation.Infinite
    }
    onPhaseChanged: wave.requestPaint()
    onActiveChanged: wave.requestPaint()

    Rectangle {
        id: bg
        anchors.fill: parent
        radius: Tokens.rLg
        color: pad.active ? Qt.tint(Tokens.groupFill, Qt.alpha(Theme.accent, Tokens.glassBlur ? 0.22 : 0.16)) : Tokens.groupFill
        border.width: 1
        border.color: pad.activeFocus ? Theme.focusRing : (pad.active ? Theme.accent : Theme.border)
        opacity: pad.disabled ? 0.5 : 1
        scale: layer.pressed ? 0.97 : 1
        Behavior on color { ColorAnimation { duration: Motion.dur(Motion.base) } }
        Behavior on border.color { ColorAnimation { duration: Motion.dur(Motion.base) } }
        Behavior on scale { NumberAnimation { duration: Motion.dur(Motion.instant) } }

        StateLayer {
            id: layer
            anchors.fill: parent
            radius: bg.radius
            disabled: pad.disabled
            onClicked: pad.picked()
        }
    }

    Canvas {
        id: wave
        visible: !pad.compact
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.margins: 14
        height: 30
        renderStrategy: Canvas.Cooperative
        readonly property color ink: pad.active ? Theme.accent : Theme.s4
        onInkChanged: requestPaint()
        onWidthChanged: requestPaint()
        onPaint: {
            const ctx = getContext("2d");
            ctx.reset();
            const s = pad.seed;
            const f1 = 1 + s % 4, f2 = 3 + s % 5, f3 = 7 + s % 3;
            const a1 = 0.45 + (s % 7) / 20, a2 = 0.25 + (s % 5) / 25, a3 = 0.12 + (s % 3) / 30;
            const mid = height / 2;
            ctx.lineWidth = 2;
            ctx.lineCap = "round";
            ctx.lineJoin = "round";
            ctx.strokeStyle = ink;
            ctx.beginPath();
            const steps = 48;
            for (let i = 0; i <= steps; i++) {
                const t = i / steps;
                const x = t * width;
                const p = t * Math.PI * 2;
                const y = mid - (a1 * Math.sin(p * f1 + pad.phase) + a2 * Math.sin(p * f2 - pad.phase * 2) + a3 * Math.sin(p * f3 + s)) * (mid - 2) / (a1 + a2 + a3);
                if (i === 0)
                    ctx.moveTo(x, y);
                else
                    ctx.lineTo(x, y);
            }
            ctx.stroke();
        }
    }

    ColumnLayout {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.margins: 14
        anchors.bottomMargin: pad.compact ? 12 : 12
        spacing: 0
        Txt { Layout.fillWidth: true; role: "heading"; font.family: Tokens.glassBlur ? Theme.uiFont : Theme.displayFont; elide: Text.ElideRight; text: pad.name }
        Txt { Layout.fillWidth: true; visible: pad.hint.length > 0; role: "caption"; color: Theme.textSub; elide: Text.ElideRight; text: pad.hint }
    }
}
