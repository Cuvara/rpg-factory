#!/usr/bin/env bash
# Project-local reference resolution; fixtures never need Unity or a C# compiler.
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && { pwd -W 2>/dev/null || pwd; })"
exec "${PYTHON:-python3}" -B "$ROOT/tests/unity-csc.test.py"
