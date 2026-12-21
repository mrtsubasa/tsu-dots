pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io

// Réglages clavier : disposition XKB, variante, options et répétition.
// Compositor-aware — niri écrit dans keyboard.kdl (inclus par config.kdl),
// Hyprland écrit local/input.conf et applique via hyprctl.
Singleton {
    id: root

    readonly property bool hyprland: (Quickshell.env("HYPRLAND_INSTANCE_SIGNATURE") || "").length > 0
    readonly property string compName: hyprland ? "Hyprland" : "niri"

    property string layout: "us"
    property string variant: ""
    property string options: ""
    property int repeatDelay: 250
    property int repeatRate: 40
    property bool loaded: false

    readonly property var layouts: [
        { id: "us", label: "Anglais (US)" },
        { id: "fr", label: "Français (AZERTY)" },
        { id: "be", label: "Belge" },
        { id: "ca", label: "Canadien (FR)" },
        { id: "ch", label: "Suisse" },
        { id: "de", label: "Allemand" },
        { id: "es", label: "Espagnol" },
        { id: "it", label: "Italien" },
        { id: "pt", label: "Portugais" },
        { id: "br", label: "Brésilien" },
        { id: "gb", label: "Anglais (UK)" },
        { id: "nl", label: "Néerlandais" },
        { id: "pl", label: "Polonais" },
        { id: "ru", label: "Russe" },
        { id: "tr", label: "Turc" },
        { id: "se", label: "Suédois" },
        { id: "no", label: "Norvégien" },
        { id: "dk", label: "Danois" },
        { id: "fi", label: "Finnois" },
        { id: "jp", label: "Japonais" },
        { id: "kr", label: "Coréen" },
        { id: "cn", label: "Chinois" }
    ]

    readonly property var optionChips: [
        { id: "grp:alt_shift_toggle", label: "Alt+Maj pour changer de disposition" },
        { id: "grp:win_space_toggle", label: "Super+Espace pour changer" },
        { id: "compose:caps", label: "Compose sur Verr. Maj" },
        { id: "caps:escape", label: "Échap = Verr. Maj" },
        { id: "caps:swapescape", label: "Inverser Échap / Verr. Maj" },
        { id: "ctrl:nocaps", label: "Verr. Maj = Ctrl" },
        { id: "numpad:mac", label: "Pavé numérique façon Mac" }
    ]

    function layoutLabel(id) {
        const l = layouts.find(x => x.id === id);
        return l ? l.label : id;
    }

    function optionList() {
        return String(options).split(",").map(s => s.trim()).filter(s => s.length);
    }
    function hasOption(id) {
        return optionList().indexOf(id) >= 0;
    }
    function toggleOption(id, on) {
        const set = optionList().filter(x => x !== id);
        if (on)
            set.push(id);
        setOption(set.join(","));
    }

    function setLayout(id) {
        layout = String(id || "us");
        save();
    }
    function setVariant(v) {
        variant = String(v || "").trim();
        save();
    }
    function setOption(v) {
        options = String(v || "").trim();
        save();
    }
    function setRepeatDelay(ms) {
        repeatDelay = Math.max(100, Math.min(800, Math.round(ms)));
        save();
    }
    function setRepeatRate(hz) {
        repeatRate = Math.max(10, Math.min(120, Math.round(hz)));
        save();
    }

    readonly property string kdlPath: Quickshell.env("HOME") + "/.config/niri/keyboard.kdl"
    readonly property string hyprPath: Quickshell.env("HOME") + "/.config/hypr/local/input.conf"

    function esc(v) {
        return String(v).replace(/["\\]/g, "");
    }

    function kdl() {
        return "// Clavier — géré par le Studio Catalyst.\n"
            + "// Inclus par config.kdl ; modifiable à la main aussi.\n"
            + "input {\n"
            + "    keyboard {\n"
            + "        xkb {\n"
            + "            layout \"" + esc(layout) + "\"\n"
            + "            variant \"" + esc(variant) + "\"\n"
            + "            options \"" + esc(options) + "\"\n"
            + "        }\n"
            + "        repeat-delay " + repeatDelay + "\n"
            + "        repeat-rate " + repeatRate + "\n"
            + "    }\n"
            + "}\n";
    }

    function hyprConf() {
        let s = "#############\n### INPUT (Studio) ###\n#############\ninput {\n";
        s += "    kb_layout = " + esc(layout) + "\n";
        if (variant.length)
            s += "    kb_variant = " + esc(variant) + "\n";
        if (options.length)
            s += "    kb_options = " + esc(options) + "\n";
        s += "    repeat_delay = " + repeatDelay + "\n";
        s += "    repeat_rate = " + repeatRate + "\n";
        s += "}\n";
        return s;
    }

    // écriture différée : évite de recharger le compositeur à chaque pixel
    // d'un glissement de curseur
    function save() {
        if (!loaded)
            return;
        debounce.restart();
    }

    function flush() {
        if (hyprland) {
            writeProc.command = ["bash", "-c", "mkdir -p \"$(dirname \"$1\")\" && cat > \"$1\" << 'EOF'\n" + hyprConf() + "EOF", "_", hyprPath];
            writeProc.running = true;
            applyProc.command = ["hyprctl", "--batch",
                "keyword input:kb_layout " + esc(layout)
                + ";keyword input:kb_variant " + esc(variant)
                + ";keyword input:kb_options " + esc(options)
                + ";keyword input:repeat_delay " + repeatDelay
                + ";keyword input:repeat_rate " + repeatRate];
            applyProc.running = true;
        } else {
            writeProc.command = ["bash", "-c", "mkdir -p \"$(dirname \"$1\")\" && cat > \"$1\" << 'EOF'\n" + kdl() + "EOF", "_", kdlPath];
            writeProc.running = true;
            reloadProc.running = true;
        }
    }

    function refresh() {
        if (hyprland)
            readHypr();
        else
            file.reload();
    }

    function parseKdl(txt) {
        const l = /\blayout\s+"([^"]*)"/.exec(txt);
        const v = /\bvariant\s+"([^"]*)"/.exec(txt);
        const o = /\boptions\s+"([^"]*)"/.exec(txt);
        const d = /\brepeat-delay\s+(\d+)/.exec(txt);
        const r = /\brepeat-rate\s+(\d+)/.exec(txt);
        if (l)
            layout = l[1] || "us";
        variant = v ? v[1] : "";
        options = o ? o[1] : "";
        if (d)
            repeatDelay = Number(d[1]) || 250;
        if (r)
            repeatRate = Number(r[1]) || 40;
        loaded = true;
    }

    property string _hyprBuf: ""
    function readHypr() {
        _hyprBuf = "";
        hyprProc.running = true;
    }
    function parseHypr(txt) {
        const get = k => {
            const m = new RegExp("^" + k + "=(.*)$", "m").exec(txt);
            return m ? m[1].trim() : null;
        };
        const l = get("kb_layout");
        if (l !== null)
            layout = l || "us";
        const v = get("kb_variant");
        if (v !== null)
            variant = v;
        const o = get("kb_options");
        if (o !== null)
            options = o;
        const d = get("repeat_delay");
        if (d !== null)
            repeatDelay = Number(d) || 250;
        const r = get("repeat_rate");
        if (r !== null)
            repeatRate = Number(r) || 40;
        loaded = true;
    }

    Component.onCompleted: refresh()

    Timer {
        id: debounce
        interval: 180
        onTriggered: root.flush()
    }

    FileView {
        id: file
        path: root.kdlPath
        watchChanges: true
        onFileChanged: reload()
        onLoaded: root.parseKdl(text())
    }

    Process {
        id: writeProc
    }
    Process {
        id: reloadProc
        command: ["niri", "msg", "action", "load-config-file"]
    }
    Process {
        id: applyProc
    }
    Process {
        id: hyprProc
        command: ["bash", "-c",
            "for k in kb_layout kb_variant kb_options repeat_delay repeat_rate; do "
            + "printf '%s=%s\\n' \"$k\" \"$(hyprctl -j getoption input:$k 2>/dev/null | jq -r '.str // .int // empty')\"; done"]
        stdout: SplitParser {
            onRead: data => root._hyprBuf += data + "\n"
        }
        onExited: {
            root.parseHypr(root._hyprBuf);
            root._hyprBuf = "";
        }
    }
}
