#!/bin/bash
set -euo pipefail

# ==============================================================================
# Safely inserts the "Amazon Luna" app into an existing Wolf config.toml
# without overwriting paired_clients or existing app settings.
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

CFG_FILE="${HOST_WOLF_DIR:-/srv/emubox/wolf}/cfg/config.toml"

if [ ! -f "${CFG_FILE}" ]; then
    echo "ERROR: ${CFG_FILE} not found. Run 'make setup' first." >&2
    exit 1
fi

if grep -q 'title = "Amazon Luna"' "${CFG_FILE}"; then
    echo "[OK] Amazon Luna is already configured in ${CFG_FILE}"
    exit 0
fi

cp "${CFG_FILE}" "${CFG_FILE}.bak.$(date +%Y%m%d%H%M%S)"

python3 - "${CFG_FILE}" <<'PY'
import os, sys

cfg_path = sys.argv[1]
with open(cfg_path, "r", encoding="utf-8") as f:
    text = f.read()

cloud_image = os.environ.get("EMUBOX_CLOUD_IMAGE", "emubox/cloud-launcher:latest")
tz = os.environ.get("TZ", "America/Los_Angeles")
dri_prime = os.environ.get("RX6400_DRI_PRIME", "pci-0000_03_00_0")
vk_select = os.environ.get("RX6400_VK_DEVICE_SELECT", "1002:743f!")

luna_block = f'''
[[profiles.apps]]
title = "Amazon Luna"
icon_png_path = "https://upload.wikimedia.org/wikipedia/commons/thumb/1/14/Amazon_Luna_logo.png/512px-Amazon_Luna_logo.png"
start_virtual_compositor = true

[profiles.apps.runner]
type = "docker"
name = "WolfAmazonLuna"
image = "{cloud_image}"
mounts = []
env = [
    "RUN_SWAY=1",
    "CLOUD_URL=https://luna.amazon.com",
    "TZ={tz}",
    "DRI_PRIME={dri_prime}",
    "MESA_VK_DEVICE_SELECT={vk_select}",
    "AMD_VULKAN_ICD=RADV",
    "GOW_REQUIRED_DEVICES=/dev/input/* /dev/dri/*"
]
devices = []
ports = []
base_create_json = """
{{
  "HostConfig": {{
    "IpcMode": "host",
    "ShmSize": 1073741824,
    "Privileged": false,
    "CapAdd": ["NET_RAW", "MKNOD", "NET_ADMIN", "SYS_ADMIN", "SYS_NICE"],
    "DeviceCgroupRules": ["c 13:* rmw", "c 244:* rmw"]
  }}
}}
"""
'''

anchor = "[gstreamer]"
idx = text.find(anchor)
if idx == -1:
    text = text.rstrip() + "\n" + luna_block
else:
    text = text[:idx].rstrip() + "\n" + luna_block + "\n" + text[idx:]

# Validate resulting TOML before writing
import tomllib
tomllib.loads(text)

with open(cfg_path, "w", encoding="utf-8") as f:
    f.write(text)
print(f"[OK] Added Amazon Luna app to {cfg_path} (existing paired clients preserved)")
PY
