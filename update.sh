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

# Fix Gear Lever & AppImages: install fuse/fuse-libs (libfuse2) + dconf, ensure ~/.local/share/applications exists, force libadwaita dark mode
mkdir -p "$HOME/.local/share/applications" "$HOME/AppImages"
if command -v dnf >/dev/null 2>&1; then
    echo "==> Installing fuse, fuse-libs (AppImage support), and dconf"
    sudo dnf install -y --skip-unavailable fuse fuse-libs dconf || true
fi
if command -v flatpak >/dev/null 2>&1; then
    flatpak override --user --env=GTK_THEME=Adwaita:dark --env=ADW_DEBUG_COLOR_SCHEME=prefer-dark || true
fi
if command -v gsettings >/dev/null 2>&1; then
    gsettings set org.gnome.desktop.interface color-scheme 'prefer-dark' 2>/dev/null || true
    gsettings set org.gnome.desktop.interface gtk-theme 'Adwaita-dark' 2>/dev/null || true
fi
systemctl --user restart xdg-desktop-portal-gtk xdg-desktop-portal 2>/dev/null || true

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
