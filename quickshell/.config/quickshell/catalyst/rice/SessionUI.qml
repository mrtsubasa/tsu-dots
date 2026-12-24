pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io

// SessionUI — couche QML de l'écran de connexion, du verrouillage et de
// l'inactivité. Toute la logique système vit dans scripts/session-helper.py ;
// ce singleton ne fait que porter l'état, l'éditer et déclencher les actions.
Singleton {
    id: root

    readonly property string home: Quickshell.env("HOME")
    readonly property string helper: home + "/.config/quickshell/catalyst/scripts/session-helper.py"
    readonly property string py: "/usr/bin/python3"
    readonly property string cfgPath: home + "/.config/quickshell/catalyst/session.json"

    readonly property bool hyprland: (Quickshell.env("HYPRLAND_INSTANCE_SIGNATURE") || "").length > 0
    readonly property string compName: hyprland ? "Hyprland" : "niri"

    // ---------------- connexion ----------------
    property string dm: "sddm"
    property string sddmTheme: ""
    property string loginBg: ""

    // ---------------- verrouillage ----------------
    property string locker: "hyprlock"
    property string lockBg: ""
    property int lockBlurPasses: 2
    property int lockBlurSize: 5
    property real lockBrightness: 0.78
    property real lockContrast: 0.95
    property string lockFont: "Space Grotesk"
    property string lockStyle: "macos"     // hyprlock.d/<style>.conf

    // ---------------- inactivité ----------------
    property bool idleEnabled: true
    property bool idleDimEnabled: true
    property bool idleDpmsEnabled: true
    property bool idleSuspendEnabled: true
    property int idleDim: 300
    property int idleLock: 600
    property int idleDpms: 900
    property int idleSuspend: 1800

    // ---------------- détection ----------------
    property var sys: ({})
    property var dms: []
    property var sddmThemes: []
    property var lockers: []
    property string idleRunning: ""
    property bool loaded: false
    property bool busy: false
    property string message: ""

    readonly property bool canAdmin: sys.pkexec === true
    readonly property var activeDmRow: dms.find(d => d.id === dm) || null
    readonly property string idleSummary: idleEnabled
        ? ("dim " + fmtDur(idleDim) + " · verrou " + fmtDur(idleLock)
           + " · écran " + fmtDur(idleDpms) + " · veille " + fmtDur(idleSuspend))
        : "Désactivée"

    Component.onCompleted: refresh()

    function fmtDur(sec) {
        const s = Math.max(0, Math.round(sec));
        const m = Math.floor(s / 60);
        const r = s % 60;
        return m > 0 ? (m + " min" + (r ? " " + r + " s" : "")) : (s + " s");
    }

    function refresh() {
        getProc.running = true;
    }

    function snapshot() {
        return JSON.stringify({
            dm: dm,
            sddmTheme: sddmTheme,
            loginBg: loginBg,
            locker: locker,
            lockBg: lockBg,
            lockBlurPasses: lockBlurPasses,
            lockBlurSize: lockBlurSize,
            lockBrightness: lockBrightness,
            lockContrast: lockContrast,
            lockFont: lockFont,
            lockStyle: lockStyle,
            idleEnabled: idleEnabled,
            idleDimEnabled: idleDimEnabled,
            idleDpmsEnabled: idleDpmsEnabled,
            idleSuspendEnabled: idleSuspendEnabled,
            idleDim: idleDim,
            idleLock: idleLock,
            idleDpms: idleDpms,
            idleSuspend: idleSuspend
        }, null, 2);
    }

    // Enregistre un champ puis déclenche l'action qui en dépend.
    function setProp(name, value) {
        if (root[name] === undefined)
            return;
        root[name] = value;
        queueSave(null);
    }

    // Écrit session.json (debounce) puis exécute éventuellement une action.
    property var _pendingAction: null
    function queueSave(action) {
        _pendingAction = action;
        saveTimer.stop();
        if (saveProc.running) {
            saveRetry.restart();
            return;
        }
        flushSave();
    }

    function flushSave() {
        saveProc.command = ["bash", "-c",
            "mkdir -p \"$(dirname \"$1\")\" && cat > \"$1\" << 'EOF'\n" + snapshot() + "\nEOF",
            "_", cfgPath];
        saveProc.running = true;
    }

    function runAction(argv) {
        busy = true;
        message = "";
        actionProc.command = argv;
        actionProc.running = true;
    }

    function applyDm() {
        queueSave(["pkexec", py, helper, "apply-dm", dm, cfgPath]);
    }
    function applyLogin() {
        queueSave(["pkexec", py, helper, "apply-login", cfgPath]);
    }
    function applyLock() {
        queueSave([py, helper, "apply-lock", cfgPath]);
    }
    function applyIdle() {
        queueSave([py, helper, "apply-idle", cfgPath]);
    }
    function testLock() {
        queueSave([py, helper, "test-lock", cfgPath]);
    }

    function parseState(txt) {
        try {
            const d = JSON.parse(txt);
            if (!d.ok) {
                message = d.message || "Détection impossible";
                return;
            }
            const c = d.config || {};
            dm = c.dm || dm;
            sddmTheme = c.sddmTheme || sddmTheme;
            loginBg = c.loginBg || "";
            locker = c.locker || locker;
            lockBg = c.lockBg || "";
            lockBlurPasses = c.lockBlurPasses !== undefined ? Number(c.lockBlurPasses) : lockBlurPasses;
            lockBlurSize = c.lockBlurSize !== undefined ? Number(c.lockBlurSize) : lockBlurSize;
            lockBrightness = c.lockBrightness !== undefined ? Number(c.lockBrightness) : lockBrightness;
            lockContrast = c.lockContrast !== undefined ? Number(c.lockContrast) : lockContrast;
            lockFont = c.lockFont || lockFont;
            lockStyle = c.lockStyle || lockStyle;
            idleEnabled = c.idleEnabled !== false;
            idleDimEnabled = c.idleDimEnabled !== false;
            idleDpmsEnabled = c.idleDpmsEnabled !== false;
            idleSuspendEnabled = c.idleSuspendEnabled !== false;
            idleDim = Number(c.idleDim !== undefined ? c.idleDim : idleDim);
            idleLock = Number(c.idleLock !== undefined ? c.idleLock : idleLock);
            idleDpms = Number(c.idleDpms !== undefined ? c.idleDpms : idleDpms);
            idleSuspend = Number(c.idleSuspend !== undefined ? c.idleSuspend : idleSuspend);

            sys = d.system || {};
            dms = sys.dms || [];
            sddmThemes = sys.sddmThemes || [];
            lockers = sys.lockers || [];
            idleRunning = sys.idleRunning || "";
            loaded = true;
        } catch (e) {
            message = "Réponse illisible du helper";
        }
    }

    function parseResult(txt) {
        try {
            const d = JSON.parse(txt);
            message = (d.ok ? "✓ " : "✗ ") + (d.message || "");
        } catch (e) {
            if (String(txt).trim().length)
                message = String(txt).trim();
        }
    }

    Timer {
        id: saveTimer
        interval: 220
        onTriggered: {
            if (saveProc.running) {
                saveRetry.restart();
                return;
            }
            root.flushSave();
        }
    }
    Timer {
        id: saveRetry
        interval: 140
        onTriggered: {
            if (saveProc.running) {
                restart();
                return;
            }
            root.flushSave();
        }
    }

    Process {
        id: saveProc
        onExited: {
            if (root._pendingAction) {
                const a = root._pendingAction;
                root._pendingAction = null;
                root.runAction(a);
            }
        }
    }

    Process {
        id: getProc
        command: [root.py, root.helper, "get", root.cfgPath]
        stdout: StdioCollector {
            onStreamFinished: root.parseState(text)
        }
    }

    Process {
        id: actionProc
        stdout: StdioCollector {
            onStreamFinished: root.parseResult(text)
        }
        stderr: StdioCollector {
            onStreamFinished: {
                const t = String(text).trim();
                if (t.length && root.message.length === 0)
                    root.message = t;
            }
        }
        onExited: {
            root.busy = false;
            root.refresh();
        }
    }
}
