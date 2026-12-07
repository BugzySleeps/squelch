"""Audio level for screens with a level meter (the Colorfly C4's VU scale).

Runs cava on whatever the computer is playing (PipeWire/Pulse monitor) only while a screen asks for it
(`active`), in raw ASCII mode, and turns its bars into one level, 0..1. cava's auto-sensitivity means
this is a lively "how loud is it now" rather than a calibrated dB reading - fine for a needle.
"""

import shutil
import subprocess
import tempfile
from pathlib import Path

from PySide6.QtCore import Property, QObject, QProcess, QTimer, Signal, Slot


def playing_sink_monitor():
    """The monitor of the output that's actually playing (music often goes to Bluetooth headphones
    while the default sink sits idle, and cava's "auto" listens to the default one)."""
    try:
        out = subprocess.run(["pactl", "list", "short", "sinks"], capture_output=True, text=True, timeout=1).stdout
    except Exception:
        return "auto"
    for line in out.splitlines():
        f = line.split("\t")
        if len(f) >= 5 and f[4].strip() == "RUNNING":
            return f[1] + ".monitor"
    return "auto"

CONFIG = """
[general]
framerate = 30
bars = 12
[input]
method = pulse
source = {source}
[output]
method = raw
raw_target = /dev/stdout
data_format = ascii
ascii_max_range = 1000
bar_delimiter = 59
frame_delimiter = 10
[smoothing]
noise_reduction = 55
"""


class Meter(QObject):
    changed = Signal()

    def __init__(self, parent=None):
        super().__init__(parent)
        self._active = False
        self._level = 0.0
        self._peak = 0.0
        self._proc = None
        self._buf = b""
        self._conf = Path(tempfile.gettempdir()) / "squelch-cava.conf"
        self._source = None
        # music can move between outputs (headphones on/off): follow it
        self._watch = QTimer(self, interval=4000, timeout=self._follow)

    @Property(bool, constant=True)
    def available(self):
        return shutil.which("cava") is not None

    @Property(float, notify=changed)
    def level(self):
        return self._level

    @Property(float, notify=changed)
    def peak(self):
        return self._peak

    def _get_active(self):
        return self._active

    def _set_active(self, on):
        on = bool(on)
        if on == self._active:
            return
        self._active = on
        if on:
            self._start()
        else:
            self._stop()
        self.changed.emit()

    active = Property(bool, _get_active, _set_active, notify=changed)

    def _start(self):
        if not self.available or self._proc:
            return
        self._source = playing_sink_monitor()
        self._conf.write_text(CONFIG.replace("{source}", self._source))
        p = QProcess(self)
        p.readyReadStandardOutput.connect(self._read)
        p.finished.connect(self._gone)
        p.start("cava", ["-p", str(self._conf)])
        self._proc = p
        self._watch.start()

    def _follow(self):
        if self._active and playing_sink_monitor() not in (self._source, "auto"):
            self._stop()
            self._start()

    def _stop(self):
        self._watch.stop()
        p, self._proc = self._proc, None
        if p:
            p.finished.disconnect(self._gone)
            p.kill()
            p.waitForFinished(500)
            p.deleteLater()
        self._level = self._peak = 0.0
        self.changed.emit()

    def _gone(self, *args):
        self._proc = None
        self._level = 0.0
        self.changed.emit()

    @Slot()
    def _read(self):
        if not self._proc:
            return
        self._buf += bytes(self._proc.readAllStandardOutput())
        *frames, self._buf = self._buf.split(b"\n")
        if not frames:
            return
        vals = [int(v) for v in frames[-1].split(b";") if v.strip().isdigit()]
        if not vals:
            return
        # the loudest few bars carry the "level"; the average alone sits too low on sparse music
        vals.sort(reverse=True)
        top = vals[: max(1, len(vals) // 3)]
        lvl = min(1.0, (sum(top) / len(top)) / 1000.0)
        self._level = lvl
        self._peak = max(lvl, self._peak * 0.96)
        self.changed.emit()
