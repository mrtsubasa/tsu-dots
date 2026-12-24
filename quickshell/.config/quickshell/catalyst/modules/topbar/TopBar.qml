pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.rice
import qs.kit

// Barre supérieure Catalyst v3.
//   gauche  : marque · workspaces · fenêtre active
//   centre  : horloge (toujours centrée sur l'écran)
//   droite  : média · métriques · tray · état · notifications · session
//             (ordre et visibilité : bar.json, modifiables depuis le Studio)
// Style (pack d'identité) : capsule flottante, îlots ou bord à bord.
Scope {
    Variants {
        model: Quickshell.screens

        PanelWindow {
            id: win
            required property var modelData
            screen: modelData
            visible: ShellCfg.bar && BarCfg.onScreen(modelData)

            readonly property string outputName: modelData.name || ""

            implicitHeight: Tokens.exclusive
            exclusiveZone: Tokens.exclusive
            color: "transparent"
            WlrLayershell.namespace: "catalyst-bar"
            WlrLayershell.layer: WlrLayer.Top
            anchors { top: true; left: true; right: true }

            // « Rester éveillé » : porté par la barre du premier écran
            IdleInhibitor {
                window: win
                enabled: Caffeine.on && Quickshell.screens.length > 0 && win.modelData === Quickshell.screens[0]
            }

            readonly property bool islands: Tokens.barIslands
            readonly property real fill: BarCfg.opacity > 0 ? BarCfg.opacity : Tokens.barOpacity

            // verre dépoli (packs chrome.glassBlur) : flou sous la capsule ou chaque îlot
            BackgroundEffect.blurRegion: Region {
                GlassRegion { target: capsule; radius: Tokens.barRadius }
                GlassRegion { target: islandL; radius: Tokens.barRadius }
                GlassRegion { target: islandT; radius: Tokens.barRadius }
                GlassRegion { target: islandA; radius: Tokens.barRadius }
                GlassRegion { target: islandC; radius: Tokens.barRadius }
                GlassRegion { target: islandR; radius: Tokens.barRadius }
            }

            Item {
                id: frame
                anchors.fill: parent
                anchors.topMargin: Tokens.marginTop
                anchors.leftMargin: Tokens.marginX
                anchors.rightMargin: Tokens.marginX

                // ---- fond capsule / bord à bord ----
                Pane {
                    id: capsule
                    visible: !win.islands
                    anchors.fill: parent
                    level: 1
                    radius: Tokens.barRadius
                    fillAlpha: win.fill
                    outlined: !Tokens.barAttached
                    glow: Theme.glow > 0.5
                    highlight: !Tokens.barAttached

                    Rectangle {
                        visible: Tokens.barAttached
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.bottom: parent.bottom
                        height: 1
                        color: Theme.border
                    }
                }

                // ---- îlots : un fond par groupe ----
                component Island: Pane {
                    level: 1
                    radius: Tokens.barRadius
                    fillAlpha: win.fill
                    glow: Theme.glow > 0.5
                }
                // thèmes verre : les outils (Arsenal, Sono, VM, VPN, Scène) ont leur propre îlot
                readonly property bool splitTools: win.islands && Tokens.glassBlur && toolGap.visible
                Island { id: islandL; visible: win.islands; x: left.x - 4; width: (frame.splitTools ? toolGap.x : left.width) + 8 - (frame.splitTools ? 4 : 0); height: parent.height }
                Island { id: islandT; visible: frame.splitTools; x: left.x + toolGap.x + toolGap.width - 4; width: left.width - toolGap.x - toolGap.width + 8; height: parent.height }
                Island { id: islandC; visible: win.islands; x: center.x - 4; width: center.width + 8; height: parent.height }
                // thèmes verre : à droite, activité (micro, vocal, musique) | statut (tray, réseau, son, notifs, session)
                readonly property var statusIds: ["tray", "status", "notif", "power"]
                readonly property var rightModel: {
                    const o = BarCfg.rightOrder.slice();
                    if (!(win.islands && Tokens.glassBlur))
                        return o;
                    const i = o.findIndex(m => frame.statusIds.indexOf(m) >= 0);
                    if (i > 0)
                        o.splice(i, 0, "gap");
                    return o;
                }
                readonly property Item rightGap: {
                    const i = frame.rightModel.indexOf("gap");
                    return i >= 0 && rightRep.count > i ? rightRep.itemAt(i) : null;
                }
                readonly property bool splitRight: !!rightGap && rightGap.x > 4
                Island { id: islandR; visible: win.islands; x: frame.splitRight ? right.x + frame.rightGap.x + frame.rightGap.width - 4 : right.x - 4; width: frame.splitRight ? right.width - frame.rightGap.x - frame.rightGap.width + 8 : right.width + 8; height: parent.height }
                Island { id: islandA; visible: frame.splitRight; x: right.x - 4; width: frame.splitRight ? frame.rightGap.x + 4 : 0; height: parent.height }

                // ---- gauche ----
                // largeur des éléments de gauche hors titre de fenêtre : le titre prend
                // le reste de la place jusqu'à l'horloge, jamais plus
                readonly property real leftFixed: {
                    let w = 0;
                    for (let i = 0; i < left.children.length; i++) {
                        const c = left.children[i];
                        if (c !== winTitle && c.visible && c.width > 0)
                            w += c.width + left.spacing;
                    }
                    return w;
                }
                Row {
                    id: left
                    x: win.islands ? 4 : 6
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 4

                    BarMark { barWin: win; visible: BarCfg.on("mark") }
                    BarWorkspaces {
                        outputName: win.outputName
                        visible: BarCfg.on("workspaces")
                        anchors.verticalCenter: parent.verticalCenter
                    }
                    Rectangle {
                        visible: winTitle.visible && !win.islands
                        width: 1
                        height: 14
                        color: Theme.divider
                        anchors.verticalCenter: parent.verticalCenter
                    }
                    BarWindow {
                        id: winTitle
                        outputName: win.outputName
                        visible: BarCfg.on("window") && title.length > 0
                        // icône + marges du BarItem ≈ 40 px, 24 px d'air avant l'horloge
                        maxWidth: Math.max(60, center.x - left.x - frame.leftFixed - 40 - 24)
                    }
                    Rectangle {
                        visible: tasksItem.visible && !win.islands
                        width: 1; height: 14; color: Theme.divider
                        anchors.verticalCenter: parent.verticalCenter
                    }
                    BarTasks {
                        id: tasksItem
                        outputName: win.outputName
                        want: BarCfg.on("tasks")
                        anchors.verticalCenter: parent.verticalCenter
                    }
                    Rectangle {
                        visible: arsenalItem.visible && !win.islands
                        width: 1; height: 14; color: Theme.divider
                        anchors.verticalCenter: parent.verticalCenter
                    }
                    // espace entre l'îlot principal et celui des outils
                    Item {
                        id: toolGap
                        visible: win.islands && Tokens.glassBlur && (arsenalItem.visible || sonoItem.visible || vmItem.visible || vpnItem.visible || camItem.visible)
                        width: 16
                        height: 1
                    }
                    BarArsenal { id: arsenalItem; barWin: win; visible: want; anchors.verticalCenter: parent.verticalCenter }
                    BarSono { id: sonoItem; barWin: win; visible: want; anchors.verticalCenter: parent.verticalCenter }
                    BarVm { id: vmItem; barWin: win; visible: want; anchors.verticalCenter: parent.verticalCenter }
                    Rectangle {
                        visible: vpnItem.visible && !win.islands
                        width: 1; height: 14; color: Theme.divider
                        anchors.verticalCenter: parent.verticalCenter
                    }
                    BarVpn { id: vpnItem; barWin: win; visible: want; anchors.verticalCenter: parent.verticalCenter }
                    Rectangle {
                        visible: camItem.visible && !win.islands
                        width: 1; height: 14; color: Theme.divider
                        anchors.verticalCenter: parent.verticalCenter
                    }
                    BarCam { id: camItem; barWin: win; visible: want; anchors.verticalCenter: parent.verticalCenter }
                }

                // ---- centre ----
                Row {
                    id: center
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.verticalCenter: parent.verticalCenter
                    BarClock { barWin: win; visible: BarCfg.on("clock") }
                }

                // ---- droite (ordre configurable) ----
                Row {
                    id: right
                    anchors.right: parent.right
                    anchors.rightMargin: win.islands ? 4 : 6
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 2

                    BarRecord { visible: want }
                    BarShutdown { barWin: win; visible: want }
                    BarPrivacy { barWin: win; visible: want }
                    BarOps { barWin: win; visible: want }

                    Repeater {
                        id: rightRep
                        model: frame.rightModel

                        Loader {
                            required property string modelData
                            anchors.verticalCenter: parent ? parent.verticalCenter : undefined
                            visible: item ? item.want : false
                            sourceComponent: {
                                switch (modelData) {
                                case "media": return BarCfg.mediaStyle === "pill" ? mediaPillC : mediaC;
                                case "voice": return voiceC;
                                case "metrics": return metricsC;
                                case "tray": return trayC;
                                case "status": return statusC;
                                case "notif": return notifC;
                                case "power": return powerC;
                                case "gap": return gapC;
                                default: return null;
                                }
                            }
                        }
                    }
                }

                Component { id: mediaC; BarMedia { barWin: win; maxText: 180 } }
                Component { id: mediaPillC; BarMediaPill { barWin: win; maxText: 180 } }
                Component { id: voiceC; BarVoice { barWin: win } }
                Component { id: metricsC; BarMetrics { barWin: win } }
                Component { id: trayC; BarTray { barWin: win } }
                Component { id: statusC; BarStatus { barWin: win; want: BarCfg.on("status") } }
                Component { id: notifC; BarNotif { barWin: win; want: BarCfg.on("notif") } }
                Component { id: powerC; BarPower { barWin: win; want: BarCfg.on("power") } }
                Component { id: gapC; Item { readonly property bool want: true; implicitWidth: 16; implicitHeight: 1 } }
            }
        }
    }
}
