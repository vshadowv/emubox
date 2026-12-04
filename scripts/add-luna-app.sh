#!/bin/bash
set -euo pipefail

# ==============================================================================
# Safely inserts the "Amazon Luna" app directly into Wolf's default Moonlight
# profile (id = "moonlight-profile-id") without overwriting paired_clients.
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

cp "${CFG_FILE}" "${CFG_FILE}.bak.$(date +%Y%m%d%H%M%S)"

python3 - "${CFG_FILE}" <<'PY'
import os, re, sys, tomllib

cfg_path = sys.argv[1]
with open(cfg_path, "r", encoding="utf-8") as f:
    text = f.read()

# Check if Amazon Luna is ALREADY inside the moonlight-profile-id profile
try:
    existing_cfg = tomllib.loads(text)
    for prof in existing_cfg.get("profiles", []):
        if prof.get("id") == "moonlight-profile-id":
            if any(a.get("title") == "Amazon Luna" for a in prof.get("apps", [])):
                print(f"[OK] Amazon Luna is already in moonlight-profile-id in {cfg_path}")
                print("Apps:", [a.get("title") for a in prof.get("apps", [])])
                sys.exit(0)
except Exception as e:
    print(f"WARN: Existing TOML parse warning: {e}", file=sys.stderr)

# Remove any previously misplaced Amazon Luna block (including indented toml++ blocks & runner subtable)
text = re.sub(
    r'\n*[ \t]*\[\[profiles\.apps\]\][^\[]*?\btitle\s*=\s*["\']Amazon Luna["\'].*?(?=\n[ \t]*\[\[profiles|\n[ \t]*\[gstreamer\]|\Z)',
    "\n",
    text,
    flags=re.S,
)

cloud_image = os.environ.get("EMUBOX_CLOUD_IMAGE", "emubox/cloud-launcher:latest")
tz = os.environ.get("TZ", "America/Los_Angeles")
dri_prime = os.environ.get("RX6400_DRI_PRIME", "pci-0000_03_00_0")
vk_select = os.environ.get("RX6400_VK_DEVICE_SELECT", "1002:743f!")

luna_block = f'''    [[profiles.apps]]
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

# Find the moonlight-profile-id profile and insert right before its first (possibly indented) [[profiles.apps]]
m_prof = re.search(r'id\s*=\s*["\']moonlight-profile-id["\']', text)
if not m_prof:
    print("ERROR: Could not find id = 'moonlight-profile-id' in config.toml", file=sys.stderr)
    sys.exit(1)

m_app = re.search(r'^[ \t]*\[\[profiles\.apps\]\]', text[m_prof.end():], flags=re.M)
if m_app:
    insert_at = m_prof.end() + m_app.start()
    text = text[:insert_at] + luna_block + "\n" + text[insert_at:]
else:
    line_end = text.find("\n", m_prof.end())
    insert_at = len(text) if line_end == -1 else line_end + 1
    text = text[:insert_at] + "\n" + luna_block + "\n" + text[insert_at:]

# Verify TOML parses cleanly and Amazon Luna is inside moonlight-profile-id
parsed = tomllib.loads(text)
ml_profiles = [p for p in parsed.get("profiles", []) if p.get("id") == "moonlight-profile-id"]
assert ml_profiles, "moonlight-profile-id missing after edit"
titles = [a.get("title") for a in ml_profiles[0].get("apps", [])]
assert "Amazon Luna" in titles, f"Amazon Luna not found in moonlight-profile-id: {titles}"

with open(cfg_path, "w", encoding="utf-8") as f:
    f.write(text)

print(f"[OK] Added Amazon Luna to moonlight-profile-id in {cfg_path}")
print("Moonlight apps:", titles)
PY
