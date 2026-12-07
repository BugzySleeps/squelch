import os
import sys
from pathlib import Path

from PySide6.QtCore import QObject, QPoint, QPointF, QProcess, Qt, QTimer, QUrl, Slot
from PySide6.QtGui import QFontDatabase, QGuiApplication, QIcon, QRegion, QWheelEvent
from PySide6.QtQml import QQmlApplicationEngine, QQmlNetworkAccessManagerFactory
from PySide6.QtNetwork import QNetworkAccessManager

from .battery import Battery
from .clicker import Clicker
from .factory import Factory
from .imagecache import ImageCache, make_cache
from .lyrics import Lyrics
from .meter import Meter
from .players import Players
from .spotify import Spotify

ROOT = Path(__file__).resolve().parent.parent
CACHE = Path(os.environ.get("XDG_CACHE_HOME", Path.home() / ".cache")) / "squelch"


class CachedNetwork(QQmlNetworkAccessManagerFactory):
    """Covers and playlist art from the web are kept on disk (~/.cache/squelch/images, 200 MB), so they show
    at once after the first time instead of re-downloading on every launch (slow Wi-Fi: ~6 s each)."""

    def create(self, parent):
        nam = QNetworkAccessManager(parent)
        nam.setCache(make_cache(nam, CACHE / "images"))
        return nam


HYPRLAND = bool(os.environ.get("HYPRLAND_INSTANCE_SIGNATURE"))
WIN = "class:^(squelch)$"


def hypr(lua, legacy):
    """One Hyprland dispatch, sent in both config syntaxes (Lua config and classic hyprland.conf); the one the
    running Hyprland doesn't speak just fails quietly."""
    for args in (["dispatch", lua], ["dispatch", *legacy]):
        p = QProcess()
        p.setProgram("hyprctl")
        p.setArguments(args)
        p.setStandardOutputFile(QProcess.nullDevice())
        p.setStandardErrorFile(QProcess.nullDevice())
        p.startDetached()


class Wm(QObject):
    """Window-manager help that only tiling compositors need. Normal desktops (GNOME, KDE, Cinnamon, XFCE...)
    already float the window and honour it resizing itself; on Hyprland, ask the compositor."""

    @Slot()
    def floatSelf(self):
        """Hyprland tiles new windows; float and centre this one so no window rule is needed."""
        if not HYPRLAND:
            return
        def go():
            hypr(f'hl.dsp.window.float({{ action = "enable", window = "{WIN}" }})', ["setfloating", WIN])
            hypr(f'hl.dsp.window.center({{ window = "{WIN}" }})', ["centerwindow"])
        QTimer.singleShot(150, go)

    @Slot(int, int)
    def fit(self, w, h):
        """Floating windows on Hyprland ignore an app resizing itself."""
        if HYPRLAND:
            hypr(f'hl.dsp.window.resize({{ window = "{WIN}", x = {w}, y = {h} }})',
                 ["resizewindowpixel", f"exact {w} {h},{WIN}"])

    @Slot(QObject, int, int, int, int)
    def setMask(self, window, x, y, w, h):
        """Only this rectangle of the window takes clicks (Wayland input region); the rest passes through."""
        window.setMask(QRegion(x, y, w, h))

    @Slot(QObject)
    def clearMask(self, window):
        window.setMask(QRegion())


def run_test_events(window, spec):
    """Dev aid, SQUELCH_TEST_EVENTS="wheel:x,y,dy;click:x,y;wait:ms" (window coords, dy in wheel notches,
    + = towards you / down). Real input can't be faked on Wayland from outside, so send it from inside."""
    steps = [s.strip() for s in spec.split(";") if s.strip()]
    delay = 0
    for step in steps:
        kind, _, args = step.partition(":")
        vals = [float(v) for v in args.split(",")] if args and kind not in ("key", "keydown", "keyup", "move") else []
        if kind == "wait":
            delay += int(vals[0])
            continue

        if kind in ("keydown", "keyup"):     # hold / let go of a key
            def hold(name=args, down=(kind == "keydown")):
                from PySide6.QtTest import QTest
                k = getattr(Qt, "Key_" + name)
                (QTest.keyPress if down else QTest.keyRelease)(window, k)
            QTimer.singleShot(delay, hold)
            delay += 120
            continue
        if kind == "move":    # move:x,y  the pointer (no buttons)
            def move(vals=[float(v) for v in args.split(",")]):
                from PySide6.QtTest import QTest
                QTest.mouseMove(window, QPoint(int(vals[0]), int(vals[1])))
            QTimer.singleShot(delay, move)
            delay += 40
            continue
        if kind == "key":     # key:R  (a letter or Qt key name)
            def press(name=args):
                from PySide6.QtTest import QTest
                mod = Qt.NoModifier
                if name.startswith("ctrl+"):
                    mod, name = Qt.ControlModifier, name[5:]
                QTest.keyClick(window, name if len(name) == 1 else getattr(Qt, "Key_" + name), mod)
            QTimer.singleShot(delay, press)
            delay += 250
            continue

        def fire(kind=kind, vals=vals):
            pos = QPointF(vals[0], vals[1])
            glob = QPointF(window.mapToGlobal(pos.toPoint()))
            if kind == "wheel":
                for _ in range(abs(int(vals[2]))):
                    d = -120 if vals[2] > 0 else 120
                    ev = QWheelEvent(pos, glob, QPoint(0, 0), QPoint(0, d), Qt.NoButton, Qt.NoModifier,
                                     Qt.NoScrollPhase, False)
                    QGuiApplication.sendEvent(window, ev)
            elif kind == "click":
                from PySide6.QtTest import QTest    # goes through Qt's own input path, like a real click
                QTest.mouseClick(window, Qt.LeftButton, Qt.NoModifier, pos.toPoint())
        QTimer.singleShot(delay, fire)
        delay += 250


def main():
    os.environ.setdefault("QT_QUICK_CONTROLS_STYLE", "Basic")
    app = QGuiApplication(sys.argv)
    app.setOrganizationName("squelch")
    app.setApplicationName("squelch")
    app.setDesktopFileName("squelch")   # Wayland app id -> Hyprland class "squelch"
    app.setWindowIcon(QIcon(str(Path(__file__).resolve().parent.parent / "packaging" / "squelch.svg")))

    for font in sorted((ROOT / "fonts").glob("*.ttf")):   # Chicago (old screens), Source Sans 3 (colour)
        QFontDatabase.addApplicationFont(str(font))

    players = Players()
    clicker = Clicker(CACHE)
    battery = Battery()
    wm = Wm()
    spotify = Spotify()
    lyrics = Lyrics(players, CACHE)
    images = ImageCache(CACHE / "images")

    def prefetch_covers():   # every playlist and album cover, so they're on disk before you look
        urls = [p.get("art") for p in spotify.playlists()] + [a.get("art") for a in spotify.albums()]
        images.prefetch([u for u in urls if u])
    spotify.libraryChanged.connect(prefetch_covers)
    QTimer.singleShot(2500, prefetch_covers)

    engine = QQmlApplicationEngine()
    net = CachedNetwork()                 # keep a reference: the engine doesn't own the factory
    engine.setNetworkAccessManagerFactory(net)
    ctx = engine.rootContext()
    # Fan art and brand marks live outside the repo (they're not ours to publish): see README "Extras".
    extras = Path.home() / ".local/share/squelch/extras"
    ctx.setContextProperty("extras", QUrl.fromLocalFile(str(extras)).toString() + "/")
    try:
        import json
        brand = json.loads((extras / "brand.json").read_text())
    except Exception:
        brand = {}
    ctx.setContextProperty("brand", brand)
    ctx.setContextProperty("player", players)
    ctx.setContextProperty("clicker", clicker)
    ctx.setContextProperty("battery", battery)
    ctx.setContextProperty("wm", wm)
    ctx.setContextProperty("spotify", spotify)
    ctx.setContextProperty("lyrics", lyrics)
    ctx.setContextProperty("imageCache", images)
    meter = Meter()                       # audio level for meter screens (Colorfly C4), runs cava on demand
    ctx.setContextProperty("meter", meter)
    factory = Factory()                   # special editions' factory content (Halo 3 Zune)
    ctx.setContextProperty("factory", factory)
    # the M500's stock wallpapers (the user's own copies, numbered as on the player)
    walls = Path.home() / ".local/share/squelch/m500/wallpapers"
    def wall_no(p):
        n = "".join(ch for ch in p.stem if ch.isdigit())
        return int(n) if n else 0
    ctx.setContextProperty("mikuWalls", [QUrl.fromLocalFile(str(p)).toString()
                                         for p in sorted(walls.glob("*.png"), key=wall_no)] if walls.is_dir() else [])
    spotify.expecting.connect(players.expect)
    engine.load(QUrl.fromLocalFile(str(ROOT / "qml" / "Main.qml")))
    if not engine.rootObjects():
        sys.exit(1)

    open_page = os.environ.get("SQUELCH_OPEN")   # debug: start on a page (nowplaying|settings|players)
    if open_page:   # after the saved model has loaded and its screen exists
        QTimer.singleShot(600, lambda: engine.rootObjects()[0].openPage(open_page))
    spin = os.environ.get("SQUELCH_SPIN")        # debug: show the player turned this many degrees
    if spin:
        QTimer.singleShot(900, lambda: engine.rootObjects()[0].setProperty("spin", float(spin)))
    tilt = os.environ.get("SQUELCH_TILT")
    if tilt:
        QTimer.singleShot(900, lambda: engine.rootObjects()[0].setProperty("tilt", float(tilt)))
    test = os.environ.get("SQUELCH_TEST_EVENTS")
    if test:
        QTimer.singleShot(1500, lambda: run_test_events(engine.rootObjects()[0], test))
    sys.exit(app.exec())


if __name__ == "__main__":
    main()
