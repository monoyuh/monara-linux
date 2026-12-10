#!/bin/bash
# Monara Linux - build the trimmed kernel and install its modules.
set -euo pipefail
cd "$(dirname "$0")/.."
source config
source scripts/lib.sh

check_deps gcc make bc flex bison tar depmod

mkdir -p "$ISO_DIR/boot" "$CACHE_DIR/kernel-modules" "$ROOTFS_DIR/usr/lib/modules"

srcdir=$(extract_source "$SOURCES_DIR/linux-$LINUX_VERSION.tar.xz" "linux-$LINUX_VERSION")
cd "$srcdir"

bash "$CONFIGS_DIR/kernel/gen-config.sh" "$srcdir" "$srcdir/.config"

sed -i "s/^EXTRAVERSION =.*/EXTRAVERSION = -monara/" Makefile

info "Building Linux $LINUX_VERSION (this takes a while)"
run_make CC="gcc" HOSTCC="gcc" KCFLAGS="$KCFLAGS"

cp arch/x86/boot/bzImage "$ISO_DIR/boot/vmlinuz-monara"
cp System.map "$ISO_DIR/boot/System.map-monara"

info "Installing kernel modules"
rm -rf "$CACHE_DIR/kernel-modules"
run_make INSTALL_MOD_PATH="$CACHE_DIR/kernel-modules" modules_install
run_make INSTALL_MOD_PATH="$CACHE_DIR/kernel-modules" firmware_install 2>/dev/null || true

kernelver=$(make -s kernelrelease)
rm -rf "$ROOTFS_DIR/usr/lib/modules/$kernelver"
mkdir -p "$ROOTFS_DIR/usr/lib/modules"
cp -a "$CACHE_DIR/kernel-modules/lib/modules/$kernelver" "$ROOTFS_DIR/usr/lib/modules/"

cd "$MONARA_DIR"
rm -rf "$srcdir"

info "Kernel: $(ls -lh "$ISO_DIR/boot/vmlinuz-monara" | awk '{print $5}')"
