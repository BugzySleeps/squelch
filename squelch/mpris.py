"""MPRIS over D-Bus, directly (jeepney): every music app on the session bus, read and driven without playerctl.

One worker thread owns the polling connection: it reads every player's state when woken by a D-Bus signal (a property
changed, a player appeared or left) or every 1.5 s regardless, and runs the queued commands. A second thread just
listens for those signals and wakes it. Snapshots go to Qt as a list of plain dicts with string values, the same shape
playerctl's --format output had, so the rest of Squelch didn't have to change.
"""

import queue
import threading
import time

from jeepney import DBusAddress, MatchRule, MessageType, new_method_call
from jeepney.bus_messages import message_bus
from jeepney.io.blocking import open_dbus_connection

PREFIX = "org.mpris.MediaPlayer2."
PATH = "/org/mpris/MediaPlayer2"
PLAYER = "org.mpris.MediaPlayer2.Player"
PROPS = "org.freedesktop.DBus.Properties"
POLL = 1.5
TIMEOUT = 1.0          # a hung player must not stall everyone else


def _names(conn):
    reply = conn.send_and_get_reply(message_bus.ListNames(), timeout=TIMEOUT)
    return sorted(n for n in reply.body[0] if n.startswith(PREFIX))


def mpris_names():
    """Instance names of the players on the bus right now ('spotifyd.instance123', 'firefox.instance_1_23')."""
    try:
        conn = open_dbus_connection(bus="SESSION")
    except Exception:
        return []
    try:
        return [n[len(PREFIX):] for n in _names(conn)]
    except Exception:
        return []
    finally:
        conn.close()


def _val(v):
    """Unwrap a D-Bus variant (signature, value) as jeepney gives it."""
    return v[1] if isinstance(v, tuple) and len(v) == 2 and isinstance(v[0], str) else v


def _snapshot(name, props):
    md = {k: _val(v) for k, v in _val(props.get("Metadata", ("a{sv}", {}))).items()}
    artist = md.get("xesam:artist", "")
    if isinstance(artist, list):
        artist = ", ".join(artist)
    shuffle = _val(props.get("Shuffle", ""))
    vol = _val(props.get("Volume", ""))
    return {
        "name": name[len(PREFIX):],
        "status": str(_val(props.get("PlaybackStatus", "")) or ""),
        "title": str(md.get("xesam:title", "") or ""),
        "artist": str(artist or ""),
        "album": str(md.get("xesam:album", "") or ""),
        "art": str(md.get("mpris:artUrl", "") or ""),
        "length": str(md.get("mpris:length", "") or ""),
        "position": str(_val(props.get("Position", "")) or ""),
        "volume": "" if vol == "" else f"{float(vol):.6f}",
        "shuffle": "" if shuffle == "" else ("true" if shuffle else "false"),
        "loop": str(_val(props.get("LoopStatus", "")) or ""),
        "trackid": str(md.get("mpris:trackid", "") or ""),
    }


class Mpris:
    """`on_snapshot(list_of_dicts)` is called from the worker thread; wire it to a Qt signal."""

    def __init__(self, on_snapshot):
        self._emit = on_snapshot
        self._wake = threading.Event()
        self._cmds = queue.Queue()
        threading.Thread(target=self._work, daemon=True).start()
        threading.Thread(target=self._listen, daemon=True).start()

    def poke(self):
        self._wake.set()

    # ---- commands (any thread)
    def call(self, instance, method, sig="", args=()):
        self._cmds.put(("call", instance, method, sig, args))
        self._wake.set()

    def set(self, instance, prop, sig, value):
        self._cmds.put(("set", instance, prop, sig, value))
        self._wake.set()

    def set_position(self, instance, trackid, seconds):
        self._cmds.put(("pos", instance, trackid, seconds))
        self._wake.set()

    # ---- worker
    def _work(self):
        conn = None
        while True:
            if self._wake.wait(POLL):
                time.sleep(0.04)            # signals come in bursts: read once for the lot
            self._wake.clear()
            try:
                if conn is None:
                    conn = open_dbus_connection(bus="SESSION")
                self._run_commands(conn)
                self._emit(self._read_all(conn))
            except Exception:
                try:
                    conn and conn.close()
                except Exception:
                    pass
                conn = None
                self._wake.wait(2)          # bus gone for a moment: don't spin

    def _run_commands(self, conn):
        while True:
            try:
                cmd = self._cmds.get_nowait()
            except queue.Empty:
                return
            kind, inst = cmd[0], cmd[1]
            addr = DBusAddress(PATH, bus_name=PREFIX + inst, interface=PLAYER)
            try:
                if kind == "call":
                    _, _, method, sig, args = cmd
                    conn.send_and_get_reply(new_method_call(addr, method, sig or None, tuple(args) if sig else ()),
                                            timeout=TIMEOUT)
                elif kind == "set":
                    _, _, prop, sig, value = cmd
                    paddr = DBusAddress(PATH, bus_name=PREFIX + inst, interface=PROPS)
                    conn.send_and_get_reply(new_method_call(paddr, "Set", "ssv", (PLAYER, prop, (sig, value))),
                                            timeout=TIMEOUT)
                elif kind == "pos":
                    _, _, trackid, seconds = cmd
                    us = int(seconds * 1e6)
                    if trackid and trackid.startswith("/"):
                        conn.send_and_get_reply(new_method_call(addr, "SetPosition", "ox", (trackid, us)),
                                                timeout=TIMEOUT)
                    else:                   # no track id: seek by the difference instead
                        paddr = DBusAddress(PATH, bus_name=PREFIX + inst, interface=PROPS)
                        cur = _val(conn.send_and_get_reply(new_method_call(paddr, "Get", "ss", (PLAYER, "Position")),
                                                           timeout=TIMEOUT).body[0])
                        conn.send_and_get_reply(new_method_call(addr, "Seek", "x", (us - int(cur),)), timeout=TIMEOUT)
            except Exception:
                pass                        # player vanished or refused: the next read shows the truth

    def _read_all(self, conn):
        out = []
        for name in _names(conn):
            paddr = DBusAddress(PATH, bus_name=name, interface=PROPS)
            try:
                reply = conn.send_and_get_reply(new_method_call(paddr, "GetAll", "s", (PLAYER,)), timeout=TIMEOUT)
            except Exception:
                continue
            if reply.header.message_type == MessageType.method_return:
                out.append(_snapshot(name, reply.body[0]))
        return out

    # ---- listener: wakes the worker the moment anything changes
    def _listen(self):
        while True:
            try:
                conn = open_dbus_connection(bus="SESSION")
                rules = [
                    MatchRule(type="signal", interface=PROPS, member="PropertiesChanged", path=PATH),
                    MatchRule(type="signal", sender="org.freedesktop.DBus", interface="org.freedesktop.DBus",
                              member="NameOwnerChanged"),
                ]
                for r in rules:
                    conn.send_and_get_reply(message_bus.AddMatch(r), timeout=TIMEOUT)
                while True:
                    msg = conn.receive()
                    if msg.header.message_type != MessageType.signal:
                        continue
                    body = msg.body
                    if body and isinstance(body[0], str) and body[0].startswith("org.mpris."):
                        self._wake.set()
            except Exception:
                threading.Event().wait(3)
