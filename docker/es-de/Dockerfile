# ==============================================================================
# EmuBox Custom All-in-One Emulator Image (ES-DE + RetroArch + Standalone Emus)
# Extends Games on Whales' official Fedora ES-DE image (which already bundles
# Mesa/RADV drivers, Wayland/Sway, RetroArch, ES-DE, PCSX2, Dolphin, RPCS3,
# Cemu, xemu, and Xenia Canary).
# ==============================================================================
FROM ghcr.io/games-on-whales/es-de:fedora

ARG INSTALL_AZAHAR=true
ARG INSTALL_DUCKSTATION=true
ARG INSTALL_PPSSPP=true
ARG INSTALL_VITA3K=false

ENV APPIMAGE_EXTRACT_AND_RUN=1 \
    EMUBOX_CORES_DIR=/opt/emubox/retroarch/cores \
    EMUBOX_INFO_DIR=/opt/emubox/retroarch/info \
    EMUBOX_CONFIGS_DIR=/opt/emubox/configs

# 1. Install additional tools & Wayland Qt plugins (Mesa/Vulkan/GameMode already in base image)
RUN dnf install -y --skip-unavailable \
        unzip \
        vulkan-tools \
        qt6-qtwayland \
        qt5-qtwayland \
    && dnf clean all

# 2. Pre-bundle 35+ Libretro cores & core info files for classic consoles & arcade
RUN <<'EOF'
#!/bin/bash
set -euo pipefail

mkdir -p "${EMUBOX_CORES_DIR}" "${EMUBOX_INFO_DIR}" /saves /ROMs /bioses /media

BUILDBOT_BASE="https://buildbot.libretro.com/nightly/linux/x86_64/latest"

# Core list covering Arcade, Nintendo, Sega, Sony, NEC, SNK, Atari, 3DO, Computers
CORES=(
    # Arcade / Neo Geo / Multi-system
    "mame_libretro"
    "fbneo_libretro"
    "flycast_libretro"
    # Nintendo (NES, FDS, SNES, N64, GB/GBC, GBA, DS, Virtual Boy, Pokemon Mini)
    "mesen_libretro"
    "fceumm_libretro"
    "snes9x_libretro"
    "bsnes_libretro"
    "mupen64plus_next_libretro"
    "gambatte_libretro"
    "mgba_libretro"
    "melondsds_libretro"
    "desmume_libretro"
    "mednafen_vb_libretro"
    "pokemini_libretro"
    # Sega (SMS, Game Gear, Genesis/MD, Sega CD, 32X, Saturn, Dreamcast)
    "genesis_plus_gx_libretro"
    "picodrive_libretro"
    "mednafen_saturn_libretro"
    "kronos_libretro"
    # Sony (PS1, PSP)
    "swanstation_libretro"
    "mednafen_psx_hw_libretro"
    "mednafen_psx_libretro"
    "ppsspp_libretro"
    # NEC (PC Engine / TurboGrafx-16 / SuperGrafx / PC-FX)
    "mednafen_pce_fast_libretro"
    "mednafen_supergrafx_libretro"
    "mednafen_pcfx_libretro"
    # SNK / Bandai / Panasonic (NGP/NGPC, WonderSwan, 3DO)
    "mednafen_ngp_libretro"
    "mednafen_wswan_libretro"
    "opera_libretro"
    # Atari (2600, 5200, 7800, Lynx, Jaguar)
    "stella_libretro"
    "a5200_libretro"
    "prosystem_libretro"
    "handy_libretro"
    "virtualjaguar_libretro"
    # Classic Computers & Consoles (Amiga, C64, DOS, ScummVM, MSX, Coleco, Intv, Vectrex)
    "puae_libretro"
    "vice_x64sc_libretro"
    "dosbox_pure_libretro"
    "scummvm_libretro"
    "bluemsx_libretro"
    "gearcoleco_libretro"
    "freeintv_libretro"
    "vecx_libretro"
)

echo "**** Downloading Libretro Core Info Files ****"
curl -fsSL --retry 5 --retry-all-errors --retry-delay 2 \
    -o /tmp/info.zip "https://buildbot.libretro.com/assets/frontend/info.zip"
unzip -q -o /tmp/info.zip -d "${EMUBOX_INFO_DIR}"
rm -f /tmp/info.zip

echo "**** Downloading ${#CORES[@]} Libretro Cores ****"
downloaded=0
for core in "${CORES[@]}"; do
    url="${BUILDBOT_BASE}/${core}.so.zip"
    if curl -fsSL --retry 3 --retry-delay 2 -o "/tmp/${core}.so.zip" "$url"; then
        unzip -q -o "/tmp/${core}.so.zip" -d "${EMUBOX_CORES_DIR}"
        rm -f "/tmp/${core}.so.zip"
        downloaded=$((downloaded + 1))
    else
        echo "WARN: Could not download core ${core} from ${url} (skipping)" >&2
    fi
done

if [ "$downloaded" -lt 10 ]; then
    echo "ERROR: Too few Libretro cores downloaded (${downloaded}); buildbot may be unreachable." >&2
    exit 1
fi
echo "**** Successfully bundled ${downloaded} Libretro cores ****"
EOF

# 3. Install additional standalone emulators (Azahar 3DS, DuckStation PS1, optional Ryujinx/Vita3K)
RUN <<'EOF'
#!/bin/bash
set -euo pipefail

EMULATORS_DIR=/Applications
mkdir -p "${EMULATORS_DIR}"

github_download() {
    local repo="$1"
    local out_file="$2"
    local jq_filter="$3"
    local api_url="https://api.github.com/repos/${repo}/releases/latest"

    local response download_url
    response=$(curl -fsSL --retry 5 --retry-all-errors --retry-delay 2 "$api_url")
    download_url=$(echo "$response" | jq -r ".assets[] | ${jq_filter} | .browser_download_url" | head -n 1)

    if [ -z "$download_url" ] || [ "$download_url" = "null" ]; then
        echo "WARN: No matching asset in ${repo} for filter ${jq_filter}" >&2
        return 1
    fi
    echo "Downloading ${download_url} -> ${out_file}"
    curl -fsSL --retry 5 --retry-all-errors --retry-delay 2 -o "$out_file" "$download_url"
}

if [ "${INSTALL_AZAHAR}" = "true" ]; then
    echo "**** Installing Azahar (Nintendo 3DS) ****"
    github_download "azahar-emu/azahar" "${EMULATORS_DIR}/azahar.AppImage" \
        'select(.name == "azahar.AppImage" or (.name | endswith(".AppImage") and (contains("x86_64") or (contains("arm64") | not))))' \
        && chmod +x "${EMULATORS_DIR}/azahar.AppImage" || true
fi

if [ "${INSTALL_DUCKSTATION}" = "true" ]; then
    echo "**** Installing DuckStation (PlayStation 1) ****"
    github_download "stenzek/duckstation" "${EMULATORS_DIR}/duckstation.AppImage" \
        'select(.name == "DuckStation-x64.AppImage")' \
        && chmod +x "${EMULATORS_DIR}/duckstation.AppImage" || true
fi

if [ "${INSTALL_VITA3K}" = "true" ]; then
    echo "**** Installing Vita3K (PlayStation Vita) ****"
    if github_download "Vita3K/Vita3K" "/tmp/vita3k.zip" 'select(.name | contains("ubuntu") and endswith(".zip"))'; then
        mkdir -p "${EMULATORS_DIR}/vita3k"
        unzip -q -o /tmp/vita3k.zip -d "${EMULATORS_DIR}/vita3k"
        rm -f /tmp/vita3k.zip
        chmod -R a+rx "${EMULATORS_DIR}/vita3k"
    fi
fi

chmod -R a+rx "${EMULATORS_DIR}"
EOF

# 3b. Fix upstream ghcr.io/games-on-whales/es-de:fedora bug where ES-DE_aarch64.AppImage
#     was bundled instead of ES-DE_x64.AppImage (causing "Exec format error" on x86_64).
#     Copy the verified x86_64 AppImage from the Ubuntu :edge variant on GHCR (avoids GitLab 403s).
COPY --from=ghcr.io/games-on-whales/es-de:edge --chmod=755 /Applications/esde.AppImage /Applications/esde.AppImage
RUN head -c 20 /Applications/esde.AppImage | od -An -tx2 -j18 -N2 | grep -q "003e" \
    || { echo "ERROR: /Applications/esde.AppImage is not an x86_64 ELF binary!" >&2; exit 1; }

# 3c. Optional Nintendo Switch emulators (placed after cached core & ES-DE layers so toggling takes ~10s)
ARG INSTALL_RYUJINX=false
ARG INSTALL_EDEN=false
RUN <<'EOF'
#!/bin/bash
set -euo pipefail

EMULATORS_DIR=/Applications

if [ "${INSTALL_RYUJINX}" = "true" ]; then
    echo "**** Installing Ryujinx / Ryubing (Nintendo Switch) from Forgejo ****"
    ryu_url=$(curl -fsSL --retry 5 --retry-all-errors --retry-delay 2 \
        "https://git.ryujinx.app/api/v1/repos/Ryubing/Canary/releases?limit=1" \
        | jq -r '.[0].assets[] | select(.name | endswith("-x64.AppImage")) | .browser_download_url' \
        | head -n 1 || true)
    if [ -n "$ryu_url" ] && [ "$ryu_url" != "null" ]; then
        echo "Downloading ${ryu_url}"
        curl -fsSL --retry 5 --retry-all-errors --retry-delay 2 -o "${EMULATORS_DIR}/ryujinx.AppImage" "$ryu_url"
        chmod a+rx "${EMULATORS_DIR}/ryujinx.AppImage"
    else
        echo "ERROR: Could not find x64 AppImage from git.ryujinx.app Ryubing/Canary releases" >&2
        exit 1
    fi
fi

if [ "${INSTALL_EDEN}" = "true" ]; then
    echo "**** Installing Eden (Nintendo Switch) from Forgejo ****"
    eden_url=$(curl -fsSL --retry 5 --retry-all-errors --retry-delay 2 \
        "https://git.eden-emu.dev/api/v1/repos/eden-emu/eden/releases?limit=1" \
        | jq -r '.[0].assets[] | select(.name | (endswith(".AppImage")) and (contains("amd64") or contains("x86_64")) and (contains("zsync") | not) and (contains("SteamDeck") | not)) | .browser_download_url' \
        | head -n 1 || true)
    if [ -n "$eden_url" ] && [ "$eden_url" != "null" ]; then
        echo "Downloading ${eden_url}"
        curl -fsSL --retry 5 --retry-all-errors --retry-delay 2 -o "${EMULATORS_DIR}/eden.AppImage" "$eden_url"
        chmod a+rx "${EMULATORS_DIR}/eden.AppImage"
    else
        echo "ERROR: Could not find x86_64 AppImage from git.eden-emu.dev eden-emu/eden releases" >&2
        exit 1
    fi
fi
EOF

# 4. Copy EmuBox launcher wrappers & RX 6400 + Xbox controller default configs
COPY --chmod=755 launchers/ /Applications/launchers/
COPY configs/ /opt/emubox/configs/

# Override upstream GoW default config templates so setup-de.sh installs our RX 6400 + Xbox defaults
RUN cp -f /opt/emubox/configs/retroarch/retroarch.cfg /cfg/retroarch/retroarch.cfg && \
    cp -f /opt/emubox/configs/es-de/es_settings.xml /cfg/es/es_settings.xml && \
    cp -f /opt/emubox/configs/es-de/es_systems.xml /cfg/es/es_systems.xml && \
    cp -f /opt/emubox/configs/pcsx2/PCSX2.ini /cfg/pcsx2/PCSX2.ini && \
    cp -f /opt/emubox/configs/xemu/xemu.toml /cfg/xemu/xemu.toml && \
    if [ -f /cfg/sway/config ]; then \
        sed -i 's|^bar swaybar_command waybar|# bar swaybar_command waybar (disabled for console UI)|' /cfg/sway/config && \
        sed -i 's|^    gaps inner .*|    gaps inner 0|' /cfg/sway/config && \
        sed -i 's|^    gaps outer .*|    gaps outer 0|' /cfg/sway/config && \
        sed -i 's|^    gaps top .*|    gaps top 0|' /cfg/sway/config && \
        sed -i 's|^    default_border .*|    default_border none|' /cfg/sway/config && \
        sed -i 's|^for_window \[class="es-de"\] fullscreen disabled|for_window [class="es-de"] fullscreen enabled\nfor_window [app_id="es-de"] fullscreen enabled|' /cfg/sway/config; \
    fi

# 5. Install EmuBox init hook (runs alphabetically after GoW's setup-de.sh) and startup script
COPY --chmod=755 scripts/zz-setup-emubox.sh /etc/cont-init.d/zz-setup-emubox.sh
COPY --chmod=755 scripts/startup-app.sh /opt/gow/startup-app.sh
