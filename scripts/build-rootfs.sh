#!/bin/bash
# Monara Linux - build the target rootfs from Arch binary packages.
set -euo pipefail
cd "$(dirname "$0")/.."
source config
source scripts/lib.sh

check_deps pacman pacman-key gcc make tar

mkdir -p "$ROOTFS_DIR" "$ROOTFS_DIR/var/lib/pacman" "$CACHE_DIR/pacman-pkg" "$SOURCES_DIR"
# Arch's filesystem package owns /bin, /lib, /sbin and /usr (merged usr).
# Only create directories it does not provide.
for d in boot dev etc home mnt opt proc root run srv sys tmp var; do
    mkdir -p "$ROOTFS_DIR/$d"
done
chmod 1777 "$ROOTFS_DIR/tmp"

PACMAN_CONF="$CACHE_DIR/pacman-target.conf"
cp "$OVERLAY_DIR/etc/pacman.conf" "$PACMAN_CONF"

PACMAN=(pacman)
PACMAN_KEY=(pacman-key)
if [ "$(id -u)" -ne 0 ]; then
    PACMAN=(sudo pacman)
    PACMAN_KEY=(sudo pacman-key)
fi

KEYRING="$ROOTFS_DIR/etc/pacman.d/gnupg"
if [ ! -f "$KEYRING/trustdb.gpg" ]; then
    info "Initialising target pacman keyring"
    mkdir -p "$KEYRING"
    chmod 700 "$KEYRING"
    "${PACMAN_KEY[@]}" --gpgdir "$KEYRING" --init
    "${PACMAN_KEY[@]}" --gpgdir "$KEYRING" --populate archlinux
fi

mapfile -t PACKAGES < <(read_packages "$PACKAGES_FILE")
info "Installing profile '$PROFILE' (${#PACKAGES[@]} packages)"
"${PACMAN[@]}" \
    --root "$ROOTFS_DIR" \
    --dbpath "$ROOTFS_DIR/var/lib/pacman" \
    --config "$PACMAN_CONF" \
    --cachedir "$CACHE_DIR/pacman-pkg" \
    -Sy --needed --noconfirm "${PACKAGES[@]}"

# runit is not in the Arch repositories; build the small upstream release.
info "Building runit $RUNIT_VERSION"
srcdir=$(extract_source "$SOURCES_DIR/runit-$RUNIT_VERSION.tar.gz" "runit-$RUNIT_VERSION")
runit_src=$(find "$srcdir" -mindepth 1 -maxdepth 3 -type d -name "runit-$RUNIT_VERSION" | head -1)
[ -n "$runit_src" ] || die "Could not find runit source directory in $srcdir"
(
    cd "$runit_src"
    # runit 2.2.0 predates C99 prototypes; gcc defaults to C23 now.
    printf 'gcc -std=gnu89 -O2 -Wall\n' > src/conf-cc
    ./package/compile
    mkdir -p "$ROOTFS_DIR/usr/bin" "$ROOTFS_DIR/sbin"
    cp command/* "$ROOTFS_DIR/usr/bin/"
    ln -sf /usr/bin/runit "$ROOTFS_DIR/sbin/init"
)
rm -rf "$srcdir"

apply_overlay

chmod +x "$ROOTFS_DIR"/etc/runit/[123] 2>/dev/null || true
find "$ROOTFS_DIR/etc/runit/runsvdir/default" -name run -exec chmod +x {} + 2>/dev/null || true
chmod +x "$ROOTFS_DIR/init" "$ROOTFS_DIR/usr/bin/monara-install" 2>/dev/null || true

# Ensure a usable live account even if the shadow package layout differs.
grep -q '^root:' "$ROOTFS_DIR/etc/passwd" 2>/dev/null || \
    echo 'root:x:0:0:root:/root:/bin/bash' >> "$ROOTFS_DIR/etc/passwd"
# The live image logs in as root with no password. A non-zero last-change
# field avoids forcing an immediate password change on login.
sed -i 's/^root:.*/root::20000:0:99999:7:::/' "$ROOTFS_DIR/etc/shadow" 2>/dev/null || \
    echo 'root::20000:0:99999:7:::' > "$ROOTFS_DIR/etc/shadow"
grep -q '^root:' "$ROOTFS_DIR/etc/group" 2>/dev/null || \
    echo 'root:x:0:root' > "$ROOTFS_DIR/etc/group"
grep -q '^wheel:' "$ROOTFS_DIR/etc/group" 2>/dev/null || \
    echo 'wheel:x:10:root' >> "$ROOTFS_DIR/etc/group"
grep -q '^live:' "$ROOTFS_DIR/etc/passwd" 2>/dev/null || \
    echo 'live:x:1000:1000:Monara Live:/home/live:/bin/bash' >> "$ROOTFS_DIR/etc/passwd"
grep -q '^live:' "$ROOTFS_DIR/etc/shadow" 2>/dev/null || \
    echo 'live::20000:0:99999:7:::' >> "$ROOTFS_DIR/etc/shadow"
grep -q '^live:' "$ROOTFS_DIR/etc/group" 2>/dev/null || \
    echo 'live:x:1000:' >> "$ROOTFS_DIR/etc/group"
grep -qx 'ttyS0' "$ROOTFS_DIR/etc/securetty" 2>/dev/null || \
    echo 'ttyS0' >> "$ROOTFS_DIR/etc/securetty" 2>/dev/null || true
mkdir -p "$ROOTFS_DIR/home/live"
printf 'LANG=C.UTF-8\n' > "$ROOTFS_DIR/etc/locale.conf"

# Limine tools are kept in the installed system so monara-install can
# install the bootloader onto a disk without the live ISO's files.
limine_dir=$(ensure_limine)
mkdir -p "$ROOTFS_DIR/usr/share/limine"
cp "$limine_dir"/limine-bios.sys "$ROOTFS_DIR/usr/share/limine/" 2>/dev/null || true
cp "$limine_dir"/limine-uefi-cd.bin "$ROOTFS_DIR/usr/share/limine/" 2>/dev/null || true
cp "$limine_dir"/BOOTX64.EFI "$ROOTFS_DIR/usr/share/limine/" 2>/dev/null || true
cp "$limine_dir"/limine "$ROOTFS_DIR/usr/bin/limine" 2>/dev/null || true

# Drop only genuinely useless payload; keep man pages and locales.
rm -rf "$ROOTFS_DIR"/usr/share/{doc,gtk-doc,help,licenses,man,locale} 2>/dev/null || true
find "$ROOTFS_DIR/usr/lib" -type f \( -name '*.a' -o -name '*.la' \) -delete 2>/dev/null || true
strip_rootfs

info "Rootfs ready: $(du -sh "$ROOTFS_DIR" | cut -f1)"
