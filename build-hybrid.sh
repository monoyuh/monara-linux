#!/bin/bash
# Deprecated: use scripts/build.sh (or 'make build') instead.
set -euo pipefail
cd "$(dirname "$0")"
echo "build-hybrid.sh is deprecated; use scripts/build.sh" >&2
exec ./scripts/build.sh "$@"
