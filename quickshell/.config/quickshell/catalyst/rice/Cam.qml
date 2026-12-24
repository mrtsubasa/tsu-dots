pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io

/*
 * Cam — filtres webcam en temps réel (scripts/cam-filter.sh).
 * Applique une chaîne GStreamer à la vraie webcam et réexpose le flux sur une
 * caméra virtuelle (v4l2loopback) que Discord/navigateur sélectionnent.
 * Le toggle de barre (BarCam) et le panneau (CamPanel) pilotent cet état.
 */
Singleton {
    id: root

    readonly property string script: Quickshell.env("HOME") + "/.config/quickshell/catalyst/scripts/cam-filter.sh"

    property bool on: false
    property string preset: "cyber"
    property string sink: ""
    property string image: ""        // image choisie (fond chroma / mode Image)
    property string note: ""
    property bool noteError: false
    property int users: 0

    // presets groupés (id, libellé, icône, groupe)
    readonly property var presets: [
        { id: "scene",   label: "Scène",        icon: "dashboard",     group: "Scène" },
        // --- Rendu ---
        { id: "cyber",   label: "Cyberpunk",    icon: "bolt",          group: "Rendu" },
        { id: "noir",    label: "Noir & blanc", icon: "contrast",      group: "Rendu" },
        { id: "retouch", label: "Retouche",     icon: "auto_fix_high", group: "Rendu" },
        { id: "sepia",   label: "Sépia",        icon: "filter_vintage",group: "Rendu" },
        { id: "thermal", label: "Thermique",    icon: "thermostat",    group: "Rendu" },
        // --- Fond ---
        { id: "bgblur",  label: "Fond flou",    icon: "blur_linear",   group: "Fond", ai: true },
        { id: "bgimage", label: "Fond image",   icon: "wallpaper",     group: "Fond", ai: true },
        { id: "chroma",  label: "Fond vert",    icon: "panorama",      group: "Fond" },
        { id: "image",   label: "Image fixe",   icon: "image",         group: "Fond" },
        // --- Dessin ---
        { id: "aianime", label: "Anime IA",     icon: "auto_awesome",  group: "Dessin", ai: true },
        { id: "cartoon", label: "Cartoon",      icon: "brush",         group: "Dessin" },
        { id: "anime",   label: "Anime",        icon: "animation",     group: "Dessin" },
        { id: "manga",   label: "Manga",        icon: "draw",          group: "Dessin" },
        { id: "comic",   label: "Comics",       icon: "grain",         group: "Dessin" },
        { id: "pixel",   label: "Pixel",        icon: "grid_view",     group: "Dessin" },
        // --- Déformation ---
        { id: "mirror",  label: "Miroir",       icon: "flip",          group: "Déformation" },
        { id: "fisheye", label: "Fisheye",      icon: "lens",          group: "Déformation" },
        { id: "kaleid",  label: "Kaléido",      icon: "auto_awesome",  group: "Déformation" },
        { id: "water",   label: "Eau",          icon: "water",         group: "Déformation" },
        { id: "pixsort", label: "Pixel-sort",   icon: "sort",          group: "Déformation" },
        { id: "distort", label: "Distorsion",   icon: "waves",         group: "Déformation" },
        { id: "emboss",  label: "Relief",       icon: "landscape",     group: "Déformation" },
        // --- Fun ---
        { id: "neon",    label: "Néon",         icon: "blur_on",       group: "Fun" },
        { id: "glitch",  label: "Glitch",       icon: "bolt",          group: "Fun" },
        { id: "vhs",     label: "VHS",          icon: "videocam",      group: "Fun" },
        { id: "crt",     label: "CRT",          icon: "tv",            group: "Fun" },
        { id: "matrix",  label: "Matrix",       icon: "terminal",      group: "Fun" }
    ]
    readonly property var groups: ["Rendu", "Fond", "Dessin", "Déformation", "Fun"]
    // presets qui consomment l'image choisie (chroma = fond vert, image = plein cadre)
    readonly property var imagePresets: ["chroma", "image", "bgimage"]
    function presetsOf(g) { return presets.filter(p => p.group === g); }
    function labelOf(id) { const p = presets.find(x => x.id === id); return p ? p.label : id; }

    function say(text, err) {
        note = text;
        noteError = !!err;
        noteT.restart();
    }
    Timer { id: noteT; interval: 7000; onTriggered: root.note = "" }

    // ---- contrôle ----
    // émis avant chaque (re)lancement : les aperçus (CamLive) lâchent la
    // caméra virtuelle le temps que le nouveau pipeline la reprenne
    signal restarting()
    function start(p) {
        if (p && p.length)
            preset = p;
        restarting();
        ctl.buf = "";
        ctl.command = ["bash", script, "start", preset];
        ctlT.restart();
    }
    function stop() {
        restarting();
        ctl.buf = "";
        ctl.command = ["bash", script, "stop"];
        ctlT.restart();
    }
    Timer { id: ctlT; interval: 150; onTriggered: ctl.running = true }
    function toggle() {
        if (on) stop(); else start(preset);
    }
    function select(p) {
        // choisir un preset : (re)démarre dessus
        start(p);
    }

    // ---- image de fond / source ----
    function setImage(path) {
        if (!path || !path.length)
            return;
        imgProc.buf = "";
        imgProc.command = ["bash", script, "setimg", path];
        imgProc.running = true;
    }
    Process {
        id: imgProc
        property string buf: ""
        stdout: SplitParser { onRead: d => imgProc.buf += d }
        onExited: {
            let r = null;
            try { r = JSON.parse(imgProc.buf); } catch (e) {}
            if (r && r.error) { root.say(r.error, true); return; }
            // si un preset qui utilise l'image est actif, le relancer pour l'appliquer
            if (root.on && root.imagePresets.indexOf(root.preset) >= 0)
                root.start(root.preset);
            else
                root.refresh();
        }
    }
    // sélecteur de fichier (zenity) pour choisir l'image
    function pickImage() {
        pickProc.target = "";
        pickProc.buf = "";
        pickProc.command = ["zenity", "--file-selection", "--title=Image pour la caméra",
            "--file-filter=Images | *.png *.jpg *.jpeg *.webp *.bmp"];
        pickProc.running = true;
    }
    Process {
        id: pickProc
        property string buf: ""
        property string target: ""      // "" = image globale, "+" = nouveau calque, sinon id de calque
        stdout: SplitParser { onRead: d => pickProc.buf += d }
        onExited: {
            const p = pickProc.buf.trim();
            if (!p.length) return;
            if (pickProc.target === "") root.setImage(p);
            else if (pickProc.target === "+") root.addLayer("image:" + p);
            else root.updateLayer(pickProc.target, { source: "image:" + p });
        }
    }

    Process {
        id: ctl
        property string buf: ""
        stdout: SplitParser { onRead: d => ctl.buf += d }
        onExited: {
            let r = null;
            try { r = JSON.parse(ctl.buf); } catch (e) {}
            if (r && r.error)
                root.say(r.error, true);
            else if (r && r.ok && r.preset)
                root.say("Filtre « " + root.labelOf(r.preset) + " » actif", false);
            refresh();
        }
    }

    // ---- statut ----
    function refresh() {
        stat.buf = "";
        stat.command = ["bash", script, "status"];
        stat.running = true;
    }
    Process {
        id: stat
        property string buf: ""
        stdout: SplitParser { onRead: d => stat.buf += d }
        onExited: {
            try {
                const r = JSON.parse(stat.buf);
                root.on = !!r.on;
                if (r.preset) root.preset = r.preset;
                root.sink = r.sink || "";
                root.image = r.image || "";
            } catch (e) {}
        }
    }

    // ---- scène multi-sources (scripts/cam_scene.py, relue à chaud) ----
    readonly property string previewPath: (Quickshell.env("XDG_RUNTIME_DIR") || (Quickshell.env("HOME") + "/.cache/catalyst")) + "/catalyst-cam-preview.jpg"
    readonly property bool sceneOn: on && preset === "scene"
    readonly property var screens: Quickshell.screens.map(s => s.name)
    readonly property var sceneFilters: [
        { id: "none",    label: "Aucun" },
        { id: "noir",    label: "Noir & blanc" },
        { id: "sepia",   label: "Sépia" },
        { id: "cyber",   label: "Cyberpunk" },
        { id: "thermal", label: "Thermique" },
        { id: "invert",  label: "Négatif" },
        { id: "blur",    label: "Flou" },
        { id: "pixel",   label: "Pixel" },
        { id: "poster",  label: "Poster" },
        { id: "cartoon", label: "Cartoon" },
        { id: "comic",   label: "Comics" },
        { id: "manga",   label: "Manga" },
        { id: "neon",    label: "Néon" },
        { id: "crt",     label: "CRT" },
        { id: "vhs",     label: "VHS" },
        { id: "glitch",  label: "Glitch" },
        { id: "matrix",  label: "Matrix" }
    ]
    property var layers: []
    property var layerIds: []           // ne change qu'à l'ajout/retrait/réordre (le glisser garde ses délégués)
    property string selected: ""

    function layer(id) { return layers.find(l => l.id === id) || null; }
    // ---- widgets (overlays HTML de ~/.local/share/catalyst/overlays, rendus par cam_scene.py) ----
    // source « widget:<page>?<paramètres> » ; `box` = placement par défaut à l'ajout
    readonly property var widgets: [
        { id: "soon", label: "Ça commence", icon: "schedule", page: "scene", query: "mode=soon&min=5&bg=1", box: [0, 0, 1, 1],
          params: [{ k: "title", label: "Titre" }, { k: "sub", label: "Sous-titre" }, { k: "min", label: "Minutes" }, { k: "links", label: "Liens (virgules)" }] },
        { id: "brb", label: "Pause", icon: "pause_circle", page: "scene", query: "mode=brb&bg=1", box: [0, 0, 1, 1],
          params: [{ k: "title", label: "Titre" }, { k: "sub", label: "Sous-titre" }] },
        { id: "end", label: "Fin du live", icon: "waving_hand", page: "scene", query: "mode=end&bg=1", box: [0, 0, 1, 1],
          params: [{ k: "title", label: "Titre" }, { k: "sub", label: "Sous-titre" }, { k: "links", label: "Liens (virgules)" }] },
        { id: "frame", label: "Cadre webcam", icon: "crop_free", page: "cam", query: "name=Tsu", box: [0.6, 0.56, 0.38, 0.4],
          params: [{ k: "name", label: "Nom" }, { k: "role", label: "Rôle" }], follows: "cam" },
        { id: "screenframe", label: "Cadre écran", icon: "web_asset", page: "screen", query: "title=Mon écran", box: [0.04, 0.05, 0.6, 0.6],
          params: [{ k: "title", label: "Titre" }, { k: "sub", label: "Sous-titre" }, { k: "live", label: "En direct (0 = non)" }, { k: "bar", label: "Barre (0 = non)" }],
          follows: "screen:" },
        { id: "chat", label: "Chat Twitch", icon: "chat", page: "chat", query: "channel=", box: [0.72, 0.04, 0.26, 0.92],
          params: [{ k: "channel", label: "Chaîne Twitch" }, { k: "max", label: "Bulles max" }] },
        { id: "label", label: "Bandeau", icon: "title", page: "label", query: "title=Mon live", box: [0, 0, 1, 1],
          params: [{ k: "title", label: "Titre" }, { k: "sub", label: "Sous-titre" }, { k: "icon", label: "Icône (emoji)" }] },
        { id: "nowplaying", label: "Musique en cours", icon: "music_note", page: "nowplaying", query: "", box: [0.02, 0.8, 0.32, 0.18],
          params: [] },
        { id: "activity", label: "Activité", icon: "apps", page: "activity", query: "", box: [0.02, 0.6, 0.32, 0.18],
          params: [{ k: "label", label: "Préfixe (Sur)" }, { k: "private", label: "Applis privées (+)" }, { k: "titles", label: "Titres (0 = non)" }] },
        { id: "stats", label: "Stats du PC", icon: "monitoring", page: "stats", query: "", box: [0.7, 0.03, 0.28, 0.25],
          params: [{ k: "title", label: "Nom du PC" }, { k: "sub", label: "Sous-titre" }] },
        { id: "clock", label: "Horloge", icon: "schedule", page: "clock", query: "", box: [0.78, 0.03, 0.2, 0.16],
          params: [{ k: "seconds", label: "Secondes (1)" }] },
        { id: "socials", label: "Réseaux", icon: "share", page: "socials", query: "links=twitch:ta_chaine,discord:ton_serveur,github:mrtsubasa", box: [0.02, 0.03, 0.3, 0.11],
          params: [{ k: "links", label: "réseau:pseudo,…" }, { k: "every", label: "Secondes" }] },
        { id: "goal", label: "Objectif", icon: "flag", page: "goal", query: "title=Objectif follows&cur=0&max=100", box: [0.34, 0.03, 0.32, 0.13],
          params: [{ k: "title", label: "Titre" }, { k: "cur", label: "Actuel" }, { k: "max", label: "Objectif" }, { k: "unit", label: "Unité" }] },
        { id: "ticker", label: "Annonces", icon: "campaign", page: "ticker", query: "", box: [0, 0, 1, 1],
          params: [{ k: "msgs", label: "Messages (|)" }, { k: "badge", label: "Étiquette" }, { k: "every", label: "Secondes" }] }
    ]
    function isWidget(src) { return String(src || "").indexOf("widget:") === 0; }
    function widgetParams(src) {
        const out = {};
        const q = String(src).split("?")[1] || "";
        q.split("&").filter(s => s.length).forEach(kv => {
            const i = kv.indexOf("=");
            out[decodeURIComponent(i < 0 ? kv : kv.slice(0, i))] = i < 0 ? "" : decodeURIComponent(kv.slice(i + 1).replace(/\+/g, " "));
        });
        return out;
    }
    function widgetOf(src) {
        if (!isWidget(src)) return null;
        const page = String(src).slice(7).split("?")[0];
        const p = widgetParams(src);
        return widgets.find(w => w.page === page && (page !== "scene" || w.query.indexOf("mode=" + (p.mode || "soon")) === 0)) || null;
    }
    function widgetSource(page, params) {
        const q = Object.keys(params).filter(k => String(params[k]).length).map(k => encodeURIComponent(k) + "=" + encodeURIComponent(params[k])).join("&");
        return "widget:" + page + (q.length ? "?" + q : "");
    }
    function addWidget(kind) {
        const w = widgets.find(x => x.id === kind);
        if (!w) return;
        // cadre : épouse le calque sélectionné s'il est de la bonne source
        // (sinon le premier calque écran / webcam de la scène)
        let box = w.box;
        if (w.follows) {
            const match = l => l && (w.follows === "cam" ? l.source === "cam" : String(l.source).indexOf(w.follows) === 0);
            const ref = match(layer(selected)) ? layer(selected) : layers.find(match);
            if (ref)
                box = [ref.x, ref.y, ref.w, ref.h];
        }
        addLayer("widget:" + w.page + "?" + w.query);
        updateLayer(selected, { x: box[0], y: box[1], w: box[2], h: box[3], glass: true });
    }
    function setWidgetParam(id, key, value) {
        const l = layer(id);
        if (!l || !isWidget(l.source)) return;
        const p = widgetParams(l.source);
        p[key] = value;
        updateLayer(id, { source: widgetSource(l.source.slice(7).split("?")[0], p) });
    }

    function sourceLabel(src) {
        if (src === "cam") return "Webcam";
        if (src.indexOf("screen:") === 0) return "Écran " + src.slice(7);
        if (isWidget(src)) {
            const w = widgetOf(src);
            const p = widgetParams(src);
            return "Widget · " + (w ? w.label : src.slice(7).split("?")[0]) + (p.title ? " — " + p.title : (p.channel ? " — " + p.channel : ""));
        }
        return src.split("/").pop();
    }
    function sourceIcon(src) {
        if (src === "cam") return "videocam";
        if (isWidget(src)) { const w = widgetOf(src); return w ? w.icon : "widgets"; }
        return src.indexOf("screen:") === 0 ? "desktop_windows" : "image";
    }
    function _setLayers(next, save) {
        layers = next;
        const ids = next.map(l => l.id);
        if (ids.join("|") !== layerIds.join("|"))
            layerIds = ids;
        if (!layer(selected))
            selected = next.length ? next[next.length - 1].id : "";
        if (save)
            saveT.restart();
    }
    function updateLayer(id, patch) {
        _setLayers(layers.map(l => l.id === id ? Object.assign({}, l, patch) : l), true);
    }
    function addLayer(source) {
        let id = "l" + Date.now();
        while (layer(id))
            id += "x";
        // nouveau calque en incrustation, décalé pour ne pas recouvrir le précédent
        const n = layers.length % 4;
        _setLayers(layers.concat([{ id: id, source: source, visible: true, x: 0.05 + n * 0.08, y: 0.05 + n * 0.08, w: 0.4, h: 0.4,
                                    fit: "cover", filter: "none", brightness: 0, contrast: 1, saturation: 1,
                                    opacity: 1, radius: 0, mirror: false, cutout: false }]), true);
        selected = id;
    }
    function removeLayer(id) { _setLayers(layers.filter(l => l.id !== id), true); }
    function moveLayer(id, delta) {
        const i = layers.findIndex(l => l.id === id);
        const j = i + delta;
        if (i < 0 || j < 0 || j >= layers.length) return;
        const next = layers.slice();
        next.splice(j, 0, next.splice(i, 1)[0]);
        _setLayers(next, true);
    }
    function pickLayerImage(id) {
        pickProc.target = id;
        pickProc.buf = "";
        pickProc.command = ["zenity", "--file-selection", "--title=Image du calque",
            "--file-filter=Images | *.png *.jpg *.jpeg *.webp *.bmp"];
        pickProc.running = true;
    }
    // dispositions rapides, appliquées aux calques visibles
    function arrange(mode) {
        const shown = layers.filter(l => l.visible !== false);
        if (!shown.length) return;
        const pos = {};
        const hide = [];
        const put = (l, x, y, w, h, radius) => pos[l.id] = { x: x, y: y, w: w, h: h, radius: radius };
        if (mode === "solo") {
            const main = layer(selected) || shown[0];
            put(main, 0, 0, 1, 1, 0);
            shown.forEach(l => { if (l.id !== main.id) hide.push(l.id); });
        } else if (mode === "pip") {
            // la webcam passe en incrustation de préférence
            const small = shown.filter(l => l.source === "cam");
            const large = shown.filter(l => l.source !== "cam");
            const main = large.length ? large[0] : small.shift();
            large.slice(1).forEach(l => small.push(l));
            put(main, 0, 0, 1, 1, 0);
            small.forEach((l, i) => put(l, 0.71, 0.69 - i * 0.31, 0.27, 0.28, 0.08));
        } else {
            const cols = mode === "split" ? shown.length : Math.ceil(Math.sqrt(shown.length));
            const rows = Math.ceil(shown.length / cols);
            shown.forEach((l, i) => {
                const r = Math.floor(i / cols);
                const inRow = r === rows - 1 ? shown.length - cols * (rows - 1) : cols;
                put(l, (i % cols) / inRow, r / rows, 1 / inRow, 1 / rows, 0);
            });
        }
        _setLayers(layers.map(l => {
            if (hide.indexOf(l.id) >= 0) return Object.assign({}, l, { visible: false });
            return pos[l.id] ? Object.assign({}, l, pos[l.id]) : l;
        }), true);
    }
    Timer {
        id: saveT
        interval: 120
        onTriggered: sceneFile.setText(JSON.stringify({ layers: root.layers }, null, 2))
    }
    FileView {
        id: sceneFile
        path: Quickshell.env("HOME") + "/.local/share/catalyst/cam-scene.json"
        printErrors: false
        onLoaded: {
            try {
                root._setLayers(JSON.parse(text()).layers || [], false);
            } catch (e) {
                console.log("[Cam] scène illisible", e);
            }
        }
        onLoadFailed: {
            // première utilisation : écran principal + webcam en incrustation
            if (root.screens.length)
                root.addLayer("screen:" + root.screens[0]);
            root.addLayer("cam");
            root.arrange("pip");
        }
    }

    onUsersChanged: if (users > 0) refresh()
    Component.onCompleted: refresh()
}
