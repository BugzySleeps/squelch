"""Covers from the web, kept on disk in ~/.cache/squelch/images.

Every screen's images already go through a QNetworkDiskCache in that folder (CachedNetwork in
__main__). This object adds the rest:
  - prefetch(urls): fetch covers in the background so they're on disk before you open anything
    (Spotify playlist and album covers after every library sync); ones already cached are skipped
  - size: how much is cached, for Settings
  - clear(): empty the cache (Settings > Cover Cache)
"""

import shutil
from pathlib import Path

from PySide6.QtCore import Property, QObject, QUrl, Signal, Slot
from PySide6.QtNetwork import QNetworkAccessManager, QNetworkDiskCache, QNetworkRequest

CACHE_MB = 200


def make_cache(parent, folder: Path) -> QNetworkDiskCache:
    cache = QNetworkDiskCache(parent)
    cache.setCacheDirectory(str(folder))
    cache.setMaximumCacheSize(CACHE_MB * 1024 * 1024)
    return cache


class ImageCache(QObject):
    changed = Signal()
    PARALLEL = 4          # covers in flight at once (the user's Wi-Fi is slow; don't flood it)

    def __init__(self, folder: Path, parent=None):
        super().__init__(parent)
        self._dir = folder
        self._dir.mkdir(parents=True, exist_ok=True)
        self._nam = QNetworkAccessManager(self)
        self._cache = make_cache(self._nam, self._dir)
        self._nam.setCache(self._cache)
        self._queue: list[str] = []
        self._busy = 0
        self._size = self._measure()

    # ---------- size ----------
    def _measure(self) -> int:
        return sum(f.stat().st_size for f in self._dir.rglob("*") if f.is_file())

    @Property(str, notify=changed)
    def size(self):
        mb = self._size / (1024 * 1024)
        return "Empty" if self._size == 0 else f"{mb:.1f} MB" if mb < 100 else f"{mb:.0f} MB"

    @Property(bool, notify=changed)
    def fetching(self):
        return self._busy > 0 or bool(self._queue)

    # ---------- clear ----------
    @Slot()
    def clear(self):
        self._queue.clear()
        self._cache.clear()
        for f in self._dir.iterdir():               # the screens' own caches share the folder
            if f.is_dir():
                shutil.rmtree(f, ignore_errors=True)
            else:
                f.unlink(missing_ok=True)
        self._size = 0
        self.changed.emit()

    # ---------- prefetch ----------
    @Slot(list)
    def prefetch(self, urls):
        seen = set(self._queue)
        for u in urls:
            if not u or not str(u).startswith("http") or u in seen:
                continue
            if self._cache.metaData(QUrl(u)).isValid():  # already on disk
                continue
            seen.add(u)
            self._queue.append(u)
        self._pump()
        self.changed.emit()

    def _pump(self):
        while self._queue and self._busy < self.PARALLEL:
            url = self._queue.pop(0)
            req = QNetworkRequest(QUrl(url))
            req.setAttribute(QNetworkRequest.Attribute.CacheLoadControlAttribute,
                             QNetworkRequest.CacheLoadControl.PreferCache)
            req.setAttribute(QNetworkRequest.Attribute.CacheSaveControlAttribute, True)
            reply = self._nam.get(req)
            self._busy += 1
            reply.finished.connect(lambda r=reply: self._done(r))

    def _done(self, reply):
        reply.readAll()
        reply.deleteLater()
        self._busy -= 1
        if self._busy == 0 and not self._queue:
            self._size = self._measure()
            self.changed.emit()
        self._pump()
