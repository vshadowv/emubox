#!/bin/bash
set -euo pipefail
source /Applications/launchers/emu-common.sh
XENIA_BIN=$(find /Applications/xenia-canary -maxdepth 2 -type f -name "xenia_canary*" -executable | head -n 1 || true)
if [ -z "${XENIA_BIN}" ]; then
    echo "ERROR: Xenia Canary binary not found under /Applications/xenia-canary" >&2
    exit 1
fi
exec "${XENIA_BIN}" "$@"
