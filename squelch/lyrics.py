"""Lyrics for whatever's playing, from lrclib.net (free, no account). Synced (timed) lyrics when
lrclib has them, plain text otherwise. Each song is fetched once and cached in ~/.cache/squelch/lyrics."""

import hashlib
import json
import re
import threading
import urllib.error
import urllib.parse
import urllib.request
from pathlib import Path

from PySide6.QtCore import Property, QObject, Signal

API = "https://lrclib.net/api"
UA = "Squelch music remote (personal, non-commercial)"
STAMP = re.compile(r"\[(\d+):(\d+(?:\.\d+)?)\]")


def parse_lrc(text):
    """'[01:02.50] words' -> [{"t": 62.5, "text": "words"}], sorted; lines can carry several stamps."""
    out = []
    for raw in text.splitlines():
        stamps = STAMP.findall(raw)
        words = STAMP.sub("", raw).strip()
        for m, s in stamps:
            out.append({"t": int(m) * 60 + float(s), "text": words or "♪"})
    return sorted(out, key=lambda l: l["t"])


class Lyrics(QObject):
    changed = Signal()
    _post = Signal(object)

    def __init__(self, players, cache_dir: Path, parent=None):
        super().__init__(parent)
        self._post.connect(lambda fn: fn())
        self._players = players
        self._dir = cache_dir / "lyrics"
        self._dir.mkdir(parents=True, exist_ok=True)
        self._key = None
        self._lines, self._synced, self._state = [], False, ""
        players.changed.connect(self._check)
        self._check()

    # ---------- properties ----------
    @Property(list, notify=changed)
    def lines(self):
        return self._lines

    @Property(bool, notify=changed)
    def synced(self):
        return self._synced

    @Property(str, notify=changed)
    def state(self):           # "" (nothing playing) | loading | none | ready
        return self._state

    # ---------- fetching ----------
    def _check(self):
        p = self._players
        title, artist = p.title, p.artist.split(", ")[0]
        key = (title, artist) if title else None
        if key == self._key:
            return
        self._key = key
        if not key:
            self._set([], False, "")
            return
        cached = self._dir / (hashlib.sha1(f"{title}\n{artist}".encode()).hexdigest() + ".json")
        try:
            d = json.loads(cached.read_text())
            self._set(d["lines"], d["synced"], "ready" if d["lines"] else "none")
            return
        except (OSError, ValueError, KeyError):
            pass
        self._set([], False, "loading")
        album, length = p.album, p.length
        threading.Thread(target=self._fetch, args=(key, title, artist, album, length, cached), daemon=True).start()

    def _get(self, path, params):
        req = urllib.request.Request(f"{API}/{path}?" + urllib.parse.urlencode(params), headers={"User-Agent": UA})
        try:
            with urllib.request.urlopen(req, timeout=12) as r:
                return json.loads(r.read())
        except urllib.error.HTTPError as e:
            if e.code == 404:
                return None
            raise

    def _fetch(self, key, title, artist, album, length, cached):
        found = None
        try:
            params = {"track_name": title, "artist_name": artist}
            if album:
                params["album_name"] = album
            if length > 0:
                params["duration"] = int(round(length))
            found = self._get("get", params)
            if not found or not (found.get("syncedLyrics") or found.get("plainLyrics")):
                hits = self._get("search", {"track_name": title, "artist_name": artist}) or []
                found = (next((h for h in hits if h.get("syncedLyrics")), None)
                         or next((h for h in hits if h.get("plainLyrics")), None))
        except (urllib.error.URLError, OSError, ValueError):
            self._post.emit(lambda: self._key == key and self._set([], False, "none"))
            return                                  # offline: don't cache, try again next time
        lines, synced = [], False
        if found and found.get("syncedLyrics"):
            lines, synced = parse_lrc(found["syncedLyrics"]), True
        elif found and found.get("plainLyrics"):
            lines = [{"t": -1, "text": l.strip() or " "} for l in found["plainLyrics"].splitlines()]
        try:
            cached.write_text(json.dumps({"lines": lines, "synced": synced}))
        except OSError:
            pass
        self._post.emit(lambda: self._key == key and self._set(lines, synced, "ready" if lines else "none"))

    def _set(self, lines, synced, state):
        self._lines, self._synced, self._state = lines, synced, state
        self.changed.emit()
