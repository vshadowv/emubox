#!/bin/bash
set -euo pipefail

# ==============================================================================
# EmuBox ROM & BIOS Directory Initializer
# Creates ES-DE's standard system folder names so games are auto-discovered.
# Note: Run against a writable path (if your SMB share is mounted read-only on
# the host, run this on your NAS or pass a local staging path as $1).
# ==============================================================================

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"
ENV_FILE="${PROJECT_DIR}/.env"

if [ -f "${ENV_FILE}" ]; then
    set -a
    # shellcheck disable=SC1090
    source "${ENV_FILE}"
    set +a
fi

ROMS_DIR="${1:-${ROMS_MOUNT_PATH:-/mnt/emubox/Roms}}"
BIOS_DIR="${2:-${BIOS_MOUNT_PATH:-/mnt/emubox/Bios}}"

SYSTEMS=(
    # Arcade & Neo Geo
    arcade fbneo mame neogeo naomi atomiswave
    # Nintendo
    nes fds snes n64 gc wii wiiu switch gb gbc gba nds n3ds virtualboy pokemini
    # Sega
    mastersystem gamegear megadrive genesis segacd sega32x saturn dreamcast
    # Sony
    psx ps2 ps3 psp psvita
    # Microsoft
    xbox xbox360
    # NEC / SNK / Bandai / Panasonic / Atari
    pcengine pcenginecd supergrafx pcfx ngp ngpc wonderswan wonderswancolor 3do
    atari2600 atari5200 atari7800 atarilynx atarijaguar
    # Classic Computers & Consoles
    amiga c64 dos scummvm msx colecovision intellivision vectrex
)

BIOS_SUBDIRS=(
    ps2
    xbox
    dc
    keropi
    neocd
    switch
)

echo "Creating ES-DE ROM directories in:  ${ROMS_DIR}"
for sys in "${SYSTEMS[@]}"; do
    mkdir -p "${ROMS_DIR}/${sys}"
done

echo "Creating BIOS directories in:       ${BIOS_DIR}"
mkdir -p "${BIOS_DIR}"
for sub in "${BIOS_SUBDIRS[@]}"; do
    mkdir -p "${BIOS_DIR}/${sub}"
done

echo "[OK] Created ${#SYSTEMS[@]} ROM system folders and BIOS subfolders."
echo "     Place RetroArch BIOS files directly in ${BIOS_DIR}/ (PS1 scph5501.bin, Saturn, GBA, etc.),"
echo "     PS2 BIOS files in ${BIOS_DIR}/ps2/, and Xbox MCPX/BIOS/HDD in ${BIOS_DIR}/xbox/."
