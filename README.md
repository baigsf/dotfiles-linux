# Fedora Sway + QuickShell Dotfiles (Omarchy-inspired)

Minimal, keyboard-first **Sway (Wayland)** + **QuickShell** dotfiles built to install cleanly on a fresh **Fedora Server** machine.

- **100% Sway (Wayland)** — no X11, no i3.
- **All-QuickShell UI** — Login Greeter (`greetd` + `Quickshell.Services.Greetd`), Top Bar, App Launcher, Omarchy-style Main Menu, Theme Switcher, Wi-Fi Menu (`nmcli`), Bluetooth Menu (`Quickshell.Bluetooth`), Notification Daemon & Center (`NotificationServer`), Power Menu, and Keybindings Cheatsheet.
- **Omarchy-style live theming** — boots into a clean **Monochrome** (black & white) theme by default, with instant hot-switching to **Tokyo Night**, **Gruvbox**, **Catppuccin Mocha**, **Nord**, **Rosé Pine**, and **Kanagawa**.
- **Omarchy basic window management keybindings**.

---

## Install on Fedora Server

```bash
git clone https://github.com/baigsf/dotfiles-linux.git ~/dotfiles-linux
cd ~/dotfiles-linux
chmod +x install.sh
./install.sh
sudo reboot
```

### Installer options

- `./install.sh --dotfiles-only` — only symlink configs & apply theme (skips `dnf` and `systemd`).
- `./install.sh --no-greetd` — skip `greetd` + QuickShell greeter (start `sway` manually from TTY).
- `./install.sh --theme=gruvbox` — choose a different initial theme (default is `monochrome`).

---

## Keybindings (Omarchy-inspired)

### QuickShell Menus
| Shortcut | Action |
|---|---|
| `Super + Space` | App Launcher (QuickShell) |
| `Super + Alt + Space` | Omarchy Main Menu (QuickShell) |
| `Super + Ctrl + T` | Theme Switcher (QuickShell) |
| `Super + Ctrl + D` | Default Apps Menu (QuickShell) |
| `Super + Escape` | System / Power Menu (QuickShell) |
| `Super + I` | Wi-Fi Menu (QuickShell) |
| `Super + B` | Bluetooth Menu (QuickShell) |
| `Super + N` | Notification Center & DND (QuickShell) |
| `Super + K` | Keybindings Cheatsheet (QuickShell) |

### Basic Window Management (Sway)
| Shortcut | Action |
|---|---|
| `Super + Return` | Open Default Terminal (default: `ghostty`) |
| `Super + Shift + E` | Open Default Text Editor (default: `nvim`) |
| `Super + Shift + B` | Open Default Browser (default: `helium`) |
| `Super + Shift + F` | Open Default File Manager (default: `nautilus`) |
| `Super + W` / `Super + Q` | Close focused window |
| `Super + F` | Toggle fullscreen |
| `Super + T` | Toggle floating |
| `Super + Arrow Keys` | Move focus |
| `Super + Shift + Arrow Keys` | Move / swap window |
| `Super + 1..9, 0` | Switch workspace 1–10 |
| `Super + Shift + 1..9, 0` | Move window to workspace 1–10 |
| `Super + -` / `Super + =` | Resize window width (`+Shift` for height) |
| `Super + V` | Toggle split orientation |
| `Super + S` | Cycle split / tabbed / stacking layout |
| `Super + Shift + R` | Reload Sway config |
| `Print` / `Shift + Print` | Selection screenshot to clipboard / Full screenshot to `~/Pictures/Screenshots` |

---

## Default Applications (Omarchy-style)

Change your default terminal, editor, browser, or file manager anytime via `Super + Ctrl + D` (or from the Omarchy Menu), by editing `~/.config/defaults/defaults.conf`, or via CLI:

```bash
defaults-set terminal ghostty
defaults-set editor nvim        # TUI editors auto-open in $TERMINAL; GUI editors (code, zed) launch directly
defaults-set browser helium
defaults-set file_manager nautilus
```

Shell sessions also source `~/.config/defaults/env.sh`, exporting `$TERMINAL`, `$EDITOR`, `$VISUAL`, `$BROWSER`, and `$FILE_MANAGER`.

---

## Themes

Boots into **Monochrome** by default. Switch live via `Super + Ctrl + T`, the bar pill, or CLI:

```bash
theme-set monochrome
theme-set gruvbox
theme-set tokyo-night
theme-set catppuccin-mocha
theme-set nord
theme-set rose-pine
theme-set kanagawa
```

### Adding a custom theme
Create a new folder in `themes/<your-theme>/` with `colors.json`, `sway.conf`, and `ghostty.conf` (and optionally `wallpaper.png` or `wallpaper.jpg`). Run `theme-set <your-theme>` to apply it immediately.
