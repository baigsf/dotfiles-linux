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

# Remove leftover foot terminal if installed (Sway pulls it in as a weak dep)
if command -v foot >/dev/null 2>&1 && command -v dnf >/dev/null 2>&1; then
    echo "==> Removing foot terminal"
    sudo dnf remove -y foot || true
fi
rm -rf "$CONFIG_DIR/foot"

# Remove leftover nwg-displays if previously installed
if [ -e /usr/bin/nwg-displays ] || [ -e /usr/local/bin/nwg-displays ] || [ -e /usr/share/applications/nwg-displays.desktop ]; then
    echo "==> Removing leftover nwg-displays"
    sudo rm -rf /usr/bin/nwg-displays /usr/local/bin/nwg-displays /usr/share/applications/nwg-displays.desktop /usr/share/pixmaps/nwg-displays.svg /usr/lib/python*/site-packages/nwg_displays* 2>/dev/null || true
fi

# Ensure minimal image viewer (imv) is installed and set as default for images
if ! command -v imv >/dev/null 2>&1 && command -v dnf >/dev/null 2>&1; then
    echo "==> Installing imv (minimal Wayland image viewer)"
    sudo dnf install -y imv || true
fi
if command -v xdg-mime >/dev/null 2>&1 && command -v imv >/dev/null 2>&1; then
    xdg-mime default imv.desktop image/png image/jpeg image/webp image/gif image/bmp image/svg+xml 2>/dev/null || true
fi

# Ensure screenshot tools (grim, slurp, wl-clipboard) are installed
if command -v dnf >/dev/null 2>&1; then
    for pkg in grim slurp wl-clipboard; do
        if ! rpm -q "$pkg" >/dev/null 2>&1; then
            echo "==> Installing $pkg"
            sudo dnf install -y "$pkg" || true
        fi
    done
fi

# Install wdisplays (official Fedora repo) if missing
if ! command -v wdisplays >/dev/null 2>&1 && command -v dnf >/dev/null 2>&1; then
    echo "==> Installing wdisplays (display manager GUI)"
    sudo dnf install -y wdisplays || true
fi

# Install Discord (RPM Fusion DNF) and Proton VPN (official Fedora DNF repo) if missing
if command -v dnf >/dev/null 2>&1; then
    if ! rpm -q discord >/dev/null 2>&1; then
        echo "==> Installing Discord (DNF / RPM Fusion)"
        sudo dnf install -y discord || true
    fi
    if ! rpm -q proton-vpn-gnome-desktop >/dev/null 2>&1; then
        echo "==> Installing Proton VPN (official Fedora DNF repo)"
        fedora_ver="$(rpm -E %fedora)"
        sudo dnf install -y \
            "https://repo.protonvpn.com/fedora-${fedora_ver}-stable/protonvpn-stable-release/protonvpn-stable-release-1.0.5-1.noarch.rpm" || true
        sudo dnf install -y --refresh proton-vpn-gnome-desktop || true
    fi
fi

# Install Flatpak + Flathub apps (Spotify, Gear Lever, LocalSend) if missing
if ! command -v flatpak >/dev/null 2>&1 && command -v dnf >/dev/null 2>&1; then
    echo "==> Installing flatpak"
    sudo dnf install -y flatpak || true
fi
if command -v flatpak >/dev/null 2>&1; then
    flatpak remote-add --if-not-exists flathub https://dl.flathub.org/repo/flathub.flatpakrepo 2>/dev/null || true
    for app in com.spotify.Client it.mijorus.gearlever org.localsend.localsend_app; do
        if ! flatpak info "$app" >/dev/null 2>&1; then
            echo "==> Installing Flatpak: $app"
            flatpak install -y --noninteractive flathub "$app" || true
        fi
    done
fi
if command -v firewall-cmd >/dev/null 2>&1 && systemctl is-active --quiet firewalld; then
    if ! sudo firewall-cmd --query-port=53317/tcp >/dev/null 2>&1; then
        echo "==> Opening LocalSend port 53317 (TCP/UDP) in firewalld"
        sudo firewall-cmd --permanent --add-port=53317/tcp >/dev/null 2>&1 || true
        sudo firewall-cmd --permanent --add-port=53317/udp >/dev/null 2>&1 || true
        sudo firewall-cmd --reload >/dev/null 2>&1 || true
    fi
fi

# Ensure zsh, zoxide, fzf, and starship are installed, and wired into ~/.zshrc
if command -v dnf >/dev/null 2>&1; then
    for pkg in zsh zoxide fzf; do
        if ! rpm -q "$pkg" >/dev/null 2>&1; then
            echo "==> Installing $pkg"
            sudo dnf install -y "$pkg" || true
        fi
    done
fi
if ! command -v starship >/dev/null 2>&1 && [ ! -x "$LOCAL_BIN/starship" ]; then
    echo "==> Installing starship (official starship.rs release)"
    mkdir -p "$LOCAL_BIN"
    curl -fsSL https://starship.rs/install.sh | sh -s -- -y -b "$LOCAL_BIN" || true
fi
if command -v zsh >/dev/null 2>&1; then
    zsh_path="$(command -v zsh)"
    if [ "$(getent passwd "$USER" | cut -d: -f7)" != "$zsh_path" ]; then
        echo "==> Setting default shell to $zsh_path"
        sudo usermod -s "$zsh_path" "$USER" || true
    fi
fi
touch "$HOME/.zshrc"
if ! grep -q '\.local/bin' "$HOME/.zshrc"; then
    printf '\nexport PATH="$HOME/.local/bin:$PATH"\n' >> "$HOME/.zshrc"
fi
if ! grep -q 'defaults/env\.sh' "$HOME/.zshrc"; then
    printf '[ -f "$HOME/.config/defaults/env.sh" ] && source "$HOME/.config/defaults/env.sh"\n' >> "$HOME/.zshrc"
fi
if ! grep -q 'starship init zsh' "$HOME/.zshrc"; then
    printf 'command -v starship >/dev/null 2>&1 && eval "$(starship init zsh)"\n' >> "$HOME/.zshrc"
fi
if grep -q 'zoxide init zsh)"' "$HOME/.zshrc"; then
    sed -i 's/zoxide init zsh)"/zoxide init zsh --cmd cd)"/g' "$HOME/.zshrc"
elif ! grep -q 'zoxide init zsh' "$HOME/.zshrc"; then
    printf 'command -v zoxide >/dev/null 2>&1 && eval "$(zoxide init zsh --cmd cd)"\n' >> "$HOME/.zshrc"
fi

# Live-reload open Ghostty windows for font/config changes
pkill -SIGUSR2 ghostty 2>/dev/null || true

# Enforce system-wide dark mode & gnome-keyring PAM auto-unlock
if command -v dnf >/dev/null 2>&1; then
    for pkg in xdg-desktop-portal-gtk gsettings-desktop-schemas gnome-themes-extra gnome-keyring gnome-keyring-pam; do
        if ! rpm -q "$pkg" >/dev/null 2>&1; then
            echo "==> Installing $pkg"
            sudo dnf install -y "$pkg" || true
        fi
    done
fi
if [ -f /etc/pam.d/greetd ] && ! grep -q 'pam_gnome_keyring\.so' /etc/pam.d/greetd; then
    echo "==> Enabling gnome-keyring PAM auto-unlock in /etc/pam.d/greetd"
    printf '\nauth       optional     pam_gnome_keyring.so\nsession    optional     pam_gnome_keyring.so auto_start\n' | sudo tee -a /etc/pam.d/greetd >/dev/null
fi
# One-time reset of blank-password keyring so PAM recreates it with login password on next login
KEYRING_MARKER="$CONFIG_DIR/.keyring-pam-migrated"
if [ ! -f "$KEYRING_MARKER" ]; then
    echo "==> Resetting blank login keyring (one-time migration)"
    rm -f "$HOME/.local/share/keyrings/login.keyring" "$HOME/.local/share/keyrings/default"
    touch "$KEYRING_MARKER"
fi
if command -v gsettings >/dev/null 2>&1; then
    gsettings set org.gnome.desktop.interface color-scheme 'prefer-dark' 2>/dev/null || true
    gsettings set org.gnome.desktop.interface gtk-theme 'Adwaita-dark' 2>/dev/null || true
fi
dbus-update-activation-environment --systemd GTK_THEME=Adwaita:dark 2>/dev/null || true
systemctl --user restart xdg-desktop-portal-gtk xdg-desktop-portal 2>/dev/null || true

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

# Reload Sway if running (preserving current monitor layout first!)
if [ -z "${SWAYSOCK:-}" ]; then
    SWAYSOCK="$(find "/run/user/$(id -u)" -maxdepth 1 -name 'sway-ipc.*.sock' 2>/dev/null | head -n 1 || true)"
    export SWAYSOCK
fi
if [ -n "${SWAYSOCK:-}" ] && command -v swaymsg >/dev/null 2>&1; then
    echo "==> Saving current monitor layout and reloading Sway"
    "$LOCAL_BIN/save-displays" --quiet || true
    swaymsg reload >/dev/null 2>&1 || true
    swaymsg '[tiling] border none; [floating] border none' >/dev/null 2>&1 || true
    swaymsg 'gaps inner all set 5; gaps outer all set 0' >/dev/null 2>&1 || true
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
