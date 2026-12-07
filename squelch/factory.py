"""Factory content for special-edition players: what shipped on the device, laid out like the real thing.

The Halo 3 Edition Zune came with (Halopedia; the user's dump of their own player, copied to
~/.local/share/squelch/halo3):
  userimg.bmp                  the default background (Master Chief, dark blue)
  Music/<album>/NN Title.wma   three soundtracks + ZuneAlbumArt.jpg each   -> music
  Videos/*.wmv                 ViDocs, trailers, Red vs. Blue               -> videos
  Pictures/Halo 3 Zune/<folder>/*.jpg   six folders of art                 -> pictures
"""

import re
from pathlib import Path

from PySide6.QtCore import Property, QObject, QUrl, Signal, Slot

HALO3 = Path.home() / ".local" / "share" / "squelch" / "halo3"
COMPOSERS = "Martin O'Donnell & Michael Salvatori"


def _url(p: Path) -> str:
    return QUrl.fromLocalFile(str(p)).toString()


def _clean_album(name: str) -> str:
    return re.sub(r"\s*\[Original Soundtrack\]\s*$", "", name)


class Factory(QObject):
    changed = Signal()

    def __init__(self, root: Path = HALO3, parent=None):
        super().__init__(parent)
        self._root = root

    @Property(bool, notify=changed)
    def present(self):
        return self._root.is_dir()

    @Property(str, notify=changed)
    def background(self):
        for name in ("userimg.png", "userimg.bmp"):
            if (self._root / name).is_file():
                return _url(self._root / name)
        return ""

    @Slot(result=list)
    def albums(self):
        out = []
        for d in sorted((self._root / "Music").glob("*/")):
            tracks = []
            for f in sorted(d.glob("*.wma")) + sorted(d.glob("*.mp3")):
                m = re.match(r"(\d+)\s+(.*)\.\w+$", f.name)
                n, title = (int(m.group(1)), m.group(2)) if m else (0, f.stem)
                tracks.append({"n": n, "title": title.rstrip("."), "url": _url(f)})
            tracks.sort(key=lambda t: t["n"])
            art = d / "ZuneAlbumArt.jpg"
            out.append({"name": _clean_album(d.name), "artist": COMPOSERS,
                        "art": _url(art) if art.is_file() else "", "tracks": tracks})
        return out

    @Slot(result=list)
    def videos(self):
        def key(p):   # Halo pieces first, then Red vs. Blue in episode order
            m = re.search(r"Episode (\d+)", p.stem)
            return (p.stem.startswith("RvB"), int(m.group(1)) if m else 0, p.stem)
        return [{"title": p.stem, "url": _url(p)} for p in sorted((self._root / "Videos").glob("*.wmv"), key=key)]

    @Slot(result=list)
    def pictureFolders(self):
        base = self._root / "Pictures" / "Halo 3 Zune"
        out = []
        for d in sorted(base.glob("*/")):
            pics = [_url(p) for p in sorted(d.glob("*.jpg"))]
            if pics:
                out.append({"name": d.name, "pictures": pics, "cover": pics[0]})
        return out
