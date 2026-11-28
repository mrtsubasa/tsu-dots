pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io

// Captures d'écran (Studio → Captures) : édite ~/.config/catalyst/shot.conf, lu par
// quick_shot.sh (syntaxe shell). Le fichier reste la source de vérité : il est relu
// dès qu'il change (menu rofi Mod+Alt+S, édition à la main). Chaque clé est réécrite
// en place (commentaires conservés), en atomique (tmp + mv).
Singleton {
    id: root

    // valeurs telles que le shell les voit (après expansion de $HOME)
    property var values: ({})
    property bool ready: false
    // dernières captures : [{ time, mode, file, url }], la plus récente d'abord
    property var history: []

    readonly property string home: Quickshell.env("HOME")
    readonly property string scripts: home + "/.config/niri/scripts"
    readonly property string path: home + "/.config/catalyst/shot.conf"
    readonly property string writer: home + "/.config/quickshell/catalyst/scripts/shot_conf.py"
    readonly property string histPath: home + "/.local/state/catalyst/shots.tsv"

    readonly property var keys: ["SHOT_SAVE", "SHOT_DIR", "SHOT_SUBDIR", "SHOT_NAME", "SHOT_FORMAT", "SHOT_QUALITY", "SHOT_AFTER", "SHOT_COPY", "SHOT_REGION_UI", "SHOT_FREEZE", "SHOT_CURSOR", "SHOT_DELAY", "SHOT_SOUND", "SHOT_EFFECT", "SHOT_EFFECT_BG", "SHOT_EFFECT_COLOR", "SHOT_UPLOAD", "SHOT_UPLOAD_CMD", "SHOT_UPLOAD_COPY", "SHOT_HISTORY"]

    // tâches de SHOT_AFTER, dans l'ordre où quick_shot.sh les connaît
    readonly property var tasks: [
        { id: "copy", label: "Copier", icon: "content_copy", desc: "Presse-papiers (voir « Copier quoi »)" },
        { id: "annotate", label: "Annoter", icon: "draw", desc: "Ouvre satty, bloquant" },
        { id: "upload", label: "Envoyer", icon: "cloud_upload", desc: "Upload vers l'hébergeur choisi" },
        { id: "ocr", label: "OCR", icon: "document_scanner", desc: "Texte reconnu → presse-papiers" },
        { id: "pin", label: "Épingler", icon: "push_pin", desc: "Garde l'image à l'écran" },
        { id: "open", label: "Ouvrir", icon: "open_in_new", desc: "Ouvre l'image" },
        { id: "notify", label: "Notifier", icon: "notifications", desc: "Notification avec actions" }
    ]

    function get(k, def) {
        const v = values[k];
        return v === undefined ? (def === undefined ? "" : def) : v;
    }
    function on(k) {
        return get(k) === "1";
    }
    function num(k, def) {
        const n = parseInt(get(k), 10);
        return isNaN(n) ? def : n;
    }
    function after() {
        return get("SHOT_AFTER").split(/\s+/).filter(t => t.length);
    }
    function task(id) {
        return tasks.find(t => t.id === id) || { id: id, label: id, icon: "help", desc: "" };
    }

    // ---- écriture ----
    property var _pending: ({})

    function set(k, v) {
        v = String(v);
        const vals = Object.assign({}, values);
        vals[k] = v;
        values = vals;
        const p = Object.assign({}, _pending);
        p[k] = v;
        _pending = p;
        flush.restart();
    }
    function toggle(k) {
        set(k, on(k) ? "0" : "1");
    }
    function setAfter(list) {
        set("SHOT_AFTER", list.join(" "));
    }
    function toggleTask(id) {
        const l = after();
        const i = l.indexOf(id);
        if (i >= 0)
            l.splice(i, 1);
        else if (id === "annotate")
            l.unshift(id); // annoter d'abord : la copie prend la version annotée
        else
            l.push(id);
        setAfter(l);
    }
    function moveTask(id, d) {
        const l = after();
        const i = l.indexOf(id), j = i + d;
        if (i < 0 || j < 0 || j >= l.length)
            return;
        l[i] = l[j];
        l[j] = id;
        setAfter(l);
    }

    Timer {
        id: flush
        interval: 250
        onTriggered: {
            if (writeProc.running) {
                restart();
                return;
            }
            writeProc.command = ["python3", root.writer, root.path, JSON.stringify(root._pending)];
            root._pending = ({});
            writeProc.running = true;
        }
    }

    // ---- lecture ----
    function reload() {
        if (readProc.running)
            return;
        readProc.buf = "";
        readProc.running = true;
    }
    function reloadHistory() {
        if (histProc.running)
            return;
        histProc.buf = "";
        histProc.running = true;
    }
    function clearHistory() {
        clearProc.running = true;
    }

    // ---- actions ----
    function capture(mode) {
        Launch.app(["bash", scripts + "/quick_shot.sh", mode, "-d", "1"], "shot");
    }
    function openMenu() {
        Launch.app(["bash", scripts + "/shot_menu.sh"], "shot-menu");
    }
    function openDir() {
        Launch.app(["xdg-open", get("SHOT_DIR", home + "/Images/Screenshots")]);
    }
    function editConf() {
        Launch.app(["xdg-open", path]);
    }

    FileView {
        path: root.path
        watchChanges: true
        onFileChanged: root.reload()
        onLoaded: root.reload()
        onLoadFailed: initProc.running = true
    }
    FileView {
        path: root.histPath
        watchChanges: true
        onFileChanged: root.reloadHistory()
        onLoaded: root.reloadHistory()
    }

    Process {
        id: readProc
        property string buf: ""
        command: ["bash", "-c", ". \"$1\" >/dev/null 2>&1; shift; for k; do printf '%s\\t%s\\n' \"$k\" \"${!k-}\"; done", "_", root.path].concat(root.keys)
        stdout: SplitParser {
            onRead: line => readProc.buf += line + "\n"
        }
        onExited: {
            const v = {};
            readProc.buf.split("\n").forEach(l => {
                const i = l.indexOf("\t");
                if (i > 0)
                    v[l.slice(0, i)] = l.slice(i + 1);
            });
            // une écriture en attente l'emporte sur ce qu'on vient de relire
            for (const k in root._pending)
                v[k] = root._pending[k];
            root.values = v;
            root.ready = true;
        }
    }
    Process {
        id: histProc
        property string buf: ""
        command: ["tail", "-n", "60", root.histPath]
        stdout: SplitParser {
            onRead: line => histProc.buf += line + "\n"
        }
        onExited: {
            const h = [];
            histProc.buf.split("\n").forEach(l => {
                const f = l.split("\t");
                if (f.length >= 3 && f[2].length)
                    h.unshift({ time: parseInt(f[0], 10) * 1000, mode: f[1], file: f[2], url: f[3] || "" });
            });
            root.history = h;
        }
    }
    Process { id: writeProc }
    Process {
        id: initProc
        command: ["bash", root.scripts + "/quick_shot.sh", "init"]
        onExited: root.reload()
    }
    Process {
        id: clearProc
        command: ["sh", "-c", ": > \"$1\"", "_", root.histPath]
        onExited: root.reloadHistory()
    }
}
