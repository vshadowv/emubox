#!/bin/bash
set -euo pipefail
source /Applications/launchers/emu-common.sh
if [ ! -x /Applications/eden.AppImage ]; then
    echo "ERROR: Eden is not installed. Set INSTALL_EDEN=true in .env and run: make build" >&2
    exit 1
fi
exec /Applications/eden.AppImage --appimage-extract-and-run "$@"
