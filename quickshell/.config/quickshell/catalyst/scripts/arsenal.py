#!/usr/bin/env python3
"""Tsubasa Catalyst — Arsenal : catalogue des outils de sécurité installés.

Construit (et met en cache) la liste de tes outils issus des groupes
BlackArch, avec catégorie(s) et description, à la manière du menu Kali/Parrot.
Aucune connexion réseau, aucun sudo : lit seulement la base pacman locale.

  arsenal.py build          (re)génère le cache si la base pacman a changé
  arsenal.py cat            JSON { categories, total, generated } (métadonnées)
  arsenal.py path           chemin du fichier de catalogue (pour FileView)
  arsenal.py whatis <nom>   description longue + fichiers binaires (pacman -Qi/-Ql)
  arsenal.py add <nom> <source> [desc] [url]
                            enregistre un outil installé depuis l'Arsenal hors
                            groupes BlackArch (AUR, GitHub, pipx, cargo…)
  arsenal.py forget <nom>   retire un outil de « Mes ajouts » (même auto-détecté)

Les outils enregistrés (~/.local/share/catalyst/arsenal-added.json) et les
dépôts clonés par arsenal-git.sh apparaissent dans la catégorie « Mes ajouts »
dès qu'ils sont réellement installés. S'y ajoutent automatiquement, même
installés hors Arsenal, les nouveautés depuis l'activation (« since ») :
paquets explicites hors dépôts officiels (AUR, chaotic, blackarch…), venvs
pipx, binaires de ~/.cargo/bin et ~/go/bin.

Le catalogue complet est écrit dans ~/.cache/catalyst/arsenal.json :
  { "generated": <epoch>, "db": <mtime>, "categories": [{id,label,count}],
    "tools": [{ "n": nom, "d": description, "c": [cat...], "gui": bool, "bin": "binaire" }] }
"""
import json
import os
import re
import shutil
import subprocess
import sys
import time
import urllib.parse
import urllib.request
from pathlib import Path

HOME = Path.home()
CACHE = HOME / ".cache/catalyst/arsenal.json"
PACMAN_DB = Path("/var/lib/pacman/local")
ADDED = HOME / ".local/share/catalyst/arsenal-added.json"
GIT_ROOT = Path(os.environ.get("XDG_DATA_HOME") or HOME / ".local/share") / "catalyst/arsenal-git"
GIT_BIN = GIT_ROOT / ".bin"
PIPX_VENVS = HOME / ".local/share/pipx/venvs"
CARGO_BIN = HOME / ".cargo/bin"
GO_BIN = Path(os.environ.get("GOPATH") or HOME / "go") / "bin"
OFFICIAL = ("core", "extra", "multilib", "cachyos")
PACMAN_SOURCES = ("repos", "aur", "blackarch", "chaotic", "cachyos", "core", "extra", "multilib")
APPS_DIRS = [Path("/usr/share/applications"), HOME / ".local/share/applications"]

# libellés lisibles pour les catégories BlackArch
LABELS = {
    "scanner": "Scanners", "recon": "Reconnaissance", "webapp": "Web",
    "exploitation": "Exploitation", "networking": "Réseau", "windows": "Windows",
    "cracker": "Cassage", "fuzzer": "Fuzzing", "forensic": "Forensic",
    "binary": "Binaire", "crypto": "Cryptographie", "reversing": "Reverse",
    "automation": "Automatisation", "misc": "Divers", "sniffer": "Sniffing",
    "spoof": "Spoofing", "proxy": "Proxy", "dos": "DoS", "backdoor": "Backdoor",
    "defensive": "Défense", "mobile": "Mobile", "wireless": "Sans-fil",
    "social": "Ingénierie sociale", "malware": "Malware", "disassembler": "Désassemblage",
    "debugger": "Debug", "fingerprint": "Fingerprinting", "tunnel": "Tunneling",
    "code-audit": "Audit de code", "packer": "Packers", "anti-forensic": "Anti-forensic",
    "honeypot": "Honeypots", "ids": "IDS/IPS", "voip": "VoIP", "database": "Bases de données",
    "nfc": "NFC/RFID", "hardware": "Hardware", "automobile": "Automobile",
    "stego": "Stéganographie", "decompiler": "Décompilation", "unpacker": "Unpacking",
    "ai": "IA", "exploitation": "Exploitation", "cracker": "Cassage", "keylogger": "Keyloggers",
    "gpu": "GPU", "firmware": "Firmware", "config": "Config", "dropper": "Droppers",
    "added": "Mes ajouts",
}
# icône Material par catégorie
ICONS = {
    "scanner": "radar", "recon": "travel_explore", "webapp": "public",
    "exploitation": "bolt", "networking": "lan", "windows": "window",
    "cracker": "password", "fuzzer": "blur_on", "forensic": "fingerprint",
    "binary": "memory", "crypto": "enhanced_encryption", "reversing": "sync_alt",
    "automation": "smart_toy", "misc": "category", "sniffer": "network_check",
    "spoof": "theater_comedy", "proxy": "swap_horiz", "dos": "block",
    "backdoor": "door_back", "defensive": "shield", "mobile": "smartphone",
    "wireless": "wifi", "social": "groups", "malware": "coronavirus",
    "disassembler": "data_object", "debugger": "bug_report", "fingerprint": "fingerprint",
    "tunnel": "vpn_lock", "code-audit": "code", "packer": "inventory_2",
    "database": "database", "stego": "image", "hardware": "developer_board",
    "voip": "call", "ai": "neurology", "gpu": "developer_board",
    "added": "add_circle",
}


def run(cmd, timeout=40):
    return subprocess.run(cmd, capture_output=True, text=True, timeout=timeout).stdout


PREFIXES = ("blackarch-", "archstrike-")


def all_groups():
    groups = []
    for line in run(["pacman", "-Sg"]).splitlines():
        g = line.split()[0] if line.split() else ""
        if g.startswith(PREFIXES):
            groups.append(g)
    return sorted(set(groups))


def cat_of(group):
    for pre in PREFIXES:
        if group.startswith(pre):
            return group[len(pre):]
    return group


def all_categories():
    return sorted({cat_of(g) for g in all_groups()})


def gui_binaries():
    """Noms d'exécutables lancés par un .desktop → outil « graphique »."""
    exe = set()
    for d in APPS_DIRS:
        if not d.is_dir():
            continue
        for f in d.glob("*.desktop"):
            try:
                for line in f.read_text(errors="ignore").splitlines():
                    if line.startswith("Exec="):
                        parts = line[5:].split()
                        if parts:
                            exe.add(Path(parts[0]).name)
                        break
            except OSError:
                pass
    return exe


REPO_LABEL = {
    "cachyos-v3": "cachyos", "cachyos-core-v3": "cachyos", "cachyos-extra-v3": "cachyos",
    "cachyos": "cachyos", "core": "core", "extra": "extra", "multilib": "multilib",
    "chaotic-aur": "chaotic", "blackarch": "blackarch", "archstrike": "archstrike",
}


def config_repo_order():
    order = []
    try:
        for line in Path("/etc/pacman.conf").read_text().splitlines():
            m = re.match(r"^\[([a-z0-9-]+)\]\s*$", line.strip())
            if m and m.group(1) != "options":
                order.append(m.group(1))
    except OSError:
        pass
    return order


def origin_map():
    """nom -> dépôt d'origine : premier dépôt (ordre pacman.conf) qui fournit
    la version installée. Reflète d'où pacman a réellement pris le paquet."""
    order = config_repo_order()
    rank = {r: i for i, r in enumerate(order)}
    best = {}
    for line in run(["pacman", "-Sl"]).splitlines():
        parts = line.split()
        if len(parts) < 4 or "[inst" not in parts[3].lower() and "[install" not in line:
            # ligne installée ? le marqueur varie selon la locale -> teste large
            if "install" not in line and "inst" not in line:
                continue
        if len(parts) < 2:
            continue
        repo, name = parts[0], parts[1]
        r = rank.get(repo, 999)
        if name not in best or r < best[name][0]:
            best[name] = (r, repo)
    return {n: REPO_LABEL.get(v[1], v[1]) for n, v in best.items()}


# Outils de sécurité « classiques » fournis par les dépôts Arch officiels
# (extra/multilib/cachyos), que BlackArch ne repackage pas. Inclus seulement
# s'ils sont installés. name -> catégories.
MAINSTREAM = {
    "nmap": ["scanner", "recon"], "sqlmap": ["webapp", "exploitation"],
    "wireshark-qt": ["sniffer", "networking"], "wireshark-cli": ["sniffer", "networking"],
    "tcpdump": ["sniffer", "networking"], "john": ["cracker"], "hashcat": ["cracker"],
    "hydra": ["cracker"], "aircrack-ng": ["wireless", "cracker"], "bettercap": ["sniffer", "spoof"],
    "ettercap": ["sniffer", "spoof"], "metasploit": ["exploitation"], "nikto": ["webapp", "scanner"],
    "wpscan": ["webapp", "scanner"], "gobuster": ["webapp", "fuzzer"], "ffuf": ["webapp", "fuzzer"],
    "dirb": ["webapp"], "masscan": ["scanner"], "netcat": ["networking"], "socat": ["networking"],
    "proxychains-ng": ["proxy"], "tor": ["proxy", "tunnel"], "torsocks": ["proxy"],
    "openvpn": ["networking", "tunnel"], "wireguard-tools": ["networking", "tunnel"],
    "radare2": ["reversing", "disassembler"], "rizin": ["reversing", "disassembler"],
    "ghidra": ["reversing", "disassembler"], "gdb": ["debugger", "reversing"],
    "binwalk": ["forensic", "firmware"], "foremost": ["forensic"], "sleuthkit": ["forensic"],
    "autopsy": ["forensic"], "volatility3": ["forensic"], "steghide": ["stego"],
    "exiftool": ["forensic", "recon"], "hashid": ["crypto"], "hashcat-utils": ["cracker"],
    "yara": ["malware"], "clamav": ["defensive", "malware"], "rkhunter": ["defensive"],
    "lynis": ["defensive", "code-audit"], "nuclei": ["scanner", "webapp"],
    "subfinder": ["recon"], "amass": ["recon"], "httpx": ["recon", "webapp"],
    "whatweb": ["recon", "webapp"], "dnsrecon": ["recon"], "dnsenum": ["recon"],
    "fierce": ["recon"], "theharvester": ["recon"], "recon-ng": ["recon"],
    "responder": ["spoof", "networking"], "impacket": ["exploitation", "windows"],
    "crackmapexec": ["windows", "exploitation"], "evil-winrm": ["windows"],
    "enum4linux": ["windows", "recon"], "smbclient": ["windows", "networking"],
    "frida": ["reversing", "mobile"], "apktool": ["mobile", "reversing"],
    "jadx": ["mobile", "reversing"], "burpsuite": ["webapp", "proxy"],
    "zaproxy": ["webapp", "proxy"], "mitmproxy": ["proxy", "sniffer"],
    "aircrack-ng": ["wireless"], "reaver": ["wireless", "cracker"], "kismet": ["wireless", "sniffer"],
    "hcxtools": ["wireless", "cracker"], "hcxdumptool": ["wireless"],
    "cewl": ["cracker", "recon"], "crunch": ["cracker"], "medusa": ["cracker"],
    "patator": ["cracker"], "chisel": ["tunnel", "networking"], "ligolo-ng": ["tunnel"],
    "seclists": ["misc", "fuzzer"], "exploitdb": ["exploitation"],
}


def mainstream_installed():
    names = list(MAINSTREAM)
    present = set()
    r = run(["pacman", "-Qq"] + names).splitlines() if names else []
    # pacman -Qq échoue si un paquet manque : on filtre un par un via -T
    missing = set()
    for line in run(["pacman", "-T"] + names).splitlines():
        missing.add(line.strip())
    return [n for n in names if n not in missing]


def _mtime(p):
    try:
        return p.stat().st_mtime
    except OSError:
        return 0


def load_reg():
    try:
        reg = json.loads(ADDED.read_text())
    except (OSError, ValueError):
        reg = {}
    reg.setdefault("tools", {})
    reg.setdefault("ignore", [])
    if "since" not in reg:  # point de départ de l'auto-détection
        reg["since"] = int(time.time())
        save_reg(reg)
    return reg


def save_reg(reg):
    ADDED.parent.mkdir(parents=True, exist_ok=True)
    tmp = ADDED.with_suffix(".tmp")
    tmp.write_text(json.dumps(reg, ensure_ascii=False, indent=1))
    tmp.replace(ADDED)


def load_added():
    return load_reg()["tools"]


def forget(name):
    reg = load_reg()
    reg["tools"].pop(name, None)
    if name not in reg["ignore"]:
        reg["ignore"].append(name)
    save_reg(reg)
    return {"ok": True}


def auto_detect(reg, origin):
    """Nouveaux outils installés hors Arsenal depuis reg["since"]."""
    since = reg["since"]
    found = {}
    # pacman : explicite, récent, hors dépôts officiels (AUR = absent de origin)
    for line in run(["expac", "--timefmt=%s", "-Q", "%n\t%l\t%w\t%d"]).splitlines():
        parts = line.split("\t")
        if len(parts) < 4 or parts[2] != "explicit":
            continue
        try:
            if int(parts[1]) <= since:
                continue
        except ValueError:
            continue
        if origin.get(parts[0], "aur") in OFFICIAL:
            continue
        found[parts[0]] = {"src": "repos", "d": parts[3], "auto": True}
    # pipx : un venv par paquet, binaire = première app déclarée
    if PIPX_VENVS.is_dir():
        for v in PIPX_VENVS.iterdir():
            if not v.is_dir() or v.name.startswith(".") or _mtime(v) <= since:
                continue
            app = v.name
            try:
                meta = json.loads((v / "pipx_metadata.json").read_text())
                apps = meta.get("main_package", {}).get("apps") or []
                app = apps[0] if apps else app
            except (OSError, ValueError):
                pass
            found[app] = {"src": "pipx", "d": "pipx · " + v.name, "auto": True}
    for d, src in ((CARGO_BIN, "cargo"), (GO_BIN, "go")):
        if d.is_dir():
            for f in d.iterdir():
                if f.is_file() and os.access(f, os.X_OK) and _mtime(f) > since:
                    found[f.name] = {"src": src, "d": src + " install", "auto": True}
    return found


def add(name, source, desc="", url=""):
    if not re.fullmatch(r"[A-Za-z0-9@._+-]+", name or ""):
        return {"ok": False}
    reg = load_reg()
    tools = reg["tools"]
    if name in reg["ignore"]:
        reg["ignore"].remove(name)
    prev = tools.get(name, {})
    tools[name] = {"src": source or prev.get("src", "repos"),
                   "d": desc or prev.get("d", ""), "url": url or prev.get("url", ""),
                   "t": int(time.time())}
    save_reg(reg)
    return {"ok": True}


def _readme_line(d):
    """Première ligne de prose du README d'un dépôt cloné."""
    for f in sorted(d.glob("README*")):
        try:
            for line in f.read_text(errors="ignore").splitlines():
                t = re.sub(r"[*_`>]|!?\[([^\]]*)\]\([^)]*\)|<[^>]+>", r"\1", line).strip()
                if len(t) > 15 and not t.startswith(("#", "|", "-", "=")):
                    return t[:160]
        except OSError:
            pass
    return ""


def _git_entry(d):
    """Lanceur d'un dépôt cloné : binaire construit, sinon script principal,
    sinon un shell ouvert dans le dossier. Écrit dans GIT_BIN/<nom>."""
    low = d.name.lower()
    cands = []
    for f in d.iterdir():
        if not f.is_file() or f.name.startswith(".") or "test" in f.name.lower():
            continue
        if f.suffix in (".sh", ".py", ".js") or (os.access(f, os.X_OK) and not f.suffix):
            score = (0 if f.stem.lower() in low or low.startswith(f.stem.lower()) else 1,
                     0 if os.access(f, os.X_OK) else 1, len(f.name))
            cands.append((score, f))
    cmd = '"${SHELL:-bash}"'
    if cands:
        f = min(cands)[1]
        interp = {".sh": "bash", ".py": "python3", ".js": "node"}.get(f.suffix, "")
        if f.suffix == ".py" and (d / ".venv/bin/python").exists():
            interp = '"$PWD/.venv/bin/python"'
        cmd = (interp + " " if interp else "") + '"./' + f.name + '" "$@"'
    GIT_BIN.mkdir(parents=True, exist_ok=True)
    w = GIT_BIN / d.name
    body = '#!/usr/bin/env bash\ncd "%s" || exit 1\nexec %s\n' % (d, cmd)
    if not w.is_file() or w.read_text() != body:
        w.write_text(body)
        w.chmod(0o755)
    return str(w)


def added_tools(origin=None):
    """Outils hors groupes BlackArch : registre + auto-détection + dépôts
    clonés. Seuls ceux réellement présents sont retournés.
    nom -> {d, r, bin?, url?, pacman}."""
    full = load_reg()
    reg = dict(auto_detect(full, origin if origin is not None else origin_map()))
    reg.update(full["tools"])
    for n in full["ignore"]:
        reg.pop(n, None)
    out = {}
    pac = [n for n, e in reg.items() if e.get("src") in PACMAN_SOURCES]
    missing = set(run(["pacman", "-T"] + pac).split()) if pac else set()
    for n in pac:
        if n not in missing:
            out[n] = {"pacman": True, "d": reg[n].get("d", ""), "url": reg[n].get("url", "")}
    for n, e in reg.items():
        src = e.get("src")
        if src in PACMAN_SOURCES or src == "github":
            continue
        # pipx/cargo/go/curated : binaire sur le PATH ; flatpak/docker : non vérifiable à bas coût
        if e.get("auto") or src in ("flatpak", "docker") or shutil.which(n):
            out[n] = {"pacman": False, "r": src, "d": e.get("d", ""), "url": e.get("url", ""),
                      "c": e.get("c") or []}  # catégories en plus de « Mes ajouts »
    if GIT_ROOT.is_dir():
        for d in sorted(GIT_ROOT.iterdir()):
            if not (d / ".git").exists() or d.name in full["ignore"]:
                continue
            e = reg.get(d.name, {})
            out[d.name] = {"pacman": False, "r": "git", "d": e.get("d") or _readme_line(d),
                           "url": e.get("url", ""), "bin": _git_entry(d), "dir": str(d)}
    return out


def build(force=False):
    db_mtime = PACMAN_DB.stat().st_mtime if PACMAN_DB.exists() else 0
    extra = sum(_mtime(p) for p in (ADDED, GIT_ROOT, PIPX_VENVS, CARGO_BIN, GO_BIN))
    if not force and CACHE.is_file():
        try:
            cur = json.loads(CACHE.read_text())
            if abs(cur.get("db", 0) - db_mtime) < 1 and abs(cur.get("extra", 0) - extra) < 1:
                return cur
        except (OSError, ValueError):
            pass

    cats = all_categories()
    groups = all_groups()
    # name -> set(categories) via les groupes installés (source fiable)
    tool_cats = {}
    for line in run(["pacman", "-Qg"] + groups).splitlines():
        parts = line.split()
        if len(parts) < 2 or not parts[0].startswith(PREFIXES):
            continue
        tool_cats.setdefault(parts[1], set()).add(cat_of(parts[0]))

    for name in mainstream_installed():
        tool_cats.setdefault(name, set()).update(MAINSTREAM[name])

    origin = origin_map()
    added = added_tools(origin)
    for name, e in added.items():
        tool_cats.setdefault(name, set()).update(["added", *e.get("c", [])])

    # descriptions
    desc = {}
    names = list(tool_cats)
    if names:
        for line in run(["expac", "-Q", "%n\t%d"] + names).splitlines():
            if "\t" in line:
                n, d = line.split("\t", 1)
                desc[n] = d
    for name, e in added.items():
        if e.get("d") and not desc.get(name):
            desc[name] = e["d"]

    guis = gui_binaries()
    tools = []
    for name in sorted(tool_cats):
        c = sorted(tool_cats[name])
        t = {
            "n": name,
            "d": desc.get(name, ""),
            "c": c,
            "gui": name in guis,
            "r": origin.get(name, "blackarch"),  # dépôt réel, blackarch par défaut
        }
        e = added.get(name)
        if e and not e["pacman"]:
            t["r"] = e["r"]
            if e.get("bin"):
                t["bin"] = e["bin"]
        elif e and name not in origin:
            t["r"] = "aur"  # installé mais fourni par aucun dépôt synchronisé
        tools.append(t)

    counts = {}
    for t in tools:
        for c in t["c"]:
            counts[c] = counts.get(c, 0) + 1
    categories = [{"id": c, "label": LABELS.get(c, c.replace("-", " ").title()),
                   "icon": ICONS.get(c, "category"), "count": counts.get(c, 0)}
                  for c in cats + ["added"] if counts.get(c)]
    categories.sort(key=lambda x: (x["id"] != "added", -x["count"]))

    out = {"generated": int(time.time()), "db": db_mtime, "extra": extra,
           "categories": categories, "total": len(tools), "tools": tools}
    CACHE.parent.mkdir(parents=True, exist_ok=True)
    tmp = CACHE.with_suffix(".tmp")
    tmp.write_text(json.dumps(out, ensure_ascii=False))
    tmp.replace(CACHE)
    return out


def whatis(name):
    if not re.fullmatch(r"[A-Za-z0-9@._+-]+", name or ""):
        return {"ok": False}
    info = run(["pacman", "-Qi", name])
    if not info.strip():
        e = added_tools().get(name)
        if e:
            bins = [e["bin"]] if e.get("bin") else ([name] if shutil.which(name) else [])
            return {"ok": True, "name": name, "desc": e.get("d", ""), "url": e.get("url", ""),
                    "version": e.get("r", ""), "bins": bins}
    long_desc = ""
    url = ""
    version = ""
    for line in info.splitlines():
        if line.startswith("Description") and ":" in line:
            long_desc = line.split(":", 1)[1].strip()
        elif line.startswith(("URL", "URL ")) and ":" in line:
            url = line.split(":", 1)[1].strip()
        elif line.startswith(("Version", "Versio")) and ":" in line:
            version = line.split(":", 1)[1].strip()
    bins = []
    bindirs = ("/usr/bin/", "/usr/sbin/", "/bin/")
    for line in run(["pacman", "-Ql", name]).splitlines():
        if " " not in line:
            continue
        path = line.split(" ", 1)[1]
        if any(path.startswith(b) for b in bindirs) and not path.endswith("/"):
            base = Path(path).name
            if base and os.access(path, os.X_OK):
                bins.append(base)
    # dédup en gardant l'ordre
    seen, ordered = set(), []
    for b in bins:
        if b not in seen:
            seen.add(b)
            ordered.append(b)
    return {"ok": True, "name": name, "desc": long_desc, "url": url,
            "version": version, "bins": ordered[:12]}


def search(query):
    """Recherche dépôts + AUR (paru) : outils DISPONIBLES (installés ou non).
    Réseau, lent (~1-2 s) : à n'appeler qu'à la demande."""
    q = (query or "").strip()
    if len(q) < 2 or not re.fullmatch(r"[\w .+@-]+", q):
        return {"ok": True, "items": []}
    try:
        txt = subprocess.run(["paru", "-Ss", "--color", "never", q],
                             capture_output=True, text=True, timeout=25).stdout
    except Exception as e:
        return {"ok": False, "error": str(e)}
    items = []
    lines = txt.splitlines()
    i = 0
    prio = {"blackarch": 0, "chaotic": 1, "extra": 2, "core": 2, "multilib": 2, "cachyos": 2, "aur": 3}
    while i < len(lines):
        head = lines[i]
        m = re.match(r"^([a-z0-9-]+)/(\S+)\s+(\S+)(.*)$", head)
        if not m:
            i += 1
            continue
        repo_full, name, ver, rest = m.group(1), m.group(2), m.group(3), m.group(4)
        desc = ""
        if i + 1 < len(lines) and lines[i + 1].startswith((" ", "\t")):
            desc = lines[i + 1].strip()
            i += 2
        else:
            i += 1
        installed = "[Install" in rest or "[Installé" in rest
        repo = {"cachyos-v3": "cachyos", "cachyos-core-v3": "cachyos", "cachyos-extra-v3": "cachyos",
                "chaotic-aur": "chaotic"}.get(repo_full, repo_full)
        items.append({"n": name, "repo": repo, "desc": desc, "installed": installed,
                      "ver": ver, "_p": prio.get(repo, 4)})
    # pertinence : correspondance du nom, dépôt prioritaire, puis nom
    ql = q.lower()
    def rank(x):
        n = x["n"].lower()
        hit = 0 if n == ql else (1 if n.startswith(ql) else (2 if ql in n else 3))
        return (hit, x["_p"], x["n"])
    items.sort(key=rank)
    for x in items:
        del x["_p"]
    return {"ok": True, "items": items[:80], "query": q}


def github(query, min_stars=20):
    """Recherche GitHub (via `gh`, auth réutilisée) : dépôts d'outils/scripts.
    Filtre « bons scripts » : non archivé, non fork, étoiles >= min_stars.
    Réseau, lent ; à n'appeler qu'à la demande."""
    q = (query or "").strip()
    if len(q) < 2 or not re.fullmatch(r"[\w .+@/:>_-]+", q):
        return {"ok": True, "items": []}
    fields = "fullName,description,stargazersCount,language,updatedAt,isArchived,isFork,url"
    try:
        out = subprocess.run(
            ["gh", "search", "repos", q, "--sort", "stars",
             "--limit", "50", "--json", fields],
            capture_output=True, text=True, timeout=25)
    except FileNotFoundError:
        return {"ok": False, "error": "gh (GitHub CLI) introuvable"}
    except Exception as e:
        return {"ok": False, "error": str(e)}
    if out.returncode != 0:
        return {"ok": False, "error": (out.stderr or "échec gh").strip()[:200]}
    try:
        repos = json.loads(out.stdout or "[]")
    except Exception as e:
        return {"ok": False, "error": "JSON gh: " + str(e)}
    items = []
    for r in repos:
        if r.get("isArchived") or r.get("isFork"):
            continue
        stars = int(r.get("stargazersCount") or 0)
        if stars < min_stars:
            continue
        full = r.get("fullName") or ""
        name = full.split("/")[-1] or full
        items.append({
            "n": name, "full": full, "repo": "github",
            "desc": (r.get("description") or "").strip(),
            "url": r.get("url") or ("https://github.com/" + full),
            "stars": stars, "lang": r.get("language") or "",
            "updated": (r.get("updatedAt") or "")[:10],
            "installed": False,
        })
    return {"ok": True, "items": items[:60], "query": q}


def _http_json(url, timeout=15):
    req = urllib.request.Request(url, headers={"User-Agent": "catalyst-arsenal"})
    with urllib.request.urlopen(req, timeout=timeout) as r:
        return json.loads(r.read().decode("utf-8", "replace"))


CURATED = Path(__file__).resolve().parent / "arsenal-curated.json"


def curated(query):
    """Source « Sélection » : catalogue curé (arsenal-curated.json).
    Filtre par nom/binaire/domaine ; marque l'installé via which()."""
    q = (query or "").strip().lower()
    try:
        tools = json.loads(CURATED.read_text()).get("tools", [])
    except Exception as e:
        return {"ok": False, "error": str(e)}
    items = []
    for t in tools:
        hay = (t.get("n", "") + " " + t.get("bin", "") + " " + t.get("domainLabel", "")).lower()
        if q and q not in hay:
            continue
        items.append({
            "n": t.get("n"), "repo": "curated",
            "desc": t.get("domainLabel", "") + (" · " + t["desc"] if t.get("desc") else ""),
            "url": t.get("url", ""), "install": t.get("install", ""),
            "domain": t.get("domainLabel", ""),
            "installed": bool(shutil.which(t.get("bin") or t.get("n") or "")),
        })
    items.sort(key=lambda x: (x["installed"], x["n"].lower()))
    return {"ok": True, "items": items[:120], "query": q}


def crates(query):
    """crates.io (Rust) : outils publiés, triés par téléchargements."""
    q = (query or "").strip()
    if len(q) < 2 or not re.fullmatch(r"[\w .+@-]+", q):
        return {"ok": True, "items": []}
    try:
        d = _http_json("https://crates.io/api/v1/crates?per_page=40&q="
                       + urllib.parse.quote(q))
    except Exception as e:
        return {"ok": False, "error": str(e)}
    items = []
    for c in d.get("crates", []):
        name = c.get("name") or ""
        items.append({
            "n": name, "repo": "crates", "desc": (c.get("description") or "").strip(),
            "url": "https://crates.io/crates/" + name,
            "stars": int(c.get("downloads") or 0), "lang": "Rust",
            "install": "cargo install -- " + name, "installed": bool(shutil.which(name)),
        })
    return {"ok": True, "items": items[:40], "query": q}


def pypi(query):
    """PyPI : lookup EXACT (pas d'API de recherche publique). Tape le nom pile."""
    q = (query or "").strip()
    if not re.fullmatch(r"[A-Za-z0-9._-]+", q or ""):
        return {"ok": True, "items": []}
    try:
        d = _http_json("https://pypi.org/pypi/" + q + "/json")
    except Exception:
        return {"ok": True, "items": []}  # inconnu = liste vide (pas une erreur)
    info = d.get("info", {})
    name = info.get("name") or q
    url = info.get("project_url") or ("https://pypi.org/project/" + name + "/")
    return {"ok": True, "query": q, "items": [{
        "n": name, "repo": "pypi", "desc": (info.get("summary") or "").strip(),
        "url": url, "lang": "Python", "install": "pipx install -- " + name,
        "installed": bool(shutil.which(name.lower())),
    }]}


def flatpak_search(query):
    """Flatpak (Flathub) : applis GUI sandboxées."""
    q = (query or "").strip()
    if len(q) < 2 or not shutil.which("flatpak"):
        return {"ok": True, "items": []}
    try:
        out = subprocess.run(
            ["flatpak", "search", "--columns=application,name,description", q],
            capture_output=True, text=True, timeout=20)
    except Exception as e:
        return {"ok": False, "error": str(e)}
    items = []
    for line in (out.stdout or "").splitlines():
        parts = line.split("\t")
        if len(parts) < 2 or parts[0] == "Application ID":
            continue
        appid, name = parts[0].strip(), parts[1].strip()
        desc = parts[2].strip() if len(parts) > 2 else ""
        items.append({
            "n": name or appid, "repo": "flatpak", "desc": desc,
            "url": "https://flathub.org/apps/" + appid, "appid": appid,
            "install": "flatpak install -y flathub " + appid, "installed": False,
        })
    return {"ok": True, "items": items[:40], "query": q}


def docker_search(query):
    """Docker Hub : images d'outils, lancées dans un conteneur jetable."""
    q = (query or "").strip()
    if len(q) < 2 or not re.fullmatch(r"[\w .+@/-]+", q):
        return {"ok": True, "items": []}
    try:
        d = _http_json("https://hub.docker.com/v2/search/repositories/?page_size=30&query="
                       + urllib.parse.quote(q))
    except Exception as e:
        return {"ok": False, "error": str(e)}
    items = []
    for r in d.get("results", []):
        name = r.get("repo_name") or ""
        items.append({
            "n": name, "repo": "docker", "desc": (r.get("short_description") or "").strip(),
            "url": "https://hub.docker.com/r/" + name,
            "stars": int(r.get("star_count") or 0),
            "install": "docker pull " + name, "installed": False,
        })
    items.sort(key=lambda x: -x["stars"])
    return {"ok": True, "items": items[:30], "query": q}


def main(a):
    if len(a) < 2:
        print(__doc__)
        return 2
    cmd = a[1]
    if cmd == "build":
        d = build(force="--force" in a)
        print(json.dumps({"ok": True, "total": d["total"], "categories": len(d["categories"])}))
    elif cmd == "cat":
        d = build()
        print(json.dumps({"ok": True, "categories": d["categories"],
                          "total": d["total"], "generated": d["generated"]}, ensure_ascii=False))
    elif cmd == "path":
        build()
        print(str(CACHE))
    elif cmd == "add" and len(a) >= 4:
        print(json.dumps(add(a[2], a[3], a[4] if len(a) >= 5 else "", a[5] if len(a) >= 6 else "")))
    elif cmd == "forget" and len(a) >= 3:
        print(json.dumps(forget(a[2])))
    elif cmd == "whatis" and len(a) >= 3:
        print(json.dumps(whatis(a[2]), ensure_ascii=False))
    elif cmd == "search" and len(a) >= 3:
        print(json.dumps(search(a[2]), ensure_ascii=False))
    elif cmd == "github" and len(a) >= 3:
        print(json.dumps(github(a[2]), ensure_ascii=False))
    elif cmd == "curated":
        print(json.dumps(curated(a[2] if len(a) >= 3 else ""), ensure_ascii=False))
    elif cmd == "crates" and len(a) >= 3:
        print(json.dumps(crates(a[2]), ensure_ascii=False))
    elif cmd == "pypi" and len(a) >= 3:
        print(json.dumps(pypi(a[2]), ensure_ascii=False))
    elif cmd == "flatpak" and len(a) >= 3:
        print(json.dumps(flatpak_search(a[2]), ensure_ascii=False))
    elif cmd == "docker" and len(a) >= 3:
        print(json.dumps(docker_search(a[2]), ensure_ascii=False))
    else:
        print(__doc__)
        return 2
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
