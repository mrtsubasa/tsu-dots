pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.rice
import qs.kit
import "../topbar"

// Panneau vocal : membres du (des) salon(s) en cours, qui parle en direct,
// micro / casque coupé, puis l'état de chaque plateforme avec l'action à
// faire (autoriser Discord, activer Vesktop…).
Item {
    id: root

    implicitWidth: 360
    implicitHeight: col.implicitHeight + 32

    readonly property var cur: Voice.current

    function statusText(s) {
        switch (s.status) {
        case "live": return "En vocal";
        case "idle": return "Connecté";
        case "auth": return "À autoriser";
        case "setup": return "À configurer";
        case "error": return "Erreur";
        default: return "Fermé";
        }
    }
    function statusTone(s) {
        switch (s.status) {
        case "live": return Theme.success;
        case "idle": return Theme.accent;
        case "auth":
        case "setup": return Theme.warning;
        case "error": return Theme.error;
        default: return Theme.textFaint;
        }
    }

    ColumnLayout {
        id: col
        anchors.fill: parent
        anchors.margins: 16
        spacing: 14

        PanelHead {
            Layout.fillWidth: true
            icon: root.cur ? Voice.iconFor(root.cur.id) : "graphic_eq"
            tone: Voice.speakers.length ? Theme.success : Theme.accent
            overline: "vocal"
            title: root.cur ? root.cur.channel : "Pas en vocal"
            subtitle: root.cur ? root.cur.label + (root.cur.server ? " · " + root.cur.server : "") + " · " + root.cur.members.length + (root.cur.members.length > 1 ? " personnes" : " personne") : "Rejoins un salon sur une des plateformes ci-dessous"
        }

        // ---- un bloc par salon actif (en général un seul) ----
        Repeater {
            model: Voice.liveSources

            ColumnLayout {
                id: block
                required property var modelData
                Layout.fillWidth: true
                spacing: 4

                SectionHeader {
                    Layout.fillWidth: true
                    visible: Voice.liveSources.length > 1
                    text: block.modelData.label + " · " + block.modelData.channel
                }

                Repeater {
                    model: block.modelData.members

                    Rectangle {
                        id: row
                        required property var modelData
                        Layout.fillWidth: true
                        implicitHeight: 42
                        radius: Tokens.rMd
                        color: modelData.speaking ? Qt.alpha(Theme.success, 0.10) : "transparent"
                        Behavior on color { ColorAnimation { duration: Motion.dur(Motion.fast) } }

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 8
                            anchors.rightMargin: 8
                            spacing: 11

                            VoiceFace {
                                person: row.modelData
                                size: 28
                                ring: Theme.s1
                            }
                            Txt {
                                Layout.fillWidth: true
                                role: "body"
                                text: row.modelData.name
                                elide: Text.ElideRight
                                color: row.modelData.speaking ? Theme.text : Theme.textSub
                                font.weight: row.modelData.speaking ? Font.DemiBold : Font.Normal
                            }
                            Badge {
                                visible: row.modelData.self
                                label: "moi"
                                tone: Theme.s3
                                ink: Theme.textSub
                            }
                            // égaliseur animé tant que la personne parle
                            Row {
                                visible: row.modelData.speaking
                                spacing: 2
                                Repeater {
                                    model: 3
                                    Rectangle {
                                        id: bar
                                        required property int index
                                        width: 3
                                        height: 6
                                        radius: 1.5
                                        anchors.verticalCenter: parent.verticalCenter
                                        color: Theme.success
                                        SequentialAnimation on height {
                                            running: row.modelData.speaking && !Motion.reduced
                                            loops: Animation.Infinite
                                            PauseAnimation { duration: bar.index * 90 }
                                            NumberAnimation { to: 13; duration: 220; easing.type: Easing.OutQuad }
                                            NumberAnimation { to: 5; duration: 260; easing.type: Easing.InQuad }
                                        }
                                    }
                                }
                            }
                            Icon {
                                visible: row.modelData.deaf
                                name: "headset_off"
                                size: 16
                                color: Theme.error
                            }
                            Icon {
                                visible: row.modelData.muted && !row.modelData.deaf
                                name: "mic_off"
                                size: 16
                                color: Theme.error
                            }
                        }
                    }
                }
            }
        }

        // ---- plateformes ----
        SectionHeader {
            Layout.fillWidth: true
            text: "Plateformes"
            actionIcon: "refresh"
            onAction: Voice.refresh()
        }

        Repeater {
            model: Voice.sources

            RowLayout {
                id: plat
                required property var modelData
                Layout.fillWidth: true
                spacing: 10

                Icon {
                    name: Voice.iconFor(plat.modelData.id)
                    size: 18
                    color: plat.modelData.status === "off" ? Theme.textFaint : Theme.textSub
                }
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 0
                    Txt {
                        role: "label"
                        text: plat.modelData.label
                        color: plat.modelData.status === "off" ? Theme.textSub : Theme.text
                    }
                    Txt {
                        Layout.fillWidth: true
                        visible: text.length > 0
                        role: "caption"
                        text: plat.modelData.status === "live" ? (plat.modelData.server ? plat.modelData.server + " › " : "") + plat.modelData.channel : plat.modelData.hint
                        wrapMode: Text.WordWrap
                        maximumLineCount: 2
                        elide: Text.ElideRight
                    }
                }
                Button {
                    visible: plat.modelData.status === "auth"
                    text: "Autoriser"
                    variant: "primary"
                    height_: 26
                    onClicked: Voice.auth(plat.modelData.id)
                }
                Rectangle {
                    visible: plat.modelData.status !== "auth"
                    implicitWidth: chip.implicitWidth + 14
                    implicitHeight: 20
                    radius: 10
                    color: Qt.alpha(root.statusTone(plat.modelData), 0.14)
                    Txt {
                        id: chip
                        anchors.centerIn: parent
                        role: "caption"
                        text: root.statusText(plat.modelData)
                        color: root.statusTone(plat.modelData)
                    }
                }
            }
        }
    }
}
