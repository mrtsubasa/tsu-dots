pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.rice
import qs.kit
import "../../components"

// Onglet Applis : les effets du micro, appliqués au son du PC (VoxMix Desktop et Musique)
// avant la sono. Préréglages en pads, puis chaque effet dans sa carte.
ColumnLayout {
    id: apps
    required property var panel
    property bool labOpen: false
    spacing: 14

    // Tranche réglée : celle choisie en haut, sinon la première (VoxMix Desktop).
    readonly property var strips: Sono.appStrips
    readonly property var strip: {
        for (let i = 0; i < strips.length; i++)
            if (strips[i].slot === Sono.appSlot)
                return strips[i];
        return strips.length ? strips[0] : null;
    }
    readonly property var st: strip || panel.st.apps || ({})
    function key(field) {
        return strip ? "apps." + strip.slot + "." + field : "apps." + field;
    }
    function cmd(obj) {
        if (strip)
            obj.strip = strip.slot;
        Sono.send(obj);
    }
    function stripLabel(s) {
        return s.name.replace(/^VoxMix\s+/, "");
    }
    function stripOf(sink) {
        for (let i = 0; i < strips.length; i++)
            if (strips[i].node === sink)
                return strips[i];
        return null;
    }
    readonly property var fx: st.fx || ({})
    readonly property var eq: st.eq || ({})
    readonly property var comp: st.comp || ({})
    readonly property var creative: st.creative || ({})
    readonly property var voice: st.voice || ({})
    readonly property var lab: st.lab || ({})
    readonly property bool ready: Sono.running && panel.st.apps !== undefined
    readonly property var hints: ({
            "Neutre": "aucun effet", "Cinéma": "dialogues et impact", "Nuit": "volume stable, bas",
            "Basses": "le bas en avant", "Clair": "net et détaillé", "Concert": "salle et densité",
            "Lo-fi": "bande usée, chaud", "Vieille radio": "poste des années 40", "Nightcore": "plus aigu",
            "Slowed": "plus grave, réverb", "Rêve": "flou et large", "Téléphone": "combiné"
        })
    function pct(v) {
        return Math.round(v * 100) + " %";
    }

    Txt {
        Layout.fillWidth: true
        visible: Sono.running && panel.st.apps === undefined
        role: "caption"
        color: Theme.warning
        wrapMode: Text.WordWrap
        text: "VoxMix tourne sur une ancienne version : éteins puis rallume la sono pour avoir les effets des applis."
    }

    // Les effets n'agissent que sur le son qui passe par la sono.
    Banner {
        Layout.fillWidth: true
        visible: Sono.on && !Sono.systemWide
        tone: Theme.warning
        icon: "info"
        text: "Le son du PC ne passe pas dans la sono : active « Tout le son du PC » pour entendre ces effets."
    }

    // ---------------- tranches ----------------
    RowLayout {
        Layout.fillWidth: true
        visible: apps.strips.length > 1
        spacing: 10
        Repeater {
            model: apps.strips
            Item {
                id: stripCard
                required property var modelData
                readonly property bool current: apps.strip && apps.strip.slot === modelData.slot
                readonly property var playing: Sono.appStreams.filter(a => a.sink === modelData.node)
                Layout.fillWidth: true
                Layout.preferredWidth: 1
                implicitHeight: 72
                activeFocusOnTab: true
                Accessible.role: Accessible.Button
                Accessible.name: apps.stripLabel(modelData)
                Keys.onPressed: event => {
                    if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space) {
                        Sono.appSlot = stripCard.modelData.slot;
                        event.accepted = true;
                    }
                }
                Rectangle {
                    anchors.fill: parent
                    radius: Tokens.rLg
                    color: stripCard.current ? Qt.tint(Qt.alpha(Theme.s2, 0.96), Qt.alpha(Theme.accent, 0.16)) : Qt.alpha(Theme.s2, 0.96)
                    border.width: 1
                    border.color: stripCard.activeFocus ? Theme.focusRing : (stripCard.current ? Theme.accent : Theme.border)
                    Behavior on color { ColorAnimation { duration: Motion.dur(Motion.base) } }
                    StateLayer {
                        anchors.fill: parent
                        radius: parent.radius
                        onClicked: Sono.appSlot = stripCard.modelData.slot
                    }
                }
                RowLayout {
                    anchors.fill: parent
                    anchors.margins: 14
                    spacing: 12
                    Rectangle {
                        Layout.preferredWidth: 38
                        Layout.preferredHeight: 38
                        radius: stripCard.current ? Tokens.rMd : 19
                        color: stripCard.current ? Theme.accent : Theme.s4
                        Icon {
                            anchors.centerIn: parent
                            name: /musique|music/i.test(stripCard.modelData.name) ? "music_note" : "desktop_windows"
                            size: 19
                            fill: stripCard.current ? 1 : 0
                            color: stripCard.current ? Theme.onAccent : Theme.textSub
                        }
                    }
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 1
                        Txt { Layout.fillWidth: true; role: "label"; font.weight: Font.DemiBold; elide: Text.ElideRight; text: apps.stripLabel(stripCard.modelData) }
                        Txt {
                            Layout.fillWidth: true
                            role: "caption"
                            color: Theme.textSub
                            elide: Text.ElideRight
                            text: (stripCard.modelData.preset ? stripCard.modelData.preset : (stripCard.modelData.active ? "réglage perso" : "sans effet")) + " · "
                                + (stripCard.playing.length ? stripCard.playing.map(a => a.app).join(", ") : "aucune appli")
                        }
                    }
                }
            }
        }
    }

    // Qui joue où : chaque appli et sa sortie, tranche de la sono (effets) ou haut-parleur direct.
    SonoSection {
        title: "Qui joue où"
        hint: Sono.appStreams.length ? "Tranche = passe par la sono et ses effets. Haut-parleur = sort direct, sans effets. L'appli s'en souvient la prochaine fois." : "Aucune appli ne joue de son en ce moment."
        Repeater {
            model: Sono.appStreams
            ColumnLayout {
                id: appRow
                required property var modelData
                readonly property var at: apps.stripOf(modelData.sink)
                readonly property var out: {
                    for (let i = 0; i < Sono.appOutputs.length; i++)
                        if (Sono.appOutputs[i].name === modelData.sink)
                            return Sono.appOutputs[i];
                    return null;
                }
                Layout.fillWidth: true
                spacing: 6
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 10
                    AppIcon {
                        Layout.preferredWidth: 28
                        Layout.preferredHeight: 28
                        size: 28
                        iconName: appRow.modelData.icon
                        appId: appRow.modelData.icon
                        label: appRow.modelData.app
                    }
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 0
                        Txt { Layout.fillWidth: true; role: "label"; elide: Text.ElideRight; text: appRow.modelData.app }
                        Txt {
                            Layout.fillWidth: true
                            role: "caption"
                            color: appRow.at || appRow.out ? Theme.textSub : Theme.warning
                            elide: Text.ElideRight
                            text: appRow.at ? "dans " + apps.stripLabel(appRow.at) + (appRow.modelData.media && appRow.modelData.media !== appRow.modelData.app ? " · " + appRow.modelData.media : "")
                                : appRow.out ? "direct sur " + appRow.out.label + " · sans effets"
                                : "sortie inconnue (" + (appRow.modelData.sink || "?") + ")"
                        }
                    }
                }
                Flow {
                    Layout.fillWidth: true
                    Layout.leftMargin: 38
                    spacing: 6
                    Repeater {
                        model: Sono.running ? apps.strips : []
                        Button {
                            required property var modelData
                            height_: 30
                            icon: "tune"
                            text: apps.stripLabel(modelData)
                            variant: appRow.modelData.sink === modelData.node ? "primary" : "secondary"
                            onClicked: Sono.moveApp(appRow.modelData.index, modelData.node)
                        }
                    }
                    Repeater {
                        model: Sono.appOutputs
                        Button {
                            required property var modelData
                            height_: 30
                            icon: modelData.icon
                            text: modelData.label
                            variant: appRow.modelData.sink === modelData.name ? "primary" : "secondary"
                            onClicked: Sono.moveApp(appRow.modelData.index, modelData.name)
                        }
                    }
                }
            }
        }
    }

    // Qui écoute quel micro : Discord sur Appels, les jeux sur Jeux (fait tout seul), ou le micro brut.
    SonoSection {
        title: "Qui écoute quel micro"
        hint: Sono.appRecorders.length ? "Appels = ta voix réglée pour Discord. Jeux = plus forte et plus dense, silence propre entre les mots, pour le vocal à bas débit des jeux (Roblox…) : un jeu y va tout seul. Brut = sans aucun traitement. L'appli s'en souvient." : "Aucune appli n'écoute de micro en ce moment."
        Repeater {
            model: Sono.appRecorders
            ColumnLayout {
                id: recRow
                required property var modelData
                readonly property var mic: {
                    for (let i = 0; i < Sono.appMics.length; i++)
                        if (Sono.appMics[i].name === modelData.source)
                            return Sono.appMics[i];
                    return null;
                }
                Layout.fillWidth: true
                spacing: 6
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 10
                    AppIcon {
                        Layout.preferredWidth: 28
                        Layout.preferredHeight: 28
                        size: 28
                        iconName: recRow.modelData.icon
                        appId: recRow.modelData.icon
                        label: recRow.modelData.app
                    }
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 0
                        Txt { Layout.fillWidth: true; role: "label"; elide: Text.ElideRight; text: recRow.modelData.app }
                        Txt {
                            Layout.fillWidth: true
                            role: "caption"
                            color: recRow.mic ? Theme.textSub : Theme.warning
                            elide: Text.ElideRight
                            text: recRow.mic ? "écoute " + recRow.mic.label : "micro inconnu (" + (recRow.modelData.source || "?") + ")"
                        }
                    }
                }
                Flow {
                    Layout.fillWidth: true
                    Layout.leftMargin: 38
                    spacing: 6
                    Repeater {
                        model: Sono.appMics
                        Button {
                            required property var modelData
                            height_: 30
                            icon: modelData.icon
                            text: modelData.label
                            variant: recRow.modelData.source === modelData.name ? "primary" : "secondary"
                            onClicked: Sono.moveMic(recRow.modelData.index, modelData.name)
                        }
                    }
                }
            }
        }
    }

    RowLayout {
        Layout.fillWidth: true
        Txt { role: "heading"; font.family: Theme.displayFont; text: apps.strip ? "Préréglages · " + apps.stripLabel(apps.strip) : "Préréglages" }
        Item { Layout.fillWidth: true }
        Txt { role: "mono"; font.pixelSize: 11; color: Theme.textSub; text: apps.st.preset ? apps.st.preset.toLowerCase() : (apps.st.active ? "réglage perso" : "aucun effet") }
    }
    GridLayout {
        Layout.fillWidth: true
        columns: 4
        columnSpacing: 10
        rowSpacing: 10
        Repeater {
            model: apps.st.presets || []
            SonoScenePad {
                required property string modelData
                name: modelData
                hint: apps.hints[modelData] || ""
                active: apps.st.preset === modelData
                playing: Sono.on && !Sono.muted && Sono.systemWide
                disabled: !apps.ready
                onPicked: apps.cmd({ cmd: "apps.preset", name: modelData })
            }
        }
    }

    GridLayout {
        Layout.fillWidth: true
        columns: 2
        columnSpacing: 10
        rowSpacing: 10

        SonoSection {
            Layout.preferredWidth: 1
            Layout.alignment: Qt.AlignTop
            title: "Tonalité"
            hint: "Graves, médiums, présence, air."
            switchable: true
            active: apps.fx.eq === true
            disabled: !apps.ready
            onToggled: value => apps.cmd({ cmd: "apps.fx", fx: "eq", on: value })
            SonoCtl { label: "Graves"; key: apps.key("eq.low"); from: -12; to: 12; off: !apps.ready; value: apps.eq.low || 0; text: apps.panel.dbText(value) }
            SonoCtl { label: "Médiums"; key: apps.key("eq.mid"); from: -12; to: 12; off: !apps.ready; value: apps.eq.mid || 0; text: apps.panel.dbText(value) }
            SonoCtl { label: "Présence"; key: apps.key("eq.presence"); from: -12; to: 12; off: !apps.ready; value: apps.eq.presence || 0; text: apps.panel.dbText(value) }
            SonoCtl { label: "Air"; key: apps.key("eq.air"); from: -12; to: 12; off: !apps.ready; value: apps.eq.air || 0; text: apps.panel.dbText(value) }
        }

        SonoSection {
            Layout.preferredWidth: 1
            Layout.alignment: Qt.AlignTop
            title: "Volume stable"
            hint: "Rapproche les passages forts et faibles : films, vidéos, la nuit."
            switchable: true
            active: apps.fx.compressor === true
            disabled: !apps.ready
            onToggled: value => apps.cmd({ cmd: "apps.fx", fx: "compressor", on: value })
            SonoCtl { label: "Seuil"; key: apps.key("comp.threshold"); from: -50; to: 0; off: !apps.ready; value: apps.comp.threshold === undefined ? -24 : apps.comp.threshold; text: apps.panel.dbText(value) }
            SonoCtl { label: "Force"; key: apps.key("comp.ratio"); from: 1; to: 12; off: !apps.ready; value: apps.comp.ratio || 2; text: value.toFixed(1) + ":1" }
            SonoCtl { label: "Rattrapage"; key: apps.key("comp.makeup"); from: 0; to: 24; off: !apps.ready; value: apps.comp.makeup || 0; text: apps.panel.dbText(value) }
        }

        SonoSection {
            Layout.preferredWidth: 1
            Layout.alignment: Qt.AlignTop
            title: "Hauteur"
            hint: "Monte ou descend tout le son, sans changer la vitesse (~20 ms de retard)."
            switchable: true
            active: apps.fx.voice === true
            disabled: !apps.ready
            onToggled: value => apps.cmd({ cmd: "apps.fx", fx: "voice", on: value })
            SonoCtl {
                label: "Demi-tons"
                key: apps.key("voice.pitch")
                from: -12
                to: 12
                off: !apps.ready
                value: apps.voice.pitch || 0
                text: (value > 0 ? "+" : "") + value.toFixed(1)
            }
        }

        SonoSection {
            Layout.preferredWidth: 1
            Layout.alignment: Qt.AlignTop
            title: "Effets créatifs"
            hint: "Modulations et textures."
            switchable: true
            active: apps.fx.creative === true
            disabled: !apps.ready
            onToggled: value => apps.cmd({ cmd: "apps.fx", fx: "creative", on: value })
            GridLayout {
                Layout.fillWidth: true
                columns: 2
                columnSpacing: 16
                rowSpacing: 6
                Repeater {
                    model: [["chorus", "Chorus"], ["flanger", "Flanger"], ["phaser", "Phaser"], ["vibrato", "Vibrato"], ["tremolo", "Trémolo"], ["wah", "Wah"], ["crush", "8-bit"], ["gater", "Hachoir"]]
                    SonoCtl {
                        required property var modelData
                        Layout.preferredWidth: 1
                        label: modelData[1]
                        key: apps.key("creative." + modelData[0])
                        off: !apps.ready
                        value: apps.creative[modelData[0]] || 0
                        text: apps.pct(value)
                        accent: Theme.accent2
                    }
                }
            }
        }
    }

    // Labo : les 40 traitements du micro, repliés par défaut.
    SonoSection {
        title: "Labo · " + Sono.labEffects.length + " traitements"
        hint: "Les mêmes que pour ton micro. Quelques effets à faible dose sonnent mieux que beaucoup à fond."
        switchable: true
        active: apps.fx.lab === true
        disabled: !apps.ready
        onToggled: value => apps.cmd({ cmd: "apps.fx", fx: "lab", on: value })

        Button {
            variant: "ghost"
            height_: 32
            icon: apps.labOpen ? "expand_less" : "expand_more"
            text: apps.labOpen ? "Replier" : "Ouvrir le labo"
            onClicked: apps.labOpen = !apps.labOpen
        }

        Repeater {
            model: apps.labOpen ? apps.panel.labGroups : []
            ColumnLayout {
                id: labGroup
                required property string modelData
                Layout.fillWidth: true
                spacing: 6
                Txt { role: "overline"; text: labGroup.modelData }
                GridLayout {
                    Layout.fillWidth: true
                    columns: 3
                    columnSpacing: 16
                    rowSpacing: 6
                    Repeater {
                        model: Sono.labEffects.filter(e => e.group === labGroup.modelData)
                        SonoCtl {
                            required property var modelData
                            Layout.preferredWidth: 1
                            label: modelData.label
                            key: apps.key("lab." + modelData.id)
                            off: !apps.ready
                            value: apps.lab[modelData.id] || 0
                            text: apps.pct(value)
                        }
                    }
                }
            }
        }
    }
}
