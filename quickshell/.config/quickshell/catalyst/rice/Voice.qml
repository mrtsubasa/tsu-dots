pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io

// Vocal en cours sur toutes les plateformes (Discord, Vesktop, TeamSpeak,
// Mumble, Vybe) : un seul démon scripts/voicebridge.py, lancé tant que le
// module « voice » de la barre est actif. `sources` = toutes les plateformes
// avec leur statut ; `current` = celle où l'on est en vocal (la plus peuplée).
Singleton {
    id: root

    readonly property string script: Quickshell.env("HOME") + "/.config/quickshell/catalyst/scripts/voicebridge.py"

    property var sources: []
    readonly property var liveSources: sources.filter(s => s.status === "live")
    readonly property bool live: liveSources.length > 0
    readonly property var current: {
        let best = null;
        for (const s of liveSources)
            if (!best || s.members.length > best.members.length)
                best = s;
        return best;
    }
    readonly property var members: current ? current.members : []
    readonly property var speakers: members.filter(m => m.speaking)
    readonly property bool enabled: BarCfg.on("voice")
    // une plateforme ouverte attend une action (autoriser / configurer)
    readonly property bool needsAction: sources.some(s => s.status === "auth" || s.status === "setup")

    // icône Material par plateforme
    function iconFor(id) {
        switch (id) {
        case "discord":
        case "vesktop": return "forum";
        case "ts3":
        case "ts6": return "headset_mic";
        case "mumble": return "graphic_eq";
        case "vybe": return "bubble_chart";
        default: return "mic";
        }
    }

    // initiales + teinte stable pour les plateformes sans avatar
    function initials(name) {
        const parts = String(name || "?").trim().split(/\s+/);
        const a = parts[0] ? parts[0].charAt(0) : "?";
        const b = parts.length > 1 ? parts[1].charAt(0) : "";
        return (a + b).toUpperCase();
    }
    function hue(name) {
        let h = 0;
        const s = String(name || "");
        for (let i = 0; i < s.length; i++)
            h = (h * 31 + s.charCodeAt(i)) % 360;
        return h / 360;
    }

    function auth(id) {
        if (proc.running)
            proc.write("auth " + id + "\n");
    }
    function refresh() {
        if (proc.running)
            proc.write("refresh\n");
    }

    Process {
        id: proc
        running: root.enabled
        stdinEnabled: true
        command: ["python3", "-u", root.script]
        stdout: SplitParser {
            onRead: line => {
                try {
                    root.sources = JSON.parse(line).sources || [];
                } catch (e) {
                }
            }
        }
        stderr: SplitParser {
            onRead: line => console.warn("[Voice] " + line)
        }
        onRunningChanged: {
            if (!running) {
                root.sources = [];
                if (root.enabled)
                    restart.start();
            }
        }
    }

    // qs ipc -p … call voice status | auth discord
    IpcHandler {
        target: "voice"

        function status(): string {
            return root.sources.map(s => s.id + " " + s.status + (s.status === "live" ? " " + s.channel + " (" + s.members.length + ")" : " — " + s.hint)).join("\n");
        }
        function auth(id: string): string {
            root.auth(id);
            return "ok";
        }
    }

    // le démon a planté : on le relance sans boucler trop vite
    Timer {
        id: restart
        interval: 4000
        onTriggered: if (root.enabled && !proc.running) proc.running = true
    }
}
