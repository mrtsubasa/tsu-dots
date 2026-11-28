#!/usr/bin/env python3
"""Pages dans un workspace niri.

Une page = un groupe de colonnes consécutives dont les largeurs remplissent
l'écran (100% / 2x50% / 3x33%...). Les pages sont déduites des largeurs, donc
le script garde chaque page « pleine » : quand une app quitte ou rejoint une
page, les colonnes de la page sont redimensionnées à parts égales.

  page.py next | prev            aller à la page suivante / précédente
  page.py move-next | move-prev  envoyer l'app sur la page suivante / précédente
                                 (crée la page si elle n'existe pas)
  page.py normalize              rééquilibrer toutes les pages du workspace

Nécessite center-focused-column "never" pour que la vue s'aligne sur la page.
"""
import json
import os
import subprocess
import sys

GAP = float(os.environ.get("NIRI_PAGE_GAP", "10"))
TOL = 0.03


def query(*args):
    out = subprocess.run(["niri", "msg", "-j", *args], capture_output=True, text=True, check=True).stdout
    return json.loads(out)


def act(*args):
    subprocess.run(["niri", "msg", "action", *args], check=False)


def state():
    ws = next(w for w in query("workspaces") if w["is_focused"])
    width = query("outputs")[ws["output"]]["logical"]["width"]
    cols, focused_col, focused_win = {}, None, None
    for win in query("windows"):
        pos = win["layout"].get("pos_in_scrolling_layout")
        if win["workspace_id"] != ws["id"] or win["is_floating"] or not pos:
            continue
        c, t = pos
        col = cols.setdefault(c, {"idx": c, "tile": t, "ids": []})
        col["ids"].append(win["id"])
        if t <= col["tile"]:
            col["tile"] = t
            col["p"] = (win["layout"]["tile_size"][0] + GAP) / (width - GAP)
        if win["is_focused"]:
            focused_col, focused_win = c, win["id"]

    pages, acc = [], 0.0
    for c in sorted(cols):
        col = cols[c]
        if not pages or acc + col["p"] > 1 + TOL:
            pages.append([])
            acc = 0.0
        pages[-1].append(col)
        acc += col["p"]
    return pages, focused_col, focused_win


def page_index(pages, col_idx):
    return next(i for i, page in enumerate(pages) if any(c["idx"] == col_idx for c in page))


def show(page, going_right, focus_win=None):
    # Avec center-focused-column "never", focaliser la dernière colonne colle la
    # page au bord droit, puis la première la garde entièrement visible.
    if going_right:
        act("focus-column", str(page[-1]["idx"]))
    act("focus-column", str(page[0]["idx"]))
    if focus_win is not None:
        act("focus-window", "--id", str(focus_win))


def fill(page):
    for col in page:
        act("set-window-width", "--id", str(col["ids"][0]), f"{100 / len(page):.4f}%")


def navigate(step):
    pages, fcol, _ = state()
    if fcol is None:
        return
    j = page_index(pages, fcol) + step
    if 0 <= j < len(pages):
        show(pages[j], step > 0)


def move(step):
    pages, fcol, fwin = state()
    if fcol is None:
        return
    i = page_index(pages, fcol)
    src = pages[i]
    col = next(c for c in src if c["idx"] == fcol)
    j = i + step

    if 0 <= j < len(pages):
        # On franchit juste la frontière : fin de la page source <-> début de la cible.
        target_idx = src[-1]["idx"] if step > 0 else src[0]["idx"]
        dst = pages[j]
        dst.insert(0 if step > 0 else len(dst), col)
    else:
        if len(src) == 1:
            return  # déjà seule sur la page du bord
        target_idx = sum(len(p) for p in pages) if step > 0 else 1
        dst = [col]
        pages.insert(len(pages) if step > 0 else 0, dst)
    src.remove(col)

    act("move-column-to-index", str(target_idx))
    fill(src)
    fill(dst)

    pages = [p for p in pages if p]
    n = 1
    for page in pages:
        for c in page:
            c["idx"] = n
            n += 1
    show(dst, step > 0, fwin)


def normalize():
    pages, _, fwin = state()
    for page in pages:
        fill(page)
    if fwin is not None:
        act("focus-window", "--id", str(fwin))


def main():
    cmd = sys.argv[1] if len(sys.argv) > 1 else ""
    actions = {
        "next": lambda: navigate(1),
        "prev": lambda: navigate(-1),
        "move-next": lambda: move(1),
        "move-prev": lambda: move(-1),
        "normalize": normalize,
    }
    if cmd not in actions:
        sys.exit(__doc__)
    actions[cmd]()


if __name__ == "__main__":
    main()
