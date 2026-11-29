### Added

- **VFX craft knowledge.** `vfx-graph` gains `references/critique.md`, a graded PASS/WARN/FAIL rubric (A gameplay read,
  B craft, D VFX Graph) adapted from scenario-labs/skills with a VFX Graph 17.3 to 17.6 version note; `vfx` gains
  `references/techniques.md`, layered technique recipes per effect family and timing, each line citing its source;
  `recipe-format.md` lists recipe pitfalls from vfxagent and akiojin. `THIRD-PARTY.md` records the sources and their MIT
  licence. `tests/vfx-production.test.sh` checks the new files, their sources and the loop requirement.

### Changed

- **vfx and vfx-graph loop.** The engine leg must compare its capture with the reference frames named in the effect's
  `vfx-direction`, grade every `critique.md` line with the deciding frame or number and report the grades before the
  owner review; a FAIL in A or B goes back to the recipe, and "reads" alone is never a pass. The vfx lead hands over the
  reference frames, names layers, output types and timing beats in the direction, and shows the owner an effect only
  when no A or B line is FAIL or ungraded. A direction with no reference frame is NEEDS_CONTEXT.
- **vfxgraph-review.md.** Folded into `critique.md`, because a skill keeps at most 3 reference files.
