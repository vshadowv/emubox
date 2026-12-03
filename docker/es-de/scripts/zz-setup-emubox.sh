#!/bin/bash
set -e

source /opt/gow/bash-lib/utils.sh

gow_log "EmuBox: Initializing emulators, cores, BIOS symlinks, and persistent saves"

RA_CFG_DIR="${HOME}/.config/retroarch"
ES_CFG_DIR="${HOME}/ES-DE"
PCSX2_CFG_DIR="${HOME}/.config/PCSX2"
DOLPHIN_CFG_DIR="${HOME}/.config/dolphin-emu"
RPCS3_CFG_DIR="${HOME}/.config/rpcs3"
XEMU_CFG_DIR="${HOME}/.local/share/xemu/xemu"
DUCK_CFG_DIR="${HOME}/.local/share/duckstation"
AZAHAR_CFG_DIR="${HOME}/.local/share/azahar-emu"

# 1. Ensure fast local persistent save directories exist under /saves
mkdir -p \
    /saves/retroarch/saves \
    /saves/retroarch/states \
    /saves/pcsx2/memcards \
    /saves/pcsx2/sstates \
    /saves/dolphin \
    /saves/rpcs3 \
    /saves/cemu \
    /saves/xemu \
    /saves/duckstation/memcards \
    /saves/duckstation/savestates \
    /saves/azahar \
    /saves/ppsspp

# 2. Wire ~/bioses symlink -> /bioses (from SMB share)
if [ -d /bioses ] && [ ! -e "${HOME}/bioses" ]; then
    ln -s /bioses "${HOME}/bioses"
fi

# 3. Sync pre-bundled Libretro cores and info files (non-destructive: only adds/updates bundled files)
mkdir -p "${RA_CFG_DIR}/cores" "${RA_CFG_DIR}/info"
if [ -d "${EMUBOX_CORES_DIR}" ]; then
    gow_log "EmuBox: Syncing bundled Libretro cores into ${RA_CFG_DIR}/cores"
    cp -u "${EMUBOX_CORES_DIR}"/*.so "${RA_CFG_DIR}/cores/" 2>/dev/null || true
fi
if [ -d "${EMUBOX_INFO_DIR}" ]; then
    cp -u "${EMUBOX_INFO_DIR}"/*.info "${RA_CFG_DIR}/info/" 2>/dev/null || true
fi

# 4. Install ES-DE custom find rules & systems (non-destructive on existing user edits)
mkdir -p "${ES_CFG_DIR}/custom_systems" "${ES_CFG_DIR}/settings"
cp -u /opt/emubox/configs/es-de/es_find_rules.xml "${ES_CFG_DIR}/custom_systems/es_find_rules.xml"
cp -u /opt/emubox/configs/es-de/es_systems.xml "${ES_CFG_DIR}/custom_systems/es_systems.xml"
if [ ! -f "${ES_CFG_DIR}/settings/es_settings.xml" ]; then
    cp /opt/emubox/configs/es-de/es_settings.xml "${ES_CFG_DIR}/settings/es_settings.xml"
fi

# 5. Install Dolphin Vulkan + Xbox defaults (first run only)
mkdir -p "${DOLPHIN_CFG_DIR}"
if [ ! -f "${DOLPHIN_CFG_DIR}/Dolphin.ini" ]; then
    cp /opt/emubox/configs/dolphin/Dolphin.ini "${DOLPHIN_CFG_DIR}/Dolphin.ini"
fi
if [ ! -f "${DOLPHIN_CFG_DIR}/GFX.ini" ]; then
    cp /opt/emubox/configs/dolphin/GFX.ini "${DOLPHIN_CFG_DIR}/GFX.ini"
fi

# 6. Install RPCS3 Vulkan defaults (first run only)
mkdir -p "${RPCS3_CFG_DIR}"
if [ ! -f "${RPCS3_CFG_DIR}/config.yml" ]; then
    cp /opt/emubox/configs/rpcs3/config.yml "${RPCS3_CFG_DIR}/config.yml"
fi

# 7. Wire xemu Xbox HDD/EEPROM onto local writable /saves/xemu (so SMB /bioses can stay read-only)
mkdir -p "${XEMU_CFG_DIR}"
if [ -f /bioses/xbox/xbox_hdd.qcow2 ] && [ ! -f /saves/xemu/xbox_hdd.qcow2 ]; then
    gow_log "EmuBox: Copying base xbox_hdd.qcow2 from /bioses/xbox to local writable /saves/xemu"
    cp /bioses/xbox/xbox_hdd.qcow2 /saves/xemu/xbox_hdd.qcow2
elif [ -f /bioses/xbox_hdd.qcow2 ] && [ ! -f /saves/xemu/xbox_hdd.qcow2 ]; then
    cp /bioses/xbox_hdd.qcow2 /saves/xemu/xbox_hdd.qcow2
fi

# 8. Wire DuckStation BIOS & save symlinks
mkdir -p "${DUCK_CFG_DIR}"
if [ -d /bioses ] && [ ! -e "${DUCK_CFG_DIR}/bios" ]; then
    ln -s /bioses "${DUCK_CFG_DIR}/bios"
fi
if [ ! -e "${DUCK_CFG_DIR}/memcards" ]; then
    ln -s /saves/duckstation/memcards "${DUCK_CFG_DIR}/memcards"
fi
if [ ! -e "${DUCK_CFG_DIR}/savestates" ]; then
    ln -s /saves/duckstation/savestates "${DUCK_CFG_DIR}/savestates"
fi

# 9. Ensure PCSX2 & Azahar config directories exist
mkdir -p "${PCSX2_CFG_DIR}/inis" "${AZAHAR_CFG_DIR}"

# 10. Auto-wire Switch keys & firmware from /bioses/switch into Eden and Ryujinx
SWITCH_BIOS_DIR="/bioses/switch"
if [ -d "${SWITCH_BIOS_DIR}" ]; then
    EDEN_DATA_DIR="${HOME}/.local/share/eden"
    EDEN_KEYS_DIR="${EDEN_DATA_DIR}/keys"
    EDEN_FW_DIR="${EDEN_DATA_DIR}/nand/system/Contents/registered"
    RYU_SYS_DIR="${HOME}/.config/Ryujinx/system"

    mkdir -p "${EDEN_KEYS_DIR}" "${EDEN_FW_DIR}" "${RYU_SYS_DIR}"

    # Sync *.keys (prod.keys, title.keys, console.keys) and key_retail.bin
    while IFS= read -r -d '' keyfile; do
        cp -u "${keyfile}" "${EDEN_KEYS_DIR}/" 2>/dev/null || true
        cp -u "${keyfile}" "${RYU_SYS_DIR}/" 2>/dev/null || true
    done < <(find "${SWITCH_BIOS_DIR}" -maxdepth 3 -type f \( -iname "*.keys" -o -iname "key_retail.bin" \) -print0)

    # Populate Eden firmware NCAs automatically on first run if not already installed
    if [ -z "$(ls -A "${EDEN_FW_DIR}" 2>/dev/null)" ]; then
        nca_found=$(find "${SWITCH_BIOS_DIR}" -maxdepth 3 -type f -iname "*.nca" | head -n 1 || true)
        if [ -n "${nca_found}" ]; then
            gow_log "EmuBox: Copying Switch firmware NCAs from ${SWITCH_BIOS_DIR} into Eden"
            find "${SWITCH_BIOS_DIR}" -maxdepth 3 -type f -iname "*.nca" -exec cp -u {} "${EDEN_FW_DIR}/" \;
        else
            fw_zip=$(find "${SWITCH_BIOS_DIR}" -maxdepth 2 -type f -iname "*firmware*.zip" | head -n 1 || true)
            if [ -n "${fw_zip}" ]; then
                gow_log "EmuBox: Extracting Switch firmware from ${fw_zip} into Eden"
                unzip -q -o -j "${fw_zip}" "*.nca" -d "${EDEN_FW_DIR}" 2>/dev/null || \
                    unzip -q -o "${fw_zip}" -d "${EDEN_FW_DIR}" 2>/dev/null || true
            fi
        fi
    fi
fi

# 11. Fix ownership for container user
chown -R "${UNAME}:${UNAME}" \
    "${ES_CFG_DIR}" \
    "${HOME}/.config" \
    "${HOME}/.local" \
    /saves \
    /media 2>/dev/null || true

gow_log "EmuBox: Initialization complete"
