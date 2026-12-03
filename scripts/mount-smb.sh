#!/bin/bash
set -euo pipefail

# ==============================================================================
# EmuBox Persistent SMB/CIFS Network Drive Mount Helper (systemd automount)
# Creates a boot-safe, auto-reconnecting systemd mount for your ROMs & BIOS share.
# ==============================================================================

if [ "$(id -u)" -ne 0 ]; then
    echo "Please run with sudo: sudo $0" >&2
    exit 1
fi

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"
ENV_FILE="${PROJECT_DIR}/.env"

if [ ! -f "${ENV_FILE}" ]; then
    echo "ERROR: ${ENV_FILE} not found. Run ./scripts/setup-host.sh first." >&2
    exit 1
fi

set -a
# shellcheck disable=SC1090
source "${ENV_FILE}"
set +a

if ! command -v mount.cifs >/dev/null 2>&1; then
    echo "ERROR: cifs-utils (mount.cifs) is not installed." >&2
    echo "Install it first:" >&2
    echo "  Ubuntu/Debian: sudo apt-get install -y cifs-utils" >&2
    echo "  Fedora:        sudo dnf install -y cifs-utils" >&2
    echo "  Arch:          sudo pacman -S cifs-utils" >&2
    exit 1
fi

SMB_SHARE="${SMB_SHARE:-}"
SMB_MOUNT_ROOT="${SMB_MOUNT_ROOT:-/mnt/emubox}"
SMB_USERNAME="${SMB_USERNAME:-}"
SMB_DOMAIN="${SMB_DOMAIN:-}"
SMB_VERS="${SMB_VERS:-3.0}"
SMB_READ_ONLY="${SMB_READ_ONLY:-true}"
PUID="${PUID:-1000}"
PGID="${PGID:-1000}"

echo "=== EmuBox SMB/CIFS Network Drive Setup ==="
read -rp "SMB Share URL [${SMB_SHARE}]: " input_share
SMB_SHARE="${input_share:-$SMB_SHARE}"

read -rp "Host mount point [${SMB_MOUNT_ROOT}]: " input_mnt
SMB_MOUNT_ROOT="${input_mnt:-$SMB_MOUNT_ROOT}"

read -rp "SMB Username (leave blank for guest) [${SMB_USERNAME}]: " input_user
SMB_USERNAME="${input_user:-$SMB_USERNAME}"

CRED_FILE="/etc/emubox-smb.cred"
MOUNT_OPTS="vers=${SMB_VERS},uid=${PUID},gid=${PGID},file_mode=0644,dir_mode=0755,iocharset=utf8,cache=loose,rsize=130048,wsize=130048,_netdev,nofail"

if [ "${SMB_READ_ONLY}" = "true" ]; then
    MOUNT_OPTS="ro,${MOUNT_OPTS}"
else
    MOUNT_OPTS="rw,${MOUNT_OPTS}"
fi

if [ -n "${SMB_USERNAME}" ]; then
    read -rsp "SMB Password for ${SMB_USERNAME}: " SMB_PASSWORD
    echo ""
    {
        echo "username=${SMB_USERNAME}"
        echo "password=${SMB_PASSWORD}"
        [ -n "${SMB_DOMAIN}" ] && echo "domain=${SMB_DOMAIN}"
    } > "${CRED_FILE}"
    chmod 600 "${CRED_FILE}"
    MOUNT_OPTS="${MOUNT_OPTS},credentials=${CRED_FILE}"
    echo "[OK] Saved credentials securely to ${CRED_FILE} (mode 600)"
else
    MOUNT_OPTS="${MOUNT_OPTS},guest"
fi

mkdir -p "${SMB_MOUNT_ROOT}"

# Convert mount path to systemd unit name (e.g. /mnt/emubox -> mnt-emubox)
UNIT_NAME="$(systemd-escape --path "${SMB_MOUNT_ROOT}")"
MOUNT_UNIT="/etc/systemd/system/${UNIT_NAME}.mount"
AUTOMOUNT_UNIT="/etc/systemd/system/${UNIT_NAME}.automount"

cat > "${MOUNT_UNIT}" <<EOF
[Unit]
Description=EmuBox SMB/CIFS ROMs and BIOS Share (${SMB_SHARE})
After=network-online.target
Wants=network-online.target

[Mount]
What=${SMB_SHARE}
Where=${SMB_MOUNT_ROOT}
Type=cifs
Options=${MOUNT_OPTS}

[Install]
WantedBy=multi-user.target
EOF

cat > "${AUTOMOUNT_UNIT}" <<EOF
[Unit]
Description=Automount EmuBox SMB/CIFS Share (${SMB_MOUNT_ROOT})
After=network-online.target

[Automount]
Where=${SMB_MOUNT_ROOT}
TimeoutIdleSec=0

[Install]
WantedBy=multi-user.target
EOF

systemctl daemon-reload
systemctl enable --now "${UNIT_NAME}.automount"
systemctl start "${UNIT_NAME}.mount"

echo ""
echo "[OK] Mounted ${SMB_SHARE} -> ${SMB_MOUNT_ROOT}"
echo "Top-level contents:"
ls -la "${SMB_MOUNT_ROOT}" | head -n 25
echo ""
echo "Verify ROMS_MOUNT_PATH (${ROMS_MOUNT_PATH}) and BIOS_MOUNT_PATH (${BIOS_MOUNT_PATH}) in .env match subfolders inside ${SMB_MOUNT_ROOT}."
echo "If you changed paths in .env, run: make render-config && make restart"
