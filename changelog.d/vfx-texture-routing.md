### Added

- **Texture source ladder.** `scripts/vfx/data/texture-sources.json` (schema `rpg-factory.vfx-texture-sources/1`) is the canonical kind list: per kind its class (data, shape, organic, albedo), allowed sources and default texgen hint, editor bake or asset-gen purpose. Data kinds (noise, mask, erosion, ramp, height, normal, distortion, flow, sixway, crack) are procedural only; shape kinds are procedural first and a gen-run needs a recorded reason; organic kinds default to a gen-run and may be procedural; `albedo-variation` is a gen-run. `fire-flipbook` and `smoke-puff` list the texgen heat-sheet as a procedural candidate for the loop's divergent drafts. The one copy of the rule is `skills/vfx/references/production-loop.md`, section "Texture sources".
- **`vfx-asset-textures` enforces the ladder.** A data kind made by a gen-run is FAIL; a shape-kind gen-run without a `reason` is FAIL past draft and WARN in lenient states; a procedural texture must name a known generator (`texgen` with a version, or `editor-procedural:<kind>`); a texture without `kind` is a WARN in every state that names the ladder. Opt-in `RPG_FACTORY_VFX_REBUILD=1` re-runs texgen from the texspec named in the provenance and compares the SHA-256 (a mismatch is FAIL).
- **`vfx_plan.py` resolves spec texture rows.** The textures step reads each row through the kind table, prints the exact texgen command or asset-gen purpose, and reports NEEDS_APPROVAL only for gen-run rows; "no texture sources" names the ladder.
- **Spec, direction and asset templates.** The texture table gains the columns Kind, Source, Generator and Reason; the `vfx-asset` `textures[]` entry carries `kind` and `reason`.
- **vfx-style `capture.camera` accepts `client`** (offset (0, 10, -8), FOV 60), so a profile can name the client camera and a capture at camera `client` passes `capture-conditions`.
- Tests for each rule: data kind with a gen-run, shape gen-run without and with a reason, unknown generator, texspec rebuild SHA-256 mismatch, the camera `client` enum and the partial-tier overdraw WARN (overdraw removed from one tier only).

### Changed

- The vfx and asset-gen skills, `techniques.md`, `production-loop.md`, `docs/architecture/vfx-production.md` and the vfx and assetgen domain docs point at the ladder instead of sending noise or erosion masks to AI or listing `vfx-noise-tileable` as a texture route.
- `vfx-noise-tileable` is legacy: its description points at the ladder (noise is a data kind, always procedural); the purpose stays so existing gen-runs resolve and no other field changed.
- The `scripts/vfx/vfx_lint_rules.py` docstring says every capture v2 field is optional, and that fringe and the per-tier measures are required inside a quality pass.
