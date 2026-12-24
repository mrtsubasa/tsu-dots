#!/usr/bin/env python3
# Tsubasa Catalyst — session helper.
#
# Couche système du Studio pour l'écran de connexion, l'écran de verrouillage
# et l'inactivité. Lit/écrit ~/.config/quickshell/catalyst/session.json.
#
# Commandes (lues par rice/SessionUI.qml) :
#   get <cfg>                     état + détection (JSON)
#   apply-dm <dm> <cfg>           bascule du gestionnaire de connexion (root)
#   apply-login <cfg>             thème/fond SDDM + fond GDM (root)
#   apply-lock <cfg>              patche hyprlock/swaylock (user)
#   apply-idle <cfg>              (re)génère idle-run.sh + patche niri (user)
#   test-lock <cfg>               lance le verrou immédiatement (user)
#
# L'interface n'appelle jamais systemctl/pkexec directement : tout passe ici.

import json
import os
import re
import shutil
import subprocess
import sys

HOME = os.environ.get("HOME") or os.path.expanduser("~")
QS = HOME + "/.config/quickshell/catalyst"
DEFAULT_CFG = QS + "/session.json"

DEFAULTS = {
    # connexion
    "dm": "",
    "sddmTheme": "",
    "loginBg": "",
    # verrouillage
    "locker": "hyprlock",
    "lockBg": "",
    "lockBlurPasses": 2,
    "lockBlurSize": 5,
    "lockBrightness": 0.78,
    "lockContrast": 0.95,
    "lockFont": "Space Grotesk",
    "lockStyle": "macos",
    # inactivité
    "idleEnabled": True,
    "idleDimEnabled": True,
    "idleDpmsEnabled": True,
    "idleSuspendEnabled": True,
    "idleDim": 300,
    "idleLock": 600,
    "idleDpms": 900,
    "idleSuspend": 1800,
}

DM_CANDIDATES = [
    ("sddm", "SDDM"),
    ("gdm", "GDM"),
    ("greetd", "greetd"),
    ("lightdm", "LightDM"),
]
DM_DIRS = ["/usr/lib/systemd/system", "/etc/systemd/system", "/lib/systemd/system"]
LOCKER_CANDIDATES = ["hyprlock", "swaylock", "gtklock", "i3lock"]
SDDM_THEME_DIRS = [
    "/usr/share/sddm/themes",
    "/usr/local/share/sddm/themes",
    HOME + "/.local/share/sddm/themes",
]


def out(obj):
    print(json.dumps(obj, ensure_ascii=False))


def load_cfg(path):
    cfg = dict(DEFAULTS)
    try:
        with open(path, "r", encoding="utf-8") as fh:
            data = json.load(fh)
        if isinstance(data, dict):
            for k in DEFAULTS:
                if k in data:
                    cfg[k] = data[k]
    except Exception:
        pass
    return cfg


def write_json(path, cfg):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    tmp = path + ".tmp"
    with open(tmp, "w", encoding="utf-8") as fh:
        json.dump(cfg, fh, indent=2, ensure_ascii=False)
        fh.write("\n")
    os.replace(tmp, path)
    # sous pkexec le helper tourne en root : rendre le fichier à l'utilisateur
    if os.geteuid() == 0 and os.environ.get("PKEXEC_UID"):
        try:
            uid = int(os.environ["PKEXEC_UID"])
            os.chown(path, uid, -1)
        except Exception:
            pass


def run(argv, timeout=20):
    try:
        p = subprocess.run(argv, capture_output=True, text=True, timeout=timeout)
        return p.returncode, (p.stdout or "").strip(), (p.stderr or "").strip()
    except Exception as exc:  # noqa: BLE001
        return 1, "", str(exc)


def which(binary):
    return shutil.which(binary) is not None


def unit_exists(name):
    return any(os.path.exists(os.path.join(d, name + ".service")) for d in DM_DIRS)


def active_dm():
    p = "/etc/systemd/system/display-manager.service"
    try:
        if os.path.islink(p):
            return os.path.basename(os.readlink(p)).replace(".service", "")
        if os.path.exists(p):
            txt = open(p, "r", encoding="utf-8", errors="ignore").read()
            for d in DM_CANDIDATES:
                if d[0] in txt:
                    return d[0]
    except Exception:
        pass
    return ""


def dm_enabled(name):
    rc, so, _ = run(["systemctl", "is-enabled", name + ".service"])
    return rc == 0 and so.strip() == "enabled"


def idle_running():
    for name in ("hypridle", "swayidle"):
        rc, _, _ = run(["pgrep", "-x", name])
        if rc == 0:
            return name
    return ""


def sddm_themes():
    found = []
    for d in SDDM_THEME_DIRS:
        try:
            for name in sorted(os.listdir(d)):
                if os.path.isdir(os.path.join(d, name)) and name not in found:
                    found.append(name)
        except Exception:
            pass
    return found


def niri_config():
    p = HOME + "/.config/niri/config.kdl"
    return p if os.path.exists(p) else ""


def system_rows(cfg):
    cur = active_dm()
    dms = []
    for ident, label in DM_CANDIDATES:
        if not unit_exists(ident):
            continue
        dms.append({
            "id": ident,
            "label": label,
            "installed": True,
            "enabled": dm_enabled(ident),
            "active": ident == cur,
        })
    lockers = [{"id": n, "installed": which(n)} for n in LOCKER_CANDIDATES]
    return {
        "dm": cur,
        "dms": dms,
        "sddmThemes": sddm_themes(),
        "lockers": lockers,
        "idleRunning": idle_running(),
        "niriConfig": niri_config(),
        "hyprland": bool(os.environ.get("HYPRLAND_INSTANCE_SIGNATURE")),
        "brightnessctl": which("brightnessctl"),
        "dconf": which("dconf"),
        "pkexec": which("pkexec"),
    }


# ---------------------------------------------------------------------------
# Écran de connexion
# ---------------------------------------------------------------------------
def apply_dm(name, cfg):
    if os.geteuid() != 0:
        return False, "Commande réservée au compte root (via pkexec)."
    if name not in [x[0] for x in DM_CANDIDATES]:
        return False, "Gestionnaire inconnu : %s" % name
    if not unit_exists(name):
        return False, "Le service %s.service n'est pas installé." % name
    for ident, _ in DM_CANDIDATES:
        if ident != name and unit_exists(ident) and dm_enabled(ident):
            run(["systemctl", "disable", ident + ".service"])
    rc, _, err = run(["systemctl", "enable", name + ".service"])
    if rc != 0:
        return False, "activation de %s impossible : %s" % (name, err)
    cfg["dm"] = name
    return True, ("%s activé. La session actuelle reste intacte ; "
                  "le changement prend effet au prochain redémarrage." % name)


def apply_login(cfg):
    if os.geteuid() != 0:
        return False, "Commande réservée au compte root (via pkexec)."
    msgs = []
    dm = cfg.get("dm") or active_dm() or "sddm"
    theme = (cfg.get("sddmTheme") or "").strip()

    # --- SDDM ---
    if dm == "sddm":
        target = "/usr/share/sddm/themes/" + theme if theme else ""
        bg = (cfg.get("loginBg") or "").strip()
        if theme and bg and os.path.isfile(bg):
            try:
                dest = os.path.join(target, "background" + os.path.splitext(bg)[1])
                shutil.copyfile(bg, dest)
                conf = os.path.join(target, "theme.conf")
                if os.path.isfile(conf):
                    txt = open(conf, "r", encoding="utf-8", errors="ignore").read()
                    line = 'background="%s"' % dest
                    if re.search(r"(?mi)^\s*background\s*=.*$", txt):
                        txt = re.sub(r"(?mi)^\s*background\s*=.*$", line, txt, count=1)
                    else:
                        txt += "\n" + line + "\n"
                    with open(conf, "w", encoding="utf-8") as fh:
                        fh.write(txt)
                msgs.append("fond SDDM appliqué")
            except Exception as exc:  # noqa: BLE001
                msgs.append("fond SDDM ignoré (%s)" % exc)
        if theme:
            try:
                os.makedirs("/etc/sddm.conf.d", exist_ok=True)
                with open("/etc/sddm.conf.d/20-catalyst-login.conf", "w", encoding="utf-8") as fh:
                    fh.write("[Theme]\nCurrent=%s\n" % theme)
                msgs.append("thème SDDM = %s" % theme)
            except Exception as exc:  # noqa: BLE001
                return False, "écriture sddm.conf.d impossible : %s" % exc

    # --- GDM (fond uniquement : le thème du greeter n'est pas extensible) ---
    bg = (cfg.get("loginBg") or "").strip()
    if dm == "gdm" and bg and os.path.isfile(bg):
        try:
            os.makedirs("/etc/dconf/db/gdm.d", exist_ok=True)
            uri = "file://" + bg
            with open("/etc/dconf/db/gdm.d/01-catalyst-login", "w", encoding="utf-8") as fh:
                fh.write("[org/gnome/desktop/background]\n")
                fh.write("picture-uri='%s'\n" % uri)
                fh.write("picture-uri-dark='%s'\n" % uri)
                fh.write("picture-options='zoom'\n")
            run(["dconf", "update"], timeout=30)
            msgs.append("fond GDM appliqué")
        except Exception as exc:  # noqa: BLE001
            msgs.append("fond GDM ignoré (%s)" % exc)

    if not msgs:
        return True, "Rien à appliquer (choisissez un thème ou un fond)."
    return True, "Connexion : " + ", ".join(msgs) + "."


# ---------------------------------------------------------------------------
# Écran de verrouillage
# ---------------------------------------------------------------------------
def patch_hyprlock(cfg):
    path = HOME + "/.config/hypr/hyprlock.conf"
    if not os.path.isfile(path):
        return False, "hyprlock.conf introuvable."
    with open(path, "r", encoding="utf-8") as fh:
        lines = fh.readlines()

    bg_path = (cfg.get("lockBg") or "").strip()
    blur_passes = int(cfg.get("lockBlurPasses", 2))
    blur_size = int(cfg.get("lockBlurSize", 5))
    brightness = float(cfg.get("lockBrightness", 0.78))
    contrast = float(cfg.get("lockContrast", 0.95))
    font = (cfg.get("lockFont") or "").strip()

    in_bg = False
    seen = set()
    for i, raw in enumerate(lines):
        s = raw.strip()
        if re.match(r"^background\s*\{", s):
            in_bg = True
            continue
        if in_bg and s == "}":
            in_bg = False
            continue
        if in_bg:
            m = re.match(r"^(\s*)path\s*=.*$", raw)
            if m:
                lines[i] = "%spath = %s\n" % (m.group(1), bg_path if bg_path and os.path.isfile(bg_path) else "$bg")
                seen.add("path")
                continue
            m = re.match(r"^(\s*)blur_passes\s*=.*$", raw)
            if m:
                lines[i] = "%sblur_passes = %d\n" % (m.group(1), blur_passes)
                continue
            m = re.match(r"^(\s*)blur_size\s*=.*$", raw)
            if m:
                lines[i] = "%sblur_size = %d\n" % (m.group(1), blur_size)
                continue
            m = re.match(r"^(\s*)brightness\s*=.*$", raw)
            if m:
                lines[i] = "%sbrightness = %.2f\n" % (m.group(1), brightness)
                continue
            m = re.match(r"^(\s*)contrast\s*=.*$", raw)
            if m:
                lines[i] = "%scontrast = %.2f\n" % (m.group(1), contrast)
                continue
        if font:
            m = re.match(r"^(\s*\$display\s*=).*$", raw)
            if m:
                lines[i] = "%s %s\n" % (m.group(1).rstrip(), font)

    backup = path + ".bak-sessionui"
    if not os.path.exists(backup):
        shutil.copyfile(path, backup)
    with open(path, "w", encoding="utf-8") as fh:
        fh.writelines(lines)

    # disposition : hyprlock.d/current.conf pointe vers le style choisi
    style = re.sub(r"[^a-z0-9_-]", "", (cfg.get("lockStyle") or "macos").lower())
    styles = os.path.join(os.path.dirname(path), "hyprlock.d")
    if os.path.isfile(os.path.join(styles, style + ".conf")):
        link = os.path.join(styles, "current.conf")
        tmp = link + ".tmp"
        if os.path.lexists(tmp):
            os.remove(tmp)
        os.symlink(style + ".conf", tmp)
        os.replace(tmp, link)
    return True, "hyprlock.conf mis à jour (style %s)." % style


def write_swaylock(cfg):
    cfgdir = HOME + "/.config/swaylock"
    os.makedirs(cfgdir, exist_ok=True)
    path = os.path.join(cfgdir, "config")
    bg = (cfg.get("lockBg") or "").strip()
    font = (cfg.get("lockFont") or "").strip()
    body = []
    if bg and os.path.isfile(bg):
        body.append("image=%s" % bg)
    else:
        body.append("color=1a1a1fE6")
    body.append("blur_radius=%d" % (int(cfg.get("lockBlurSize", 5)) * 4))
    body.append("effect-blur=7x5")
    body.append("font=%s" % (font or "Inter"))
    body.append("show-failed-attempts")
    body.append("clock")
    body.append("indicator")
    with open(path, "w", encoding="utf-8") as fh:
        fh.write("\n".join(body) + "\n")
    return True, "swaylock configuré."


def apply_lock(cfg):
    if os.geteuid() == 0:
        return False, "À lancer en tant qu'utilisateur (pas root)."
    locker = cfg.get("locker") or "hyprlock"
    msgs = []
    if locker == "hyprlock":
        ok, msg = patch_hyprlock(cfg)
        msgs.append(msg)
        if not ok:
            return False, msg
    elif locker == "swaylock":
        ok, msg = write_swaylock(cfg)
        msgs.append(msg)
    else:
        msgs.append("%s sélectionné (aucune personnalisation poussée)." % locker)
    return True, " ".join(msgs)


# ---------------------------------------------------------------------------
# Inactivité
# ---------------------------------------------------------------------------
IDLE_SCRIPT = HOME + "/.config/quickshell/catalyst/scripts/idle-run.sh"
DPMS = HOME + "/.config/niri/scripts/idle-dpms.sh"


def idle_script(cfg):
    locker = cfg.get("locker") or "hyprlock"
    if locker == "swaylock":
        lock_cmd = "pidof swaylock >/dev/null || swaylock -f"
    elif locker == "hyprlock":
        lock_cmd = "pidof hyprlock >/dev/null || hyprlock"
    else:
        lock_cmd = "pidof %s >/dev/null || %s" % (locker, locker)

    dim = int(cfg.get("idleDim", 300))
    lock = int(cfg.get("idleLock", 600))
    dpms = int(cfg.get("idleDpms", 900))
    susp = int(cfg.get("idleSuspend", 1800))

    args = []
    if cfg.get("idleDimEnabled", True):
        args.append("timeout %d 'brightnessctl -s set 10%%' resume 'brightnessctl -r'" % dim)
    args.append("timeout %d \"%s\"" % (lock, lock_cmd))
    if cfg.get("idleDpmsEnabled", True):
        args.append("timeout %d '%s off' resume '%s on'" % (dpms, DPMS, DPMS))
    if cfg.get("idleSuspendEnabled", True):
        args.append("timeout %d 'systemctl suspend'" % susp)
    args.append("before-sleep \"%s\"" % lock_cmd)

    body = " \\\n  ".join(args)
    return (
        "#!/bin/bash\n"
        "# Généré par le Studio Catalyst (session-helper.py). Ne pas éditer à la main.\n"
        "pkill -x hypridle 2>/dev/null\n"
        "pkill -x swayidle 2>/dev/null\n"
        "sleep 0.2\n"
        "exec swayidle -w \\\n  " + body + "\n"
    )


def patch_niri(path):
    if not path or not os.path.isfile(path):
        return False, "config.kdl niri introuvable."
    with open(path, "r", encoding="utf-8") as fh:
        txt = fh.read()
    new_line = ('spawn-at-startup "sh" "-c" '
                '"$HOME/.config/quickshell/catalyst/scripts/idle-run.sh"')
    pat = re.compile(r'(?m)^\s*spawn-at-startup\s+"hypridle"\s*$')
    pat_idle = re.compile(r'(?m)^\s*spawn-at-startup\s+"sh"\s+"-c"\s+'
                          r'"\$HOME/\.config/quickshell/catalyst/scripts/idle-run\.sh"\s*$')
    if pat.search(txt):
        txt = pat.sub(new_line, txt, count=1)
    elif not pat_idle.search(txt):
        txt = txt.rstrip("\n") + "\n\n// Inactivité (Studio Catalyst)\n" + new_line + "\n"
    backup = path + ".bak-sessionui"
    if not os.path.exists(backup):
        shutil.copyfile(path, backup)
    with open(path, "w", encoding="utf-8") as fh:
        fh.write(txt)
    return True, "config.kdl niri mis à jour."


def apply_idle(cfg):
    if os.geteuid() == 0:
        return False, "À lancer en tant qu'utilisateur (pas root)."
    enabled = bool(cfg.get("idleEnabled", True))
    script = idle_script(cfg)
    os.makedirs(os.path.dirname(IDLE_SCRIPT), exist_ok=True)
    with open(IDLE_SCRIPT, "w", encoding="utf-8") as fh:
        fh.write(script)
    os.chmod(IDLE_SCRIPT, 0o755)

    msgs = []
    npath = niri_config()
    if npath:
        ok, msg = patch_niri(npath)
        msgs.append(msg)
        run(["niri", "msg", "action", "load-config-file"], timeout=10)
    else:
        msgs.append("pas de config niri (démarrage manuel).")

    run(["pkill", "-x", "hypridle"])
    run(["pkill", "-x", "swayidle"])
    if enabled:
        try:
            subprocess.Popen(
                ["/bin/bash", IDLE_SCRIPT],
                stdout=subprocess.DEVNULL,
                stderr=subprocess.DEVNULL,
                start_new_session=True,
            )
            msgs.append("swayidle lancé")
        except Exception as exc:  # noqa: BLE001
            msgs.append("lancement idle impossible (%s)" % exc)
    else:
        msgs.append("inactivité désactivée")
    return True, "Inactivité : " + ", ".join(msgs) + "."


def test_lock(cfg):
    locker = cfg.get("locker") or "hyprlock"
    argv = [locker]
    if locker == "swaylock":
        argv.append("-f")
    try:
        subprocess.Popen(argv, start_new_session=True)
        return True, "Verrouillage lancé (%s)." % locker
    except Exception as exc:  # noqa: BLE001
        return False, "échec : %s" % exc


def main():
    if len(sys.argv) < 2:
        out({"ok": False, "message": "commande manquante"})
        return
    cmd = sys.argv[1]
    arg = sys.argv[2] if len(sys.argv) > 2 else ""
    cfg_path = sys.argv[3] if len(sys.argv) > 3 else DEFAULT_CFG

    if cmd == "get":
        cfg = load_cfg(cfg_path)
        if not os.path.exists(cfg_path):
            try:
                write_json(cfg_path, cfg)
            except Exception:
                pass
        sysinfo = system_rows(cfg)
        if not cfg.get("dm"):
            cfg["dm"] = sysinfo["dm"] or "sddm"
        if not cfg.get("sddmTheme") and sysinfo["sddmThemes"]:
            cfg["sddmTheme"] = sysinfo["sddmThemes"][0]
        out({"ok": True, "config": cfg, "system": sysinfo})
        return

    if cmd == "apply-dm":
        cfg = load_cfg(sys.argv[3] if len(sys.argv) > 3 else DEFAULT_CFG)
        ok, msg = apply_dm(arg, cfg)
        if ok:
            cfg_path2 = sys.argv[3] if len(sys.argv) > 3 else DEFAULT_CFG
            try:
                write_json(cfg_path2, cfg)
            except Exception:
                pass
        out({"ok": ok, "message": msg})
        return

    cfg = load_cfg(cfg_path)
    if cmd == "apply-login":
        ok, msg = apply_login(cfg)
    elif cmd == "apply-lock":
        ok, msg = apply_lock(cfg)
    elif cmd == "apply-idle":
        ok, msg = apply_idle(cfg)
    elif cmd == "test-lock":
        ok, msg = test_lock(cfg)
    else:
        ok, msg = False, "commande inconnue : %s" % cmd
    out({"ok": ok, "message": msg})


if __name__ == "__main__":
    try:
        main()
    except Exception as exc:  # noqa: BLE001
        out({"ok": False, "message": "erreur : %s" % exc})
