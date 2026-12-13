#!/bin/bash

# macOS Tahoe Hackintosh Installer Script
# Run from macOS Recovery Terminal: bash /Volumes/OPENCORE/install_tahoe.sh

set -e

echo "============================================="
echo "  macOS Tahoe Hackintosh Installer"
echo "============================================="
echo ""

# ---- 1. Find the target disk (sdb equivalent) ----
echo "[1/6] Looking for target disk (~465 GB, blank)..."
TARGET_DISK=""

# List all disks
echo "Available disks:"
diskutil list
echo ""

# Try to auto-detect: look for a ~465 GB disk
for disk in /dev/disk2 /dev/disk3 /dev/disk4 /dev/disk5; do
    if [ -b "$disk" ]; then
        INFO=$(diskutil info "$disk" 2>/dev/null)
        SIZE_BYTES=$(echo "$INFO" | grep "Disk Size" | head -1 | sed -E 's/.*([0-9]+) bytes.*/\1/')
        if [ -n "$SIZE_BYTES" ] && [ "$SIZE_BYTES" -gt 400000000000 ] 2>/dev/null; then
            CONTENT=$(echo "$INFO" | grep "Content" | head -1)
            if echo "$CONTENT" | grep -qiE "Apple_APFS|Apple_HFS|Windows|Linux|Basic Data|No partition"; then
                TARGET_DISK="$disk"
                break
            fi
        fi
    fi
done

if [ -z "$TARGET_DISK" ]; then
    echo "ERROR: Could not auto-detect target disk."
    echo "Please identify your target disk from the list above (sdb = ~465 GB disk)"
    echo ""
    printf "Enter target disk identifier (e.g. /dev/disk2): "
    read TARGET_DISK
fi

echo ""
echo "Target disk selected: $TARGET_DISK"
echo ""

# ---- 2. Confirm ----
echo "WARNING: This will ERASE everything on $TARGET_DISK!"
printf "Type 'YES' to continue: "
read CONFIRM
if [ "$CONFIRM" != "YES" ]; then
    echo "Aborted."
    exit 1
fi

# ---- 3. Erase the disk as APFS ----
echo "[2/6] Erasing $TARGET_DISK as APFS (name: Tahoe)..."
diskutil eraseDisk APFS Tahoe GPT "$TARGET_DISK"

echo ""
echo "[3/6] Waiting for volume to mount..."
sleep 5

# Find the Tahoe volume
TAHOE_VOL=""
for vol in $(diskutil list | grep Tahoe | awk '{print $NF}'); do
    if [ -d "/Volumes/$vol" ]; then
        TAHOE_VOL="/Volumes/$vol"
        break
    fi
done

if [ -z "$TAHOE_VOL" ]; then
    TAHOE_VOL="/Volumes/Tahoe"
fi

echo "Tahoe volume at: $TAHOE_VOL"

# ---- 4. Download InstallAssistant.pkg ----
echo "[4/6] Downloading InstallAssistant.pkg from Apple CDN (~18 GB)..."
cd "$TAHOE_VOL"

curl -L -A "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/26.0 Safari/605.1.15" \
  -o "$TAHOE_VOL/InstallAssistant.pkg" \
  "http://swcdn.apple.com/content/downloads/02/21/142-54128-A_OWMUBNYT6S/xlorkwl2msc8dgn34ayr8dk2jm8xka68z3/InstallAssistant.pkg"

echo ""
echo "Download complete. File size:"
ls -lh "$TAHOE_VOL/InstallAssistant.pkg"

# ---- 5. Extract the pkg ----
echo "[5/6] Extracting InstallAssistant.pkg..."
mkdir -p "$TAHOE_VOL/pkg_extract"
cd "$TAHOE_VOL/pkg_extract"
pkgutil --expand "$TAHOE_VOL/InstallAssistant.pkg" ./extracted

echo "Extraction complete."

# ---- 6. Run startosinstall ----
echo "[6/6] Running startosinstall to install macOS Tahoe..."
echo "This will take 20-40 minutes. Do not interrupt."

INSTALL_APP="$TAHOE_VOL/pkg_extract/extracted/Applications/Install macOS Tahoe.app"
STARTOSINSTALL="$INSTALL_APP/Contents/Resources/startosinstall"

if [ ! -x "$STARTOSINSTALL" ]; then
    echo "ERROR: startosinstall not found at $STARTOSINSTALL"
    echo "Checking what was extracted..."
    find "$TAHOE_VOL/pkg_extract/extracted" -name "startosinstall" 2>/dev/null
    exit 1
fi

"$STARTOSINSTALL" \
    --volume "$TAHOE_VOL" \
    --agreetolicense \
    --nointeraction

echo ""
echo "============================================="
echo "  Install complete!"
echo "============================================="
echo ""
echo "Reboot your computer."
echo "If it doesn't boot from sdb, you may need to copy the EFI folder"
echo "from your USB installer to sdb's EFI partition."
