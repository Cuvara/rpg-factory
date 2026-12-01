### Changed

- **VFX capture mirror.** The lint contract (`scripts/vfx/vfx_lint_rules.py` docstring) and
  `skills/vfx-graph/references/capture.md` now follow capture v2 of UnityVFX 5acbf99: every v2 field is optional, a
  measure the capture could not take is left out and its lint row is `NOT_AVAILABLE` (WARN when only some budgeted
  tiers lack it), per-tier overdraw is left out for six-way lit outputs, luminance is measured over the High still
  frames against `stage.png`, and `fringe` is left out when every lit pixel is core. The relaxed required lists,
  the camera `client` and the new mirror fields are in `docs/schemas/vfx-capture.schema.json`.
- **capture.md.** The status paragraph, camera row, inputs (`hit_time`, `sequences`, `tiers`), outputs, determinism
  limits and the "Capture v2" table move every item CAPTURE.md documents out of planned; only `vfxcli.py review` and
  Android GPU time stay planned.

### Added

- **Capture v2 evidence fields in the mirror.** `hit`, `stage`, `sequences[]` with `contact`, `play` (including
  `scrambled_blocks_max` and `scrambled_block_share_max`) and `bounds_coverage`, with the tear rule
  (`play.tear` = `scrambled_block_share_max > 0.25`) and the contact rule (`dropped` on the strong mask
  `|dY'| >= 64/255`). No lint row grades them: they are evidence for the critic and the owner's review.
