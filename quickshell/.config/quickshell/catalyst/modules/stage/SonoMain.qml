pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.rice
import qs.kit

// Onglet Sono du panneau : jauge + sortie en tête, bascules en tuiles, ambiances en pads,
// le mix en une carte, le détail (table, salle, écho, stream) replié dans « Réglages avancés ».
ColumnLayout {
    id: main
    required property var panel         // SonoPanel : état du moteur déjà découpé
    property bool advanced: false
    property bool allScenes: false
    spacing: 14

    readonly property var featured: ["Salon", "Bar", "Club", "Studio", "Concert", "Cathédrale", "Rave", "Espace", "Jazz club", "Soundsystem", "Voiture", "Sous l'eau"]
    readonly property var hints: ({
            "Salon": "intime", "Bar": "chaleureux", "Club": "basses et salle", "Hangar": "métal, grand vide",
            "Stade": "immense, lointain", "Studio": "sec et net", "Karaoké": "voix en avant", "Cave": "voûte basse",
            "Rooftop": "en plein air", "Concert": "grande scène", "Plage": "ouvert, doux", "Festival": "foule et basses",
            "Rave": "saturé, lourd", "Bunker": "béton serré", "Cathédrale": "pierre, longue traîne", "Salle de bain": "carrelage",
            "Garage": "brut", "Disco": "boule à facettes", "Théâtre": "velours", "Piscine": "eau et carrelage",
            "Métro": "quai souterrain", "Tunnel": "écho long", "Grotte": "roche humide", "Forêt": "air libre",
            "Espace": "infini", "Cinéma": "salle feutrée",
            "Église": "pierre et bancs", "Opéra": "grande salle dorée", "Jazz club": "cave intime", "Lounge": "feutré, basses rondes",
            "Arène": "gradins immenses", "Entrepôt": "béton et basses", "Parking": "souterrain sec", "Cage d'escalier": "carrelage serré",
            "Voiture": "habitacle, caisson", "Afterparty": "petite salle qui cogne", "Soundsystem": "dub, murs d'enceintes", "Teknival": "en plein champ, saturé",
            "Salle des fêtes": "parquet et rideaux", "Bateau": "pont ouvert", "Gymnase": "murs durs", "Hall de gare": "voûte, longue traîne",
            "Abbaye": "pierre, très longue", "Canyon": "écho lointain", "Sous l'eau": "étouffé", "Arcade": "bornes et néons",
            "Vestiaire": "carrelage court", "Club VIP": "salon privé", "Plein air": "pas de murs", "Ruines": "pierres à ciel ouvert"
        })
    // La scène en cours reste visible même si elle n'est pas dans la sélection.
    readonly property var shownScenes: {
        if (allScenes)
            return Sono.scenes;
        const list = featured.filter(n => Sono.scenes.indexOf(n) >= 0);
        if (Sono.scene.length && list.indexOf(Sono.scene) < 0)
            list[list.length - 1] = Sono.scene;
        return list;
    }

    // Sorties matérielles seulement (les sinks virtuels, Vencord compris, n'ont rien à faire là),
    // avec un nom court : PipeWire donne « AD106M High Definition Audio Controller Pro 7 ».
    readonly property var outputs: (panel.st.outputs || []).filter(o => o.name.startsWith("alsa_output") || o.name.startsWith("bluez_output"))
    function outLabel(o) {
        const hdmi = o.name.match(/(?:pro-output-|hdmi-stereo-extra)(\d+)/);
        if (hdmi)
            return "HDMI " + hdmi[1];
        if (o.name.indexOf("hdmi-stereo") >= 0)
            return "HDMI";
        if (/HD Audio Controller|High Definition Audio/.test(o.label))
            return "Carte mère";
        return o.label.replace(/\s*(Stéréo analogique|Analog Stereo|Stéréo numérique|Digital Stereo.*)$/, "").replace(/^(\S+) \1 /, "$1 ").replace(/^SteelSeries /, "");
    }
    function outIcon(o) {
        if (o.name.startsWith("bluez_output") || /usb.*(Arctis|Headset|Casque|HyperX|Cloud)/i.test(o.name))
            return "headphones";
        if (o.name.indexOf("hdmi") >= 0 || o.name.indexOf("pro-output") >= 0)
            return "tv";
        return "speaker";
    }

    readonly property string status:!Sono.running ? (Sono.starting ? "DÉMARRAGE" : "ARRÊTÉE") : (!Sono.on ? "ÉTEINTE" : (Sono.muted ? "COUPÉE" : "EN DIRECT"))
    readonly property string statusLabel: Tokens.glassBlur ? status.charAt(0) + status.slice(1).toLowerCase() : status
    readonly property color statusTone: !Sono.running || !Sono.on ? Theme.textSub : (Sono.muted ? Theme.warning : Theme.success)

    // ---------------- cœur : jauge, volume, sortie, pads ----------------
    Rectangle {
        Layout.fillWidth: true
        implicitHeight: hero.implicitHeight + 40
        radius: Tokens.rXl
        color: Tokens.groupFill
        border.width: 1
        border.color: Theme.border

        RowLayout {
            id: hero
            anchors.fill: parent
            anchors.margins: 20
            spacing: 24

            SonoArc {
                Layout.alignment: Qt.AlignTop
                Layout.preferredWidth: Tokens.glassBlur ? 184 : 210
                Layout.preferredHeight: Tokens.glassBlur ? 184 : 210
                live: Sono.on && !Sono.muted
                peakL: main.panel.st.peak ? main.panel.st.peak[0] : 0
                peakR: main.panel.st.peak ? main.panel.st.peak[1] : 0
                valueText: {
                    const v = main.panel.limiter.input_gain_db || 0;
                    return (v > 0 ? "+" : "") + Math.round(v) + " dB";
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                Layout.alignment: Qt.AlignTop
                spacing: 12

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8
                    Rectangle {
                        implicitWidth: statusRow.implicitWidth + 20
                        implicitHeight: 26
                        radius: 13
                        color: Qt.alpha(main.statusTone, 0.1)
                        border.width: 1
                        border.color: Qt.alpha(main.statusTone, 0.4)
                        Row {
                            id: statusRow
                            anchors.centerIn: parent
                            spacing: 7
                            Rectangle {
                                anchors.verticalCenter: parent.verticalCenter
                                width: 7
                                height: 7
                                radius: 4
                                color: main.statusTone
                                SequentialAnimation on opacity {
                                    running: Sono.on && !Sono.muted && !Motion.reduced && main.visible
                                    loops: Animation.Infinite
                                    NumberAnimation { to: 0.35; duration: 900; easing.type: Easing.InOutSine }
                                    NumberAnimation { to: 1; duration: 900; easing.type: Easing.InOutSine }
                                }
                            }
                            Txt { anchors.verticalCenter: parent.verticalCenter; role: Tokens.glassBlur ? "caption" : "overline"; strong: true; color: main.statusTone; text: main.statusLabel }
                        }
                    }
                    Item { Layout.fillWidth: true }
                    IconButton {
                        size: 40
                        variant: Sono.muted ? "danger" : "ghost"
                        active: Sono.muted
                        icon: Sono.muted ? "volume_off" : "volume_mute"
                        tooltip: Sono.muted ? "Réentendre la sono" : "Couper le son"
                        disabled: !Sono.running
                        onClicked: Sono.setMuted(!Sono.muted)
                    }
                    Button {
                        height_: 40
                        variant: Sono.on ? "primary" : "secondary"
                        icon: "power_settings_new"
                        text: Sono.on ? "Allumée" : "Allumer"
                        busy: Sono.starting
                        onClicked: Sono.on ? Sono.powerOff() : Sono.powerOn()
                    }
                }

                SonoCtl { label: "Volume"; key: "limiter.volume"; to: 24; value: main.panel.limiter.input_gain_db || 0; text: main.panel.dbText(value) }
                SonoCtl {
                    label: "Protection"
                    key: "limiter.protection"
                    from: -24
                    to: -1
                    value: main.panel.limiter.ceiling_db === undefined ? -6 : main.panel.limiter.ceiling_db
                    text: main.panel.dbText(value)
                    accent: (main.panel.st.reduction || 0) < -12 ? Theme.warning : Theme.accent
                }
                Txt {
                    Layout.fillWidth: true
                    visible: (main.panel.st.reduction || 0) < -12
                    role: "caption"
                    color: Theme.warning
                    wrapMode: Text.WordWrap
                    text: "Tu pousses fort : le limiteur retient le son."
                }

                // Sortie du bus A1 : là où ressortent les applis passées dans la sono, effets compris.
                Txt { visible: !Tokens.glassBlur; role: "overline"; text: "Sortie" }
                Flow {
                    Layout.fillWidth: true
                    spacing: 6
                    visible: main.panel.st.outputs !== undefined && !Tokens.glassBlur
                    Repeater {
                        model: main.outputs
                        Button {
                            required property var modelData
                            height_: 34
                            icon: main.outIcon(modelData)
                            text: main.outLabel(modelData)
                            variant: main.panel.st.output === modelData.name ? "primary" : "secondary"
                            disabled: !Sono.running
                            onClicked: Sono.send({ cmd: "output", name: modelData.name })
                        }
                    }
                }
                Txt {
                    visible: Sono.running && main.panel.st.outputs === undefined
                    Layout.fillWidth: true
                    role: "caption"
                    color: Theme.warning
                    wrapMode: Text.WordWrap
                    text: "VoxMix tourne sur une ancienne version : éteins puis rallume la sono pour choisir la sortie."
                }

                // Correction du casque (AutoEQ) : liée au casque choisi comme sortie.
                Rectangle {
                    readonly property var hp: main.panel.st.headphone || ({})
                    id: hpCard
                    visible: main.panel.st.headphone !== undefined && !Tokens.glassBlur
                    Layout.fillWidth: true
                    implicitHeight: hpCol.implicitHeight + 20
                    radius: Tokens.rMd
                    color: Tokens.groupFillHi
                    border.width: 1
                    border.color: hpCard.hp.applies ? Qt.alpha(Theme.accent, 0.45) : Theme.border
                    ColumnLayout {
                        id: hpCol
                        anchors.fill: parent
                        anchors.margins: 10
                        anchors.leftMargin: 12
                        spacing: 8
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 10
                            Icon { name: "headphones"; size: 18; fill: hpCard.hp.applies ? 1 : 0; color: hpCard.hp.applies ? Theme.accent : Theme.textSub }
                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 0
                                Txt { Layout.fillWidth: true; role: "label"; elide: Text.ElideRight; text: hpCard.hp.name ? "Correction · " + hpCard.hp.name : "Correction du casque" }
                                Txt {
                                    Layout.fillWidth: true
                                    role: "caption"
                                    elide: Text.ElideRight
                                    color: hpCard.hp.enabled && !hpCard.hp.applies ? Theme.warning : Theme.textSub
                                    text: !hpCard.hp.name ? "Corrige la couleur de ton casque (mesures AutoEQ)."
                                        : hpCard.hp.applies ? "Active : " + (hpCard.hp.bands || []).length + " filtres, préampli " + main.panel.dbText(hpCard.hp.preamp || 0)
                                        : hpCard.hp.enabled ? "En pause : la sortie n'est pas le casque de ce profil." : "Coupée."
                                }
                            }
                            Toggle {
                                visible: !!hpCard.hp.name
                                checked: hpCard.hp.enabled === true
                                disabled: !Sono.running
                                onToggled: value => Sono.send({ cmd: "headphone", on: value })
                            }
                        }
                        Flow {
                            Layout.fillWidth: true
                            spacing: 6
                            Repeater {
                                model: hpCard.hp.profiles || []
                                Button {
                                    required property string modelData
                                    height_: 28
                                    icon: "tune"
                                    text: modelData.replace(/^SteelSeries /, "")
                                    variant: hpCard.hp.name === modelData ? "primary" : "secondary"
                                    disabled: !Sono.running
                                    onClicked: Sono.send({ cmd: "headphone.profile", name: modelData })
                                }
                            }
                            Button {
                                height_: 28
                                variant: "ghost"
                                icon: "upload_file"
                                text: "Importer un profil AutoEQ"
                                disabled: !Sono.running
                                onClicked: Sono.importHeadphone()
                            }
                        }
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8
                    Repeater {
                        model: Tokens.glassBlur ? [{ label: "Écho", tone: "accent2", act: "throw" }, { label: "Coupe micro", tone: "warning", act: "cut" }]
                                                : [{ label: "ÉCHO", tone: "accent2", act: "throw" }, { label: "COUPE MICRO", tone: "warning", act: "cut" }]
                        Rectangle {
                            id: padRect
                            required property var modelData
                            readonly property color tone: modelData.tone === "warning" ? Theme.warning : Theme.accent2
                            Layout.fillWidth: true
                            implicitHeight: Tokens.glassBlur ? 44 : 50
                            radius: Tokens.glassBlur ? Tokens.rMd : Tokens.rLg
                            color: padArea.pressed ? tone : Qt.alpha(tone, Tokens.glassBlur ? 0.16 : 0.12)
                            border.width: Tokens.glassBlur ? 0 : 1
                            border.color: Qt.alpha(tone, 0.55)
                            opacity: Sono.on ? 1 : 0.45
                            Behavior on color { ColorAnimation { duration: Motion.dur(Motion.instant) } }
                            Row {
                                anchors.centerIn: parent
                                spacing: 8
                                Txt { anchors.verticalCenter: parent.verticalCenter; role: "label"; font.weight: Font.Bold; font.letterSpacing: Tokens.glassBlur ? 0 : 1.2; color: padArea.pressed ? Theme.onAccent : padRect.tone; text: padRect.modelData.label }
                                Txt { anchors.verticalCenter: parent.verticalCenter; role: "caption"; color: padArea.pressed ? Theme.onAccent : Theme.textSub; text: "maintenir" }
                            }
                            MouseArea {
                                id: padArea
                                anchors.fill: parent
                                enabled: Sono.on
                                cursorShape: Qt.PointingHandCursor
                                onPressedChanged: padRect.modelData.act === "throw" ? Sono.setThrow(pressed) : Sono.setCut(pressed)
                            }
                        }
                    }
                }
            }
        }
    }

    // ---------------- sortie (thèmes verre) : liste à coche, façon Réglages › Son ----------------
    Txt {
        visible: Tokens.glassBlur && main.panel.st.outputs !== undefined
        Layout.leftMargin: 4
        role: "overline"
        text: "Sortie"
    }
    Rectangle {
        visible: Tokens.glassBlur && main.panel.st.outputs !== undefined
        Layout.fillWidth: true
        implicitHeight: outCol.implicitHeight + 8
        radius: Tokens.rLg
        color: Tokens.groupFill
        border.width: 1
        border.color: Theme.border
        ColumnLayout {
            id: outCol
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.topMargin: 4
            spacing: 0
            Repeater {
                model: main.outputs
                SonoRow {
                    required property var modelData
                    required property int index
                    check: true
                    icon: main.outIcon(modelData) === "headphones" ? "headphones" : main.outIcon(modelData) === "tv" ? "tv" : "speaker"
                    tone: main.outIcon(modelData) === "headphones" ? Theme.accent : Theme.mix(Theme.textSub, Theme.s3, 0.35)
                    title: main.outLabel(modelData)
                    active: main.panel.st.output === modelData.name
                    disabled: !Sono.running
                    last: index === main.outputs.length - 1 && !hpGlass.visible
                    onToggled: Sono.send({ cmd: "output", name: modelData.name })
                }
            }
            // correction du casque (AutoEQ), dans le même groupe
            SonoRow {
                id: hpGlass
                readonly property var hp: main.panel.st.headphone || ({})
                visible: main.panel.st.headphone !== undefined
                last: true
                icon: "tune"
                tone: Theme.signature
                title: hp.name ? "Correction · " + hp.name.replace(/^SteelSeries /, "") : "Correction du casque"
                warn: hp.enabled === true && !hp.applies
                hint: !hp.name ? "Corrige la couleur de ton casque (mesures AutoEQ)."
                    : hp.applies ? "Active : " + (hp.bands || []).length + " filtres, préampli " + main.panel.dbText(hp.preamp || 0)
                    : hp.enabled ? "En pause : la sortie n'est pas le casque de ce profil." : "Coupée."
                active: hp.enabled === true
                disabled: !Sono.running || !hp.name
                onToggled: value => Sono.send({ cmd: "headphone", on: value })
            }
            Flow {
                visible: hpGlass.visible
                Layout.fillWidth: true
                Layout.leftMargin: 52
                Layout.rightMargin: 12
                Layout.bottomMargin: 12
                spacing: 6
                Repeater {
                    model: hpGlass.hp.profiles || []
                    Button {
                        required property string modelData
                        height_: 26
                        radius: 13
                        text: modelData.replace(/^SteelSeries /, "")
                        variant: hpGlass.hp.name === modelData ? "primary" : "secondary"
                        disabled: !Sono.running
                        onClicked: Sono.send({ cmd: "headphone.profile", name: modelData })
                    }
                }
                Button {
                    height_: 26
                    radius: 13
                    variant: "ghost"
                    icon: "upload_file"
                    text: "Importer un profil AutoEQ"
                    disabled: !Sono.running
                    onClicked: Sono.importHeadphone()
                }
            }
        }
    }

    // ---------------- moments : l'état de la sono sous un nom ----------------
    ColumnLayout {
        id: moments
        visible: main.panel.st.moments !== undefined
        Layout.fillWidth: true
        spacing: 10
        property bool editing: false
        property bool naming: false
        readonly property var list: main.panel.st.moments || []

        function save(name) {
            if (name.trim().length)
                Sono.send({ cmd: "moment.save", name: name.trim() });
            moments.naming = false;
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 8
            Txt { role: "heading"; font.family: Tokens.glassBlur ? Theme.uiFont : Theme.displayFont; text: "Moments" }
            Txt { Layout.fillWidth: true; role: "caption"; color: Theme.textSub; elide: Text.ElideRight; text: "Super+Ctrl+Alt+1 à 4 rappellent les quatre premiers." }
            Button {
                visible: moments.list.length > 0
                height_: 30
                variant: "ghost"
                icon: moments.editing ? "check" : "edit"
                text: moments.editing ? "Terminé" : "Gérer"
                onClicked: moments.editing = !moments.editing
            }
            Button {
                height_: 30
                variant: "secondary"
                icon: "bookmark_add"
                text: "Enregistrer"
                disabled: !Sono.running
                onClicked: {
                    moments.naming = true;
                    nameField.text = Sono.scene.length ? Sono.scene : "";
                    nameField.forceActiveFocus();
                }
            }
        }

        RowLayout {
            Layout.fillWidth: true
            visible: moments.naming
            spacing: 8
            Field {
                id: nameField
                Layout.fillWidth: true
                placeholder: "Nom du moment (Soirée, Film, Stream…)"
                onAccepted: text => moments.save(text)
            }
            Button { height_: 34; variant: "primary"; icon: "check"; text: "Garder"; onClicked: moments.save(nameField.text) }
            Button { height_: 34; variant: "ghost"; text: "Annuler"; onClicked: moments.naming = false }
        }

        Txt {
            Layout.fillWidth: true
            visible: moments.list.length === 0 && !moments.naming
            role: "caption"
            color: Theme.textSub
            wrapMode: Text.WordWrap
            text: "Règle ambiance, effets des applis et voix, puis « Enregistrer » : tu retrouves tout d'un clic. Le volume, la sortie et l'allumage ne bougent jamais."
        }

        GridLayout {
            Layout.fillWidth: true
            visible: moments.list.length > 0
            columns: 4
            columnSpacing: 10
            rowSpacing: 10
            Repeater {
                model: moments.list
                Item {
                    id: momentPad
                    required property var modelData
                    required property int index
                    Layout.fillWidth: true
                    Layout.preferredWidth: 1
                    implicitHeight: 64
                    SonoScenePad {
                        anchors.fill: parent
                        compact: true
                        name: (momentPad.index < 4 ? (momentPad.index + 1) + " · " : "") + momentPad.modelData.name
                        hint: momentPad.modelData.scene ? momentPad.modelData.scene.toLowerCase() : "sans ambiance"
                        disabled: !Sono.running || moments.editing
                        onPicked: Sono.send({ cmd: "moment.load", index: momentPad.index })
                    }
                    IconButton {
                        visible: moments.editing
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.rightMargin: 10
                        size: 32
                        variant: "danger"
                        icon: "delete"
                        tooltip: "Supprimer « " + momentPad.modelData.name + " »"
                        onClicked: Sono.send({ cmd: "moment.delete", index: momentPad.index })
                    }
                }
            }
        }
    }

    // ---------------- fonctions (thèmes verre) : liste groupée, réglage sous la ligne ----------------
    Txt {
        visible: Tokens.glassBlur
        Layout.leftMargin: 4
        Layout.topMargin: 2
        role: "overline"
        text: "Fonctions"
    }
    Rectangle {
        visible: Tokens.glassBlur
        Layout.fillWidth: true
        implicitHeight: featCol.implicitHeight + 8
        radius: Tokens.rLg
        color: Tokens.groupFill
        border.width: 1
        border.color: Theme.border
        ColumnLayout {
            id: featCol
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.topMargin: 4
            spacing: 0
            SonoRow {
                icon: "graphic_eq"; tone: Theme.accent
                title: "Tout le son du PC"
                hint: "Musique, jeux et voix Discord passent dans la sono."
                active: Sono.systemWide
                disabled: !Sono.on
                onToggled: value => Sono.setSystemWide(value)
            }
            SonoRow {
                icon: "groups"; tone: Theme.success
                title: "Les autres entendent"
                hint: "Ambiance et écho partent sur « VoxMix Micro ». Sur Discord, coupe la suppression de bruit."
                active: main.panel.voiceFx.toApps === true
                disabled: !Sono.running || Sono.outdated
                onToggled: value => Sono.send({ cmd: "voice.toApps", on: value })
            }
            SonoRow {
                icon: "record_voice_over"; tone: Theme.warning
                title: "Baisser quand je parle"
                hint: (main.panel.st.talkoverDb || 0) < -1 ? "Son baissé de " + Math.round(-main.panel.st.talkoverDb) + " dB" : "Le son du PC s'efface sous ta voix, comme un DJ."
                active: main.panel.talkover.enabled === true
                disabled: !Sono.running
                onToggled: value => Sono.send({ cmd: "talkover", on: value })
                SonoCtl {
                    label: "Baisse"
                    key: "talkover.amount"
                    from: -40
                    to: 0
                    value: main.panel.talkover.amount_db === undefined ? -12 : main.panel.talkover.amount_db
                    text: main.panel.dbText(value)
                }
            }
            SonoRow {
                icon: "hearing"; tone: Theme.signature
                title: "Retour de voix"
                warn: main.panel.strayMicApps.length > 0
                hint: main.panel.strayMicApps.length ? main.panel.strayMicApps.join(", ") + " n'utilise pas « VoxMix Micro » : règle son micro dessus."
                    : main.panel.voiceApps.length ? main.panel.voiceApps.join(", ") + " reçoit ta voix " + (main.panel.voiceFx.toApps === true ? "avec les effets." : "sans les effets.")
                    : "Tu t'entends dans le casque. Dans tes applis, choisis « VoxMix Micro »."
                active: main.panel.mic.monitor === true
                disabled: !Sono.running
                onToggled: value => Sono.send({ cmd: "mic.monitor", on: value })
                SonoCtl {
                    label: "Volume du retour"
                    key: "mix.monitor"
                    from: -60
                    to: 24
                    off: Sono.outdated
                    value: main.panel.mix.monitor || 0
                    text: main.panel.dbText(value)
                }
            }
            SonoRow {
                icon: "keyboard"; tone: Theme.mix(Theme.textSub, Theme.s3, 0.35)
                title: "Retour sans voix"
                hint: "Le casque ne garde que le clavier et la souris. Tes appels ne changent pas."
                active: main.panel.voiceFx.keysOnly === true
                disabled: !Sono.running || Sono.outdated
                onToggled: value => Sono.send({ cmd: "mic.keysOnly", on: value })
                SonoCtl {
                    label: "Sévérité"
                    key: "voice.keysDuck"
                    off: Sono.outdated
                    value: main.panel.voiceFx.keysDuck === undefined ? 0.9 : main.panel.voiceFx.keysDuck
                    text: Math.round(value * 100) + " %"
                }
            }
            SonoRow {
                last: true
                icon: "sensors"; tone: Theme.error
                title: "Stream"
                hint: main.panel.stream.voice === true || main.panel.stream.apps === true
                    ? "« VoxMix Stream » reçoit " + [main.panel.stream.voice === true ? "ta voix" : "", main.panel.stream.apps === true ? "le son du PC" : ""].filter(s => s.length).join(" et ") + "."
                    : "Envoie ta voix et le son du PC vers OBS (« VoxMix Stream »)."
                active: main.panel.stream.voice === true || main.panel.stream.apps === true
                disabled: !Sono.running || Sono.outdated
                onToggled: value => {
                    Sono.send({ cmd: "stream.route", source: "voice", on: value });
                    Sono.send({ cmd: "stream.route", source: "apps", on: value });
                }
            }
        }
    }

    // ---------------- bascules ----------------
    GridLayout {
        visible: !Tokens.glassBlur
        Layout.fillWidth: true
        columns: 3
        columnSpacing: 10
        rowSpacing: 10

        SonoFeature {
            icon: "graphic_eq"
            title: "Tout le son du PC"
            hint: "Musique, jeux et voix Discord passent dans la sono."
            active: Sono.systemWide
            disabled: !Sono.on
            onToggled: value => Sono.setSystemWide(value)
        }
        SonoFeature {
            icon: "groups"
            title: "Les autres entendent"
            hint: "Ambiance et écho partent sur « VoxMix Micro ». Sur Discord, coupe la suppression de bruit."
            active: main.panel.voiceFx.toApps === true
            disabled: !Sono.running || Sono.outdated
            onToggled: value => Sono.send({ cmd: "voice.toApps", on: value })
        }
        SonoFeature {
            icon: "record_voice_over"
            title: "Baisser quand je parle"
            hint: (main.panel.st.talkoverDb || 0) < -1 ? "Son baissé de " + Math.round(-main.panel.st.talkoverDb) + " dB" : "Le son du PC s'efface sous ta voix, comme un DJ."
            active: main.panel.talkover.enabled === true
            disabled: !Sono.running
            onToggled: value => Sono.send({ cmd: "talkover", on: value })
        }
        SonoFeature {
            icon: "hearing"
            title: "Retour de voix"
            warn: main.panel.strayMicApps.length > 0
            hint: main.panel.strayMicApps.length ? main.panel.strayMicApps.join(", ") + " n'utilise pas « VoxMix Micro » : règle son micro dessus."
                : main.panel.voiceApps.length ? main.panel.voiceApps.join(", ") + " reçoit ta voix " + (main.panel.voiceFx.toApps === true ? "avec les effets." : "sans les effets.")
                : "Tu t'entends dans le casque. Dans tes applis, choisis « VoxMix Micro »."
            active: main.panel.mic.monitor === true
            disabled: !Sono.running
            onToggled: value => Sono.send({ cmd: "mic.monitor", on: value })
        }
        SonoFeature {
            icon: "keyboard"
            title: "Retour sans voix"
            hint: "Le casque ne garde que le clavier et la souris. Tes appels ne changent pas."
            active: main.panel.voiceFx.keysOnly === true
            disabled: !Sono.running || Sono.outdated
            onToggled: value => Sono.send({ cmd: "mic.keysOnly", on: value })
        }
        SonoFeature {
            icon: "sensors"
            title: "Stream"
            hint: main.panel.stream.voice === true || main.panel.stream.apps === true
                ? "« VoxMix Stream » reçoit " + [main.panel.stream.voice === true ? "ta voix" : "", main.panel.stream.apps === true ? "le son du PC" : ""].filter(s => s.length).join(" et ") + "."
                : "Envoie ta voix et le son du PC vers OBS (« VoxMix Stream »)."
            active: main.panel.stream.voice === true || main.panel.stream.apps === true
            disabled: !Sono.running || Sono.outdated
            onToggled: value => {
                Sono.send({ cmd: "stream.route", source: "voice", on: value });
                Sono.send({ cmd: "stream.route", source: "apps", on: value });
            }
        }
    }

    // Réglages qui n'ont de sens que lorsque leur bascule est active.
    GridLayout {
        Layout.fillWidth: true
        columns: 3
        columnSpacing: 24
        visible: !Tokens.glassBlur && (main.panel.mic.monitor === true || main.panel.voiceFx.keysOnly === true || main.panel.talkover.enabled === true)
        SonoCtl {
            Layout.preferredWidth: 1
            visible: main.panel.talkover.enabled === true
            label: "Baisse"
            key: "talkover.amount"
            from: -40
            to: 0
            value: main.panel.talkover.amount_db === undefined ? -12 : main.panel.talkover.amount_db
            text: main.panel.dbText(value)
        }
        SonoCtl {
            Layout.preferredWidth: 1
            visible: main.panel.mic.monitor === true
            label: "Volume du retour"
            key: "mix.monitor"
            from: -60
            to: 24
            off: Sono.outdated
            value: main.panel.mix.monitor || 0
            text: main.panel.dbText(value)
        }
        SonoCtl {
            Layout.preferredWidth: 1
            visible: main.panel.voiceFx.keysOnly === true
            label: "Sévérité"
            key: "voice.keysDuck"
            off: Sono.outdated
            value: main.panel.voiceFx.keysDuck === undefined ? 0.9 : main.panel.voiceFx.keysDuck
            text: Math.round(value * 100) + " %"
        }
    }

    // ---------------- ambiances ----------------
    RowLayout {
        Layout.fillWidth: true
        Layout.topMargin: 4
        Txt { role: "heading"; font.family: Tokens.glassBlur ? Theme.uiFont : Theme.displayFont; text: "Ambiance" }
        Item { Layout.fillWidth: true }
        Txt { role: "mono"; font.pixelSize: 11; color: Theme.textSub; text: Sono.scene.length ? "scène : " + Sono.scene.toLowerCase() : "aucune scène" }
    }
    GridLayout {
        Layout.fillWidth: true
        columns: main.allScenes ? 5 : 4
        columnSpacing: 10
        rowSpacing: 10
        Repeater {
            model: main.shownScenes
            SonoScenePad {
                required property string modelData
                name: modelData
                hint: main.hints[modelData] || ""
                compact: main.allScenes
                active: Sono.scene === modelData
                playing: Sono.on && !Sono.muted
                disabled: !Sono.running
                onPicked: Sono.setScene(modelData)
            }
        }
    }
    Button {
        variant: "ghost"
        height_: 34
        icon: main.allScenes ? "expand_less" : "apps"
        text: main.allScenes ? "Revenir à la sélection" : "Les " + Sono.scenes.length + " ambiances"
        onClicked: main.allScenes = !main.allScenes
    }

    // ---------------- mix ----------------
    Txt {
        visible: Tokens.glassBlur
        Layout.leftMargin: 4
        Layout.topMargin: 2
        role: "overline"
        text: "Mix"
    }
    Rectangle {
        Layout.fillWidth: true
        implicitHeight: mixGrid.implicitHeight + 32
        radius: Tokens.rLg
        color: Tokens.groupFill
        border.width: 1
        border.color: Theme.border
        GridLayout {
            id: mixGrid
            anchors.fill: parent
            anchors.margins: 16
            columns: 3
            columnSpacing: 24
            rowSpacing: 10
            SonoCtl { Layout.preferredWidth: 1; label: "Son du PC"; key: "mix.apps"; from: -60; to: 12; value: main.panel.mix.apps || 0; text: main.panel.dbText(value) }
            // Le retour ne change que le casque : les applis gardent le niveau du micro.
            SonoCtl { Layout.preferredWidth: 1; label: "Retour casque"; key: "mix.monitor"; from: -60; to: 24; off: Sono.outdated; value: main.panel.mix.monitor || 0; text: main.panel.dbText(value) }
            SonoCtl { Layout.preferredWidth: 1; label: "Stream"; key: "stream.level"; from: -60; to: 12; off: Sono.outdated; value: main.panel.stream.level || 0; text: main.panel.dbText(value) }
            SonoCtl { Layout.preferredWidth: 1; label: "Réverb voix"; key: "voice.reverb"; off: Sono.outdated; value: main.panel.voiceFx.reverb || 0; text: Math.round(value * 100) + " %"; accent: Theme.accent2 }
            SonoCtl { Layout.preferredWidth: 1; label: "Écho voix"; key: "voice.echo"; off: Sono.outdated; value: main.panel.voiceFx.echo || 0; text: Math.round(value * 100) + " %"; accent: Theme.accent2 }
            Item { Layout.preferredWidth: 1; Layout.fillWidth: true }
        }
    }

    // ---------------- réglages avancés ----------------
    Item {
        Layout.fillWidth: true
        implicitHeight: 44
        activeFocusOnTab: true
        Accessible.role: Accessible.Button
        Accessible.name: "Réglages avancés"
        Keys.onPressed: event => {
            if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space) {
                main.advanced = !main.advanced;
                event.accepted = true;
            }
        }
        StateLayer {
            anchors.fill: parent
            radius: Tokens.rMd
            onClicked: main.advanced = !main.advanced
        }
        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 6
            spacing: 10
            Icon {
                name: "chevron_right"
                size: 18
                color: Theme.text
                rotation: main.advanced ? 90 : 0
                Behavior on rotation { NumberAnimation { duration: Motion.dur(Motion.base); easing.type: Easing.OutCubic } }
            }
            Txt { role: "label"; text: "Réglages avancés" }
            Txt { role: "mono"; font.pixelSize: 11; color: Theme.textSub; text: "table · salle · écho · stream" }
            Item { Layout.fillWidth: true }
        }
    }

    GridLayout {
        Layout.fillWidth: true
        visible: main.advanced
        columns: 2
        columnSpacing: 10
        rowSpacing: 10

        // Table
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredWidth: 1
            Layout.alignment: Qt.AlignTop
            implicitHeight: deckCol.implicitHeight + 32
            radius: Tokens.rLg
            color: Tokens.groupFill
            border.width: 1
            border.color: Theme.border
            ColumnLayout {
                id: deckCol
                anchors.fill: parent
                anchors.margins: 16
                spacing: 8
                Txt { role: "overline"; text: "Table" }
                SonoCtl { label: "Filtre"; key: "deck.filter"; from: -1; to: 1; value: main.panel.deck.filter || 0; text: value < -0.02 ? "étouffé" : (value > 0.02 ? "aigu" : "ouvert") }
                SonoCtl { label: "Graves"; key: "deck.low"; from: -48; to: 12; value: main.panel.deck.low_db || 0; text: main.panel.dbText(value) }
                SonoCtl { label: "Médiums"; key: "deck.mid"; from: -48; to: 12; value: main.panel.deck.mid_db || 0; text: main.panel.dbText(value) }
                SonoCtl { label: "Aigus"; key: "deck.high"; from: -48; to: 12; value: main.panel.deck.high_db || 0; text: main.panel.dbText(value) }
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 6
                    Repeater {
                        model: [{ band: "low", label: "Graves" }, { band: "mid", label: "Médiums" }, { band: "high", label: "Aigus" }]
                        Button {
                            required property var modelData
                            readonly property bool killed: main.panel.deck["kill_" + modelData.band] === true
                            Layout.fillWidth: true
                            height_: 32
                            text: "KILL " + modelData.label.toLowerCase()
                            variant: killed ? "danger" : "secondary"
                            disabled: !Sono.running
                            onClicked: Sono.set("deck.kill_" + modelData.band, killed ? 0 : 1)
                        }
                    }
                }
                Button {
                    Layout.fillWidth: true
                    height_: 30
                    variant: "ghost"
                    icon: "restart_alt"
                    text: "Remettre la table à zéro"
                    disabled: !Sono.running
                    onClicked: Sono.send({ cmd: "deck.reset" })
                }
            }
        }

        // Salle
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredWidth: 1
            Layout.alignment: Qt.AlignTop
            implicitHeight: roomCol.implicitHeight + 32
            radius: Tokens.rLg
            color: Tokens.groupFill
            border.width: 1
            border.color: Theme.border
            ColumnLayout {
                id: roomCol
                anchors.fill: parent
                anchors.margins: 16
                spacing: 8
                Txt { role: "overline"; text: "Salle et sono" }
                SonoCtl { label: "Taille"; key: "club.room"; value: main.panel.club.room || 0; text: Math.round(value * 100) + " %" }
                SonoCtl { label: "Réverb"; key: "club.mix"; value: main.panel.club.mix || 0; text: Math.round(value * 100) + " %" }
                SonoCtl { label: "Caissons"; key: "club.bass"; to: 24; value: main.panel.club.bass_db || 0; text: main.panel.dbText(value) }
                SonoCtl { label: "Saturation"; key: "club.drive"; to: 36; value: main.panel.club.drive_db || 0; text: main.panel.dbText(value) }
            }
        }

        // Écho
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredWidth: 1
            Layout.alignment: Qt.AlignTop
            implicitHeight: echoCol.implicitHeight + 32
            radius: Tokens.rLg
            color: Tokens.groupFill
            border.width: 1
            border.color: Theme.border
            ColumnLayout {
                id: echoCol
                anchors.fill: parent
                anchors.margins: 16
                spacing: 8
                Txt { role: "overline"; text: "Écho" }
                SonoCtl { label: "Niveau"; key: "echo.mix"; value: main.panel.echo.mix || 0; text: Math.round(value * 100) + " %" }
                SonoCtl { label: "Répétitions"; key: "echo.feedback"; to: 0.95; value: main.panel.echo.feedback || 0; text: Math.round(value * 100) + " %" }
                SonoCtl { label: "Temps"; key: "echo.time"; from: 10; to: 2000; value: main.panel.echo.time_ms || 375; text: Math.round(value) + " ms" }
                Button {
                    Layout.fillWidth: true
                    height_: 32
                    variant: "secondary"
                    icon: "touch_app"
                    text: Sono.bpm > 0 ? "TAP · " + Math.round(Sono.bpm) + " BPM" : "TAP : tape le tempo"
                    disabled: !Sono.running
                    onClicked: Sono.tap()
                }
            }
        }

        // Stream : le détail de ce qui part vers OBS
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredWidth: 1
            Layout.alignment: Qt.AlignTop
            implicitHeight: streamCol.implicitHeight + 32
            radius: Tokens.rLg
            color: Tokens.groupFill
            border.width: 1
            border.color: Theme.border
            ColumnLayout {
                id: streamCol
                anchors.fill: parent
                anchors.margins: 16
                spacing: 10
                Txt { role: "overline"; text: "Stream" }
                Txt {
                    Layout.fillWidth: true
                    role: "caption"
                    color: Theme.textSub
                    wrapMode: Text.WordWrap
                    text: "Dans OBS, ajoute « VoxMix Stream » comme source audio. Le son du PC comprend les voix de Discord."
                }
                RowLayout {
                    Layout.fillWidth: true
                    Txt { Layout.fillWidth: true; role: "label"; text: "Ma voix" }
                    Toggle {
                        checked: main.panel.stream.voice === true
                        disabled: !Sono.running || Sono.outdated
                        onToggled: value => Sono.send({ cmd: "stream.route", source: "voice", on: value })
                    }
                }
                RowLayout {
                    Layout.fillWidth: true
                    Txt { Layout.fillWidth: true; role: "label"; text: "Son du PC" }
                    Toggle {
                        checked: main.panel.stream.apps === true
                        disabled: !Sono.running || Sono.outdated
                        onToggled: value => Sono.send({ cmd: "stream.route", source: "apps", on: value })
                    }
                }
            }
        }
    }
}
