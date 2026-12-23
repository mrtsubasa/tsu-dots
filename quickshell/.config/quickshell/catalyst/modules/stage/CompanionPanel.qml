pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.rice
import qs.kit

// Discussion avec le compagnon : en-tête (portrait, nom, œuvre), fil de
// messages, champ de saisie. Entrée = envoyer.
Item {
    id: root

    property real maxHeight: 640
    implicitWidth: 400
    implicitHeight: Math.min(maxHeight, 560)
    focus: true

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 16
        spacing: 12

        RowLayout {
            Layout.fillWidth: true
            spacing: 12

            Art {
                Layout.preferredWidth: 46
                Layout.preferredHeight: 46
                source: Companion.images.length ? Companion.images[Companion.imageIndex % Companion.images.length] : ""
                radius: 23
                fallbackIcon: "person"
            }
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 0
                Txt { role: "overline"; text: (Tokens.glassBlur ? "" : "// ") + "compagnon"; color: Companion.accent }
                Txt { Layout.fillWidth: true; role: "title"; text: Companion.displayName; elide: Text.ElideRight }
                Txt {
                    Layout.fillWidth: true
                    role: "caption"
                    text: Companion.persona ? (Companion.persona.tagline || Companion.persona.work) : "Choisis un perso dans Studio → Bureau"
                    elide: Text.ElideRight
                }
            }
            IconButton {
                icon: "delete_sweep"
                size: 30
                iconSize: 17
                tooltip: "Effacer la discussion"
                disabled: !Companion.history.length
                onClicked: Companion.clearHistory()
            }
            IconButton {
                icon: "tune"
                size: 30
                iconSize: 17
                tooltip: "Changer de perso"
                onClicked: {
                    PanelService.studioPage = "desk";
                    PanelService.show("studio");
                }
            }
        }

        Divider { Layout.fillWidth: true }

        ListView {
            id: list
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            spacing: 8
            model: Companion.history
            onCountChanged: Qt.callLater(() => list.positionViewAtEnd())
            Component.onCompleted: positionViewAtEnd()

            delegate: Item {
                id: msg
                required property var modelData
                readonly property bool mine: modelData.role === "user"
                width: list.width
                height: bub.height

                Rectangle {
                    id: bub
                    anchors.right: msg.mine ? parent.right : undefined
                    anchors.left: msg.mine ? undefined : parent.left
                    width: Math.min(list.width * 0.82, t.implicitWidth + 22)
                    height: t.implicitHeight + 14
                    radius: Tokens.rMd
                    color: msg.mine ? Qt.alpha(Theme.accent, 0.18) : Theme.s2
                    border.width: msg.mine ? 0 : 1
                    border.color: Qt.alpha(Companion.accent, 0.35)
                    Txt {
                        id: t
                        anchors.centerIn: parent
                        width: Math.min(implicitWidth, list.width * 0.82 - 22)
                        role: "body"
                        wrapMode: Text.WordWrap
                        text: msg.modelData.text
                    }
                }
            }

            EmptyState {
                anchors.centerIn: parent
                width: parent.width - 40
                visible: list.count === 0
                icon: "forum"
                title: Companion.ready ? "Dis-lui bonjour" : "Pas de compagnon"
                text: Companion.ready ? (Companion.persona.greeting || "") : "Studio → Bureau → Compagnon"
            }
        }

        Txt {
            visible: Companion.thinking
            role: "caption"
            text: Companion.displayName + " écrit…"
            color: Companion.accent
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 8
            Field {
                id: input
                Layout.fillWidth: true
                placeholder: Companion.ready ? "Parle à " + Companion.displayName + "…" : "Invoque d'abord un perso"
                focus: true
                onAccepted: t => {
                    Companion.chat(t);
                    input.text = "";
                }
            }
            IconButton {
                icon: "send"
                size: 34
                iconSize: 18
                disabled: Companion.thinking || !Companion.ready || !input.text.trim().length
                onClicked: {
                    Companion.chat(input.text);
                    input.text = "";
                }
            }
        }
    }
}
