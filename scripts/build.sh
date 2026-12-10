#!/bin/bash
# Monara Linux - v0.2 build orchestrator.
set -euo pipefail
cd "$(dirname "$0")/.."
source config
source scripts/lib.sh

check_deps gcc make tar cpio gzip xz bc flex bison readelf strip depmod \
           pacman pacman-key wget curl

info "Profile: $PROFILE | CPU baseline: $CPU_BASELINE | Opt: $OPT_LEVEL"
ensure_limine >/dev/null

"$SCRIPTS_DIR/build-rootfs.sh"
"$SCRIPTS_DIR/build-kernel.sh"
"$SCRIPTS_DIR/build-initramfs.sh"

info ""
info "=== Build complete ==="
info "Profile: $PROFILE"
info "Rootfs:    $(du -sh "$ROOTFS_DIR" | cut -f1)"
info "Kernel:    $(ls -lh "$ISO_DIR/boot/vmlinuz-monara" | awk '{print $5}')"
info "Initramfs: $(ls -lh "$ISO_DIR/boot/initramfs.gz" | awk '{print $5}')"
info "Live:      $(ls -lh "$ISO_DIR/boot/initramfs-live.gz" | awk '{print $5}')"
info "Next: make iso"
