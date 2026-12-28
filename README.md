# Fedora Sway + QuickShell Dotfiles

![Desktop Preview](assets/desktop-preview-v2.png)

Minimal **Sway (Wayland) + QuickShell** dotfiles on top of **Fedora Server** — only 2 major dependencies (Sway and QuickShell). Built for a fast, stable daily driver with live theme switching and zero community packages.

## Install & Update

```bash
# Fresh Fedora Server
git clone https://github.com/baigsf/dotfiles-linux.git ~/dotfiles-linux
cd ~/dotfiles-linux && ./install.sh && sudo reboot

# Update existing install
cd ~/dotfiles-linux && ./update.sh
```

Installer flags: `--dotfiles-only` · `--no-greetd` · `--theme=<name>` (default: `gruvpink`)

## Keybindings

### QuickShell
| Shortcut | Action |
|---|---|
| `Super + Space` | App Launcher |
| `Super + Alt + Space` | Main Menu |
| `Super + Ctrl + T` | Theme Switcher |
| `Super + Ctrl + W` | Wallpaper Picker |
| `Super + Ctrl + D` | Default Apps Menu |
| `Super + Escape` | Power Menu |
| `Super + I` / `B` / `N` / `K` | Wi-Fi / Bluetooth / Notifications / Keybindings |

### Sway
| Shortcut | Action |
|---|---|
| `Super + Return` | Terminal (`alacritty`) |
| `Super + Shift + E / B / F / A` | Editor / Browser / Files / Coding Agent |
| `Super + W` / `Super + Q` | Close window |
| `Super + F` / `Super + T` | Fullscreen / Floating |
| `Super + Arrows` (+ `Shift`) | Focus / Move window |
| `Super + 1..9, 0` (+ `Shift`) | Switch / Move to workspace |
| `Super + -` / `=` (+ `Shift`) | Resize width / height |
| `Super + V` / `Super + S` | Split direction / Cycle layout |
| `Super + Shift + S` / `Print` | Region screenshot |
| `Super + Ctrl + S` / `Shift + Print` | Fullscreen screenshot |
| `Super + Shift + R` | Reload Sway |
| `Super + L` / `Super + Shift + L` | Lock / Logout |

## CLI Helpers

```bash
theme-set <gruvpink|monochrome|gruvbox|tokyo-night|catppuccin-mocha|nord|rose-pine|kanagawa>
wallpaper-set <path|--clear>
defaults-set <terminal|editor|browser|file_manager|agent> <app>
```
