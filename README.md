# EmuBox — Dockerized Multi-Console & Arcade Emulator Server for Moonlight (Xbox)

A self-hosted, couch-ready emulation server built on **[Games on Whales (Wolf)](https://games-on-whales.github.io/wolf/)** and a custom **[ES-DE (EmulationStation Desktop Edition)](https://es-de.org/)** Docker image containing **35+ pre-bundled Libretro cores** and **standalone emulators** from Atari/Arcade all the way through **PS2, GameCube/Wii, 3DS, Wii U, PS3, Xbox, Xbox 360, and Switch**.

Designed specifically for:
- **Host OS:** Ubuntu 24.04 LTS with Docker
- **Split-GPU Hardware:** **AMD Radeon RX 6400** (`/dev/dri/renderD128`, rendering) + **AMD Ryzen 5 5600G Cezanne Vega iGPU** (`/dev/dri/renderD129`, VCN 2.1 hardware video encoding)
- **Client:** **Moonlight on Xbox** (controller-driven console UI, zero monitor or HDMI dummy plug required)
- **Storage:** **SMB / CIFS network drive** (`//10.80.1.50/Public/Emulator`) for ROMs & BIOSes + fast local NVMe SSD (`/srv/emubox`) for saves, shader caches, and scraped box art

---

## Why Split-GPU Matters for the RX 6400

The **AMD Radeon RX 6400 (Navi 24, `1002:743f`)** has **no hardware video encoder** (VCN encode is physically disabled on Navi 24). It excels at rendering Vulkan/OpenGL emulators via Mesa/RADV, while your **Ryzen 5 5600G's Cezanne Vega iGPU (`1002:1638`)** includes **AMD VCN 2.1** hardware H.264 & HEVC encoding.

EmuBox pairs both GPUs natively via Wolf's split-GPU pipeline:

```
┌─────────────────────────┐      HEVC / H.264 + Opus + Xbox Input      ┌────────────────────────────────────────┐
│   Xbox (Moonlight App)  │ ◄────────────────────────────────────────► │         Ubuntu 24.04 Host (Docker)     │
│   Xbox Controllers      │              LAN (UDP/TCP)                 │                                        │
└─────────────────────────┘                                            │  ┌──────────────────────────────────┐  │
                                                                       │  │ Wolf (ghcr.io/games-on-whales)   │  │
                                                                       │  │  • Encode: Ryzen 5600G Vega iGPU │  │
                                                                       │  │    (/dev/dri/renderD129, VA-API) │  │
                                                                       │  │  • Input: virtual Xbox pads      │  │
                                                                       │  │    (/dev/uinput via inputtino)   │  │
                                                                       │  └───────────────┬──────────────────┘  │
                                                                       │                  │ WOLF_USE_ZERO_COPY  │
                                                                       │                  │ = FALSE             │
                                                                       │  ┌───────────────▼──────────────────┐  │
                                                                       │  │ emubox/es-de:latest (on-demand)  │  │
                                                                       │  │  • Render: AMD RX 6400 (RADV)    │  │
                                                                       │  │    (/dev/dri/renderD128 +        │  │
                                                                       │  │     DRI_PRIME + VK_DEVICE_SELECT)│  │
                                                                       │  │  • ES-DE + RetroArch + Emus      │  │
                                                                       │  └───────┬───────────────┬──────────┘  │
                                                                       └──────────┼───────────────┼─────────────┘
                                                                                  │ (ro, SMB 3.0) │ (rw, NVMe)
                                                                       ┌──────────▼──────┐ ┌──────▼────────────┐
                                                                       │ Network Drive   │ │ Local NVMe SSD    │
                                                                       │ /mnt/emubox/    │ │ /srv/emubox/      │
                                                                       │  ├─ Roms/       │ │  ├─ saves/        │
                                                                       │  └─ Bios/       │ │  ├─ media/        │
                                                                       └─────────────────┘ │  └─ wolf/         │
                                                                                           └───────────────────┘
```

### Verified DRM Render Nodes on Your Host
```bash
/dev/dri/renderD128 | driver=amdgpu | pci=0000:03:00.0 | id=1002:743f  # AMD RX 6400 (Render)
/dev/dri/renderD129 | driver=amdgpu | pci=0000:0f:00.0 | id=1002:1638  # Ryzen 5600G Vega iGPU (VCN Encode)
```

---

## Supported Systems & Emulators

| Era / Category | Systems | Emulator / Core |
|---|---|---|
| **Arcade & Neo Geo** | MAME, FinalBurn Neo, Neo Geo, Sega Naomi, Atomiswave | RetroArch (`mame`, `fbneo`, `flycast`) |
| **Nintendo Classic** | NES, FDS, SNES, N64, GB, GBC, GBA, DS, Virtual Boy, Pokémon Mini | RetroArch (`mesen`, `fceumm`, `snes9x`, `bsnes`, `mupen64plus_next`, `gambatte`, `mgba`, `melondsds`, `mednafen_vb`, `pokemini`) |
| **Nintendo Modern** | GameCube, Wii, 3DS, Wii U, Switch* | **Dolphin**, **Azahar**, **Cemu**, **Ryujinx*** |
| **Sega** | Master System, Game Gear, Genesis/Mega Drive, Sega CD, 32X, Saturn, Dreamcast | RetroArch (`genesis_plus_gx`, `picodrive`, `mednafen_saturn`, `flycast`) |
| **Sony** | PS1, PSP, PS2, PS3, PS Vita* | **DuckStation** / RetroArch (`swanstation`, `ppsspp`), **PPSSPP**, **PCSX2**, **RPCS3**, **Vita3K*** |
| **Microsoft** | Original Xbox, Xbox 360 | **xemu**, **Xenia Canary** |
| **Atari / NEC / SNK / 3DO / Computers** | Atari 2600/5200/7800/Lynx/Jaguar, PC Engine/TG-16/CD, NGP/NGPC, WonderSwan, 3DO, Amiga, C64, DOS, ScummVM, MSX, ColecoVision, Intellivision, Vectrex | RetroArch (`stella`, `a5200`, `prosystem`, `handy`, `virtualjaguar`, `mednafen_pce_fast`, `mednafen_ngp`, `mednafen_wswan`, `opera`, `puae`, `vice_x64sc`, `dosbox_pure`, `scummvm`, `bluemsx`, `gearcoleco`, `freeintv`, `vecx`) |

> \* Toggle `INSTALL_RYUJINX=true` or `INSTALL_VITA3K=true` in `.env` before running `make build` if you want Switch / Vita bundled as well. Note: with 8 GB system RAM (7.1 GiB usable), heavy PS3/Switch titles benefit from enabling zram/swap or upgrading to 16 GB RAM.

---

## Quick Start

### 1. Host Prerequisites (Ubuntu 24.04)
Add your user to the `docker` group and install VA-API diagnostic tools:
```bash
sudo usermod -aG docker "$USER" && newgrp docker
sudo apt-get update && sudo apt-get install -y gettext-base vainfo mesa-va-drivers
```

### 2. Auto-Detect GPUs & Configure Host
```bash
make setup
```
This runs [`scripts/setup-host.sh`](scripts/setup-host.sh), which:
1. Detects your **RX 6400** (`1002:743f`, `/dev/dri/renderD128`) and **Ryzen 5600G Vega VCN iGPU** (`1002:1638`, `/dev/dri/renderD129`), plus exact PCI slot & Vulkan device IDs (`DRI_PRIME`, `MESA_VK_DEVICE_SELECT`).
2. Installs Wolf's udev rules ([`wolf/85-wolf.rules`](wolf/85-wolf.rules)) and loads `uinput` + `uhid` kernel modules for virtual Xbox controllers.
3. Creates `.env` and local SSD folders (`/srv/emubox/wolf`, `/srv/emubox/saves`, `/srv/emubox/media`).
4. Renders Wolf's config to `/srv/emubox/wolf/cfg/config.toml`.

### 3. Configure & Mount Your SMB Network Drive
Edit `.env` to set `SMB_SHARE`, `ROMS_MOUNT_PATH`, and `BIOS_MOUNT_PATH`, then run:
```bash
make mount-smb
```
[`scripts/mount-smb.sh`](scripts/mount-smb.sh) sets up a **systemd automount** with SMB 3.0, read-only protection, and a `chmod 600` credentials file at `/etc/emubox-smb.cred` (so your Linux host never hangs at boot if your NAS is offline).

If you edited any paths in `.env`, re-render Wolf's config:
```bash
./scripts/setup-host.sh --force-config --render-only
```

*(Optional)* Create ES-DE's standard system subfolders on a writable ROMs share:
```bash
./scripts/init-rom-folders.sh /path/to/writable/roms /path/to/writable/bios
```

### 4. Build the Custom All-in-One Emulator Image
```bash
make build
```
This builds `emubox/es-de:latest` from [`docker/es-de/Dockerfile`](docker/es-de/Dockerfile), pre-bundling 35+ Libretro cores, core info files, standalone emulators, and RX 6400 + Xbox controller defaults.

### 5. Start Wolf (Portainer or Docker Compose) & Verify Health

**Option A — Deploy in Portainer (recommended if managing stacks in Portainer):**
1. Open **Portainer → Stacks → Add stack → Repository**.
2. Point it at this GitHub repository with **Compose path:** `portainer-stack.yml` (or paste [portainer-stack.yml](portainer-stack.yml) into the Web editor).
3. All Ryzen 5 5600G + RX 6400 defaults (`renderD128` render, `renderD129` encode, `WOLF_USE_ZERO_COPY=FALSE`, `/srv/emubox/wolf`) are already baked in — deploy the stack!

**Option B — Start via CLI:**
```bash
make up
```

Then verify everything with:
```bash
make health
```

### 6. Pair Moonlight on Your Xbox (Web UI via Wolf Den)
1. Install **Moonlight** from the Microsoft Store on your Xbox and add your Linux PC's LAN IP address — note the 4-digit PIN.
2. Open **Wolf Den** in any browser on your LAN: **`http://<host-ip>:8085`** (keep LAN-only).
3. Enter the 4-digit Moonlight PIN on the pairing page and click **Pair** — no SSH or log URLs needed!
4. In Moonlight on Xbox, select **EmuBox (EmulationStation)**! *(Fallback CLI pairing via `make pair` still works too.)*

---

## Recommended Moonlight Settings (Xbox)

- **Video Codec:** `HEVC (H.265)` (best quality-per-bitrate on AMD Cezanne VCN 2.1 + Xbox hardware decoder; fallback to `H.264` if needed)
- **Resolution & FPS:** `1080p 60fps` or `1440p 60fps` (or `4K 60fps` on Ethernet for retro/PS2/GC)
- **Bitrate:** `30–60 Mbps` on Gigabit LAN
- **Audio:** `Stereo` (or `5.1 Surround` if configured)
- **Firewall Ports** (if `ufw`/`firewalld` is enabled on the host):
  - TCP: `47984`, `47989`, `48010`
  - UDP: `47999`, `48100`, `48200`

---

## Xbox Controller Hotkeys (Pre-Configured)

| Action | RetroArch | PCSX2 |
|---|---|---|
| **Exit Game → Return to ES-DE** | `View (Select)` + `Menu (Start)` | `View` + `B` |
| Open Quick / Pause Menu | `L3` + `R3` (click both sticks) or `View` + `X` | `View` + `Menu` |
| Save State | `View` + `RB` | `View` + `RB` |
| Load State | `View` + `LB` | `View` + `LB` |
| Reset Game | `View` + `B` | — |
| Fast Forward | `View` + `A` | — |

---

## BIOS & Firmware Placement Guide

Place your legally dumped BIOS/firmware files in your SMB BIOS folder (`\\10.80.1.50\Public\Emulator\Roms\bios` → `/mnt/emubox/Roms/bios` → mounted at `/bioses` inside the container):

| System | Expected Path on SMB Share | Key Files |
|---|---|---|
| **PS1 (RetroArch / DuckStation)** | `bios/` | `scph5500.bin`, `scph5501.bin`, `scph5502.bin` |
| **PS2 (PCSX2)** | `bios/ps2/` | `SCPH-70012.bin` (or any valid PS2 BIOS dump) |
| **PS3 (RPCS3)** | Install once via RPCS3 GUI (`Emulator Tools & Launchers → rpcs3.sh`) | Official `PS3UPDAT.PUP` firmware |
| **Original Xbox (xemu)** | `bios/xbox/` | `mcpx_1.0.bin`, `Complex_4627v1.03.bin`, `xbox_hdd.qcow2` (copied automatically to writable `/saves/xemu/` on first boot) |
| **Dreamcast / Naomi (Flycast)** | `bios/dc/` | `dc_boot.bin`, `naomi.zip`, `awbios.zip` |
| **Sega Saturn / CD** | `bios/` | `sega_101.bin`, `mpr-17933.bin`, `bios_CD_U.bin` |
| **Game Boy Advance** | `bios/` | `gba_bios.bin` |
| **Nintendo DS (melonDS)** | `bios/` | `bios7.bin`, `bios9.bin`, `firmware.bin` |
| **Neo Geo (FBNeo)** | `roms/neogeo/` or `bios/` | `neogeo.zip` |

---

## Troubleshooting

- **Black screen for 15–30 seconds on first launch:** Normal on first run — `zz-setup-emubox.sh` syncs Libretro cores and downloads RetroArch menu assets into your persistent Wolf app state directory. Watch progress via `make logs`.
- **Wolf reports `Software H264 encoder detected`:** Verify `WOLF_ENCODER_NODE=/dev/dri/renderD129` (your Ryzen 5600G Cezanne Vega VCN iGPU, `1002:1638`) and NOT `renderD128` (RX 6400). Run `make health` to check `vainfo` on `renderD129`.
- **Emulators feel slow or run on the Vega iGPU:** Check `.env` has `RX6400_DRI_PRIME=pci-0000_03_00_0` and `RX6400_VK_DEVICE_SELECT=1002:743f!`, then re-render config (`./scripts/setup-host.sh --force-config --render-only`) and restart Wolf (`make restart`).
- **Stuttering when browsing ES-DE or loading saves:** Ensure `SAVES_HOST_PATH` and `MEDIA_HOST_PATH` in `.env` point to a **local SSD**, never the SMB network drive. Only `ROMS_MOUNT_PATH` and `BIOS_MOUNT_PATH` should point to SMB.
- **Xbox controller controls the host desktop too:** Re-run `make setup` so `/etc/udev/rules.d/85-wolf.rules` parks Wolf's virtual controllers on `seat9` and strips host `uaccess`.
