#!/usr/bin/env bash
set -euo pipefail

# =============================================================================
# Fedora Server -> Sway + QuickShell (Omarchy-inspired) Dotfiles Installer
# =============================================================================

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CONFIG_DIR="${XDG_CONFIG_HOME:-$HOME/.config}"
LOCAL_BIN="$HOME/.local/bin"
DEFAULT_THEME="gruvpink"

DOTFILES_ONLY=false
NO_GREETD=false

for arg in "$@"; do
    case "$arg" in
        --dotfiles-only) DOTFILES_ONLY=true ;;
        --no-greetd)     NO_GREETD=true ;;
        --theme=*)       DEFAULT_THEME="${arg#*=}" ;;
        -h|--help)
            cat <<EOF
Usage: ./install.sh [OPTIONS]

Options:
  --dotfiles-only   Skip DNF package installation & systemd setup; only copy dotfiles
  --no-greetd       Do not install/enable greetd + QuickShell greeter (launch sway from TTY instead)
  --theme=<name>    Initial theme to apply (default: gruvpink)
  -h, --help        Show this help
EOF
            exit 0
            ;;
        *)
            echo "Unknown option: $arg" >&2
            exit 1
            ;;
    esac
done

if [ "$(id -u)" -eq 0 ]; then
    echo "Please run this script as your normal user (not root). It will call sudo when needed." >&2
    exit 1
fi

log()  { printf '\n\033[1;37m==> %s\033[0m\n' "$*"; }
warn() { printf '\033[1;33m[warn] %s\033[0m\n' "$*"; }

# -----------------------------------------------------------------------------
# 1. Install Fedora Packages (from minimal Fedora Server)
# -----------------------------------------------------------------------------
install_packages() {
    if ! command -v dnf >/dev/null 2>&1; then
        echo "Error: dnf not found. This installer targets Fedora Server." >&2
        exit 1
    fi

    log "Enabling RPM Fusion (for mpv)"
    sudo dnf install -y dnf-plugins-core || true
    sudo dnf install -y \
        "https://mirrors.rpmfusion.org/free/fedora/rpmfusion-free-release-$(rpm -E %fedora).noarch.rpm" \
        "https://mirrors.rpmfusion.org/nonfree/fedora/rpmfusion-nonfree-release-$(rpm -E %fedora).noarch.rpm" || true

    log "Adding official Tailscale & Brave Fedora DNF repos"
    curl -fsSL https://pkgs.tailscale.com/stable/fedora/tailscale.repo | sudo tee /etc/yum.repos.d/tailscale.repo >/dev/null || true
    curl -fsSL https://brave-browser-rpm-release.s3.brave.com/brave-browser.repo | sudo tee /etc/yum.repos.d/brave-browser.repo >/dev/null || true

    log "Installing Sway, QuickShell, Wayland utilities, PipeWire, NetworkManager & Bluetooth"
    local pkgs=(
        # Sway & Wayland core
        sway
        sway-systemd
        swaybg
        swaylock
        swayidle
        xdg-desktop-portal
        xdg-desktop-portal-wlr
        xdg-desktop-portal-gtk
        gsettings-desktop-schemas
        dconf
        adwaita-icon-theme
        adw-gtk3-theme
        fuse
        fuse-libs
        gnome-keyring
        gnome-keyring-pam
        mesa-dri-drivers
        mesa-vulkan-drivers
        qt6-qtwayland

        # QuickShell
        quickshell

        # Apps: Terminal, Editor, Browser, File Manager (Omarchy-style), Media, Comms
        kitty
        zsh
        zoxide
        fzf
        eza
        neovim
        ripgrep
        fd-find
        gcc
        gcc-c++
        make
        nodejs
        npm
        brave-origin
        Thunar
        xdg-user-dirs
        gvfs
        gvfs-mtp
        gvfs-smb
        celluloid
        ffmpeg
        imv
        discord

        # Wayland utilities & Flatpak
        flatpak
        wdisplays
        grim
        slurp
        wl-clipboard
        libnotify
        brightnessctl
        playerctl
        unzip
        curl
        git

        # Audio (PipeWire + Bluetooth A2DP codecs)
        pipewire
        pipewire-pulseaudio
        pipewire-alsa
        pipewire-codec-aptx
        libspa-bluetooth
        wireplumber
        pipewire-utils
        pavucontrol

        # Networking & Bluetooth
        NetworkManager
        NetworkManager-wifi
        tailscale
        bluez
        bluez-tools

        # Base fonts
        jetbrains-mono-fonts-all
        google-noto-sans-fonts
        dejavu-sans-mono-fonts
    )

    if [ "$NO_GREETD" = false ]; then
        pkgs+=(greetd greetd-selinux)
    fi

    sudo dnf install -y --skip-unavailable --exclude=foot "${pkgs[@]}"
}

# -----------------------------------------------------------------------------
# 2. Install JetBrainsMono Nerd Font (for crisp icons in bar & menus)
# -----------------------------------------------------------------------------
install_nerd_font() {
    local font_dir="$HOME/.local/share/fonts/JetBrainsMonoNerdFont"
    if [ -d "$font_dir" ] && [ -n "$(ls -A "$font_dir" 2>/dev/null)" ]; then
        log "JetBrainsMono Nerd Font already installed"
        return
    fi

    log "Installing JetBrainsMono Nerd Font"
    mkdir -p "$font_dir"
    local tmp_zip
    tmp_zip="$(mktemp /tmp/jbmono-XXXXXX.zip)"
    if curl -fsSL "https://github.com/ryanoasis/nerd-fonts/releases/latest/download/JetBrainsMono.zip" -o "$tmp_zip"; then
        unzip -qo "$tmp_zip" -d "$font_dir"
        rm -f "$tmp_zip"
        fc-cache -fv >/dev/null 2>&1 || true
    else
        rm -f "$tmp_zip"
        warn "Could not download JetBrainsMono Nerd Font (offline?). Falling back to system JetBrains Mono."
    fi
}

# -----------------------------------------------------------------------------
# 2a. Install Starship prompt (official first-party release binary)
# -----------------------------------------------------------------------------
install_starship() {
    if command -v starship >/dev/null 2>&1 || [ -x "$LOCAL_BIN/starship" ]; then
        log "Starship already installed"
    else
        log "Installing Starship from official starship.rs release"
        mkdir -p "$LOCAL_BIN"
        curl -fsSL https://starship.rs/install.sh | sh -s -- -y -b "$LOCAL_BIN" || warn "Starship install failed"
    fi

    # Fallback: install official eza binary if not packaged in this Fedora release's DNF
    if ! command -v eza >/dev/null 2>&1 && [ ! -x "$LOCAL_BIN/eza" ]; then
        log "Installing eza from official eza-community GitHub release"
        mkdir -p "$LOCAL_BIN"
        local arch
        arch="$(uname -m)"
        curl -fsSL "https://github.com/eza-community/eza/releases/latest/download/eza_${arch}-unknown-linux-gnu.tar.gz" \
            | tar -xz -C "$LOCAL_BIN" || warn "eza fallback install failed"
        chmod +x "$LOCAL_BIN/eza" 2>/dev/null || true
    fi
}

# -----------------------------------------------------------------------------
# 2b. Install Proton VPN (official Fedora DNF repo) & Flathub Apps (Spotify, Gear Lever)
# -----------------------------------------------------------------------------
install_protonvpn() {
    if rpm -q proton-vpn-gnome-desktop >/dev/null 2>&1; then
        log "Proton VPN already installed"
        return
    fi

    log "Installing Proton VPN from official Fedora DNF repo"
    local fedora_ver
    fedora_ver="$(rpm -E %fedora)"
    sudo dnf install -y \
        "https://repo.protonvpn.com/fedora-${fedora_ver}-stable/protonvpn-stable-release/protonvpn-stable-release-1.0.5-1.noarch.rpm" || true
    sudo dnf install -y --refresh proton-vpn-gnome-desktop || warn "Proton VPN DNF install failed"
}

install_flatpaks() {
    if ! command -v flatpak >/dev/null 2>&1; then
        warn "flatpak not found; skipping Flatpak apps"
        return
    fi

    log "Adding Flathub remote and installing Zen Browser, Spotify, Gear Lever, and LocalSend"
    flatpak remote-add --if-not-exists flathub https://dl.flathub.org/repo/flathub.flatpakrepo || true
    flatpak install -y --noninteractive flathub \
        app.zen_browser.zen \
        com.spotify.Client \
        it.mijorus.gearlever \
        org.localsend.localsend_app || warn "Some Flatpak apps failed to install"

    # Enforce dark mode inside all Flatpak sandboxes (Zen Browser, Gear Lever / libadwaita, etc.)
    flatpak override --user --env=GTK_THEME=Adwaita:dark --env=ADW_DEBUG_COLOR_SCHEME=prefer-dark || true

    # Open LocalSend LAN discovery/transfer port (53317 TCP/UDP) in firewalld
    if command -v firewall-cmd >/dev/null 2>&1 && systemctl is-active --quiet firewalld; then
        log "Opening LocalSend port 53317 (TCP/UDP) in firewalld"
        sudo firewall-cmd --permanent --add-port=53317/tcp >/dev/null 2>&1 || true
        sudo firewall-cmd --permanent --add-port=53317/udp >/dev/null 2>&1 || true
        sudo firewall-cmd --reload >/dev/null 2>&1 || true
    fi
}

# -----------------------------------------------------------------------------
# 3. Enable System Services (NetworkManager, Bluetooth, greetd)
# -----------------------------------------------------------------------------
configure_services() {
    log "Enabling NetworkManager, Bluetooth, and Tailscale services"
    sudo systemctl enable --now NetworkManager.service || true
    sudo systemctl enable --now bluetooth.service || true
    if command -v tailscale >/dev/null 2>&1; then
        sudo systemctl enable --now tailscaled.service || true
        sudo tailscale set --operator="$USER" 2>/dev/null || true
    fi

    # Add user to video & input groups for brightness/input tools
    sudo usermod -aG video,input "$USER" || true

    if [ "$NO_GREETD" = false ] && command -v greetd >/dev/null 2>&1; then
        log "Configuring greetd with QuickShell Greeter (hosted on minimal Sway)"

        local greeter_user="greetd"
        if ! id -u greetd >/dev/null 2>&1; then
            if id -u greeter >/dev/null 2>&1; then
                greeter_user="greeter"
            else
                sudo useradd -r -M -s /usr/sbin/nologin greeter
                greeter_user="greeter"
            fi
        fi
        sudo usermod -aG video,render,input "$greeter_user" 2>/dev/null || true

        sudo mkdir -p /etc/greetd/quickshell
        sudo chmod 0755 /etc/greetd /etc/greetd/quickshell
        sudo install -m 0644 "$REPO_DIR/config/greeter/shell.qml" /etc/greetd/quickshell/shell.qml
        sudo install -m 0644 "$REPO_DIR/config/greeter/sway-greeter.conf" /etc/greetd/sway-greeter.conf

        # Pre-fill current user in greeter
        printf '%s\n' "$USER" | sudo tee /etc/greetd/default-user >/dev/null
        sudo chmod 0644 /etc/greetd/default-user

        # Sync initial theme colors and allow user's `theme-set` to update them without sudo
        sudo install -m 0644 "$REPO_DIR/themes/$DEFAULT_THEME/colors.json" /etc/greetd/theme-colors.json
        sudo chown "$USER:$greeter_user" /etc/greetd/theme-colors.json 2>/dev/null || sudo chown "$USER:$USER" /etc/greetd/theme-colors.json

        # Allow user's `save-displays` to sync monitor resolution/refresh rate to the greeter without sudo
        printf '# Synced by save-displays\n' | sudo tee /etc/greetd/sway-outputs.conf >/dev/null
        sudo chmod 0644 /etc/greetd/sway-outputs.conf
        sudo chown "$USER:$greeter_user" /etc/greetd/sway-outputs.conf 2>/dev/null || sudo chown "$USER:$USER" /etc/greetd/sway-outputs.conf

        sudo tee /etc/greetd/config.toml >/dev/null <<EOF
[terminal]
vt = 1

[default_session]
command = "sway --config /etc/greetd/sway-greeter.conf"
user = "$greeter_user"
EOF
        sudo chmod 0644 /etc/greetd/config.toml
        sudo restorecon -RF /etc/greetd 2>/dev/null || true

        # Wire gnome-keyring PAM auto-unlock into greetd (optional so it can never block login)
        if [ -f /etc/pam.d/greetd ] && ! grep -q 'pam_gnome_keyring\.so' /etc/pam.d/greetd; then
            printf '\nauth       optional     pam_gnome_keyring.so\nsession    optional     pam_gnome_keyring.so auto_start\n' | sudo tee -a /etc/pam.d/greetd >/dev/null
        fi

        sudo systemctl enable greetd.service
        sudo systemctl set-default graphical.target
    fi

    # Hide GRUB boot menu for instant boot (hold Shift / tap Esc if you ever need it)
    if [ -f /etc/default/grub ] && command -v grub2-mkconfig >/dev/null 2>&1; then
        log "Configuring GRUB for instant hidden boot"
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

    # Set SELinux to permissive mode (logs denials without blocking, keeps file labels intact)
    if [ -f /etc/selinux/config ]; then
        log "Setting SELinux to permissive mode"
        if grep -q '^SELINUX=' /etc/selinux/config; then
            sudo sed -i 's/^SELINUX=.*/SELINUX=permissive/' /etc/selinux/config
        else
            echo 'SELINUX=permissive' | sudo tee -a /etc/selinux/config >/dev/null
        fi
        if command -v setenforce >/dev/null 2>&1; then
            sudo setenforce 0 2>/dev/null || true
        fi
    fi
}

# -----------------------------------------------------------------------------
# 4. Create Standard Home Folders & Copy Configs (standalone, no symlinks)
# -----------------------------------------------------------------------------
setup_home_dirs() {
    log "Creating home directories"
    mkdir -p \
        "$HOME/code" \
        "$HOME/Desktop" \
        "$HOME/Downloads" \
        "$HOME/Pictures/Screenshots" \
        "$HOME/Videos" \
        "$HOME/wallpapers" \
        "$HOME/.local/share/applications" \
        "$CONFIG_DIR" \
        "$CONFIG_DIR/theme" \
        "$LOCAL_BIN"
}

copy_item() {
    local src="$1"
    local dst="$2"

    mkdir -p "$(dirname "$dst")"

    if [ -L "$dst" ]; then
        rm -f "$dst"
    elif [ -e "$dst" ]; then
        local backup="${dst}.bak.$(date +%Y%m%d%H%M%S)"
        warn "Backing up existing $dst -> $backup"
        mv "$dst" "$backup"
    fi

    cp -R "$src" "$dst"
    echo "  installed $dst"
}

install_dotfiles() {
    setup_home_dirs

    log "Copying Sway, QuickShell, Kitty, Defaults, Neovim, Themes, and CLI helpers"
    copy_item "$REPO_DIR/config/sway"       "$CONFIG_DIR/sway"
    copy_item "$REPO_DIR/config/quickshell" "$CONFIG_DIR/quickshell"
    copy_item "$REPO_DIR/config/kitty"      "$CONFIG_DIR/kitty"
    copy_item "$REPO_DIR/config/defaults"   "$CONFIG_DIR/defaults"
    mkdir -p "$CONFIG_DIR/gtk-3.0" "$CONFIG_DIR/gtk-4.0"
    install -m 0644 "$REPO_DIR/config/gtk-3.0/settings.ini" "$CONFIG_DIR/gtk-3.0/settings.ini"
    install -m 0644 "$REPO_DIR/config/gtk-4.0/settings.ini" "$CONFIG_DIR/gtk-4.0/settings.ini"
    copy_item "$REPO_DIR/config/Thunar"     "$CONFIG_DIR/Thunar"
    copy_item "$REPO_DIR/config/swaylock"   "$CONFIG_DIR/swaylock"
    copy_item "$REPO_DIR/config/imv"        "$CONFIG_DIR/imv"
    copy_item "$REPO_DIR/config/xdg-desktop-portal" "$CONFIG_DIR/xdg-desktop-portal"
    copy_item "$REPO_DIR/config/starship.toml" "$CONFIG_DIR/starship.toml"
    copy_item "$REPO_DIR/config/user-dirs.dirs" "$CONFIG_DIR/user-dirs.dirs"
    copy_item "$REPO_DIR/config/user-dirs.conf" "$CONFIG_DIR/user-dirs.conf"
    copy_item "$REPO_DIR/config/zshrc"      "$HOME/.zshrc"
    copy_item "$REPO_DIR/nvim"              "$CONFIG_DIR/nvim"
    copy_item "$REPO_DIR/themes"            "$CONFIG_DIR/theme/themes"

    # Install & enable QuickShell systemd user service (auto-restarts on crash/sleep/wake)
    mkdir -p "$CONFIG_DIR/systemd/user/sway-session.target.wants"
    install -m 0644 "$REPO_DIR/config/systemd/user/quickshell.service" "$CONFIG_DIR/systemd/user/quickshell.service"
    echo "  installed $CONFIG_DIR/systemd/user/quickshell.service"
    if command -v systemctl >/dev/null 2>&1; then
        systemctl --user daemon-reload >/dev/null 2>&1 || true
        systemctl --user enable quickshell.service >/dev/null 2>&1 || \
            ln -sf ../quickshell.service "$CONFIG_DIR/systemd/user/sway-session.target.wants/quickshell.service"
    else
        ln -sf ../quickshell.service "$CONFIG_DIR/systemd/user/sway-session.target.wants/quickshell.service"
    fi

    for helper in theme-set defaults-set launch-terminal launch-editor launch-browser launch-files launch-agent save-displays wallpaper-set screenshot kill-focused system-update; do
        rm -f "$LOCAL_BIN/$helper"
        install -m 0755 "$REPO_DIR/bin/$helper" "$LOCAL_BIN/$helper"
        echo "  installed $LOCAL_BIN/$helper"
    done

    # Hide unwanted entries (btop, extra Thunar & xfce4-panel helpers) from the app launcher
    for junk in btop.desktop thunar-bulk-rename.desktop thunar-settings.desktop panel-desktop-handler.desktop panel-preferences.desktop; do
        printf '[Desktop Entry]\nType=Application\nName=Hidden\nHidden=true\nNoDisplay=true\n' > "$HOME/.local/share/applications/$junk"
    done

    # Set zsh as default login shell
    if command -v zsh >/dev/null 2>&1; then
        local zsh_path
        zsh_path="$(command -v zsh)"
        if [ "${SHELL:-}" != "$zsh_path" ]; then
            log "Setting default shell to $zsh_path"
            sudo usermod -s "$zsh_path" "$USER" || chsh -s "$zsh_path" || true
        fi
    fi

    # Ensure ~/.local/bin is in PATH and defaults env is sourced in ~/.bashrc (fallback shell)
    if [ -f "$HOME/.bashrc" ]; then
        if ! grep -q '\.local/bin' "$HOME/.bashrc"; then
            printf '\nexport PATH="$HOME/.local/bin:$PATH"\n' >> "$HOME/.bashrc"
        fi
        if ! grep -q 'defaults/env\.sh' "$HOME/.bashrc"; then
            printf '[ -f "$HOME/.config/defaults/env.sh" ] && source "$HOME/.config/defaults/env.sh"\n' >> "$HOME/.bashrc"
        fi
    fi

    if command -v gsettings >/dev/null 2>&1; then
        gsettings set org.gnome.desktop.interface color-scheme 'prefer-dark' 2>/dev/null || true
        gsettings set org.gnome.desktop.interface gtk-theme 'adw-gtk3-dark' 2>/dev/null || true
        gsettings set org.gnome.desktop.interface icon-theme 'ThemedFolders' 2>/dev/null || true
        gsettings set org.gnome.desktop.interface font-name 'Noto Sans 10' 2>/dev/null || true
        gsettings set org.gnome.desktop.interface monospace-font-name 'JetBrainsMono Nerd Font 10' 2>/dev/null || true
    fi

    # Install default Thunar layout & toolbar preferences (detailed view, minimal toolbar, hidden statusbar)
    mkdir -p "$CONFIG_DIR/xfce4/xfconf/xfce-perchannel-xml"
    sed "s|__HOME__|$HOME|g" "$REPO_DIR/config/Thunar/thunar.xml" \
        > "$CONFIG_DIR/xfce4/xfconf/xfce-perchannel-xml/thunar.xml"
    echo "  installed $CONFIG_DIR/xfce4/xfconf/xfce-perchannel-xml/thunar.xml"

    # Apply XDG file-type family defaults (video, images, pdf, files, browser)
    "$LOCAL_BIN/defaults-set" --apply || true

    log "Applying default theme: $DEFAULT_THEME"
    "$LOCAL_BIN/theme-set" "$DEFAULT_THEME"
}

# -----------------------------------------------------------------------------
# Main
# -----------------------------------------------------------------------------
if [ "$DOTFILES_ONLY" = false ]; then
    install_packages
    install_nerd_font
    install_starship
    install_protonvpn
    install_flatpaks
    configure_services
fi

install_dotfiles

log "Installation complete!"
cat <<EOF

Next steps:
  1. Reboot into your new Sway + QuickShell session:
       sudo reboot
     (Or if you passed --no-greetd, log in on TTY and run: sway)
  2. Default theme is GruvPink (charcoal grey, pink, cream yellow).
     Switch themes anytime with:
       Super + Ctrl + T   (QuickShell Theme Menu)
       theme-set gruvbox  (or tokyo-night, catppuccin-mocha, nord, rose-pine, kanagawa)
  3. Press Super + K inside Sway for the full keybindings cheatsheet.
EOF
