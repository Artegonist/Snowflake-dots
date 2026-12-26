# SNOWFLAKE-DOTFILES

![Snowflake Hub](Rice%20demo/2026-12-27-004648_hyprshot.png)

<table>
  <tr>
    <td><img src="Rice%20demo/2026-12-27-004713_hyprshot.png" alt="Equalizer"></td>
    <td><img src="Rice%20demo/2026-12-27-004751_hyprshot.png" alt="System monitor"></td>
  </tr>
  <tr>
    <td><img src="Rice%20demo/2026-12-27-004622_hyprshot.png" alt="Battery panel"></td>
    <td><img src="Rice%20demo/snowflake-103646.png" alt="Snowflake desktop"></td>
  </tr>
  <tr>
    <td><img src="Rice%20demo/snowflake-104245.png" alt="Snowflake demo 1"></td>
    <td><img src="Rice%20demo/snowflake-104417.png" alt="Snowflake demo 2"></td>
  </tr>
  <tr>
    <td><img src="Rice%20demo/snowflake-104728.png" alt="Snowflake demo 3"></td>
    <td><img src="Rice%20demo/snowflake-104934.png" alt="Snowflake demo 4"></td>
  </tr>
  <tr>
    <td colspan="2"><img src="Rice%20demo/snowflake-105018.png" alt="Snowflake demo 5"></td>
  </tr>
</table>

> [!CAUTION]
> **DISCLAIMER**
> - This rice is made and tested only on **Debian 13 (Trixie)**. I cannot guarantee that it works flawlessly on other distros.
> - The WM config uses the old Hyprland syntax and does not support the new Lua syntax yet. See [What's next](#whats-next) for upcoming changes.
> - Not all wallpapers are mine. They were either found on free stock sites or given to me by people I know. I do not claim any rights to them, and they are not covered by this repository's license. If you are the author and want your wallpaper removed, please [open an issue](https://github.com/Artegonist/Snowflake-dots/issues).

> [!NOTE]
> This project was configured and tuned by me. AI was used for routine tasks and bug hunting, while the configuration and testing were mostly done by me, including real-life daily use on Debian 13 (Trixie).

> [!NOTE]
> The project is in active beta. It has a few major bugs that may or may not appear on your machine. I don't recommend installing it on a monitor smaller than 1920×1080.

## About
Snowflake is my daily-driver Hyprland rice: simple enough to be practical, polished enough to look good. Everything here is something I actually use, not a showcase setup that falls apart in real life.

Multiple themes and wallpapers are included, so you can choose the vibe that fits you.

## Features
- **Hub:** themes, wallpapers and settings in one place, opened by clicking the clock.
- **Interface scale** sliders.
- **Languages:** English, Russian, Ukrainian, Polish and Danish.
- **Weather effects:** snow, rain, autumn leaves and sakura petals over the wallpaper, terminal and widgets, with optional sounds.
- **Clipboard history** with previews and hotkeys.
- **Macro panel**, configured from the Hub.
- **Welcome screen** with the main shortcuts.
- **Camera gestures** (experimental): volume, playback, workspaces and the cursor.

## Components
- **WM:** Hyprland 0.55.3
- **Top bar:** Waybar 0.15.0 (a custom build with an essential fix made by me, details coming in the project wiki)
- **Launcher:** Wofi
- **Widgets:** Quickshell 0.3.0

## Requirements
- **Debian 13 (Trixie)**
- **Arch Linux** or **Void Linux (glibc)** — experimental: `install.sh` detects the system and compiles everything, including Hyprland 0.55.3 (1–2 hours, about 10 GB free). On Void start the desktop from a text console with `snowflake-session`.
- **A user in the sudo group**
- **A monitor of at least 1920×1080**
- **About 10 GB of free disk space and an internet connection**

## Installation

### 1. Prepare the system
Make sure your user can use `sudo`:
```bash
su -
```
```bash
usermod -aG sudo <username>
```
Replace `<username>` with your login name.
```bash
exit
```
Then reboot your system.

Update the system and install git:
```bash
sudo apt update && sudo apt full-upgrade -y
sudo apt install -y git
```

### 2. Download Snowflake
```bash
git clone https://github.com/Artegonist/Snowflake-dots.git
cd Snowflake-dots
```
> [!IMPORTANT]
> Use `git clone`, not the ZIP download, otherwise `update.sh` will not work later.

### 3. Run the installer
```bash
bash install.sh
```
> [!WARNING]
> Run it as your normal user, **not** with `sudo`. The script asks for your password when it needs it.

To start with a different theme than the default `bloodsnow`, pass its name from `.config/matugen/themes`:
```bash
bash install.sh --theme arctic
```

On Debian nothing is compiled on your computer: ready packages are downloaded from [GitHub Releases](https://github.com/Artegonist/Snowflake-dots/releases). This works on the `main` and `release-candidate` branches; other branches compile from source. To compile everything yourself on any branch, add `--from-source`. Arch and Void always compile.

To see what the installer looks like without changing anything:
```bash
bash install.sh --dry-run
```

### 4. Answer the Debian-Hyprland prompts (only when compiling)
Hyprland is built through [Debian-Hyprland](https://github.com/LinuxBeginnings/Debian-Hyprland), which opens its own dialogs:
- **Add deb-src?** → `y`
- **Continue with the installation?** → `y`
- Notices about the login manager, NVIDIA or the input group → `OK`
- **Options list** → only `bluetooth` is checked, keep it and press `Tab`, then `Enter`
- **KooL Hyprland Dot Files** → `Continue` (Snowflake brings its own configs)
- **Reboot now?** at the end → `n`, the Snowflake part is not finished yet

Compiling takes 1–2 hours. Either way the installation ends with **Snowflake is installed**.

### 5. Log in
Reboot. On the login screen click your user, then the gear icon in the bottom right corner, and choose **Hyprland (uwsm-managed)**.

| Keys | Action |
| --- | --- |
| `Super + Q` | Terminal |
| `Super + W` | App launcher |
| `Super + C` | Close window |
| `Super + V` | Clipboard history |
| `Super + M` | Macro panel |
| `Super + X` | Wi-Fi |
| `Super + B` | Bluetooth |
| `Super + F1` | Welcome screen |
| `Super + G` | Camera gestures on/off |
| Click the clock | Hub: themes, wallpapers, settings |

> [!NOTE]
> **NVIDIA laptops:** if Hyprland is missing on the login screen, enable modesetting and reboot:
> ```bash
> echo 'options nvidia-drm modeset=1 fbdev=1' | sudo tee /etc/modprobe.d/nvidia-drm.conf
> sudo update-initramfs -u
> ```
> **Virtual machines:** enable 3D acceleration, otherwise Hyprland will not start.

## Camera gestures (optional)
You need a webcam. Run this once, it downloads MediaPipe and the gesture model:
```bash
bash ~/.config/quickshell/snowflake/modules/gesture/setup.sh
```
Then press `Super + G`, or turn gestures on in Hub → Settings → Effects. Good light helps a lot.

| Gesture | Action |
| --- | --- |
| Thumb up / down | Volume |
| Fist | Mute |
| Victory sign | Play / pause |
| Index finger up | Hub |
| Open palm swipe | Switch workspace |
| Pinch thumb and index | Move the cursor |
| Tap thumb and middle | Left click (hold to drag a window) |
| Tap thumb and ring | Right click |

## Updating
```bash
cd ~/Snowflake-dots
bash update.sh
```
- `bash update.sh` keeps your own changes (binds, settings) and merges the new version in. If both touched the same lines, your file stays and the new one is saved next to it as `*.snowflake-new`.
- `bash update.sh --reset` brings all configs back to the Snowflake defaults. Old files go to `~/.snowflake-backup`.
- `bash update.sh --check` only shows what would change.
- `bash update.sh --dry-run` walks through the whole updater without writing anything.
- On Arch and Void `update.sh` offers to update the whole system first and recompiles anything that stopped working after it.

## Branches
- **`main`** — stable version. Use this one.
- **`release-candidate`** — the next release, being tested.
- **`dev2`** — experimental playground. Things may be broken, half-finished or rewritten at any moment. Don't rely on it.

## Troubleshooting
If the installer stops with an error, [open an issue](https://github.com/Artegonist/Snowflake-dots/issues) and attach the log from `~/.cache/snowflake-build/install-*.log` (the path is printed on the last line). If Hyprland is already built and something failed later, continue with:
```bash
bash install.sh --skip-hyprland
```

## What's next
- Moving the Hyprland config to the new Lua syntax.
- Turning the rice from a set of dotfiles into a complete desktop shell (maybe even a full ISO).
- Replacing Waybar, Wofi, Hyprshot and other tools with Quickshell-based alternatives.
- A new "Ecosystem" tab in the Hub with additional software.
- Improving the install and update scripts.
- An uninstall script.
- A project wiki.
- Testing Arch and Void until they are no longer experimental.

## License
Snowflake is licensed under the [GNU GPL v3.0](LICENSE). Wallpapers are not covered by this license, see the disclaimer above.
