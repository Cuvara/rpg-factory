### Fixed

- **Pipeline verdict.** A same-model task review recorded without `--fallback` while the paired reviewer is unavailable
  for the plan (`agents <plan> --down codex`, `RPG_FACTORY_AGENTS`, a missing binary) no longer blocks the gate as
  `reviewed by claude, cross-model review needs codex`. `verdict` records `fallback: <pair> unavailable` with
  `fallback_source: plan routing`, appends the reason to `--note` and prints one stderr line; the gate accepts it as a
  `SAME_MODEL (fallback: ...)` note. While the paired reviewer is available the review still blocks.
