#!/usr/bin/env python3
"""shot_conf.py CONF '{"CLÉ": "valeur", …}' — réécrit des clés de shot.conf en place.

Même mise en forme que conf_set (shot_menu.sh) : commentaire de fin de ligne
gardé, aligné en colonne 36. SHOT_DIR sous le dossier perso est réécrit avec
"$HOME…" pour rester portable. Écriture atomique (tmp + os.replace).
"""
import json
import os
import re
import shlex
import sys

path, pending = sys.argv[1], json.loads(sys.argv[2])
home = os.path.expanduser("~")
lines = open(path).read().split("\n")

for key, value in pending.items():
    if not re.fullmatch(r"SHOT_[A-Z_]+", key):
        continue
    if key == "SHOT_DIR" and (value == home or value.startswith(home + "/")):
        new = f'{key}="$HOME{value[len(home):].replace(chr(34), "")}"'
    elif value and re.fullmatch(r"[\w.+-]+", value):
        new = f"{key}={value}"
    elif value and re.fullmatch(r'[^"$`\\]*', value):
        new = f'{key}="{value}"'
    elif value:
        new = f"{key}={shlex.quote(value)}"
    else:
        new = f'{key}=""'
    pat = re.compile(rf"""^{key}=("[^"]*"|'[^']*'|\S*)(.*)$""")
    for i, line in enumerate(lines):
        m = pat.match(line)
        if m:
            rest = m.group(2).strip()
            lines[i] = new + (" " * max(1, 36 - len(new)) + rest if rest else "")
            break
    else:
        lines.append(new)

tmp = path + ".tmp"
with open(tmp, "w") as f:
    f.write("\n".join(lines))
os.replace(tmp, path)
