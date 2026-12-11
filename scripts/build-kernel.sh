#!/bin/bash
# Monara Linux - build the trimmed kernel and install its modules.
set -euo pipefail
cd "$(dirname "$0")/.."
source config
source scripts/lib.sh

check_deps gcc make bc flex bison tar depmod

mkdir -p "$ISO_DIR/boot" "$CACHE_DIR/kernel-modules" "$ROOTFS_DIR/usr/lib/modules"

srcdir="$CACHE_DIR/linux-$LINUX_VERSION"
if [ ! -f "$srcdir/Makefile" ]; then
    srcdir=$(extract_source "$SOURCES_DIR/linux-$LINUX_VERSION.tar.xz" "linux-$LINUX_VERSION")
fi
cd "$srcdir"

if [ ! -f "$srcdir/.config" ] || [ "$CONFIGS_DIR/kernel/gen-config.sh" -nt "$srcdir/.config" ]; then
    bash "$CONFIGS_DIR/kernel/gen-config.sh" "$srcdir" "$srcdir/.config"
fi

# Arch's OpenSSL has no ENGINE symbols; we never use PKCS#11 keys.
if grep -q 'pkcs11:", 7' certs/extract-cert.c; then
    sed -i 's/} else if (!strncmp(cert_src, "pkcs11:", 7)) {/} else if (0) {/' \
        certs/extract-cert.c
fi

# GCC 16 defaults to C23; the 16-bit realmode and EFI stub builds have no -std.
if ! grep -q '^REALMODE_CFLAGS += -std=gnu11' arch/x86/Makefile; then
    sed -i '/^REALMODE_CFLAGS += -Wno-address-of-packed-member/a REALMODE_CFLAGS += -std=gnu11' \
        arch/x86/Makefile
fi
for makefile in drivers/firmware/efi/libstub/Makefile \
                arch/x86/boot/compressed/Makefile; do
    if ! grep -q '^KBUILD_CFLAGS += -std=gnu11' "$makefile"; then
        sed -i '0,/^KBUILD_CFLAGS :=/s//KBUILD_CFLAGS += -std=gnu11\nKBUILD_CFLAGS :=/' \
            "$makefile"
    fi
done

sed -i "s/^EXTRAVERSION =.*/EXTRAVERSION = -monara/" Makefile

info "Building Linux $LINUX_VERSION (this takes a while)"
run_make CC="gcc" HOSTCC="gcc" \
    KCFLAGS="$KCFLAGS -std=gnu11 -Wno-error" \
    HOSTCFLAGS="-std=gnu11 -O2" \
    KCPPFLAGS="$KCPPFLAGS"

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

info "Kernel: $(ls -lh "$ISO_DIR/boot/vmlinuz-monara" | awk '{print $5}')"
