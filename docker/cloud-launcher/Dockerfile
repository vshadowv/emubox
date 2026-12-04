# ==============================================================================
# EmuBox Cloud Gaming Launcher (Chromium Kiosk on Wayland/Sway)
# Designed for Amazon Luna (https://luna.amazon.com) and reusable for any
# WebRTC cloud gaming service (GeForce NOW, Xbox Cloud Gaming) via CLOUD_URL.
# ==============================================================================
FROM ghcr.io/games-on-whales/base-app:fedora

# Install Chromium + hardware decode/GPU helpers
RUN dnf install -y --skip-unavailable \
        chromium \
        mesa-va-drivers \
        vulkan-loader \
    && dnf clean all

# Configure Sway as a borderless, bar-less fullscreen kiosk for Chromium
RUN if [ -f /cfg/sway/config ]; then \
        sed -i 's|^bar swaybar_command waybar|# bar swaybar_command waybar (disabled for cloud kiosk)|' /cfg/sway/config && \
        sed -i 's|^    gaps inner .*|    gaps inner 0|' /cfg/sway/config && \
        sed -i 's|^    gaps outer .*|    gaps outer 0|' /cfg/sway/config && \
        sed -i 's|^    gaps top .*|    gaps top 0|' /cfg/sway/config && \
        sed -i 's|^    default_border .*|    default_border none|' /cfg/sway/config && \
        printf '\nfor_window [app_id="chromium.*"] fullscreen enabled\nfor_window [class="Chromium.*"] fullscreen enabled\n' >> /cfg/sway/config; \
    fi

COPY --chmod=755 scripts/startup-app.sh /opt/gow/startup-app.sh
