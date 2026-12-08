#!/usr/bin/env bash
set -euo pipefail

runtime="$HOME/.local/opt/caelestia-vm"
state="${XDG_STATE_HOME:-$HOME/.local/state}/omarchy-caelestia-kit"
if (( $# > 1 )); then echo "Usage: ./rollback.sh [backup-directory]" >&2; exit 2; fi
if (( $# == 1 )); then backup=$(realpath -e -- "$1"); else backup=$(cat "$state/latest-backup"); fi
state=$(realpath -e -- "$state")
[[ "$backup" == "$state"/backup-* && -f "$backup/modified" ]] || {
    echo "Choose a backup created by this kit." >&2
    exit 1
}
: "${HYPRLAND_INSTANCE_SIGNATURE:?Run from an Omarchy desktop terminal}"
unit="caelestia-${HYPRLAND_INSTANCE_SIGNATURE:0:20}.service"

exec 9>"$state/install.lock"
flock -n 9 || { echo "Another kit operation is running." >&2; exit 1; }
if systemctl --user is-active --quiet "$unit"; then
    "$runtime/shell-toggle"
fi

saved=$(mktemp -d "$state/before-rollback-XXXXXXXX")
while IFS= read -r name; do
    case "$name" in
        .bashrc|.config/hypr/bindings.lua|.config/hypr/caelestia-switch.lua|.config/kitty/kitty.conf|.config/starship.toml|.config/fastfetch/config.jsonc|.config/fastfetch/fastfetch.bash|.config/fastfetch/orbit.txt) ;;
        *) echo "Unexpected config in backup: $name" >&2; exit 1 ;;
    esac
    mkdir -p "$saved/$(dirname "$name")" "$HOME/$(dirname "$name")"
    if [[ -e "$HOME/$name" || -L "$HOME/$name" ]]; then
        mv -T "$HOME/$name" "$saved/$name"
    fi
    if [[ -e "$backup/files/$name" || -L "$backup/files/$name" ]]; then
        cp -a -- "$backup/files/$name" "$HOME/$name"
    fi
done < "$backup/modified"

if [[ -e "$backup/runtime" || -f "$backup/new-runtime" ]]; then
    if [[ -e "$runtime" || -L "$runtime" ]]; then mv -T "$runtime" "$saved/runtime"; fi
    if [[ -e "$backup/runtime" ]]; then mv -T "$backup/runtime" "$runtime"; fi
fi
if [[ -f "$backup/theme" ]]; then
    theme=$(cat "$backup/theme")
    if [[ $(omarchy theme current) != "$theme" ]]; then omarchy theme set "$theme"; fi
fi
if [[ -f "$backup/corners" ]]; then
    corners=$(cat "$backup/corners")
    if [[ $(omarchy hyprland corners) != "$corners" ]]; then omarchy hyprland corners "$corners"; fi
fi
hyprctl reload
errors=$(hyprctl configerrors)
if [[ -n ${errors//[[:space:]]/} ]]; then printf '%s\n' "$errors" >&2; exit 1; fi
printf 'Restored %s\nDisplaced files are in %s\n' "$backup" "$saved"
