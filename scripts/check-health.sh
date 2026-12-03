#!/bin/bash
set -euo pipefail

# ==============================================================================
# EmuBox Diagnostic & Health Check Script
# Verifies Split-GPU nodes, Intel VA-API encode, udev, SMB mounts, Docker, & ports
# ==============================================================================

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"
ENV_FILE="${PROJECT_DIR}/.env"

PASS=0
WARN=0
FAIL=0

pass() { printf "\033[1;32m[PASS]\033[0m %s\n" "$*"; PASS=$((PASS + 1)); }
warn() { printf "\033[1;33m[WARN]\033[0m %s\n" "$*"; WARN=$((WARN + 1)); }
fail() { printf "\033[1;31m[FAIL]\033[0m %s\n" "$*"; FAIL=$((FAIL + 1)); }

echo "============================================================"
echo " EmuBox Health Check (RX 6400 + Ryzen Vega VCN + Wolf)"
echo "============================================================"

if [ -f "${ENV_FILE}" ]; then
    set -a
    # shellcheck disable=SC1090
    source "${ENV_FILE}"
    set +a
    pass "Loaded .env configuration"
else
    fail ".env not found — run ./scripts/setup-host.sh"
fi

# 1. Check DRM render nodes
echo ""
echo "--- GPUs (DRM Render Nodes) ---"
for dev in /sys/class/drm/renderD*; do
    [ -e "$dev" ] || continue
    node="/dev/dri/$(basename "$dev")"
    driver="$(basename "$(readlink -f "${dev}/device/driver" 2>/dev/null)" 2>/dev/null || echo unknown)"
    ven="$(cat "${dev}/device/vendor" 2>/dev/null | sed 's/^0x//' || true)"
    did="$(cat "${dev}/device/device" 2>/dev/null | sed 's/^0x//' || true)"
    echo "  ${node} -> ${driver} (${ven}:${did})"
done

if [ -n "${WOLF_RENDER_NODE:-}" ] && [ -e "${WOLF_RENDER_NODE}" ]; then
    pass "Render GPU node exists: ${WOLF_RENDER_NODE}"
else
    fail "Render GPU node missing: ${WOLF_RENDER_NODE:-unset}"
fi

if [ -n "${WOLF_ENCODER_NODE:-}" ] && [ -e "${WOLF_ENCODER_NODE}" ]; then
    pass "Encoder GPU node exists: ${WOLF_ENCODER_NODE}"
else
    fail "Encoder GPU node missing: ${WOLF_ENCODER_NODE:-unset}"
fi

if [ "${WOLF_RENDER_NODE:-}" != "${WOLF_ENCODER_NODE:-}" ]; then
    if [ "${WOLF_USE_ZERO_COPY:-TRUE}" = "FALSE" ]; then
        pass "Split-GPU mode active with WOLF_USE_ZERO_COPY=FALSE (required for cross-GPU render -> encode)"
    else
        fail "WOLF_RENDER_NODE != WOLF_ENCODER_NODE, but WOLF_USE_ZERO_COPY is not FALSE!"
    fi
fi

# 2. Check VA-API encode profiles if vainfo is installed
if command -v vainfo >/dev/null 2>&1 && [ -e "${WOLF_ENCODER_NODE:-/dev/null}" ]; then
    if [ ! -r "${WOLF_ENCODER_NODE}" ]; then
        warn "Cannot open ${WOLF_ENCODER_NODE} as $USER (add yourself to render group or test with: sudo vainfo --display drm --device ${WOLF_ENCODER_NODE})"
    elif vainfo --display drm --device "${WOLF_ENCODER_NODE}" 2>/dev/null | grep -q "VAEntrypointEncSlice"; then
        pass "VA-API hardware encoder verified on ${WOLF_ENCODER_NODE}"
    else
        warn "vainfo did not report VAEntrypointEncSlice on ${WOLF_ENCODER_NODE} (install mesa-va-drivers and verify WOLF_ENCODER_NODE)"
    fi
else
    warn "vainfo not installed — install 'vainfo' (and 'mesa-va-drivers') to verify VCN VA-API encode profiles directly"
fi

# 3. Check virtual input devices & udev rules
echo ""
echo "--- Virtual Gamepad / Input Devices ---"
[ -e /dev/uinput ] && pass "/dev/uinput present" || fail "/dev/uinput missing (run: sudo modprobe uinput)"
[ -e /dev/uhid ]   && pass "/dev/uhid present"   || warn "/dev/uhid missing (optional for Xbox pads, needed for DualSense)"
[ -f /etc/udev/rules.d/85-wolf.rules ] && pass "Wolf udev rules installed (/etc/udev/rules.d/85-wolf.rules)" || fail "Missing /etc/udev/rules.d/85-wolf.rules (run: make setup)"

# 4. Check SMB ROMs/BIOS mounts & local SSD directories
echo ""
echo "--- Storage & Network Drive (SMB) ---"
if [ -n "${ROMS_MOUNT_PATH:-}" ] && [ -d "${ROMS_MOUNT_PATH}" ]; then
    if mountpoint -q "$(dirname "${ROMS_MOUNT_PATH}")" 2>/dev/null || mountpoint -q "${ROMS_MOUNT_PATH}" 2>/dev/null; then
        pass "ROMs network path mounted: ${ROMS_MOUNT_PATH}"
    else
        warn "ROMs path exists locally (${ROMS_MOUNT_PATH}) but does not appear to be an active mountpoint"
    fi
else
    fail "ROMS_MOUNT_PATH missing: ${ROMS_MOUNT_PATH:-unset} (run: make mount-smb)"
fi

if [ -n "${BIOS_MOUNT_PATH:-}" ] && [ -d "${BIOS_MOUNT_PATH}" ]; then
    pass "BIOS path accessible: ${BIOS_MOUNT_PATH}"
else
    warn "BIOS_MOUNT_PATH missing: ${BIOS_MOUNT_PATH:-unset}"
fi

for d in "${HOST_WOLF_DIR:-}" "${SAVES_HOST_PATH:-}" "${MEDIA_HOST_PATH:-}"; do
    if [ -n "$d" ] && [ -w "$d" ]; then
        pass "Writable local dir: $d"
    else
        fail "Local dir missing or not writable: ${d:-unset}"
    fi
done

# 5. Check Docker, custom image, and Wolf container
echo ""
echo "--- Docker & Wolf Service ---"
if docker info >/dev/null 2>&1; then
    pass "Docker daemon reachable"
    if docker image inspect "${EMUBOX_ESDE_IMAGE:-emubox/es-de:latest}" >/dev/null 2>&1; then
        pass "Custom emulator image built: ${EMUBOX_ESDE_IMAGE:-emubox/es-de:latest}"
    else
        warn "Custom image ${EMUBOX_ESDE_IMAGE:-emubox/es-de:latest} not built yet (run: make build)"
    fi

    if docker ps --format '{{.Names}}' | grep -qx 'emubox-wolf'; then
        pass "Wolf container (emubox-wolf) is running"
    else
        warn "Wolf container (emubox-wolf) is not running (run: make up)"
    fi
else
    fail "Cannot talk to Docker daemon (is your user in the 'docker' group?)"
fi

echo ""
echo "============================================================"
echo " Summary: ${PASS} passed, ${WARN} warnings, ${FAIL} failed"
echo "============================================================"
[ "${FAIL}" -eq 0 ]
