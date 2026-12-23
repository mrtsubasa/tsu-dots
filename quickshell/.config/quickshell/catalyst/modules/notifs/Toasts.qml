pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.rice
import qs.kit

// Toasts : 3 maximum, empilés sous la barre à droite de l'écran actif.
// Les suivants attendent (compteur « +N »). Entrée glissée depuis la droite.
Scope {
    Variants {
        model: Quickshell.screens

        PanelWindow {
            id: win
            required property var modelData
            screen: modelData
            readonly property int maxShown: ShellCfg.notifMax
            readonly property int total: Notifs.popupCount
            // coin d'affichage réglable (Studio → Interface)
            readonly property var posParts: ShellCfg.notifPos.split("-")
            readonly property bool atBottom: posParts[0] === "bottom"
            readonly property string side: posParts[1] || "right"
            readonly property bool here: modelData.name === (Niri.focusedOutput || (Quickshell.screens.length ? Quickshell.screens[0].name : ""))

            visible: total > 0 && here && !SessionLock.locked && !Notifs.dnd && PanelService.active !== "control"
            exclusiveZone: 0
            exclusionMode: ExclusionMode.Ignore
            implicitWidth: 400
            implicitHeight: Math.max(1, stack.implicitHeight + 32)
            color: "transparent"
            WlrLayershell.namespace: "catalyst-notif"
            WlrLayershell.layer: WlrLayer.Overlay
            anchors {
                top: !win.atBottom
                bottom: win.atBottom
                right: win.side === "right"
                left: win.side === "left"
            }
            margins {
                top: win.atBottom ? 0 : Tokens.belowBar - 8
                bottom: win.atBottom ? Tokens.marginX + 8 : 0
                right: win.side === "right" ? Tokens.marginX + 4 : 0
                left: win.side === "left" ? Tokens.marginX + 4 : 0
            }

            // thèmes verre : cartes séparées façon macOS (pas de cadre commun),
            // chacune floutée ; sinon cadre commun (réglage notifFramed)
            readonly property bool mac: Tokens.glassBlur
            readonly property bool framed: ShellCfg.notifFramed && !mac
            readonly property real cardR: Tokens.rLg + 2

            BackgroundEffect.blurRegion: Region {
                GlassRegion { target: win.framed ? frame : null; radius: Tokens.rXl }
                GlassRegion { target: win.mac && toasts.count > 0 ? toasts.itemAt(0) : null; radius: win.cardR }
                GlassRegion { target: win.mac && toasts.count > 1 ? toasts.itemAt(1) : null; radius: win.cardR }
                GlassRegion { target: win.mac && toasts.count > 2 ? toasts.itemAt(2) : null; radius: win.cardR }
                GlassRegion { target: win.mac && toasts.count > 3 ? toasts.itemAt(3) : null; radius: win.cardR }
                GlassRegion { target: win.mac && toasts.count > 4 ? toasts.itemAt(4) : null; radius: win.cardR }
                GlassRegion { target: win.mac && moreRow.visible ? morePill : null; radius: morePill.height / 2 }
            }

            // cadre frosté commun : les toasts vivent dedans (le wallpaper,
            // flouté par la layerrule catalyst-notif, ne traverse plus)
            Pane {
                id: frame
                anchors.fill: parent
                anchors.margins: 6
                level: 1
                glass: win.framed
                fillAlpha: win.framed ? ShellCfg.notifFrameOpacity : 0
                outlined: win.framed
                highlight: win.framed
                shadow: win.framed
                radius: Tokens.rXl

                Column {
                    id: stack
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.margins: win.mac ? 6 : 10
                    spacing: win.mac ? 10 : 8

                    Repeater {
                        id: toasts
                        model: Math.min(win.maxShown, win.total)

                        NotifCard {
                            id: toast
                            required property int index
                            width: stack.width
                            popup: true
                            compact: true
                            framed: win.framed
                            notif: Notifs.popupAt(Notifs.popupCount - 1 - index)

                            property real enter: 0
                            Component.onCompleted: enter = 1
                            Behavior on enter { NumberAnimation { duration: Motion.dur(Motion.slow); easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.curveIn } }
                            opacity: enter
                            transform: Translate { x: (1 - toast.enter) * Motion.dx(24) }
                        }
                    }

                    // séparateur + compteur des notifs en attente
                    Item {
                        id: moreRow
                        visible: win.total > win.maxShown
                        width: stack.width
                        height: 24
                        Rectangle {
                            visible: !win.mac
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            height: 1
                            color: Qt.alpha(Theme.text, 0.08)
                        }
                        Pane {
                            id: morePill
                            anchors.right: win.mac ? undefined : parent.right
                            anchors.horizontalCenter: win.mac ? parent.horizontalCenter : undefined
                            anchors.verticalCenter: parent.verticalCenter
                            width: more.implicitWidth + 20
                            height: 22
                            level: 3
                            radius: height / 2
                            Txt {
                                id: more
                                anchors.centerIn: parent
                                role: "caption"
                                text: "+" + (win.total - win.maxShown) + " en attente"
                            }
                            StateLayer {
                                anchors.fill: parent
                                radius: height / 2
                                onClicked: PanelService.show("control", win.modelData.name)
                            }
                        }
                    }
                }
            }
        }
    }
}
