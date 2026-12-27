# Fedora Sway + QuickShell Dotfiles

![Desktop Preview](assets/desktop-preview-v2.png)

I got tired of dealing with Arch and bleeding-edge breakage, so this is my clean, minimal **Sway (Wayland) + QuickShell** setup built on top of **Fedora Server** for a fast, rock-solid, stable daily driver.

### Highlights
- **Only 3 Major Dependencies**: built strictly on **Sway**, **QuickShell**, and **Wayland** — no desktop environment bloat or extra bar/launcher/notification daemons.
- **Pure Sway (Wayland)**: vanilla Sway from official Fedora repos, 5px gaps, borderless windows, all-black `swaylock`, and `wdisplays` for monitor layout (`save-displays` persists exact positions & refresh rates across reloads and reboots).
- **All-QuickShell UI**: Login greeter (`greetd` + `Quickshell.Services.Greetd`), centered 12-hour clock with clickable calendar, icon-only status bar, App Launcher, Main Menu, Live Theme Switcher, Wallpaper Picker, Defaults Menu, Wi-Fi Menu (`nmcli`), Bluetooth Menu (`Quickshell.Bluetooth`), Audio Menu (output/input volume + device switching), Notification Center + DND, Power Menu, and Keybindings Cheatsheet.
- **Live Theme Switching**: boots into **GruvPink** (charcoal grey, pink, cream yellow) by default, with instant hot-switching to **Monochrome**, **Tokyo Night**, **Gruvbox**, **Catppuccin Mocha**, **Nord**, **Rosé Pine**, and **Kanagawa** across QuickShell, Sway, Alacritty, and the login greeter.
- **System-wide Dark Mode**: GTK3/GTK4/libadwaita, Thunar, and browser file chooser portals forced to `Adwaita-dark` / `prefer-dark`.
- **Zero Community / COPR Packages**: uses only official Fedora DNF repos, RPM Fusion, first-party vendor repos (Brave, Proton VPN, Tailscale), and Flathub — zero COPR or community-maintained packages.
- **Standalone Install**: copies configs directly into `~/.config` and `~/.local/bin` (no repo symlinks required) and creates standard home directories.

---

## Install on Fresh Fedora Server

```bash
git clone https://github.com/baigsf/dotfiles-linux.git ~/dotfiles-linux
cd ~/dotfiles-linux
./install.sh
sudo reboot
```

### Installer options
- `./install.sh --dotfiles-only`: copy configs and apply default theme without running `dnf` or `systemd`.
- `./install.sh --no-greetd`: skip `greetd` + QuickShell login greeter (start `sway` manually from TTY).
- `./install.sh --theme=gruvbox`: choose a different initial theme (default: `gruvpink`).

### Updating later
```bash
cd ~/dotfiles-linux && ./update.sh
```

---

## Included Software
- **WM & Shell**: `sway`, `swaybg`, `swaylock`, `swayidle`, `quickshell`, `greetd`, `wdisplays`
- **Terminal & Shell**: `alacritty` (default terminal, `JetBrainsMono Nerd Font Mono`), `zsh` (default shell), `starship`, `zoxide` (aliased to `cd`), `fzf`, `neovim`
- **Apps**: `zen-browser` (default browser via Flathub), `brave-origin` (backup browser via official Brave DNF repo), `Thunar` (file manager), `celluloid` + `ffmpeg`, `imv` (image viewer), `discord` (DNF / RPM Fusion), `proton-vpn-gnome-desktop` (official Proton DNF repo), plus `Spotify`, `Gear Lever`, and `LocalSend` (Flathub, with `firewalld` port `53317` TCP/UDP opened automatically)
- **Utilities**: `grim`, `slurp`, `wl-clipboard`, `libnotify`, `brightnessctl`, `playerctl`, `pavucontrol`, PipeWire, NetworkManager, BlueZ

---

## Keybindings

### QuickShell Menus
| Shortcut | Action |
|---|---|
| `Super + Space` | App Launcher |
| `Super + Alt + Space` | Main Menu |
| `Super + Ctrl + T` | Theme Switcher |
| `Super + Ctrl + W` | Wallpaper Picker (`~/Downloads` & `~/Pictures`) |
| `Super + Ctrl + D` | Default Apps Menu |
| `Super + Escape` | System / Power Menu |
| `Super + I` | Wi-Fi Menu |
| `Super + B` | Bluetooth Menu |
| `Super + N` | Notification Center & DND |
| `Super + K` | Keybindings Cheatsheet |

### Window Management & Apps (Sway)
| Shortcut | Action |
|---|---|
| `Super + Return` | Default Terminal (`alacritty`) |
| `Super + Shift + E` | Default Editor (`nvim`) |
| `Super + Shift + B` | Default Browser (`zen-browser`) |
| `Super + Shift + F` | Default File Manager (`thunar`) |
| `Super + Shift + A` | Default Coding Agent (`t3-code`) |
| `Super + W` / `Super + Q` | Close focused window |
| `Super + F` | Toggle fullscreen |
| `Super + T` | Toggle floating |
| `Super + Arrow Keys` | Move focus |
| `Super + Shift + Arrow Keys` | Move / swap window |
| `Super + 1..9, 0` | Switch workspace 1–10 |
| `Super + Shift + 1..9, 0` | Move window to workspace 1–10 |
| `Super + -` / `Super + =` | Resize width (`+Shift` for height) |
| `Super + V` | Toggle split orientation (horizontal / vertical) |
| `Super + S` | Cycle split / tabbed / stacking layout |
| `Super + Shift + S` / `Print` | Screenshot region (saves to `~/Pictures/Screenshots` & copies to clipboard) |
| `Super + Ctrl + S` / `Shift + Print` | Fullscreen screenshot (focused monitor) |
| `Super + Shift + R` | Reload Sway config |
| `Super + L` | Lock screen (`swaylock`) |
| `Super + Shift + L` | Logout / Exit Sway |

---

## Themes & Wallpapers

Switch themes anytime via `Super + Ctrl + T` or CLI:

```bash
theme-set monochrome
theme-set gruvpink
theme-set gruvbox
theme-set tokyo-night
theme-set catppuccin-mocha
theme-set nord
theme-set rose-pine
theme-set kanagawa
```

Set a persistent wallpaper via `Super + Ctrl + W` or CLI:

```bash
wallpaper-set ~/Downloads/wallpaper.png
wallpaper-set --clear
```

Change default apps anytime via `Super + Ctrl + D` or CLI:

```bash
defaults-set terminal alacritty
defaults-set editor nvim
defaults-set browser zen-browser
defaults-set file_manager thunar
defaults-set agent t3-code
```
