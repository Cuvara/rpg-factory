#!/usr/bin/env bash
# Project-local Unity compile fallback. PYTHON may name an explicit interpreter.
set -euo pipefail
SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
if [[ -n "${PYTHON:-}" ]]; then
    exec "$PYTHON" -B "$SCRIPT_DIR/unity-csc.py" "$@"
elif command -v python3 >/dev/null 2>&1; then
    exec python3 -B "$SCRIPT_DIR/unity-csc.py" "$@"
else
    exec python -B "$SCRIPT_DIR/unity-csc.py" "$@"
fi
