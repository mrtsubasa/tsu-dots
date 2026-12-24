pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.rice
import qs.kit

// Lecteur du Glance façon widget Musique macOS : pochette, titre, spectre
// cava sous le titre, barre de progression et commandes. Cava et la position
// ne tournent que tant que la tuile est affichée.
GlanceTile {
    id: root

    property bool _on: false
    function _watch(on) {
        if (on === _on)
            return;
        _on = on;
        Cava.users = Math.max(0, Cava.users + (on ? 1 : -1));
        Players.posWatchers = Math.max(0, Players.posWatchers + (on ? 1 : -1));
    }
    onVisibleChanged: _watch(visible)
    Component.onCompleted: _watch(visible)
    Component.onDestruction: _watch(false)

    function fmt(s) {
        if (!(s > 0))
            return "0:00";
        const m = Math.floor(s / 60);
        const ss = Math.floor(s % 60);
        return m + ":" + (ss < 10 ? "0" : "") + ss;
    }

    ColumnLayout {
        anchors.fill: parent
        visible: Players.has
        spacing: 10

        RowLayout {
            Layout.fillWidth: true
            spacing: 12
            Art {
                Layout.preferredWidth: 64
                Layout.preferredHeight: 64
                source: Players.artUrl
                radius: 12
                fallbackIcon: "music_note"
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Players.canRaise ? Qt.PointingHandCursor : Qt.ArrowCursor
                    onClicked: Players.raise()
                }
            }
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 1
                Txt { role: "caption"; color: Theme.accent; font.weight: Font.DemiBold; text: Players.identity || "Lecteur" }
                Txt {
                    Layout.fillWidth: true
                    role: "label"
                    strong: true
                    text: Players.title.length ? Players.title : "Aucun titre"
                }
                Txt {
                    Layout.fillWidth: true
                    role: "caption"
                    color: Theme.textSub
                    text: Players.artist.length ? Players.artist : "Artiste inconnu"
                }
            }
        }

        // spectre audio
        Row {
            id: bars
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.minimumHeight: 18
            readonly property int n: Cava.bars
            readonly property real gap: 3
            spacing: gap
            readonly property real barW: (width - gap * (n - 1)) / Math.max(1, n)
            Repeater {
                model: bars.n
                Rectangle {
                    required property int index
                    readonly property real v: index < Cava.values.length ? Cava.values[index] : 0
                    anchors.bottom: parent.bottom
                    width: bars.barW
                    height: Math.max(3, v * bars.height)
                    radius: Math.min(width, 3) / 2
                    color: Qt.alpha(Theme.accent, 0.35 + 0.6 * v)
                    Behavior on height { NumberAnimation { duration: Motion.dur(90); easing.type: Easing.OutQuad } }
                }
            }
        }

        // progression
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 3
            visible: Players.length > 0
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: 4
                radius: 2
                color: Qt.alpha(Theme.text, 0.12)
                Rectangle {
                    width: parent.width * Math.max(0, Math.min(1, Players.position / Math.max(1, Players.length)))
                    height: parent.height
                    radius: 2
                    color: Theme.text
                }
                MouseArea {
                    anchors.fill: parent
                    anchors.margins: -6
                    enabled: Players.canSeek
                    cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                    onClicked: m => Players.seekTo(Players.length * Math.max(0, Math.min(1, (m.x - 6) / parent.width)))
                }
            }
            RowLayout {
                Layout.fillWidth: true
                Txt { role: "mono"; font.pixelSize: 10; color: Theme.textFaint; text: root.fmt(Players.position) }
                Item { Layout.fillWidth: true }
                Txt { role: "mono"; font.pixelSize: 10; color: Theme.textFaint; text: "-" + root.fmt(Players.length - Players.position) }
            }
        }

        RowLayout {
            Layout.alignment: Qt.AlignHCenter
            spacing: 18
            IconButton { icon: "skip_previous"; size: 34; disabled: !Players.canPrev; onClicked: Players.prev() }
            IconButton {
                icon: Players.playing ? "pause" : "play_arrow"
                size: 42
                variant: "filled"
                onClicked: Players.playPause()
            }
            IconButton { icon: "skip_next"; size: 34; disabled: !Players.canNext; onClicked: Players.next() }
        }
    }

    ColumnLayout {
        anchors.centerIn: parent
        visible: !Players.has
        spacing: 6
        Icon { Layout.alignment: Qt.AlignHCenter; name: "music_off"; size: 28; color: Theme.textFaint }
        Txt { Layout.alignment: Qt.AlignHCenter; role: "caption"; text: "Rien en lecture"; color: Theme.textFaint }
    }
}
