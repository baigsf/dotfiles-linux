#!/usr/bin/env bash
set -euo pipefail

# Clean update script: pulls latest repo, refreshes configs, reloads Sway & QuickShell.

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CONFIG_DIR="${XDG_CONFIG_HOME:-$HOME/.config}"
LOCAL_BIN="$HOME/.local/bin"

if [ -d "$REPO_DIR/.git" ]; then
    echo "==> Pulling latest changes"
    git -C "$REPO_DIR" pull --ff-only || true
fi

echo "==> Updating configs in $CONFIG_DIR"
mkdir -p "$CONFIG_DIR/theme" "$LOCAL_BIN"

for pair in \
    "config/sway:sway" \
    "config/quickshell:quickshell" \
    "config/ghostty:ghostty" \
    "config/defaults:defaults" \
    "config/gtk-3.0:gtk-3.0" \
    "config/gtk-4.0:gtk-4.0" \
    "config/swaylock:swaylock" \
    "config/imv:imv" \
    "config/xdg-desktop-portal:xdg-desktop-portal" \
    "config/starship.toml:starship.toml" \
    "nvim:nvim" \
    "themes:theme/themes"; do
    src="$REPO_DIR/${pair%%:*}"
    dst="$CONFIG_DIR/${pair##*:}"
    rm -rf "$dst"
    cp -R "$src" "$dst"
done

for helper in theme-set defaults-set launch-terminal launch-editor launch-browser launch-files save-displays wallpaper-set screenshot; do
    install -m 0755 "$REPO_DIR/bin/$helper" "$LOCAL_BIN/$helper"
done

# Hide GRUB boot menu for instant boot (hold Shift / tap Esc if you ever need it)
if [ -f /etc/default/grub ] && command -v grub2-mkconfig >/dev/null 2>&1; then
    echo "==> Hiding GRUB boot menu for instant boot"
    [ -f /etc/default/grub.bak ] || sudo cp /etc/default/grub /etc/default/grub.bak
    sudo sed -i 's/^GRUB_TIMEOUT=.*/GRUB_TIMEOUT=0/' /etc/default/grub
    if grep -q '^GRUB_TIMEOUT_STYLE=' /etc/default/grub; then
        sudo sed -i 's/^GRUB_TIMEOUT_STYLE=.*/GRUB_TIMEOUT_STYLE=hidden/' /etc/default/grub
    else
        echo 'GRUB_TIMEOUT_STYLE=hidden' | sudo tee -a /etc/default/grub >/dev/null
    fi
    sudo grub2-editenv - set menu_auto_hide=1 2>/dev/null || true
    sudo grub2-mkconfig -o /boot/grub2/grub.cfg >/dev/null 2>&1 || true
fi

# Reload Sway (preserving current monitor layout & Hz)
if [ -z "${SWAYSOCK:-}" ]; then
    SWAYSOCK="$(find "/run/user/$(id -u)" -maxdepth 1 -name 'sway-ipc.*.sock' 2>/dev/null | head -n 1 || true)"
    export SWAYSOCK
fi
if [ -n "${SWAYSOCK:-}" ] && command -v swaymsg >/dev/null 2>&1; then
    echo "==> Reloading Sway"
    "$LOCAL_BIN/save-displays" --quiet || true
    swaymsg reload >/dev/null 2>&1 || true
fi

# Live-reload Ghostty & restart QuickShell
pkill -SIGUSR2 ghostty 2>/dev/null || true
if command -v quickshell >/dev/null 2>&1; then
    echo "==> Restarting QuickShell"
    pkill -x quickshell 2>/dev/null || true
    sleep 0.3
    (cd "$HOME" && nohup quickshell >/dev/null 2>&1 &)
    disown || true
fi

echo "==> Done!"
