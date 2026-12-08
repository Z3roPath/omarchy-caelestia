#!/usr/bin/env bash
set -euo pipefail

repo=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)
runtime="$HOME/.local/opt/caelestia-vm"
state="${XDG_STATE_HOME:-$HOME/.local/state}/omarchy-caelestia-kit"
include='dofile(os.getenv("HOME") .. "/.config/hypr/caelestia-switch.lua")'
bash_include='source "$HOME/.config/fastfetch/fastfetch.bash"'
desktop=true
reuse=false
packages=true

while (( $# )); do
    case $1 in
        --shell-only) desktop=false ;;
        --reuse-runtime) reuse=true ;;
        --skip-packages) packages=false ;;
        -h|--help)
            cat <<'HELP'
Usage: ./install.sh [--shell-only] [--reuse-runtime] [--skip-packages]
  --shell-only     Install Caelestia, Nexus and shared shortcuts only.
  --reuse-runtime  Reuse this kit's already installed Caelestia runtime.
  --skip-packages  Skip installing build dependencies (must already exist).
HELP
            exit 0 ;;
        *) printf 'Unknown option: %s\n' "$1" >&2; exit 2 ;;
    esac
    shift
done

(( EUID != 0 )) || { echo "Run ./install.sh from your own account." >&2; exit 1; }
case $(uname -m) in x86_64|aarch64) ;; *) echo "This kit supports x86_64 and aarch64." >&2; exit 1 ;; esac
command -v omarchy >/dev/null || { echo "Omarchy is required." >&2; exit 1; }
test -f "$HOME/.config/hypr/bindings.lua"
test -f /usr/share/omarchy/shell/plugins/menu/MenuModel.js
test -f /usr/share/omarchy/default/omarchy/omarchy-menu.jsonc
: "${HYPRLAND_INSTANCE_SIGNATURE:?Run this from a terminal in your Omarchy desktop session}"
: "${XDG_RUNTIME_DIR:?No user runtime directory}"
unit="caelestia-${HYPRLAND_INSTANCE_SIGNATURE:0:20}.service"

dependencies=(
    base-devel cmake ninja meson git curl jq python uv nodejs pkgconf
    qt6-base qt6-declarative qt6-wayland qt6-svg qt6-imageformats qt6-shadertools
    wayland wayland-protocols vulkan-headers spirv-tools cli11 cpptrace
    jemalloc libxcb libpipewire libdrm mesa polkit pam glib2
    fftw iniparser aubio libqalculate lm_sensors libsamplerate
    ddcutil brightnessctl networkmanager power-profiles-daemon fish swappy
)
terminal_dependencies=(kitty starship fastfetch ttf-jetbrains-mono-nerd)
if "$packages"; then
    if "$reuse"; then dependencies=(nodejs); fi
    if "$desktop"; then dependencies+=("${terminal_dependencies[@]}"); fi
    missing=$(pacman -T "${dependencies[@]}" || [[ $? == 127 ]])
    if [[ -n "$missing" ]]; then
        mapfile -t wanted <<< "$missing"
        printf 'Installing required packages: %s\n' "${wanted[*]}"
        sudo pacman -S --needed -- "${wanted[@]}"
    fi
fi

mkdir -p "$state" "$(dirname "$runtime")"
exec 9>"$state/install.lock"
flock -n 9 || { echo "Another kit operation is running." >&2; exit 1; }

if "$reuse"; then
    test -x "$runtime/run-private"
    "$runtime/run-private" --version
    "$runtime/menu-catalog.cjs" list install.ai >/dev/null
else
    stage=$(mktemp -d "$(dirname "$runtime")/.caelestia-build-XXXXXXXX")
    echo "Building isolated runtime. Build log: $stage/build.log"
    if ! bash "$repo/build-runtime.sh" "$stage" 9>&- > >(tee "$stage/build.log") 2>&1; then
        echo "The build failed. The current runtime and desktop config were preserved." >&2
        exit 1
    fi
fi

# The running shell must finish before its private files are replaced.
if systemctl --user is-active --quiet "$unit"; then
    "$runtime/shell-toggle"
fi
for ((attempt=0; attempt<40; attempt++)); do
    if [[ $(OMARCHY_SHELL_IPC_TIMEOUT=.5s omarchy-shell shell desktopReady 2>/dev/null) == true ]]; then break; fi
    sleep .25
done
if [[ $(OMARCHY_SHELL_IPC_TIMEOUT=1s omarchy-shell shell desktopReady 2>/dev/null) != true ]]; then
    echo "The stock Omarchy shell did not become ready. No config was installed." >&2
    exit 1
fi

backup=$(mktemp -d "$state/backup-XXXXXXXX")
touch "$backup/modified"
backup_file() {
    local name=$1
    if [[ -e "$HOME/$name" || -L "$HOME/$name" ]]; then
        mkdir -p "$backup/files/$(dirname "$name")"
        cp -a -- "$HOME/$name" "$backup/files/$name"
    fi
    printf '%s\n' "$name" >> "$backup/modified"
}
write_config() {
    local source=$1 name=$2
    if cmp -s "$source" "$HOME/$name"; then return; fi
    backup_file "$name"
    mkdir -p "$HOME/$(dirname "$name")"
    # Replace atomically, including when the old profile was a symlink.
    install -m644 "$source" "$HOME/$name.caelestia-kit-new"
    mv -fT "$HOME/$name.caelestia-kit-new" "$HOME/$name"
}
if ! "$reuse"; then
    if [[ -e "$runtime" || -L "$runtime" ]]; then
        mv -T "$runtime" "$backup/runtime"
    else
        touch "$backup/new-runtime"
    fi
    if ! mv -T "$stage/runtime" "$runtime"; then
        if [[ -e "$backup/runtime" ]]; then mv -T "$backup/runtime" "$runtime"; fi
        exit 1
    fi
fi
printf '%s\n' "$backup" > "$state/latest-backup"

bindings=".config/hypr/bindings.lua"
# The original VM already has the exact same block inline.
if ! grep -Fqx "$include" "$HOME/$bindings" &&
   ! grep -Fq 'local caelestiaToggle = ' "$HOME/$bindings"; then
    write_config "$repo/desktop/bindings.lua" ".config/hypr/caelestia-switch.lua"
    backup_file "$bindings"
    printf '\n%s\n' "$include" >> "$HOME/$bindings"
elif grep -Fqx "$include" "$HOME/$bindings"; then
    write_config "$repo/desktop/bindings.lua" ".config/hypr/caelestia-switch.lua"
fi

if "$desktop"; then
    write_config "$repo/desktop/kitty.conf" ".config/kitty/kitty.conf"
    write_config "$repo/desktop/starship.toml" ".config/starship.toml"
    for file in config.jsonc fastfetch.bash orbit.txt; do
        write_config "$repo/desktop/$file" ".config/fastfetch/$file"
    done
    if ! grep -Fq '/fastfetch/fastfetch.bash' "$HOME/.bashrc" 2>/dev/null; then
        backup_file ".bashrc"
        printf '\n# ORBIT Fastfetch animation for interactive Bash.\n%s\n' "$bash_include" >> "$HOME/.bashrc"
    fi
    omarchy theme current > "$backup/theme"
    omarchy hyprland corners > "$backup/corners"
    if [[ $(cat "$backup/theme") != "Tokyo Night" ]]; then omarchy theme set "Tokyo Night"; fi
    if [[ $(cat "$backup/corners") != rounded ]]; then omarchy hyprland corners rounded; fi
fi

hyprctl reload
errors=$(hyprctl configerrors)
if [[ -n ${errors//[[:space:]]/} ]]; then
    printf '%s\n' "$errors" >&2
    printf 'Hyprland reported an error. Restore with ./rollback.sh "%s"\n' "$backup" >&2
    exit 1
fi
printf '\nInstalled. Omarchy starts at login.\n'
printf 'Toggle with Super + Alt + Shift + C.\nBackup: %s\n' "$backup"
