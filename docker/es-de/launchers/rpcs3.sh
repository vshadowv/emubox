#!/bin/bash
set -euo pipefail
source /Applications/launchers/emu-common.sh
exec /Applications/rpcs3-emu.AppImage --appimage-extract-and-run "$@"
