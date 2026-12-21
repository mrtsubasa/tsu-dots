#!/usr/bin/env python3
"""La voix d'un pote que tu kiffes, pour que VoxMix cale ton micro dessus.

  sono-ref.py record <nom> [secondes] [index]  enregistre le flux de Discord (ou l'appli <index pactl>)
                                               pendant qu'il parle, puis le donne à VoxMix
  sono-ref.py import <nom> <fichier.wav>       même chose depuis un fichier WAV

Sortie : une ligne JSON {ok, name, summary, used} ou {ok: false, error}.
Seul le flux de l'appli est enregistré (parec --monitor-stream), pas le reste du PC.
"""
import json
import os
import re
import socket
import subprocess
import sys
from pathlib import Path

CALL_APPS = ("vesktop", "discord", "webcord", "legcord", "armcord")
SOCKET = os.environ.get("VOXMIX_SOCKET") or os.path.join(os.environ.get("XDG_RUNTIME_DIR", "/tmp"), "voxmix.sock")
CACHE = Path.home() / ".cache" / "voxmix"
RATE = 48000


def send(obj):
    with socket.socket(socket.AF_UNIX, socket.SOCK_STREAM) as s:
        s.settimeout(20)
        s.connect(SOCKET)
        s.sendall((json.dumps(obj) + "\n").encode())
        buf = b""
        while not buf.endswith(b"\n"):
            chunk = s.recv(65536)
            if not chunk:
                break
            buf += chunk
    return json.loads(buf or b"{}")


def done(obj):
    print(json.dumps(obj, ensure_ascii=False))
    sys.exit(0 if obj.get("ok") else 1)


def call_stream():
    out = subprocess.run(["pactl", "-f", "json", "list", "sink-inputs"], capture_output=True, text=True, check=True).stdout
    for i in json.loads(out or "[]"):
        p = i.get("properties", {})
        who = (p.get("application.process.binary", "") + " " + p.get("application.name", "")).lower()
        if any(a in who for a in CALL_APPS):
            return i["index"]
    return None


def slug(name):
    return re.sub(r"[^a-z0-9]+", "-", name.lower()).strip("-") or "voix"


def give(name, raw_path):
    try:
        r = send({"cmd": "voice.ref", "name": name, "path": str(raw_path), "use": True})
    except OSError:
        done({"ok": False, "error": "VoxMix ne tourne pas : allume la sono d'abord."})
    done(r)


def record(name, seconds, index):
    if index is None:
        index = call_stream()
        if index is None:
            done({"ok": False, "error": "Discord ne joue aucun son : rejoins un vocal où ton pote parle, puis relance."})
    CACHE.mkdir(parents=True, exist_ok=True)
    path = CACHE / f"ref-{slug(name)}.f32"
    with open(path, "wb") as f:
        subprocess.run(
            ["timeout", str(seconds), "parec", f"--monitor-stream={index}", "--raw", "--format=float32le", f"--rate={RATE}", "--channels=1", "--latency-msec=50"],
            stdout=f,
        )
    if path.stat().st_size < RATE * 4 * 3:
        done({"ok": False, "error": "Enregistrement vide : le flux s'est arrêté ?"})
    give(name, path)


def import_wav(name, src):
    try:
        import numpy as np
        from scipy.io import wavfile
        from scipy.signal import resample_poly
    except ImportError:
        done({"ok": False, "error": "Il faut numpy et scipy pour importer un fichier."})
    try:
        rate, x = wavfile.read(src)
    except (OSError, ValueError) as e:
        done({"ok": False, "error": f"Lecture impossible (WAV seulement) : {e}"})
    if x.dtype.kind in "iu":
        x = x.astype(np.float32) / float(np.iinfo(x.dtype).max)
    x = x.astype(np.float32)
    if x.ndim > 1:
        x = x.mean(axis=1)
    if rate != RATE:
        from math import gcd
        g = gcd(rate, RATE)
        x = resample_poly(x, RATE // g, rate // g).astype(np.float32)
    CACHE.mkdir(parents=True, exist_ok=True)
    path = CACHE / f"ref-{slug(name)}.f32"
    x.astype("<f4").tofile(path)
    give(name, path)


def main():
    a = sys.argv[1:]
    if len(a) >= 2 and a[0] == "record":
        seconds = int(a[2]) if len(a) >= 3 else 20
        index = int(a[3]) if len(a) >= 4 else None
        record(a[1], max(5, min(seconds, 120)), index)
    elif len(a) == 3 and a[0] == "import":
        import_wav(a[1], a[2])
    else:
        print(__doc__, file=sys.stderr)
        sys.exit(2)


if __name__ == "__main__":
    main()
