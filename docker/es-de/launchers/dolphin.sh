#!/bin/bash
set -euo pipefail
source /Applications/launchers/emu-common.sh
exec /Applications/dolphin-emu.AppImage --appimage-extract-and-run "$@"
