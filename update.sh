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
    "config/alacritty:alacritty" \
    "config/defaults:defaults" \
    "config/gtk-3.0:gtk-3.0" \
    "config/gtk-4.0:gtk-4.0" \
    "config/Thunar:Thunar" \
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

install -m 0644 "$REPO_DIR/config/zshrc" "$HOME/.zshrc"

for helper in theme-set defaults-set launch-terminal launch-editor launch-browser launch-files launch-agent save-displays wallpaper-set screenshot kill-focused qs-file-portal; do
    install -m 0755 "$REPO_DIR/bin/$helper" "$LOCAL_BIN/$helper"
done

# Install & enable QuickShell systemd user service (auto-restarts on crash/sleep/wake)
mkdir -p "$CONFIG_DIR/systemd/user/sway-session.target.wants"
install -m 0644 "$REPO_DIR/config/systemd/user/quickshell.service" "$CONFIG_DIR/systemd/user/quickshell.service"
if command -v systemctl >/dev/null 2>&1; then
    systemctl --user daemon-reload >/dev/null 2>&1 || true
    systemctl --user enable quickshell.service >/dev/null 2>&1 || \
        ln -sf ../quickshell.service "$CONFIG_DIR/systemd/user/sway-session.target.wants/quickshell.service"
else
    ln -sf ../quickshell.service "$CONFIG_DIR/systemd/user/sway-session.target.wants/quickshell.service"
fi

# Register QuickShell FileChooser portal (D-Bus user service + system portal definition)
mkdir -p "$HOME/.local/share/dbus-1/services"
cat > "$HOME/.local/share/dbus-1/services/org.freedesktop.impl.portal.desktop.quickshell.service" <<EOF
[D-BUS Service]
Name=org.freedesktop.impl.portal.desktop.quickshell
Exec=$LOCAL_BIN/qs-file-portal
EOF
if [ -d /usr/share/xdg-desktop-portal/portals ]; then
    sudo install -m 0644 "$REPO_DIR/config/xdg-desktop-portal/quickshell.portal" \
        /usr/share/xdg-desktop-portal/portals/quickshell.portal
fi
pkill -f "$LOCAL_BIN/qs-file-portal" 2>/dev/null || true
if command -v systemctl >/dev/null 2>&1; then
    systemctl --user restart xdg-desktop-portal.service >/dev/null 2>&1 || true
fi

# Sync active theme to Alacritty & trigger live reload
CURRENT_THEME="$("$LOCAL_BIN/theme-set" --current 2>/dev/null || echo gruvpink)"
if [ -f "$CONFIG_DIR/theme/themes/$CURRENT_THEME/alacritty.toml" ]; then
    cp -f "$CONFIG_DIR/theme/themes/$CURRENT_THEME/alacritty.toml" "$CONFIG_DIR/theme/active-alacritty.toml"
fi
[ -f "$CONFIG_DIR/alacritty/alacritty.toml" ] && touch "$CONFIG_DIR/alacritty/alacritty.toml" 2>/dev/null || true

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

# Restart QuickShell
if command -v quickshell >/dev/null 2>&1; then
    echo "==> Restarting QuickShell"
    if command -v systemctl >/dev/null 2>&1 && systemctl --user is-active --quiet sway-session.target 2>/dev/null; then
        systemctl --user stop quickshell.service >/dev/null 2>&1 || true
        pkill -x quickshell 2>/dev/null || true
        sleep 0.3
        systemctl --user start quickshell.service
    else
        pkill -x quickshell 2>/dev/null || true
        sleep 0.3
        if [ -n "${SWAYSOCK:-}" ] && command -v swaymsg >/dev/null 2>&1; then
            swaymsg exec "sh -c 'cd \"\$HOME\" && exec env GTK_THEME=adw-gtk3-dark:dark ADW_DEBUG_COLOR_SCHEME=prefer-dark XDG_CURRENT_DESKTOP=sway quickshell'" >/dev/null 2>&1 || true
        else
            (cd "$HOME" && env GTK_THEME=adw-gtk3-dark:dark ADW_DEBUG_COLOR_SCHEME=prefer-dark XDG_CURRENT_DESKTOP=sway nohup quickshell >/dev/null 2>&1 &)
            disown || true
        fi
    fi
fi

echo "==> Done!"
