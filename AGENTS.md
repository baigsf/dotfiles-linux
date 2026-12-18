# AGENTS.md

## `update.sh` & `install.sh` Rules (Important)
- **Never apply changes directly to the live machine** (do not copy into `~/.config/` or `~/.local/bin/`, install packages, modify system settings, or run `update.sh` / restart services on the host), even when the agent is running on the machine itself. Only make the changes inside this repository (`config/`, `bin/`, `update.sh`, `install.sh`, etc.) so the user applies them via `update.sh` and everything stays in sync.
- Whenever the user asks to add a fix, package, or configuration change, **always apply it to `install.sh` as well** (not just `update.sh`), so fresh Fedora Server installs stay 100% in sync.
- Whenever the user asks to add a fix, package, or one-off command to `update.sh`, **wipe any previous one-off fixes/migrations** from `update.sh` first.
- Keep `update.sh` lean: only the core steps (`git pull`, copy configs & `bin/*`, save displays + reload Sway, reload Ghostty, restart QuickShell from `$HOME`) plus the **single new fix** being requested right now. Never accumulate historical one-off commands in `update.sh`.

## Repo Conventions
- **OS & Compositor**: Minimal Fedora Server running **vanilla Sway (Wayland)** + **QuickShell** (no X11, no i3).
- **Packages**: Prefer official Fedora `dnf` repositories and Flathub (`flatpak`). Avoid community-submitted COPRs unless explicitly approved.
- **Standalone install**: `install.sh` copies configs directly into `~/.config/` and `~/.local/bin/` (no symlinks back to the git repo) and creates standard home directories.
- **Defaults**:
  - Shell: `zsh` (`~/.zshrc`) with Starship + Zoxide (`--cmd cd`)
  - Theme: `gruvpink` by default (`theme-set` syncs QuickShell, Sway, Ghostty, GTK/Thunar, and the QuickShell `greetd` greeter)
  - Apps: `ghostty`, `nvim`, `helium`, `thunar`, `imv`, `celluloid`, `wdisplays`
  - Firewall: keep Fedora's default `firewalld`
