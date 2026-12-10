#!/bin/bash
# Deprecated: the source-everything path was replaced by the v0.2
# pacman-based build. This wrapper is kept for old scripts.
set -euo pipefail
cd "$(dirname "$0")/.."
echo "scripts/build-all.sh is deprecated; use scripts/build.sh" >&2
exec ./scripts/build.sh "$@"
