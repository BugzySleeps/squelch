#!/bin/sh
# Dev aid: (re)launch Squelch, optionally on a page, and screenshot its window.  tools/shot.sh out.png [page]
pkill -f '^\.venv/bin/python -m squelch'
cd "$(dirname "$0")/.." || exit 1
SQUELCH_OPEN="$2" .venv/bin/python -m squelch > "${SQUELCH_LOG:-/dev/null}" 2>&1 &
sleep "${SQUELCH_WAIT:-3}"
# capture the window itself (foreign toplevel), so other windows on top don't get in the way
ID=$(hyprctl clients -j | python3 -c "import json,sys; print([c for c in json.load(sys.stdin) if c['class']=='squelch'][0]['stableId'])")
grim -T "$ID" "$1"
