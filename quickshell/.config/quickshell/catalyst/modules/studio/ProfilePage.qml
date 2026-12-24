pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.rice
import qs.kit
import "../stage"
import "../../kit/shapes.js" as Shapes

// Profil : identité (avatar, nom, pronoms, statut), bannière, bio, liens et
// centres d'intérêt, avec la carte en aperçu. Les infos étendues sont gardées
// hors du dépôt (~/.config/catalyst/profile.json).
ColumnLayout {
    id: root
    spacing: 16

    // pastille d'option (stats, badges, disponibilité)
    component OptChip: Rectangle {
        id: oc
        property string label: ""
        property string icon: ""
        property bool on: false
        property color dot: "transparent"
        signal clicked()
        implicitWidth: ocRow.implicitWidth + 24
        implicitHeight: 32
        radius: 16
        color: on ? Qt.alpha(Profile.accent, 0.18) : Qt.alpha(Theme.text, 0.06)
        border.width: 1
        border.color: on ? Qt.alpha(Profile.accent, 0.6) : "transparent"
        Behavior on color { ColorAnimation { duration: Motion.dur(Motion.fast) } }
        Row {
            id: ocRow
            anchors.centerIn: parent
            spacing: 6
            Rectangle {
                visible: oc.dot.a > 0
                anchors.verticalCenter: parent.verticalCenter
                width: 9; height: 9; radius: 4.5
                color: oc.dot
            }
            Icon {
                visible: oc.icon.length > 0
                anchors.verticalCenter: parent.verticalCenter
                name: oc.icon
                size: 15
                fill: oc.on ? 1 : 0
                color: oc.on ? Profile.accent : Theme.textSub
            }
            Txt { anchors.verticalCenter: parent.verticalCenter; role: "label"; font.pixelSize: 12; text: oc.label; color: oc.on ? Theme.text : Theme.textSub }
        }
        StateLayer { anchors.fill: parent; radius: oc.radius; onClicked: oc.clicked() }
    }
    component ChipFlow: Flow {
        Layout.fillWidth: true
        Layout.leftMargin: 16
        Layout.rightMargin: 16
        Layout.bottomMargin: 12
        spacing: 6
    }

    // ---- aperçu ----
    Item {
        Layout.fillWidth: true
        implicitHeight: card.implicitHeight
        ProfileCard {
            id: card
            anchors.horizontalCenter: parent.horizontalCenter
            width: Math.min(parent.width, 440)
        }
    }
    RowLayout {
        Layout.alignment: Qt.AlignHCenter
        spacing: 10
        Txt {
            role: "caption"
            color: Theme.textFaint
            text: "Elle s'ouvre en cliquant sur ton avatar dans le centre de contrôle."
        }
        Button {
            variant: "secondary"
            icon: "ios_share"
            text: "Exporter en PNG"
            onClicked: Profile.exportCard(card)
        }
    }

    // ================= identité =================
    SectionHeader { Layout.fillWidth: true; text: "Identité" }

    Group {
        Layout.fillWidth: true

        SettingRow {
            Layout.fillWidth: true
            icon: "account_circle"
            title: "Avatar"
            subtitle: "Centre de contrôle, verrouillage, carte de profil"
            Button { variant: "secondary"; icon: "add_photo_alternate"; text: "Choisir…"; onClicked: Identity.pickAvatar() }
            IconButton { icon: "hide_image"; size: 32; iconSize: 17; tooltip: "Retirer l'avatar"; onClicked: Identity.studio("avatar:none") }
        }
        SettingRow {
            Layout.fillWidth: true
            icon: "interests"
            title: "Forme de l'avatar"
            subtitle: (Shapes.list.find(s => s.id === Identity.avatarShape) || Shapes.list[0]).label + " — partout : centre de contrôle, tableau de bord, menu d'alimentation, carte"
        }
        Flow {
            Layout.fillWidth: true
            Layout.leftMargin: 16
            Layout.rightMargin: 16
            Layout.bottomMargin: 12
            spacing: 8
            Repeater {
                model: Shapes.list
                Item {
                    id: shp
                    required property var modelData
                    readonly property bool on: Identity.avatarShape === modelData.id
                    width: 74
                    height: 82
                    Rectangle {
                        anchors.fill: parent
                        radius: Tokens.rMd
                        color: shp.on ? Qt.alpha(Theme.accent, 0.12) : "transparent"
                        border.width: 1
                        border.color: shp.on ? Qt.alpha(Theme.accent, 0.4) : "transparent"
                        Behavior on color { ColorAnimation { duration: Motion.dur(Motion.fast) } }
                    }
                    StateLayer {
                        id: shpTap
                        anchors.fill: parent
                        radius: Tokens.rMd
                        hoverAlpha: shp.on ? 0 : 0.05
                        onClicked: Identity.studio("shape:" + shp.modelData.id)
                    }
                    ShapeFill {
                        x: (parent.width - 50) / 2
                        y: 8
                        width: 50
                        height: 50
                        shape: shp.modelData.id
                        stroke: 2
                        strokeColor: Theme.accent
                        visible: shp.on
                    }
                    Avatar {
                        x: (parent.width - 42) / 2
                        y: 12
                        width: 42
                        height: 42
                        shape: shp.modelData.id
                        scale: shpTap.containsMouse && !shp.on ? 1.06 : 1
                        Behavior on scale { NumberAnimation { duration: Motion.dur(Motion.fast); easing.type: Easing.OutCubic } }
                    }
                    Txt {
                        anchors.horizontalCenter: parent.horizontalCenter
                        anchors.bottom: parent.bottom
                        anchors.bottomMargin: 6
                        role: "caption"
                        text: shp.modelData.label
                        color: shp.on ? Theme.accent : Theme.textSub
                    }
                }
            }
        }
        SettingRow {
            Layout.fillWidth: true
            icon: "badge"
            title: "Nom affiché"
            Field {
                width: 220
                placeholder: Identity.userName
                onAccepted: t => { if (t.trim().length) Identity.studio("name:" + t.trim()); text = ""; }
            }
        }
        SettingRow {
            Layout.fillWidth: true
            icon: "record_voice_over"
            title: "Pronoms"
            subtitle: "Affichés en pastille sur la carte (ex. il/lui, elle, iel)"
            Field {
                width: 160
                placeholder: Profile.pronouns.length ? Profile.pronouns : "aucun"
                onAccepted: t => { Profile.set("pronouns", t.trim().slice(0, 24)); text = ""; }
            }
            IconButton {
                icon: "close"; size: 30; iconSize: 16
                tooltip: "Effacer"
                disabled: Profile.pronouns.length === 0
                onClicked: Profile.set("pronouns", "")
            }
        }
        SettingRow {
            Layout.fillWidth: true
            icon: "chat_bubble"
            title: "Statut"
            subtitle: "Une ligne sous ton nom"
            Field {
                width: 220
                placeholder: Identity.userStatus || "ex. Développeur"
                onAccepted: t => { Identity.studio("status:" + t.trim()); text = ""; }
            }
        }
        SettingRow {
            Layout.fillWidth: true
            icon: "mood"
            title: "Humeur"
            subtitle: Profile.emoji.length ? "Affichée devant ton statut" : "Un émoji devant ton statut"
            Field {
                width: 90
                placeholder: Profile.emoji.length ? Profile.emoji : "émoji"
                onAccepted: t => { Profile.set("emoji", t.trim().slice(0, 8)); text = ""; }
            }
            IconButton {
                icon: "close"; size: 30; iconSize: 16
                tooltip: "Retirer"
                disabled: Profile.emoji.length === 0
                onClicked: Profile.set("emoji", "")
            }
        }
        ChipFlow {
            Repeater {
                model: ["💻", "🎮", "🎧", "☕", "🔥", "✨", "😴", "🚀", "🌙", "🍜", "🛠️", "📚"]
                OptChip {
                    required property string modelData
                    label: modelData
                    on: Profile.emoji === modelData
                    onClicked: Profile.set("emoji", on ? "" : modelData)
                }
            }
        }
        SettingRow {
            Layout.fillWidth: true
            icon: "radio_button_checked"
            title: "Disponibilité"
            subtitle: "Pastille sur ton avatar : carte et centre de contrôle"
        }
        ChipFlow {
            Repeater {
                model: Profile.presences
                OptChip {
                    required property var modelData
                    label: modelData.label
                    dot: modelData.id === "auto" ? Theme.textFaint
                        : ({ online: Theme.success, busy: Theme.error, away: Theme.warning, dnd: Theme.error })[modelData.id]
                    on: Profile.presence === modelData.id
                    onClicked: Profile.set("presence", modelData.id)
                }
            }
        }
    }

    // ================= apparence de la carte =================
    SectionHeader { Layout.fillWidth: true; text: "Apparence de la carte" }

    Group {
        Layout.fillWidth: true

        SettingRow {
            Layout.fillWidth: true
            icon: "palette"
            title: "Couleur du profil"
            subtitle: Profile.color.length ? Profile.color : "Celle du thème actif"
        }
        Flow {
            Layout.fillWidth: true
            Layout.leftMargin: 16
            Layout.rightMargin: 16
            Layout.bottomMargin: 12
            spacing: 6
            Repeater {
                model: Profile.colorList
                Item {
                    id: sw
                    required property string modelData
                    width: 34
                    height: 34
                    Swatch {
                        anchors.fill: parent
                        size: 34
                        color: sw.modelData.length ? sw.modelData : Theme.accent
                        selected: Profile.color === sw.modelData
                        onClicked: Profile.set("color", sw.modelData)
                    }
                    Icon {
                        visible: sw.modelData.length === 0
                        anchors.centerIn: parent
                        name: "format_color_reset"
                        size: 14
                        color: Theme.onAccent
                    }
                }
            }
        }
        SettingRow {
            Layout.fillWidth: true
            icon: "trip_origin"
            title: "Anneau de l'avatar"
            Segmented {
                compact: true
                model: Profile.rings
                current: Profile.ring
                onSelected: id => Profile.set("ring", id)
            }
        }
        SettingRow {
            Layout.fillWidth: true
            icon: "texture"
            title: "Motif de bannière"
            subtitle: Profile.hasBanner ? "Utilisé si l'image est retirée" : "Bannière générée aux couleurs du profil"
            Segmented {
                compact: true
                model: Profile.patterns
                current: Profile.pattern
                onSelected: id => Profile.set("pattern", id)
            }
        }
        SettingRow {
            Layout.fillWidth: true
            icon: "density_medium"
            title: "Lignes de balayage"
            subtitle: "Effet écran sur la bannière"
            Toggle {
                checked: Profile.scanlines
                onToggled: v => Profile.set("scanlines", v)
            }
        }
        SettingRow {
            Layout.fillWidth: true
            visible: Profile.hasBanner
            icon: "blur_on"
            title: "Flou de l'image"
            Slider {
                width: 220
                implicitHeight: 30
                icon: "blur_on"
                value: Profile.bannerBlur
                valueText: Profile.bannerBlur > 0 ? Math.round(Profile.bannerBlur * 100) + "%" : "aucun"
                step: 0.05
                wheelAdjusts: false
                onMoved: v => Profile.set("bannerBlur", Math.round(v * 20) / 20)
            }
        }
    }

    // ================= contenu de la carte =================
    SectionHeader { Layout.fillWidth: true; text: "Contenu de la carte" }

    Group {
        Layout.fillWidth: true

        SettingRow {
            Layout.fillWidth: true
            icon: "military_tech"
            title: "Badges"
            subtitle: Profile.badges.length + " / 5 — à côté de ton nom"
        }
        ChipFlow {
            Repeater {
                model: Profile.badgeList
                OptChip {
                    required property var modelData
                    label: modelData.label
                    icon: modelData.icon
                    on: Profile.badges.indexOf(modelData.id) >= 0
                    onClicked: Profile.toggleIn("badges", modelData.id, 5)
                }
            }
        }
        SettingRow {
            Layout.fillWidth: true
            icon: "insights"
            title: "Stats du rice"
            subtitle: Profile.stats.length + " / 4 — dans l'ordre où tu les choisis"
        }
        ChipFlow {
            Repeater {
                model: Profile.statList
                OptChip {
                    required property var modelData
                    readonly property int pos: Profile.stats.indexOf(modelData.id)
                    label: (pos >= 0 ? (pos + 1) + ". " : "") + modelData.label
                    on: pos >= 0
                    onClicked: Profile.toggleIn("stats", modelData.id, 4)
                }
            }
        }
        SettingRow {
            Layout.fillWidth: true
            icon: "music_note"
            title: "En écoute"
            subtitle: "La musique en cours apparaît sur ta carte"
            Toggle {
                checked: Profile.nowPlaying
                onToggled: v => Profile.set("nowPlaying", v)
            }
        }
    }

    // ================= bannière =================
    SectionHeader { Layout.fillWidth: true; text: "Bannière" }

    Group {
        Layout.fillWidth: true

        SettingRow {
            Layout.fillWidth: true
            icon: "panorama"
            title: "Image"
            subtitle: Profile.hasBanner ? "Copiée dans ~/.config/catalyst" : "Sans image : dégradé aux couleurs du thème"
            Button { variant: "secondary"; icon: "add_photo_alternate"; text: "Choisir…"; onClicked: Profile.pickBanner() }
            Button { variant: "secondary"; icon: "wallpaper"; text: "Fond d'écran actuel"; onClicked: Profile.useWallpaper() }
            IconButton {
                icon: "hide_image"; size: 32; iconSize: 17
                tooltip: "Retirer la bannière"
                disabled: !Profile.hasBanner
                onClicked: Profile.clearBanner()
            }
        }
        SettingRow {
            Layout.fillWidth: true
            visible: Profile.hasBanner
            icon: "vertical_align_center"
            title: "Cadrage"
            subtitle: "Partie de l'image visible dans la bannière"
            Slider {
                width: 220
                implicitHeight: 30
                icon: "vertical_align_center"
                value: Profile.bannerY
                valueText: Profile.bannerY < 0.2 ? "haut" : (Profile.bannerY > 0.8 ? "bas" : "centre")
                step: 0.05
                wheelAdjusts: false
                onMoved: v => Profile.set("bannerY", Math.round(v * 20) / 20)
            }
        }
    }

    // ================= à propos =================
    SectionHeader { Layout.fillWidth: true; text: "À propos" }

    Group {
        Layout.fillWidth: true

        SettingRow {
            Layout.fillWidth: true
            icon: "notes"
            title: "Bio"
            subtitle: Profile.bio.length ? Profile.bio : "Quelques mots sur toi (200 caractères max)"
            Field {
                width: 260
                placeholder: Profile.bio.length ? "remplacer la bio…" : "ta bio…"
                onAccepted: t => { Profile.set("bio", t.trim().slice(0, 200)); text = ""; }
            }
            IconButton {
                icon: "close"; size: 30; iconSize: 16
                tooltip: "Effacer"
                disabled: Profile.bio.length === 0
                onClicked: Profile.set("bio", "")
            }
        }
        SettingRow {
            Layout.fillWidth: true
            icon: "location_on"
            title: "Localisation"
            subtitle: "Facultatif — reste sur ta machine, mais visible sur ta carte (captures d'écran !)"
            Field {
                width: 200
                placeholder: Profile.location.length ? Profile.location : "ex. France"
                onAccepted: t => { Profile.set("location", t.trim().slice(0, 40)); text = ""; }
            }
            IconButton {
                icon: "close"; size: 30; iconSize: 16
                tooltip: "Effacer"
                disabled: Profile.location.length === 0
                onClicked: Profile.set("location", "")
            }
        }
        SettingRow {
            Layout.fillWidth: true
            icon: "language"
            title: "Site web"
            Field {
                width: 240
                placeholder: Profile.website.length ? Profile.websiteLabel() : "ex. monsite.dev"
                onAccepted: t => { Profile.set("website", t.trim().slice(0, 120)); text = ""; }
            }
            IconButton {
                icon: "close"; size: 30; iconSize: 16
                tooltip: "Effacer"
                disabled: Profile.website.length === 0
                onClicked: Profile.set("website", "")
            }
        }
        SettingRow {
            Layout.fillWidth: true
            icon: "sell"
            title: "Centres d'intérêt"
            subtitle: Profile.tags.length + " / 10 — Entrée pour ajouter"
            Field {
                width: 200
                placeholder: "ex. Linux, anime, cyber…"
                onAccepted: t => { Profile.addTag(t); text = ""; }
            }
        }
        Flow {
            Layout.fillWidth: true
            Layout.leftMargin: 16
            Layout.rightMargin: 16
            Layout.bottomMargin: 12
            visible: Profile.tags.length > 0
            spacing: 6
            Repeater {
                model: Profile.tags
                Button {
                    required property string modelData
                    variant: "secondary"
                    icon: "close"
                    text: modelData
                    onClicked: Profile.removeTag(modelData)
                }
            }
        }
    }

    // ================= réseaux =================
    SectionHeader { Layout.fillWidth: true; text: "Réseaux" }

    Group {
        Layout.fillWidth: true

        Repeater {
            model: Profile.networks

            SettingRow {
                id: netRow
                required property var modelData
                Layout.fillWidth: true
                title: modelData.label
                subtitle: Profile.link(modelData.id).length ? (Profile.urlFor(modelData) || "copié dans le presse-papiers au clic") : modelData.hint
                Text {
                    anchors.verticalCenter: parent ? parent.verticalCenter : undefined
                    text: netRow.modelData.glyph
                    font.family: Theme.font
                    font.pixelSize: 18
                    color: Profile.link(netRow.modelData.id).length ? Theme.accent : Theme.textFaint
                }
                Field {
                    width: 200
                    placeholder: Profile.link(netRow.modelData.id).length ? Profile.link(netRow.modelData.id) : "—"
                    onAccepted: t => { Profile.setLink(netRow.modelData.id, t); text = ""; }
                }
                IconButton {
                    icon: "close"; size: 30; iconSize: 16
                    tooltip: "Retirer"
                    disabled: Profile.link(netRow.modelData.id).length === 0
                    onClicked: Profile.setLink(netRow.modelData.id, "")
                }
            }
        }
    }
}
