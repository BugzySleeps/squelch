"""The laptop's battery, for the status bar (checked once a minute)."""

from pathlib import Path

from PySide6.QtCore import Property, QObject, QTimer, Signal

SUPPLY = Path("/sys/class/power_supply")


class Battery(QObject):
    changed = Signal()

    def __init__(self, parent=None):
        super().__init__(parent)
        self._dir = next((d for d in sorted(SUPPLY.glob("BAT*")) if (d / "capacity").exists()), None)
        self._level, self._charging = 100, False
        self._timer = QTimer(self, interval=60_000, timeout=self.read)
        self._timer.start()
        self.read()

    def read(self):
        if not self._dir:
            return
        try:
            level = int((self._dir / "capacity").read_text())
            charging = (self._dir / "status").read_text().strip() in ("Charging", "Full")
        except (OSError, ValueError):
            return
        if (level, charging) != (self._level, self._charging):
            self._level, self._charging = level, charging
            self.changed.emit()

    @Property(bool, constant=True)
    def present(self):
        return self._dir is not None

    @Property(int, notify=changed)
    def level(self):
        return self._level

    @Property(bool, notify=changed)
    def charging(self):
        return self._charging
