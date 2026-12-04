#!/bin/bash
set -euo pipefail

# ==============================================================================
# EmuBox Host Setup Script (Linux)
# - Auto-detects AMD RX 6400 (render) and Intel iGPU QuickSync (encode) nodes
# - Installs Wolf udev rules & kernel modules (uinput, uhid)
# - Creates local SSD directories for Wolf state, saves, and ES-DE media
# - Generates .env and renders Wolf config.toml
# ==============================================================================

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"
ENV_FILE="${PROJECT_DIR}/.env"
TEMPLATE_FILE="${PROJECT_DIR}/wolf/config.toml.template"

RENDER_ONLY=false
FORCE_CONFIG=false

for arg in "$@"; do
    case "$arg" in
        --render-only) RENDER_ONLY=true ;;
        --force-config) FORCE_CONFIG=true ;;
        -h|--help)
            echo "Usage: $0 [--render-only] [--force-config]"
            exit 0
            ;;
    esac
done

info()  { printf "\033[1;34m[INFO]\033[0m  %s\n" "$*"; }
ok()    { printf "\033[1;32m[OK]\033[0m    %s\n" "$*"; }
warn()  { printf "\033[1;33m[WARN]\033[0m  %s\n" "$*"; }
err()   { printf "\033[1;31m[ERROR]\033[0m %s\n" "$*" >&2; }

detect_gpus() {
    RENDER_NODE=""
    ENCODER_NODE=""
    RENDER_PCI_SLOT=""
    RENDER_VK_SELECT=""
    ENCODER_DESC=""

    for dev in /sys/class/drm/renderD*; do
        [ -e "$dev" ] || continue
        node="/dev/dri/$(basename "$dev")"
        driver_link="${dev}/device/driver"
        [ -L "$driver_link" ] || continue
        driver="$(basename "$(readlink -f "$driver_link")")"

        vendor_hex="$(cat "${dev}/device/vendor" 2>/dev/null | sed 's/^0x//' || true)"
        device_hex="$(cat "${dev}/device/device" 2>/dev/null | sed 's/^0x//' || true)"
        pci_slot="$(grep -oP '(?<=PCI_SLOT_NAME=).*' "${dev}/device/uevent" 2>/dev/null || true)"
        gpu_id="${vendor_hex}:${device_hex}"

        info "Found GPU: ${node}  driver=${driver}  pci=${pci_slot:-unknown}  id=${gpu_id}"

        case "$driver" in
            amdgpu)
                # Navi 24 (RX 6400 / RX 6500 XT: 1002:743f, 1002:7422) lacks VCN hardware encode -> always Render GPU
                if [ "$gpu_id" = "1002:743f" ] || [ "$gpu_id" = "1002:7422" ]; then
                    RENDER_NODE="$node"
                    [ -n "$pci_slot" ] && RENDER_PCI_SLOT="pci-${pci_slot//[:.]/_}"
                    RENDER_VK_SELECT="${gpu_id}!"
                elif [ -z "$ENCODER_NODE" ]; then
                    # Second AMD GPU / Ryzen APU iGPU (e.g. Cezanne Vega 1002:1638) has VCN hardware encode
                    ENCODER_NODE="$node"
                    ENCODER_DESC="AMD VCN iGPU (${gpu_id})"
                elif [ -z "$RENDER_NODE" ]; then
                    RENDER_NODE="$node"
                    [ -n "$pci_slot" ] && RENDER_PCI_SLOT="pci-${pci_slot//[:.]/_}"
                    RENDER_VK_SELECT="${gpu_id}!"
                fi
                ;;
            i915|xe)
                if [ -z "$ENCODER_NODE" ]; then
                    ENCODER_NODE="$node"
                    ENCODER_DESC="Intel QuickSync iGPU (${gpu_id})"
                fi
                ;;
        esac
    done

    # Fallback if only one AMD GPU was found
    if [ -z "$RENDER_NODE" ] && [ -n "$ENCODER_NODE" ]; then
        RENDER_NODE="$ENCODER_NODE"
    fi
}

update_env_var() {
    local key="$1"
    local val="$2"
    if grep -q "^${key}=" "${ENV_FILE}"; then
        sed -i "s|^${key}=.*|${key}=${val}|" "${ENV_FILE}"
    else
        echo "${key}=${val}" >> "${ENV_FILE}"
    fi
}

render_wolf_config() {
    # Load .env safely
    set -a
    # shellcheck disable=SC1090
    source "${ENV_FILE}"
    set +a

    export WOLF_ENCODER_NODE_NAME="$(basename "${WOLF_ENCODER_NODE:-/dev/dri/renderD129}")"
    export EMUBOX_CLOUD_IMAGE="${EMUBOX_CLOUD_IMAGE:-emubox/cloud-launcher:latest}"

    local cfg_dir="${HOST_WOLF_DIR}/cfg"
    local target_cfg="${cfg_dir}/config.toml"

    sudo mkdir -p "${cfg_dir}" "${SAVES_HOST_PATH}" "${MEDIA_HOST_PATH}"
    # If BIOS_MOUNT_PATH is on local storage (not under /mnt), create it automatically
    if [[ "${BIOS_MOUNT_PATH:-}" != /mnt/* ]] && [ -n "${BIOS_MOUNT_PATH:-}" ]; then
        sudo mkdir -p "${BIOS_MOUNT_PATH}"
        sudo chown -R "${PUID}:${PGID}" "${BIOS_MOUNT_PATH}"
    fi
    sudo chown -R "${PUID}:${PGID}" "${HOST_WOLF_DIR}" "${SAVES_HOST_PATH}" "${MEDIA_HOST_PATH}"

    if [ -f "${target_cfg}" ] && [ "${FORCE_CONFIG}" != "true" ]; then
        warn "Existing Wolf config found at ${target_cfg}"
        warn "Saving updated template preview to ${target_cfg}.new (re-run with --force-config to overwrite, preserving paired_clients)."
        target_cfg="${target_cfg}.new"
    elif [ -f "${target_cfg}" ]; then
        cp "${target_cfg}" "${target_cfg}.bak.$(date +%Y%m%d%H%M%S)"
        info "Backed up previous config.toml"
    fi

    # Substitute ONLY our EmuBox variables (leave Wolf's {width}, {height}, {bitrate}, {session_id} untouched!)
    local vars='$WOLF_HOSTNAME $EMUBOX_ESDE_IMAGE $EMUBOX_CLOUD_IMAGE $ROMS_MOUNT_PATH $BIOS_MOUNT_PATH $SAVES_HOST_PATH $MEDIA_HOST_PATH $TZ $RX6400_DRI_PRIME $RX6400_VK_DEVICE_SELECT $WOLF_ENCODER_NODE_NAME'
    if command -v envsubst >/dev/null 2>&1; then
        envsubst "${vars}" < "${TEMPLATE_FILE}" > "${target_cfg}"
    else
        python3 - "${TEMPLATE_FILE}" "${target_cfg}" <<'PY'
import os, sys
src, dst = sys.argv[1], sys.argv[2]
with open(src, "r", encoding="utf-8") as f:
    text = f.read()
for key in [
    "WOLF_HOSTNAME", "EMUBOX_ESDE_IMAGE", "EMUBOX_CLOUD_IMAGE", "ROMS_MOUNT_PATH", "BIOS_MOUNT_PATH",
    "SAVES_HOST_PATH", "MEDIA_HOST_PATH", "TZ", "RX6400_DRI_PRIME", "RX6400_VK_DEVICE_SELECT",
    "WOLF_ENCODER_NODE_NAME",
]:
    text = text.replace("${" + key + "}", os.environ.get(key, ""))
with open(dst, "w", encoding="utf-8") as f:
    f.write(text)
PY
    fi
    ok "Rendered Wolf config -> ${target_cfg}"
}

if [ ! -f "${ENV_FILE}" ]; then
    info "Creating ${ENV_FILE} from .env.example"
    cp "${PROJECT_DIR}/.env.example" "${ENV_FILE}"
fi

if [ "${RENDER_ONLY}" = "true" ]; then
    render_wolf_config
    exit 0
fi

info "Step 1/4: Detecting GPUs (AMD RX 6400 render + iGPU hardware encoder)..."
detect_gpus

if [ -n "${RENDER_NODE}" ]; then
    ok "Detected Render GPU (RX 6400): ${RENDER_NODE}"
    update_env_var "WOLF_RENDER_NODE" "${RENDER_NODE}"
    [ -n "${RENDER_PCI_SLOT}" ] && update_env_var "RX6400_DRI_PRIME" "${RENDER_PCI_SLOT}"
    [ -n "${RENDER_VK_SELECT}" ] && update_env_var "RX6400_VK_DEVICE_SELECT" "${RENDER_VK_SELECT}"
else
    warn "No discrete amdgpu render device detected in /sys/class/drm — verify WOLF_RENDER_NODE in .env"
fi

if [ -n "${ENCODER_NODE}" ]; then
    ok "Detected Hardware Encoder GPU (${ENCODER_DESC}): ${ENCODER_NODE}"
    update_env_var "WOLF_ENCODER_NODE" "${ENCODER_NODE}"
    if [ "${RENDER_NODE}" != "${ENCODER_NODE}" ]; then
        update_env_var "WOLF_USE_ZERO_COPY" "FALSE"
    fi
else
    warn "No hardware encoder iGPU detected! Ensure your iGPU is enabled in BIOS."
    warn "Without an encoder iGPU, Wolf will fall back to CPU software encoding (x264/x265)."
fi

# Set current user UID/GID if not root
if [ "$(id -u)" -ne 0 ]; then
    update_env_var "PUID" "$(id -u)"
    update_env_var "PGID" "$(id -g)"
    if ! id -nG "$USER" | grep -qw docker; then
        warn "User '$USER' is not in the 'docker' group yet. Run: sudo usermod -aG docker $USER && newgrp docker"
    fi
fi

info "Step 2/4: Installing Wolf udev rules & virtual gamepad kernel modules..."
sudo install -m 644 "${PROJECT_DIR}/wolf/85-wolf.rules" /etc/udev/rules.d/85-wolf.rules
printf "uinput\nuhid\n" | sudo tee /etc/modules-load.d/wolf.conf >/dev/null
sudo modprobe uinput || warn "Could not modprobe uinput (may be built into kernel)"
sudo modprobe uhid   || warn "Could not modprobe uhid (may be built into kernel)"
sudo udevadm control --reload-rules
sudo udevadm trigger
ok "Installed /etc/udev/rules.d/85-wolf.rules and loaded uinput/uhid"

info "Step 3/4: Creating local directories and rendering Wolf config.toml..."
render_wolf_config

info "Step 4/4: Setup summary"
echo ""
echo "  .env file:      ${ENV_FILE}"
echo "  Render GPU:     ${RENDER_NODE:-<not detected — edit .env>} (RX 6400)"
echo "  Encoder GPU:    ${ENCODER_NODE:-<not detected — edit .env>} (${ENCODER_DESC:-check BIOS})"
echo ""
echo "Next steps:"
echo "  1. Edit .env to confirm your SMB_SHARE, ROMS_MOUNT_PATH, and BIOS_MOUNT_PATH."
echo "  2. Mount your SMB network drive:   make mount-smb"
echo "  3. Build the custom ES-DE image:   make build"
echo "  4. Start Wolf:                     make up"
echo "  5. Pair Moonlight on your Xbox:    make pair"
