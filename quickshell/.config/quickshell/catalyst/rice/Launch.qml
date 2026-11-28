pragma Singleton
import QtQuick
import Quickshell

// Lance une application dans son propre scope systemd (app-catalyst-*.scope)
// au lieu du cgroup du shell. Sans ça, tout ce qu'ouvre Catalyst partage le
// scope de qs : quand la mémoire sature, systemd-oomd tue le scope entier
// (barre comprise) au lieu de la seule appli fautive.
Singleton {
    id: root

    property int _n: 0

    // nom lisible : premier mot de la commande (`bash -lc "zed ."` → zed)
    function _name(argv) {
        let a = String(argv[0] || "app");
        if (a === "bash" || a === "sh") {
            for (let i = 1; i < argv.length; i++) {
                const s = String(argv[i]);
                if (!s.startsWith("-")) {
                    a = s.trim().split(/\s+/)[0] || a;
                    break;
                }
            }
        }
        return a.split("/").pop().replace(/[^A-Za-z0-9_.-]/g, "_").slice(0, 32) || "app";
    }

    function wrap(argv, name) {
        _n++;
        const unit = "app-catalyst-" + (name || _name(argv)) + "-" + Date.now().toString(36) + _n;
        return ["systemd-run", "--user", "--scope", "--quiet", "--collect", "--unit=" + unit, "--"].concat(argv);
    }

    function app(argv, name) {
        Quickshell.execDetached(wrap(argv, name));
    }

    // remplace DesktopEntry.execute() (même comportement : Terminal= ignoré)
    function entry(d) {
        if (!d)
            return;
        const cmd = d.command ? Array.from(d.command) : [];
        if (!cmd.length) {
            d.execute();
            return;
        }
        // execDetached n'accepte pas la forme objet depuis JS : dossier via env -C
        const wd = d.workingDirectory || Quickshell.env("HOME");
        app(["env", "-C", wd].concat(cmd), _name([String(d.id || cmd[0]).replace(/\.desktop$/, "")]));
    }
}
