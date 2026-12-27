# Export user defaults for interactive shells (sourced from ~/.zshrc)
_DEFAULTS_FILE="${XDG_CONFIG_HOME:-$HOME/.config}/defaults/defaults.conf"
if [ -f "$_DEFAULTS_FILE" ]; then
    # shellcheck disable=SC1090
    source "$_DEFAULTS_FILE"
    export TERMINAL="${TERMINAL:-alacritty}"
    export EDITOR="${EDITOR:-nvim}"
    export VISUAL="${EDITOR:-nvim}"
    export BROWSER="${BROWSER:-zen-browser}"
    export FILE_MANAGER="${FILE_MANAGER:-thunar}"
    export AGENT="${AGENT:-t3-code}"
    export VIDEO_PLAYER="${VIDEO_PLAYER:-celluloid}"
    export IMAGE_VIEWER="${IMAGE_VIEWER:-imv}"
    export PDF_VIEWER="${PDF_VIEWER:-zen-browser}"
fi
unset _DEFAULTS_FILE

# Enforce dark mode for GTK apps & route file choosers through XDG portal (QuickShell FilePicker)
export GTK_THEME="adw-gtk3-dark:dark"
export GTK_USE_PORTAL=1

# Simple eza aliases (uses terminal ANSI palette so it follows your active theme)
if command -v eza >/dev/null 2>&1; then
    alias ls='eza -l --icons=auto --group-directories-first'
    alias ll='eza -la --icons=auto --group-directories-first'
    alias lt='eza --tree --level=2 --icons=auto'
fi

# Ensure Flatpak desktop entries are discoverable
case ":${XDG_DATA_DIRS:-/usr/local/share:/usr/share}:" in
    *":/var/lib/flatpak/exports/share:"*) ;;
    *) export XDG_DATA_DIRS="$HOME/.local/share/flatpak/exports/share:/var/lib/flatpak/exports/share:${XDG_DATA_DIRS:-/usr/local/share:/usr/share}" ;;
esac
