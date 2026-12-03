#!/bin/bash
# Shared GPU & AppImage environment helpers for all EmuBox standalone emulators.
# Ensures rendering is always pinned to the AMD RX 6400 while Wolf encodes on the iGPU.
export APPIMAGE_EXTRACT_AND_RUN=1
export AMD_VULKAN_ICD="${AMD_VULKAN_ICD:-RADV}"
export DRI_PRIME="${DRI_PRIME:-1}"
if [ -n "${MESA_VK_DEVICE_SELECT:-}" ]; then
    export MESA_VK_DEVICE_SELECT
fi
