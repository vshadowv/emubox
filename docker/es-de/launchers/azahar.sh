#!/bin/bash
set -euo pipefail
source /Applications/launchers/emu-common.sh
if [ ! -x /Applications/azahar.AppImage ]; then
    echo "ERROR: Azahar is not installed. Rebuild with INSTALL_AZAHAR=true." >&2
    exit 1
fi
exec /Applications/azahar.AppImage --appimage-extract-and-run "$@"
