import QtQuick
import QtQuick.Layouts
import qs.rice
import qs.kit

// Réglage du moteur VoxMix : libellé + valeur au-dessus, fader fin dessous.
// `value` est dans l'unité du moteur (from..to), `key` est envoyé tel quel à Sono.set.
// Quand la plage passe par zéro (dB), le remplissage part du zéro.
ColumnLayout {
    id: ctl
    property string label
    property string key
    property real value: 0
    property real from: 0
    property real to: 1
    property string text: ""
    property bool off: false
    property color accent: Theme.accent
    readonly property bool disabled: !Sono.running || off
    spacing: 4
    Layout.fillWidth: true

    readonly property real span: to - from
    readonly property real frac: Math.max(0, Math.min(1, ((dragging ? local : value) - from) / span))
    readonly property real origin: from < 0 && to > 0 ? -from / span : 0
    readonly property bool dragging: area.pressed
    property real local: 0

    function emit(v) {
        local = Math.max(from, Math.min(to, v));
        Sono.set(key, local);
    }

    RowLayout {
        Layout.fillWidth: true
        spacing: 8
        Txt { Layout.fillWidth: true; role: "label"; color: Theme.textSub; elide: Text.ElideRight; text: ctl.label }
        Txt { role: "mono"; font.pixelSize: 11; color: ctl.dragging ? ctl.accent : Theme.text; text: ctl.text }
    }

    Item {
        id: fader
        Layout.fillWidth: true
        implicitHeight: 22
        opacity: ctl.disabled ? 0.45 : 1
        activeFocusOnTab: !ctl.disabled
        Accessible.role: Accessible.Slider
        Accessible.name: ctl.label
        Keys.onPressed: event => {
            const step = ctl.span / 50;
            if (event.key === Qt.Key_Right || event.key === Qt.Key_Up) {
                ctl.emit(ctl.value + step);
                event.accepted = true;
            } else if (event.key === Qt.Key_Left || event.key === Qt.Key_Down) {
                ctl.emit(ctl.value - step);
                event.accepted = true;
            }
        }

        Rectangle {
            id: rail
            anchors.verticalCenter: parent.verticalCenter
            width: parent.width
            height: 6
            radius: 3
            color: Theme.s3

            Rectangle {
                readonly property real a: Math.min(ctl.origin, ctl.frac)
                readonly property real b: Math.max(ctl.origin, ctl.frac)
                x: rail.width * a
                width: rail.width * (b - a)
                height: parent.height
                radius: 3
                color: ctl.accent
                Behavior on width { enabled: !ctl.dragging; NumberAnimation { duration: Motion.dur(Motion.fast); easing.type: Easing.OutCubic } }
                Behavior on x { enabled: !ctl.dragging; NumberAnimation { duration: Motion.dur(Motion.fast); easing.type: Easing.OutCubic } }
            }
            // repère du zéro
            Rectangle {
                visible: ctl.origin > 0
                x: rail.width * ctl.origin - 1
                anchors.verticalCenter: parent.verticalCenter
                width: 2
                height: 12
                radius: 1
                color: Theme.textFaint
            }
        }

        Rectangle {
            id: knob
            property real d: area.containsMouse || ctl.dragging || fader.activeFocus ? 18 : 14
            width: d
            height: d
            radius: d / 2
            anchors.verticalCenter: parent.verticalCenter
            x: Math.max(0, Math.min(fader.width - d, fader.width * ctl.frac - d / 2))
            color: Theme.text
            border.width: fader.activeFocus ? 2 : 0
            border.color: Theme.focusRing
            Behavior on d { NumberAnimation { duration: Motion.dur(Motion.fast) } }
            Behavior on x { enabled: !ctl.dragging; NumberAnimation { duration: Motion.dur(Motion.fast); easing.type: Easing.OutCubic } }
            Rectangle {
                anchors.centerIn: parent
                width: parent.width * 0.4
                height: width
                radius: width / 2
                color: ctl.accent
            }
        }

        MouseArea {
            id: area
            anchors.fill: parent
            anchors.topMargin: -6
            anchors.bottomMargin: -6
            enabled: !ctl.disabled
            hoverEnabled: true
            preventStealing: true
            cursorShape: Qt.PointingHandCursor
            function at(x) {
                ctl.emit(ctl.from + Math.max(0, Math.min(1, x / width)) * ctl.span);
            }
            onPressed: mouse => {
                fader.forceActiveFocus();
                at(mouse.x);
            }
            onPositionChanged: mouse => {
                if (pressed)
                    at(mouse.x);
            }
            // double-clic : retour au zéro (ou au minimum)
            onDoubleClicked: ctl.emit(ctl.origin > 0 ? 0 : ctl.from)
            // la molette fait défiler le panneau
            onWheel: wheel => wheel.accepted = false
        }
    }
}
