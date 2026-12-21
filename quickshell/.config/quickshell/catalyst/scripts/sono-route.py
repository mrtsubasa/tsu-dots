#!/usr/bin/env python3
"""Applis qui jouent du son et sur quelle sortie, applis qui écoutent un micro et lequel.

  sono-route.py list                     JSON : {apps: [{index, app, icon, media, sink}], outputs: [{name, label, icon, default}],
                                                 recorders: [{index, app, icon, key, source}], mics: [{name, label, icon}]}
  sono-route.py move <index> <sink>      déplace le flux (WirePlumber retient le choix pour l'appli)
  sono-route.py move-mic <index> <source>  change le micro d'une appli, et le retient
  sono-route.py auto                     remet chaque appli sur son micro retenu ; un jeu jamais réglé
                                         passe sur VoxMix Jeux
"""
import json
import os
import re
import subprocess
import sys
from pathlib import Path

RULES = Path(os.environ.get("XDG_CONFIG_HOME") or Path.home() / ".config") / "voxmix" / "mic-apps.json"
GAME_MIC = "voxmix_game"
CALL_MIC = "voxmix_mic"
# Sober (Roblox), Steam/Proton, Wine, Minecraft… : leur vocal est à bas débit, VoxMix Jeux est fait pour.
GAMES = re.compile(r"sober|roblox|steam_app|proton|wine|gamescope|minecraft|\.exe\b", re.I)
VIRTUAL_MICS = {CALL_MIC: ("Appels", "call"), GAME_MIC: ("Jeux", "sports_esports"), "voxmix_b2": ("Stream", "cast")}


def pactl_json(*args):
    out = subprocess.run(["pactl", "-f", "json", *args], capture_output=True, text=True, check=True).stdout
    return json.loads(out or "[]")


def out_label(name, desc):
    # Même logique que SonoMain.outLabel : PipeWire donne « AD106M High Definition Audio Controller Pro 7 ».
    m = re.search(r"(?:pro-output-|hdmi-stereo-extra)(\d+)", name)
    if m:
        return "HDMI " + m.group(1)
    if "hdmi-stereo" in name:
        return "HDMI"
    if re.search(r"HD Audio Controller|High Definition Audio", desc):
        return "Carte mère"
    desc = re.sub(r"\s*(Stéréo analogique|Analog Stereo|Stéréo numérique|Digital Stereo.*)$", "", desc)
    desc = re.sub(r"^(\S+) \1 ", r"\1 ", desc)
    return re.sub(r"^SteelSeries ", "", desc)


def out_icon(name):
    if name.startswith("bluez_output") or re.search(r"usb.*(Arctis|Headset|Casque|HyperX|Cloud)", name, re.I):
        return "headphones"
    if "hdmi" in name or "pro-output" in name:
        return "tv"
    return "speaker"


def listing():
    sinks = pactl_json("list", "sinks")
    names = {s["index"]: s["name"] for s in sinks}
    default = subprocess.run(["pactl", "get-default-sink"], capture_output=True, text=True).stdout.strip()
    # Sorties matérielles seulement : les sinks virtuels (VoxMix, Vencord, Easy Effects) ont leur propre ligne.
    outputs = [
        {"name": s["name"], "label": out_label(s["name"], s.get("description", "")), "icon": out_icon(s["name"]), "default": s["name"] == default}
        for s in sinks
        if s["name"].startswith(("alsa_output", "bluez_output"))
    ]
    apps = []
    for i in pactl_json("list", "sink-inputs"):
        p = i.get("properties", {})
        node = p.get("node.name", "")
        # Les flux internes de VoxMix (bus, retours) et les sondes de niveau ne sont pas des applis.
        if node.startswith("voxmix") or p.get("media.name", "").startswith("voxmix") or p.get("stream.monitor") == "true":
            continue
        app = p.get("application.name") or p.get("application.process.binary") or p.get("media.name") or "Appli"
        apps.append({
            "index": i["index"],
            "app": app,
            "icon": p.get("application.icon-name") or p.get("application.process.binary") or "",
            "media": p.get("media.name", ""),
            "sink": names.get(i["sink"], ""),
        })
    apps.sort(key=lambda a: a["app"].lower())
    sources = pactl_json("list", "sources")
    print(json.dumps({"apps": apps, "outputs": outputs, "recorders": recorders(sources), "mics": mics(sources)}, ensure_ascii=False))


def mics(sources):
    """Les micros VoxMix, puis les vrais micros (sans traitement)."""
    have = {s["name"]: s for s in sources}
    out = [{"name": n, "label": label, "icon": icon} for n, (label, icon) in VIRTUAL_MICS.items() if n in have]
    for s in sources:
        if s["name"].startswith(("alsa_input", "bluez_input")):
            label = re.sub(r"\s*(Mono|Stéréo analogique|Analog Stereo|Entrée.*)$", "", s.get("description", "")) or s["name"]
            out.append({"name": s["name"], "label": label + " (brut)", "icon": "mic"})
    return out


def recorders(sources):
    names = {s["index"]: s["name"] for s in sources}
    out = []
    for o in pactl_json("list", "source-outputs"):
        p = o.get("properties", {})
        node = p.get("node.name", "")
        # Les entrées de VoxMix, les sondes de niveau (pavucontrol, le panneau) ne sont pas des applis.
        if node.startswith("voxmix") or p.get("stream.monitor") == "true" or p.get("application.process.binary") == "pavucontrol":
            continue
        app = p.get("application.name") or p.get("application.process.binary") or p.get("media.name") or "Appli"
        app = re.sub(r"^ALSA plug-in \[(.+)\]$", r"\1", app)
        out.append({
            "index": o["index"],
            "app": app[:1].upper() + app[1:],
            "icon": p.get("application.icon-name") or p.get("application.process.binary") or "",
            "key": app_key(p),
            "source": names.get(o["source"], ""),
        })
    out.sort(key=lambda r: r["app"].lower())
    return out


def app_key(p):
    return (p.get("application.process.binary") or p.get("application.name") or p.get("node.name") or "").lower()


def load_rules():
    try:
        return json.loads(RULES.read_text())
    except (OSError, ValueError):
        return {}


def move_mic(index, source):
    for o in pactl_json("list", "source-outputs"):
        if str(o["index"]) == str(index):
            rules = load_rules()
            rules[app_key(o.get("properties", {}))] = source
            RULES.parent.mkdir(parents=True, exist_ok=True)
            RULES.write_text(json.dumps(rules, indent=2, ensure_ascii=False))
            break
    subprocess.run(["pactl", "move-source-output", str(index), source], check=True)


def auto():
    sources = pactl_json("list", "sources")
    have = {s["name"] for s in sources}
    if GAME_MIC not in have:
        return
    rules = load_rules()
    for r in recorders(sources):
        want = rules.get(r["key"])
        if want is None and r["source"] == CALL_MIC and GAMES.search(r["key"] + " " + r["app"]):
            want = GAME_MIC
        if want and want in have and want != r["source"]:
            subprocess.run(["pactl", "move-source-output", str(r["index"]), want])


def main():
    if len(sys.argv) >= 2 and sys.argv[1] == "list":
        listing()
    elif len(sys.argv) == 4 and sys.argv[1] == "move":
        subprocess.run(["pactl", "move-sink-input", sys.argv[2], sys.argv[3]], check=True)
    elif len(sys.argv) == 4 and sys.argv[1] == "move-mic":
        move_mic(sys.argv[2], sys.argv[3])
    elif len(sys.argv) == 2 and sys.argv[1] == "auto":
        auto()
    else:
        print(__doc__, file=sys.stderr)
        sys.exit(2)


if __name__ == "__main__":
    main()
