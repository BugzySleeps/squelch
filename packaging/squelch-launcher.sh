#!/bin/sh
# Squelch launcher: detaches; `squelch --foreground` keeps it attached for logs.
# Looks for the clone in ~/squelch, or wherever SQUELCH_HOME points.
cd "${SQUELCH_HOME:-$HOME/squelch}" || exit 1
if [ "$1" = "--foreground" ]; then exec .venv/bin/python -m squelch; fi
setsid -f .venv/bin/python -m squelch >/dev/null 2>&1
