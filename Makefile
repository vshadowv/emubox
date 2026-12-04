.PHONY: help setup mount-smb init-roms build up down restart logs pair health render-config

help:
	@echo "EmuBox — Dockerized Multi-Console Emulator + Moonlight (Wolf) Server"
	@echo ""
	@echo "Targets:"
	@echo "  make setup          Auto-detect RX 6400 & encoder iGPU, install udev rules, create .env & config.toml"
	@echo "  make mount-smb      Configure persistent systemd automount for your SMB ROMs/BIOS share"
	@echo "  make init-roms      Create standard ES-DE ROM & BIOS directories on your ROMs path"
	@echo "  make build          Build the custom emubox/es-de:latest image (RetroArch cores + standalone emulators)"
	@echo "  make build-luna     Build the Chromium cloud launcher image for Amazon Luna"
	@echo "  make render-config  Re-render Wolf config.toml from wolf/config.toml.template and .env"
	@echo "  make up             Start Wolf streaming server"
	@echo "  make down           Stop Wolf streaming server"
	@echo "  make restart        Restart Wolf streaming server"
	@echo "  make logs           Follow Wolf logs"
	@echo "  make pair           Show Moonlight PIN pairing URLs from Wolf logs"
	@echo "  make health         Run full host, GPU, VA-API, SMB, and Docker diagnostics"

setup:
	@./scripts/setup-host.sh

render-config:
	@./scripts/setup-host.sh --render-only

mount-smb:
	@sudo ./scripts/mount-smb.sh

init-roms:
	@./scripts/init-rom-folders.sh

build:
	docker compose --profile build build emubox-esde

build-luna:
	docker compose --profile build build emubox-cloud

up:
	docker compose up -d wolf wolf-den

down:
	docker compose down

restart:
	docker compose restart wolf wolf-den

logs:
	docker compose logs -f wolf

pair:
	@echo "Watching Wolf logs for Moonlight PIN pairing URLs (Ctrl+C to exit)..."
	@docker compose logs -f wolf | grep --line-buffered -iE "pin|pair|http://"

health:
	@./scripts/check-health.sh
