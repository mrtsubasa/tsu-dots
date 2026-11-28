pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.rice
import qs.kit

// Captures : réglages de quick_shot.sh (shot.conf), les mêmes que le menu
// Mod+Alt+S → Réglages. Tout changement est écrit tout de suite et vaut pour
// la prochaine capture. La vidéo reste dans l'enregistreur de la barre.
ColumnLayout {
    id: root
    spacing: 16

    readonly property var after: ShotCfg.ready ? ShotCfg.after() : []
    readonly property string fmt: ShotCfg.get("SHOT_FORMAT", "png")
    readonly property string effect: ShotCfg.get("SHOT_EFFECT", "none")
    readonly property string upload: ShotCfg.get("SHOT_UPLOAD", "none")

    function shortPath(p) {
        return p.indexOf(ShotCfg.home) === 0 ? "~" + p.slice(ShotCfg.home.length) : p;
    }
    // aperçu du nom de fichier avec les formats date de strftime courants
    function preview() {
        const d = new Date();
        const pad = n => (n < 10 ? "0" : "") + n;
        const map = { Y: d.getFullYear(), m: pad(d.getMonth() + 1), d: pad(d.getDate()), H: pad(d.getHours()), M: pad(d.getMinutes()), S: pad(d.getSeconds()), y: pad(d.getFullYear() % 100), "%": "%" };
        const f = s => s.replace(/%(.)/g, (m, c) => map[c] !== undefined ? map[c] : m);
        const sub = ShotCfg.get("SHOT_SUBDIR");
        return shortPath(ShotCfg.get("SHOT_DIR")) + "/" + (sub.length ? f(sub) + "/" : "") + f(ShotCfg.get("SHOT_NAME")) + "." + root.fmt;
    }
    function shoot(mode) {
        PanelService.hide();
        ShotCfg.capture(mode);
    }

    // ================= capturer =================
    SectionHeader {
        Layout.fillWidth: true
        text: "Capturer"
        actionText: "Menu rapide"
        actionIcon: "menu"
        onAction: { PanelService.hide(); ShotCfg.openMenu(); }
    }

    Flow {
        Layout.fillWidth: true
        spacing: 6
        Repeater {
            model: [
                { id: "region", label: "Zone", icon: "crop" },
                { id: "window", label: "Fenêtre", icon: "select_window" },
                { id: "full", label: "Écran", icon: "fullscreen" },
                { id: "all", label: "Tous les écrans", icon: "desktop_windows" },
                { id: "last", label: "Dernière zone", icon: "history" },
                { id: "ocr", label: "Texte (OCR)", icon: "document_scanner" },
                { id: "qr", label: "Code QR", icon: "qr_code_scanner" }
            ]
            Button {
                required property var modelData
                icon: modelData.icon
                text: modelData.label
                variant: modelData.id === "region" ? "primary" : "secondary"
                onClicked: root.shoot(modelData.id)
            }
        }
    }

    // ================= fichier =================
    SectionHeader {
        Layout.fillWidth: true
        text: "Fichier"
        actionText: "Ouvrir le dossier"
        actionIcon: "folder_open"
        onAction: ShotCfg.openDir()
    }

    Group {
        Layout.fillWidth: true

        SettingRow {
            Layout.fillWidth: true
            icon: "save"
            title: "Garder le fichier"
            subtitle: ShotCfg.on("SHOT_SAVE") ? root.preview() : "Capture temporaire : seulement copiée / envoyée"
            Toggle {
                checked: ShotCfg.on("SHOT_SAVE")
                onToggled: v => ShotCfg.set("SHOT_SAVE", v ? 1 : 0)
            }
        }
        SettingRow {
            Layout.fillWidth: true
            visible: ShotCfg.on("SHOT_SAVE")
            icon: "folder"
            title: "Dossier"
            subtitle: root.shortPath(ShotCfg.get("SHOT_DIR"))
            Field {
                width: 220
                mono: true
                placeholder: root.shortPath(ShotCfg.get("SHOT_DIR"))
                onAccepted: t => {
                    t = t.trim().replace(/^~(?=\/|$)/, ShotCfg.home);
                    if (t.indexOf("/") === 0) {
                        ShotCfg.set("SHOT_DIR", t.replace(/\/+$/, ""));
                        text = "";
                    }
                }
            }
        }
        SettingRow {
            Layout.fillWidth: true
            visible: ShotCfg.on("SHOT_SAVE")
            icon: "create_new_folder"
            title: "Sous-dossier"
            subtitle: "Format date (%Y %m %d…), vide = directement dans le dossier"
            Field {
                width: 160
                mono: true
                placeholder: ShotCfg.get("SHOT_SUBDIR") || "aucun"
                onAccepted: t => { ShotCfg.set("SHOT_SUBDIR", t.trim().replace(/^\/+|\/+$/g, "")); text = ""; }
            }
            IconButton {
                icon: "backspace"
                size: 30
                iconSize: 17
                tooltip: "Aucun sous-dossier"
                disabled: ShotCfg.get("SHOT_SUBDIR").length === 0
                onClicked: ShotCfg.set("SHOT_SUBDIR", "")
            }
        }
        SettingRow {
            Layout.fillWidth: true
            visible: ShotCfg.on("SHOT_SAVE")
            icon: "badge"
            title: "Nom"
            subtitle: "%H %M %S = heure · _1, _2… ajouté si le fichier existe"
            Field {
                width: 200
                mono: true
                placeholder: ShotCfg.get("SHOT_NAME")
                onAccepted: t => {
                    t = t.trim().replace(/\//g, "-");
                    if (t.length) {
                        ShotCfg.set("SHOT_NAME", t);
                        text = "";
                    }
                }
            }
        }
        SettingRow {
            Layout.fillWidth: true
            icon: "image"
            title: "Format"
            subtitle: root.fmt === "png" ? "Sans perte, plus lourd" : (root.fmt === "jpg" ? "Léger, avec perte" : "Très léger, avec perte")
            Segmented {
                compact: true
                model: [{ id: "png", label: "PNG" }, { id: "jpg", label: "JPG" }, { id: "webp", label: "WebP" }]
                current: root.fmt
                onSelected: id => ShotCfg.set("SHOT_FORMAT", id)
            }
        }
        SettingRow {
            Layout.fillWidth: true
            visible: root.fmt !== "png"
            icon: "high_quality"
            title: "Qualité"
            Slider {
                width: 200
                value: ShotCfg.num("SHOT_QUALITY", 90) / 100
                step: 0.05
                valueText: Math.round(shown * 100)
                onMoved: v => ShotCfg.set("SHOT_QUALITY", Math.max(10, Math.round(v * 100)))
            }
        }
    }

    // ================= après la capture =================
    SectionHeader { Layout.fillWidth: true; text: "Après la capture" }

    Group {
        Layout.fillWidth: true

        ColumnLayout {
            Layout.fillWidth: true
            Layout.margins: 16
            spacing: 10

            Txt {
                Layout.fillWidth: true
                role: "caption"
                wrapMode: Text.Wrap
                text: "Les tâches s'enchaînent dans l'ordre. « Annoter » avant « Copier » copie la version annotée ; « Copier » en premier = copie instantanée."
            }

            // chaîne active
            Flow {
                Layout.fillWidth: true
                spacing: 6
                Txt {
                    visible: root.after.length === 0
                    height: 32
                    verticalAlignment: Text.AlignVCenter
                    role: "label"
                    color: Theme.textFaint
                    text: "Rien : la capture est seulement enregistrée"
                }
                Repeater {
                    model: root.after
                    Rectangle {
                        id: chip
                        required property string modelData
                        required property int index
                        readonly property var info: ShotCfg.task(modelData)
                        width: chipRow.implicitWidth + 12
                        height: 32
                        radius: Tokens.rMd
                        color: Qt.alpha(Theme.accent, 0.12)
                        border.width: 1
                        border.color: Qt.alpha(Theme.accent, 0.3)

                        Row {
                            id: chipRow
                            anchors.centerIn: parent
                            spacing: 2
                            IconButton {
                                anchors.verticalCenter: parent.verticalCenter
                                icon: "chevron_left"
                                size: 22
                                iconSize: 15
                                tooltip: "Plus tôt"
                                disabled: chip.index === 0
                                onClicked: ShotCfg.moveTask(chip.modelData, -1)
                            }
                            Txt {
                                anchors.verticalCenter: parent.verticalCenter
                                role: "mono"
                                color: Theme.accent
                                text: (chip.index + 1) + "."
                            }
                            Icon {
                                anchors.verticalCenter: parent.verticalCenter
                                name: chip.info.icon
                                size: 15
                                color: Theme.accent
                            }
                            Txt {
                                anchors.verticalCenter: parent.verticalCenter
                                role: "label"
                                text: " " + chip.info.label
                            }
                            IconButton {
                                anchors.verticalCenter: parent.verticalCenter
                                icon: "chevron_right"
                                size: 22
                                iconSize: 15
                                tooltip: "Plus tard"
                                disabled: chip.index === root.after.length - 1
                                onClicked: ShotCfg.moveTask(chip.modelData, 1)
                            }
                            IconButton {
                                anchors.verticalCenter: parent.verticalCenter
                                icon: "close"
                                size: 22
                                iconSize: 14
                                tooltip: "Retirer"
                                onClicked: ShotCfg.toggleTask(chip.modelData)
                            }
                        }
                    }
                }
            }

            // tâches disponibles
            Txt { role: "overline"; text: "Ajouter"; color: Theme.textFaint; visible: addRep.count > 0 }
            Flow {
                Layout.fillWidth: true
                spacing: 6
                Repeater {
                    id: addRep
                    model: ShotCfg.tasks.filter(t => root.after.indexOf(t.id) < 0)
                    Button {
                        id: addBtn
                        required property var modelData
                        icon: "add"
                        text: modelData.label
                        onClicked: ShotCfg.toggleTask(modelData.id)
                        Tip { target: addBtn; text: addBtn.modelData.desc; active: addBtn.hovered }
                    }
                }
            }
        }

        SettingRow {
            Layout.fillWidth: true
            icon: "content_paste"
            title: "Copier quoi"
            subtitle: ({ image: "L'image elle-même", path: "Le chemin du fichier, en texte", file: "Le fichier : se colle dans Discord, Dolphin…", none: "Rien, même si « Copier » est dans la chaîne" })[ShotCfg.get("SHOT_COPY", "image")] || ""
            Segmented {
                compact: true
                model: [{ id: "image", label: "Image" }, { id: "path", label: "Chemin" }, { id: "file", label: "Fichier" }, { id: "none", label: "Rien" }]
                current: ShotCfg.get("SHOT_COPY", "image")
                onSelected: id => ShotCfg.set("SHOT_COPY", id)
            }
        }
    }

    // ================= capture =================
    SectionHeader { Layout.fillWidth: true; text: "Capture" }

    Group {
        Layout.fillWidth: true

        SettingRow {
            Layout.fillWidth: true
            icon: "crop_free"
            title: "Sélection de zone"
            subtitle: ShotCfg.get("SHOT_REGION_UI") === "slurp" ? "Rectangle slurp, sur l'écran en direct" : "Sélecteur du compositeur (niri) / écran figé (Hyprland)"
            Segmented {
                compact: true
                model: [{ id: "native", label: "Native" }, { id: "slurp", label: "slurp" }]
                current: ShotCfg.get("SHOT_REGION_UI", "native")
                onSelected: id => ShotCfg.set("SHOT_REGION_UI", id)
            }
        }
        SettingRow {
            Layout.fillWidth: true
            icon: "ac_unit"
            title: "Figer l'écran"
            subtitle: "Hyprland : l'image ne bouge plus pendant la sélection (niri le fait toujours)"
            Toggle {
                checked: ShotCfg.on("SHOT_FREEZE")
                onToggled: v => ShotCfg.set("SHOT_FREEZE", v ? 1 : 0)
            }
        }
        SettingRow {
            Layout.fillWidth: true
            icon: "arrow_selector_tool"
            title: "Curseur visible"
            Toggle {
                checked: ShotCfg.on("SHOT_CURSOR")
                onToggled: v => ShotCfg.set("SHOT_CURSOR", v ? 1 : 0)
            }
        }
        SettingRow {
            Layout.fillWidth: true
            icon: "timer"
            title: "Délai par défaut"
            subtitle: "Attente avant la capture (les raccourcis peuvent passer -d)"
            Segmented {
                compact: true
                model: ["0", "1", "3", "5", "10"].map(s => ({ id: s, label: s === "0" ? "Aucun" : s + " s" }))
                current: String(ShotCfg.num("SHOT_DELAY", 0))
                onSelected: id => ShotCfg.set("SHOT_DELAY", id)
            }
        }
        SettingRow {
            Layout.fillWidth: true
            icon: "photo_camera"
            title: "Son d'obturateur"
            Toggle {
                checked: ShotCfg.on("SHOT_SOUND")
                onToggled: v => ShotCfg.set("SHOT_SOUND", v ? 1 : 0)
            }
        }
    }

    // ================= effets =================
    SectionHeader { Layout.fillWidth: true; text: "Effet" }

    Group {
        Layout.fillWidth: true

        SettingRow {
            Layout.fillWidth: true
            icon: "filter_frames"
            title: "Habillage"
            subtitle: root.effect === "shadow" ? "Coins arrondis, ombre portée et marge sur un fond" : (root.effect === "border" ? "Liseré coloré de 3 px" : "Image brute")
            Segmented {
                compact: true
                model: [{ id: "none", label: "Aucun" }, { id: "shadow", label: "Ombre" }, { id: "border", label: "Bordure" }]
                current: root.effect
                onSelected: id => ShotCfg.set("SHOT_EFFECT", id)
            }
        }
        SettingRow {
            Layout.fillWidth: true
            id: colorRow
            visible: root.effect !== "none"
            readonly property string key: root.effect === "shadow" ? "SHOT_EFFECT_BG" : "SHOT_EFFECT_COLOR"
            icon: "colorize"
            title: root.effect === "shadow" ? "Couleur du fond" : "Couleur de la bordure"
            subtitle: "Hexadécimal, ex. #c9a24a · clic sur la pastille = accent du thème"
            Swatch {
                size: 26
                color: ShotCfg.get(colorRow.key, "#000000")
                onClicked: ShotCfg.set(colorRow.key, Theme.hex(Theme.accent))
            }
            Field {
                width: 110
                mono: true
                placeholder: ShotCfg.get(colorRow.key)
                onAccepted: t => {
                    t = t.trim();
                    if (!t.startsWith("#"))
                        t = "#" + t;
                    if (/^#([0-9a-fA-F]{6}|[0-9a-fA-F]{8})$/.test(t)) {
                        ShotCfg.set(colorRow.key, t.toLowerCase());
                        text = "";
                    }
                }
            }
        }
    }

    // ================= upload =================
    SectionHeader { Layout.fillWidth: true; text: "Envoi" }

    Group {
        Layout.fillWidth: true

        SettingRow {
            Layout.fillWidth: true
            icon: "cloud_upload"
            title: "Hébergeur"
            subtitle: root.upload === "none" ? "Aucun : la tâche « Envoyer » est ignorée" : (root.after.indexOf("upload") < 0 ? "Ajoute « Envoyer » à la chaîne pour l'utiliser à chaque capture" : "Envoyé à chaque capture")
            Segmented {
                compact: true
                model: [{ id: "none", label: "Aucun" }, { id: "catbox", label: "catbox" }, { id: "0x0", label: "0x0" }, { id: "custom", label: "Perso" }]
                current: root.upload
                onSelected: id => ShotCfg.set("SHOT_UPLOAD", id)
            }
        }
        SettingRow {
            Layout.fillWidth: true
            visible: root.upload === "custom"
            icon: "terminal"
            title: "Commande"
            subtitle: ShotCfg.get("SHOT_UPLOAD_CMD").length ? ShotCfg.get("SHOT_UPLOAD_CMD") : "%f = fichier ; la commande doit afficher l'URL"
            Field {
                width: 260
                mono: true
                placeholder: ShotCfg.get("SHOT_UPLOAD_CMD") || "curl -F file=@%f https://…"
                onAccepted: t => { ShotCfg.set("SHOT_UPLOAD_CMD", t.trim()); text = ""; }
            }
        }
        SettingRow {
            Layout.fillWidth: true
            visible: root.upload !== "none"
            icon: "link"
            title: "Copier le lien"
            subtitle: "L'URL remplace l'image dans le presse-papiers"
            Toggle {
                checked: ShotCfg.on("SHOT_UPLOAD_COPY")
                onToggled: v => ShotCfg.set("SHOT_UPLOAD_COPY", v ? 1 : 0)
            }
        }
    }

    // ================= historique =================
    SectionHeader {
        Layout.fillWidth: true
        text: "Dernières captures  " + ShotCfg.history.length
        actionText: ShotCfg.history.length ? "Vider" : ""
        actionIcon: ShotCfg.history.length ? "delete_sweep" : ""
        onAction: ShotCfg.clearHistory()
    }

    Group {
        Layout.fillWidth: true

        SettingRow {
            Layout.fillWidth: true
            icon: "history"
            title: "Taille de l'historique"
            subtitle: "Entrées gardées (menu Mod+Alt+S → Historique) ; les fichiers ne sont pas supprimés"
            Segmented {
                compact: true
                model: ["50", "100", "300", "1000"].map(s => ({ id: s, label: s }))
                current: String(ShotCfg.num("SHOT_HISTORY", 300))
                onSelected: id => ShotCfg.set("SHOT_HISTORY", id)
            }
        }

        EmptyState {
            Layout.fillWidth: true
            Layout.preferredHeight: 140
            visible: ShotCfg.history.length === 0
            icon: "photo_library"
            title: "Aucune capture pour l'instant"
        }

        Flow {
            Layout.fillWidth: true
            Layout.margins: 16
            visible: ShotCfg.history.length > 0
            spacing: 8
            Repeater {
                model: ShotCfg.history.slice(0, 12)
                Rectangle {
                    id: thumb
                    required property var modelData
                    width: 168
                    height: 98
                    radius: Tokens.rMd
                    color: Theme.s1
                    border.width: 1
                    border.color: hover.containsMouse ? Theme.accent : Theme.border

                    Image {
                        id: img
                        anchors.fill: parent
                        anchors.margins: 3
                        source: "file://" + thumb.modelData.file
                        sourceSize.width: 330
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                        cache: false
                    }
                    Icon {
                        anchors.centerIn: parent
                        visible: img.status === Image.Error
                        name: "hide_image"
                        size: 22
                        color: Theme.textFaint
                    }
                    Rectangle {
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.bottom: parent.bottom
                        anchors.margins: 3
                        height: 20
                        color: Qt.alpha(Theme.s0, 0.78)
                        Txt {
                            anchors.fill: parent
                            anchors.leftMargin: 6
                            anchors.rightMargin: 6
                            verticalAlignment: Text.AlignVCenter
                            role: "caption"
                            elide: Text.ElideMiddle
                            text: Qt.formatDateTime(new Date(thumb.modelData.time), "dd/MM HH:mm") + " · " + thumb.modelData.mode + (thumb.modelData.url.length ? " · lien" : "")
                        }
                    }
                    MouseArea {
                        id: hover
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        acceptedButtons: Qt.LeftButton | Qt.RightButton
                        onClicked: m => Launch.app(["xdg-open", m.button === Qt.RightButton ? thumb.modelData.file.replace(/\/[^\/]*$/, "") : thumb.modelData.file])
                    }
                    Tip { target: thumb; active: hover.containsMouse; text: root.shortPath(thumb.modelData.file) + " · clic : ouvrir · clic droit : dossier" }
                }
            }
        }
    }

    Txt {
        Layout.fillWidth: true
        role: "caption"
        color: Theme.textFaint
        wrapMode: Text.Wrap
        text: "Réglages écrits dans ~/.config/catalyst/shot.conf, aussi modifiables via Mod+Alt+S. La vidéo se règle dans l'enregistreur de la barre."
    }
}
