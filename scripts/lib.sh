#!/bin/bash
# Monara Linux - shared build helpers
# Sourced after config, so all path/version variables are available.

die() {
    echo "ERROR: $*" >&2
    exit 1
}

info() {
    echo "==> $*" >&2
}

check_deps() {
    local missing=0 cmd
    for cmd in "$@"; do
        if ! command -v "$cmd" >/dev/null 2>&1; then
            echo "Missing dependency: $cmd" >&2
            missing=1
        fi
    done
    [ "$missing" -eq 0 ] || die "Install the missing dependencies and try again"
}

fetch_source() {
    local url="$1"
    local dest="$SOURCES_DIR/$(basename "$url")"
    if [ ! -f "$dest" ]; then
        info "Fetching $url"
        wget -q --timeout=30 --tries=3 "$url" -O "$dest".part 2>/dev/null || \
        curl -fsSL --connect-timeout 30 --max-time 300 -o "$dest".part "$url" || \
        die "Failed to fetch $url"
        mv "$dest".part "$dest"
    fi
}

extract_source() {
    local archive="$1"
    local dirname="$2"
    local dest="$CACHE_DIR/$dirname"
    [ -f "$archive" ] || die "Missing source archive: $archive"
    rm -rf "$dest"
    mkdir -p "$dest"
    info "Extracting $(basename "$archive")"
    case "$archive" in
        *.tar.gz|*.tgz)  tar -xzf "$archive" -C "$dest" --strip-components=1 ;;
        *.tar.xz)        tar -xJf "$archive" -C "$dest" --strip-components=1 ;;
        *.tar.bz2)       tar -xjf "$archive" -C "$dest" --strip-components=1 ;;
        *.tar.zst)       tar -I zstd -xf "$archive" -C "$dest" --strip-components=1 ;;
        *)               die "Unknown archive format: $archive" ;;
    esac
    echo "$dest"
}

run_make() {
    make "$MAKEFLAGS" "$@" || die "make failed: $*"
}

is_elf() {
    [ "$(od -An -tx1 -N4 "$1" 2>/dev/null | tr -d ' \n')" = "7f454c46" ]
}

strip_rootfs() {
    info "Stripping ELF binaries in $ROOTFS_DIR"
    find "$ROOTFS_DIR" -type f -print0 | while IFS= read -r -d '' file; do
        if is_elf "$file"; then
            strip --strip-unneeded "$file" 2>/dev/null || true
        fi
    done
}

apply_overlay() {
    [ -d "$OVERLAY_DIR" ] || return 0
    info "Applying rootfs overlay"
    cp -a "$OVERLAY_DIR"/. "$ROOTFS_DIR"/
}

read_packages() {
    sed -e 's/#.*$//' -e '/^[[:space:]]*$/d' "$1" | tr -d '\r'
}

needed_libs() {
    readelf -d "$1" 2>/dev/null | sed -n 's/.*NEEDED.*\[\([^]]*\)\].*/\1/p'
}

find_lib_in_rootfs() {
    local name="$1" found
    found=$(find "$ROOTFS_DIR/lib" "$ROOTFS_DIR/usr/lib" "$ROOTFS_DIR/lib64" \
        -maxdepth 3 -name "$name" -type f 2>/dev/null | head -1)
    [ -n "$found" ] || found=$(find "$ROOTFS_DIR/lib" "$ROOTFS_DIR/usr/lib" "$ROOTFS_DIR/lib64" \
        -maxdepth 3 -name "$name" -type l 2>/dev/null | head -1)
    echo "$found"
}

copy_lib_tree() {
    local binary="$1" dest="$2" lib base src
    for lib in $(needed_libs "$binary"); do
        base=$(basename "$lib")
        [ -f "$dest/lib/$base" ] && continue
        src=$(find_lib_in_rootfs "$base")
        [ -n "$src" ] || { info "  warning: no rootfs copy of $base"; continue; }
        cp -L "$src" "$dest/lib/$base" 2>/dev/null || true
        cp -L "$src" "$dest/usr/lib/$base" 2>/dev/null || true
        copy_lib_tree "$src" "$dest"
    done
}

copy_runtime_libs() {
    local binary="$1" dest="$2"
    local interp interp_src

    mkdir -p "$dest/lib" "$dest/usr/lib" "$dest/lib64"

    interp=$(readelf -l "$binary" 2>/dev/null | \
        sed -n 's/.*interpreter: *\([^]]*\)].*/\1/p' | head -1)
    if [ -n "$interp" ]; then
        interp_src="$ROOTFS_DIR$interp"
        [ -f "$interp_src" ] || interp_src=$(find_lib_in_rootfs "$(basename "$interp")")
        if [ -n "$interp_src" ] && [ -f "$interp_src" ]; then
            cp -L "$interp_src" "$dest/lib/$(basename "$interp")" 2>/dev/null || true
            cp -L "$interp_src" "$dest/usr/lib/$(basename "$interp")" 2>/dev/null || true
            ln -sf "/lib/$(basename "$interp")" "$dest/lib64/$(basename "$interp")" 2>/dev/null || true
        fi
    fi

    copy_lib_tree "$binary" "$dest"
    [ -f "$ROOTFS_DIR/etc/ld.so.cache" ] && \
        cp "$ROOTFS_DIR/etc/ld.so.cache" "$dest/etc/ld.so.cache" 2>/dev/null || true
}

ensure_limine() {
    local url tar dest ver="${LIMINE_VERSION:-12.11.3}"
    dest="$CACHE_DIR/limine"
    if [ -f "$dest/limine-bios-cd.bin" ] && [ -f "$dest/limine-uefi-cd.bin" ] && \
       [ -x "$dest/limine" ]; then
        echo "$dest"
        return 0
    fi
    info "Downloading Limine v$ver"
    mkdir -p "$dest" "$SOURCES_DIR"
    url="https://github.com/limine-bootloader/limine/releases/download/v${ver}/limine-binary.tar.gz"
    tar="$SOURCES_DIR/limine-binary.tar.gz"
    if [ ! -f "$tar" ]; then
        fetch_source "$url"
    fi
    tar -xzf "$tar" -C "$dest" --strip-components=1 || die "Failed to extract Limine"
    ( cd "$dest" && make limine ) >/dev/null || die "Failed to build the Limine host tool"
    [ -f "$dest/limine-bios-cd.bin" ] || die "Limine archive has no BIOS stage"
    [ -x "$dest/limine" ] || die "Limine host tool missing"
    echo "$dest"
}
