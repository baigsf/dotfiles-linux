# Export user defaults for interactive shells (sourced from ~/.zshrc)
_DEFAULTS_FILE="${XDG_CONFIG_HOME:-$HOME/.config}/defaults/defaults.conf"
if [ -f "$_DEFAULTS_FILE" ]; then
    # shellcheck disable=SC1090
    source "$_DEFAULTS_FILE"
    export TERMINAL="${TERMINAL:-ghostty}"
    export EDITOR="${EDITOR:-nvim}"
    export VISUAL="${EDITOR:-nvim}"
    export BROWSER="${BROWSER:-helium}"
    export FILE_MANAGER="${FILE_MANAGER:-nautilus}"
    export VIDEO_PLAYER="${VIDEO_PLAYER:-celluloid}"
    export IMAGE_VIEWER="${IMAGE_VIEWER:-imv}"
    export PDF_VIEWER="${PDF_VIEWER:-helium}"
fi
unset _DEFAULTS_FILE

# Enforce dark mode for GTK apps & file choosers
export GTK_THEME="Adwaita:dark"

# Ensure Flatpak desktop entries are discoverable
case ":${XDG_DATA_DIRS:-/usr/local/share:/usr/share}:" in
    *":/var/lib/flatpak/exports/share:"*) ;;
    *) export XDG_DATA_DIRS="$HOME/.local/share/flatpak/exports/share:/var/lib/flatpak/exports/share:${XDG_DATA_DIRS:-/usr/local/share:/usr/share}" ;;
esac
