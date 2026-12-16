#!/usr/bin/env bash
set -euo pipefail

# Micro update script: pulls latest repo changes, refreshes installed configs,
# reloads Sway, and restarts QuickShell cleanly.

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CONFIG_DIR="${XDG_CONFIG_HOME:-$HOME/.config}"
LOCAL_BIN="$HOME/.local/bin"

if [ -d "$REPO_DIR/.git" ]; then
    echo "==> Pulling latest changes"
    git -C "$REPO_DIR" pull --ff-only || true
fi

echo "==> Updating configs in $CONFIG_DIR"
mkdir -p "$CONFIG_DIR/theme" "$LOCAL_BIN"

# Preserve saved nwg-displays monitor layout across config updates
SAVED_OUTPUTS=""
SAVED_WORKSPACES=""
[ -f "$CONFIG_DIR/sway/outputs" ] && SAVED_OUTPUTS="$(mktemp)" && cp "$CONFIG_DIR/sway/outputs" "$SAVED_OUTPUTS"
[ -f "$CONFIG_DIR/sway/workspaces" ] && SAVED_WORKSPACES="$(mktemp)" && cp "$CONFIG_DIR/sway/workspaces" "$SAVED_WORKSPACES"

for pair in \
    "config/sway:sway" \
    "config/quickshell:quickshell" \
    "config/ghostty:ghostty" \
    "config/defaults:defaults" \
    "config/gtk-3.0:gtk-3.0" \
    "config/gtk-4.0:gtk-4.0" \
    "nvim:nvim" \
    "themes:theme/themes"; do
    src="$REPO_DIR/${pair%%:*}"
    dst="$CONFIG_DIR/${pair##*:}"
    rm -rf "$dst"
    cp -R "$src" "$dst"
done

[ -n "$SAVED_OUTPUTS" ] && mv "$SAVED_OUTPUTS" "$CONFIG_DIR/sway/outputs"
[ -n "$SAVED_WORKSPACES" ] && mv "$SAVED_WORKSPACES" "$CONFIG_DIR/sway/workspaces"

for helper in theme-set defaults-set launch-terminal launch-editor launch-browser launch-files; do
    install -m 0755 "$REPO_DIR/bin/$helper" "$LOCAL_BIN/$helper"
done

# Install nwg-displays (official upstream drag-and-drop monitor arranger) if missing
if ! command -v nwg-displays >/dev/null 2>&1 && command -v dnf >/dev/null 2>&1; then
    echo "==> Installing nwg-displays (drag-and-drop monitor arranger)"
    sudo dnf install -y --skip-unavailable gtk3 gtk-layer-shell python3 python3-gobject python3-i3ipc python3-setuptools python3-wheel python3-pip wlr-randr || true
    tmp_dir="$(mktemp -d /tmp/nwg-displays-XXXXXX)"
    if git clone --depth 1 "https://github.com/nwg-piotr/nwg-displays.git" "$tmp_dir"; then
        (cd "$tmp_dir" && sudo ./install.sh) || true
    fi
    rm -rf "$tmp_dir"
fi

# Enforce system-wide dark mode for GTK3/GTK4/libadwaita (Nautilus, browsers, etc.)
if command -v gsettings >/dev/null 2>&1; then
    gsettings set org.gnome.desktop.interface color-scheme 'prefer-dark' 2>/dev/null || true
    gsettings set org.gnome.desktop.interface gtk-theme 'Adwaita-dark' 2>/dev/null || true
fi

# Update QuickShell greeter only if installed and changed
if [ -d /etc/greetd/quickshell ]; then
    if ! cmp -s "$REPO_DIR/config/greeter/shell.qml" /etc/greetd/quickshell/shell.qml || \
       ! cmp -s "$REPO_DIR/config/greeter/sway-greeter.conf" /etc/greetd/sway-greeter.conf; then
        echo "==> Updating QuickShell greeter in /etc/greetd"
        sudo install -m 0644 "$REPO_DIR/config/greeter/shell.qml" /etc/greetd/quickshell/shell.qml
        sudo install -m 0644 "$REPO_DIR/config/greeter/sway-greeter.conf" /etc/greetd/sway-greeter.conf
        sudo restorecon -RF /etc/greetd 2>/dev/null || true
    fi
fi

# Reload Sway if running
if [ -n "${SWAYSOCK:-}" ] && command -v swaymsg >/dev/null 2>&1; then
    echo "==> Reloading Sway"
    swaymsg reload >/dev/null 2>&1 || true
    swaymsg '[tiling] border none; [floating] border none' >/dev/null 2>&1 || true
fi

# Restart QuickShell cleanly
if command -v quickshell >/dev/null 2>&1; then
    echo "==> Restarting QuickShell"
    pkill -x quickshell 2>/dev/null || true
    sleep 0.3
    nohup quickshell >/dev/null 2>&1 &
    disown || true
fi

echo "==> Done!"
