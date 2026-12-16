# Export user defaults for interactive shells (sourced from ~/.bashrc)
_DEFAULTS_FILE="${XDG_CONFIG_HOME:-$HOME/.config}/defaults/defaults.conf"
if [ -f "$_DEFAULTS_FILE" ]; then
    # shellcheck disable=SC1090
    source "$_DEFAULTS_FILE"
    export TERMINAL="${TERMINAL:-ghostty}"
    export EDITOR="${EDITOR:-nvim}"
    export VISUAL="${EDITOR:-nvim}"
    export BROWSER="${BROWSER:-helium}"
    export FILE_MANAGER="${FILE_MANAGER:-nautilus}"
fi
unset _DEFAULTS_FILE
