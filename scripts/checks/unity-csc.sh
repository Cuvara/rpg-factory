#!/usr/bin/env bash
# Project-local Unity compile fallback. PYTHON may name an explicit interpreter.
# Legacy Properties/Properties.Reflection asmdef aliases use only the selected
# Editor's Properties engine module; package and checkout ownership stay strict.
# Named package plugin dependencies require project-lock ownership and metadata.
# Legacy asmdef names (Unity.ugui), engine modules (UnityEngine.*Module) and asmdef
# versionDefines resolve from the locked packages, the owner's Bee metadata and the Editor.
set -euo pipefail
SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
if [[ -n "${PYTHON:-}" ]]; then
    exec "$PYTHON" -B "$SCRIPT_DIR/unity-csc.py" "$@"
elif command -v python3 >/dev/null 2>&1; then
    exec python3 -B "$SCRIPT_DIR/unity-csc.py" "$@"
else
    exec python -B "$SCRIPT_DIR/unity-csc.py" "$@"
fi
