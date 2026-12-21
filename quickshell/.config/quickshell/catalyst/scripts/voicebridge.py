#!/usr/bin/env python3
"""
voicebridge.py — qui est en vocal et qui parle, toutes plateformes confondues.

Démon lancé par rice/Voice.qml. Chaque source tourne dans sa propre boucle
(reconnexion automatique, silencieuse quand le client est fermé) et l'état
fusionné part sur stdout, une ligne JSON par changement :

  {"sources": [{"id", "label", "status", "hint", "channel", "server",
                "members": [{"id", "name", "avatar", "speaking",
                             "muted", "deaf", "self"}]}]}

status : off (client fermé) | setup (réglage à faire) | auth (autorisation
à donner) | idle (connecté, pas en vocal) | live (en vocal) | error.

Sources
  discord  client officiel, RPC local (discord-ipc-N) avec l'identifiant
           StreamKit, comme les overlays (Discover…). Première fois : fenêtre
           « Autoriser » dans Discord, déclenchée par la commande « auth discord ».
  vesktop  Vencord lu via le port de débogage local de Vesktop
           (--remote-debugging-port=9223 dans ~/.config/vesktop-flags.conf).
  ts3      TeamSpeak 3, ClientQuery (127.0.0.1:25639, clé lue dans
           ~/.ts3client/clientquery.ini).
  ts6      TeamSpeak 5/6, Remote Apps (ws://127.0.0.1:5899). Première fois :
           commande « auth ts6 » puis accepter dans TeamSpeak.
  mumble   plugin integrations/mumble (pousse sur le socket ci-dessous).
  vybe     client desktop Vybe (pousse sur le socket ci-dessous).

Les clients qui poussent eux-mêmes leur état se connectent à
$XDG_RUNTIME_DIR/catalyst-voice.sock et envoient une ligne JSON par
changement : {"source": "vybe", "channel": …, "server": …, "members": […]}
(channel null = plus en vocal). Fermer la connexion = source hors ligne.

Commandes sur stdin : « auth discord », « auth ts6 », « refresh ».
Fin de stdin = arrêt (le shell est parti).
"""

import asyncio
import configparser
import json
import os
import re
import struct
import sys
import time
import urllib.request
import uuid

HOME = os.path.expanduser("~")
RUNTIME = os.environ.get("XDG_RUNTIME_DIR") or f"/run/user/{os.getuid()}"
STATE_DIR = os.path.join(os.environ.get("XDG_STATE_HOME") or os.path.join(HOME, ".local", "state"), "catalyst", "voice")
PUSH_SOCK = os.path.join(RUNTIME, "catalyst-voice.sock")
VESKTOP_PORT = int(os.environ.get("CATALYST_VESKTOP_PORT", "9223"))
RETRY = 5.0

# identifiant d'appli de Discord StreamKit : autorisé pour les scopes RPC
STREAMKIT_ID = "207646673902501888"
STREAMKIT_TOKEN = "https://streamkit.discord.com/overlay/token"

LABELS = {
    "discord": "Discord",
    "vesktop": "Vesktop",
    "ts3": "TeamSpeak 3",
    "ts6": "TeamSpeak 6",
    "mumble": "Mumble",
    "vybe": "Vybe",
}


# ---------------------------------------------------------------- état --

class Hub:
    """État fusionné des sources ; regroupe les émissions (~30 par seconde max)."""

    def __init__(self):
        self.sources = {k: self._blank(k) for k in LABELS}
        self._pending = False
        self._last = ""
        self.wake = {k: asyncio.Event() for k in LABELS}
        self.auth_wanted = set()
        self.last_error = {}

    @staticmethod
    def _blank(sid, status="off", hint=""):
        return {"id": sid, "label": LABELS.get(sid, sid), "status": status, "hint": hint,
                "channel": "", "server": "", "members": []}

    def set(self, sid, status, hint="", channel="", server="", members=None):
        src = self.sources.setdefault(sid, self._blank(sid))
        src.update(status=status, hint=hint, channel=channel or "", server=server or "",
                   members=members or [])
        self.emit()

    def status(self, sid, status, hint=""):
        if status == "error":
            print(f"[{sid}] {hint}", file=sys.stderr, flush=True)
            self.last_error[sid] = hint
        elif status == "auth" and self.last_error.get(sid):
            hint = f"{hint} (dernier échec : {self.last_error[sid]})"
        elif status in ("live", "idle"):
            self.last_error.pop(sid, None)
        self.set(sid, status, hint)

    def emit(self):
        if self._pending:
            return
        self._pending = True
        asyncio.get_running_loop().call_later(0.033, self._flush)

    def _flush(self):
        self._pending = False
        order = list(LABELS)
        srcs = sorted(self.sources.values(), key=lambda s: order.index(s["id"]) if s["id"] in order else 99)
        line = json.dumps({"sources": srcs}, ensure_ascii=False, separators=(",", ":"))
        if line != self._last:
            self._last = line
            sys.stdout.write(line + "\n")
            sys.stdout.flush()


def member(mid, name, avatar="", speaking=False, muted=False, deaf=False, self_=False):
    return {"id": str(mid), "name": name or str(mid), "avatar": avatar or "",
            "speaking": bool(speaking), "muted": bool(muted), "deaf": bool(deaf), "self": bool(self_)}


def load_json(name, default=None):
    try:
        with open(os.path.join(STATE_DIR, name)) as f:
            return json.load(f)
    except (OSError, ValueError):
        return default


def save_json(name, obj):
    os.makedirs(STATE_DIR, mode=0o700, exist_ok=True)
    path = os.path.join(STATE_DIR, name)
    tmp = path + ".tmp"
    fd = os.open(tmp, os.O_WRONLY | os.O_CREAT | os.O_TRUNC, 0o600)
    with os.fdopen(fd, "w") as f:
        json.dump(obj, f)
    os.replace(tmp, path)


def drop_json(name):
    try:
        os.remove(os.path.join(STATE_DIR, name))
    except OSError:
        pass


def process_running(name):
    """Vrai si un process dont l'exécutable contient `name` tourne."""
    for pid in os.listdir("/proc"):
        if not pid.isdigit():
            continue
        try:
            with open(f"/proc/{pid}/cmdline", "rb") as f:
                exe = f.read().split(b"\0", 1)[0].decode(errors="ignore")
        except OSError:
            continue
        if name in os.path.basename(exe).lower():
            return True
    return False


async def nap(hub, sid, secs=RETRY):
    """Attend avant de retenter ; une commande « auth »/« refresh » réveille tout de suite."""
    ev = hub.wake[sid]
    try:
        await asyncio.wait_for(ev.wait(), secs)
    except asyncio.TimeoutError:
        pass
    ev.clear()


async def wait_auth(hub, sid, alive):
    """Attend la commande « auth <sid> » ; abandonne si la connexion `alive` se termine."""
    while sid not in hub.auth_wanted:
        ev = asyncio.ensure_future(hub.wake[sid].wait())
        done, _ = await asyncio.wait({ev, alive}, return_when=asyncio.FIRST_COMPLETED)
        hub.wake[sid].clear()
        if alive in done:
            ev.cancel()
            raise ConnectionError("client fermé")
    hub.auth_wanted.discard(sid)


def http_json(url, body=None, timeout=4):
    data = json.dumps(body).encode() if body is not None else None
    # l'agent « Python-urllib » par défaut est refusé (403) par Cloudflare chez Discord
    headers = {"User-Agent": "Mozilla/5.0 (X11; Linux x86_64) Catalyst-voicebridge/1.0"}
    if data:
        headers["Content-Type"] = "application/json"
    req = urllib.request.Request(url, data=data, headers=headers)
    with urllib.request.urlopen(req, timeout=timeout) as r:
        return json.loads(r.read().decode())


# ------------------------------------------------------- Discord (RPC) --

class DiscordIpc:
    """Socket discord-ipc-N : trames (op, longueur, JSON) + appels avec nonce."""

    def __init__(self, reader, writer, on_event):
        self.r, self.w = reader, writer
        self.on_event = on_event
        self.pending = {}
        self.task = None

    async def send(self, op, obj):
        raw = json.dumps(obj).encode()
        self.w.write(struct.pack("<II", op, len(raw)) + raw)
        await self.w.drain()

    async def read(self):
        head = await self.r.readexactly(8)
        op, size = struct.unpack("<II", head)
        body = await self.r.readexactly(size)
        return op, json.loads(body.decode() or "{}")

    async def handshake(self, client_id):
        await self.send(0, {"v": 1, "client_id": client_id})
        op, msg = await asyncio.wait_for(self.read(), 5)
        if op != 1 or msg.get("evt") != "READY":
            raise ConnectionError(msg.get("message") or "handshake refusé")
        return msg.get("data") or {}

    def start(self):
        self.task = asyncio.ensure_future(self._loop())
        return self.task

    async def _loop(self):
        try:
            while True:
                op, msg = await self.read()
                if op == 3:                       # ping
                    await self.send(4, msg)
                    continue
                if op == 2:
                    raise ConnectionError(msg.get("message") or "fermé par Discord")
                nonce = msg.get("nonce")
                if nonce and nonce in self.pending:
                    self.pending.pop(nonce).set_result(msg)
                elif msg.get("cmd") == "DISPATCH":
                    self.on_event(msg.get("evt"), msg.get("data") or {})
        finally:
            for fut in self.pending.values():
                if not fut.done():
                    fut.set_exception(ConnectionError("socket fermé"))
            self.pending.clear()

    async def call(self, cmd, args=None, evt=None, timeout=10):
        nonce = str(uuid.uuid4())
        fut = asyncio.get_running_loop().create_future()
        self.pending[nonce] = fut
        payload = {"cmd": cmd, "args": args or {}, "nonce": nonce}
        if evt:
            payload["evt"] = evt
        await self.send(1, payload)
        msg = await asyncio.wait_for(fut, timeout)
        if msg.get("evt") == "ERROR":
            raise RuntimeError((msg.get("data") or {}).get("message") or "erreur RPC")
        return msg.get("data") or {}

    def close(self):
        if self.task:
            self.task.cancel()
        try:
            self.w.close()
        except Exception:
            pass


def discord_avatar(user):
    uid = str(user.get("id") or "0")
    h = user.get("avatar")
    if h:
        return f"https://cdn.discordapp.com/avatars/{uid}/{h}.png?size=64"
    try:
        idx = (int(uid) >> 22) % 6
    except ValueError:
        idx = 0
    return f"https://cdn.discordapp.com/embed/avatars/{idx}.png"


def ipc_paths():
    dirs = [RUNTIME, os.path.join(RUNTIME, "app", "com.discordapp.Discord"),
            os.path.join(RUNTIME, "snap.discord"), "/tmp"]
    for d in dirs:
        for i in range(10):
            p = os.path.join(d, f"discord-ipc-{i}")
            if os.path.exists(p):
                yield p


async def discord_source(hub):
    sid = "discord"
    while True:
        ipc = None
        try:
            ipc = await discord_connect()
            if ipc is None:
                hub.status(sid, "off", "Discord fermé")
                await nap(hub, sid)
                continue
            await discord_session(hub, sid, ipc)
        except asyncio.CancelledError:
            raise
        except Exception as e:
            hub.status(sid, "error", str(e)[:120])
        finally:
            if ipc:
                ipc.close()
        await nap(hub, sid)


async def discord_connect():
    """Premier socket qui est le vrai client (les arRPC de Vesktop sont ignorés)."""
    for path in ipc_paths():
        try:
            reader, writer = await asyncio.open_unix_connection(path)
        except OSError:
            continue
        ipc = DiscordIpc(reader, writer, None)
        try:
            ready = await ipc.handshake(STREAMKIT_ID)
        except Exception:
            ipc.close()
            continue
        user = ready.get("user") or {}
        if "arrpc" in str(user.get("username", "")).lower():
            ipc.close()
            continue
        return ipc
    return None


async def discord_session(hub, sid, ipc):
    st = {"channel": None, "server": "", "name": "", "members": {}, "speaking": set(), "me": ""}
    subs = []
    guild_names = {}

    def publish():
        if not st["channel"]:
            hub.status(sid, "idle", "Pas en vocal")
            return
        out = []
        for uid, m in st["members"].items():
            out.append(dict(m, speaking=uid in st["speaking"], self=uid == st["me"]))
        out.sort(key=lambda m: (not m["self"], m["name"].lower()))
        hub.set(sid, "live", channel=st["name"], server=st["server"], members=out)

    def put_state(vs):
        user = vs.get("user") or {}
        uid = str(user.get("id") or "")
        if not uid:
            return
        v = vs.get("voice_state") or {}
        st["members"][uid] = member(
            uid, vs.get("nick") or user.get("global_name") or user.get("username"),
            discord_avatar(user),
            muted=v.get("self_mute") or v.get("mute") or vs.get("mute"),
            deaf=v.get("self_deaf") or v.get("deaf"))

    resync = asyncio.Event()

    def on_event(evt, data):
        if evt in ("VOICE_STATE_CREATE", "VOICE_STATE_UPDATE"):
            put_state(data)
        elif evt == "VOICE_STATE_DELETE":
            uid = str((data.get("user") or {}).get("id") or "")
            st["members"].pop(uid, None)
            st["speaking"].discard(uid)
        elif evt == "SPEAKING_START":
            st["speaking"].add(str(data.get("user_id")))
        elif evt == "SPEAKING_STOP":
            st["speaking"].discard(str(data.get("user_id")))
        elif evt == "VOICE_CHANNEL_SELECT":
            resync.set()
            return
        else:
            return
        publish()

    ipc.on_event = on_event
    ipc.start()

    # authentification : jeton en cache, sinon autorisation sur demande
    token = (load_json("discord.json") or {}).get("access_token")
    auth = None
    if token:
        try:
            auth = await ipc.call("AUTHENTICATE", {"access_token": token})
        except RuntimeError:
            drop_json("discord.json")
            token = None
    if not token:
        if sid not in hub.auth_wanted:
            hub.status(sid, "auth", "Autoriser l'accès au vocal dans Discord")
        await wait_auth(hub, sid, ipc.task)
        hub.status(sid, "auth", "Clique « Autoriser » dans Discord…")
        res = await ipc.call("AUTHORIZE", {"client_id": STREAMKIT_ID,
                                           "scopes": ["rpc", "messages.read", "rpc.notifications.read"],
                                           "prompt": "none"}, timeout=180)
        code = res.get("code")
        tok = await asyncio.get_running_loop().run_in_executor(
            None, lambda: http_json(STREAMKIT_TOKEN, {"code": code}, timeout=10))
        token = tok.get("access_token")
        if not token:
            raise RuntimeError("échange du jeton refusé")
        save_json("discord.json", {"access_token": token, "at": int(time.time())})
        auth = await ipc.call("AUTHENTICATE", {"access_token": token})
    st["me"] = str(((auth or {}).get("user") or {}).get("id") or "")
    await ipc.call("SUBSCRIBE", evt="VOICE_CHANNEL_SELECT")

    async def select():
        for evt, cid in subs:
            try:
                await ipc.call("UNSUBSCRIBE", {"channel_id": cid}, evt=evt)
            except Exception:
                pass
        subs.clear()
        ch = await ipc.call("GET_SELECTED_VOICE_CHANNEL")
        st["members"].clear()
        st["speaking"].clear()
        if not ch or not ch.get("id"):
            st["channel"] = None
            publish()
            return
        cid = ch["id"]
        st["channel"] = cid
        st["name"] = ch.get("name") or ""
        gid = ch.get("guild_id")
        if gid:
            if gid not in guild_names:
                try:
                    guild_names[gid] = (await ipc.call("GET_GUILD", {"guild_id": gid})).get("name") or ""
                except Exception:
                    guild_names[gid] = ""
            st["server"] = guild_names[gid]
        else:
            st["server"] = "Appel privé"
        for vs in ch.get("voice_states") or []:
            put_state(vs)
        if not st["name"]:
            st["name"] = ", ".join(m["name"] for u, m in st["members"].items() if u != st["me"]) or "Appel"
        for evt in ("VOICE_STATE_CREATE", "VOICE_STATE_UPDATE", "VOICE_STATE_DELETE",
                    "SPEAKING_START", "SPEAKING_STOP"):
            await ipc.call("SUBSCRIBE", {"channel_id": cid}, evt=evt)
            subs.append((evt, cid))
        publish()

    await select()
    while True:
        waiter = asyncio.ensure_future(resync.wait())
        done, _ = await asyncio.wait({waiter, ipc.task}, return_when=asyncio.FIRST_COMPLETED)
        if ipc.task in done:
            waiter.cancel()
            ipc.task.result()            # relance l'erreur de lecture
            return
        resync.clear()
        await asyncio.sleep(0.15)        # laisse Discord finir de changer de salon
        await select()


# ------------------------------------------------- Vesktop (Vencord) --

VESKTOP_INJECT = r"""
(() => {
  if (window.__catalystVoice) return "ok";
  const V = window.Vencord;
  if (!V || !V.Webpack) return "novencord";
  const W = V.Webpack, C = W.Common || {};
  const st = n => { try { return C[n] || W.findStore(n); } catch (e) { return null; } };
  const VS = st("VoiceStateStore"), SP = st("SpeakingStore"), SC = st("SelectedChannelStore"),
        CH = st("ChannelStore"), GU = st("GuildStore"), US = st("UserStore"), GM = st("GuildMemberStore");
  if (!VS || !SC || !US) return "nostore";
  const uname = u => u ? (u.globalName || u.username) : "";
  const snap = () => {
    const cid = SC.getVoiceChannelId();
    if (!cid) return { channel: null };
    const ch = CH && CH.getChannel(cid);
    const gid = (ch && ch.guild_id) || null;
    const g = gid && GU ? GU.getGuild(gid) : null;
    const me = US.getCurrentUser();
    const states = VS.getVoiceStatesForChannel(cid) || {};
    const members = Object.values(states).map(s => {
      const u = US.getUser(s.userId);
      let avatar = "";
      try { avatar = u && u.getAvatarURL ? u.getAvatarURL(gid, 64, false) : ""; } catch (e) {}
      return { id: s.userId, name: (gid && GM && GM.getNick(gid, s.userId)) || uname(u) || s.userId, avatar,
               speaking: !!(SP && SP.isSpeaking(s.userId)), muted: !!(s.selfMute || s.mute),
               deaf: !!(s.selfDeaf || s.deaf), self: !!(me && me.id === s.userId) };
    });
    let name = ch ? (ch.name || "") : "";
    if (ch && !name && ch.recipients) name = ch.recipients.map(id => uname(US.getUser(id)) || id).join(", ");
    return { channel: name || "Appel", server: g ? g.name : (gid ? "" : "Appel privé"), members };
  };
  let seq = 0, last = "{}";
  const bump = () => { try { const s = JSON.stringify(snap()); if (s !== last) { last = s; seq++; } } catch (e) {} };
  const stores = [VS, SP, SC].filter(Boolean);
  stores.forEach(s => s.addChangeListener(bump));
  bump();
  window.__catalystVoice = {
    pull: since => since === seq ? null : '{"seq":' + seq + ',"data":' + last + '}',
    off: () => { stores.forEach(s => s.removeChangeListener(bump)); delete window.__catalystVoice; }
  };
  return "ok";
})()
"""


async def vesktop_source(hub):
    sid = "vesktop"
    try:
        import websockets
    except ImportError:
        hub.status(sid, "error", "python-websockets manquant")
        return
    loop = asyncio.get_running_loop()
    while True:
        if not process_running("vesktop"):
            hub.status(sid, "off", "Vesktop fermé")
            await nap(hub, sid)
            continue
        try:
            targets = await loop.run_in_executor(
                None, lambda: http_json(f"http://127.0.0.1:{VESKTOP_PORT}/json/list", timeout=1.5))
        except Exception:
            hub.status(sid, "setup", f"Ajoute --remote-debugging-port={VESKTOP_PORT} à vesktop-flags.conf puis relance Vesktop")
            await nap(hub, sid)
            continue
        page = next((t for t in targets if t.get("type") == "page" and "discord.com" in t.get("url", "")), None)
        if not page or not page.get("webSocketDebuggerUrl"):
            hub.status(sid, "idle", "Vesktop démarre…")
            await nap(hub, sid)
            continue
        try:
            async with websockets.connect(page["webSocketDebuggerUrl"], max_size=None,
                                          ping_interval=None, open_timeout=4) as ws:
                await vesktop_session(hub, sid, ws)
        except asyncio.CancelledError:
            raise
        except Exception as e:
            hub.status(sid, "error", str(e)[:120] or "connexion perdue")
        await nap(hub, sid, 2)


async def vesktop_session(hub, sid, ws):
    ids = iter(range(1, 1 << 31))

    async def evaluate(expr):
        mid = next(ids)
        await ws.send(json.dumps({"id": mid, "method": "Runtime.evaluate",
                                  "params": {"expression": expr, "returnByValue": True}}))
        while True:
            msg = json.loads(await asyncio.wait_for(ws.recv(), 5))
            if msg.get("id") == mid:
                res = (msg.get("result") or {}).get("result") or {}
                return res.get("value")

    seq = -1
    injected_at = 0.0
    while True:
        val = await evaluate(f"window.__catalystVoice ? window.__catalystVoice.pull({seq}) : '__missing__'")
        if val == "__missing__":
            # page rechargée ou premier passage : réinstalle l'écouteur
            if time.monotonic() - injected_at < 3:
                await asyncio.sleep(1)
                continue
            injected_at = time.monotonic()
            res = await evaluate(VESKTOP_INJECT)
            if res != "ok":
                hub.status(sid, "idle", "Vencord pas encore prêt" if res in ("novencord", "nostore") else str(res))
                await asyncio.sleep(2)
            seq = -1
            continue
        if val:
            snap = json.loads(val)
            seq = snap.get("seq", seq)
            data = snap.get("data") or {}
            if data.get("channel") is None:
                hub.status(sid, "idle", "Pas en vocal")
            else:
                members = [member(m.get("id"), m.get("name"), m.get("avatar"), m.get("speaking"),
                                  m.get("muted"), m.get("deaf"), m.get("self")) for m in data.get("members") or []]
                members.sort(key=lambda m: (not m["self"], m["name"].lower()))
                hub.set(sid, "live", channel=data.get("channel"), server=data.get("server"), members=members)
        live = hub.sources[sid]["status"] == "live"
        await asyncio.sleep(0.08 if live else 1.0)


# ------------------------------------------- TeamSpeak 3 (ClientQuery) --

TS3_UNESC = {"s": " ", "p": "|", "/": "/", "\\": "\\", "n": "\n", "r": "\r", "t": "\t"}


def ts3_unescape(s):
    return re.sub(r"\\(.)", lambda m: TS3_UNESC.get(m.group(1), m.group(1)), s)


def ts3_parse(line):
    """« a=1 b=x|a=2 … » -> liste de dicts."""
    out = []
    for chunk in line.split("|"):
        d = {}
        for tok in chunk.strip().split(" "):
            if not tok:
                continue
            k, _, v = tok.partition("=")
            d[k] = ts3_unescape(v)
        out.append(d)
    return out


def ts3_key():
    key = os.environ.get("TS3_CLIENTQUERY_KEY")
    if key:
        return key
    cfg = configparser.ConfigParser()
    try:
        cfg.read(os.path.join(HOME, ".ts3client", "clientquery.ini"))
        return cfg.get("General", "api_key", fallback="")
    except configparser.Error:
        return ""


async def ts3_source(hub):
    sid = "ts3"
    while True:
        try:
            reader, writer = await asyncio.wait_for(asyncio.open_connection("127.0.0.1", 25639), 2)
        except (OSError, asyncio.TimeoutError):
            hub.status(sid, "off", "TeamSpeak 3 fermé")
            await nap(hub, sid)
            continue
        try:
            await ts3_session(hub, sid, reader, writer)
        except asyncio.CancelledError:
            raise
        except Exception as e:
            hub.status(sid, "error", str(e)[:120] or "connexion perdue")
        finally:
            writer.close()
        await nap(hub, sid)


async def ts3_session(hub, sid, reader, writer):
    replies = asyncio.Queue()
    notes = asyncio.Queue()

    async def pump():
        while True:
            raw = await reader.readline()
            if not raw:
                raise ConnectionError("TeamSpeak 3 fermé")
            line = raw.decode(errors="replace").strip()
            if not line:
                continue
            (notes if line.startswith("notify") else replies).put_nowait(line)

    pumper = asyncio.ensure_future(pump())
    lock = asyncio.Lock()

    async def cmd(text):
        async with lock:
            writer.write((text + "\n").encode())
            await writer.drain()
            body = []
            while True:
                line = await asyncio.wait_for(replies.get(), 5)
                if line.startswith("error "):
                    err = ts3_parse(line[6:])[0]
                    if err.get("id") != "0":
                        raise RuntimeError(err.get("msg") or "erreur")
                    return ts3_parse(" ".join(body)) if body else []
                body.append(line)

    try:
        # bannière : « TS3 Client », « Welcome… », « selected schandlerid=… »
        await asyncio.sleep(0.3)
        while not replies.empty():
            replies.get_nowait()
        key = ts3_key()
        if not key:
            hub.status(sid, "setup", "Clé ClientQuery introuvable (~/.ts3client/clientquery.ini)")
            await nap(hub, sid, 60)
            return
        await cmd(f"auth apikey={key}")
        await cmd("clientnotifyregister schandlerid=0 event=any")

        talking = {}
        dirty = asyncio.Event()
        dirty.set()

        async def refresh():
            try:
                me = (await cmd("whoami"))[0]
            except RuntimeError:
                hub.status(sid, "idle", "Pas connecté à un serveur")
                return
            cid = me.get("cid")
            clients = await cmd("clientlist -voice")
            try:
                cname = (await cmd(f"channelvariable cid={cid} channel_name"))[0].get("channel_name", "")
            except RuntimeError:
                cname = ""
            try:
                sname = (await cmd("servervariable virtualserver_name"))[0].get("virtualserver_name", "")
            except RuntimeError:
                sname = ""
            members = []
            for c in clients:
                if c.get("cid") != cid or c.get("client_type", "0") != "0":
                    continue
                clid = c.get("clid")
                if clid not in talking:
                    talking[clid] = c.get("client_flag_talking") == "1"
                members.append(member(clid, c.get("client_nickname"), "", talking[clid],
                                      c.get("client_input_muted") == "1",
                                      c.get("client_output_muted") == "1", clid == me.get("clid")))
            members.sort(key=lambda m: (not m["self"], m["name"].lower()))
            hub.set(sid, "live", channel=cname, server=sname, members=members)

        async def on_notes():
            while True:
                line = await notes.get()
                name, _, rest = line.partition(" ")
                if name == "notifytalkstatuschange":
                    d = ts3_parse(rest)[0]
                    talking[d.get("clid")] = d.get("status") == "1"
                    src = hub.sources[sid]
                    for m in src["members"]:
                        if m["id"] == d.get("clid"):
                            m["speaking"] = talking[d.get("clid")]
                            hub.emit()
                            break
                elif name in ("notifyclientmoved", "notifycliententerview", "notifyclientleftview",
                              "notifyclientupdated", "notifyconnectstatuschange", "notifychanneledited",
                              "notifycurrentserverconnectionchanged", "notifyservergroupclientadded"):
                    dirty.set()

        listener = asyncio.ensure_future(on_notes())
        try:
            while True:
                waiter = asyncio.ensure_future(dirty.wait())
                done, _ = await asyncio.wait({waiter, pumper, listener}, timeout=30,
                                             return_when=asyncio.FIRST_COMPLETED)
                if pumper in done or listener in done:
                    waiter.cancel()
                    (pumper if pumper in done else listener).result()
                if not waiter.done():
                    waiter.cancel()
                await asyncio.sleep(0.12)   # regroupe les rafales d'événements
                dirty.clear()
                await refresh()
        finally:
            listener.cancel()
    finally:
        pumper.cancel()


# ------------------------------------- TeamSpeak 5/6 (Remote Apps) --

async def ts6_source(hub):
    sid = "ts6"
    try:
        import websockets
    except ImportError:
        hub.status(sid, "error", "python-websockets manquant")
        return
    while True:
        try:
            ws = await websockets.connect("ws://127.0.0.1:5899", max_size=None, open_timeout=2)
        except Exception:
            hub.status(sid, "off", "TeamSpeak 6 fermé (ou Remote Apps désactivé)")
            await nap(hub, sid)
            continue
        try:
            await ts6_session(hub, sid, ws)
        except asyncio.CancelledError:
            raise
        except Exception as e:
            hub.status(sid, "error", str(e)[:120] or "connexion perdue")
        finally:
            await ws.close()
        await nap(hub, sid)


async def ts6_session(hub, sid, ws):
    saved = load_json("ts6.json") or {}
    key = saved.get("apiKey", "")
    if not key:
        if sid not in hub.auth_wanted:
            hub.status(sid, "auth", "Autoriser Catalyst dans TeamSpeak")
        closed = asyncio.ensure_future(ws.wait_closed())
        try:
            await wait_auth(hub, sid, closed)
        finally:
            closed.cancel()
        hub.status(sid, "auth", "Accepte la demande dans TeamSpeak…")
    await ws.send(json.dumps({"type": "auth", "payload": {
        "identifier": "catalyst.voice", "version": "1.0.0", "name": "Catalyst",
        "description": "Widget vocal du rice Catalyst", "content": {"apiKey": key}}}))

    conns = {}   # id -> {me, channel, server, channels{id:name}, clients{id:{…}}}

    def chan_names(info, into):
        for ch in (info or {}).get("rootChannels") or []:
            into[str(ch.get("id"))] = (ch.get("properties") or {}).get("name", "")
        for lst in ((info or {}).get("subChannels") or {}).values():
            for ch in lst or []:
                into[str(ch.get("id"))] = (ch.get("properties") or {}).get("name", "")

    def put_client(c, cid_, props):
        p = props or {}
        prev = c["clients"].get(cid_, {})
        prev.update({k: v for k, v in p.items() if k in ("nickname", "inputMuted", "outputMuted",
                                                          "inputHardware", "outputHardware")})
        c["clients"][cid_] = prev

    def publish():
        live = None
        for c in conns.values():
            if c.get("me") and c["clients"].get(c["me"], {}).get("channel"):
                live = c
                break
        if not live:
            hub.status(sid, "idle", "Pas connecté à un serveur")
            return
        mych = live["clients"][live["me"]]["channel"]
        members = []
        for cid_, cl in live["clients"].items():
            if cl.get("channel") != mych:
                continue
            members.append(member(cid_, cl.get("nickname"), "", cl.get("talking"),
                                  cl.get("inputMuted") or cl.get("inputHardware") is False,
                                  cl.get("outputMuted"), cid_ == live["me"]))
        members.sort(key=lambda m: (not m["self"], m["name"].lower()))
        hub.set(sid, "live", channel=live["channels"].get(mych, ""), server=live.get("server", ""),
                members=members)

    async for raw in ws:
        msg = json.loads(raw)
        t = msg.get("type")
        p = msg.get("payload") or {}
        cid = str(p.get("connectionId", ""))
        if t == "auth":
            if p.get("apiKey"):
                save_json("ts6.json", {"apiKey": p["apiKey"]})
            for con in p.get("connections") or []:
                c = {"me": str(con.get("clientId", "")), "channels": {}, "clients": {},
                     "server": ((con.get("properties") or {}).get("name") or "")}
                chan_names(con.get("channelInfos"), c["channels"])
                for cl in con.get("clientInfos") or []:
                    k = str(cl.get("id"))
                    put_client(c, k, cl.get("properties"))
                    c["clients"][k]["channel"] = str(cl.get("channelId", ""))
                conns[str(con.get("id"))] = c
            publish()
        elif t == "talkStatusChanged" and cid in conns:
            cl = conns[cid]["clients"].setdefault(str(p.get("clientId")), {})
            cl["talking"] = p.get("status") == 1
            publish()
        elif t == "clientMoved" and cid in conns:
            k = str(p.get("clientId"))
            new = str(p.get("newChannelId", "0"))
            if new in ("0", ""):
                conns[cid]["clients"].pop(k, None)
            else:
                put_client(conns[cid], k, p.get("properties"))
                conns[cid]["clients"][k]["channel"] = new
            publish()
        elif t == "clientPropertiesUpdated" and cid in conns:
            put_client(conns[cid], str(p.get("clientId")), p.get("properties"))
            publish()
        elif t == "channels" and cid in conns:
            chan_names(p.get("info"), conns[cid]["channels"])
            publish()
        elif t == "serverPropertiesUpdated" and cid in conns:
            conns[cid]["server"] = (p.get("properties") or {}).get("name") or conns[cid].get("server", "")
            publish()
        elif t == "connectStatusChanged":
            status = p.get("status")
            if status == 0:
                conns.pop(cid, None)
            else:
                c = conns.setdefault(cid, {"me": "", "channels": {}, "clients": {}, "server": ""})
                me = (p.get("info") or {}).get("clientId")
                if me is not None:
                    c["me"] = str(me)
            publish()


# ------------------------------------- sources qui poussent (socket) --

async def push_server(hub):
    if os.path.exists(PUSH_SOCK):
        os.remove(PUSH_SOCK)

    async def client(reader, writer):
        owned = set()
        try:
            while True:
                raw = await reader.readline()
                if not raw:
                    break
                try:
                    msg = json.loads(raw.decode())
                except ValueError:
                    continue
                sid = str(msg.get("source") or "")
                if not re.fullmatch(r"[a-z0-9-]{1,24}", sid) or sid in ("discord", "vesktop", "ts3", "ts6"):
                    continue
                owned.add(sid)
                if sid not in hub.wake:
                    hub.wake[sid] = asyncio.Event()
                if msg.get("label"):
                    LABELS.setdefault(sid, str(msg["label"])[:32])
                if not msg.get("channel"):
                    hub.status(sid, "idle", "Pas en vocal")
                    continue
                members = [member(m.get("id"), m.get("name"), m.get("avatar"), m.get("speaking"),
                                  m.get("muted"), m.get("deaf"), m.get("self"))
                           for m in (msg.get("members") or [])[:99] if isinstance(m, dict)]
                members.sort(key=lambda m: (not m["self"], m["name"].lower()))
                hub.set(sid, "live", channel=str(msg.get("channel"))[:80],
                        server=str(msg.get("server") or "")[:80], members=members)
        finally:
            for sid in owned:
                hub.status(sid, "off", f"{LABELS.get(sid, sid)} fermé")
            writer.close()

    server = await asyncio.start_unix_server(client, PUSH_SOCK)
    os.chmod(PUSH_SOCK, 0o600)
    hub.status("mumble", "off", "Mumble fermé (ou plugin Catalyst désactivé)")
    hub.status("vybe", "off", "Vybe fermé")
    async with server:
        await server.serve_forever()


# ----------------------------------------------------------- entrée --

async def commands(hub):
    loop = asyncio.get_running_loop()
    reader = asyncio.StreamReader()
    await loop.connect_read_pipe(lambda: asyncio.StreamReaderProtocol(reader), sys.stdin)
    while True:
        raw = await reader.readline()
        if not raw:
            return                       # le shell est parti
        parts = raw.decode().split()
        if len(parts) == 2 and parts[0] == "auth" and parts[1] in hub.wake:
            hub.auth_wanted.add(parts[1])
            hub.wake[parts[1]].set()
        elif parts == ["refresh"]:
            for ev in hub.wake.values():
                ev.set()


async def main():
    hub = Hub()
    hub.emit()
    tasks = [asyncio.ensure_future(f(hub)) for f in
             (discord_source, vesktop_source, ts3_source, ts6_source, push_server)]
    await commands(hub)
    for t in tasks:
        t.cancel()
    try:
        os.remove(PUSH_SOCK)
    except OSError:
        pass


if __name__ == "__main__":
    try:
        asyncio.run(main())
    except KeyboardInterrupt:
        pass
