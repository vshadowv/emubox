#!/bin/bash
set -euo pipefail

source /opt/gow/bash-lib/utils.sh
source /opt/gow/launch-comp.sh

# Ensure AMD RX 6400 rendering env vars are exported to ES-DE and all child emulators
export AMD_VULKAN_ICD="${AMD_VULKAN_ICD:-RADV}"
export APPIMAGE_EXTRACT_AND_RUN=1

if [ "${EMUBOX_LAUNCH_MODE:-esde}" = "retroarch" ]; then
    gow_log "EmuBox: Launching RetroArch directly"
    launcher "retroarch --fullscreen"
else
    gow_log "EmuBox: Launching EmulationStation Desktop Edition (ES-DE)"
    launcher "/Applications/esde.AppImage --appimage-extract-and-run --no-update-check"
fi
