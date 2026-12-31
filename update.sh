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
    "config/kitty:kitty" \
    "config/defaults:defaults" \
    "config/Thunar:Thunar" \
    "config/swaylock:swaylock" \
    "config/imv:imv" \
    "config/xdg-desktop-portal:xdg-desktop-portal" \
    "config/starship.toml:starship.toml" \
    "config/user-dirs.dirs:user-dirs.dirs" \
    "config/user-dirs.conf:user-dirs.conf" \
    "nvim:nvim" \
    "themes:theme/themes"; do
    src="$REPO_DIR/${pair%%:*}"
    dst="$CONFIG_DIR/${pair##*:}"
    rm -rf "$dst"
    cp -R "$src" "$dst"
done

install -m 0644 "$REPO_DIR/config/zshrc" "$HOME/.zshrc"
mkdir -p "$CONFIG_DIR/gtk-3.0" "$CONFIG_DIR/gtk-4.0"
install -m 0644 "$REPO_DIR/config/gtk-3.0/settings.ini" "$CONFIG_DIR/gtk-3.0/settings.ini"
install -m 0644 "$REPO_DIR/config/gtk-4.0/settings.ini" "$CONFIG_DIR/gtk-4.0/settings.ini"

for helper in theme-set defaults-set launch-terminal launch-editor launch-browser launch-files launch-agent save-displays wallpaper-set screenshot kill-focused; do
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

# One-off fix: sync display settings (resolution/Hz/scale/pos) to greetd greeter
if [ -d /etc/greetd ]; then
    echo "==> Updating greetd Sway config for display sync"
    greeter_user="greetd"
    id -u greetd >/dev/null 2>&1 || greeter_user="greeter"
    sudo install -m 0644 "$REPO_DIR/config/greeter/sway-greeter.conf" /etc/greetd/sway-greeter.conf
    if [ ! -f /etc/greetd/sway-outputs.conf ]; then
        printf '# Synced by save-displays\n' | sudo tee /etc/greetd/sway-outputs.conf >/dev/null
    fi
    sudo chmod 0644 /etc/greetd/sway-outputs.conf
    sudo chown "$USER:$greeter_user" /etc/greetd/sway-outputs.conf 2>/dev/null || sudo chown "$USER:$USER" /etc/greetd/sway-outputs.conf
    sudo restorecon -RF /etc/greetd 2>/dev/null || true
fi

# Re-apply active theme (syncs Kitty, GTK3/GTK4 Thunar CSS, ThemedFolders icons, QuickShell & Sway)
CURRENT_THEME="$("$LOCAL_BIN/theme-set" --current 2>/dev/null || echo gruvpink)"
"$LOCAL_BIN/theme-set" "$CURRENT_THEME" >/dev/null 2>&1 || true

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
