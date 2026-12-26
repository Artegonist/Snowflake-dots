source "$REPO_DIR/installer/source.sh"

DISTRO_LABEL="Void Linux"
BANNER_SUBTITLE="Simply beautiful · Hyprland rice for Void Linux"
PHASE_SOURCES_LABEL="Void repositories + system update"
PHASE_SESSION_LABEL="Login session (snowflake-session)"
HYPR_PATCHES=1
HYPR_SYSTEM_ARGS=(-DNO_SYSTEMD=ON -DNO_UWSM=ON)
VERIFY_CMDS=(Hyprland hyprctl start-hyprland hypridle hyprlock qs waybar wofi matugen hyprshot
    swaybg cliphist kitty fastfetch nmcli loginctl snowflake-session)

VOID_RUNTIME_PKGS=(
    git curl wget unzip jq socat python3 file
    kitty nautilus firefox fastfetch
    swaybg cliphist wl-clipboard wtype grim slurp
    cava playerctl brightnessctl easyeffects ffmpeg
    NetworkManager upower power-profiles-daemon bluez
    libnotify SwayNotificationCenter mate-polkit xdg-user-dirs
    xdg-desktop-portal xdg-desktop-portal-gtk xdg-utils
    pipewire wireplumber libspa-bluetooth alsa-pipewire pulseaudio-utils
    qt6-base qt6-declarative qt6-wayland qt6-svg
    dconf gsettings-desktop-schemas glib fontconfig adwaita-icon-theme gnome-themes-extra
    dbus elogind polkit xorg-server-xwayland mesa-dri util-linux kbd
    gvfs ImageMagick pavucontrol python3-requests inxi
)

VOID_BUILD_PKGS=(
    base-devel cargo cmake meson ninja pkg-config patch xxd cpio mercurial scdoc gobject-introspection
    wayland-devel wayland-protocols libdrm-devel MesaLib-devel libgbm-devel libglvnd-devel
    glslang glslang-devel SPIRV-Tools-devel libinput-devel libseat-devel libxkbcommon-devel
    libuuid-devel glib-devel libglib-devel libXcursor-devel cairo-devel pango-devel pixman-devel
    re2-devel muparser-devel lcms2-devel libdisplay-info-devel hwids tomlplusplus-devel lua55-devel
    libzip-devel librsvg-devel libjpeg-turbo-devel libwebp-devel libpng-devel file-devel
    pugixml-devel libffi-devel libxcb-devel xcb-util-errors-devel xcb-util-wm-devel
    xcb-util-renderutil-devel xcb-util-devel pam-devel elogind-devel sdbus-c++-devel
    pipewire-devel eudev-libudev-devel
    qt6-base-devel qt6-base-private-devel qt6-declarative-devel qt6-declarative-private-devel
    qt6-wayland-devel qt6-wayland-tools qt6-shadertools qt6-shadertools-devel qt6-svg-devel
    SPIRV-Tools Vulkan-Headers vulkan-loader-devel polkit-devel jemalloc-devel
    libunwind-devel libdwarf-devel libzstd-devel
    libevdev-devel gtkmm-devel spdlog gtk-layer-shell-devel jsoncpp-devel libsigc++-devel
    fmt-devel chrono-date-devel playerctl-devel upower-devel wireplumber-devel libnl3-devel
    pulseaudio-devel libdbusmenu-gtk3-devel libmpdclient-devel sndio-devel jack-devel
    gtk+3-devel libepoxy-devel fftw-devel iniparser-devel ncurses-devel
)

meson() {
    case " $* " in
        *" -Dcava=enabled "*) command meson "$@" -Dsystemd=disabled -Dlibudev=enabled ;;
        *) command meson "$@" ;;
    esac
}

void_has_pkg() {
    xbps-query -R "$1" >/dev/null 2>&1 || xbps-query "$1" >/dev/null 2>&1
}

void_install() {
    local pkg available=() missing=()
    for pkg in "$@"; do
        if void_has_pkg "$pkg"; then available+=("$pkg"); else missing+=("$pkg"); fi
    done
    (( ${#missing[@]} )) && warn "Not found in xbps, skipped: ${missing[*]}"
    (( ${#available[@]} )) && sudo xbps-install -y "${available[@]}"
    return 0
}

void_install_required() {
    local pkg missing=()
    for pkg in "$@"; do
        void_has_pkg "$pkg" || missing+=("$pkg")
    done
    if (( ${#missing[@]} )); then
        die "These packages are not in the Void repositories (renamed or removed?): ${missing[*]}. Please report it with the log."
    fi
    sudo xbps-install -y "$@"
}

apt_install() { void_install "$@"; }

preflight() {
    step "Checking the system"
    (( EUID != 0 )) || die "Run as your normal user, not root. sudo is used when needed."
    command -v sudo >/dev/null || die "sudo is required. As root: xbps-install -S sudo, then add your user to the wheel group with visudo."
    command -v xbps-install >/dev/null || die "xbps-install not found, is this Void Linux?"
    [[ -d "$REPO_DIR/.config" && -d "$REPO_DIR/patches" ]] || die "Run install.sh from the Snowflake-dots folder"
    [[ -d "$VOID_PATCH_DIR" ]] || die "patches/void is missing, update the Snowflake-dots folder (git pull)"
    [[ -f "$REPO_DIR/.config/matugen/themes/$THEME.json" ]] || die "Theme not found: $THEME"

    if ldd --version 2>&1 | grep -qi musl; then
        die "This Void is musl-based. Only glibc is supported by the Snowflake installer for now."
    fi
    case "$(uname -m)" in
        x86_64) ;;
        aarch64) warn "aarch64 is untested" ;;
        *) die "Unsupported architecture: $(uname -m)" ;;
    esac

    curl -fsSI --max-time 15 https://github.com >/dev/null 2>&1 || die "Cannot reach github.com, check the internet connection"

    local free_gb
    free_gb="$(df -Pk "$BUILD_DIR" | awk 'NR==2 {printf "%d", $4/1048576}')"
    (( free_gb >= 10 )) || warn "Only ${free_gb} GB free in $BUILD_DIR, about 10 GB are needed"

    local total_gb
    total_gb="$(awk '/^MemTotal:/ {printf "%d", $2/1048576}' /proc/meminfo)"
    (( total_gb >= 4 )) || warn "Only ${total_gb} GB of RAM: the Hyprland build may be killed, add swap or set SNOWFLAKE_JOBS=1"

    ok "$DISTRO_LABEL ($(uname -m), glibc), user $(id -un), $VOID_JOBS build job(s)"
}

preflight() {
    step "Checking the system"
    command -v xbps-install >/dev/null || die "xbps-install not found, is this Void Linux?"
    [[ -d "$REPO_DIR/patches/void" ]] || die "patches/void is missing, update the Snowflake-dots folder (git pull)"
    if ldd --version 2>&1 | grep -qi musl; then
        die "This Void is musl-based. Only glibc is supported by the Snowflake installer for now."
    fi
    source_checks
}

ensure_deb_src() {
    (( DOTS_ONLY )) && return 0
    step "Updating Void"
    sudo xbps-install -Sy || die "Could not sync the Void repositories"
    sudo xbps-install -yu xbps || true
    sudo xbps-install -yu || die "System update failed, fix it (xbps-install -Syu) and run the installer again"
    ok "System is up to date"
}

install_packages() {
    step "Installing packages"
    void_install "${VOID_RUNTIME_PKGS[@]}"
    (( DOTS_ONLY )) || void_install_required "${VOID_BUILD_PKGS[@]}"
    prepare_prefix
    link_polkit_agent
}

void_write_root() { # mode path  (content on stdin)
    sudo install -d "$(dirname "$2")"
    sudo tee "$2" >/dev/null
    sudo chmod "$1" "$2"
}

ensure_uwsm_session() {
    step "Hyprland session without systemd"

    void_write_root 755 /usr/local/bin/snowflake-session <<'EOF'
#!/bin/sh
export XDG_CURRENT_DESKTOP=Hyprland
export XDG_SESSION_TYPE=wayland
export XDG_SESSION_DESKTOP=Hyprland

if [ -n "$DISPLAY" ] || [ -n "$WAYLAND_DISPLAY" ]; then
    cat >&2 <<'MSG'
snowflake-session must be started from a text console, not from a terminal inside another desktop.
  1. Switch to a console:  Ctrl+Alt+F3  (on laptops often Ctrl+Alt+Fn+F3)  or run:  sudo chvt 3
  2. Log in there with your user name and password.
  3. Run:  snowflake-session
(Back to your old desktop later:  sudo chvt 7  or  Ctrl+Alt+F7)
MSG
    exit 1
fi

command -v systemctl >/dev/null 2>&1 || PATH="$PATH:/usr/local/libexec/snowflake/compat"
export PATH

if [ -z "$XDG_RUNTIME_DIR" ]; then
    echo "snowflake-session: XDG_RUNTIME_DIR is not set." >&2
    echo "Log in on a text console so elogind can create your session (the elogind and dbus services must run)." >&2
    exit 1
fi

if [ -z "$DBUS_SESSION_BUS_ADDRESS" ]; then
    exec dbus-run-session -- "$0" "$@"
fi

uid="$(id -u)"
pgrep -u "$uid" -x pipewire >/dev/null 2>&1 || { pipewire & sleep 1; }
pgrep -u "$uid" -x wireplumber >/dev/null 2>&1 || wireplumber &
pgrep -u "$uid" -x pipewire-pulse >/dev/null 2>&1 || pipewire-pulse &

(
    n=0
    while [ "$n" -lt 100 ]; do
        for s in "$XDG_RUNTIME_DIR"/wayland-[0-9]*; do
            case "$s" in *.lock) continue ;; esac
            if [ -S "$s" ]; then
                WAYLAND_DISPLAY="$(basename "$s")"
                export WAYLAND_DISPLAY
                exec swaync
            fi
        done
        n=$((n + 1))
        sleep 0.3
    done
) &

if command -v start-hyprland >/dev/null 2>&1; then
    start-hyprland
else
    Hyprland
fi
rc=$?
kill $(jobs -p) 2>/dev/null
exit $rc
EOF

    sudo rm -f /usr/local/libexec/snowflake/bin/systemctl
    void_write_root 755 /usr/local/libexec/snowflake/compat/systemctl <<'EOF'
#!/bin/sh
for a in "$@"; do
    if [ "$a" = "--user" ]; then
        echo "systemctl: there is no systemd user session on this system" >&2
        exit 1
    fi
done
case "${1:-}" in
    poweroff | halt) exec loginctl poweroff ;;
    reboot) exec loginctl reboot ;;
    suspend) exec loginctl suspend ;;
    hibernate) exec loginctl hibernate ;;
    *) echo "systemctl: '$*' is not supported, this system has no systemd" >&2; exit 1 ;;
esac
EOF

    sudo rm -f /usr/local/libexec/snowflake/bin/qs

    void_write_root 644 /usr/share/wayland-sessions/snowflake-hyprland.desktop <<'EOF'
[Desktop Entry]
Name=Hyprland (Snowflake)
Comment=Hyprland started through snowflake-session
Exec=/usr/local/bin/snowflake-session
TryExec=/usr/local/bin/snowflake-session
DesktopNames=Hyprland
Type=Application
EOF
    ok "snowflake-session installed to /usr/local/bin"
    link_polkit_agent
}

void_enable_sv() {
    local sv="$1"
    if [[ ! -d "/etc/sv/$sv" ]]; then
        warn "No runit service /etc/sv/$sv, skipped"
    elif [[ -e "$VOID_SVDIR/$sv" ]]; then
        info "$sv is already enabled"
    elif sudo ln -s "/etc/sv/$sv" "$VOID_SVDIR/$sv"; then
        ok "Enabled $sv"
    else
        warn "Could not enable $sv"
    fi
    return 0
}

enable_services() {
    step "Services (runit)"
    VOID_SVDIR=/var/service
    [[ -d "$VOID_SVDIR" ]] || VOID_SVDIR=/etc/runit/runsvdir/default
    check_libraries
    if [[ ! -d "$VOID_SVDIR" ]]; then
        warn "runit service directory not found. Enable dbus, elogind, polkitd, bluetoothd, NetworkManager yourself."
        return 0
    fi

    local sv other busy=""
    for sv in dbus elogind polkitd bluetoothd power-profiles-daemon; do void_enable_sv "$sv"; done

    if [[ -e "$VOID_SVDIR/NetworkManager" ]]; then
        info "NetworkManager is already enabled"
    else
        for other in dhcpcd wpa_supplicant iwd connmand dhclient; do
            [[ -e "$VOID_SVDIR/$other" ]] && busy+="$other "
        done
        if [[ -n "$busy" ]]; then
            warn "Left your network setup alone ($busy is enabled). Snowflake's network widget needs NetworkManager:"
            warn "   sudo rm ${busy// / $VOID_SVDIR/} ; sudo ln -s /etc/sv/NetworkManager $VOID_SVDIR/   (do it from a local console)"
        else
            void_enable_sv NetworkManager
        fi
    fi

    local g me
    me="$(id -un)"
    for g in video bluetooth; do
        getent group "$g" >/dev/null || continue
        id -nG "$me" | tr ' ' '\n' | grep -qx "$g" && continue
        sudo usermod -aG "$g" "$me" && info "Added $me to the $g group (log out and in again to apply)"
    done
    ok "Services configured"
}

print_finish_hint() {
    printf '     To start Snowflake you need a text console (not a terminal inside XFCE/GNOME):\n'
    printf '       1. %ssudo chvt 3%s   (or Ctrl+Alt+F3, on laptops often Ctrl+Alt+Fn+F3)\n' "$C_BOLD" "$C_RESET"
    printf '       2. log in there with your user name and password\n'
    printf '       3. run %ssnowflake-session%s\n' "$C_BOLD" "$C_RESET"
    printf '     %sBack to the old desktop: sudo chvt 7. If you were added to groups (video/bluetooth), log out and in once first.%s\n' "$C_DIM" "$C_RESET"
}
