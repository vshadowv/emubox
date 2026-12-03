#!/bin/bash
set -euo pipefail
source /Applications/launchers/emu-common.sh
if [ ! -x /Applications/duckstation.AppImage ]; then
    echo "ERROR: DuckStation is not installed. Rebuild with INSTALL_DUCKSTATION=true." >&2
    exit 1
fi
exec /Applications/duckstation.AppImage --appimage-extract-and-run "$@"
