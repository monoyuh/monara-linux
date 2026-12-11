#!/bin/bash
# Monara Linux - build a small initramfs that only mounts the real root.
set -euo pipefail
cd "$(dirname "$0")/.."
source config
source scripts/lib.sh

check_deps cpio gzip depmod find readelf

initrd="$CACHE_DIR/initramfs"
rm -rf "$initrd"
mkdir -p "$initrd"/{bin,dev,etc,lib,lib64,newroot,proc,run,sbin,sys,usr/bin}

busybox=$(find "$ROOTFS_DIR/usr/bin" -maxdepth 1 -name busybox -type f 2>/dev/null | head -1)
[ -n "$busybox" ] || die "busybox missing from rootfs; build the rootfs first"

cp "$busybox" "$initrd/bin/busybox"
chmod +x "$initrd/bin/busybox"
ln -sf busybox "$initrd/bin/sh"
cp "$OVERLAY_DIR/init" "$initrd/init"
chmod +x "$initrd/init"
copy_runtime_libs "$busybox" "$initrd"

# Prefer real util-linux/kmod/coreutils binaries: their mount --move and
# switch_root behaviour is more dependable than the busybox applets.
for tool in mount switch_root blkid modprobe sed cat sleep; do
    src=$(find "$ROOTFS_DIR/usr/bin" "$ROOTFS_DIR/usr/sbin" "$ROOTFS_DIR/bin" "$ROOTFS_DIR/sbin" \
        -maxdepth 1 -name "$tool" -type f 2>/dev/null | head -1)
    if [ -n "$src" ]; then
        cp -L "$src" "$initrd/bin/$tool" 2>/dev/null || src=""
    fi
    if [ -n "$src" ]; then
        chmod +x "$initrd/bin/$tool"
        copy_runtime_libs "$src" "$initrd"
    else
        info "  using busybox applet for $tool"
        ln -sf busybox "$initrd/bin/$tool"
    fi
done

kernelver=$(basename "$(find "$ROOTFS_DIR/usr/lib/modules" -mindepth 1 -maxdepth 1 -type d | head -1)")
[ -n "$kernelver" ] || die "no kernel modules found; build the kernel first"

modroot="$ROOTFS_DIR/usr/lib/modules/$kernelver"
mkdir -p "$initrd/lib/modules/$kernelver"
while IFS= read -r module; do
    case "$module" in ''|'#'*) continue ;; esac
    found=$(find "$modroot" \( -name "$module.ko" -o -name "$module.ko.xz" -o -name "$module.ko.zst" \) 2>/dev/null | head -1)
    [ -n "$found" ] || { info "  note: $module is built in or absent"; continue; }
    rel=${found#"$modroot"/}
    mkdir -p "$initrd/lib/modules/$kernelver/$(dirname "$rel")"
    cp -a "$found" "$initrd/lib/modules/$kernelver/$rel"
done < "$INITRAMFS_MODULES_FILE"

depmod -b "$initrd" "$kernelver"

info "Packing initramfs"
rm -f "$ISO_DIR/boot/initramfs.gz"
mkdir -p "$ISO_DIR/boot"
( cd "$initrd" && find . -print0 | cpio -0 -o -H newc -R 0:0 ) | gzip -9 > "$ISO_DIR/boot/initramfs.gz"

info "Initramfs: $(ls -lh "$ISO_DIR/boot/initramfs.gz" | awk '{print $5}')"

# Keep the boot files in the live rootfs too, so monara-install can copy
# them onto an installed system.
mkdir -p "$ROOTFS_DIR/boot"
cp "$ISO_DIR/boot/vmlinuz-monara" "$ROOTFS_DIR/boot/"
cp "$ISO_DIR/boot/initramfs.gz" "$ROOTFS_DIR/boot/"

# The live ISO has no disk to switch_root into, so it carries a second
# initramfs that is the complete rootfs. Installed systems use the tiny one.
live="$CACHE_DIR/initramfs-live"
rm -rf "$live"
cp -a "$ROOTFS_DIR" "$live"
info "Packing live rootfs initramfs"
( cd "$live" && find . -print0 | cpio -0 -o -H newc -R 0:0 ) | gzip -9 > \
    "$ISO_DIR/boot/initramfs-live.gz"
rm -rf "$live"

info "Live initramfs: $(ls -lh "$ISO_DIR/boot/initramfs-live.gz" | awk '{print $5}')"
