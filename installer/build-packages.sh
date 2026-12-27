#!/usr/bin/env bash
set -Eeuo pipefail

ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
LOG="the build output"
source "$ROOT/install.sh"

if [[ "${1:-}" == id ]]; then
    prebuilt_id
    exit 0
fi

OUT="${1:?usage: build-packages.sh OUTPUT_DIR | id}"
mkdir -p "$OUT" "$BUILD_DIR"
OUT="$(cd "$OUT" && pwd)"
export XDG_RUNTIME_DIR="${XDG_RUNTIME_DIR:-$(mktemp -d)}"
WORK="$(mktemp -d)"
ARCH="$(dpkg --print-architecture)"

HYPR_SCRIPTS=(
    00-dependencies 01-hypr-pkgs hyprutils hyprlang hyprcursor hyprwayland-scanner
    hyprgraphics aquamarine hyprland-qt-support hyprtoolkit hyprland-guiutils
    hyprland-protocols wayland-protocols-src xkbcommon hyprwire hyprland
    hyprpolkitagent hyprlock hypridle hyprpicker xdph
)

snapshot() {
    sudo find /usr \( -type f -o -type l \) | LC_ALL=C sort > "$1"
}

new_files() {
    cat /var/lib/dpkg/info/*.list | sed -E 's#^/(bin|sbin|lib|lib64)/#/usr/\1/#' | LC_ALL=C sort -u > "$WORK/owned"
    LC_ALL=C comm -13 "$1" "$2" | LC_ALL=C comm -23 - "$WORK/owned" \
        | grep -Ev '/__pycache__/|\.pyc$|^/usr/src/|^/usr/share/(mime|fonts|icons|info)/|/(mimeinfo\.cache|gschemas\.compiled|icon-theme\.cache)$'
}

runtime_deps() {
    local file lib pkg
    while IFS= read -r file; do
        [[ -f "$file" && ! -L "$file" ]] || continue
        [[ "$(head -c4 "$file" | tail -c3)" == ELF ]] || continue
        { ldd "$file" 2>/dev/null || true; } | awk '$2 == "=>" && $3 ~ /^\// {print $3}'
    done < "$1" | sort -u | while IFS= read -r lib; do
        lib="$(readlink -f "$lib")"
        pkg="$(dpkg -S "$lib" 2>/dev/null || dpkg -S "${lib#/usr}" 2>/dev/null || true)"
        if [[ -n "$pkg" ]]; then
            printf '%s\n' "${pkg%%:*}"
        fi
    done | sort -u
}

pack() {
    local part="$1" list="$WORK/$1.list" file="snowflake-$1-$ARCH.tar.xz"
    new_files "$2" "$3" > "$list"
    sudo ldconfig
    runtime_deps "$list" > "$WORK/$part.deps"
    if [[ "$part" == tools && ! -x /usr/local/bin/wofi ]]; then
        echo wofi >> "$WORK/$part.deps"
    fi
    sudo install -Dm644 "$WORK/$part.deps" "$PREBUILT_SHARE/$part.deps"
    echo "$PREBUILT_SHARE/$part.deps" >> "$list"
    if [[ "$part" == tools ]]; then
        sudo touch "$PREBUILT_SHARE/waybar-patched"
        echo "$PREBUILT_SHARE/waybar-patched" >> "$list"
    fi
    sed 's#^/##' "$list" | sudo tar -C / --owner=0 --group=0 --no-recursion --verbatim-files-from -T - -cJf "$OUT/$file"
    sudo chown "$(id -u):$(id -g)" "$OUT/$file"
    (cd "$OUT" && sha256sum "$file" > "$file.sha256")
    ok "$file"
}

build_hyprland() {
    local dir="$BUILD_DIR/Debian-Hyprland" script cmd
    fetch_git "$DH_REPO" "$dir" "$DH_REV"
    (
        cd "$dir"
        set -a
        source ./hypr-tags.env
        set +a
        for script in "${HYPR_SCRIPTS[@]}"; do
            step "$script"
            HYPR_BUILD_TRIXIE=1 HYPR_INSTALL_MODE=source DEBIAN_SUITE=trixie \
                bash "install-scripts/$script.sh" --build-trixie < /dev/null
            sudo ldconfig
        done
    )
    hash -r
    for cmd in Hyprland hyprctl hypridle hyprpicker; do
        command -v "$cmd" >/dev/null || die "$cmd was not built"
    done
}

sudo apt-get update
apt_install "${RUNTIME_PKGS[@]}" "${BUILD_PKGS[@]}"

snapshot "$WORK/before"
build_hyprland
snapshot "$WORK/hyprland"
pack hyprland "$WORK/before" "$WORK/hyprland"

snapshot "$WORK/tools-before"
install_quickshell
install_waybar
install_wofi
install_hyprshot
install_matugen
snapshot "$WORK/tools"
pack tools "$WORK/tools-before" "$WORK/tools"
