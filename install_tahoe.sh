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

# ---- 4. Try to fetch full installer via softwareupdate (works in Recovery with internet) ----
echo "[4/6] Fetching full macOS Tahoe installer via softwareupdate..."
echo "This downloads ~18 GB from Apple. Requires internet."

# Check if we're in Recovery (softwareupdate --fetch-full-installer works there)
if command -v softwareupdate >/dev/null 2>&1; then
    echo "Running: softwareupdate --fetch-full-installer --full-installer-version 26.7.3"
    softwareupdate --fetch-full-installer --full-installer-version 26.7.3
    FETCH_RESULT=$?
    
    if [ $FETCH_RESULT -eq 0 ]; then
        echo "Installer downloaded to /Applications/Install macOS Tahoe.app"
        INSTALL_APP="/Applications/Install macOS Tahoe.app"
    else
        echo "softwareupdate failed (exit code $FETCH_RESULT). Will try pre-extracted app on USB."
        INSTALL_APP=""
    fi
else
    echo "softwareupdate not available. Will try pre-extracted app on USB."
    INSTALL_APP=""
fi

# Fallback: Look for pre-extracted app on USB
if [ -z "$INSTALL_APP" ] || [ ! -x "$INSTALL_APP/Contents/Resources/startosinstall" ]; then
    echo "[4b/6] Locating pre-extracted Install macOS Tahoe.app on USB..."
    USB_VOL="/Volumes/OPENCORE"
    INSTALL_APP="$USB_VOL/Install macOS Tahoe.app"
    
    if [ ! -x "$INSTALL_APP/Contents/Resources/startosinstall" ]; then
        echo "ERROR: No installer found!"
        echo "  - softwareupdate failed or not available"
        echo "  - No 'Install macOS Tahoe.app' on $USB_VOL"
        echo ""
        echo "Contents of $USB_VOL:"
        ls -la "$USB_VOL"
        exit 1
    fi
    echo "Found pre-extracted app on USB: $INSTALL_APP"
fi

STARTOSINSTALL="$INSTALL_APP/Contents/Resources/startosinstall"

# ---- 5. Run startosinstall ----
echo "[5/6] Running startosinstall to install macOS Tahoe..."
echo "This will take 20-40 minutes. Do not interrupt."

# Check SharedSupport.dmg exists
SHARED_SUPPORT="$INSTALL_APP/Contents/SharedSupport/SharedSupport.dmg"
if [ ! -f "$SHARED_SUPPORT" ]; then
    echo "ERROR: SharedSupport.dmg not found at $SHARED_SUPPORT"
    echo "The installer app may be incomplete."
    exit 1
fi

"$STARTOSINSTALL" \
    --volume "$TAHOE_VOL" \
    --agreetolicense \
    --nointeraction \
    --forcequitapps

echo ""
echo "============================================="
echo "  Install complete!"
echo "============================================="
echo ""
echo "Reboot your computer."
echo "If it doesn't boot from sdb, you may need to copy the EFI folder"
echo "from your USB installer to sdb's EFI partition."
