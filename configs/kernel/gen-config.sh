#!/bin/bash
# Monara Linux - generate the daily-driver kernel configuration.
# Start from the upstream defconfig (broad hardware coverage as modules),
# then add what a modern userland needs and strip debug/tracing payload.
set -euo pipefail

KERNEL_DIR="$1"
OUTPUT="$2"

cd "$KERNEL_DIR"
make defconfig

enable()  { ./scripts/config --enable "$@"; }
disable() { ./scripts/config --disable "$@"; }
module_() { ./scripts/config --module "$@"; }

# Modules are what make a general-purpose kernel both small and usable.
enable CONFIG_MODULES
enable CONFIG_BLK_DEV_INITRD
enable CONFIG_RD_GZIP

# Containers, sandboxing and modern browsers require these.
enable CONFIG_CGROUPS
enable CONFIG_NAMESPACES
enable CONFIG_NET_NS
enable CONFIG_PID_NS
enable CONFIG_IPC_NS
enable CONFIG_UTS_NS
enable CONFIG_USER_NS
enable CONFIG_POSIX_MQUEUE

# Userland filesystems and block layers.
enable CONFIG_EXT4_FS
enable CONFIG_VFAT_FS
enable CONFIG_ISO9660_FS
enable CONFIG_FUSE_FS
enable CONFIG_OVERLAY_FS
enable CONFIG_BLK_DEV_LOOP
enable CONFIG_ZRAM
enable CONFIG_ZRAM_WRITEBACK
enable CONFIG_MD
enable CONFIG_DM_MIRROR

# Console and EFI (Limine hands off the EFI framebuffer to the kernel).
enable CONFIG_VT
enable CONFIG_VT_CONSOLE
enable CONFIG_SERIAL_8250
enable CONFIG_SERIAL_8250_CONSOLE
enable CONFIG_EFI
enable CONFIG_EFI_STUB
enable CONFIG_FB_EFI

# Graphics, audio and wireless are modules so they cost nothing unused.
module_ CONFIG_DRM_I915
module_ CONFIG_DRM_AMDGPU
module_ CONFIG_DRM_NOUVEAU
module_ CONFIG_DRM_VIRTIO_GPU
module_ CONFIG_SND_HDA_INTEL
module_ CONFIG_SND_USB_AUDIO
module_ CONFIG_CFG80211
enable CONFIG_WLAN

# Trim things that only help kernel developers.
disable CONFIG_KEYS
disable CONFIG_SYSTEM_TRUSTED_KEYRING
disable CONFIG_SYSTEM_BLACKLIST_KEYRING
disable CONFIG_SYSTEM_REVOCATION_LIST
disable CONFIG_DEBUG_INFO
disable CONFIG_DEBUG_INFO_BTF
disable CONFIG_FTRACE
disable CONFIG_TRACING
disable CONFIG_KCOV
disable CONFIG_GDB_SCRIPTS
disable CONFIG_BUG_ON_DATA_CORRUPTION
./scripts/config --set-str CONFIG_SYSTEM_TRUSTED_KEYS ""
./scripts/config --set-str CONFIG_SYSTEM_REVOCATION_KEYS ""
./scripts/config --set-val CONFIG_HZ 300

make olddefconfig
if [ "$(readlink -f .config)" != "$(readlink -f "$OUTPUT")" ]; then
    cp .config "$OUTPUT"
fi

echo "Kernel config generated: $OUTPUT"
wc -l "$OUTPUT"
