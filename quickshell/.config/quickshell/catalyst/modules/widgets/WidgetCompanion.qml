pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.rice
import qs.kit

// Compagnon : le perso choisi dans le Studio (Bureau → Compagnon).
// Illustration qui respire, bulle de dialogue (réactions au bureau + réponses
// du chat), clic = réaction, bouton bulle = discuter (panneau « companion »).
Item {
    id: root
    property string wid: ""

    property bool _hovered: false
    property real _breath: 1

    readonly property string src: Companion.images.length ? Companion.images[Companion.imageIndex % Companion.images.length] : ""

    SequentialAnimation on _breath {
        running: root.visible && !Motion.reduced
        loops: Animation.Infinite
        NumberAnimation { to: 1.015; duration: 1800; easing.type: Easing.InOutSine }
        NumberAnimation { to: 1.0; duration: 1800; easing.type: Easing.InOutSine }
    }

    // ---- pas encore de perso ----
    EmptyState {
        anchors.centerIn: parent
        width: parent.width - 24
        visible: !Companion.ready
        icon: Companion.summoning ? "hourglass_top" : "person_search"
        title: Companion.summoning ? "Invocation…" : "Aucun compagnon"
        text: Companion.summoning ? Companion.step : (Companion.error || "Choisis un perso dans Studio → Bureau → Compagnon")
    }

    // ---- illustration ----
    Item {
        id: frame
        visible: Companion.ready
        anchors.top: parent.top
        anchors.topMargin: bubble.visible ? bubble.height + 10 : 0
        anchors.bottom: plate.top
        anchors.bottomMargin: -14
        anchors.horizontalCenter: parent.horizontalCenter
        width: Math.min(parent.width, height * 0.78)
        scale: root._breath * pop.s
        transformOrigin: Item.Bottom
        Behavior on anchors.topMargin { NumberAnimation { duration: Motion.dur(Motion.base); easing.type: Easing.OutCubic } }

        QtObject { id: pop; property real s: 1 }
        SequentialAnimation {
            id: popAnim
            NumberAnimation { target: pop; property: "s"; to: 1.05; duration: 110 }
            NumberAnimation { target: pop; property: "s"; to: 1.0; duration: 320; easing.type: Easing.OutBack }
        }

        // halo couleur signature
        Rectangle {
            anchors.fill: parent
            anchors.margins: -6
            radius: Tokens.rLg + 6
            color: "transparent"
            border.width: 2
            border.color: Qt.alpha(Companion.accent, root._hovered ? 0.7 : 0.35)
            Behavior on border.color { ColorAnimation { duration: Motion.dur(Motion.fast) } }
        }

        Art {
            id: art
            anchors.fill: parent
            source: root.src
            radius: Tokens.rLg
            fallbackIcon: "person"
            opacity: ready ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: Motion.dur(Motion.slow) } }
        }

        // dégradé bas pour la plaque
        Rectangle {
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            height: parent.height * 0.3
            radius: Tokens.rLg
            gradient: Gradient {
                GradientStop { position: 0; color: "transparent" }
                GradientStop { position: 1; color: Qt.alpha(Theme.s0, 0.85) }
            }
        }

        HoverHandler {
            onHoveredChanged: {
                root._hovered = hovered;
                if (hovered && Math.random() < 0.4)
                    Companion.react("hover");
            }
        }
        TapHandler {
            onTapped: {
                popAnim.restart();
                Companion.react("poke");
            }
            onDoubleTapped: Companion.nextImage()
        }
    }

    // ---- plaque nom ----
    Rectangle {
        id: plate
        visible: Companion.ready
        anchors.bottom: parent.bottom
        anchors.horizontalCenter: parent.horizontalCenter
        width: Math.min(parent.width, plateRow.implicitWidth + 24)
        height: 38
        radius: 19
        color: Qt.alpha(Theme.s1, 0.94)
        border.width: 1
        border.color: Qt.alpha(Companion.accent, 0.5)

        RowLayout {
            id: plateRow
            anchors.centerIn: parent
            spacing: 8
            Rectangle {
                Layout.preferredWidth: 8
                Layout.preferredHeight: 8
                radius: 4
                color: Companion.thinking ? Theme.warning : Companion.accent
                SequentialAnimation on opacity {
                    running: Companion.thinking
                    loops: Animation.Infinite
                    NumberAnimation { to: 0.3; duration: 400 }
                    NumberAnimation { to: 1; duration: 400 }
                }
            }
            ColumnLayout {
                spacing: -2
                Txt {
                    role: "label"
                    text: Companion.displayName
                    font.weight: Font.DemiBold
                    elide: Text.ElideRight
                    Layout.maximumWidth: root.width - 90
                }
                Txt {
                    visible: !!(Companion.persona && Companion.persona.work)
                    role: "caption"
                    text: Companion.persona ? Companion.persona.work : ""
                    elide: Text.ElideRight
                    Layout.maximumWidth: root.width - 90
                }
            }
            IconButton {
                icon: "chat_bubble"
                size: 28
                iconSize: 16
                tooltip: "Discuter"
                onClicked: PanelService.openAt("companion", QsWindow.window, plate)
            }
        }
    }

    // ---- bulle ----
    Rectangle {
        id: bubble
        visible: Companion.ready && Companion.line.length > 0 && shown
        property bool shown: false
        anchors.top: parent.top
        anchors.horizontalCenter: parent.horizontalCenter
        width: Math.min(root.width, bubbleTxt.implicitWidth + 24)
        height: bubbleTxt.implicitHeight + 16
        radius: Tokens.rMd
        color: Qt.alpha(Theme.s2, 0.96)
        border.width: 1
        border.color: Qt.alpha(Companion.accent, 0.6)
        opacity: shown ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: Motion.dur(Motion.base) } }

        // petite pointe vers le perso
        Rectangle {
            width: 10
            height: 10
            rotation: 45
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.verticalCenter: parent.bottom
            color: parent.color
            border.width: 1
            border.color: parent.border.color
            z: -1
        }

        Txt {
            id: bubbleTxt
            anchors.centerIn: parent
            width: Math.min(implicitWidth, root.width - 24)
            role: "body"
            wrapMode: Text.WordWrap
            maximumLineCount: 5
            elide: Text.ElideRight
            horizontalAlignment: Text.AlignHCenter
            text: Companion.line
        }

        Timer {
            id: hideBubble
            interval: Math.max(4500, Companion.line.length * 70)
            onTriggered: bubble.shown = false
        }
        Connections {
            target: Companion
            function onLineSeqChanged() {
                bubble.shown = true;
                hideBubble.restart();
            }
        }
    }
}
