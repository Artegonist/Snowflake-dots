HYPR_DIR="$BUILD_DIR/hypr"
HYPR_STAMPS="$HYPR_DIR/.stamps"
HYPR_PATCHES=0
HYPR_SYSTEM_ARGS=()

REV_SCANNER="b8632713a6beaf28b56f2a7b0ab2fb7088dbb404"
REV_PROTOCOLS="bd153e76f751f150a09328dbdeb5e4fab9d23622"
REV_UTILS="a2dbd8a4cc51f7cbe4224732668392bb1aa79df2"
REV_LANG="3a1c1b25b059dae2c6bbc46991562ba1158d125c"
REV_CURSOR="44e91d467bdad8dcf8bbd2ac7cf49972540980a5"
REV_GRAPHICS="482d4b7ec36ffdaf3573086aa586b178fd5404be"
REV_WIRE="3e6865ce5fd9237b58f5b2ce5de18814df3baff5"
REV_AQUAMARINE="01eeae12aa171fc13869b530b0dbb918521fa401"
REV_GLAZE="ae87b187e2264ad452777bca68e35595406e9dca"
REV_HYPRLAND="fe5fe79a29ac3adaf3e75560b2f4b7a6d58b31c9"
REV_HYPRLOCK="d75e93f8ee1721d70549d96f4d14bf2948aab70c"
REV_HYPRIDLE="5430b73ddf148651bcf35fa39ed4d757c7534028"
REV_XDPH="01e13c0a027a2d177df4dead76ac9d069e2cc8e6"

FROM_SOURCE=1
PHASE_HYPRLAND_LABEL="Hyprland 0.55.3 (built from source)"

calc_jobs() {
    local cpus mem_kb jobs
    cpus="$(nproc 2>/dev/null || echo 2)"
    mem_kb="$(awk '/^MemAvailable:/ {print $2}' /proc/meminfo 2>/dev/null || true)"
    [[ "$mem_kb" =~ ^[0-9]+$ ]] || mem_kb=4194304
    jobs=$(( mem_kb / 2621440 ))
    (( jobs < 1 )) && jobs=1
    (( jobs > cpus )) && jobs=$cpus
    printf '%s' "$jobs"
}
BUILD_JOBS="${SNOWFLAKE_JOBS:-$(calc_jobs)}"
export CMAKE_BUILD_PARALLEL_LEVEL="$BUILD_JOBS"
export PKG_CONFIG_PATH="/usr/local/lib/pkgconfig:/usr/local/lib64/pkgconfig:/usr/local/share/pkgconfig${PKG_CONFIG_PATH:+:$PKG_CONFIG_PATH}"
export CMAKE_PREFIX_PATH="/usr/local${CMAKE_PREFIX_PATH:+:$CMAKE_PREFIX_PATH}"

ninja() { command ninja -j "$BUILD_JOBS" "$@"; }

cmake() {
    case " $* " in
        *" -DCPPTRACE_UNWIND_WITH_LIBUNWIND=ON "*)
            command cmake "$@" -DCPPTRACE_USE_EXTERNAL_ZSTD=ON -DCPPTRACE_USE_EXTERNAL_LIBDWARF=ON \
                -DCPPTRACE_FIND_LIBDWARF_WITH_PKGCONFIG=ON ;;
        *) command cmake "$@" ;;
    esac
}

gsettings() {
    if [[ -n "${DBUS_SESSION_BUS_ADDRESS:-}" ]]; then
        command gsettings "$@"
    else
        dbus-run-session -- gsettings "$@"
    fi
}

source_checks() {
    (( EUID != 0 )) || die "Run as your normal user, not root. sudo is used when needed."
    command -v sudo >/dev/null || die "sudo is required"
    [[ -d "$REPO_DIR/.config" && -d "$REPO_DIR/patches" ]] || die "Run install.sh from the Snowflake-dots folder"
    [[ -f "$REPO_DIR/.config/matugen/themes/$THEME.json" ]] || die "Theme not found: $THEME"
    case "$(uname -m)" in
        x86_64) ;;
        aarch64) warn "aarch64 is untested" ;;
        *) die "Unsupported architecture: $(uname -m)" ;;
    esac
    curl -fsSI --max-time 15 https://github.com >/dev/null 2>&1 || die "Cannot reach github.com, check the internet connection"

    local free_gb total_gb
    free_gb="$(df -Pk "$BUILD_DIR" | awk 'NR==2 {printf "%d", $4/1048576}')"
    (( free_gb >= 10 )) || warn "Only ${free_gb} GB free in $BUILD_DIR, about 10 GB are needed"
    total_gb="$(awk '/^MemTotal:/ {printf "%d", $2/1048576}' /proc/meminfo)"
    (( total_gb >= 4 )) || warn "Only ${total_gb} GB of RAM: the Hyprland build may be killed, add swap or set SNOWFLAKE_JOBS=1"
    ok "$DISTRO_LABEL ($(uname -m)), user $(id -un), $BUILD_JOBS build job(s)"
}

prepare_prefix() {
    local f=/etc/ld.so.conf.d/snowflake-local.conf
    if [[ ! -e "$f" ]]; then
        sudo install -d /etc/ld.so.conf.d
        printf '%s\n' /usr/local/lib /usr/local/lib64 | sudo tee "$f" >/dev/null
    fi
    if ! grep -qs 'ld.so.conf.d' /etc/ld.so.conf; then
        printf 'include /etc/ld.so.conf.d/*.conf\n' | sudo tee -a /etc/ld.so.conf >/dev/null
    fi
    sudo ldconfig
}

patch_list_sum() {
    local p
    { for p in "$@"; do cat "$REPO_DIR/patches/void/$p"; done; } | sha256sum | cut -c1-12
}

hypr_component() {
    local name="$1" kind="$2" url="$3" rev="$4" patches=""
    (( HYPR_PATCHES )) && patches="$5"
    shift 5
    local dir="$HYPR_DIR/$name" stamp p
    stamp="$HYPR_STAMPS/$name-${rev:0:12}-$(patch_list_sum $patches)"
    if [[ -e "$stamp" ]]; then
        ok "$name already built (${rev:0:8})"
        return 0
    fi
    info "$name ${rev:0:8}"
    mkdir -p "$HYPR_STAMPS"
    fetch_git "$url" "$dir" "$rev" || return 1
    for p in $patches; do
        patch -p1 -F3 --no-backup-if-mismatch -s -d "$dir" < "$REPO_DIR/patches/void/$p" || { warn "Patch $p does not apply"; return 1; }
        ok "Applied $p"
    done
    if (( HYPR_PATCHES )) && [[ "$name" == hyprland ]]; then
        (cd "$dir" && xxd -i -n EXAMPLE_CONFIG_BYTES_LUA example/hyprland.lua > src/config/lua/example_config_lua_data.h) || return 1
    fi

    case "$kind" in
        cmake)
            cmake -S "$dir" -B "$dir/build" -G Ninja --no-warn-unused-cli \
                -DCMAKE_BUILD_TYPE=Release -DCMAKE_INSTALL_PREFIX=/usr/local -DCMAKE_INSTALL_LIBDIR=lib \
                -DCMAKE_INSTALL_RPATH=/usr/local/lib -DCMAKE_PREFIX_PATH=/usr/local "$@" || return 1
            cmake --build "$dir/build" || return 1
            sudo cmake --install "$dir/build" || return 1
            ;;
        meson)
            meson setup "$dir/build" "$dir" --prefix=/usr/local --libdir=lib --buildtype=release "$@" || return 1
            command ninja -C "$dir/build" -j "$BUILD_JOBS" || return 1
            sudo meson install -C "$dir/build" || return 1
            ;;
        *) die "hypr_component: unknown kind $kind" ;;
    esac
    sudo ldconfig
    : > "$stamp"
    ok "$name installed"
}

hyprlock_pam() {
    [[ -f /etc/pam.d/hyprlock ]] && return 0
    warn "hyprlock did not install its PAM file, creating /etc/pam.d/hyprlock"
    printf '%s\n' 'auth        include     login' | sudo tee /etc/pam.d/hyprlock >/dev/null
}

portal_config() {
    local f=/usr/local/share/xdg-desktop-portal/hyprland-portals.conf
    [[ -f "$f" || -f /usr/share/xdg-desktop-portal/hyprland-portals.conf ]] && return 0
    sudo install -d "$(dirname "$f")"
    printf '%s\n' '[preferred]' 'default=hyprland;gtk' 'org.freedesktop.impl.portal.FileChooser=gtk' \
        | sudo tee "$f" >/dev/null
}

link_polkit_agent() {
    local agent=/usr/libexec/polkit-mate-authentication-agent-1 found
    [[ -x "$agent" ]] && return 0
    found="$(find /usr/libexec /usr/lib -maxdepth 3 -name polkit-mate-authentication-agent-1 -print -quit 2>/dev/null || true)"
    if [[ -n "$found" ]]; then
        sudo install -d /usr/libexec
        sudo ln -sf "$found" "$agent"
        ok "Linked $found to $agent"
    else
        warn "mate-polkit agent not found, graphical password prompts will not work"
    fi
}

install_hyprland() {
    (( SKIP_HYPRLAND )) && { info "Skipping Hyprland (--skip-hyprland)"; return 0; }
    step "Hyprland 0.55.3 and its libraries, built from source into /usr/local"
    mkdir -p "$HYPR_DIR" "$HYPR_STAMPS"
    if [[ -x /usr/local/bin/Hyprland ]] && ! /usr/local/bin/Hyprland --version >/dev/null 2>&1; then
        warn "The installed Hyprland no longer starts, most likely after a system update: rebuilding everything"
        rm -rf "$HYPR_STAMPS"
    fi
    prepare_prefix
    local gh=https://github.com/hyprwm glaze_args=() d

    hypr_component hyprwayland-scanner cmake "$gh/hyprwayland-scanner.git" "$REV_SCANNER" "" || return 1
    hypr_component hyprland-protocols meson "$gh/hyprland-protocols.git" "$REV_PROTOCOLS" "" || return 1
    hypr_component hyprutils cmake "$gh/hyprutils.git" "$REV_UTILS" "" || return 1
    hypr_component hyprlang cmake "$gh/hyprlang.git" "$REV_LANG" "" || return 1
    hypr_component hyprcursor cmake "$gh/hyprcursor.git" "$REV_CURSOR" "" || return 1
    hypr_component hyprgraphics cmake "$gh/hyprgraphics.git" "$REV_GRAPHICS" "" || return 1
    hypr_component hyprwire cmake "$gh/hyprwire.git" "$REV_WIRE" \
        "hyprwire-01-fix-append-range.patch" -DBUILD_TESTING=OFF || return 1
    hypr_component aquamarine cmake "$gh/aquamarine.git" "$REV_AQUAMARINE" "" || return 1
    hypr_component glaze cmake "https://github.com/stephenberry/glaze.git" "$REV_GLAZE" "" \
        -DBUILD_TESTING=OFF -Dglaze_ENABLE_FUZZING=OFF || return 1

    for d in /usr/local/share/glaze /usr/local/lib/cmake/glaze /usr/local/lib64/cmake/glaze; do
        if [[ -d "$d" ]]; then glaze_args=(-Dglaze_DIR="$d"); break; fi
    done
    hypr_component hyprland cmake "$gh/Hyprland.git" "$REV_HYPRLAND" \
        "hyprland-01-fix-string-view-conversion.patch hyprland-02-fix-monitor-mode-sorting.patch hyprland-03-fix-xcb-connection-cast.patch hyprland-04-replace-embed-with-include.patch" \
        -DBUILD_TESTING=OFF "${HYPR_SYSTEM_ARGS[@]}" "${glaze_args[@]}" || return 1

    hypr_component hyprlock cmake "$gh/hyprlock.git" "$REV_HYPRLOCK" "" \
        -DCMAKE_INSTALL_SYSCONFDIR=/etc || return 1
    hyprlock_pam
    hypr_component hypridle cmake "$gh/hypridle.git" "$REV_HYPRIDLE" "" || return 1

    if hypr_component xdg-desktop-portal-hyprland cmake "$gh/xdg-desktop-portal-hyprland.git" "$REV_XDPH" \
        "xdph-fix-gbm-linear-modifier.patch" -DCMAKE_INSTALL_LIBEXECDIR=libexec; then
        portal_config
    else
        warn "xdg-desktop-portal-hyprland failed to build, screen sharing will not work"
    fi

    hash -r
    command -v Hyprland >/dev/null || die "Hyprland was not installed, see the log"
    local v
    v="$(Hyprland --version 2>&1 | head -1)" || true
    ok "${v:-Hyprland installed}"
    grep -q '0\.55\.3' <<<"$v" || warn "Hyprland reports an unexpected version: ${v:-?}"
}

use_apt_hyprlock() {
    ok "hyprlock is built together with Hyprland"
}

hyprland_fingerprint_body() {
    printf '%s' "$DISTRO $REV_SCANNER $REV_PROTOCOLS $REV_UTILS $REV_LANG $REV_CURSOR $REV_GRAPHICS $REV_WIRE $REV_AQUAMARINE $REV_GLAZE $REV_HYPRLAND $REV_HYPRLOCK $REV_HYPRIDLE $REV_XDPH"
    if (( HYPR_PATCHES )); then cat "$REPO_DIR"/patches/void/*.patch | sha256sum; fi
}

install_matugen() {
    step "matugen $MATUGEN_VERSION"
    if command -v matugen >/dev/null && matugen --version | grep -q "$MATUGEN_VERSION"; then
        ok "matugen $MATUGEN_VERSION already installed"
        return 0
    fi
    if command -v cargo >/dev/null \
        && cargo install matugen --version "$MATUGEN_VERSION" --locked \
        && sudo install -m755 "$HOME/.cargo/bin/matugen" /usr/local/bin/matugen; then
        :
    else
        warn "Building matugen $MATUGEN_VERSION failed, using the distribution package (the version may differ)"
        apt_install matugen
        command -v matugen >/dev/null || die "matugen is not installed"
    fi
    hash -r
    ok "$(matugen --version)"
}

qt_version() {
    pkg-config --modversion Qt6Core 2>/dev/null || true
}

p_quickshell() {
    install_quickshell
    record_component quickshell
    qt_version > "$STATE_DIR/quickshell.qt"
}

broken_binary() {
    local path out
    path="$(command -v "$1")" || return 0
    out="$(ldd "$path" 2>/dev/null || true)"
    [[ "$out" == *"not found"* ]]
}

quickshell_broken() {
    broken_binary qs && return 0
    [[ -f "$STATE_DIR/quickshell.qt" && "$(cat "$STATE_DIR/quickshell.qt")" != "$(qt_version)" ]]
}

repair_components() {
    step "Checking the compiled programs"
    local name broken rebuilt=0
    for name in "${COMPONENTS[@]}"; do
        [[ -n "$(installed_fingerprint "$name")" ]] || continue
        broken=0
        case "$name" in
            hyprland)   if broken_binary Hyprland || broken_binary hyprlock || broken_binary hypridle; then broken=1; fi ;;
            quickshell) if quickshell_broken; then broken=1; fi ;;
            waybar | wofi | matugen) if broken_binary "$name"; then broken=1; fi ;;
        esac
        (( broken )) || continue
        rebuilt=1
        warn "$name no longer works with the current system libraries, rebuilding"
        if [[ "$name" == hyprland ]]; then
            rm -rf "$HYPR_STAMPS"
            SKIP_HYPRLAND=0
        fi
        "p_$name"
    done
    (( rebuilt )) || ok "All compiled programs still work"
    if [[ "$DISTRO" == void ]]; then ensure_uwsm_session; fi
}
