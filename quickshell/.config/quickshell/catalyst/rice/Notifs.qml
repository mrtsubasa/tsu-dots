pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Services.Notifications

Singleton {
    id: root

    property bool dnd: false
    property var items: []
    property var times: []
    property var life: []
    property var leftMs: []
    property var held: []
    property int tick: 0
    readonly property int lifeMs: 6000
    property int popupGen: 0
    readonly property int count: items.length
    readonly property int popupCount: {
        items;
        popupGen;
        return root.countPopups();
    }
    readonly property int unread: popupCount

    function countPopups() {
        const cur = items;
        let n = 0;
        for (let i = 0; i < cur.length; i++) {
            if (cur[i] && cur[i].popup)
                n++;
        }
        return n;
    }

    function popupAt(i) {
        const cur = items;
        let k = 0;
        for (let j = 0; j < cur.length; j++) {
            if (cur[j] && cur[j].popup) {
                if (k === i)
                    return cur[j];
                k++;
            }
        }
        return null;
    }

    function itemAt(i) {
        const cur = items;
        if (i < 0 || i >= cur.length)
            return null;
        return cur[i];
    }

    function recentAt(i) {
        const cur = items;
        const idx = cur.length - 1 - i;
        if (idx < 0 || idx >= cur.length)
            return null;
        return cur[idx];
    }

    function toggleDnd() {
        dnd = !dnd;
        if (dnd)
            clearPopups();
    }

    function clearPopups() {
        const cur = items;
        for (let i = 0; i < cur.length; i++) {
            if (cur[i] && cur[i].popup)
                cur[i].popup = false;
        }
        held = [];
        popupGen++;
    }

    function hold(n) {
        if (!n || held.indexOf(n) >= 0)
            return;
        held = held.concat([n]);
    }

    function release(n) {
        held = held.filter(x => x !== n);
    }

    function hasInvoke(n) {
        return !!(n && n.actions && n.actions.length > 0);
    }

    function lifeFor(n) {
        const base = hasInvoke(n) ? 12000 : 6500;
        // durée réglable (Studio → Interface), base calée sur 6 s
        return Math.round(base * ShellCfg.notifDuration / 6);
    }

    function remain(n) {
        tick;
        const i = items.indexOf(n);
        if (i < 0 || !life[i])
            return 0;
        return Math.max(0, leftMs[i] / life[i]);
    }

    function toUrl(src) {
        if (!src || !String(src).length)
            return "";
        const s = String(src);
        if (s.startsWith("file://") || s.startsWith("image://") || s.startsWith("http"))
            return s;
        if (s.startsWith("/"))
            return "file://" + s;
        // nom d'icône de thème : "" si absente (sinon Qt affiche son damier
        // magenta « introuvable » comme une image chargée)
        return Quickshell.iconPath(s, true);
    }

    // clé de surcharge d'icône pour une notif (desktopEntry sinon nom d'app)
    function iconKey(n) {
        if (!n)
            return "";
        return String(n.desktopEntry || n.appName || "").toLowerCase().trim();
    }
    function iconName(n) {
        if (!n)
            return "";
        // 1) surcharge utilisateur (Studio → Icônes d'applications)
        const ov = ShellCfg.appIconFor(iconKey(n));
        if (ov)
            return ov;
        // 2) ce que l'app a fourni
        if (n.appIcon)
            return n.appIcon;
        if (n.desktopEntry)
            return n.desktopEntry;
        // 3) repli : deviner un nom d'icône de thème depuis le nom d'app
        return String(n.appName || "").toLowerCase().replace(/\s+/g, "-");
    }

    function imageUrl(n) {
        if (!n)
            return "";
        return toUrl(n.image || "");
    }

    // --- fichier associé à une notif (capture, téléchargement…) --------------
    function _expand(p) {
        let s = String(p || "");
        if (s.startsWith("file://"))
            s = s.slice(7);
        if (s.startsWith("~"))
            s = Quickshell.env("HOME") + s.slice(1);
        return s;
    }
    function isFilePath(p) {
        const s = String(p || "");
        return s.startsWith("/") || s.startsWith("~") || s.startsWith("file://");
    }
    function isImagePath(p) {
        return /\.(png|jpe?g|gif|webp|bmp|avif)$/i.test(String(p || ""));
    }
    // meilleur chemin de fichier pour la notif : hint image, icône-chemin, ou
    // chemin trouvé dans le corps (ex. « Saved: ~/Images/… »)
    function fileOf(n) {
        if (!n)
            return "";
        if (isFilePath(n.image))
            return _expand(n.image);
        if (isFilePath(n.appIcon))
            return _expand(n.appIcon);
        const m = String(n.body || "").match(/(~|\/)[^\s"'<>]+\.[A-Za-z0-9]{1,6}/);
        return m ? _expand(m[0]) : "";
    }
    function openPath(p) {
        const s = _expand(p);
        if (s.length)
            Launch.app(["xdg-open", s]);
    }
    function openDir(p) {
        const s = _expand(p);
        if (s.length)
            Launch.app(["xdg-open", s.replace(/\/[^\/]*$/, "") || "/"]);
    }

    // icône de repli (symbole Material) quand l'app n'a pas d'icône résoluble
    function fallbackIcon(n) {
        if (!n)
            return "notifications";
        const t = (String(n.appName || "") + " " + String(n.summary || "") + " " + String(n.body || "")).toLowerCase();
        if (/screenshot|capture|grim|slurp/.test(t)) return "screenshot_monitor";
        if (/download|télécharg|saved|enregistr/.test(t)) return "download";
        if (/update|upgrade|mise à jour|reboot/.test(t)) return "system_update_alt";
        if (/volume|audio|son\b|micro|mute/.test(t)) return "volume_up";
        if (/batter|charge/.test(t)) return "battery_full";
        if (/wifi|réseau|network|ethernet|vpn/.test(t)) return "wifi";
        if (/message|discord|mail|chat|dm\b/.test(t)) return "chat";
        if (/music|spotify|lecture|track|now playing/.test(t)) return "music_note";
        if (/error|erreur|échec|failed|critical/.test(t)) return "error";
        return "notifications";
    }

    function urgencyColor(n) {
        if (!n)
            return Theme.primary;
        const u = n.urgency;
        const s = ("" + u).toLowerCase();
        if (s.indexOf("crit") >= 0 || u === 2)
            return Theme.error;
        if (s.indexOf("low") >= 0 || u === 0)
            return Theme.inkMuted;
        return Theme.primary;
    }

    function actionLabel(a) {
        if (!a)
            return "Ouvrir";
        const t = a.text || "";
        if (t.length)
            return t;
        const id = (a.identifier || "").toLowerCase();
        if (id === "default" || id === "activate")
            return "Ouvrir";
        return id.length ? id : "Ouvrir";
    }

    function visibleActions(n) {
        if (!n || !n.actions)
            return [];
        const acts = n.actions;
        const out = [];
        for (let i = 0; i < acts.length; i++) {
            const a = acts[i];
            if (!a)
                continue;
            const id = (a.identifier || "").toLowerCase();
            const text = a.text || "";
            if ((id === "default" || id === "activate") && text === "") {
                out.push(a);
                continue;
            }
            if (text !== "")
                out.push(a);
        }
        if (out.length === 0 && acts.length > 0)
            out.push(acts[0]);
        return out;
    }

    function invokeDefault(n) {
        if (!n)
            return;
        const acts = n.actions || [];
        let picked = null;
        for (let i = 0; i < acts.length; i++) {
            const a = acts[i];
            if (!a)
                continue;
            if ((a.identifier || "").toLowerCase() === "default") {
                picked = a;
                break;
            }
            if (!picked)
                picked = a;
        }
        if (picked) {
            try {
                picked.invoke();
            } catch (e) {
            }
        }
        hidePopup(n);
    }

    function invokeAction(n, a) {
        if (a) {
            try {
                a.invoke();
            } catch (e) {
            }
        }
        hidePopup(n);
    }

    function hidePopup(n) {
        if (!n)
            return;
        n.popup = false;
        held = held.filter(x => x !== n);
        popupGen++;
    }

    function dropAt(i) {
        if (i < 0)
            return;
        times.splice(i, 1);
        life.splice(i, 1);
        leftMs.splice(i, 1);
    }

    function forget(n) {
        const i = items.indexOf(n);
        if (i < 0)
            return;
        dropAt(i);
        held = held.filter(x => x !== n);
        items = items.filter(x => x !== n);
        popupGen++;
    }

    function dismiss(n) {
        if (!n)
            return;
        try {
            n.dismiss();
        } catch (e) {
        }
        const i = items.indexOf(n);
        if (i >= 0)
            dropAt(i);
        held = held.filter(x => x !== n);
        items = items.filter(x => x !== n);
    }

    function dismissAll() {
        const cur = items.slice();
        for (let i = 0; i < cur.length; i++)
            dismiss(cur[i]);
        times = [];
        life = [];
        leftMs = [];
        held = [];
    }

    function ago(i) {
        tick;
        if (i < 0 || i >= times.length)
            return "";
        const ms = Date.now() - times[i];
        const m = Math.floor(ms / 60000);
        if (m < 1)
            return "à l'instant";
        if (m < 60)
            return m + " min";
        const h = Math.floor(m / 60);
        if (h < 24)
            return h + " h";
        return Math.floor(h / 24) + " j";
    }

    NotificationServer {
        id: server
        keepOnReload: true
        actionsSupported: true
        actionIconsSupported: true
        bodyMarkupSupported: true
        bodyHyperlinksSupported: true
        bodyImagesSupported: true
        imageSupported: true
        persistenceSupported: true

        onNotification: n => {
            n.tracked = true;
            // fermée par l'application (ou expirée côté serveur) : l'objet va
            // être détruit — on le retire tout de suite de toutes les listes,
            // sinon une vue qui se reconstruit lirait un objet détruit (crash)
            n.closed.connect(() => root.forget(n));
            n.popup = !root.dnd;
            const ms = root.lifeFor(n);
            root.times = root.times.concat([Date.now()]);
            root.life = root.life.concat([ms]);
            root.leftMs = root.leftMs.concat([ms]);
            root.items = root.items.concat([n]);
        }
    }

    Timer {
        interval: 80
        running: root.popupCount > 0
        repeat: true
        onTriggered: {
            const cur = root.items;
            let dirty = false;
            for (let i = 0; i < cur.length; i++) {
                const n = cur[i];
                if (!n || !n.popup)
                    continue;
                if (root.held.indexOf(n) >= 0)
                    continue;
                root.leftMs[i] = Math.max(0, (root.leftMs[i] || 0) - 80);
                if (root.leftMs[i] <= 0) {
                    n.popup = false;
                    dirty = true;
                }
            }
            root.tick++;
            if (dirty)
                root.popupGen++;
        }
    }
}
