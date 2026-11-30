---
description: "Lint one VFX recipe (<Name>.vfxrecipe.json) against the project's vfx-style profile (read-only) - per-rule PASS/FAIL/WARN/NOT_AVAILABLE rows for timing, HDR intensity, palette, textures, shader, budgets, capture conditions, recipe hash, spec match and capture v2. --golden takes a directory of <anchor id>/histogram.json files (or one anchor folder); it supplies anchors for the golden-histogram row. Without it, the profile golden.dir is used when set. A relative --style or --spec that does not exist from the current directory resolves under the authoring repo. It writes nothing and refuses --out; --json prints the rpg-factory.vfx-lint/1 result. Exit 1 = a FAIL, 3 = an input is missing or unreadable. e.g. /rpg-factory:vfx-lint --style vfx/style/house.md --recipe FireBurst.vfxrecipe.json"
disable-model-invocation: true
allowed-tools: Bash(python3 ${CLAUDE_PLUGIN_ROOT}/scripts/factory-cmd.py vfx-lint:*)
argument-hint: "[--json] --style <profile> --recipe <file> [--inspect <file>] [--stats <file>] [--spec <file>] [--golden <dir>]"
---
!`python3 ${CLAUDE_PLUGIN_ROOT}/scripts/factory-cmd.py vfx-lint "$ARGUMENTS"`

`--golden` takes a directory of anchor folders containing `histogram.json` (or a single anchor folder); the `golden-histogram` row needs an anchor and is `NOT_AVAILABLE` when none can be loaded. Example: `/rpg-factory:vfx-lint --json --style vfx/style/house.json --recipe FireBurst.vfxrecipe.json --stats Captures/stats.json --golden vfx/golden/fire-burst`.
