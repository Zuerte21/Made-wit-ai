#!/bin/bash

# macOS Tahoe Hackintosh Installer - Simplified for minimal Recovery
# Run from macOS Recovery Terminal

echo "============================================="
echo "  macOS Tahoe Hackintosh Installer"
echo "============================================="
echo ""

# ---- Step 1: Mount USB ----
echo "STEP 1: Mount USB FAT32 partition"
echo "Run these commands:"
echo ""
echo "  diskutil list"
echo "  # Find your SD card (~119 GB, look for 2 GB FAT32 partition)"
echo "  # Example: /dev/disk2s1, /dev/disk3s1, /dev/disk4s1"
echo ""
echo "  diskutil mount /dev/diskXs1"
echo "  # Replace X with your SD card disk number"
echo ""
read -p "Press Enter after mounting USB..."

USB_VOL="/Volumes/OPENCORE"
if [ ! -d "$USB_VOL" ]; then
    echo "ERROR: USB not mounted at $USB_VOL"
    exit 1
fi

echo "USB mounted at: $USB_VOL"
ls -la "$USB_VOL"
echo ""

# ---- Step 2: Erase target disk ----
echo "STEP 2: Erase target disk (sdb = ~465 GB)"
diskutil list
echo ""
read -p "Enter target disk identifier (e.g. /dev/disk2): " TARGET_DISK

echo "WARNING: This will ERASE everything on $TARGET_DISK!"
read -p "Type YES to continue: " CONFIRM
if [ "$CONFIRM" != "YES" ]; then
    exit 1
fi

diskutil eraseDisk APFS Tahoe GPT "$TARGET_DISK"
sleep 5

TAHOE_VOL="/Volumes/Tahoe"
echo "Target volume: $TAHOE_VOL"
echo ""

# ---- Step 3: Try to get installer ----
echo "STEP 3: Get macOS Tahoe installer"
echo ""
echo "OPTION A: Use graphical installer from Recovery menu"
echo "  1. Quit Terminal"
echo "  2. Select 'Reinstall macOS' from Recovery window"
echo "  3. Follow prompts, select 'Tahoe' volume"
echo "  4. After install, come back to Terminal for post-install"
echo ""
echo "OPTION B: Try softwareupdate if available"
if command -v softwareupdate >/dev/null 2>&1; then
    echo "softwareupdate IS available. Trying..."
    for ver in "26.7.3" "26.7" "26.6" "26.5" "26"; do
        softwareupdate --fetch-full-installer --full-installer-version "$ver" && break
    done
    
    if [ -x "/Applications/Install macOS Tahoe.app/Contents/Resources/startosinstall" ]; then
        echo "Installer ready. Running startosinstall..."
        "/Applications/Install macOS Tahoe.app/Contents/Resources/startosinstall" \
            --volume "$TAHOE_VOL" --agreetolicense --nointeraction --forcequitapps
    fi
else
    echo "softwareupdate NOT available in this Recovery."
    echo "Use OPTION A (Reinstall macOS from Recovery menu)."
fi

echo ""
echo "============================================="
echo "  POST-INSTALL (run after reboot from sdb)"
echo "============================================="
echo ""
echo "If installed via Option A, boot from sdb, then:"
echo ""
echo "1. Copy EFI from USB to sdb:"
echo "   diskutil mount /dev/disk0s1"
echo "   cp -r /Volumes/OPENCORE/EFI /Volumes/EFI/"
echo ""
echo "2. On desktop, run OCLP:"
echo "   - Build and Install OpenCore"
echo "   - Post-Install Root Patch"
echo ""
echo "Config is set to iMac15,1 for install, will switch to iMac14,4 post-install."
