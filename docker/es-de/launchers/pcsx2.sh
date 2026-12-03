#!/bin/bash
set -euo pipefail
source /Applications/launchers/emu-common.sh
exec /Applications/pcsx2-emu.AppImage --appimage-extract-and-run "$@"
