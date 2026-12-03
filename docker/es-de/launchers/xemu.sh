#!/bin/bash
set -euo pipefail
source /Applications/launchers/emu-common.sh
exec /Applications/xemu-emu.AppImage --appimage-extract-and-run "$@"
