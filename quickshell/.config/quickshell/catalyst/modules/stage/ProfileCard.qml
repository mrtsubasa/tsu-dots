pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import QtQuick.Effects
import Quickshell
import qs.rice
import qs.kit

// Carte de profil façon fiche Contact macOS : bannière (image ou motif
// généré), avatar centré qui la chevauche avec sa pastille de disponibilité,
// nom, badges, statut, bio, stats du rice au choix, « En écoute », centres
// d'intérêt et réseaux. Tout le style se règle dans Studio → Profil.
// Aperçu dans le Studio, panneau au clic sur l'avatar du centre de contrôle.
Rectangle {
    id: root

    property bool interactive: true
    readonly property int bannerH: 132
    readonly property int avatarSize: 92
    readonly property color accent: Profile.accent
    readonly property bool neon: !Tokens.glassBlur
    readonly property string wm: Quickshell.env("HYPRLAND_INSTANCE_SIGNATURE") ? "Hyprland" : Identity.wmText
    readonly property string themeLabel: Themes.active.length ? (Themes.byId(Themes.active) ? Themes.byId(Themes.active).label : Themes.active) : (Theme.mode === "auto" ? "Material You" : "Palette " + Palettes.current)

    function stat(id) {
        if (id === "theme")
            return themeLabel;
        if (id === "wm")
            return wm;
        return Profile.statValue(id);
    }

    implicitWidth: 420
    implicitHeight: body.y + body.implicitHeight + 22
    radius: Tokens.rXl
    color: Theme.s1
    border.width: 1
    border.color: root.neon ? Qt.alpha(root.accent, 0.22) : Qt.alpha(Theme.text, 0.08)

    // coins arrondis aussi pour la bannière (clip ne suit pas le rayon)
    layer.enabled: true
    layer.effect: MultiEffect {
        maskEnabled: true
        maskSource: cardMask
        maskThresholdMin: 0.5
        maskSpreadAtMin: 1.0
    }
    Rectangle {
        id: cardMask
        anchors.fill: parent
        radius: root.radius
        visible: false
        layer.enabled: true
    }

    // reflet d'accent qui prolonge la bannière
    Rectangle {
        y: root.bannerH
        width: root.width
        height: 200
        gradient: Gradient {
            GradientStop { position: 0; color: Qt.alpha(root.accent, 0.08) }
            GradientStop { position: 1; color: "transparent" }
        }
    }

    // ================= bannière =================
    Item {
        id: bannerBox
        width: parent.width
        height: root.bannerH
        clip: true

        // ---- motifs générés (sans image) ----
        Item {
            anchors.fill: parent
            visible: !Profile.hasBanner || bannerImg.status !== Image.Ready

            // dégradé + points + diagonales
            Item {
                anchors.fill: parent
                visible: Profile.pattern === "gradient"
                Rectangle {
                    anchors.fill: parent
                    gradient: Gradient {
                        orientation: Gradient.Horizontal
                        GradientStop { position: 0.0; color: Theme.mix(Theme.background, root.accent, 0.85) }
                        GradientStop { position: 0.55; color: Theme.mix(Theme.background, Theme.signature, 0.55) }
                        GradientStop { position: 1.0; color: Theme.mix(Theme.background, Theme.electric, 0.75) }
                    }
                }
                Grid {
                    anchors.fill: parent
                    anchors.margins: 6
                    columns: Math.floor(width / 14)
                    rowSpacing: 10
                    columnSpacing: 10
                    opacity: 0.2
                    Repeater {
                        model: Math.floor((root.width - 12) / 14) * Math.floor((root.bannerH - 12) / 14)
                        Rectangle { width: 2; height: 2; radius: 1; color: "white" }
                    }
                }
                Repeater {
                    model: 7
                    Rectangle {
                        required property int index
                        x: root.width * 0.42 + index * 34
                        y: -40
                        width: 2 + (index % 3)
                        height: root.bannerH * 1.6
                        rotation: 28
                        color: "white"
                        opacity: 0.05 + (index % 2) * 0.04
                    }
                }
            }

            // aurore : grandes nappes floues qui dérivent
            Item {
                anchors.fill: parent
                visible: Profile.pattern === "aurora"
                Rectangle { anchors.fill: parent; color: Theme.mix(Theme.background, root.accent, 0.12) }
                Item {
                    id: blobs
                    anchors.fill: parent
                    layer.enabled: true
                    layer.effect: MultiEffect { blurEnabled: true; blur: 1.0; blurMax: 64 }
                    property real t: 0
                    NumberAnimation on t {
                        running: Profile.pattern === "aurora" && bannerBox.visible && !Motion.reduced
                        from: 0; to: Math.PI * 2; duration: 16000; loops: Animation.Infinite
                    }
                    Repeater {
                        model: [
                            { c: root.accent, x: 0.15, y: 0.2, s: 0.55 },
                            { c: Theme.signature, x: 0.55, y: 0.05, s: 0.5 },
                            { c: Theme.electric, x: 0.8, y: 0.45, s: 0.45 }
                        ]
                        Rectangle {
                            required property var modelData
                            required property int index
                            width: root.width * modelData.s
                            height: width * 0.6
                            radius: height / 2
                            color: Qt.alpha(modelData.c, 0.85)
                            x: root.width * modelData.x - width / 2 + Math.sin(blobs.t + index * 2) * 40
                            y: root.bannerH * modelData.y + Math.cos(blobs.t + index) * 14
                        }
                    }
                }
            }

            // maillage : grille fine + halo
            Item {
                anchors.fill: parent
                visible: Profile.pattern === "mesh"
                Rectangle {
                    anchors.fill: parent
                    gradient: Gradient {
                        GradientStop { position: 0; color: Theme.mix(Theme.background, root.accent, 0.35) }
                        GradientStop { position: 1; color: Theme.mix(Theme.background, Theme.electric, 0.15) }
                    }
                }
                Repeater {
                    model: Math.ceil(root.width / 22)
                    Rectangle { required property int index; x: index * 22; width: 1; height: root.bannerH; color: "white"; opacity: 0.08 }
                }
                Repeater {
                    model: Math.ceil(root.bannerH / 22)
                    Rectangle { required property int index; y: index * 22; height: 1; width: root.width; color: "white"; opacity: 0.08 }
                }
                Rectangle {
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: root.bannerH * 0.35
                    width: root.width * 0.7
                    height: root.bannerH
                    radius: height / 2
                    color: Qt.alpha(root.accent, 0.45)
                    layer.enabled: true
                    layer.effect: MultiEffect { blurEnabled: true; blur: 1.0; blurMax: 64 }
                }
            }

            // marque en filigrane (thèmes néon)
            Text {
                visible: root.neon
                anchors.right: parent.right
                anchors.rightMargin: -6
                anchors.bottom: parent.bottom
                anchors.bottomMargin: -14
                text: ShellCfg.brand.toUpperCase()
                font.family: Theme.displayFont
                font.pixelSize: 64
                font.weight: Font.Black
                font.letterSpacing: -2
                color: "white"
                opacity: 0.1
            }
        }

        // ---- image choisie ----
        Image {
            id: bannerImg
            source: Profile.hasBanner ? "file://" + Profile.banner : ""
            visible: status === Image.Ready
            asynchronous: true
            fillMode: Image.PreserveAspectFit
            width: parent.width
            height: implicitHeight > 0 && implicitWidth > 0 ? width * implicitHeight / implicitWidth : parent.height
            y: -Math.max(0, height - parent.height) * Profile.bannerY
            sourceSize.width: 900
            layer.enabled: Profile.bannerBlur > 0
            layer.effect: MultiEffect { blurEnabled: true; blur: Profile.bannerBlur; blurMax: 48 }
        }

        // lignes de balayage
        Column {
            visible: Profile.scanlines
            anchors.fill: parent
            spacing: 3
            opacity: 0.07
            Repeater {
                model: Math.ceil(root.bannerH / 4)
                Rectangle { width: bannerBox.width; height: 1; color: "black" }
            }
        }

        // fondu vers la carte
        Rectangle {
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            height: 60
            gradient: Gradient {
                GradientStop { position: 0; color: "transparent" }
                GradientStop { position: 1; color: Theme.mix(Theme.s1, root.accent, 0.08) }
            }
        }

        // disponibilité
        Rectangle {
            anchors.right: parent.right
            anchors.rightMargin: 12
            y: 12
            height: 24
            width: onRow.implicitWidth + 18
            radius: 12
            color: Qt.alpha(Theme.background, 0.45)
            border.width: 1
            border.color: Qt.alpha("white", 0.16)
            Row {
                id: onRow
                anchors.centerIn: parent
                spacing: 6
                Rectangle {
                    width: 8; height: 8; radius: 4
                    color: Profile.presenceColor
                    anchors.verticalCenter: parent.verticalCenter
                    SequentialAnimation on opacity {
                        running: Profile.presenceNow === "online" && !Motion.reduced
                        loops: Animation.Infinite
                        NumberAnimation { to: 0.35; duration: 900; easing.type: Easing.InOutSine }
                        NumberAnimation { to: 1; duration: 900; easing.type: Easing.InOutSine }
                    }
                }
                Txt { role: "caption"; text: Profile.presenceLabel; color: "white"; anchors.verticalCenter: parent.verticalCenter }
            }
        }
    }

    // ================= avatar =================
    Item {
        id: avatarBox
        x: (root.width - width) / 2
        y: root.bannerH - height / 2 - 6
        width: root.avatarSize + 10
        height: width

        // teinte animée de l'anneau arc-en-ciel
        property real hue: 0
        NumberAnimation on hue {
            running: Profile.ring === "rainbow" && !Motion.reduced
            from: 0; to: 1; duration: 6000; loops: Animation.Infinite
        }
        readonly property var ringColors: Profile.ring === "rainbow"
            ? [Qt.hsva(hue, 0.75, 1, 1), Qt.hsva((hue + 0.33) % 1, 0.75, 1, 1), Qt.hsva((hue + 0.66) % 1, 0.75, 1, 1)]
            : (Profile.ring === "accent" ? [root.accent, root.accent] : [root.accent, Theme.electric])

        // lueur
        Item {
            visible: Profile.ring !== "none"
            anchors.fill: parent
            anchors.margins: -6
            layer.enabled: true
            layer.effect: MultiEffect { blurEnabled: true; blur: 1.0; blurMax: 32 }
            ShapeFill { anchors.fill: parent; anchors.margins: 6; color: Qt.alpha(avatarBox.ringColors[0], 0.35) }
        }
        ShapeFill {
            visible: Profile.ring !== "none"
            anchors.fill: parent
            gradient: avatarBox.ringColors
        }
        ShapeFill {
            anchors.fill: parent
            anchors.margins: Profile.ring === "none" ? 0 : 3
            color: Theme.s1
        }
        Avatar {
            anchors.centerIn: parent
            width: root.avatarSize
            height: width
        }
        // pastille de disponibilité
        Rectangle {
            x: parent.width - width - 4
            y: parent.height - height - 4
            width: 20
            height: 20
            radius: 10
            color: Profile.presenceColor
            border.width: 3
            border.color: Theme.s1
            Rectangle {
                visible: Profile.presenceNow === "dnd"
                anchors.centerIn: parent
                width: 8; height: 2; radius: 1
                color: Theme.s1
            }
        }
    }

    // ================= contenu =================
    ColumnLayout {
        id: body
        x: 22
        y: avatarBox.y + avatarBox.height + 8
        width: root.width - 44
        spacing: 12

        // nom + pronoms, puis @login · hôte
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 3
            Row {
                Layout.alignment: Qt.AlignHCenter
                spacing: 8
                Txt {
                    anchors.verticalCenter: parent.verticalCenter
                    width: Math.min(implicitWidth, body.width - (pronChip.visible ? pronChip.width + 8 : 0))
                    role: "hero"
                    font.pixelSize: Tokens.fTitle + 7
                    font.weight: Font.Bold
                    text: Identity.userName
                    elide: Text.ElideRight
                }
                Rectangle {
                    id: pronChip
                    visible: Profile.pronouns.length > 0
                    anchors.verticalCenter: parent.verticalCenter
                    height: 20
                    width: pronTxt.implicitWidth + 14
                    radius: 10
                    color: Qt.alpha(root.accent, 0.16)
                    border.width: 1
                    border.color: Qt.alpha(root.accent, 0.45)
                    Txt { id: pronTxt; anchors.centerIn: parent; role: "caption"; text: Profile.pronouns; color: root.accent }
                }
            }
            Txt {
                Layout.fillWidth: true
                horizontalAlignment: Text.AlignHCenter
                role: "mono"
                font.pixelSize: 11
                text: "@" + Identity.userLogin + "  ·  " + Identity.hostName
                color: Theme.textFaint
                elide: Text.ElideRight
            }
        }

        // badges
        ProfileFlow {
            visible: Profile.badges.length > 0
            Repeater {
                model: Profile.badges.map(id => Profile.badge(id)).filter(b => b !== null)
                Rectangle {
                    id: bdg
                    required property var modelData
                    height: 24
                    width: bdgRow.implicitWidth + 16
                    radius: 12
                    color: Qt.alpha(root.accent, 0.12)
                    border.width: 1
                    border.color: Qt.alpha(root.accent, 0.3)
                    Row {
                        id: bdgRow
                        anchors.centerIn: parent
                        spacing: 4
                        Icon { anchors.verticalCenter: parent.verticalCenter; name: bdg.modelData.icon; size: 13; fill: 1; color: root.accent }
                        Txt { anchors.verticalCenter: parent.verticalCenter; role: "caption"; font.weight: Font.DemiBold; text: bdg.modelData.label; color: Theme.text }
                    }
                }
            }
        }

        // statut (bulle) + bio
        Rectangle {
            visible: Identity.userStatus.length > 0 || Profile.emoji.length > 0
            Layout.alignment: Qt.AlignHCenter
            Layout.maximumWidth: body.width
            implicitWidth: statusRow.implicitWidth + 24
            implicitHeight: statusRow.implicitHeight + 12
            radius: implicitHeight / 2
            color: Qt.alpha(Theme.text, 0.06)
            border.width: root.neon ? 1 : 0
            border.color: Qt.alpha(root.accent, 0.3)
            RowLayout {
                id: statusRow
                anchors.centerIn: parent
                width: Math.min(implicitWidth, body.width - 24)
                spacing: 6
                Text {
                    visible: Profile.emoji.length > 0
                    text: Profile.emoji
                    font.pixelSize: 15
                }
                Txt {
                    Layout.fillWidth: true
                    visible: text.length > 0
                    role: "body"
                    font.italic: root.neon
                    text: Identity.userStatus
                    color: Theme.text
                    elide: Text.ElideRight
                }
            }
        }
        Txt {
            Layout.fillWidth: true
            visible: Profile.bio.length > 0
            horizontalAlignment: Text.AlignHCenter
            role: "body"
            text: Profile.bio
            color: Theme.textSub
            wrapMode: Text.Wrap
            maximumLineCount: 5
            elide: Text.ElideRight
            lineHeight: 1.15
        }

        // localisation · site
        ProfileFlow {
            visible: Profile.location.length > 0 || Profile.website.length > 0
            spacing: 16
            Row {
                visible: Profile.location.length > 0
                spacing: 6
                Text { text: Profile.locationGlyph; font.family: Theme.font; font.pixelSize: 14; color: Theme.textFaint; anchors.verticalCenter: parent.verticalCenter }
                Txt { role: "caption"; text: Profile.location; color: Theme.textSub; anchors.verticalCenter: parent.verticalCenter }
            }
            Row {
                visible: Profile.website.length > 0
                spacing: 6
                Text { text: Profile.webGlyph; font.family: Theme.font; font.pixelSize: 14; color: root.accent; anchors.verticalCenter: parent.verticalCenter }
                Txt {
                    role: "caption"
                    text: Profile.websiteLabel()
                    color: root.accent
                    font.underline: webArea.containsMouse
                    anchors.verticalCenter: parent.verticalCenter
                    MouseArea {
                        id: webArea
                        anchors.fill: parent
                        enabled: root.interactive
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: Profile.openWebsite()
                    }
                }
            }
        }

        // stats du rice (choisies dans le Studio)
        Rectangle {
            Layout.fillWidth: true
            visible: Profile.stats.length > 0
            implicitHeight: 54
            radius: Tokens.rLg
            color: Qt.alpha(Theme.text, 0.05)
            border.width: 1
            border.color: root.neon ? Theme.border : Qt.alpha(Theme.text, 0.06)
            RowLayout {
                anchors.fill: parent
                anchors.margins: 4
                spacing: 0
                Repeater {
                    model: Profile.stats.slice(0, 4)
                    Item {
                        id: stat
                        required property string modelData
                        required property int index
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        Layout.preferredWidth: 1
                        Rectangle {
                            visible: stat.index > 0
                            width: 1
                            height: parent.height * 0.55
                            anchors.verticalCenter: parent.verticalCenter
                            color: Theme.divider
                        }
                        Column {
                            anchors.centerIn: parent
                            width: parent.width - 12
                            spacing: 2
                            Txt {
                                width: parent.width
                                horizontalAlignment: Text.AlignHCenter
                                role: "overline"
                                text: (Profile.statList.find(s => s.id === stat.modelData) || { label: stat.modelData }).label
                                color: Theme.textFaint
                            }
                            Txt { width: parent.width; horizontalAlignment: Text.AlignHCenter; role: "label"; text: root.stat(stat.modelData); elide: Text.ElideRight; color: Theme.text }
                        }
                    }
                }
            }
        }

        // en écoute
        Rectangle {
            Layout.fillWidth: true
            visible: Profile.nowPlaying && Players.has && Players.title.length > 0
            implicitHeight: 60
            radius: Tokens.rLg
            color: Qt.alpha(root.accent, 0.08)
            border.width: 1
            border.color: Qt.alpha(root.accent, 0.2)
            RowLayout {
                anchors.fill: parent
                anchors.margins: 10
                spacing: 10
                Art {
                    Layout.preferredWidth: 40
                    Layout.preferredHeight: 40
                    radius: Tokens.rSm
                    source: Players.art
                }
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 1
                    Txt { role: "overline"; color: root.accent; text: Players.playing ? "En écoute" : "En pause" }
                    Txt { Layout.fillWidth: true; role: "label"; strong: true; elide: Text.ElideRight; text: Players.title }
                    Txt { Layout.fillWidth: true; role: "caption"; color: Theme.textSub; elide: Text.ElideRight; text: Players.artist || Players.identity }
                }
                // petit égaliseur
                Row {
                    Layout.alignment: Qt.AlignVCenter
                    spacing: 3
                    Repeater {
                        model: 4
                        Rectangle {
                            id: eqBar
                            required property int index
                            anchors.bottom: parent.bottom
                            width: 3
                            radius: 1.5
                            color: root.accent
                            height: 6
                            SequentialAnimation on height {
                                running: Players.playing && root.visible && !Motion.reduced
                                loops: Animation.Infinite
                                NumberAnimation { to: 18 - eqBar.index * 3; duration: 260 + eqBar.index * 70; easing.type: Easing.InOutSine }
                                NumberAnimation { to: 5; duration: 300 + eqBar.index * 50; easing.type: Easing.InOutSine }
                            }
                        }
                    }
                }
            }
        }

        // centres d'intérêt
        ColumnLayout {
            Layout.fillWidth: true
            visible: Profile.tags.length > 0
            spacing: 6
            Txt { Layout.fillWidth: true; horizontalAlignment: Text.AlignHCenter; role: "overline"; color: root.neon ? root.accent : Theme.textFaint; text: (root.neon ? "// " : "") + "intérêts" }
            ProfileFlow {
                Repeater {
                    model: Profile.tags
                    Rectangle {
                        required property string modelData
                        height: 26
                        width: tagTxt.implicitWidth + 22
                        radius: 13
                        color: Qt.alpha(root.accent, 0.10)
                        border.width: 1
                        border.color: Qt.alpha(root.accent, 0.28)
                        Txt { id: tagTxt; anchors.centerIn: parent; role: "label"; text: "# " + parent.modelData; color: Theme.text }
                    }
                }
            }
        }

        // réseaux : boutons ronds
        ColumnLayout {
            Layout.fillWidth: true
            visible: Profile.activeLinks.length > 0
            spacing: 6
            Txt { Layout.fillWidth: true; horizontalAlignment: Text.AlignHCenter; role: "overline"; color: root.neon ? root.accent : Theme.textFaint; text: (root.neon ? "// " : "") + "liens" }
            ProfileFlow {
                spacing: 8
                Repeater {
                    model: Profile.activeLinks
                    Rectangle {
                        id: chip
                        required property var modelData
                        width: 40
                        height: 40
                        radius: root.neon ? Tokens.rMd : 20
                        color: chipArea.containsMouse ? Qt.alpha(root.accent, 0.18) : Qt.alpha(Theme.text, 0.06)
                        border.width: 1
                        border.color: chipArea.containsMouse ? Qt.alpha(root.accent, 0.6) : Qt.alpha(Theme.text, 0.08)
                        scale: chipArea.pressed ? 0.94 : (chipArea.containsMouse ? 1.06 : 1)
                        Behavior on color { ColorAnimation { duration: Motion.dur(Motion.fast) } }
                        Behavior on scale { NumberAnimation { duration: Motion.dur(Motion.fast); easing.type: Easing.OutCubic } }
                        Text {
                            anchors.centerIn: parent
                            text: chip.modelData.glyph
                            font.family: Theme.font
                            font.pixelSize: 18
                            color: chipArea.containsMouse ? root.accent : Theme.text
                        }
                        MouseArea {
                            id: chipArea
                            anchors.fill: parent
                            enabled: root.interactive
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: Profile.openNet(chip.modelData)
                        }
                        Tip {
                            target: chip
                            text: chip.modelData.label + " · " + Profile.link(chip.modelData.id) + (chip.modelData.url.length ? "" : " (clic pour copier)")
                            active: chipArea.containsMouse
                        }
                    }
                }
            }
        }
    }
}
