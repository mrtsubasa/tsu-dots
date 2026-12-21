import QtQuick
import qs.rice
import qs.kit

// Vocal en cours (Discord, Vesktop, TeamSpeak, Mumble, Vybe) : avatars
// empilés qui s'allument quand la personne parle + qui parle / nom du salon.
// Visible uniquement en vocal. Clic = panneau vocal.
BarItem {
    id: root

    property var barWin: null
    property int maxFaces: 4
    property int maxText: 140

    readonly property var src: Voice.current
    readonly property var people: Voice.members
    // ceux qui parlent passent devant
    readonly property var shown: people.slice().sort((a, b) => (b.speaking ? 1 : 0) - (a.speaking ? 1 : 0)).slice(0, maxFaces)
    readonly property int extra: Math.max(0, people.length - maxFaces)

    want: Voice.enabled && (Voice.live || Voice.needsAction)
    tooltip: !src ? "Vocal : une plateforme attend ton autorisation" : src ? src.label + " · " + (src.server ? src.server + " › " : "") + src.channel + " — " + people.length + " en vocal" : ""
    padX: 8
    spacing: 7
    active: PanelService.active === "voice" && PanelService.outputName === (barWin ? barWin.outputName : "")
    onClicked: PanelService.openAt("voice", root.barWin, root)

    // hors vocal : simple voyant « à configurer »
    Item {
        visible: !root.src
        width: 16
        height: 16
        anchors.verticalCenter: parent.verticalCenter
        Icon { anchors.centerIn: parent; name: "graphic_eq"; size: 16; color: Theme.textSub }
        Rectangle {
            width: 6; height: 6; radius: 3
            anchors.right: parent.right
            anchors.top: parent.top
            color: Theme.warning
        }
    }

    Icon {
        visible: !!root.src
        anchors.verticalCenter: parent.verticalCenter
        name: root.src ? Voice.iconFor(root.src.id) : "mic"
        size: 15
        fill: Voice.speakers.length ? 1 : 0
        color: Voice.speakers.length ? Theme.success : Theme.textSub
        Behavior on color { ColorAnimation { duration: Motion.dur(Motion.fast) } }
    }

    Row {
        anchors.verticalCenter: parent.verticalCenter
        spacing: -4

        Repeater {
            model: root.shown
            VoiceFace {
                required property var modelData
                required property int index
                person: modelData
                size: Tokens.barItem - 6
                ring: Theme.s1
                z: root.shown.length - index
            }
        }

        Rectangle {
            visible: root.extra > 0
            width: Tokens.barItem - 6
            height: width
            radius: width / 2
            color: Theme.s3
            border.width: 2
            border.color: Theme.s1
            Txt {
                anchors.centerIn: parent
                role: "caption"
                text: "+" + root.extra
                color: Theme.textSub
                font.pixelSize: 9
            }
        }
    }

    Txt {
        visible: !!root.src
        anchors.verticalCenter: parent.verticalCenter
        role: "label"
        elide: Text.ElideRight
        width: Math.min(implicitWidth, root.maxText)
        text: Voice.speakers.length ? Voice.speakers.map(m => m.name).join(", ") : (root.src ? root.src.channel : "")
        color: Voice.speakers.length ? Theme.text : Theme.textSub
    }
}
