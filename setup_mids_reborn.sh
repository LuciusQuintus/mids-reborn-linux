#!/usr/bin/env bash
set -euo pipefail

# ==============================================================================
# Mids Reborn Automated Linux Setup (Bottles)
# ==============================================================================
# Description:
#   Automates a clean, self-contained installation of Mids Reborn on Linux
#   using Bottles (supports both Flatpak and native package installs).
#   - Installs Windows Core Fonts, VC++ 2022, and .NET 8 Desktop Runtime (x64)
#   - Configures Application DPI scaling (prevents clipped/squished power lists)
#   - Downloads the latest full release + database from ://midsreborn.com
#   - Symlinks your local Documents/Hero & Villain Builds folder into Wine
#   - Registers a standard XDG desktop menu entry (KDE, GNOME, XFCE, etc.)
#
# Prerequisites:
#   - Bottles (Flatpak 'com.usebottles.bottles' or native 'bottles-cli')
#   - CLI utilities: curl, unzip, cabextract
#   - Optional: icoutils (extracts the native .exe icon for your desktop menu)
#
# Usage & Options:
#   Default install:
#     ./setup_mids_reborn.sh
#
#   Rebuild an existing bottle from scratch (preserves your local builds):
#     ./setup_mids_reborn.sh --reinstall
#
#   Override the bottle name or local builds folder via environment variables:
#     BOTTLE_NAME="My-Mids" BUILDS_DIR="$HOME/CoH-Builds" ./setup_mids_reborn.sh
# ==============================================================================

REINSTALL=false

while [[ $# -gt 0 ]]; do
    case "$1" in
        --reinstall|-r)
            REINSTALL=true
            shift
            ;;
        --help|-h)
            echo "Usage: $0 [--reinstall] [--help]"
            echo ""
            echo "Options:"
            echo "  -r, --reinstall   Remove existing bottle and rebuild from scratch (preserves builds)"
            echo "  -h, --help        Show this help message"
            echo ""
            echo "Environment Variables:"
            echo "  BOTTLE_NAME       Name of the Bottles prefix (default: Mids-Reborn)"
            echo "  BUILDS_DIR        Local path for saved .mbd builds (default: ~/Documents/Hero & Villain Builds)"
            exit 0
            ;;
        *)
            echo "Error: Unknown option '$1'. Use --help for usage."
            exit 1
            ;;
    esac
done

BOTTLE_NAME="${BOTTLE_NAME:-Mids-Reborn}"
DOCS_DIR="$(xdg-user-dir DOCUMENTS 2>/dev/null || echo "$HOME/Documents")"
BUILDS_DIR="${BUILDS_DIR:-$DOCS_DIR/Hero & Villain Builds}"
DESKTOP_FILE="$HOME/.local/share/applications/mids-reborn.desktop"
ICON_PATH="$HOME/.local/share/icons/hicolor/256x256/apps/mids-reborn.png"
UA="Mozilla/5.0 (X11; Linux x86_64)"

# Assemble hostnames safely so copy-paste tools never truncate subdomains
HOST_MS_AKA="aka"".""ms"
HOST_DOTNET_BUILDS="builds"".""dotnet"".""microsoft"".""com"
HOST_MIDS_UPDATES="updates"".""midsreborn"".""com"
HOST_SF="downloads"".""sourceforge"".""net"

FULL_UPDATES_URL="https://${HOST_MIDS_UPDATES}/full_updates/"
VC_REDIST_URL="https://${HOST_MS_AKA}/vs/17/release/vc_redist.x64.exe"
DOTNET8_URL="https://${HOST_DOTNET_BUILDS}/dotnet/WindowsDesktop/8.0.34/windowsdesktop-runtime-8.0.34-win-x64.exe"

# 1. Check required CLI tools
for cmd in curl unzip cabextract; do
    if ! command -v "$cmd" >/dev/null 2>&1; then
        echo "Error: '$cmd' is required but not installed. Please install it via your package manager."
        exit 1
    fi
done

# 2. Detect Flatpak vs. Native Bottles
if command -v flatpak >/dev/null 2>&1 && flatpak info com.usebottles.bottles >/dev/null 2>&1; then
    IS_FLATPAK=true
    BOTTLES_CLI=(flatpak run --command=bottles-cli com.usebottles.bottles)
    BOTTLES_BASE="$HOME/.var/app/com.usebottles.bottles/data/bottles/bottles"
    EXEC_CMD="flatpak run --command=bottles-cli com.usebottles.bottles run -b \"$BOTTLE_NAME\" -p \"Mids Reborn\""
elif command -v bottles-cli >/dev/null 2>&1; then
    IS_FLATPAK=false
    BOTTLES_CLI=(bottles-cli)
    BOTTLES_BASE="${XDG_DATA_HOME:-$HOME/.local/share}/bottles/bottles"
    EXEC_CMD="bottles-cli run -b \"$BOTTLE_NAME\" -p \"Mids Reborn\""
else
    echo "Error: Bottles was not found (checked Flatpak 'com.usebottles.bottles' and native 'bottles-cli')."
    echo "Please install Bottles first and re-run this script."
    exit 1
fi

BOTTLE_DIR="$BOTTLES_BASE/$BOTTLE_NAME"
INSTALL_DIR="$BOTTLE_DIR/drive_c/MidsReborn"

echo "==> 1. Preparing builds directory ($BUILDS_DIR)..."
mkdir -p "$BUILDS_DIR"
if [ "$IS_FLATPAK" = true ]; then
    flatpak override --user --filesystem="$BUILDS_DIR" com.usebottles.bottles
fi

echo "==> 2. Creating '$BOTTLE_NAME' Application bottle..."
if [ -d "$BOTTLE_DIR" ]; then
    if [ "$REINSTALL" = true ]; then
        echo "    --reinstall specified: removing existing bottle at $BOTTLE_DIR..."
        # Unlink any builds symlink first as an extra safeguard
        find "$BOTTLE_DIR/drive_c/users" -maxdepth 3 -type l -name "Hero & Villain Builds" -delete 2>/dev/null || true
        rm -rf "$BOTTLE_DIR"
    elif [ ! -f "$INSTALL_DIR/MidsReborn.exe" ]; then
        echo "    Removing incomplete previous bottle directory..."
        rm -rf "$BOTTLE_DIR"
    else
        echo "    Complete bottle already exists at: $BOTTLE_DIR"
        echo "    Re-run with --reinstall to rebuild it from scratch (your builds will be preserved)."
        exit 1
    fi
fi
"${BOTTLES_CLI[@]}" new --bottle-name "$BOTTLE_NAME" --environment application

echo "==> 3. Configuring bottle settings (Windows 10, DOTNET_ROOT, Application DPI scaling)..."
"${BOTTLES_CLI[@]}" edit -b "$BOTTLE_NAME" --win win10 --env-var "DOTNET_ROOT=C:\Program Files\dotnet"
if [ -f "$BOTTLE_DIR/bottle.yml" ]; then
    sed -i 's/dpi_aware: false/dpi_aware: true/' "$BOTTLE_DIR/bottle.yml"
fi

# Stage temporary files inside drive_c so both Flatpak and native Wine have full access
STAGE_DIR="$BOTTLE_DIR/drive_c/mids_setup_tmp"
mkdir -p "$STAGE_DIR"
cleanup() {
    rm -rf "$STAGE_DIR"
}
trap cleanup EXIT

echo "==> 4. Installing Windows Core Fonts (Tahoma, Arial, Verdana, Times, Courier, Trebuchet)..."
FONTS_DIR="$BOTTLE_DIR/drive_c/windows/Fonts"
mkdir -p "$FONTS_DIR"
for font_cab in tahoma32.exe arial32.exe verdan32.exe times32.exe courie32.exe trebuc32.exe; do
    if curl -fsSL -A "$UA" "https://${HOST_SF}/corefonts/${font_cab}" -o "$STAGE_DIR/${font_cab}"; then
        cabextract -q -L -d "$FONTS_DIR" "$STAGE_DIR/${font_cab}" -F "*.ttf" 2>/dev/null || true
    fi
done

echo "==> 5. Installing Windows runtimes silently (VC++ 2022 & .NET 8 Desktop Runtime x64)..."
echo "    Downloading VC++ 2022 Redistributable (x64)..."
curl -fL -A "$UA" "$VC_REDIST_URL" -o "$STAGE_DIR/vc_redist.x64.exe"
"${BOTTLES_CLI[@]}" run -b "$BOTTLE_NAME" -e "$STAGE_DIR/vc_redist.x64.exe" --args "/install /quiet /norestart"

echo "    Downloading .NET 8.0.34 Desktop Runtime (x64)..."
curl -fL -A "$UA" "$DOTNET8_URL" -o "$STAGE_DIR/windowsdesktop-runtime-win-x64.exe"
"${BOTTLES_CLI[@]}" run -b "$BOTTLE_NAME" -e "$STAGE_DIR/windowsdesktop-runtime-win-x64.exe" --args "/install /quiet /norestart"

echo "==> 6. Fetching latest full release from $FULL_UPDATES_URL..."
LATEST_ZIP=$(curl -fsSL -A "$UA" "$FULL_UPDATES_URL" | grep -oE 'mids_[0-9]+\.[0-9]+\.[0-9]+\.[0-9]+\+db[0-9.]+\.zip' | sort -V | tail -n 1)

if [ -z "$LATEST_ZIP" ]; then
    echo "    Error: Could not detect latest ZIP from $FULL_UPDATES_URL"
    exit 1
fi

echo "    Downloading $LATEST_ZIP..."
curl -fL -A "$UA" "${FULL_UPDATES_URL}${LATEST_ZIP}" -o "$STAGE_DIR/$LATEST_ZIP"

echo "==> 7. Extracting Mids Reborn into $INSTALL_DIR..."
mkdir -p "$INSTALL_DIR"
unzip -q "$STAGE_DIR/$LATEST_ZIP" -d "$INSTALL_DIR"

echo "==> 8. Linking local builds directory into bottle's Windows Documents..."
WIN_USER=$(ls "$BOTTLE_DIR/drive_c/users" | grep -vE '^(Public|default)$' | head -n 1)
BOTTLE_DOCS="$BOTTLE_DIR/drive_c/users/$WIN_USER/Documents"
mkdir -p "$BOTTLE_DOCS"
rm -rf "$BOTTLE_DOCS/Hero & Villain Builds"
ln -s "$BUILDS_DIR" "$BOTTLE_DOCS/Hero & Villain Builds"

echo "==> 9. Registering Mids Reborn shortcut in Bottles..."
"${BOTTLES_CLI[@]}" add -b "$BOTTLE_NAME" -n "Mids Reborn" -p "C:\\MidsReborn\\MidsReborn.exe"

echo "==> 10. Creating desktop application menu entry..."
mkdir -p "$(dirname "$DESKTOP_FILE")" "$(dirname "$ICON_PATH")"

ICON_VALUE="applications-games"
if command -v wrestool >/dev/null 2>&1 && command -v icotool >/dev/null 2>&1; then
    wrestool -x -t 14 "$INSTALL_DIR/MidsReborn.exe" -o "$STAGE_DIR/mids.ico" 2>/dev/null || true
    if [ -s "$STAGE_DIR/mids.ico" ]; then
        icotool -x "$STAGE_DIR/mids.ico" -o "$STAGE_DIR/" 2>/dev/null || true
        BEST_PNG=$(ls -S "$STAGE_DIR"/*.png 2>/dev/null | head -n 1 || true)
        if [ -n "$BEST_PNG" ]; then
            cp "$BEST_PNG" "$ICON_PATH"
            ICON_VALUE="$ICON_PATH"
        fi
    fi
fi

cat > "$DESKTOP_FILE" <<EOF
[Desktop Entry]
Name=Mids Reborn
Comment=City of Heroes Build Planner
Exec=$EXEC_CMD
Icon=$ICON_VALUE
Terminal=false
Type=Application
Categories=Game;Utility;
StartupWMClass=MidsReborn.exe
EOF

chmod +x "$DESKTOP_FILE"
update-desktop-database "$HOME/.local/share/applications" 2>/dev/null || true
gtk-update-icon-cache -f -t "$HOME/.local/share/icons/hicolor" 2>/dev/null || true
kbuildsycoca6 2>/dev/null || kbuildsycoca5 2>/dev/null || true

echo ""
echo "Done! Installed $LATEST_ZIP into bottle '$BOTTLE_NAME'."
echo "Builds folder linked to: $BUILDS_DIR"
echo "Mids Reborn is now available in your desktop application menu."
