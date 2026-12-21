#!/usr/bin/env python3
"""
companion.py — moteur du compagnon de bureau (widget « companion »).

On donne un nom de personnage (et l'œuvre si besoin) dans le Studio ; le
script résout le perso, récupère des illustrations SFW et fait écrire par
l'IA une fiche de personnalité (system prompt + répliques toutes faites pour
les réactions du bureau). Tout est mis en cache par perso.

Sortie : JSON sur stdout (une ligne par étape pour « summon »).

Commandes
  summon <nom> [œuvre] [provider] [modèle]
        -> {"step": "…"}* puis {"ok", "slug", "persona", "images"}
  chat <provider> <modèle>   (stdin : {"slug", "history":[{role,text}], "message", "context"})
        -> {"ok", "text"}
  show <slug>                -> {"ok", "slug", "persona", "images"}

Sources : Safebooru (illustrations, rating général uniquement), AniList
(fiche des persos d'anime/manga). Cache : ~/.local/share/catalyst/companion/<slug>/.
IA : Claude Code (`claude -p`, isolé de la config) ou Ollama local.
"""

import json
import os
import re
import shutil
import subprocess
import sys
import unicodedata
import urllib.parse
import urllib.request

HOME = os.path.expanduser("~")
CACHE = os.path.join(os.environ.get("XDG_DATA_HOME") or os.path.join(HOME, ".local", "share"), "catalyst", "companion")
UA = "Mozilla/5.0 (X11; Linux x86_64) Catalyst-companion/1.0"
MAX_IMAGES = 6


def out(obj):
    sys.stdout.write(json.dumps(obj, ensure_ascii=False) + "\n")
    sys.stdout.flush()


def fail(msg):
    out({"ok": False, "error": msg})
    sys.exit(1)


def slugify(s):
    s = unicodedata.normalize("NFKD", s).encode("ascii", "ignore").decode()
    return re.sub(r"[^a-z0-9]+", "-", s.lower()).strip("-")[:48] or "perso"


def http(url, data=None, headers=None, timeout=15):
    h = {"User-Agent": UA}
    h.update(headers or {})
    req = urllib.request.Request(url, data=data, headers=h)
    with urllib.request.urlopen(req, timeout=timeout) as r:
        return r.read()


def http_json(url, body=None, timeout=15):
    data = json.dumps(body).encode() if body is not None else None
    return json.loads(http(url, data, {"Content-Type": "application/json"} if data else None, timeout).decode())


# ------------------------------------------------------------------ IA --

def claude_bin():
    return shutil.which("claude") or os.path.join(HOME, ".local/share/mise/installs/claude/latest/claude")


def llm(provider, model, system, prompt, timeout=120):
    """Une réponse texte. `claude` = Claude Code isolé (sans outils ni config) ; `ollama` = local."""
    if provider == "ollama":
        body = {"model": model or "qwen3.5:35b", "stream": False, "think": False,
                "messages": [{"role": "system", "content": system}, {"role": "user", "content": prompt}]}
        r = http_json("http://localhost:11434/api/chat", body, timeout=timeout)
        if r.get("error"):
            raise RuntimeError(r["error"])
        return (r.get("message") or {}).get("content", "").strip()
    cmd = [claude_bin(), "-p", prompt, "--model", model or "haiku", "--system-prompt", system,
           "--setting-sources", "", "--tools", "", "--no-session-persistence", "--output-format", "text"]
    p = subprocess.run(cmd, capture_output=True, text=True, timeout=timeout, cwd=CACHE)
    text = (p.stdout or "").strip()
    if p.returncode != 0 or not text:
        raise RuntimeError((p.stderr or "").strip()[:200] or "réponse vide de l'IA")
    return text


def llm_json(provider, model, system, prompt, timeout=150):
    text = llm(provider, model, system, prompt, timeout)
    m = re.search(r"\{.*\}", text, re.S)
    if not m:
        raise RuntimeError("l'IA n'a pas renvoyé de JSON")
    return json.loads(m.group(0))


# ------------------------------------------------------------ sources --

def booru_tags(query):
    """Tags de perso Safebooru qui commencent par `query` -> [(tag, nb)]."""
    q = urllib.parse.quote(query.lower().replace(" ", "_"))
    try:
        res = json.loads(http(f"https://safebooru.org/autocomplete.php?q={q}", timeout=10).decode())
    except Exception:
        return []
    tags = []
    for it in res:
        m = re.match(r"^(.*) \((\d+)\)$", it.get("label", ""))
        if m:
            tags.append((it.get("value") or m.group(1), int(m.group(2))))
    return tags


def pick_tag(guess, name, work):
    """Valide la proposition de l'IA contre Safebooru ; sinon meilleur tag plausible."""
    cands = []
    for q in filter(None, [guess, name.lower().replace(" ", "_")]):
        cands += booru_tags(q)
    if guess:
        for tag, n in cands:
            if tag == guess and n > 0:
                return tag
    words = [w for w in re.split(r"\W+", (work or "").lower()) if len(w) > 2]
    base = name.lower().replace(" ", "_")
    best, score = None, -1
    for tag, n in cands:
        if "cosplay" in tag:
            continue
        s = n
        if tag.startswith(base):
            s *= 4
        if words and any(w in tag for w in words):
            s *= 20
        if s > score:
            best, score = tag, s
    return best


def booru_posts(query):
    tags = urllib.parse.quote_plus(query)
    url = f"https://safebooru.org/index.php?page=dapi&s=post&q=index&json=1&limit=60&tags={tags}"
    try:
        return json.loads(http(url, timeout=15).decode() or "[]")
    except Exception:
        return []


def booru_images(tag, dest):
    posts = booru_posts(f"{tag} solo sort:score")
    if len(posts) < 3:                     # perso peu dessiné : on accepte les images de groupe
        seen = {p.get("id") for p in posts}
        posts += [p for p in booru_posts(f"{tag} sort:score") if p.get("id") not in seen]
    # portraits d'abord (plus haut que large), rating général uniquement
    posts = [p for p in posts if p.get("rating") in ("general", "safe")]
    posts.sort(key=lambda p: (int(p.get("height", 0)) >= int(p.get("width", 1)), int(p.get("score") or 0)), reverse=True)
    saved = []
    for p in posts:
        if len(saved) >= MAX_IMAGES:
            break
        src = p.get("sample_url") or p.get("file_url")
        if not src or not re.search(r"\.(jpe?g|png|webp)$", src, re.I):
            continue
        ext = os.path.splitext(src)[1].lower()
        path = os.path.join(dest, f"img_{len(saved)}{ext}")
        try:
            data = http(src, timeout=20)
        except Exception:
            continue
        if len(data) < 4096:
            continue
        with open(path, "wb") as f:
            f.write(data)
        saved.append(path)
    return saved


def anilist(name):
    q = """query($s:String){Page(perPage:5){characters(search:$s,sort:FAVOURITES_DESC){
      name{full native alternative} favourites image{large}
      media(perPage:2){nodes{title{romaji english}}} description(asHtml:false)}}}"""
    try:
        r = http_json("https://graphql.anilist.co", {"query": q, "variables": {"s": name}}, timeout=12)
        return ((r.get("data") or {}).get("Page") or {}).get("characters") or []
    except Exception:
        return []


def clean_desc(s):
    s = re.sub(r"~!.*?!~", "", s or "", flags=re.S)          # spoilers AniList
    s = re.sub(r"\[([^\]]+)\]\([^)]+\)", r"\1", s)
    s = re.sub(r"__|\*\*|<[^>]+>", "", s)
    return re.sub(r"\n{3,}", "\n\n", s).strip()[:2500]


# -------------------------------------------------------------- persona --

RESOLVE_SYS = ("Tu identifies des personnages de fiction (anime, manga, jeux vidéo, VTubers, Vocaloid/UTAU…). "
               "Réponds UNIQUEMENT avec un objet JSON, sans texte autour.")

PERSONA_SYS = ("Tu écris des fiches de personnage pour un compagnon de bureau animé. Tu connais bien les œuvres. "
               "Reste fidèle au caractère canonique du perso, sans contenu sexuel ni spoiler majeur. "
               "Réponds UNIQUEMENT avec un objet JSON valide, sans texte autour.")


def resolve(name, work, provider, model):
    prompt = (f"Personnage demandé : « {name} »" + (f", œuvre indiquée : « {work} »" if work else "") + ".\n"
              "L'œuvre indiquée PRIME sur la popularité, même en abréviation (NGNL = No Game No Life, HSR = Honkai: Star Rail…) "
              "et même si le nom est une variante de romanisation (Teto pour Tet, etc.). "
              "Sans œuvre indiquée, prends le perso le plus connu.\n"
              'Renvoie {"name": nom officiel en alphabet latin, "work": œuvre d\'origine (titre usuel), '
              '"booru_tag": tag Danbooru/Safebooru exact du perso (ex. silver_wolf_(honkai:_star_rail)), '
              '"search": nom à chercher sur AniList (ou "" si perso de jeu sans anime), '
              '"known": true si tu connais vraiment ce perso}')
    # l'identification demande plus de culture que les répliques : modèle plus fort côté Claude
    rmodel = "sonnet" if provider == "claude" and model == "haiku" else model
    return llm_json(provider, rmodel, RESOLVE_SYS, prompt, timeout=90)


def write_persona(ident, desc, provider, model):
    prompt = (f"Personnage : {ident['name']} ({ident['work']}).\n"
              + (f"Fiche de référence (anglais) :\n{desc}\n\n" if desc else "")
              + "Il/elle vit sur le bureau Linux de l'utilisateur (un rice appelé Catalyst) comme compagnon, "
                "voit sa musique, ses appels vocaux, ses notifs, l'heure et la charge de son PC, et discute avec lui.\n"
                "Écris en français (garde les tics de langage/surnoms canoniques). Renvoie ce JSON :\n"
                '{"name": "...", "work": "...", "tagline": "une ligne qui le/la résume",\n'
                ' "system": "system prompt à la 2e personne (« Tu es … ») : personnalité, façon de parler, '
                'tics, ce qu\'il/elle aime, sa relation avec l\'utilisateur ; 120-200 mots",\n'
                ' "greeting": "première phrase quand on l\'invoque",\n'
                ' "accent": "#rrggbb couleur signature du perso",\n'
                ' "lines": {"idle": [6 répliques], "hover": [4], "poke": [4 quand on clique dessus], '
                '"music": [3, avec {title} pour le titre], "voice": [3 quand l\'utilisateur est en vocal], '
                '"notif": [3], "busy": [3 PC surchargé], "night": [3 tard la nuit], "morning": [3]}}\n'
                "Chaque réplique : courte (max 90 caractères), vivante, dans le ton exact du perso.")
    return llm_json(provider, model, PERSONA_SYS, prompt, timeout=180)


def load_card(slug):
    d = os.path.join(CACHE, slug)
    try:
        with open(os.path.join(d, "persona.json")) as f:
            persona = json.load(f)
    except (OSError, ValueError):
        return None
    imgs = sorted(os.path.join(d, n) for n in os.listdir(d) if n.startswith("img_"))
    return {"ok": True, "slug": slug, "persona": persona, "images": imgs}


def summon(name, work="", provider="claude", model="haiku"):
    os.makedirs(CACHE, exist_ok=True)
    key = slugify(name + ("-" + work if work else ""))
    alias_path = os.path.join(CACHE, "aliases.json")
    try:
        with open(alias_path) as f:
            aliases = json.load(f)
    except (OSError, ValueError):
        aliases = {}
    if key in aliases:
        card = load_card(aliases[key])
        if card:
            out(card)
            return

    out({"step": "J'identifie le personnage…"})
    ident = resolve(name, work, provider, model)
    if not ident.get("known", True):
        out({"step": "Perso peu connu de l'IA, je m'appuie sur les sources en ligne…"})
    ident.setdefault("name", name)
    ident.setdefault("work", work)
    slug = slugify(ident["name"] + "-" + (ident.get("work") or ""))
    dest = os.path.join(CACHE, slug)
    os.makedirs(dest, exist_ok=True)

    out({"step": f"{ident['name']} ({ident['work']}) : je cherche des illustrations…"})
    tag = pick_tag(ident.get("booru_tag", ""), ident["name"], ident.get("work", ""))
    images = []
    if tag:
        for old in os.listdir(dest):
            if old.startswith("img_"):
                os.remove(os.path.join(dest, old))
        images = booru_images(tag, dest)

    desc = ""
    if ident.get("search"):
        out({"step": "Je lis sa fiche…"})
        chars = anilist(ident["search"])
        words = [w for w in re.split(r"\W+", (ident.get("work") or "").lower()) if len(w) > 2]
        for c in chars:
            titles = " ".join(" ".join(filter(None, [(n.get("title") or {}).get("romaji"), (n.get("title") or {}).get("english")]))
                              for n in (c.get("media") or {}).get("nodes") or []).lower()
            if not words or any(w in titles for w in words):
                desc = clean_desc(c.get("description"))
                if not images and (c.get("image") or {}).get("large"):
                    try:
                        data = http(c["image"]["large"], timeout=15)
                        p = os.path.join(dest, "img_0.jpg")
                        with open(p, "wb") as f:
                            f.write(data)
                        images = [p]
                    except Exception:
                        pass
                break

    out({"step": f"J'écris la personnalité de {ident['name']}…"})
    persona = write_persona(ident, desc, provider, model)
    persona["tag"] = tag or ""
    # nom et œuvre viennent de l'identification, pas de la plume de l'IA
    persona["name"] = ident["name"]
    persona["work"] = ident.get("work", "")
    with open(os.path.join(dest, "persona.json"), "w") as f:
        json.dump(persona, f, ensure_ascii=False, indent=2)
    aliases[key] = slug
    with open(alias_path, "w") as f:
        json.dump(aliases, f, ensure_ascii=False, indent=2)
    out({"ok": True, "slug": slug, "persona": persona, "images": images})


# ------------------------------------------------------------------ chat --

def chat(provider, model):
    req = json.loads(sys.stdin.read() or "{}")
    card = load_card(req.get("slug", ""))
    if not card:
        fail("compagnon introuvable, invoque-le d'abord")
    p = card["persona"]
    system = (p.get("system", "") +
              f"\n\nTu es {p.get('name')} ({p.get('work')}), compagnon sur le bureau Linux de l'utilisateur. "
              "Réponds TOUJOURS en français, dans le personnage, en 1 à 3 phrases courtes, sans didascalies "
              "entre astérisques ni emojis à outrance. Ne dis jamais que tu es une IA ou un modèle de langage.")
    ctx = req.get("context") or ""
    if ctx:
        system += "\nCe que tu vois sur son PC en ce moment : " + ctx
    hist = req.get("history") or []
    msg = (req.get("message") or "").strip()
    if not msg:
        fail("message vide")
    if provider == "ollama":
        msgs = [{"role": "system", "content": system}]
        for h in hist[-16:]:
            msgs.append({"role": "assistant" if h.get("role") == "bot" else "user", "content": h.get("text", "")})
        msgs.append({"role": "user", "content": msg})
        try:
            r = http_json("http://localhost:11434/api/chat",
                          {"model": model or "qwen3.5:35b", "stream": False, "think": False, "messages": msgs}, timeout=180)
        except Exception as e:
            fail(f"Ollama : {e}")
        out({"ok": True, "text": (r.get("message") or {}).get("content", "").strip()})
        return
    transcript = "\n".join(("Lui : " if h.get("role") != "bot" else f"{p.get('name')} : ") + h.get("text", "")
                           for h in hist[-16:])
    prompt = (f"Conversation jusqu'ici :\n{transcript}\n\n" if transcript else "") + f"Lui : {msg}\n{p.get('name')} :"
    try:
        out({"ok": True, "text": llm(provider, model, system, prompt, timeout=90)})
    except Exception as e:
        fail(str(e))


def main():
    a = sys.argv[1:]
    if not a:
        fail("commande manquante")
    try:
        if a[0] == "summon" and len(a) >= 2:
            summon(a[1], a[2] if len(a) > 2 else "", a[3] if len(a) > 3 else "claude", a[4] if len(a) > 4 else "haiku")
        elif a[0] == "chat":
            chat(a[1] if len(a) > 1 else "claude", a[2] if len(a) > 2 else "haiku")
        elif a[0] == "show" and len(a) >= 2:
            out(load_card(a[1]) or {"ok": False, "error": "inconnu"})
        else:
            fail("commande inconnue")
    except SystemExit:
        raise
    except Exception as e:
        fail(str(e)[:300])


if __name__ == "__main__":
    main()
