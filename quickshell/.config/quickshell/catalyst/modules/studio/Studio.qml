pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.rice
import qs.kit

// Studio — éditeur de personnalisation, organisé façon Réglages macOS :
//   barre latérale : recherche (pages + mots-clés) · carte de profil · sections
//   droite         : barre d'outils (‹ › historique, titre, fermer) · page centrée
// Chaque réglage écrit directement la configuration persistante (thèmes,
// bar.json, dock.json, widgets.json, tokens/shell.json) ; l'aperçu est le
// bureau lui-même, mis à jour en direct.
FocusScope {
    id: root

    property string page: "themes"
    property real maxHeight: 760

    implicitWidth: 1040
    // assez haut pour que toutes les pages tiennent dans la barre latérale
    implicitHeight: Math.min(maxHeight, 780)

    // keys : mots-clés de la recherche
    readonly property var pages: [
        { id: "themes", label: "Thèmes", icon: "palette", desc: "Couleurs, effets, thèmes personnalisés", keys: "couleur accent palette material verre apple" },
        { id: "wall", label: "Fond d'écran", icon: "wallpaper", macIcon: "image", desc: "Image par écran, sources", keys: "wallpaper image animé vidéo wallhaven" },
        { id: "fonts", label: "Polices", icon: "font_download", desc: "Polices du rice, taille du texte, applis GTK", keys: "police texte taille gtk inter mono" },
        { id: "keyboard", label: "Clavier", icon: "keyboard", desc: "Disposition, langue, variante, options, répétition", keys: "azerty qwerty disposition langue répétition" },
        { id: "login", label: "Connexion", icon: "login", desc: "Gestionnaire, thème et fond de l'écran de connexion", keys: "sddm greeter session démarrage" },
        { id: "lock", label: "Verrouillage", icon: "lock", desc: "Écran de verrouillage et inactivité", keys: "hyprlock veille inactivité mot de passe" },
        { id: "bar", label: "Barre", icon: "toolbar", desc: "Style, éléments, ordre", keys: "îlots horloge workspaces lecteur tray" },
        { id: "dock", label: "Dock", icon: "dock_to_bottom", desc: "Position, taille, applications", keys: "lanceur applications épinglées" },
        { id: "desk", label: "Bureau", icon: "dashboard_customize", desc: "Widgets et disposition", keys: "widgets horloge météo anneaux" },
        { id: "profile", label: "Profil", icon: "account_circle", desc: "Avatar, bannière, bio, liens, centres d'intérêt", keys: "avatar bannière bio liens pronoms" },
        { id: "panels", label: "Interface", icon: "tune", desc: "Marque, launcher, densité, animations, OSD", keys: "launcher densité animations osd notifications marque" },
        { id: "apps", label: "Applications", icon: "apps", desc: "Discord, SekaiPop, terminaux : un onglet par appli", keys: "discord vesktop sekaipop" },
        { id: "terminal", label: "Terminal", icon: "terminal", desc: "Accueil, bannière, Pokémon, police, opacité", keys: "ghostty alacritty kitty fastfetch bannière pokémon opacité" },
        { id: "shots", label: "Captures", icon: "screenshot_region", macIcon: "photo_camera", desc: "Fichier, tâches après capture, effets, envoi", keys: "capture screenshot écran sharex" },
        { id: "profiles", label: "Profils", icon: "bookmarks", desc: "Sauvegarder et restaurer", keys: "sauvegarde restaurer export" }
    ]
    readonly property var groups: [
        { label: "Apparence", ids: ["themes", "wall", "fonts"] },
        { label: "Espace de travail", ids: ["bar", "dock", "desk"] },
        { label: "Système", ids: ["keyboard", "login", "lock", "panels", "apps", "terminal", "shots", "profiles"] }
    ]
    // teinte des icônes façon Réglages macOS (thèmes verre)
    readonly property color grey: Theme.mix(Theme.textSub, Theme.s3, 0.3)
    readonly property var tones: ({
        themes: Theme.signature, wall: Theme.accent2, fonts: grey,
        bar: Theme.accent, dock: Theme.accent, desk: Theme.success,
        keyboard: grey, login: Theme.success, lock: grey,
        profile: Theme.warning, panels: grey, apps: Theme.accent2,
        terminal: Theme.mix(Theme.s4, Theme.text, 0.15), shots: Theme.error, profiles: Theme.signature
    })
    function toneOf(id) {
        return tones[id] || Theme.accent;
    }
    function iconOf(pg) {
        return Tokens.glassBlur && pg.macIcon ? pg.macIcon : pg.icon;
    }

    readonly property var current: pages.find(p => p.id === page) || pages[0]

    // ---- navigation avec historique (‹ ›) ----
    property var backStack: []
    property var fwdStack: []
    function nav(p) {
        if (p === page)
            return;
        backStack = backStack.concat([page]).slice(-30);
        fwdStack = [];
        page = p;
    }
    function goBack() {
        if (!backStack.length)
            return;
        fwdStack = fwdStack.concat([page]);
        page = backStack[backStack.length - 1];
        backStack = backStack.slice(0, -1);
    }
    function goForward() {
        if (!fwdStack.length)
            return;
        backStack = backStack.concat([page]);
        page = fwdStack[fwdStack.length - 1];
        fwdStack = fwdStack.slice(0, -1);
    }

    // une appli peut être demandée directement (« discord », « sekaipop ») : page Applications
    readonly property var appIds: ["discord", "sekaipop"]
    function go(p) {
        if (appIds.indexOf(p) >= 0) {
            PanelService.studioApp = p;
            p = "apps";
        }
        nav(p);
    }

    // ---- recherche : pages dont le nom, la description ou les mots-clés correspondent ----
    property string query: ""
    readonly property var results: {
        const q = query.trim().toLowerCase();
        if (!q.length)
            return [];
        return pages.filter(p => (p.label + " " + p.desc + " " + p.keys).toLowerCase().indexOf(q) >= 0);
    }

    Component.onCompleted: {
        if (PanelService.studioPage.length) {
            go(PanelService.studioPage);
            PanelService.studioPage = "";
        }
        forceActiveFocus();
    }

    Connections {
        target: PanelService
        function onStudioPageChanged() {
            if (PanelService.studioPage.length) {
                root.go(PanelService.studioPage);
                PanelService.studioPage = "";
            }
        }
    }

    Keys.onPressed: event => {
        const ctrl = event.modifiers & Qt.ControlModifier;
        if (event.key === Qt.Key_Escape) {
            if (search.text.length) {
                search.text = "";
                root.forceActiveFocus();
            } else {
                PanelService.hide();
            }
            event.accepted = true;
        } else if (ctrl && event.key === Qt.Key_F) {
            search.focusInput();
            event.accepted = true;
        } else if (ctrl && event.key >= Qt.Key_1 && event.key <= Qt.Key_9) {
            root.nav(root.pages[event.key - Qt.Key_1].id);
            event.accepted = true;
        } else if ((event.modifiers & Qt.AltModifier) && event.key === Qt.Key_Left) {
            root.goBack();
            event.accepted = true;
        } else if ((event.modifiers & Qt.AltModifier) && event.key === Qt.Key_Right) {
            root.goForward();
            event.accepted = true;
        }
    }

    RowLayout {
        anchors.fill: parent
        spacing: 0

        // =====================================================================
        // Barre latérale
        // =====================================================================
        Item {
            Layout.fillHeight: true
            Layout.preferredWidth: 252

            Rectangle {
                anchors.fill: parent
                radius: Tokens.rXl
                color: Tokens.glassBlur ? Qt.alpha(Theme.s0, 0.35) : Theme.s1
                // coins droits côté contenu
                Rectangle {
                    anchors.right: parent.right
                    width: parent.radius
                    height: parent.height
                    color: parent.color
                }
            }
            Rectangle {
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.bottom: parent.bottom
                width: 1
                color: Theme.border
            }

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 12
                anchors.topMargin: 16
                spacing: 10

                SearchField {
                    id: search
                    Layout.fillWidth: true
                    fieldHeight: 32
                    placeholder: "Rechercher"
                    onTextChanged: root.query = text
                    onAccepted: if (root.results.length) {
                        root.nav(root.results[0].id);
                        search.text = "";
                    }
                }

                // carte de profil (clic = page Profil)
                Item {
                    Layout.fillWidth: true
                    visible: !root.query.length
                    implicitHeight: 58
                    Rectangle {
                        anchors.fill: parent
                        radius: Tokens.rMd
                        color: root.page === "profile" ? Qt.alpha(Theme.accent, Tokens.glassBlur ? 1 : 0.14) : (profTap.containsMouse ? Theme.stateHover : "transparent")
                    }
                    StateLayer {
                        id: profTap
                        anchors.fill: parent
                        radius: Tokens.rMd
                        hoverAlpha: 0
                        onClicked: root.nav("profile")
                    }
                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 8
                        anchors.rightMargin: 8
                        spacing: 10
                        Item {
                            implicitWidth: 40
                            implicitHeight: 40
                            Avatar { anchors.fill: parent }
                        }
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 1
                            Txt {
                                Layout.fillWidth: true
                                role: "label"
                                strong: true
                                elide: Text.ElideRight
                                text: Identity.userName
                                color: root.page === "profile" && Tokens.glassBlur ? Theme.onAccent : Theme.text
                            }
                            Txt {
                                Layout.fillWidth: true
                                role: "caption"
                                elide: Text.ElideRight
                                text: "Profil · " + Identity.hostName
                                color: root.page === "profile" && Tokens.glassBlur ? Qt.alpha(Theme.onAccent, 0.8) : Theme.textSub
                            }
                        }
                    }
                }
                Rectangle {
                    visible: !root.query.length
                    Layout.fillWidth: true
                    implicitHeight: 1
                    color: Theme.divider
                }

                Flickable {
                    id: navFlick
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    clip: true
                    contentHeight: navCol.implicitHeight
                    boundsBehavior: Flickable.StopAtBounds

                    ColumnLayout {
                        id: navCol
                        width: navFlick.width
                        spacing: 2

                        // résultats de recherche
                        Txt {
                            visible: root.query.length > 0
                            Layout.leftMargin: 8
                            Layout.bottomMargin: 4
                            role: "overline"
                            color: Theme.textFaint
                            text: root.results.length ? "Résultats" : "Aucun résultat"
                        }
                        Repeater {
                            model: root.results
                            StudioNavItem {
                                required property var modelData
                                Layout.fillWidth: true
                                icon: root.iconOf(modelData)
                                label: modelData.label
                                tone: root.toneOf(modelData.id)
                                on: root.page === modelData.id
                                onClicked: {
                                    root.nav(modelData.id);
                                    search.text = "";
                                }
                            }
                        }

                        // sections
                        Repeater {
                            model: root.query.length ? [] : root.groups
                            ColumnLayout {
                                id: grp
                                required property var modelData
                                required property int index
                                Layout.fillWidth: true
                                Layout.topMargin: index > 0 ? 10 : 2
                                spacing: 2

                                Txt {
                                    Layout.leftMargin: 8
                                    Layout.bottomMargin: 3
                                    role: "overline"
                                    text: grp.modelData.label
                                    color: Theme.textFaint
                                }
                                Repeater {
                                    model: grp.modelData.ids
                                    StudioNavItem {
                                        required property string modelData
                                        readonly property var pg: root.pages.find(p => p.id === modelData)
                                        Layout.fillWidth: true
                                        icon: root.iconOf(pg)
                                        label: pg.label
                                        tone: root.toneOf(modelData)
                                        shortcut: root.pages.indexOf(pg) < 9 ? "^" + (root.pages.indexOf(pg) + 1) : ""
                                        on: root.page === modelData
                                        onClicked: root.nav(modelData)
                                    }
                                }
                            }
                        }
                        Item { implicitHeight: 4 }
                    }
                }
            }
        }

        // =====================================================================
        // Contenu
        // =====================================================================
        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true

            // barre d'outils : ‹ › · titre · fermer
            RowLayout {
                id: toolbar
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.leftMargin: 14
                anchors.rightMargin: 14
                height: 56
                spacing: 4

                IconButton {
                    icon: "chevron_left"; size: 30; iconSize: 20
                    disabled: root.backStack.length === 0
                    tooltip: "Précédent (Alt+←)"
                    onClicked: root.goBack()
                }
                IconButton {
                    icon: "chevron_right"; size: 30; iconSize: 20
                    disabled: root.fwdStack.length === 0
                    tooltip: "Suivant (Alt+→)"
                    onClicked: root.goForward()
                }
                Txt {
                    Layout.leftMargin: 8
                    role: "title"
                    font.weight: Font.Bold
                    text: root.current.label
                }
                Txt {
                    Layout.fillWidth: true
                    Layout.leftMargin: 10
                    role: "caption"
                    color: Theme.textFaint
                    elide: Text.ElideRight
                    text: root.current.desc
                }
                IconButton {
                    icon: "close"; size: 30; iconSize: 17
                    tooltip: "Fermer (Échap)"
                    onClicked: PanelService.hide()
                }
            }
            Rectangle {
                id: rule
                anchors.top: toolbar.bottom
                anchors.left: parent.left
                anchors.right: parent.right
                height: 1
                color: Theme.divider
            }

            Flickable {
                id: flick
                anchors.top: rule.bottom
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 6
                contentHeight: loader.implicitHeight + 48
                clip: true
                boundsBehavior: Flickable.StopAtBounds

                // colonne centrée, de largeur confortable (façon Réglages)
                Loader {
                    id: loader
                    y: 22
                    width: Math.min(flick.width - 56, 700)
                    x: Math.round((flick.width - width) / 2)
                    source: {
                        switch (root.page) {
                        case "themes": return "ThemesPage.qml";
                        case "wall": return "WallPage.qml";
                        case "fonts": return "FontsPage.qml";
                        case "keyboard": return "KeyboardPage.qml";
                        case "login": return "LoginPage.qml";
                        case "lock": return "LockPage.qml";
                        case "bar": return "BarPage.qml";
                        case "dock": return "DockPage.qml";
                        case "desk": return "DeskPage.qml";
                        case "profile": return "ProfilePage.qml";
                        case "panels": return "PanelsPage.qml";
                        case "terminal": return "TerminalPage.qml";
                        case "shots": return "ShotPage.qml";
                        case "profiles": return "ProfilesPage.qml";
                        case "apps": return "AppsPage.qml";
                        }
                        return "";
                    }
                    onLoaded: flick.contentY = 0
                    opacity: status === Loader.Ready ? 1 : 0
                    Behavior on opacity { NumberAnimation { duration: Motion.dur(Motion.fast) } }
                }
            }

            // barre de défilement fine
            Rectangle {
                visible: flick.contentHeight > flick.height
                anchors.right: parent.right
                anchors.rightMargin: 5
                y: flick.y + 8 + (flick.height - 16 - height) * (flick.contentY / Math.max(1, flick.contentHeight - flick.height))
                width: 3
                height: Math.max(36, (flick.height - 16) * flick.height / flick.contentHeight)
                radius: 1.5
                color: Qt.alpha(Theme.text, flick.moving ? 0.28 : 0.12)
                Behavior on color { ColorAnimation { duration: Motion.dur(Motion.fast) } }
            }
        }
    }

    // ---------------- éditeur de cadrage (overlay) ----------------
    Loader {
        anchors.fill: parent
        z: 1000
        active: Walls.framing
        sourceComponent: WallFramer {}
    }
}
