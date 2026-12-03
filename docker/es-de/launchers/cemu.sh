#!/bin/bash
set -euo pipefail
source /Applications/launchers/emu-common.sh
exec /Applications/cemu-emu.AppImage --appimage-extract-and-run "$@"
