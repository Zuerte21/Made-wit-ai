#!/bin/bash

# macOS Tahoe Hackintosh Installer Script
# Run from macOS Recovery Terminal: bash /Volumes/OPENCORE/install_tahoe.sh

set -e

echo "============================================="
echo "  macOS Tahoe Hackintosh Installer"
echo "============================================="
echo ""

# ---- 0. Mount USB FAT32 partition (OPENCORE) ----
echo "[0/6] Finding and mounting USB installer partition..."
USB_VOL="/Volumes/OPENCORE"

# If already mounted, great
if [ -d "$USB_VOL" ]; then
    echo "USB already mounted at $USB_VOL"
else
    echo "USB not mounted. Searching all disks..."
    diskutil list
    echo ""
    
    # Strategy 1: Mount by label "OPENCORE"
    echo "Trying: diskutil mount OPENCORE"
    diskutil mount "OPENCORE" 2>/dev/null && USB_VOL="/Volumes/OPENCORE" && echo "Mounted by label"
    
    # Strategy 2: Search all disks for FAT32 partition with label OPENCORE
    if [ ! -d "$USB_VOL" ]; then
        echo "Searching all partitions for label OPENCORE..."
        for disk in /dev/disk1 /dev/disk2 /dev/disk3 /dev/disk4 /dev/disk5 /dev/disk6 /dev/disk7 /dev/disk8 /dev/disk9 /dev/disk10; do
            for part in 1 2 3 4; do
                PART="${disk}s${part}"
                if [ -b "$PART" ]; then
                    INFO=$(diskutil info "$PART" 2>/dev/null)
                    if echo "$INFO" | grep -q "OPENCORE"; then
                        echo "Found OPENCORE label on $PART, mounting..."
                        diskutil mount "$PART" 2>/dev/null && USB_VOL="/Volumes/OPENCORE" && break 2
                    fi
                fi
            done
        done
    fi
    
    # Strategy 3: Search for any FAT32/MS-DOS partition on ~119GB disk
    if [ ! -d "$USB_VOL" ]; then
        echo "Searching for FAT32 partition on ~119GB disk..."
        for disk in /dev/disk1 /dev/disk2 /dev/disk3 /dev/disk4 /dev/disk5 /dev/disk6 /dev/disk7 /dev/disk8 /dev/disk9 /dev/disk10; do
            INFO=$(diskutil info "$disk" 2>/dev/null | head -20)
            if echo "$INFO" | grep -q "119.*GB\|127.*GB\|128.*GB"; then
                echo "Found ~119GB disk: $disk"
                for part in 1 2 3 4; do
                    PART="${disk}s${part}"
                    if [ -b "$PART" ]; then
                        INFO=$(diskutil info "$PART" 2>/dev/null)
                        if echo "$INFO" | grep -qi "FAT32\|MS-DOS\|vfat"; then
                            echo "Found FAT32 partition: $PART, mounting..."
                            diskutil mount "$PART" 2>/dev/null && USB_VOL="/Volumes/OPENCORE" && break 2
                        fi
                    fi
                done
            fi
        done
    fi
    
    # Strategy 4: Just try mounting all partitions on all disks
    if [ ! -d "$USB_VOL" ]; then
        echo "Trying all partitions on all disks..."
        for disk in /dev/disk1 /dev/disk2 /dev/disk3 /dev/disk4 /dev/disk5 /dev/disk6 /dev/disk7 /dev/disk8 /dev/disk9 /dev/disk10; do
            for part in 1 2 3 4; do
                PART="${disk}s${part}"
                if [ -b "$PART" ]; then
                    diskutil mount "$PART" 2>/dev/null
                    if [ -d "/Volumes/OPENCORE" ]; then
                        USB_VOL="/Volumes/OPENCORE"
                        break 2
                    fi
                fi
            done
        done
    fi
    
    if [ ! -d "$USB_VOL" ]; then
        echo ""
        echo "============================================="
        echo "  USB NOT MOUNTED - MANUAL STEPS REQUIRED"
        echo "============================================="
        echo ""
        echo "Run these commands manually:"
        echo "  diskutil list"
        echo "  # Find your SD card (~119 GB, look for FAT32 partition)"
        echo "  diskutil mount /dev/diskXsY"
        echo "  # Replace X=SD card disk number, Y=partition number (usually 1)"
        echo ""
        echo "Then re-run: bash /Volumes/OPENCORE/install_tahoe.sh"
        echo ""
        exit 1
    fi
fi

echo "USB mounted at: $USB_VOL"
echo "Contents:"
ls -la "$USB_VOL"
echo ""

# ---- 1. Find the target disk (sdb equivalent) ----
echo "[1/6] Looking for target disk (~465 GB, blank)..."
TARGET_DISK=""

echo "Available disks:"
diskutil list
echo ""

for disk in /dev/disk2 /dev/disk3 /dev/disk4 /dev/disk5 /dev/disk6 /dev/disk7 /dev/disk8 /dev/disk9 /dev/disk10; do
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

# ---- 4. Try softwareupdate first (no USB needed) ----
echo "[4/6] Trying to fetch installer via softwareupdate..."
INSTALL_APP=""

if command -v softwareupdate >/dev/null 2>&1; then
    # Try multiple version strings
    for ver in "26.7.3" "26.7" "26.6" "26.5" "26"; do
        echo "Trying: softwareupdate --fetch-full-installer --full-installer-version $ver"
        softwareupdate --fetch-full-installer --full-installer-version "$ver" && {
            INSTALL_APP="/Applications/Install macOS Tahoe.app"
            break
        }
        echo "  Failed, trying next version..."
    done
fi

# ---- 5. Fallback: Use pre-extracted app on USB ----
if [ -z "$INSTALL_APP" ] || [ ! -x "$INSTALL_APP/Contents/Resources/startosinstall" ]; then
    echo "[5/6] softwareupdate failed. Using pre-extracted app on USB..."
    INSTALL_APP="$USB_VOL/Install macOS Tahoe.app"
    
    if [ ! -x "$INSTALL_APP/Contents/Resources/startosinstall" ]; then
        echo "ERROR: No installer found!"
        echo "  - softwareupdate failed for all versions"
        echo "  - No 'Install macOS Tahoe.app' on $USB_VOL"
        echo ""
        echo "Contents of $USB_VOL:"
        ls -la "$USB_VOL"
        echo ""
        echo "SOLUTION: On Linux, extract the full installer and copy to USB:"
        echo "  1. Download full InstallAssistant.pkg (18 GB)"
        echo "  2. Extract: bsdtar -xpf InstallAssistant.pkg"
        echo "  3. Then: cpio -id < Payload  (to get Install macOS Tahoe.app)"
        echo "  4. Copy 'Install macOS Tahoe.app' to USB OPENCORE partition"
        exit 1
    fi
    echo "Found pre-extracted app on USB: $INSTALL_APP"
fi

STARTOSINSTALL="$INSTALL_APP/Contents/Resources/startosinstall"

# ---- 6. Run startosinstall ----
echo "[6/6] Running startosinstall to install macOS Tahoe..."
echo "This will take 20-40 minutes. Do not interrupt."

SHARED_SUPPORT="$INSTALL_APP/Contents/SharedSupport/SharedSupport.dmg"
if [ ! -f "$SHARED_SUPPORT" ]; then
    echo "ERROR: SharedSupport.dmg not found at $SHARED_SUPPORT"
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
