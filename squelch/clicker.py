"""The click wheel's tick sound: a tiny synthesized click, played via pw-play (PipeWire) or paplay (PulseAudio)."""

import math
import random
import struct
import time
import wave
import shutil
from pathlib import Path

from PySide6.QtCore import QObject, QProcess, Slot

PLAYER = next((p for p in ("pw-play", "paplay") if shutil.which(p)), None)

RATE = 48000


def make_click(path: Path):
    """~5 ms: a sharp high tick with a short body, like the real wheel's piezo."""
    rnd = random.Random(7)
    n = int(RATE * 0.006)
    frames = []
    for i in range(n):
        t = i / RATE
        env = math.exp(-t * 1400)
        s = 0.55 * math.sin(2 * math.pi * 4200 * t) + 0.25 * math.sin(2 * math.pi * 1900 * t)
        s += 0.2 * (rnd.random() * 2 - 1) * math.exp(-t * 4000)
        frames.append(struct.pack("<h", int(max(-1, min(1, s * env)) * 0.6 * 32767)))
    path.parent.mkdir(parents=True, exist_ok=True)
    with wave.open(str(path), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes(b"".join(frames))


class Clicker(QObject):
    def __init__(self, cache_dir: Path, parent=None):
        super().__init__(parent)
        self._path = cache_dir / "click.wav"
        if not self._path.exists():
            make_click(self._path)
        self._last = 0.0

    @Slot()
    def click(self):
        now = time.monotonic()
        if now - self._last < 0.02:   # fast spins: don't stack processes
            return
        self._last = now
        if PLAYER == "pw-play":
            QProcess.startDetached("pw-play", ["--volume", "0.5", str(self._path)])
        elif PLAYER == "paplay":
            QProcess.startDetached("paplay", ["--volume", "32768", str(self._path)])
