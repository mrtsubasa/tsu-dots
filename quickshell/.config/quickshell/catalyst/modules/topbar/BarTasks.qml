pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import qs.rice
import qs.kit
import "../../components"

// Barre de tâches : applis en cours sur CET écran (façon Windows).
//   clic       = focus la fenêtre
//   molette    = fenêtre suivante / précédente
//   actif      = pastille d'accent sous l'icône + fond discret
// Module « tasks » (Studio → Barre). Suit le thème (couleurs/arrondis tokens).
Item {
    id: root

    property string outputName: ""
    property bool want: true

    readonly property var wins: Niri.windowsOn(outputName)
    readonly property int icon: Math.max(16, Tokens.barItem - 8)

    implicitWidth: wins.length > 0 ? roww.implicitWidth : 0
    implicitHeight: Tokens.barItem
    visible: want && wins.length > 0

    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.NoButton
        onWheel: wheel => {
            const list = root.wins;
            if (!list.length) return;
            let cur = -1;
            for (let i = 0; i < list.length; i++)
                if (list[i].is_focused) { cur = i; break; }
            let next = cur + (wheel.angleDelta.y > 0 ? -1 : 1);
            if (next < 0) next = list.length - 1;
            if (next >= list.length) next = 0;
            Niri.focusWindow(list[next].id);
        }
    }

    Row {
        id: roww
        anchors.verticalCenter: parent.verticalCenter
        spacing: 2

        Repeater {
            model: root.wins
            delegate: Item {
                id: cell
                required property var modelData
                readonly property bool on: modelData.is_focused
                width: root.icon + 14
                height: Tokens.barItem

                Rectangle {
                    anchors.fill: parent
                    anchors.topMargin: 3
                    anchors.bottomMargin: 3
                    radius: Tokens.rSm
                    color: cell.on ? Theme.stateActive : (hov.containsMouse ? Theme.stateHover : "transparent")
                    Behavior on color { ColorAnimation { duration: Motion.dur(Motion.fast) } }
                }

                AppIcon {
                    anchors.centerIn: parent
                    anchors.verticalCenterOffset: -1
                    appId: cell.modelData.app_id || ""
                    size: root.icon
                    opacity: cell.on ? 1 : 0.78
                    Behavior on opacity { NumberAnimation { duration: Motion.dur(Motion.fast) } }
                }

                // pastille signal sous l'icône (fenêtre focus)
                Rectangle {
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: 2
                    width: cell.on ? 14 : 5
                    height: 2
                    radius: 1
                    color: cell.on ? Theme.accent : Theme.textSub
                    opacity: cell.on ? 1 : 0.5
                    Behavior on width { NumberAnimation { duration: Motion.dur(Motion.std); easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.curveStd } }
                    Behavior on color { ColorAnimation { duration: Motion.dur(Motion.fast) } }
                }

                StateLayer {
                    id: hov
                    anchors.fill: parent
                    radius: Tokens.rSm
                    onClicked: Niri.focusWindow(cell.modelData.id)
                }

                Tip {
                    target: cell
                    text: cell.modelData.title || cell.modelData.app_id || ""
                    active: hov.containsMouse
                }
            }
        }
    }
}
