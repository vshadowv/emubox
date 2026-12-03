#!/bin/bash
set -euo pipefail
source /Applications/launchers/emu-common.sh
RYU_BIN=$(find /Applications/ryujinx -maxdepth 3 -type f -name "Ryujinx" -executable | head -n 1 || true)
if [ -z "${RYU_BIN}" ]; then
    echo "ERROR: Ryujinx is not installed. Rebuild with INSTALL_RYUJINX=true." >&2
    exit 1
fi
exec "${RYU_BIN}" "$@"
