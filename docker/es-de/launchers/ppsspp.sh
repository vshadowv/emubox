#!/bin/bash
set -euo pipefail
source /Applications/launchers/emu-common.sh
if command -v PPSSPPSDL >/dev/null 2>&1; then
    exec PPSSPPSDL --fullscreen "$@"
elif command -v ppsspp >/dev/null 2>&1; then
    exec ppsspp --fullscreen "$@"
else
    exec retroarch --fullscreen -L "${HOME}/.config/retroarch/cores/ppsspp_libretro.so" "$@"
fi
