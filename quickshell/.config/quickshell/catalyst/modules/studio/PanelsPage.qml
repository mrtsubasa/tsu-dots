pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Widgets
import qs.rice
import qs.kit

// Interface : densité, animations (mouvement réduit), OSD, notifications.
ColumnLayout {
    id: root
    spacing: 16

    // apps connues : celles vues dans l'historique des notifs + celles déjà
    // surchargées. Sert à la section « Icônes d'applications ».
    readonly property var appList: {
        const seen = {};
        const out = [];
        for (let i = 0; i < Notifs.items.length; i++) {
            const it = Notifs.items[i];
            if (!it)
                continue;
            const name = String(it.appName || "");
            const key = String(it.desktopEntry || name).toLowerCase().trim();
            if (!key.length || seen[key])
                continue;
            seen[key] = true;
            out.push({ name: name.length ? name : key, key: key });
        }
        const ov = ShellCfg.appIcons;
        for (const k in ov) {
            if (!seen[k]) {
                seen[k] = true;
                out.push({ name: k, key: k });
            }
        }
        return out;
    }

    SectionHeader { Layout.fillWidth: true; text: "Interface" }

    Group {
        Layout.fillWidth: true

        SettingRow {
            Layout.fillWidth: true
            icon: "diamond"
            title: "Mot de marque"
            subtitle: "Affiché dans les en-têtes, le launcher, le Studio, les notifications et l'écran de verrouillage. Actuel : « " + ShellCfg.brand + " »"
            Field {
                width: 180
                placeholder: ShellCfg.brand
                onAccepted: t => { ShellCfg.setBrand(t); text = ""; }
            }
            IconButton {
                icon: "restart_alt"
                size: 30
                iconSize: 17
                tooltip: "Revenir à « catalyst »"
                disabled: ShellCfg.brand === "catalyst"
                onClicked: ShellCfg.setBrand("catalyst")
            }
        }
        SettingRow {
            Layout.fillWidth: true
            icon: "apps"
            title: "Style du launcher"
            subtitle: "Liste détaillée, barre compacte type Spotlight, grille d'icônes, grille plein écran ou console façon terminal"
            Segmented {
                compact: true
                model: [{ id: "list", label: "Liste" }, { id: "compact", label: "Compact" }, { id: "grid", label: "Grille" }, { id: "full", label: "Plein écran" }, { id: "console", label: "Console" }]
                current: ShellCfg.launcherStyle
                onSelected: id => ShellCfg.set("launcherStyle", id)
            }
        }
        SettingRow {
            Layout.fillWidth: true
            icon: "open_with"
            title: "Position du launcher"
            subtitle: ShellCfg.launcherStyle === "full" ? "Le style plein écran est toujours centré" : "Où il s'ouvre sur l'écran"
            Segmented {
                compact: true
                model: [{ id: "top", label: "Haut" }, { id: "center", label: "Centre" }, { id: "bottom", label: "Bas" }, { id: "left", label: "Gauche" }, { id: "right", label: "Droite" }]
                current: ShellCfg.launcherPos
                onSelected: id => ShellCfg.set("launcherPos", id)
            }
        }
        SettingRow {
            Layout.fillWidth: true
            icon: "density_medium"
            title: "Densité"
            subtitle: "Hauteur de la barre et espacements"
            Segmented {
                compact: true
                model: [{ id: "compact", label: "Compacte" }, { id: "regular", label: "Normale" }, { id: "air", label: "Aérée" }]
                current: Tokens.density
                onSelected: id => Tokens.setDensity(id)
            }
        }
        SettingRow {
            Layout.fillWidth: true
            icon: "wb_twilight"
            title: "True Tone"
            subtitle: Night.trueTone ? "Blanc adapté à la lumière estimée · actuellement " + Night.currentK + " K (" + Night.phase + ")" : "Adapte le blanc de l'écran à la lumière du moment, sans capteur"
            Slider {
                visible: Night.trueTone
                width: 160
                implicitHeight: 30
                icon: "tune"
                value: Night.strength
                onMoved: v => Night.setStrength(v)
            }
            Toggle {
                checked: Night.trueTone
                onToggled: v => Night.setTrueTone(v)
            }
        }
        SettingRow {
            Layout.fillWidth: true
            icon: "sports_esports"
            title: "Mode jeu automatique"
            subtitle: "Jeu en plein écran : Ne pas déranger, pas de veille, profil Performance" + (GameMode.active ? " · actif : " + GameMode.game : "")
            Toggle {
                checked: ShellCfg.autoGameMode
                onToggled: v => ShellCfg.set("autoGameMode", v)
            }
        }
        SettingRow {
            Layout.fillWidth: true
            icon: "code"
            title: "Éditeur des projets"
            subtitle: "Commande lancée depuis le launcher pour ouvrir un projet git (actuel : " + ShellCfg.editor + ")"
            Segmented {
                compact: true
                model: [{ id: "code", label: "VS Code" }, { id: "cursor", label: "Cursor" }, { id: "zed", label: "Zed" }, { id: "alacritty -e nvim", label: "Neovim" }]
                current: ShellCfg.editor
                onSelected: id => ShellCfg.set("editor", id)
            }
        }
        SettingRow {
            Layout.fillWidth: true
            icon: "animation"
            title: "Réduire les animations"
            subtitle: "Ouvertures instantanées, aucun déplacement ; les fondus restent"
            Toggle {
                checked: Tokens.reducedMotion
                onToggled: v => Tokens.setReducedMotion(v)
            }
        }
        SettingRow {
            Layout.fillWidth: true
            icon: "picture_in_picture"
            title: "Indicateur à l'écran (OSD)"
            subtitle: "Volume, micro et luminosité lors d'un changement"
            Toggle {
                checked: ShellCfg.osd
                onToggled: v => ShellCfg.set("osd", v)
            }
        }
        SettingRow {
            Layout.fillWidth: true
            icon: "do_not_disturb_on"
            title: "Ne pas déranger"
            subtitle: "Les notifications arrivent dans l'historique sans s'afficher"
            Toggle {
                checked: Notifs.dnd
                onToggled: Notifs.toggleDnd()
            }
        }
        SettingRow {
            Layout.fillWidth: true
            icon: "toolbar"
            title: "Barre supérieure"
            subtitle: "Désactiver uniquement pour un poste sans barre"
            Toggle {
                checked: ShellCfg.bar
                onToggled: v => ShellCfg.set("bar", v)
            }
        }
    }

    SectionHeader { Layout.fillWidth: true; text: "Curseur" }

    Group {
        Layout.fillWidth: true

        SettingRow {
            Layout.fillWidth: true
            icon: "mouse"
            title: "Thème"
            subtitle: Cursor.ready ? (Cursor.theme.length ? Cursor.theme : "défaut") + " · " + Cursor.themes.length + " installés" : "chargement…"
            Button {
                id: curBtn
                variant: "secondary"
                icon: "expand_more"
                text: Cursor.theme.length ? Cursor.theme : "Choisir…"
                onClicked: curMenu.openAt(curBtn)
            }
            Menu {
                id: curMenu
                side: "bottom"
                items: Cursor.themes.map(t => ({
                    label: t.name + (t.hypr ? "  (hypr)" : ""),
                    icon: Cursor.theme === t.name ? "check" : "mouse",
                    action: () => Cursor.setTheme(t.name)
                }))
            }
        }
        SettingRow {
            Layout.fillWidth: true
            icon: "photo_size_select_small"
            title: "Taille"
            subtitle: Cursor.size + " px"
            Slider {
                width: 200
                implicitHeight: 30
                icon: "aspect_ratio"
                maximum: 64
                value: Cursor.size
                step: 2
                valueText: Cursor.size + " px"
                onMoved: v => Cursor.setSize(Math.round(v))
            }
            IconButton {
                icon: "restart_alt"
                size: 30
                tooltip: "24 px"
                disabled: Cursor.size === 24
                onClicked: Cursor.setSize(24)
            }
        }
    }

    SectionHeader { Layout.fillWidth: true; text: "Notifications" }

    Group {
        Layout.fillWidth: true

        SettingRow {
            Layout.fillWidth: true
            icon: "picture_in_picture_alt"
            title: "Coin d'affichage"
            subtitle: "Où les notifications apparaissent à l'écran"
            Segmented {
                compact: true
                model: [
                    { id: "top-left", label: "Haut G." },
                    { id: "top-center", label: "Haut C." },
                    { id: "top-right", label: "Haut D." },
                    { id: "bottom-left", label: "Bas G." },
                    { id: "bottom-right", label: "Bas D." }
                ]
                current: ShellCfg.notifPos
                onSelected: id => ShellCfg.set("notifPos", id)
            }
        }
        SettingRow {
            Layout.fillWidth: true
            icon: "timer"
            title: "Durée"
            subtitle: "Temps d'affichage d'une notification (celles avec actions restent plus longtemps)"
            Slider {
                width: 200
                implicitHeight: 30
                icon: "timer"
                maximum: 15
                value: ShellCfg.notifDuration
                step: 1
                valueText: ShellCfg.notifDuration + " s"
                onMoved: v => ShellCfg.set("notifDuration", Math.round(v))
            }
        }
        SettingRow {
            Layout.fillWidth: true
            icon: "stacked_bar_chart"
            title: "Nombre empilé"
            subtitle: "Combien de notifications visibles à la fois (les suivantes attendent)"
            Slider {
                width: 200
                implicitHeight: 30
                icon: "stacked_bar_chart"
                maximum: 5
                value: ShellCfg.notifMax
                step: 1
                valueText: String(ShellCfg.notifMax)
                onMoved: v => ShellCfg.set("notifMax", Math.round(v))
            }
        }
        SettingRow {
            Layout.fillWidth: true
            icon: "crop_square"
            title: "Cadre groupé"
            subtitle: "Regroupe les toasts dans un cadre frosté (le fond ne traverse plus). Sinon : cartes séparées."
            Toggle {
                checked: ShellCfg.notifFramed
                onToggled: ShellCfg.set("notifFramed", !ShellCfg.notifFramed)
            }
        }
        SettingRow {
            Layout.fillWidth: true
            visible: ShellCfg.notifFramed
            icon: "opacity"
            title: "Opacité du cadre"
            subtitle: "Plus opaque = on voit moins le fond derrière (qui reste flouté)"
            Slider {
                // la course 0..1 représente l'opacité 0.5..1.0 (remap)
                width: 200
                implicitHeight: 30
                icon: "opacity"
                maximum: 1
                value: (ShellCfg.notifFrameOpacity - 0.5) / 0.5
                step: 0.04
                valueText: Math.round(ShellCfg.notifFrameOpacity * 100) + " %"
                onMoved: v => ShellCfg.set("notifFrameOpacity", 0.5 + v * 0.5)
            }
        }
    }

    SectionHeader { Layout.fillWidth: true; text: "Icônes d'applications" }

    Group {
        Layout.fillWidth: true

        Txt {
            Layout.fillWidth: true
            role: "caption"
            color: Theme.textSub
            wrapMode: Text.WordWrap
            text: "Choisis l'icône affichée dans les notifications pour chaque app. "
                + "Entre un nom d'icône du thème (ex. « firefox », « discord ») ou un chemin de fichier. Vide = automatique."
        }

        // ajouter une app à la main (non encore vue dans les notifs)
        RowLayout {
            Layout.fillWidth: true
            Layout.topMargin: 4
            spacing: 8
            Field {
                id: newApp
                Layout.preferredWidth: 150
                placeholder: "nom de l'app"
            }
            Field {
                id: newIcon
                Layout.fillWidth: true
                placeholder: "icône (nom ou chemin)"
                onAccepted: { if (newApp.text.length) { ShellCfg.setAppIcon(newApp.text, text); newApp.text = ""; text = ""; } }
            }
            Button {
                variant: "secondary"; height_: 30; icon: "add"; text: "Ajouter"
                disabled: newApp.text.length === 0
                onClicked: { ShellCfg.setAppIcon(newApp.text, newIcon.text); newApp.text = ""; newIcon.text = ""; }
            }
        }

        EmptyState {
            Layout.fillWidth: true
            visible: root.appList.length === 0
            icon: "apps"
            title: "Aucune application"
            text: "Les apps apparaissent ici dès qu'elles envoient une notification."
        }

        Repeater {
            model: root.appList
            RowLayout {
                id: appRow
                required property var modelData
                readonly property string key: modelData.key
                readonly property string resolved: ShellCfg.appIconFor(key) || key
                Layout.fillWidth: true
                Layout.topMargin: 2
                spacing: 10

                // aperçu de l'icône
                Rectangle {
                    Layout.preferredWidth: 36; Layout.preferredHeight: 36
                    radius: Tokens.rSm
                    color: Qt.alpha(Theme.text, 0.05)
                    border.width: 1; border.color: Theme.border
                    IconImage {
                        id: prev
                        anchors.centerIn: parent
                        implicitSize: 24
                        source: Notifs.toUrl(appRow.resolved)
                        visible: status === Image.Ready
                    }
                    Txt {
                        anchors.centerIn: parent
                        visible: !prev.visible
                        role: "heading"
                        text: appRow.modelData.name.charAt(0).toUpperCase()
                        color: Theme.textSub
                    }
                }

                ColumnLayout {
                    Layout.preferredWidth: 140
                    spacing: 0
                    Txt { role: "label"; text: appRow.modelData.name; elide: Text.ElideRight; Layout.fillWidth: true }
                    Txt { role: "mono"; font.pixelSize: 10; color: Theme.textFaint
                          text: ShellCfg.appIconFor(appRow.key).length ? "personnalisée" : "auto"
                          Layout.fillWidth: true }
                }

                Field {
                    id: iconField
                    Layout.fillWidth: true
                    placeholder: "nom d'icône ou chemin…"
                    text: ShellCfg.appIconFor(appRow.key)
                    onAccepted: ShellCfg.setAppIcon(appRow.key, text)
                }
                IconButton {
                    icon: "folder_open"; variant: "tonal"; size: Tokens.ctrl; iconSize: 16
                    tooltip: "Choisir un fichier"
                    onClicked: iconPicker.running = true
                }
                Process {
                    id: iconPicker
                    property string out: ""
                    command: ["zenity", "--file-selection", "--title", "Icône pour " + appRow.modelData.name]
                    stdout: SplitParser { onRead: line => iconPicker.out = line.trim() }
                    onStarted: out = ""
                    onExited: { if (iconPicker.out.length) { iconField.text = iconPicker.out; ShellCfg.setAppIcon(appRow.key, iconPicker.out); } }
                }
                IconButton {
                    icon: "restart_alt"; variant: "ghost"; size: Tokens.ctrl; iconSize: 16
                    tooltip: "Réinitialiser (auto)"
                    visible: ShellCfg.appIconFor(appRow.key).length > 0
                    onClicked: { iconField.text = ""; ShellCfg.setAppIcon(appRow.key, ""); }
                }
            }
        }
    }

    SectionHeader { Layout.fillWidth: true; text: "Raccourcis utiles" }

    Group {
        Layout.fillWidth: true
        Repeater {
            model: [
                { k: "Clic sur la marque ◆", d: "Launcher (clic droit : Studio)" },
                { k: "Super + D / Super + G", d: "Launcher" },
                { k: "Super + Y", d: "Centre de contrôle" },
                { k: "Super + Shift + ,", d: "Studio" },
                { k: "Super + Shift + O", d: "Vue d'ensemble" },
                { k: "Clic milieu sur l'état", d: "Couper / rétablir le son" },
                { k: "Clic droit sur la cloche", d: "Ne pas déranger" }
            ]
            SettingRow {
                required property var modelData
                Layout.fillWidth: true
                implicitHeight: 44
                title: modelData.d
                Txt {
                    role: "mono"
                    text: modelData.k
                    color: Theme.accent
                }
            }
        }
    }
}
