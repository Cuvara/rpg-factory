### Added

- **VFX critique schema and check.** `docs/schemas/vfx-critique.schema.json` defines `rpg-factory.vfx-critique/1`: rows
  with `id`, grade `PASS|WARN|FAIL|N/A|NOT_RUN`, evidence (frame or number), grader session, builder session and the
  references used. The new check `vfx-critique` in `scripts/checks/domains/vfx.py` finds the record `spec.critique`
  names (path and sha256) and FAILs when the grader is the builder, an A or B row is ungraded or has no evidence, or
  any row is FAIL. No critique is a WARN at draft and a FAIL past draft.
- **Procedural textures.** `vfx-asset-textures` accepts a texture from an approved `gen-run` or a procedural one: a
  provenance JSON with generator, version, params and SHA-256 that must match the file. A hash mismatch or missing
  provenance FAILs. The `vfx-asset` kind schema and `templates/vfx/vfx-asset.md` allow procedural texture ids.
- **VFX lint rows fed by capture v2 stats.** `scripts/vfx/vfx_lint_rules.py` gains `layer-count` (per tier),
  `value-structure` (core versus fringe luminance), `white-reserved`, `palette-values` (value bands, greys included),
  `brightness-area`, `budget-gpu-ms`, `budget-overdraw`, `tier-parity` and `golden-histogram` (luminance histogram
  distance to the golden anchors in `vfx/golden/`). The `vfx-style` profile schema gains `layer_count`,
  `value_structure`, `white_reserved`, `value_bands`, `brightness_area` and `perf_budgets`; the capture schema gains
  `luminance`, `colors`, `gpu_platform` and `quality_tiers`. `vfx-asset-style-lint` passes the recorded golden anchors
  folder through its re-lint. Fixtures and tests cover PASS and FAIL for each row.
- **Approver for `vfx` and `assetgen`.** The registry fragments register principal `CuongND` (ed25519 public key) as
  approver of both domains; `registry.json` is rebuilt.

### Fixed

- **Kind schema validation on array item types.** `scripts/checks/artifact-lint.py` now validates `spec` against the
  kind schema for every artifact shape, including asset records without acceptance or trace, so array item types are no
  longer skipped.
