#!/bin/bash
set -e

source /opt/gow/bash-lib/utils.sh
source /opt/gow/launch-comp.sh

CLOUD_URL="${CLOUD_URL:-https://luna.amazon.com}"
PROFILE_DIR="${HOME}/.config/chromium-cloud"
mkdir -p "${PROFILE_DIR}"

CHROME_BIN="$(command -v chromium-browser || command -v chromium || command -v google-chrome || true)"
if [ -z "${CHROME_BIN}" ]; then
    gow_log "ERROR: Chromium binary not found!"
    exit 1
fi

# Match Chrome/Windows User-Agent to the installed Chromium version so Amazon Luna
# serves its standard WebRTC stream without showing "Browser Not Supported".
CHROME_VER="$("${CHROME_BIN}" --version 2>/dev/null | grep -oE '[0-9]+\.[0-9]+\.[0-9]+\.[0-9]+' | head -n 1 || echo "132.0.0.0")"
USER_AGENT="${CLOUD_USER_AGENT:-Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/${CHROME_VER} Safari/537.36}"

export AMD_VULKAN_ICD="${AMD_VULKAN_ICD:-RADV}"

# Write a clean wrapper script so Sway exec passes quoted flags (including spaces in User-Agent) safely
LAUNCH_WRAPPER="/tmp/launch-cloud.sh"
cat > "${LAUNCH_WRAPPER}" <<EOF
#!/bin/bash
exec "${CHROME_BIN}" \
    --no-sandbox \
    --user-data-dir="${PROFILE_DIR}" \
    --app="${CLOUD_URL}" \
    --start-fullscreen \
    --kiosk \
    --user-agent="${USER_AGENT}" \
    --ozone-platform-hint=auto \
    --enable-gpu-rasterization \
    --ignore-gpu-blocklist \
    --autoplay-policy=no-user-gesture-required \
    --disable-dev-shm-usage \
    --no-first-run \
    --no-default-browser-check \
    --disable-infobars \
    --disable-session-crashed-bubble
EOF
chmod +x "${LAUNCH_WRAPPER}"

gow_log "EmuBox Cloud Launcher: Opening ${CLOUD_URL} (Chrome UA ${CHROME_VER})"
launcher "${LAUNCH_WRAPPER}"
