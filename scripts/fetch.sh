#!/bin/bash
# Monara Linux - fetch upstream sources needed by the v0.2 build.
set -euo pipefail
cd "$(dirname "$0")/.."
source config
source scripts/lib.sh

mkdir -p "$SOURCES_DIR"

fetch_source "https://cdn.kernel.org/pub/linux/kernel/v6.x/linux-$LINUX_VERSION.tar.xz"
fetch_source "https://smarden.org/runit/runit-$RUNIT_VERSION.tar.gz"
fetch_source "https://github.com/limine-bootloader/limine/releases/download/v${LIMINE_VERSION}/limine-binary.tar.gz"
ensure_limine >/dev/null

info "Sources ready in $SOURCES_DIR"
