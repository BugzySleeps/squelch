#!/bin/sh
# Squelch (~/squelch): click-wheel music remote. Detaches; `squelch --foreground` keeps it attached for logs.
cd "$HOME/squelch" || exit 1
if [ "$1" = "--foreground" ]; then exec .venv/bin/python -m squelch; fi
setsid -f .venv/bin/python -m squelch >/dev/null 2>&1
