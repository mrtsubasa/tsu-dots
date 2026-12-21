#!/usr/bin/env python3
"""Coach micro : tu dis ce qui te gêne, il retouche les réglages fins de VoxMix.

  sono-coach.py tune <retour>... [--note "texte"]   un tour de coaching (retours : voir FEEDBACK)
  sono-coach.py undo                                revient au réglage d'avant le dernier tour
  sono-coach.py reset                               efface les retouches et l'historique
  sono-coach.py status                              {claude, rounds}

Avec une clé API (ANTHROPIC_API_KEY, ou le fichier ~/.config/voxmix/anthropic-key), c'est
Claude qui décide à partir des mesures de ta voix, de la voix de référence et de l'historique.
Sinon, des règles simples font un pas dans la bonne direction.
Sortie : une ligne JSON {ok, source, message, tip, tuning} ou {ok: false, error}.
"""
import json
import os
import socket
import sys
import time
from pathlib import Path

SOCKET = os.environ.get("VOXMIX_SOCKET") or os.path.join(os.environ.get("XDG_RUNTIME_DIR", "/tmp"), "voxmix.sock")
HISTORY = Path.home() / ".cache" / "voxmix" / "coach.json"
KEY_FILE = Path.home() / ".config" / "voxmix" / "anthropic-key"
MODEL = "claude-opus-5-5"

# Ce que l'utilisateur peut dire, ce que font les règles sans Claude, et le petit pas.
FEEDBACK = {
    "sourd": ("Sourd, étouffé, la voix est derrière", "plus de présence et d'air", {"presence_db": 1.5, "air_db": 1.0, "clarity": 0.15, "mud_db": -1.0}),
    "fin": ("Trop fin, pas assez grave ni chaud", "plus de chaleur", {"warmth_db": 1.5, "body": 0.15}),
    "irregulier": ("Volume irrégulier : trop bas puis trop fort", "niveleur et compression", {"leveler": 0.2, "density": 0.25}),
    "bruit": ("Bruits : clavier, souffle, pièce", "débruitage plus profond", {"denoise_db": 6.0, "declick": 0.1}),
    "souffle": ("On entend mes respirations", "respirations baissées", {"debreath": 0.3}),
    "agressif": ("Trop agressif, ça siffle sur les S", "aigus adoucis, de-esser plus fort", {"presence_db": -1.5, "deess_db": 2.0, "air_db": -1.0}),
    "boomy": ("Trop grave, ça bourdonne", "moins de graves", {"warmth_db": -1.5, "mud_db": -1.5, "body": -0.15}),
    "faible": ("Pas assez fort à côté du jeu", "plus fort", {"loudness_db": 1.5, "density": 0.15}),
    "ecrase": ("Trop compressé, ça pompe", "compression relâchée", {"density": -0.3, "leveler": -0.1}),
    "plosives": ("Les P et les B claquent", "anti-plosives", {"plosive": 0.3}),
    "parfait": ("C'est bien comme ça", "", {}),
}

FIELDS = {
    "warmth_db": (-6, 6, "étagère grave à 140 Hz : chaleur, poitrine"),
    "mud_db": (-6, 6, "cloche 300 Hz : négatif retire l'effet carton"),
    "presence_db": (-6, 6, "cloche 3,2 kHz : intelligibilité, voix devant"),
    "air_db": (-6, 6, "étagère 10 kHz : brillance (ignorée en boost si le micro ne monte pas)"),
    "body": (0, 1, "harmoniques de poitrine (Polish)"),
    "clarity": (0, 1, "exciteur d'aigus (Polish), limité à 0,3 sur un micro qui s'arrête avant 6,3 kHz"),
    "leveler": (0, 1, "niveleur lent (Polish), corrige la distance au micro"),
    "density": (-1, 1, "compression : -1 lâche, 1 radio très dense"),
    "deess_db": (-4, 6, "de-esser plus ou moins fort"),
    "denoise_db": (-12, 24, "plancher du débruitage DeepFilterNet (24 dB de base) : plus = clavier plus bas mais voix plus abîmée"),
    "debreath": (0, 1, "baisse les respirations entre les mots"),
    "declick": (0, 1, "retire les clics de bouche"),
    "plosive": (0, 1, "adoucit les P et B"),
    "loudness_db": (-6, 6, "plus ou moins fort dans le limiteur final (plafond -1 dB)"),
    "match_share": (0, 1, "à quel point on se cale sur la voix de référence"),
}
STYLES = ["keep", "natural", "studio", "podcast", "radio", "stream"]


def send(obj):
    with socket.socket(socket.AF_UNIX, socket.SOCK_STREAM) as s:
        s.settimeout(20)
        s.connect(SOCKET)
        s.sendall((json.dumps(obj) + "\n").encode())
        buf = b""
        while not buf.endswith(b"\n"):
            chunk = s.recv(1 << 20)
            if not chunk:
                break
            buf += chunk
    return json.loads(buf or b"{}")


def done(obj):
    print(json.dumps(obj, ensure_ascii=False))
    sys.exit(0 if obj.get("ok") else 1)


def api_key():
    if os.environ.get("ANTHROPIC_API_KEY") or os.environ.get("ANTHROPIC_AUTH_TOKEN"):
        return None  # le SDK les lit tout seul
    try:
        return KEY_FILE.read_text().strip() or None
    except OSError:
        return None


def claude_available():
    try:
        import anthropic  # noqa: F401
    except ImportError:
        return False
    return bool(os.environ.get("ANTHROPIC_API_KEY") or os.environ.get("ANTHROPIC_AUTH_TOKEN") or api_key())


def load_history():
    try:
        return json.loads(HISTORY.read_text())
    except (OSError, ValueError):
        return []


def save_history(h):
    HISTORY.parent.mkdir(parents=True, exist_ok=True)
    HISTORY.write_text(json.dumps(h[-20:], ensure_ascii=False, indent=1))


def by_rules(tuning, feedback):
    new = dict(tuning)
    for f in feedback:
        for k, step in FEEDBACK[f][2].items():
            lo, hi, _ = FIELDS[k]
            new[k] = max(lo, min(hi, new.get(k, 0) + step))
    if feedback == ["parfait"]:
        return new, "Noté : on garde ce réglage.", ""
    did = ", ".join(FEEDBACK[f][1] for f in feedback if FEEDBACK[f][1])
    return new, f"Petit pas : {did}.", "Réécoute-toi avec le test de voix, et redis-moi."


SYSTEM = """Tu es ingénieur du son pour un streamer francophone. Tu règles la chaîne micro de VoxMix \
(gain → débruitage DeepFilterNet → Polish → EQ de ton → EQ de correction ou de correspondance → \
compresseur → de-esser → limiteur à -1 dBFS). Tu ne touches qu'aux réglages fins ci-dessous, \
appliqués par-dessus le style ; le moteur les borne de toute façon.

But : la voix la plus agréable possible en appel et en stream : pleine, claire, régulière, \
sans bruit de clavier ni sifflantes, comme un bon micro broadcast bien réglé.

Méthode :
- Pars des mesures : voice_bands_rel_500_1k est le spectre de sa voix (0 = moyenne 500 Hz-1 kHz), \
balanced_voice_curve une voix équilibrée lue de la même façon, reference la voix d'un pote qu'il \
kiffe si elle existe (alors la chaîne s'y cale déjà à match_share). spread_db = écart fort/faible \
de sa parole (une voix broadcast est sous 8 dB). top_hz = où son micro s'arrête : ne compte pas \
sur des aigus au-delà.
- Réponds d'abord à ses retours, du plus gênant au moins gênant, puis corrige ce que les mesures \
montrent clairement.
- Pas raisonnables : 1 à 2 dB par tour sur l'EQ, 0,1 à 0,25 sur les curseurs 0..1. Plus seulement \
s'il redit la même plainte après un tour sans effet. Ne défais pas ce qu'il a dit aimer \
(« parfait » dans l'historique).
- Débruitage : chaque +6 dB baisse le clavier mais amincit la voix ; compense par warmth/body \
s'il se plaint aussi d'une voix fine.
- style : "keep" sauf si un autre style répond clairement à sa demande.

Rends le réglage complet (tous les champs, valeurs absolues), un message de 1 à 2 phrases en \
français familier qui dit ce que tu as changé et pourquoi, et un conseil d'écoute ou de \
placement du micro court (ou une chaîne vide)."""


def by_claude(data, feedback, note, history):
    import anthropic

    key = api_key()
    client = anthropic.Anthropic(api_key=key) if key else anthropic.Anthropic()
    fields = "\n".join(f"- {k} ({lo}..{hi}) : {d}" for k, (lo, hi, d) in FIELDS.items())
    prompt = {
        "retours": [FEEDBACK[f][0] for f in feedback],
        "note_libre": note,
        "micro": data.get("mic"),
        "mesures": data["analysis"],
        "chaine_actuelle": data["chain"],
        "historique": [{k: h[k] for k in ("feedback", "note", "after", "message") if k in h} for h in history[-8:]],
    }
    schema = {
        "type": "object",
        "properties": {
            "tuning": {
                "type": "object",
                "properties": {k: {"type": "number"} for k in FIELDS},
                "required": list(FIELDS),
                "additionalProperties": False,
            },
            "style": {"type": "string", "enum": STYLES},
            "message": {"type": "string"},
            "tip": {"type": "string"},
        },
        "required": ["tuning", "style", "message", "tip"],
        "additionalProperties": False,
    }
    response = client.beta.messages.create(
        model=MODEL,
        max_tokens=16000,
        betas=["server-side-fallback-2026-07-01"],
        fallbacks="default",
        output_config={"effort": "medium", "format": {"type": "json_schema", "schema": schema}},
        system=SYSTEM + "\n\nRéglages fins :\n" + fields,
        messages=[{"role": "user", "content": json.dumps(prompt, ensure_ascii=False)}],
    )
    if response.stop_reason == "refusal":
        raise RuntimeError("Claude a refusé la demande")
    if response.stop_reason == "max_tokens":
        raise RuntimeError("réponse coupée")
    text = next(b.text for b in response.content if b.type == "text")
    out = json.loads(text)
    return out["tuning"], out.get("style", "keep"), out["message"], out.get("tip", "")


def tune(feedback, note):
    unknown = [f for f in feedback if f not in FEEDBACK]
    if unknown or not (feedback or note):
        done({"ok": False, "error": "Retours possibles : " + ", ".join(FEEDBACK)})
    try:
        data = send({"cmd": "assist.data"})
    except OSError:
        done({"ok": False, "error": "VoxMix ne tourne pas : allume la sono d'abord."})
    if not data.get("ok"):
        done(data)
    before = data["analysis"]["tuning"]
    history = load_history()
    source, style, warn = "règles", "keep", ""
    if claude_available():
        import anthropic

        try:
            tuning, style, message, tip = by_claude(data, feedback, note, history)
            source = "claude"
        except anthropic.AuthenticationError:
            warn = "clé API refusée"
        except anthropic.RateLimitError:
            warn = "trop de demandes, réessaie dans une minute"
        except anthropic.APIStatusError as e:
            warn = f"erreur API {e.status_code}"
        except anthropic.APIConnectionError:
            warn = "pas de réseau"
        except (RuntimeError, ValueError, KeyError, StopIteration) as e:
            warn = str(e) or "réponse illisible"
    if source == "règles":
        tuning, message, tip = by_rules(before, feedback)
        if warn:
            message = f"Claude indisponible ({warn}), règles simples : " + message[0].lower() + message[1:]
    if style in STYLES[1:]:
        send({"cmd": "mic.style", "name": style})
    r = send({"cmd": "mic.tune", "tuning": tuning})
    if not r.get("ok"):
        done(r)
    after = send({"cmd": "assist.data"}).get("analysis", {}).get("tuning", tuning)
    history.append({"time": int(time.time()), "feedback": feedback, "note": note, "before": before, "after": after, "source": source, "message": message})
    save_history(history)
    done({"ok": True, "source": source, "message": message, "tip": tip, "tuning": after})


def undo():
    history = load_history()
    if not history:
        done({"ok": False, "error": "Rien à annuler."})
    last = history.pop()
    try:
        r = send({"cmd": "mic.tune", "tuning": last["before"]})
    except OSError:
        done({"ok": False, "error": "VoxMix ne tourne pas."})
    if r.get("ok"):
        save_history(history)
    done({"ok": r.get("ok", False), "source": "annulé", "message": "Retour au réglage d'avant.", "tip": "", "error": r.get("error")})


def main():
    a = sys.argv[1:]
    if a[:1] == ["tune"]:
        note = ""
        if "--note" in a:
            i = a.index("--note")
            note = " ".join(a[i + 1:i + 2])
            a = a[:i] + a[i + 2:]
        tune(a[1:], note.strip()[:500])
    elif a == ["undo"]:
        undo()
    elif a == ["reset"]:
        try:
            r = send({"cmd": "mic.tune", "reset": True})
        except OSError:
            done({"ok": False, "error": "VoxMix ne tourne pas."})
        save_history([])
        done({"ok": r.get("ok", False), "source": "remis à zéro", "message": "Retouches effacées.", "tip": "", "error": r.get("error")})
    elif a == ["status"]:
        done({"ok": True, "claude": claude_available(), "rounds": len(load_history()), "feedback": [{"id": k, "label": v[0]} for k, v in FEEDBACK.items()]})
    else:
        print(__doc__, file=sys.stderr)
        sys.exit(2)


if __name__ == "__main__":
    main()
