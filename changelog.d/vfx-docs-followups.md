### Added

- **VFX craft bar.** `skills/vfx-graph/references/critique.md` gains advisory Part B rows B17 (lines and light, not fills),
  B18 (no speckle noise inside shapes), B19 (many small varied events) and B20 (a light on every spark); B2 (no big flat
  saturated area) and B5 (sparks stretch with speed, fall and bounce) are extended. The rows and a short "The pixelfx bar"
  section in `skills/vfx/references/techniques.md` credit patch-gg/pixelfx (MIT, commit 5294518) and Sprite Fusion by Hugo
  Duprez (MIT).
- **`vfxcli review` documented.** `skills/vfx-graph/references/capture.md` describes the review kit: `--capture`,
  `--critique` and `--lint` are explicit (no auto-discovery), missing inputs give NOT_RUN panels, editor only.
- **Plan tests.** `tests/vfx-plan.test.sh` covers the printed editor-procedural command, `editor-procedural:<kind>` without
  a verb kind, a draft procedural row with no state, and reference approval records (uncommitted, unsigned, untrusted
  key, signed, git blocked, not a work tree).
- **Operating lessons.** `skills/factory-core/references/parallel-work.md` adds "Machine lock for parallel Unity runs"
  (a `mkdir` lock dir `<state dir>/pipeline/<plan>/unity-test.lock` with `holder.txt`, retry every 2 minutes, release by
  closing the editor PID) and "Machine resource rules" (cap background output, check free disk, stop a hung batchmode
  run by its PID 2 minutes after the work is done); `.claude/CLAUDE.md` Operating lessons points to them.

### Changed

- **`vfx_plan` procedural rows.** The plan prints the real command `python Tools~/vfxcli.py procedural --json '{args}'`
  with the verb kind from `editor_verb_kind` in `scripts/vfx/data/texture-sources.json` (distortion, sixway, `crack` as
  `cracks`), matching UnityVFX `Editor/Verbs/ProceduralVerb.cs`.
- **`vfx_plan` reference approval.** A reference with an approval record reaches DONE only when the record is committed
  and signed by a registered approver (the `artifact-trace` rule, called unchanged); otherwise NEEDS_APPROVAL with the
  reason. When git cannot run, the state stays DONE with an "unverified" evidence line. `vfx_plan` honours
  `RPG_FACTORY_REGISTRY` like `scripts/lib/context.py`.

### Fixed

- **`vfx_plan` unsettled procedural row.** A draft-spec procedural row that names no generator and has no default
  (state `None`) now counts as TODO in the textures step instead of letting the step read DONE.
- **`vfx_plan` unknown editor kind.** `editor-procedural:<kind>` for a kind without a verb generator is FAIL.
- **`vfx-asset-textures` editor-procedural kinds.** `editor-procedural:<kind>` for a kind without a verb generator
  is FAIL, as in `vfx_plan`. Only the kinds with an `editor_verb_kind` in `scripts/vfx/data/texture-sources.json`
  (`distortion`, `sixway`, `crack`) are editor-procedural kinds; every other kind has none.
