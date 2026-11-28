#!/usr/bin/env python3
"""Rappelle un moment de la sono VoxMix : sono-moment.py <n> (1 = le premier).

Appelé par les raccourcis du compositeur ; une notification dit ce qui s'est passé.
"""
import json
import os
import socket
import subprocess
import sys


def notify(title, body=""):
    subprocess.run(["notify-send", "-a", "Sono", "-i", "audio-speakers", title, body], check=False)


def ask(sock, obj):
    sock.sendall((json.dumps(obj) + "\n").encode())
    return json.loads(sock.makefile().readline() or "{}")


def main():
    if len(sys.argv) != 2 or not sys.argv[1].isdigit() or int(sys.argv[1]) < 1:
        print(__doc__, file=sys.stderr)
        sys.exit(2)
    index = int(sys.argv[1]) - 1
    path = os.environ.get("VOXMIX_SOCKET") or os.path.join(os.environ.get("XDG_RUNTIME_DIR", "/tmp"), "voxmix.sock")
    try:
        with socket.socket(socket.AF_UNIX) as s:
            s.settimeout(2)
            s.connect(path)
            reply = ask(s, {"cmd": "moment.load", "index": index})
        with socket.socket(socket.AF_UNIX) as s:
            s.settimeout(2)
            s.connect(path)
            moments = ask(s, {"cmd": "state"}).get("moments", [])
    except OSError:
        notify("Sono éteinte", "Allume la sono pour rappeler un moment.")
        sys.exit(1)
    if reply.get("ok"):
        notify("Moment « %s »" % moments[index]["name"] if index < len(moments) else "Moment rappelé")
    else:
        notify("Pas de moment %d" % (index + 1), reply.get("error", ""))
        sys.exit(1)


if __name__ == "__main__":
    main()
