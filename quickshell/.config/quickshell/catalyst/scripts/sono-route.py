#!/usr/bin/env python3
"""Applis qui jouent du son, et sur quelle sortie : pour les envoyer dans une tranche de VoxMix.

  sono-route.py list               JSON : [{index, app, icon, sink}]
  sono-route.py move <index> <sink>  déplace le flux (WirePlumber retient le choix pour l'appli)
"""
import json
import subprocess
import sys


def pactl_json(*args):
    out = subprocess.run(["pactl", "-f", "json", *args], capture_output=True, text=True, check=True).stdout
    return json.loads(out or "[]")


def listing():
    sinks = {s["index"]: s["name"] for s in pactl_json("list", "sinks")}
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
            "sink": sinks.get(i["sink"], ""),
        })
    apps.sort(key=lambda a: a["app"].lower())
    print(json.dumps(apps, ensure_ascii=False))


def main():
    if len(sys.argv) >= 2 and sys.argv[1] == "list":
        listing()
    elif len(sys.argv) == 4 and sys.argv[1] == "move":
        subprocess.run(["pactl", "move-sink-input", sys.argv[2], sys.argv[3]], check=True)
    else:
        print(__doc__, file=sys.stderr)
        sys.exit(2)


if __name__ == "__main__":
    main()
