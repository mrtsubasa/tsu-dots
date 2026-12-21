import QtQuick
import Quickshell
import qs.rice
import qs.kit

// Lecture en cours, style « pilule » : capsule titre + mini-spectre en points
// + pochette ronde (disque qui tourne pendant la lecture) à droite.
// Mêmes gestes que BarMedia : clic = carte média ; clic milieu = lecture/pause ;
// molette = piste suivante/précédente.
BarItem {
    id: root

    property var barWin: null
    property int maxText: 200
    readonly property int dots: 6

    want: BarCfg.on("media") && Players.has && Players.title.length > 0
    tooltip: Players.artist.length ? Players.title + " — " + Players.artist : Players.title
    padX: 0
    spacing: 0
    active: PanelService.active === "media" && PanelService.outputName === (barWin ? barWin.outputName : "")

    onClicked: mouse => {
        if (mouse.button === Qt.MiddleButton)
            Players.playPause();
        else
            PanelService.openAt("media", root.barWin, root);
    }
    onWheel: w => {
        if (w.angleDelta.y > 0)
            Players.prev();
        else
            Players.next();
    }

    // cava seulement quand la pilule est visible et que ça joue
    property bool _counted: false
    function _watch(on) {
        if (on === _counted) return;
        _counted = on;
        Cava.users = Math.max(0, Cava.users + (on ? 1 : -1));
    }
    readonly property bool _wantCava: want && Players.playing && !Motion.reduced
    on_WantCavaChanged: _watch(_wantCava)
    Component.onCompleted: _watch(_wantCava)
    Component.onDestruction: _watch(false)

    readonly property real disc: Tokens.barItem - 4

    Item {
        id: shape
        implicitWidth: pill.width + root.disc * 0.5 + 2
        implicitHeight: Tokens.barItem

        // capsule titre (passe sous la pochette)
        Rectangle {
            id: pill
            anchors.verticalCenter: parent.verticalCenter
            height: Math.round(Tokens.barItem * 0.78)
            width: label.width + spectrum.width + 12 + 8 + 6 + root.disc * 0.5 + 4
            radius: height / 2
            color: root.hovered || root.active ? Theme.s3 : Theme.s2
            border.width: 1
            border.color: Players.playing ? Qt.alpha(Theme.accent, 0.35) : Theme.border
            Behavior on color { ColorAnimation { duration: Motion.dur(Motion.fast) } }
            Behavior on border.color { ColorAnimation { duration: Motion.dur(Motion.fast) } }

            Txt {
                id: label
                x: 12
                anchors.verticalCenter: parent.verticalCenter
                role: "label"
                text: Players.title
                elide: Text.ElideRight
                color: Players.playing ? Theme.text : Theme.textSub
                width: Math.min(implicitWidth, root.maxText)
            }

            // mini-spectre : des points au repos, de petites barres quand ça joue
            Row {
                id: spectrum
                x: label.x + label.width + 8
                anchors.verticalCenter: parent.verticalCenter
                spacing: 2.5

                Repeater {
                    model: root.dots

                    Rectangle {
                        required property int index
                        readonly property real level: {
                            const v = Cava.values;
                            if (!Players.playing || !v.length)
                                return 0;
                            // échantillonne le spectre sur la largeur
                            return v[Math.min(v.length - 1, Math.floor((index + 0.5) * v.length / root.dots))] || 0;
                        }
                        anchors.verticalCenter: parent.verticalCenter
                        width: 3
                        height: 3 + level * (pill.height * 0.5)
                        radius: 1.5
                        color: Players.playing ? Theme.accent : Theme.textFaint
                        opacity: Players.playing ? 0.55 + level * 0.45 : 0.6
                        Behavior on height { NumberAnimation { duration: 90; easing.type: Easing.OutQuad } }
                    }
                }
            }
        }

        // pochette ronde qui chevauche le bout de la capsule
        Item {
            id: cover
            width: root.disc
            height: root.disc
            anchors.verticalCenter: parent.verticalCenter
            anchors.right: parent.right

            // anneau d'accent
            Rectangle {
                anchors.fill: parent
                radius: width / 2
                color: Theme.s1
                border.width: 1.5
                border.color: Players.playing ? Theme.accent : Theme.borderStrong
            }

            Art {
                id: art
                anchors.fill: parent
                anchors.margins: 2.5
                source: Players.artUrl
                radius: width / 2
                fallbackIcon: "music_note"

                RotationAnimator on rotation {
                    from: 0
                    to: 360
                    duration: 9000
                    loops: Animation.Infinite
                    running: Players.playing && !Motion.reduced && root.visible
                }
            }

            // trou central du vinyle
            Rectangle {
                anchors.centerIn: parent
                width: 4
                height: 4
                radius: 2
                color: Theme.s1
                visible: art.ready
            }

            // pause : voile + icône
            Rectangle {
                visible: !Players.playing
                anchors.fill: art
                radius: width / 2
                color: Qt.rgba(0, 0, 0, 0.45)
                Icon {
                    anchors.centerIn: parent
                    name: "pause"
                    size: 12
                    fill: 1
                    color: "white"
                }
            }
        }
    }
}
