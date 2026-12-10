#!/bin/bash
# Monara Linux - static checks that need no network or root.
set -euo pipefail
cd "$(dirname "$0")/.."

fail=0

check_syntax() {
    local file shell
    for file in "$@"; do
        shell=sh
        if head -n1 "$file" 2>/dev/null | grep -q 'bash'; then
            shell=bash
        fi
        if ! "$shell" -n "$file" 2>/dev/null; then
            echo "SYNTAX ERROR: $file ($shell)" >&2
            fail=1
        fi
    done
}

check_syntax \
    config \
    scripts/*.sh \
    iso/*.sh \
    configs/kernel/*.sh \
    rootfs-overlay/init \
    rootfs-overlay/etc/runit/[123] \
    rootfs-overlay/etc/runit/runsvdir/default/*/run \
    rootfs-overlay/usr/bin/monara-install

for profile in profiles/*.packages; do
    if [ ! -s "$profile" ]; then
        echo "EMPTY PROFILE: $profile" >&2
        fail=1
        continue
    fi
    duplicates=$(sed -e 's/#.*$//' -e '/^[[:space:]]*$/d' "$profile" | sort | uniq -d)
    if [ -n "$duplicates" ]; then
        echo "DUPLICATE PACKAGES in $profile: $duplicates" >&2
        fail=1
    fi
done

for file in rootfs-overlay/init rootfs-overlay/usr/bin/monara-install \
            rootfs-overlay/etc/runit/[123] \
            rootfs-overlay/etc/runit/runsvdir/default/*/run; do
    if [ ! -x "$file" ]; then
        echo "NOT EXECUTABLE: $file" >&2
        fail=1
    fi
done

if [ "$fail" -ne 0 ]; then
    echo "check failed" >&2
    exit 1
fi

echo "check passed"
