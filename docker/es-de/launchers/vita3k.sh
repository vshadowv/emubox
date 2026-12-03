#!/bin/bash
set -euo pipefail
source /Applications/launchers/emu-common.sh
VITA_BIN=$(find /Applications/vita3k -maxdepth 3 -type f -name "Vita3K" -executable | head -n 1 || true)
if [ -z "${VITA_BIN}" ]; then
    echo "ERROR: Vita3K is not installed. Rebuild with INSTALL_VITA3K=true." >&2
    exit 1
fi
exec "${VITA_BIN}" "$@"
