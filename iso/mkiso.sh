#!/bin/bash
# Monara Linux - build a hybrid BIOS/UEFI live ISO with Limine.
set -euo pipefail
cd "$(dirname "$0")/.."
source config
source scripts/lib.sh

check_deps xorriso

LIMINE_DIR=$(ensure_limine)
OUTPUT="$MONARA_DIR/monara-$DISTRO_VERSION.iso"

mkdir -p "$ISO_DIR/boot" "$ISO_DIR/EFI/BOOT"

for f in vmlinuz-monara initramfs.gz initramfs-live.gz; do
    [ -f "$ISO_DIR/boot/$f" ] || die "Missing $ISO_DIR/boot/$f; run make build first"
done

cp "$LIMINE_DIR/limine-bios-cd.bin" "$ISO_DIR/"
cp "$LIMINE_DIR/limine-bios.sys" "$ISO_DIR/boot/"
cp "$LIMINE_DIR/limine-uefi-cd.bin" "$ISO_DIR/"
cp "$LIMINE_DIR/BOOTX64.EFI" "$ISO_DIR/EFI/BOOT/" 2>/dev/null || true

cat > "$ISO_DIR/limine.conf" << 'LIMCFG'
# Monara Linux live ISO
timeout: 5
default_entry: 1
serial: yes
serial_baudrate: 115200

/Monara Linux (live)
    protocol: linux
    kernel_path: boot():/boot/vmlinuz-monara
    module_path: boot():/boot/initramfs-live.gz
    cmdline: root=live console=tty0 console=ttyS0,115200 loglevel=3 quiet

/Monara Linux (verbose)
    protocol: linux
    kernel_path: boot():/boot/vmlinuz-monara
    module_path: boot():/boot/initramfs-live.gz
    cmdline: root=live console=tty0 loglevel=7
LIMCFG

info "Building ISO"
rm -f "$OUTPUT"
xorriso -as mkisofs -R -r -J \
    -b limine-bios-cd.bin \
    -no-emul-boot -boot-load-size 4 -boot-info-table \
    --efi-boot limine-uefi-cd.bin \
    -efi-boot-part --efi-boot-image --protective-msdos-label \
    -volid MONARA -iso-level 3 \
    -output "$OUTPUT" \
    "$ISO_DIR"

"$LIMINE_DIR/limine" bios-install "$OUTPUT"

info ""
info "ISO: $OUTPUT ($(du -h "$OUTPUT" | cut -f1))"
info "Boot with: make run"
