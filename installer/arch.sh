source "$REPO_DIR/installer/source.sh"

DISTRO_LABEL="Arch Linux"
BANNER_SUBTITLE="Simply beautiful · Hyprland rice for Arch Linux"
PHASE_SOURCES_LABEL="Arch repositories + system update"

ARCH_RUNTIME_PKGS=(
    git curl wget unzip jq socat python file
    kitty nautilus firefox fastfetch
    swaybg cliphist wl-clipboard wtype grim slurp
    cava playerctl brightnessctl easyeffects ffmpeg
    networkmanager upower power-profiles-daemon bluez bluez-utils
    libnotify swaync mate-polkit xdg-user-dirs uwsm
    xdg-desktop-portal xdg-desktop-portal-gtk xdg-utils
    pipewire pipewire-pulse pipewire-alsa wireplumber libpulse
    qt6-base qt6-declarative qt6-wayland qt6-svg
    dconf gsettings-desktop-schemas glib2 fontconfig adwaita-icon-theme gnome-themes-extra
    dbus polkit util-linux xorg-xwayland mesa
    gvfs imagemagick pavucontrol python-requests inxi
)

ARCH_BUILD_PKGS=(
    base-devel cmake meson ninja pkgconf mercurial scdoc cpio rust
    wayland wayland-protocols libdrm libglvnd glslang spirv-tools libinput seatd libxkbcommon
    util-linux-libs libxcursor cairo pango pixman re2 muparser lcms2 libdisplay-info hwdata
    tomlplusplus lua libzip librsvg libjpeg-turbo libwebp libpng pugixml libffi
    libxcb xcb-proto xcb-util xcb-util-errors xcb-util-image xcb-util-keysyms
    xcb-util-renderutil xcb-util-wm pam sdbus-cpp
    qt6-shadertools vulkan-headers vulkan-icd-loader jemalloc libunwind libdwarf zstd
    gtk3 gtkmm3 gtk-layer-shell jsoncpp libsigc++ fmt spdlog chrono-date libevdev upower
    libwireplumber libnl libdbusmenu-gtk3 libmpdclient sndio libepoxy fftw iniparser ncurses
)

apt_install() {
    local pkg available=() missing=()
    for pkg in "$@"; do
        if pacman -Si "$pkg" >/dev/null 2>&1 || pacman -Qq "$pkg" >/dev/null 2>&1; then
            available+=("$pkg")
        else
            missing+=("$pkg")
        fi
    done
    (( ${#missing[@]} )) && warn "Not found in pacman, skipped: ${missing[*]}"
    if (( ${#available[@]} )); then
        sudo pacman -S --needed --noconfirm "${available[@]}" || die "pacman failed, see the log (often two conflicting packages)"
    fi
    return 0
}

arch_require() {
    local pkg missing=()
    for pkg in "$@"; do
        pacman -Si "$pkg" >/dev/null 2>&1 || pacman -Qq "$pkg" >/dev/null 2>&1 || missing+=("$pkg")
    done
    (( ${#missing[@]} )) && die "These packages are not in the Arch repositories (renamed or removed?): ${missing[*]}"
    apt_install "$@"
}

preflight() {
    step "Checking the system"
    command -v pacman >/dev/null || die "pacman not found, is this Arch Linux?"
    source_checks
    if pacman -Qq hyprland >/dev/null 2>&1; then
        warn "The Arch hyprland package is installed. New Hyprland does not read Snowflake's .conf files,"
        warn "so Snowflake uses its own 0.55.3 from /usr/local. You may remove the package: sudo pacman -R hyprland"
    fi
}

ensure_deb_src() {
    (( DOTS_ONLY )) && return 0
    step "Updating Arch"
    sudo pacman -Syu --noconfirm || die "System update failed, fix it (sudo pacman -Syu) and run the installer again"
    ok "System is up to date"
}

install_packages() {
    step "Installing packages"
    apt_install "${ARCH_RUNTIME_PKGS[@]}"
    if (( ! DOTS_ONLY )); then
        arch_require "${ARCH_BUILD_PKGS[@]}"
        pacman -Qq jack2 >/dev/null 2>&1 || apt_install pipewire-jack
        prepare_prefix
    fi
    link_polkit_agent
}

arch_network_units() {
    local other
    for other in systemd-networkd.service iwd.service dhcpcd.service; do
        if systemctl is-enabled "$other" >/dev/null 2>&1 && ! systemctl is-enabled NetworkManager.service >/dev/null 2>&1; then
            warn "Left your network setup alone ($other is enabled). The network widget needs NetworkManager."
            SERVICE_UNITS=(bluetooth.service power-profiles-daemon.service upower.service)
            return 0
        fi
    done
    return 0
}
SERVICE_PREPARE=arch_network_units
