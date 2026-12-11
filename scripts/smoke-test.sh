#!/bin/bash
# Monara Linux - boot the built ISO in QEMU and look for a live login.
set -euo pipefail
cd "$(dirname "$0")/.."
source config

check_deps() {
    local cmd
    for cmd in "$@"; do
        command -v "$cmd" >/dev/null 2>&1 || {
            echo "Missing dependency: $cmd" >&2
            exit 1
        }
    done
}
check_deps qemu-system-x86_64 timeout tee grep

ISO=$(ls -1 "$MONARA_DIR"/monara-*.iso 2>/dev/null | head -1)
[ -n "$ISO" ] || { echo "No ISO found; run make iso first" >&2; exit 1; }

LOG="$CACHE_DIR/smoke.log"
mkdir -p "$CACHE_DIR"
: > "$LOG"

set +e
timeout "${SMOKE_TIMEOUT:-120}" qemu-system-x86_64 \
    -cdrom "$ISO" \
    -m 2048M -smp 2 \
    -display none -serial stdio \
    -no-reboot 2>&1 | tee "$LOG"
set -e

fail=0
for pattern in 'Booting Monara Linux' 'Live mode' 'Stage 1' 'Stage 2'; do
    if ! grep -q "$pattern" "$LOG"; then
        echo "smoke test: missing '$pattern' in serial output" >&2
        fail=1
    fi
done

if [ "$fail" -ne 0 ]; then
    echo "smoke test FAILED (log: $LOG)" >&2
    exit 1
fi

echo "smoke test passed (log: $LOG)"
