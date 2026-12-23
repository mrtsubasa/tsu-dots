pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.rice
import qs.kit

// Arsenal — navigateur de tes outils de sécurité, organisé façon Finder :
//   barre latérale : recherche · Bibliothèque · Sources · Catégories (repliables)
//   liste groupée  : un outil par ligne, sélection au clic ou au clavier (↑↓)
//   inspecteur     : fiche de l'outil sélectionné (actions, exécutables, recettes)
// Les installations passent toujours par un terminal, jamais en silence.
FocusScope {
    id: root

    property real maxHeight: 760
    implicitWidth: 1120
    implicitHeight: Math.min(maxHeight, 720)

    property string view: "all"   // all | fav | recent | remote
    property var selected: null
    property bool catsOpen: true

    // sources distantes (section « Sources » de la barre latérale)
    readonly property var sources: [
        { id: "repos",   label: "Dépôts & AUR", icon: "package_2" },
        { id: "github",  label: "GitHub",       icon: "code" },
        { id: "curated", label: "Sélection",    icon: "verified" },
        { id: "crates",  label: "crates.io",    icon: "deployed_code" },
        { id: "pypi",    label: "PyPI",         icon: "data_object" },
        { id: "flatpak", label: "Flatpak",      icon: "deployed_code_account" },
        { id: "docker",  label: "Docker",       icon: "lan" }
    ]
    readonly property var sourceHelp: ({
        "repos":   "Dépôts pacman (BlackArch, extra…) et AUR via paru. « Obtenir » ouvre un terminal : rien sans ta confirmation.",
        "github":  "Dépôts GitHub triés par étoiles (non archivés, non-fork, ≥ 20★). « Cloner » télécharge et construit en terminal.",
        "curated": "Sélection d'outils modernes (OSINT, recon, web, AD…), parcourable sans recherche. Install via pipx, go, cargo ou git.",
        "crates":  "Paquets Rust de crates.io. Install via « cargo install » (cargo requis).",
        "pypi":    "PyPI : recherche par nom exact (pas d'API publique de recherche). Install via « pipx install ».",
        "flatpak": "Applis graphiques de Flathub, sandboxées. Install via « flatpak install ».",
        "docker":  "Images Docker Hub triées par étoiles. « Pull » récupère l'image."
    })

    Component.onCompleted: {
        Arsenal.refresh();
        field.focusInput();
    }
    Keys.onEscapePressed: PanelService.hide()

    readonly property var catLabel: {
        const m = {};
        for (let i = 0; i < Arsenal.categories.length; i++)
            m[Arsenal.categories[i].id] = Arsenal.categories[i].label;
        return m;
    }
    readonly property int addedCount: {
        const c = Arsenal.categories.find(x => x.id === "added");
        return c ? c.count : 0;
    }
    // teinte stable par nom (icônes façon Réglages)
    readonly property var tones: [Theme.accent, Theme.accent2, Theme.signature, Theme.warning, Theme.success, Theme.error]
    function toneOf(name) {
        let h = 0;
        for (let i = 0; i < name.length; i++)
            h = (h * 31 + name.charCodeAt(i)) >>> 0;
        return tones[h % tones.length];
    }
    function setView(v, cat) {
        view = v;
        Arsenal.category = cat || "";
        Arsenal.includeAvailable = v === "remote";
        selected = null;
        list.currentIndex = -1;
        list.positionViewAtBeginning();
    }
    function setSource(id) {
        Arsenal.remoteSource = id;
        setView("remote", "");
    }
    function select(item, idx) {
        selected = item;
        if (idx !== undefined)
            list.currentIndex = idx;
        if (item && item.avail !== true)
            Arsenal.loadDetail(item.n);
    }
    // action principale (double-clic, Entrée)
    function primary(item) {
        if (!item)
            return;
        if (item.avail === true)
            Arsenal.installSource(item);
        else if (item.gui)
            Arsenal.launchGui(item.bin || item.n);
        else
            Arsenal.runInTerminal(item.bin || item.n);
    }
    function repoLabel(m) {
        if (!m)
            return "";
        if (m.r === "github" || m.r === "crates" || m.r === "docker")
            return "★ " + (m.stars || 0) + (m.lang ? " · " + m.lang : "");
        if (m.r === "curated")
            return m.domain || "sélection";
        if (m.r === "flatpak")
            return "flathub";
        return m.r || "";
    }
    function getLabel(m) {
        return m && m.r === "github" ? "Cloner" : m && m.r === "docker" ? "Pull" : "Obtenir";
    }

    readonly property var shown: {
        if (view === "remote") {
            const have = {};
            for (let i = 0; i < Arsenal.tools.length; i++) have[Arsenal.tools[i].n] = true;
            const seen = {};
            return Arsenal.remote.filter(x => !have[x.n] && !seen[x.n] && (seen[x.n] = true))
                .map(x => ({ n: x.n, d: x.desc, c: [], gui: false, r: x.repo, avail: true, ver: x.ver,
                             url: x.url, stars: x.stars, lang: x.lang, full: x.full,
                             repo: x.repo, install: x.install, domain: x.domain }));
        }
        if (view === "fav")
            return Arsenal.tools.filter(t => Arsenal.favorites.indexOf(t.n) >= 0);
        if (view === "recent") {
            const map = {};
            for (let i = 0; i < Arsenal.tools.length; i++) map[Arsenal.tools[i].n] = Arsenal.tools[i];
            return Arsenal.recents.map(n => map[n]).filter(x => x);
        }
        return Arsenal.results;
    }
    readonly property string heading: {
        if (view === "fav") return "Favoris";
        if (view === "recent") return "Récents";
        if (view === "remote") {
            const s = sources.find(x => x.id === Arsenal.remoteSource);
            return s ? s.label : "Sources";
        }
        return Arsenal.category.length ? (catLabel[Arsenal.category] || Arsenal.category) : "Tous les outils";
    }
    readonly property string subheading: {
        if (!Arsenal.ready) return "Chargement du catalogue…";
        if (view === "remote") return sourceHelp[Arsenal.remoteSource] || "";
        const n = shown.length;
        if (view === "all" && !Arsenal.query.length && !Arsenal.category.length && n < Arsenal.resultCount)
            return n + " sur " + Arsenal.resultCount + " outils · affine avec la recherche";
        return n + " outil" + (n > 1 ? "s" : "") + (Arsenal.query.length ? " pour « " + Arsenal.query + " »" : "");
    }

    RowLayout {
        anchors.fill: parent
        spacing: 0

        // =====================================================================
        // Barre latérale
        // =====================================================================
        Item {
            Layout.fillHeight: true
            Layout.preferredWidth: 236

            Rectangle {
                anchors.fill: parent
                radius: Tokens.rXl
                color: Qt.alpha(Theme.s0, 0.35)
                // coins droits côté contenu
                Rectangle {
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.bottom: parent.bottom
                    width: parent.radius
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
                spacing: 12

                SearchField {
                    id: field
                    Layout.fillWidth: true
                    fieldHeight: 32
                    placeholder: root.view === "remote" ? "Chercher dans " + root.heading + "…" : "Rechercher"
                    onTextChanged: Arsenal.query = text
                    input.Keys.onDownPressed: {
                        list.forceActiveFocus();
                        if (list.count > 0)
                            root.select(root.shown[0], 0);
                    }
                    onAccepted: if (root.shown.length) root.primary(root.shown[0])
                }

                Flickable {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    clip: true
                    contentHeight: navCol.implicitHeight
                    boundsBehavior: Flickable.StopAtBounds

                    ColumnLayout {
                        id: navCol
                        width: parent.width
                        spacing: 1

                        Txt { role: "caption"; strong: true; text: "Bibliothèque"; color: Theme.textFaint; Layout.leftMargin: 10; Layout.bottomMargin: 3 }
                        ArsenalNavItem {
                            icon: "apps"; label: "Tous les outils"; count: String(Arsenal.total)
                            on: root.view === "all" && !Arsenal.category.length
                            onPicked: root.setView("all", "")
                        }
                        ArsenalNavItem {
                            icon: "star"; label: "Favoris"; count: Arsenal.favorites.length ? String(Arsenal.favorites.length) : ""
                            on: root.view === "fav"
                            onPicked: root.setView("fav", "")
                        }
                        ArsenalNavItem {
                            icon: "schedule"; label: "Récents"; count: Arsenal.recents.length ? String(Arsenal.recents.length) : ""
                            on: root.view === "recent"
                            onPicked: root.setView("recent", "")
                        }
                        ArsenalNavItem {
                            visible: root.addedCount > 0
                            icon: "add_circle"; label: "Mes ajouts"; count: String(root.addedCount)
                            on: root.view === "all" && Arsenal.category === "added"
                            onPicked: root.setView("all", "added")
                        }

                        Txt { role: "caption"; strong: true; text: "Sources"; color: Theme.textFaint; Layout.leftMargin: 10; Layout.topMargin: 14; Layout.bottomMargin: 3 }
                        Repeater {
                            model: root.sources
                            ArsenalNavItem {
                                required property var modelData
                                icon: modelData.icon
                                label: modelData.label
                                on: root.view === "remote" && Arsenal.remoteSource === modelData.id
                                onPicked: root.setSource(modelData.id)
                            }
                        }

                        // en-tête repliable, façon macOS
                        Item {
                            Layout.fillWidth: true
                            Layout.topMargin: 14
                            implicitHeight: 22
                            HoverHandler { id: catHead; cursorShape: Qt.PointingHandCursor }
                            TapHandler { onTapped: root.catsOpen = !root.catsOpen }
                            Txt { anchors.left: parent.left; anchors.leftMargin: 10; anchors.verticalCenter: parent.verticalCenter
                                  role: "caption"; strong: true; text: "Catégories"; color: Theme.textFaint }
                            Icon {
                                anchors.right: parent.right
                                anchors.rightMargin: 8
                                anchors.verticalCenter: parent.verticalCenter
                                visible: catHead.hovered || !root.catsOpen
                                name: "expand_more"
                                size: 16
                                color: Theme.textFaint
                                rotation: root.catsOpen ? 0 : -90
                                Behavior on rotation { NumberAnimation { duration: Motion.dur(Motion.fast) } }
                            }
                        }
                        Repeater {
                            model: root.catsOpen ? Arsenal.categories.filter(c => c.id !== "added") : []
                            ArsenalNavItem {
                                required property var modelData
                                icon: modelData.icon
                                label: modelData.label
                                count: String(modelData.count)
                                on: root.view === "all" && Arsenal.category === modelData.id
                                onPicked: root.setView("all", modelData.id)
                            }
                        }
                        Item { implicitHeight: 6 }
                    }
                }
            }
        }

        // =====================================================================
        // Liste
        // =====================================================================
        ColumnLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.margins: 18
            Layout.rightMargin: 14
            spacing: 12

            // barre d'outils : titre + sous-titre, actions
            RowLayout {
                Layout.fillWidth: true
                spacing: 8
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 2
                    Txt {
                        role: "title"
                        font.pixelSize: Math.round(Tokens.fTitle * 1.3)
                        font.weight: Font.Bold
                        text: root.heading
                    }
                    Txt {
                        Layout.fillWidth: true
                        role: "caption"
                        color: Theme.textSub
                        wrapMode: Text.WordWrap
                        maximumLineCount: 2
                        text: root.subheading
                    }
                }
                Spinner { visible: Arsenal.searching; size: 16; Layout.alignment: Qt.AlignTop; Layout.topMargin: 6 }
                IconButton { Layout.alignment: Qt.AlignTop; icon: "refresh"; size: 30; iconSize: 17; tooltip: "Reconstruire le catalogue"; onClicked: Arsenal.refresh() }
            }

            // liste groupée façon macOS (inset grouped)
            Rectangle {
                Layout.fillWidth: true
                Layout.fillHeight: true
                radius: Tokens.rLg
                color: Qt.alpha(Theme.s2, 0.35)
                border.width: 1
                border.color: Theme.border
                clip: true

                ListView {
                    id: list
                    anchors.fill: parent
                    anchors.margins: 5
                    clip: true
                    model: root.shown
                    currentIndex: -1
                    boundsBehavior: Flickable.StopAtBounds
                    cacheBuffer: 600
                    keyNavigationEnabled: true
                    highlightMoveDuration: 0
                    onCurrentIndexChanged: if (activeFocus && currentIndex >= 0 && currentIndex < root.shown.length) root.select(root.shown[currentIndex])
                    Keys.onReturnPressed: root.primary(root.selected)
                    Keys.onEnterPressed: root.primary(root.selected)
                    Keys.onUpPressed: event => {
                        if (currentIndex <= 0) field.focusInput();
                        else event.accepted = false;
                    }

                    delegate: Item {
                        id: row
                        required property var modelData
                        required property int index
                        readonly property bool sel: root.selected !== null && root.selected.n === modelData.n
                        readonly property bool avail: modelData.avail === true
                        width: list.width
                        implicitHeight: 46

                        Rectangle {
                            anchors.fill: parent
                            radius: Tokens.rSm
                            color: row.sel ? Theme.accent : (rowHover.hovered ? Theme.stateHover : "transparent")
                        }
                        // séparateur inset (aligné sur le texte), masqué autour de la sélection
                        Rectangle {
                            anchors.bottom: parent.bottom
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.leftMargin: 54
                            anchors.rightMargin: 10
                            height: 1
                            color: Theme.divider
                            visible: !row.sel && row.index < list.count - 1
                                     && !(root.selected && list.currentIndex === row.index + 1)
                        }
                        HoverHandler { id: rowHover }
                        TapHandler {
                            onTapped: { list.forceActiveFocus(); root.select(row.modelData, row.index); }
                            onDoubleTapped: root.primary(row.modelData)
                        }

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 12
                            anchors.rightMargin: 12
                            spacing: 12

                            ArsenalGlyph {
                                size: 30
                                name: row.modelData.n
                                tone: root.toneOf(row.modelData.n)
                                remote: row.avail
                                gui: !!row.modelData.gui
                            }
                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 0
                                RowLayout {
                                    spacing: 5
                                    Txt {
                                        role: "body"
                                        strong: true
                                        text: row.modelData.n
                                        color: row.sel ? Theme.onAccent : Theme.text
                                    }
                                    Icon { visible: Arsenal.isFav(row.modelData.n); name: "star"; size: 12; fill: 1
                                           color: row.sel ? Theme.onAccent : Theme.warning }
                                }
                                Txt {
                                    Layout.fillWidth: true
                                    role: "caption"
                                    text: row.modelData.d || row.modelData.c.map(c => root.catLabel[c] || c).join(", ")
                                    elide: Text.ElideRight
                                    color: row.sel ? Qt.alpha(Theme.onAccent, 0.8) : Theme.textSub
                                }
                            }
                            Txt {
                                visible: !row.avail
                                role: "caption"
                                color: row.sel ? Qt.alpha(Theme.onAccent, 0.75) : Theme.textFaint
                                text: {
                                    const c = row.modelData.c.filter(x => x !== "added");
                                    return c.length ? (root.catLabel[c[0]] || "") : (row.modelData.c.length ? root.catLabel["added"] || "" : "");
                                }
                            }
                            Txt {
                                visible: row.avail
                                role: "caption"
                                color: row.sel ? Qt.alpha(Theme.onAccent, 0.75) : Theme.textFaint
                                text: root.repoLabel(row.modelData)
                            }
                            // bouton « Obtenir » façon App Store
                            Rectangle {
                                visible: row.avail
                                implicitWidth: getT.implicitWidth + 24
                                implicitHeight: 24
                                radius: height / 2
                                color: row.sel ? Qt.alpha(Theme.onAccent, 0.22) : (getHover.hovered ? Qt.alpha(Theme.accent, 0.28) : Qt.alpha(Theme.accent, 0.16))
                                HoverHandler { id: getHover; cursorShape: Qt.PointingHandCursor }
                                TapHandler { onTapped: Arsenal.installSource(row.modelData) }
                                Txt { id: getT; anchors.centerIn: parent; role: "label"; strong: true
                                      text: root.getLabel(row.modelData); color: row.sel ? Theme.onAccent : Theme.accent }
                            }
                        }
                    }

                    EmptyState {
                        anchors.centerIn: parent
                        width: parent.width - 60
                        visible: list.count === 0 && !Arsenal.searching
                        icon: root.view === "remote" ? "travel_explore" : root.view === "fav" ? "star" : "search_off"
                        title: root.view === "fav" ? "Aucun favori"
                             : root.view === "recent" ? "Rien de récent"
                             : root.view === "remote" ? (Arsenal.query.trim().length < 2 && !Arsenal.sourceBrowsable ? "Cherche un outil" : "Rien à installer")
                             : "Aucun outil"
                        text: root.view === "fav" ? "Ajoute un outil en favori depuis sa fiche."
                            : root.view === "remote"
                              ? (Arsenal.query.trim().length < 2 && !Arsenal.sourceBrowsable
                                 ? "Tape au moins 2 lettres dans la recherche : l'Arsenal cherche ce que tu n'as pas encore."
                                 : "Tout ce qui correspond à « " + Arsenal.query + " » est déjà installé, ou n'existe pas.")
                            : (Arsenal.query.length ? "Aucun outil pour « " + Arsenal.query + " »." : "")
                    }
                }
            }
        }

        // =====================================================================
        // Inspecteur
        // =====================================================================
        Item {
            Layout.fillHeight: true
            Layout.preferredWidth: 330

            Rectangle {
                anchors.left: parent.left
                anchors.top: parent.top
                anchors.bottom: parent.bottom
                width: 1
                color: Theme.border
            }
            IconButton {
                z: 2
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.margins: 12
                icon: "close"; size: 28; iconSize: 16; tooltip: "Fermer"
                onClicked: PanelService.hide()
            }

            EmptyState {
                anchors.centerIn: parent
                width: parent.width - 48
                visible: !root.selected
                icon: "info"
                title: "Aucune sélection"
                text: "Choisis un outil pour voir sa fiche. ↑↓ pour parcourir, Entrée pour lancer."
            }

            Flickable {
                id: insp
                anchors.fill: parent
                anchors.leftMargin: 1
                visible: !!root.selected
                clip: true
                contentHeight: inspCol.implicitHeight + 40
                boundsBehavior: Flickable.StopAtBounds

                readonly property var m: root.selected
                readonly property bool avail: !!m && m.avail === true
                readonly property var det: m && !avail && Arsenal.detailFor === m.n ? Arsenal.detail : null
                readonly property var bins: det && det.bins ? det.bins : []
                readonly property string bin0: bins.length ? bins[0] : (m ? (m.bin || m.n) : "")
                readonly property color tone: m ? root.toneOf(m.n) : Theme.accent

                ColumnLayout {
                    id: inspCol
                    x: 22
                    y: 26
                    width: insp.width - 44
                    spacing: 14

                    // en-tête
                    ArsenalGlyph {
                        Layout.alignment: Qt.AlignHCenter
                        size: 68
                        name: insp.m ? insp.m.n : ""
                        tone: insp.tone
                        remote: insp.avail
                        gui: !!(insp.m && insp.m.gui)
                    }
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 3
                        Txt {
                            Layout.fillWidth: true
                            horizontalAlignment: Text.AlignHCenter
                            role: "title"
                            font.weight: Font.Bold
                            elide: Text.ElideMiddle
                            text: insp.m ? insp.m.n : ""
                        }
                        Txt {
                            Layout.fillWidth: true
                            horizontalAlignment: Text.AlignHCenter
                            role: "caption"
                            color: Theme.textSub
                            text: {
                                const m = insp.m;
                                if (!m) return "";
                                const parts = [];
                                const v = insp.det && insp.det.version ? insp.det.version : m.ver;
                                if (v) parts.push("v" + v);
                                const rl = root.repoLabel(m);
                                if (rl) parts.push(rl);
                                if (m.gui) parts.push("graphique");
                                return parts.join(" · ");
                            }
                        }
                    }

                    // actions
                    RowLayout {
                        Layout.alignment: Qt.AlignHCenter
                        spacing: 6
                        Button {
                            visible: insp.avail
                            variant: "primary"; height_: 30; radius: 15
                            icon: insp.m && insp.m.r === "github" ? "code" : "download"
                            text: root.getLabel(insp.m)
                            onClicked: Arsenal.installSource(insp.m)
                        }
                        Button {
                            visible: !insp.avail
                            variant: "primary"; height_: 30; radius: 15
                            icon: insp.m && insp.m.gui ? "launch" : "terminal"
                            text: insp.m && insp.m.gui ? "Ouvrir" : "Terminal"
                            onClicked: insp.m.gui ? Arsenal.launchGui(insp.bin0) : Arsenal.runInTerminal(insp.bin0)
                        }
                        IconButton {
                            visible: !insp.avail
                            icon: "star"; size: 30; iconSize: 16
                            active: !!insp.m && Arsenal.isFav(insp.m.n)
                            tooltip: insp.m && Arsenal.isFav(insp.m.n) ? "Retirer des favoris" : "Ajouter aux favoris"
                            onClicked: Arsenal.toggleFav(insp.m.n)
                        }
                        IconButton {
                            visible: !insp.avail
                            icon: "help"; size: 30; iconSize: 16; tooltip: "Aide (--help)"
                            onClicked: Arsenal.help(insp.bin0)
                        }
                        IconButton {
                            visible: !insp.avail
                            icon: "menu_book"; size: 30; iconSize: 16; tooltip: "Page de manuel"
                            onClicked: Arsenal.manpage(insp.bin0)
                        }
                        IconButton {
                            icon: "content_copy"; size: 30; iconSize: 16; tooltip: "Copier le nom"
                            onClicked: Arsenal.copyName(insp.avail ? insp.m.n : insp.bin0)
                        }
                    }

                    // description
                    Rectangle {
                        Layout.fillWidth: true
                        implicitHeight: descT.implicitHeight + 24
                        radius: Tokens.rMd
                        color: Qt.alpha(Theme.s2, 0.4)
                        border.width: 1
                        border.color: Theme.border
                        Txt {
                            id: descT
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            anchors.margins: 12
                            role: "body"
                            wrapMode: Text.WordWrap
                            color: Theme.textSub
                            text: insp.det && insp.det.desc ? insp.det.desc : (insp.m && insp.m.d ? insp.m.d : "Pas de description.")
                        }
                    }
                    Txt {
                        Layout.fillWidth: true
                        visible: !!((insp.det && insp.det.url) || (insp.m && insp.m.url))
                        role: "caption"
                        color: Theme.accent
                        elide: Text.ElideMiddle
                        text: insp.det && insp.det.url ? insp.det.url : (insp.m && insp.m.url ? insp.m.url : "")
                    }
                    Spinner { visible: !insp.avail && !insp.det; size: 14; Layout.alignment: Qt.AlignHCenter }

                    // exécutables
                    Txt { visible: insp.bins.length > 0; role: "caption"; strong: true; color: Theme.textFaint; text: "Exécutables"; Layout.topMargin: 2 }
                    Flow {
                        Layout.fillWidth: true
                        spacing: 6
                        visible: insp.bins.length > 0
                        Repeater {
                            model: insp.bins
                            Rectangle {
                                id: binChip
                                required property string modelData
                                height: 26
                                width: binT.implicitWidth + 20
                                radius: 13
                                color: binHover.hovered ? Qt.alpha(Theme.accent, 0.18) : Qt.alpha(Theme.text, 0.06)
                                HoverHandler { id: binHover; cursorShape: Qt.PointingHandCursor }
                                TapHandler { onTapped: insp.m.gui ? Arsenal.launchGui(binChip.modelData) : Arsenal.runInTerminal(binChip.modelData) }
                                Txt { id: binT; anchors.centerIn: parent; role: "mono"; font.pixelSize: 11; text: binChip.modelData
                                      color: binHover.hovered ? Theme.accent : Theme.text }
                            }
                        }
                    }
                    Txt {
                        visible: !!insp.det && insp.bins.length === 0
                        Layout.fillWidth: true
                        wrapMode: Text.WordWrap
                        role: "caption"; color: Theme.textFaint
                        text: "Pas d'exécutable direct (bibliothèque, données ou greffon)."
                    }

                    // recettes
                    readonly property var recs: insp.m && !insp.avail ? Arsenal.recipesFor(insp.m.n, insp.bins) : []
                    Txt { visible: inspCol.recs.length > 0; role: "caption"; strong: true; color: Theme.textFaint; text: "Recettes"; Layout.topMargin: 2 }
                    Repeater {
                        model: inspCol.recs
                        Rectangle {
                            required property var modelData
                            Layout.fillWidth: true
                            implicitHeight: recipeForm.implicitHeight + 24
                            radius: Tokens.rMd
                            color: Qt.alpha(Theme.s2, 0.4)
                            border.width: 1
                            border.color: Theme.border
                            ArsenalRecipe {
                                id: recipeForm
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.verticalCenter: parent.verticalCenter
                                anchors.leftMargin: 12
                                anchors.rightMargin: 12
                                recipe: parent.modelData
                                tone: insp.tone
                                toolName: insp.m ? insp.m.n : ""
                            }
                        }
                    }

                    Button {
                        visible: !insp.avail && !!insp.m && (insp.m.c || []).indexOf("added") >= 0
                        Layout.alignment: Qt.AlignHCenter
                        Layout.topMargin: 4
                        variant: "ghost"; height_: 28
                        icon: "remove_circle"
                        text: "Retirer de « Mes ajouts »"
                        onClicked: { Arsenal.forget(insp.m.n); root.selected = null; }
                    }
                }
            }
        }
    }
}
