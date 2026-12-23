pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell.Widgets
import qs.rice
import qs.kit

// Rendu façon macOS d'une NotifCard (thèmes verre, Tokens.glassBlur) :
// carte de verre isolée, icône d'app à gauche, titre gras + heure à droite,
// texte, vignette d'image à droite ; × en haut à gauche et actions au survol.
// Toute la donnée vient de `host` (NotifCard) : un seul modèle, deux rendus.
Item {
    id: mac

    required property Item host
    readonly property bool hot: host.hovered
    // toasts : actions au survol (carte épurée) ; historique : toujours visibles
    readonly property bool showActions: !host.popup || hot
    readonly property string title: host.summary.length ? host.summary : host.appName
    readonly property bool hasFileBtns: host.fileSrc.length > 0
    // une « image » image://icon/… est une icône de thème, pas un avatar
    readonly property bool imageIsIcon: host.imageSrc.startsWith("image://icon/")
    readonly property string iconShown: imageIsIcon ? host.imageSrc : host.iconSrc

    implicitHeight: card.implicitHeight

    Pane {
        id: card
        anchors.left: parent.left
        anchors.right: parent.right
        implicitHeight: col.implicitHeight + 24
        level: 2
        glass: true
        radius: Tokens.rLg + 2
        shadow: mac.host.popup
        tint: mac.host.critical ? Qt.alpha(Theme.error, 0.10) : "transparent"
        borderColor: mac.host.critical ? Qt.alpha(Theme.error, 0.5) : Theme.borderStrong

        StateLayer {
            anchors.fill: parent
            radius: card.radius
            hoverAlpha: 0.03
            pressAlpha: 0.07
            onClicked: mouse => {
                if (mouse.button === Qt.MiddleButton)
                    Notifs.hidePopup(mac.host.notif);
                else if (mouse.button === Qt.LeftButton)
                    Notifs.invokeDefault(mac.host.notif);
            }
        }

        ColumnLayout {
            id: col
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: 12
            anchors.leftMargin: 14
            spacing: 9

            RowLayout {
                Layout.fillWidth: true
                spacing: 11

                // icône d'app (ou avatar pour une image carrée), squircle
                Item {
                    Layout.alignment: Qt.AlignTop
                    implicitWidth: 38
                    implicitHeight: 38

                    Rectangle {
                        anchors.fill: parent
                        radius: Math.round(width * 0.24)
                        visible: !avatar.visible
                        color: Qt.alpha(Theme.text, 0.08)
                        IconImage {
                            id: appIcon
                            anchors.centerIn: parent
                            implicitSize: 30
                            source: mac.iconShown
                            visible: mac.iconShown.length > 0 && status === Image.Ready && !mac.host.fileImg
                        }
                        Icon {
                            anchors.centerIn: parent
                            visible: !appIcon.visible
                            name: mac.host.critical ? "error" : Notifs.fallbackIcon(mac.host.notif)
                            size: 22
                            color: mac.host.critical ? Theme.error : Theme.textSub
                        }
                    }
                    Art {
                        id: avatar
                        anchors.fill: parent
                        visible: mac.host.hasImage && !mac.host.wide && !mac.imageIsIcon
                        source: visible ? mac.host.imageSrc : ""
                        radius: Math.round(width * 0.24)
                    }
                    Rectangle {
                        visible: avatar.visible && mac.host.iconSrc.length > 0
                        anchors.right: parent.right
                        anchors.bottom: parent.bottom
                        anchors.margins: -3
                        width: 17
                        height: 17
                        radius: 5
                        color: Theme.s3
                        IconImage { anchors.centerIn: parent; implicitSize: 12; source: mac.host.iconSrc }
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.alignment: Qt.AlignTop
                    spacing: 1

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 8
                        Txt {
                            Layout.fillWidth: true
                            role: "label"
                            strong: true
                            text: mac.title
                            elide: Text.ElideRight
                            color: mac.host.critical ? Theme.error : Theme.text
                        }
                        Txt {
                            role: "caption"
                            text: Notifs.ago(mac.host.idx)
                            color: Theme.textFaint
                        }
                    }
                    // application en sous-titre quand le titre est autre chose
                    Txt {
                        Layout.fillWidth: true
                        visible: mac.host.summary.length > 0 && mac.host.appName.toLowerCase() !== mac.host.summary.toLowerCase()
                        role: "caption"
                        text: mac.host.appName
                        color: Theme.textFaint
                        elide: Text.ElideRight
                    }
                    Text {
                        Layout.fillWidth: true
                        visible: mac.host.bodyShown.length > 0
                        text: mac.host.bodyShown
                        textFormat: Text.StyledText
                        wrapMode: Text.WrapAtWordBoundaryOrAnywhere
                        maximumLineCount: mac.host.compact ? 3 : 5
                        elide: Text.ElideRight
                        color: Theme.textSub
                        linkColor: Theme.accent
                        font.family: Theme.uiFont
                        font.pixelSize: Tokens.fLabel
                        lineHeight: 1.12
                        onLinkActivated: link => Qt.openUrlExternally(link)
                    }
                }

                // vignette d'image (capture, image paysage) à droite — clic = ouvrir
                Art {
                    id: thumb
                    visible: mac.host.wide
                    Layout.alignment: Qt.AlignTop
                    Layout.preferredWidth: 64
                    Layout.preferredHeight: 44
                    source: visible ? mac.host.imageSrc : ""
                    radius: Tokens.rSm
                    Rectangle {
                        anchors.fill: parent
                        radius: parent.radius
                        color: "transparent"
                        border.width: 1
                        border.color: thumbTap.containsMouse ? Theme.accent : Theme.border
                    }
                    StateLayer {
                        id: thumbTap
                        anchors.fill: parent
                        radius: Tokens.rSm
                        visible: mac.host.fileSrc.length > 0
                        hoverAlpha: 0.08
                        onClicked: Notifs.openPath(mac.host.fileSrc)
                    }
                    Tip { target: thumbTap; text: "Ouvrir l'image"; active: thumbTap.containsMouse }
                }
            }

            // actions (boutons de la notif + fichier) : pilules de verre égales
            RowLayout {
                Layout.fillWidth: true
                Layout.leftMargin: 49
                visible: mac.showActions && (mac.host.actions.length > 0 || mac.hasFileBtns)
                spacing: 6

                Repeater {
                    model: mac.host.actions.slice(0, 4)
                    Rectangle {
                        id: act
                        required property var modelData
                        Layout.fillWidth: true
                        Layout.preferredHeight: 26
                        radius: 13
                        color: actTap.containsMouse ? Qt.alpha(Theme.text, 0.16) : Qt.alpha(Theme.text, 0.08)
                        Behavior on color { ColorAnimation { duration: Motion.dur(Motion.fast) } }
                        StateLayer { id: actTap; anchors.fill: parent; radius: 13; hoverAlpha: 0; onClicked: Notifs.invokeAction(mac.host.notif, act.modelData) }
                        Txt { anchors.centerIn: parent; width: parent.width - 12; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight
                              role: "caption"; strong: true; text: Notifs.actionLabel(act.modelData); color: Theme.text }
                    }
                }
                Repeater {
                    // fichier sans action « dossier » déjà fournie : ouvrir / dossier
                    model: mac.hasFileBtns && mac.host.actions.length === 0
                        ? [{ i: "open_in_new", t: "Ouvrir", dir: false }, { i: "folder_open", t: "Dossier", dir: true }] : []
                    Rectangle {
                        id: fb
                        required property var modelData
                        Layout.fillWidth: true
                        Layout.preferredHeight: 26
                        radius: 13
                        color: fbTap.containsMouse ? Qt.alpha(Theme.text, 0.16) : Qt.alpha(Theme.text, 0.08)
                        StateLayer { id: fbTap; anchors.fill: parent; radius: 13; hoverAlpha: 0
                                     onClicked: fb.modelData.dir ? Notifs.openDir(mac.host.fileSrc) : Notifs.openPath(mac.host.fileSrc) }
                        Row {
                            anchors.centerIn: parent
                            spacing: 5
                            Icon { anchors.verticalCenter: parent.verticalCenter; name: fb.modelData.i; size: 13; color: Theme.textSub }
                            Txt { anchors.verticalCenter: parent.verticalCenter; role: "caption"; strong: true; text: fb.modelData.t; color: Theme.text }
                        }
                    }
                }
            }
        }
    }

    // × façon macOS : pastille sur le coin haut-gauche, au survol
    Rectangle {
        x: -5
        y: -5
        z: 3
        width: 20
        height: 20
        radius: 10
        color: closeTap.containsMouse ? Theme.s4 : Theme.s3
        border.width: 1
        border.color: Theme.borderStrong
        opacity: mac.hot || closeTap.containsMouse ? 1 : 0
        visible: opacity > 0.01
        Behavior on opacity { NumberAnimation { duration: Motion.dur(Motion.fast) } }
        Icon { anchors.centerIn: parent; name: "close"; size: 12; weight: 600; color: Theme.text }
        StateLayer {
            id: closeTap
            anchors.fill: parent
            radius: 10
            hoverAlpha: 0
            onClicked: Notifs.dismiss(mac.host.notif)
        }
        Tip { target: closeTap; text: "Supprimer"; active: closeTap.containsMouse }
    }
}
