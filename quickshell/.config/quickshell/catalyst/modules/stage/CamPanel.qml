pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.rice
import qs.kit

// Panneau caméra : active/désactive un filtre temps réel sur la webcam
// (via le singleton Cam -> GStreamer -> caméra virtuelle). En haut, l'aperçu
// en direct de la caméra virtuelle (CamLive) ; dessous, les filtres en
// tuiles ou la composition multi-sources (onglet Scène, CamScene).
// Rappel : sélectionner la caméra virtuelle dans Discord/navigateur.
FocusScope {
    id: root
    property real maxHeight: 700
    property string tab: Cam.preset === "scene" ? "scene" : "filters"
    readonly property string sinkName: Cam.sink.indexOf("video0") >= 0 ? "OBS Virtual Camera" : "Catalyst Cam"
    readonly property var current: Cam.presets.find(p => p.id === Cam.preset) || null

    implicitWidth: 440
    implicitHeight: Math.min(maxHeight, top.implicitHeight + col.implicitHeight + 16 * 2 + 14)

    Component.onCompleted: Cam.refresh()
    // l'état peut changer hors du panneau (barre, script) : on le relit
    Timer { interval: 3000; repeat: true; running: root.visible; onTriggered: Cam.refresh() }

    Pane {
        id: pane
        anchors.fill: parent
        level: 2
        radius: Tokens.rXl

        // ---- partie fixe : en-tête, aperçu, onglets ----
        ColumnLayout {
            id: top
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: 16
            spacing: 12

            RowLayout {
                Layout.fillWidth: true
                spacing: 10
                Rectangle {
                    implicitWidth: 34
                    implicitHeight: 34
                    radius: 17
                    color: Cam.on ? Theme.success : Qt.alpha(Theme.text, 0.1)
                    Behavior on color { ColorAnimation { duration: Motion.dur(Motion.base) } }
                    Icon {
                        anchors.centerIn: parent
                        name: Cam.on ? "videocam" : "videocam_off"
                        size: 19
                        fill: Cam.on ? 1 : 0
                        color: Cam.on ? Theme.onAccent : Theme.text
                    }
                }
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 0
                    Txt { text: "Caméra"; role: "title" }
                    Txt {
                        Layout.fillWidth: true
                        role: "caption"
                        elide: Text.ElideRight
                        color: Cam.on ? Theme.success : Theme.textSub
                        text: Cam.sceneOn ? "Scène diffusée"
                            : (Cam.on ? "« " + Cam.labelOf(Cam.preset) + " » actif" : "Désactivée")
                    }
                }
                Toggle {
                    checked: Cam.on
                    onToggled: Cam.on ? Cam.stop() : Cam.start(root.tab === "scene" ? "scene" : (Cam.preset === "scene" ? "cyber" : Cam.preset))
                }
            }

            // ---- aperçu de la caméra virtuelle (la scène a le sien, éditable) ----
            Rectangle {
                id: monitor
                visible: root.tab === "filters"
                Layout.fillWidth: true
                Layout.preferredHeight: Math.round(width * 9 / 16)
                radius: Tokens.rLg
                gradient: Gradient {
                    GradientStop { position: 0; color: Qt.alpha(Theme.text, 0.07) }
                    GradientStop { position: 1; color: Qt.alpha(Theme.text, 0.02) }
                }

                CamLive {
                    id: live
                    anchors.fill: parent
                    radius: monitor.radius
                    want: monitor.visible
                }

                // repli : coupée, ou en attente de la première image
                ColumnLayout {
                    visible: !live.ready
                    anchors.centerIn: parent
                    spacing: 6
                    Spinner {
                        visible: Cam.on
                        Layout.alignment: Qt.AlignHCenter
                    }
                    Icon {
                        visible: !Cam.on
                        Layout.alignment: Qt.AlignHCenter
                        name: "videocam_off"
                        size: 30
                        color: Theme.textFaint
                    }
                    Txt {
                        Layout.alignment: Qt.AlignHCenter
                        role: "label"
                        color: Theme.textSub
                        text: Cam.on ? "Connexion à l'aperçu…" : "Aperçu de la caméra virtuelle"
                    }
                    Txt {
                        visible: !Cam.on
                        Layout.alignment: Qt.AlignHCenter
                        role: "caption"
                        color: Theme.textFaint
                        text: Cam.sink.length ? "Choisis un filtre pour voir le rendu." : "Aucune caméra virtuelle (v4l2loopback)."
                    }
                }

                // pastilles : direct + caméra cible, filtre en cours
                Row {
                    visible: Cam.on
                    anchors.left: parent.left
                    anchors.top: parent.top
                    anchors.margins: 10
                    spacing: 6
                    Rectangle {
                        implicitWidth: liveRow.implicitWidth + 16
                        implicitHeight: 22
                        radius: 11
                        color: Qt.rgba(0, 0, 0, 0.5)
                        Row {
                            id: liveRow
                            anchors.centerIn: parent
                            spacing: 5
                            Rectangle {
                                anchors.verticalCenter: parent.verticalCenter
                                width: 7
                                height: 7
                                radius: 4
                                color: live.ready ? "#ff453a" : "#8e8e93"
                                SequentialAnimation on opacity {
                                    running: live.ready
                                    loops: Animation.Infinite
                                    NumberAnimation { to: 0.35; duration: 900; easing.type: Easing.InOutSine }
                                    NumberAnimation { to: 1; duration: 900; easing.type: Easing.InOutSine }
                                }
                            }
                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: live.ready ? "EN DIRECT" : "EN ATTENTE"
                                font.family: Theme.uiFont
                                font.pixelSize: 10
                                font.weight: Font.DemiBold
                                font.letterSpacing: 0.6
                                color: "white"
                            }
                        }
                    }
                    Rectangle {
                        implicitWidth: sinkTxt.implicitWidth + 16
                        implicitHeight: 22
                        radius: 11
                        color: Qt.rgba(0, 0, 0, 0.5)
                        Text {
                            id: sinkTxt
                            anchors.centerIn: parent
                            text: root.sinkName
                            font.family: Theme.uiFont
                            font.pixelSize: 10
                            font.weight: Font.Medium
                            color: Qt.rgba(1, 1, 1, 0.85)
                        }
                    }
                }
                Rectangle {
                    visible: Cam.on && root.current !== null
                    anchors.left: parent.left
                    anchors.bottom: parent.bottom
                    anchors.margins: 10
                    implicitWidth: curRow.implicitWidth + 18
                    implicitHeight: 26
                    radius: 13
                    color: Qt.rgba(0, 0, 0, 0.5)
                    Row {
                        id: curRow
                        anchors.centerIn: parent
                        spacing: 6
                        Icon {
                            anchors.verticalCenter: parent.verticalCenter
                            name: root.current ? root.current.icon : ""
                            size: 14
                            fill: 1
                            color: "white"
                        }
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: root.current ? root.current.label : ""
                            font.family: Theme.uiFont
                            font.pixelSize: 11
                            font.weight: Font.DemiBold
                            color: "white"
                        }
                    }
                }
                IconButton {
                    visible: Cam.on
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    anchors.margins: 8
                    size: 30
                    icon: "stop"
                    variant: "tonal"
                    tooltip: "Couper la caméra virtuelle"
                    onClicked: Cam.stop()
                }
                // liseré
                Rectangle {
                    anchors.fill: parent
                    radius: parent.radius
                    color: "transparent"
                    border.width: 1
                    border.color: Qt.alpha(Theme.text, 0.08)
                }
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 6
                Icon { name: "info"; size: 13; color: Theme.textFaint }
                Txt {
                    Layout.fillWidth: true
                    role: "caption"
                    font.pixelSize: 11
                    color: Theme.textFaint
                    elide: Text.ElideRight
                    text: Cam.sink.length
                        ? "Dans Discord ou le navigateur, choisis « " + root.sinkName + " »."
                        : "Aucune caméra virtuelle détectée (v4l2loopback)."
                }
            }

            Segmented {
                Layout.fillWidth: true
                model: [{ id: "filters", label: "Filtres", icon: "auto_fix_high" }, { id: "scene", label: "Scène", icon: "dashboard" }]
                current: root.tab
                onSelected: id => root.tab = id
            }
        }

        // ---- partie défilante ----
        Flickable {
            id: flick
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: top.bottom
            anchors.bottom: parent.bottom
            anchors.leftMargin: 16
            anchors.rightMargin: 16
            anchors.topMargin: 14
            anchors.bottomMargin: 16
            contentHeight: col.implicitHeight
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            flickableDirection: Flickable.VerticalFlick

            ColumnLayout {
                id: col
                width: flick.width
                spacing: 14

                CamScene {
                    visible: root.tab === "scene"
                    Layout.fillWidth: true
                }

                // ---- filtres par groupe ----
                Repeater {
                    model: Cam.groups
                    ColumnLayout {
                        id: grp
                        required property string modelData
                        visible: root.tab === "filters"
                        Layout.fillWidth: true
                        spacing: 8
                        Txt { text: grp.modelData; role: "overline"; color: Theme.textFaint }
                        GridLayout {
                            Layout.fillWidth: true
                            columns: 4
                            columnSpacing: 8
                            rowSpacing: 8
                            Repeater {
                                model: Cam.presetsOf(grp.modelData)
                                CamTile {
                                    required property var modelData
                                    Layout.fillWidth: true
                                    Layout.preferredWidth: 1
                                    icon: modelData.icon
                                    label: modelData.label
                                    badge: modelData.ai === true ? "GPU" : ""
                                    active: Cam.on && Cam.preset === modelData.id
                                    onClicked: Cam.select(modelData.id)
                                }
                            }
                        }

                        // image utilisée par Fond vert / Fond image / Image fixe
                        Rectangle {
                            visible: grp.modelData === "Fond"
                            Layout.fillWidth: true
                            implicitHeight: 52
                            radius: Tokens.rLg
                            color: Qt.alpha(Theme.text, 0.05)
                            border.width: 1
                            border.color: Qt.alpha(Theme.text, 0.06)
                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 8
                                anchors.rightMargin: 8
                                spacing: 10
                                Art {
                                    Layout.preferredWidth: 64
                                    Layout.preferredHeight: 36
                                    source: Cam.image.length ? "file://" + Cam.image : ""
                                    radius: Tokens.rSm
                                    fallbackIcon: "image"
                                }
                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 0
                                    Txt { role: "label"; font.pixelSize: 12; text: "Image de fond" }
                                    Txt {
                                        Layout.fillWidth: true
                                        role: "caption"
                                        font.pixelSize: 11
                                        color: Theme.textSub
                                        elide: Text.ElideMiddle
                                        text: Cam.image.length ? Cam.image.split("/").pop() : "Dernier fond d'écran"
                                    }
                                }
                                Button {
                                    variant: "secondary"
                                    icon: "folder_open"
                                    text: "Changer"
                                    onClicked: Cam.pickImage()
                                }
                            }
                        }
                    }
                }

                Txt {
                    visible: Cam.note.length > 0
                    Layout.fillWidth: true
                    role: "caption"
                    color: Cam.noteError ? Theme.error : Theme.textSub
                    wrapMode: Text.WordWrap
                    text: Cam.note
                }
            }
        }
    }
}
