"""Every music app on the system, through MPRIS (D-Bus, see mpris.py).

The D-Bus side reads every player the moment one changes, and every 1.5 s regardless (players that
appear/disappear, position re-sync). Between updates the position is extrapolated locally, so nothing
has to be asked 4 times a second.
"""

import time

from PySide6.QtCore import Property, QObject, QTimer, Signal, Slot

from .mpris import Mpris


def _num(s, scale=1.0):
    try:
        return float(s) / scale
    except (TypeError, ValueError):
        return 0.0


KNOWN = {"spotifyd": "Spotify (this computer)", "spotify_rice": "Spotify (phone)"}


def pretty_name(bus_name):
    """'spotify_rice.' -> 'Spotify (phone)', 'firefox.instance_1_23' -> 'Firefox'."""
    base = bus_name.split(".")[0]
    if base in KNOWN:
        return KNOWN[base]
    return " ".join(w.capitalize() for w in base.replace("-", "_").split("_") if w)


class Players(QObject):
    changed = Signal()
    positionChanged = Signal()
    playersListChanged = Signal()
    _snapshotReady = Signal(list)       # from the D-Bus thread

    def __init__(self, parent=None):
        super().__init__(parent)
        self._players = {}        # bus name -> dict of fields + "seen"
        self._chosen = ""         # player the user picked in Players
        self._current = ""
        self._pos_base = 0.0
        self._pos_stamp = time.monotonic()
        self._volume_hold = 0.0   # ignore polled volume briefly after we changed it
        self._snapshot = None
        self._names = ()
        self._expected = None     # a song Squelch started, shown until the player reports it

        self._snapshotReady.connect(self._on_poll)
        self._bus = Mpris(self._snapshotReady.emit)

        self._tick = QTimer(self, interval=250, timeout=self.positionChanged.emit)

    # ---------- reading ----------
    def poll(self):
        self._bus.poke()

    def _on_poll(self, snapshot):
        alive = set()
        for d in snapshot:
            alive.add(d["name"])
            self._store(d, from_poll=True)
        for gone in set(self._players) - alive:
            del self._players[gone]
        self._refresh()

    def _store(self, d, from_poll=False):
        old = self._players.get(d["name"])
        if old and from_poll and old["status"] == d["status"] and old["title"] == d["title"]:
            d["seen"] = old["seen"]          # a poll isn't "activity"
        else:
            d["seen"] = time.monotonic()
        if d["name"] == self._current and time.monotonic() < self._volume_hold and old:
            d["volume"] = old["volume"]
        self._players[d["name"]] = d

    def _refresh(self):
        names = self._players
        if self._chosen in names:
            cur = self._chosen
        else:
            # Spotify on this computer shows up twice: spotifyd itself (instant) and the rice's phone mirror
            # (polls the Web API, so it lags). While spotifyd exists at all, ignore the mirror - even when
            # spotifyd is paused: the mirror still says "Playing" for a few seconds after a pause, and picking
            # it then sent the next press (meant as "play") to the mirror as another pause.
            cands = list(names.values())
            if any(p["name"].startswith("spotifyd") for p in cands):
                cands = [p for p in cands if not p["name"].startswith("spotify_rice")]
            playing = [p for p in cands if p["status"] == "Playing"]
            pool = playing or cands
            cur = max(pool, key=lambda p: p["seen"])["name"] if pool else ""
        self._current = cur
        p = names.get(cur)
        if p and self._expected and time.monotonic() >= self._expected["until"]:
            self._expected = None
        if self._expected and p and p["title"] == self._expected["title"]:
            self._expected = None
        if p and not self._expected:
            self._pos_base = _num(p["position"], 1e6)
            self._pos_stamp = time.monotonic()
        if (p and p["status"] == "Playing") or self._expected:
            self._tick.start()
        else:
            self._tick.stop()
        names_now = tuple(sorted(names))
        if names_now != self._names:
            self._names = names_now
            self.playersListChanged.emit()
        snap = (cur, tuple((k, v) for k, v in (p or {}).items() if k not in ("seen", "position", "trackid")))
        if snap != self._snapshot:
            self._snapshot = snap
            self.changed.emit()
        self.positionChanged.emit()

    def _get(self, key, default=""):
        p = self._players.get(self._current)
        e = self._expected
        if e and time.monotonic() < e["until"] and key in e and not (p and p["title"] == e["title"]):
            return e[key]                    # the song we just asked for, until the player catches up
        return p[key] if p else default

    @Slot("QVariant")
    def expect(self, t):
        """Squelch just started a song: show it now instead of the old one for the second or two the
        player (and Spotify) take to report it."""
        t = dict(t) if t else {}
        self._expected = {"title": t.get("name", ""), "artist": t.get("artist", ""), "album": t.get("album", ""),
                          "art": t.get("art", ""), "length": str(int(float(t.get("length", 0)) * 1e6)),
                          "status": "Playing", "until": time.monotonic() + 12}
        self._pos_base, self._pos_stamp = 0.0, time.monotonic()
        self._snapshot = None
        self.changed.emit()
        self.positionChanged.emit()
        QTimer.singleShot(12500, self._expire)

    def _expire(self):
        if self._expected and time.monotonic() >= self._expected["until"]:
            self._expected = None
            self._snapshot = None
            self.changed.emit()

    # ---------- properties for QML ----------
    @Property(list, notify=playersListChanged)
    def players(self):
        return [{"id": n, "label": pretty_name(n), "status": p["status"], "title": p["title"]}
                for n, p in sorted(self._players.items())]

    @Property(str, notify=changed)
    def current(self):
        return self._current

    @Property(str, notify=changed)
    def currentLabel(self):
        return pretty_name(self._current) if self._current else ""

    @Property(str, notify=changed)
    def title(self):
        return self._get("title")

    @Property(str, notify=changed)
    def artist(self):
        return self._get("artist")

    @Property(str, notify=changed)
    def album(self):
        return self._get("album")

    @Property(str, notify=changed)
    def artUrl(self):
        return self._get("art")

    @Property(bool, notify=changed)
    def playing(self):
        return self._get("status") == "Playing"

    @Property(bool, notify=changed)
    def hasTrack(self):
        return bool(self._get("title"))

    @Property(float, notify=changed)
    def length(self):
        return _num(self._get("length"), 1e6)

    @Property(float, notify=positionChanged)
    def position(self):
        pos = self._pos_base
        if self.playing:
            pos += time.monotonic() - self._pos_stamp
        n = self.length
        return min(pos, n) if n > 0 else pos

    @Property(float, notify=changed)
    def volume(self):
        return _num(self._get("volume", "0"))

    @Property(bool, notify=changed)
    def shuffle(self):
        return self._get("shuffle") == "true"

    @Property(str, notify=changed)
    def loop(self):
        return self._get("loop") or "None"

    # ---------- controls ----------
    def _ctl(self, method, sig="", *args):
        if self._current:
            self._bus.call(self._current, method, sig, args)

    def _set(self, prop, sig, value):
        if self._current:
            self._bus.set(self._current, prop, sig, value)

    @Slot(str)
    def choose(self, name):
        self._chosen = name
        self._refresh()

    @Slot()
    def playPause(self):
        self._ctl("PlayPause")

    @Slot()
    def next(self):
        self._ctl("Next")

    @Slot()
    def previous(self):
        self._ctl("Previous")

    @Slot(float)
    def changeVolume(self, delta):
        p = self._players.get(self._current)
        if not p:
            return
        v = max(0.0, min(1.0, _num(p["volume"]) + delta))
        p["volume"] = f"{v:.3f}"
        self._volume_hold = time.monotonic() + 1.0
        self._set("Volume", "d", v)
        self._snapshot = None
        self.changed.emit()

    @Slot(float)
    def seekTo(self, seconds):
        seconds = max(0.0, seconds)
        self._pos_base, self._pos_stamp = seconds, time.monotonic()
        self.positionChanged.emit()
        if self._current:
            p = self._players.get(self._current) or {}
            self._bus.set_position(self._current, p.get("trackid", ""), seconds)

    @Slot()
    def toggleShuffle(self):
        p = self._players.get(self._current)
        if p:
            p["shuffle"] = "false" if p["shuffle"] == "true" else "true"
            self._snapshot = None
            self.changed.emit()
            self._set("Shuffle", "b", p["shuffle"] == "true")

    @Slot()
    def cycleLoop(self):
        order = ["None", "Playlist", "Track"]
        nxt = order[(order.index(self.loop) + 1) % 3] if self.loop in order else "None"
        p = self._players.get(self._current)
        if p:
            p["loop"] = nxt
            self._snapshot = None
            self.changed.emit()
        self._set("LoopStatus", "s", nxt)
