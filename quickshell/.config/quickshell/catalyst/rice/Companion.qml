pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io

// Compagnon de bureau : un perso nommé dans le Studio (« Silver Wolf »,
// « Teto » + œuvre « NGNL »…) que scripts/companion.py identifie, illustre
// (Safebooru, SFW) et dote d'une personnalité écrite par l'IA. Il réagit au
// bureau (musique, vocal, notifs, charge, heure) avec des répliques en cache
// et discute via le panneau « companion ».
Singleton {
    id: root

    readonly property string script: Quickshell.env("HOME") + "/.config/quickshell/catalyst/scripts/companion.py"
    readonly property string cfgPath: Quickshell.env("HOME") + "/.config/quickshell/catalyst/companion.json"
    readonly property string cacheDir: Quickshell.env("HOME") + "/.local/share/catalyst/companion"

    // ---- réglages (companion.json) ----
    property string name: ""
    property string work: ""
    property string provider: "claude"      // claude | ollama
    property string model: "haiku"
    property bool autoTalk: true

    // ---- perso chargé ----
    property string slug: ""
    property var persona: null
    property var images: []
    readonly property bool ready: persona !== null
    readonly property string displayName: persona ? persona.name : (name || "Compagnon")
    readonly property color accent: persona && /^#[0-9a-fA-F]{6}$/.test(persona.accent || "") ? persona.accent : Theme.accent

    // ---- état ----
    property bool summoning: false
    property string step: ""
    property string error: ""
    property bool thinking: false
    property var history: []            // [{role: "user"|"bot", text}]
    property string line: ""            // dernière réplique (bulle du widget)
    property int lineSeq: 0
    property int imageIndex: 0

    signal spoke(string text)

    // ---------------------------------------------------------------- API --

    function setCfg(o) {
        if (o.name !== undefined) name = o.name;
        if (o.work !== undefined) work = o.work;
        if (o.provider !== undefined) provider = o.provider;
        if (o.model !== undefined) model = o.model;
        if (o.autoTalk !== undefined) autoTalk = o.autoTalk;
        saveCfg();
    }

    function summon() {
        if (summoning || !name.trim().length)
            return;
        summoning = true;
        error = "";
        step = "Invocation…";
        summonProc.command = ["python3", "-u", script, "summon", name.trim(), work.trim(), provider, model];
        summonProc.running = true;
    }

    function speak(text) {
        if (!text)
            return;
        line = text;
        lineSeq++;
        spoke(text);
    }

    // réplique en cache : idle, hover, poke, music, voice, notif, busy, night, morning
    function react(kind, vars) {
        if (!persona || !persona.lines)
            return;
        const pool = persona.lines[kind] || persona.lines.idle || [];
        if (!pool.length)
            return;
        let t = pool[Math.floor(Math.random() * pool.length)];
        for (const k in (vars || {}))
            t = t.split("{" + k + "}").join(vars[k]);
        speak(t);
    }

    function nextImage() {
        if (images.length > 1)
            imageIndex = (imageIndex + 1) % images.length;
    }

    function context() {
        const parts = [];
        const d = new Date();
        parts.push("il est " + d.getHours() + "h" + String(d.getMinutes()).padStart(2, "0"));
        if (Players.has && Players.title.length)
            parts.push((Players.playing ? "il écoute " : "musique en pause : ") + Players.title + (Players.artist.length ? " de " + Players.artist : ""));
        if (Voice.live && Voice.current)
            parts.push("il est en vocal " + Voice.current.label + " dans « " + Voice.current.channel + " » avec " + Voice.members.length + " personne(s)");
        const cpu = Number(SysInfo.cpu) || 0;
        if (cpu > 0.7)
            parts.push("son CPU est à " + Math.round(cpu * 100) + " %");
        return parts.join(" ; ");
    }

    function chat(text) {
        const t = (text || "").trim();
        if (!t.length || thinking || !ready)
            return;
        history = history.concat([{ role: "user", text: t }]);
        thinking = true;
        chatProc.payload = JSON.stringify({ slug: slug, history: history.slice(0, -1).slice(-16), message: t, context: context() });
        chatProc.command = ["python3", "-u", script, "chat", provider, model];
        chatProc.running = true;
    }

    function clearHistory() {
        history = [];
        saveHistory();
    }

    // ------------------------------------------------------- persistance --

    function shq(s) { return "'" + String(s).replace(/'/g, "'\\''") + "'"; }

    function writeFile(path, text) {
        // écriture atomique : le FileView ne lit jamais un fichier à moitié écrit
        writer.command = ["bash", "-c", "mkdir -p \"$(dirname " + shq(path) + ")\" && cat > " + shq(path + ".tmp") + " << 'CATALYST_EOF'\n" + text + "\nCATALYST_EOF\nmv " + shq(path + ".tmp") + " " + shq(path)];
        writer.running = true;
    }

    function saveCfg() {
        writeFile(cfgPath, JSON.stringify({ name: name, work: work, provider: provider, model: model, autoTalk: autoTalk, slug: slug }, null, 2));
    }

    function saveHistory() {
        if (slug.length)
            histWriter.command = ["bash", "-c", "cat > " + shq(cacheDir + "/" + slug + "/history.json") + " << 'CATALYST_EOF'\n" + JSON.stringify(history.slice(-60)) + "\nCATALYST_EOF"];
        if (slug.length)
            histWriter.running = true;
    }

    function load(card) {
        slug = card.slug;
        persona = card.persona;
        images = (card.images || []).map(p => "file://" + p);
        imageIndex = 0;
        histView.path = cacheDir + "/" + slug + "/history.json";
    }

    FileView {
        path: root.cfgPath
        onLoaded: {
            try {
                const o = JSON.parse(text());
                root.name = o.name || "";
                root.work = o.work || "";
                root.provider = o.provider || "claude";
                root.model = o.model || "haiku";
                root.autoTalk = o.autoTalk !== false;
                if (o.slug) {
                    root.slug = o.slug;
                    showProc.command = ["python3", root.script, "show", o.slug];
                    showProc.running = true;
                }
            } catch (e) {
            }
        }
    }

    FileView {
        id: histView
        onLoaded: {
            try {
                root.history = JSON.parse(text()) || [];
            } catch (e) {
                root.history = [];
            }
        }
        onLoadFailed: root.history = []
    }

    Process { id: writer }
    Process { id: histWriter }

    Process {
        id: showProc
        stdout: SplitParser {
            onRead: l => {
                try {
                    const o = JSON.parse(l);
                    if (o.ok)
                        root.load(o);
                } catch (e) {
                }
            }
        }
    }

    Process {
        id: summonProc
        stdout: SplitParser {
            onRead: l => {
                let o;
                try {
                    o = JSON.parse(l);
                } catch (e) {
                    return;
                }
                if (o.step) {
                    root.step = o.step;
                } else if (o.ok) {
                    root.load(o);
                    root.history = [];
                    root.saveCfg();
                    root.step = "";
                    root.speak(o.persona.greeting || "");
                } else {
                    root.error = o.error || "échec de l'invocation";
                }
            }
        }
        onExited: root.summoning = false
    }

    Process {
        id: chatProc
        property string payload: ""
        stdinEnabled: true
        onStarted: {
            write(payload);
            stdinEnabled = false;
        }
        stdout: SplitParser {
            onRead: l => {
                try {
                    const o = JSON.parse(l);
                    const text = o.ok ? o.text : "… (" + (o.error || "pas de réponse") + ")";
                    root.history = root.history.concat([{ role: "bot", text: text }]);
                    if (o.ok)
                        root.speak(text);
                    root.saveHistory();
                } catch (e) {
                }
            }
        }
        onExited: {
            root.thinking = false;
            stdinEnabled = true;
        }
    }

    // qs ipc -p … call companion summon "Teto" "NGNL" | say "texte" | react poke | status
    IpcHandler {
        target: "companion"

        function summon(name: string, work: string): string {
            root.setCfg({ name: name, work: work });
            root.summon();
            if (!WidgetStore.items.some(w => w.type === "companion"))
                WidgetStore.add("companion", PanelService.outputName);
            return "invocation de " + name;
        }
        function say(text: string): string {
            root.speak(text);
            return "ok";
        }
        function react(kind: string): string {
            root.react(kind, { title: Players.title });
            return root.line;
        }
        function status(): string {
            return root.ready ? root.displayName + " (" + root.persona.work + "), " + root.images.length + " image(s), IA " + root.provider + "/" + root.model : (root.summoning ? root.step : "aucun perso");
        }
    }

    // --------------------------------------------------- réactions bureau --

    property string _lastTitle: ""
    property bool _wasLive: false
    property int _lastNotifs: 0
    property bool _wasBusy: false
    property int _lastSaid: 0

    // évite la logorrhée : une réaction spontanée toutes les 40 s au plus
    function spontaneous(kind, vars) {
        if (!autoTalk || !ready)
            return;
        const now = Date.now();
        if (now - _lastSaid < 40000)
            return;
        _lastSaid = now;
        react(kind, vars);
    }

    Connections {
        target: Players
        function onTitleChanged() {
            if (Players.playing && Players.title.length && Players.title !== root._lastTitle) {
                root._lastTitle = Players.title;
                if (Math.random() < 0.5)
                    root.spontaneous("music", { title: Players.title });
            }
        }
    }

    Connections {
        target: Voice
        function onLiveChanged() {
            if (Voice.live && !root._wasLive)
                root.spontaneous("voice", {});
            root._wasLive = Voice.live;
        }
    }

    Connections {
        target: Notifs
        function onCountChanged() {
            if (Notifs.count > root._lastNotifs && Math.random() < 0.35)
                root.spontaneous("notif", {});
            root._lastNotifs = Notifs.count;
        }
    }

    Timer {
        interval: 20000
        running: root.ready && root.autoTalk
        repeat: true
        onTriggered: {
            const busy = (Number(SysInfo.cpu) || 0) > 0.85;
            if (busy && !root._wasBusy)
                root.spontaneous("busy", {});
            root._wasBusy = busy;
        }
    }

    Timer {
        interval: 90000
        running: root.ready && root.autoTalk
        repeat: true
        onTriggered: {
            if (Math.random() > 0.4)
                return;
            const h = new Date().getHours();
            root.spontaneous(h >= 0 && h < 5 ? "night" : (h >= 6 && h < 10 ? "morning" : "idle"), {});
        }
    }

    // l'illustration change de temps en temps
    Timer {
        interval: 240000
        running: root.images.length > 1
        repeat: true
        onTriggered: root.nextImage()
    }
}
