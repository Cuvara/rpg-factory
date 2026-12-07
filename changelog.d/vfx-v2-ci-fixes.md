### Fixed

- **VFX production test.** `tests/vfx-production.test.sh` validates the schemas with `jsonschema` on a shallow copy without the non-URL `$id`, so the old `RefResolver` API (Ubuntu system `python3-jsonschema`) no longer raises `RefResolutionError` on `#/$defs/...` refs; every schema assertion is kept.
- **VFX workflow test.** `tests/vfx-workflow.test.sh` matches the `editor-procedural:<kind>` check: the PASS case uses `distortion` (a kind with an editor verb) and `noise`, which has none, is a FAIL case asserting the reason. The check is unchanged.
