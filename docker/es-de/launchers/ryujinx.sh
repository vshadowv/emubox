#!/bin/bash
set -euo pipefail
source /Applications/launchers/emu-common.sh
if [ -x /Applications/ryujinx.AppImage ]; then
    exec /Applications/ryujinx.AppImage --appimage-extract-and-run "$@"
fi
RYU_BIN=$(find /Applications/ryujinx -maxdepth 3 -type f -name "Ryujinx" -executable 2>/dev/null | head -n 1 || true)
if [ -z "${RYU_BIN}" ]; then
    echo "ERROR: Ryujinx is not installed. Set INSTALL_RYUJINX=true in .env and run: make build" >&2
    exit 1
fi
exec "${RYU_BIN}" "$@"
