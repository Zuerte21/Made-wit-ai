#!/bin/bash
# =============================================================================
# macOS Tahoe Hackintosh Installer Script
# Usage: curl -L https://YOUR_URL/install_tahoe.sh | bash
# Run this from macOS Recovery Terminal
# =============================================================================

set -e

echo "============================================="
echo "  macOS Tahoe Hackintosh Installer"
echo "============================================="
echo ""

# ---- 1. Find the target disk (sdb equivalent) ----
echo "[1/6] Looking for target disk (~465 GB, blank)..."
TARGET_DISK=""

# List all disks and find one that's about 465 GB
for disk in $(diskutil list | grep -E '/dev/disk' | awk '{print $1}'); do
    SIZE=$(diskutil info "$disk" 2>/dev/null | grep "Disk Size" | awk '{print $3}')
    if [ -n "$SIZE" ]; then
        echo "  Found $disk: $SIZE"
    fi
done

echo ""
echo "Available disks:"
diskutil list
echo ""

# Try to auto-detect: look for a ~465 GB disk that's not the system disk
for disk in /dev/disk2 /dev/disk3 /dev/disk4 /dev/disk5; do
    if [ -b "$disk" ]; then
        SIZE_BYTES=$(diskutil info "$disk" 2>/dev/null | grep "Disk Size" | grep -oE '[0-9]+ bytes' | head -1 | grep -oE '[0-9]+')
        if [ -n "$SIZE_BYTES" ] && [ "$SIZE_BYTES" -gt 400000000000 ] 2>/dev/null; then
            # ~400+ GB candidate
            CONTENT=$(diskutil info "$disk" 2>/dev/null | grep "Content" | head -1)
            if echo "$CONTENT" | grep -qiE "Apple_APFS|Apple_HFS|Windows|Linux|Basic Data|No partition"; then
                TARGET_DISK="$disk"
                break
            fi
        fi
    fi
done

if [ -z "$TARGET_DISK" ]; then
    echo "ERROR: Could not auto-detect target disk."
    echo ""
    echo "Please identify your target disk from the list above (sdb = ~465 GB disk)"
    echo "Then edit this script and set TARGET_DISK=/dev/diskX manually."
    echo ""
    read -p "Enter target disk identifier (e.g. /dev/disk2): " TARGET_DISK
fi

echo ""
echo "Target disk selected: $TARGET_DISK"
echo ""

# ---- 2. Confirm ----
echo "WARNING: This will ERASE everything on $TARGET_DISK!"
read -p "Type 'YES' to continue: " CONFIRM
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
    # Try direct path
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
