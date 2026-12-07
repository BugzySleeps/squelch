#!/bin/sh
# Squelch installer. Installs (or updates) Squelch for this user only, no root needed:
#
#   curl -fsSL https://raw.githubusercontent.com/BugzySleeps/squelch/main/install.sh | sh
#   curl -fsSL https://raw.githubusercontent.com/BugzySleeps/squelch/main/install.sh | sh -s -- --uninstall
#
# Puts the app in ~/.local/share/squelch/app (with its own Python environment), a `squelch` command in
# ~/.local/bin, and an entry with icon in your app menu. Run it again any time to update.
set -eu

REPO="BugzySleeps/squelch"
BRANCH="main"
DATA="${XDG_DATA_HOME:-$HOME/.local/share}"
APP="$DATA/squelch/app"
BIN="$HOME/.local/bin"
DESKTOP="$DATA/applications/squelch.desktop"
ICON="$DATA/icons/hicolor/scalable/apps/squelch.svg"
MARK="# squelch-installer"

say() { printf '\033[1;31m::\033[0m %s\n' "$*"; }
die() { printf '\033[1;31merror:\033[0m %s\n' "$*" >&2; exit 1; }

distro() { (. /etc/os-release 2>/dev/null && echo "$ID ${ID_LIKE:-}") || echo unknown; }

# the command that installs $1 (a package nickname) on this distro
pkg_hint() {
    d=$(distro)
    case "$1:$d" in
        python:*arch*)      echo "sudo pacman -S python" ;;
        python:*fedora*)    echo "sudo dnf install python3" ;;
        python:*suse*)      echo "sudo zypper install python3" ;;
        python:*debian*|python:*ubuntu*) echo "sudo apt install python3 python3-venv" ;;
        venv:*debian*|venv:*ubuntu*)     echo "sudo apt install python3-venv" ;;
        xcb:*arch*)         echo "sudo pacman -S xcb-util-cursor" ;;
        xcb:*fedora*)       echo "sudo dnf install xcb-util-cursor" ;;
        xcb:*suse*)         echo "sudo zypper install libxcb-cursor0" ;;
        xcb:*debian*|xcb:*ubuntu*)       echo "sudo apt install libxcb-cursor0" ;;
        *) echo "" ;;
    esac
}

uninstall() {
    rm -f "$DESKTOP" "$ICON"
    if [ -f "$BIN/squelch" ] && grep -q "$MARK" "$BIN/squelch"; then rm -f "$BIN/squelch"; fi
    case "$APP" in */squelch/app) rm -rf "$APP" ;; esac
    command -v update-desktop-database >/dev/null 2>&1 && update-desktop-database -q "$DATA/applications" || true
    say "Squelch removed. Your settings are still in ~/.config/squelch (delete that folder to forget them too)."
    exit 0
}

[ "${1:-}" = "--uninstall" ] && uninstall

# ---- Python 3.11+
PY=""
for c in python3 python3.14 python3.13 python3.12 python3.11; do
    if command -v "$c" >/dev/null 2>&1 && "$c" -c 'import sys; sys.exit(sys.version_info < (3, 11))' 2>/dev/null; then
        PY="$c"; break
    fi
done
if [ -z "$PY" ]; then
    hint=$(pkg_hint python)
    die "Squelch needs Python 3.11 or newer.${hint:+ Install it with:  $hint}"
fi

# ---- download
fetch() {
    if command -v curl >/dev/null 2>&1; then curl -fsSL "$1"
    elif command -v wget >/dev/null 2>&1; then wget -qO- "$1"
    else die "needs curl or wget to download Squelch"; fi
}
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT
if [ -n "${SQUELCH_SRC:-}" ]; then           # dev aid: install from a local checkout instead
    say "Using the local copy in $SQUELCH_SRC"
    mkdir -p "$TMP/src" && (cd "$SQUELCH_SRC" && tar --exclude=.git --exclude=.venv --exclude=__pycache__ -cf - .) | tar -xf - -C "$TMP/src"
else
    say "Downloading Squelch"
    fetch "https://github.com/$REPO/archive/refs/heads/$BRANCH.tar.gz" | tar -xzf - -C "$TMP"
    mv "$TMP"/squelch-* "$TMP/src"
fi

# ---- put it in place (keeping the Python environment from last time, so updates are quick)
mkdir -p "$APP"
find "$APP" -mindepth 1 -maxdepth 1 ! -name .venv -exec rm -rf {} +
cp -R "$TMP/src/." "$APP/"

if [ ! -x "$APP/.venv/bin/python" ]; then
    say "Setting up Squelch's Python environment"
    if ! "$PY" -m venv "$APP/.venv" >/dev/null 2>&1; then
        rm -rf "$APP/.venv"
        hint=$(pkg_hint venv)
        die "Python can't create environments here.${hint:+ Install the missing piece with:  $hint}"
    fi
fi
say "Installing Qt for Python (about 200 MB the first time, quick after that)"
"$APP/.venv/bin/python" -m pip install -q --disable-pip-version-check --upgrade -r "$APP/requirements.txt"

# ---- command, menu entry, icon
mkdir -p "$BIN" "$(dirname "$DESKTOP")" "$(dirname "$ICON")"
if [ -e "$BIN/squelch" ] && ! grep -q "$MARK" "$BIN/squelch"; then
    mv "$BIN/squelch" "$BIN/squelch.bak"
    say "Moved your existing ~/.local/bin/squelch aside to squelch.bak"
fi
cat > "$BIN/squelch" <<EOF
#!/bin/sh
$MARK
SQUELCH_HOME="$APP" exec "$APP/packaging/squelch-launcher.sh" "\$@"
EOF
chmod 755 "$BIN/squelch" "$APP/packaging/squelch-launcher.sh"
sed "s|^Exec=.*|Exec=$BIN/squelch|" "$APP/packaging/squelch.desktop" > "$DESKTOP"
cp "$APP/packaging/squelch.svg" "$ICON"
command -v update-desktop-database >/dev/null 2>&1 && update-desktop-database -q "$(dirname "$DESKTOP")" || true
command -v gtk-update-icon-cache >/dev/null 2>&1 && gtk-update-icon-cache -q "$DATA/icons/hicolor" 2>/dev/null || true

# ---- things worth knowing
if [ "${XDG_SESSION_TYPE:-}" = "x11" ] && ! ldconfig -p 2>/dev/null | grep -q libxcb-cursor; then
    hint=$(pkg_hint xcb)
    say "On X11, Qt needs the xcb-cursor library.${hint:+ Install it with:  $hint}"
fi
case ":$PATH:" in *":$BIN:"*) ;; *) say "Note: $BIN isn't on your PATH, so start it from your app menu (or add it to PATH)." ;; esac

say "Done. Open Squelch from your app menu, or run: squelch"
say "Optional: cava (visualiser), spotifyd (play Spotify on this computer)."
