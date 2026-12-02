# Mids Reborn Linux Setup Script (Bottles)

An automated Bash script to install and configure **Mids Reborn** (City of Heroes build planner) on Linux using **Bottles**.

## Features
- **Flatpak & Native Support:** Automatically detects whether Bottles is installed via Flatpak or your distro's package manager.
- **Complete Runtime Setup:** Silently installs Microsoft Visual C++ 2022 Redistributable (x64), .NET 8.0 Desktop Runtime (x64), and Windows Core Fonts (`Tahoma`, `Arial`, `Verdana`, etc.) so WinForms renders cleanly.
- **High-DPI & Wayland Ready:** Configures Wine DPI scaling to **Application** mode (`dpi_aware: true`) so power-selection lists are never squished or cut off.
- **Always Up to Date:** Pulls the latest combined application + Homecoming database ZIP directly from the official Mids Reborn update index.
- **Seamless Build Syncing:** Symlinks your native `~/Documents/Hero & Villain Builds` folder into the Wine prefix (and grants Flatpak filesystem permission automatically).
- **Desktop Launcher Integration:** Creates an XDG `.desktop` shortcut (with extracted `.exe` icon if `icoutils` is installed) for KDE Plasma, GNOME, XFCE, and other desktop environments.

---

## Prerequisites

### 1. Install Bottles
Install **Bottles** via Flatpak (recommended for most distros):
```bash
flatpak install flathub com.usebottles.bottles
```
*(Alternatively, install your distribution's native `bottles` package if it provides `bottles-cli`).*

### 2. Install CLI Dependencies
Install `curl`, `unzip`, and `cabextract` (plus `icoutils` if you want the native Mids Reborn icon extracted for your application menu):

- **Fedora / Nobara:**
  ```bash
  sudo dnf install curl unzip cabextract icoutils
  ```
- **Ubuntu / Debian / Pop!_OS / Linux Mint:**
  ```bash
  sudo apt update && sudo apt install curl unzip cabextract icoutils
  ```
- **Arch Linux / SteamOS / EndeavourOS:**
  ```bash
  sudo pacman -S curl unzip cabextract icoutils
  ```
- **openSUSE Tumbleweed / Leap:**
  ```bash
  sudo zypper install curl unzip cabextract icoutils
  ```

---

## Installation

1. Make the script executable and run it:
   ```bash
   chmod +x setup_mids_reborn.sh
   ./setup_mids_reborn.sh
   ```
2. Once finished, launch **Mids Reborn** directly from your desktop Application Menu (under **Games** or **Utilities**), or via Bottles.

---

## CLI Options & Customization

### Command-Line Flags
- `--reinstall` (`-r`): Removes an existing `Mids-Reborn` bottle and rebuilds it cleanly from scratch (your saved `.mbd` builds in `~/Documents/Hero & Villain Builds` are preserved).
  ```bash
  ./setup_mids_reborn.sh --reinstall
  ```
- `--help` (`-h`): Displays usage instructions and supported environment variables.

### Customizing Bottle Name or Builds Path
You can override the default bottle name (`Mids-Reborn`) or local builds directory (`~/Documents/Hero & Villain Builds`) via environment variables without editing the script:

```bash
BOTTLE_NAME="Mids-Custom" BUILDS_DIR="\$HOME/Games/CoH-Builds" ./setup_mids_reborn.sh
```

---

## Updating Later
- **In-App Updater:** Because `.NET 8 Desktop Runtime` and `DOTNET_ROOT` are configured automatically, future app and database updates can be installed directly inside Mids Reborn using its built-in updater.
- **Clean Rebuild:** If you ever want a fresh prefix or want to pull a brand-new full bundle cleanly, run `./setup_mids_reborn.sh --reinstall`.
