# Run report: vfx-showcase-effects

The first full run of the VFX production loop: a chain lightning through three players (ChainLightning) and a ground
slam impact (GroundSlamImpact), from style profile to recorded asset. Plan: `docs/plans/vfx-showcase-effects.json`.
Integration branch `feat/vfx/showcase-effects` in three repos (plugin `rpg-factory`, `unityvfx` and `authoring`); the
plugin integration QA ran at `7b07cc7` and the plugin integration QA verdict is recorded at `0f9b404`; base `main` (plugin),
`feat/skills/vfx-graph` (UnityVFX and game-authoring). Every figure below is copied from the pipeline state dir
`vfx-showcase-effects/` (lead reports, review and QA verdict files, model files, `chain-v2/`, `slam-v2/`, `research/`,
`pr-*.md`) and from `git log`; where a record is missing the text says NOT_AVAILABLE and names the record.

The run was done in two rounds. Round one (style-foundation, textures, effect-chain, effect-slam) built both effects
and passed every automated check. The owner then rejected both effects in the Play-mode review, and round two
(craft-knowledge, recipe-outputs, specs-v2, textures-v2, chain-v2, slam-v2, records) rebuilt them. The owner approved
the rebuilt effects on 2026-11-30.

## Outcome

- **style-foundation (authoring):** vfx-style profile `VFX-style-001` (realistic, assetgen style `realistic-pbr`), two
  vfx-direction and two vfx-spec artifacts, and `assetgen/project.json`; all draft. Three review FAILs (per-system HDR
  tiers against the one-tier lint, a crack decal alpha layout missing from the profile, a sprite mask from an
  unregistered second gen-run) were fixed before PASS at `510c4d2`.
- **textures (authoring):** 11 proposed gen-runs, one per texture of the two specs, plus the game-layer template
  `assetgen/templates/vfx-generate.json`. Run `ground-slam-dust-002` replaced a failed first attempt.
- **effect-chain, effect-slam (UnityVFX):** both effects built from recipes, wired into Showcase stations 1 and 3,
  captured twice with equal `alive.peak` (249 and 302), lint 19 PASS 0 FAIL. Rejected by the owner in Play mode.
- **craft-knowledge (plugin):** `critique.md` (graded rubric, replaces `vfxgraph-review.md`), `techniques.md`,
  recipe pitfalls, the graded self-critique step in the loop, `THIRD-PARTY.md`, 8 new cases in
  `tests/vfx-production.test.sh`.
- **recipe-outputs (UnityVFX):** new recipe outputs (strips, lit quad, lit mesh, six-way smoke, URP decal,
  distortion), procedural Library assets with generators, `VfxLightPulse` and `VfxImpulse`.
- **specs-v2, textures-v2 (authoring):** profile revision 2, direction and spec revision 2 for both effects, four new
  proposed gen-runs (`chain-lightning-bolt-strip-001`, `chain-lightning-scorch-001`, `ground-slam-flash-001`,
  `ground-slam-shockwave-001`).
- **chain-v2, slam-v2 (UnityVFX):** both effects rebuilt to spec revision 2. ChainLightning: 6 systems, alive peak
  432. GroundSlamImpact: 9 systems, capacity 232, alive peak 117.
- **records (authoring):** `VFX-asset-001` (ChainLightning) and `VFX-asset-002` (GroundSlamImpact), both draft; the
  first build is recorded as rejected history.
- **plugin-lessons:** not run here. The plan moved it into plan `vfx-production-v2` (commit `f6f0475`), which owns the
  lessons, this report and its backlog entries (task `flow`).

## Sessions and verdicts

All implementers and reviewers were Claude. Codex was unavailable for implementation and review (each model file records
`fallback: codex unavailable` or the kind rule), so every review is SAME_MODEL; textures-v2 records that Codex
(codex-cli 0.167.0) did answer the asset-gen prompt and image reviews although the pipeline recorded review and QA as
Claude. Task leads and verify sessions: Claude Opus 5.5, effort high (medium for records, textures-v2 and chain-v2 QA
rechecks). Implementers: claude-opus-5-5 high for design and heavy subtasks, claude-sonnet-5-5 high for standard
ones (per the lead reports).

| Task | Orca Run | Review | QA |
|---|---|---|---|
| style-foundation | run_d2d3ef1edecc | claude FAIL 17f33ca, FAIL f8dba5e, FAIL 46ea6ab, PASS 510c4d2 | PASS 510c4d2 |
| textures | run_93e66d3bfcac | claude PASS a997d9b; PASS e406859 (run lead delta recheck: owner approval commits only) | PASS a997d9b, PASS e406859 |
| effect-chain | run_60128985a7c5 | claude PASS 9650ad3 (SAME_MODEL) | PASS 9650ad3 |
| effect-slam | run_31fe78ae92b5 | claude PASS 7d2a7ee (SAME_MODEL) | PASS 7d2a7ee |
| craft-knowledge | run_4f618ba21bcd | claude PASS b8e7cfc, PASS 7e22a44 | PASS b8e7cfc, PASS 7e22a44 |
| recipe-outputs | run_c78a5e3035ef | claude PASS 50f357a, PASS de17400 | PASS 50f357a, PASS de17400 |
| specs-v2 | run_45addc50a219 | claude PASS 80f1bde | PASS 80f1bde |
| textures-v2 | run_35e2bf66b216 | claude PASS ea140f6; PASS e406859 (run lead delta recheck) | PASS ea140f6, PASS e406859 |
| chain-v2 | run_19dee2ee8f1c (after the restart; earlier lead run_96c80dd698d5 fenced) | claude PASS 348544e | BLOCKED (NEEDS_CONTEXT) by the verify session, then PASS 348544e recorded by the run lead (claude-opus-5-5 medium) |
| slam-v2 | run_c93c295e5ef2 | claude PASS 63a1360, PASS 9985208 | PASS 63a1360, PASS 9985208 |
| records | run_e44d6a8bc63e | claude FAIL 98cf24a, PASS 438eb1b | NOT_RUN 98cf24a, PASS 438eb1b |
| integration:plugin | NOT_AVAILABLE (no Orca run id in the record) | n/a | PASS 0f9b404 |
| integration:authoring | NOT_AVAILABLE (same) | n/a | PASS e406859 |
| integration:unityvfx | NOT_AVAILABLE (same) | n/a | PASS 9985208 |

Review findings that forced a fix round: style-foundation (three rounds, listed above), records (`98cf24a`: the chain
spec `checks` were objects, the kind schema needs strings, plus three minor findings; fixed in `438eb1b`), and
recipe-outputs (`50f357a`: `HitStop` on a disabled component froze `timeScale`; fixed by `ro-fix-1`). slam-v2 `63a1360`
had five non-blocking findings (stacked `VfxImpulse` shakes left the camera 7.4 cm off); all were fixed in `9985208`.

Factory-core: 52 of the 84 session specs in `specs/` name `rpg-factory:factory-core`. The seven craft-knowledge
specs (four implement, one lead, two verify) do not, which matches the run lead's note that those sessions never invoked
it. No record shows whether the other sessions actually loaded the skill; the specs only instruct it.

Session failures recorded: the style-foundation `profile` subtask on Orca `ctx_6639cc06f8c3` stopped on the weekly
usage limit with no files and was redone as an Agent-tool session (Opus); the chain-v2 task lead's terminal died and a
replacement lead continued (`resume-note.md`); a recipe-outputs verify dispatch on `6db741a` (`ctx_6550da30900f`) was
started by a scripting error and stopped without a verdict; Orca dispatch `ctx_64211f90e44e` of task textures stays
`retained`.

## Checks

Exact counts as recorded by the lead reports and verdict notes:

- effect-chain @9650ad3: `check_metas` 91 files, `check_recipes` 3 recipes, fast tier 18 PASS; two captures `alive.peak`
  249 and 249; vfx-lint 19 PASS, 0 WARN, 0 FAIL; EditMode 132/132, PlayMode 90/90.
- effect-slam @7d2a7ee: fast tier 18 PASS; captures 302 and 302; vfx-lint 19 PASS 0 FAIL; EditMode 132/132, PlayMode
  90/90.
- craft-knowledge: `tests/run-all.sh --affected --base feat/vfx/showcase-effects --within
  tests/skill-citations.test.sh,tests/skills-lint.sh,tests/vfx-production.test.sh -j 1` at `7e22a44`: 715 checks, 632
  passed, 0 failed, 83 skipped; `vfx-production` alone at `b8e7cfc`: 151 passed, 0 failed.
- recipe-outputs @de17400: fast tier 19 PASS, `check_recipes` 10 recipes; EditMode 169/169, PlayMode 143/143.
- style-foundation @510c4d2: fast tier 0 FAIL, artifact-quality PASS 35. textures-v2 @ea140f6: fast tier 5/5,
  artifact-quality 0 FAIL.
- chain-v2 @348544e: `check_metas` 149 files, `check_recipes` 10 recipes, fast tier 19 PASS; captures 432 and 432;
  vfx-lint 19 PASS, 0 FAIL; EditMode 169/169, PlayMode 153/153.
- slam-v2 @9985208: fast tier 19/19; captures 117 and 117 with 35 of 35 frames identical; vfx-lint 19 PASS, 0 FAIL;
  EditMode 171/171, PlayMode 181/181.
- records @438eb1b: artifact-lint 22 total, 22 passed, 0 failed; artifact-quality (vfx) PASS 49, FAIL 0, WARN 4,
  HUMAN_REQUIRED 2, NOT_AVAILABLE 0; `run-checks.py --repo authoring --tier fast` PASS 5; `asset-manifest` checked 0
  records (no evidence, not a pass).
- integration:plugin: `tests/run-all.sh --workspace-only --base origin/main` at `7b07cc7`: 24 checks, 21 passed, 2
  failed, 1 skipped. Both failures are FAIL_AT_BASE (skill line citation drift, 17 problems, same at `origin/main`;
  fact `migrator-tests-count`), listed in the plan `known_failing`.
- integration:authoring @e406859: `run-checks.py --repo authoring --tier fast` PASS 17; `assetgen lint` 44 PASS, 2 WARN,
  0 FAIL; approval rows report HUMAN_REQUIRED where no approver key was registered.
- integration:unityvfx @9985208: equals the slam-v2 candidate; the verify session ran the full UnityVFX checks at this
  SHA.

Cost: NOT_AVAILABLE (no token or cost records are kept by the pipeline)

## Owner review

- **2026-11-28:** the owner approved the style profile, directions, specs and first gen-runs in chat (effect-slam
  lead report: "owner approved in chat 2026-11-28"); the signed gen-run approval commits are the delta rechecked at
  `e406859`.
- **2026-11-29, first Play-mode review (effect-chain and effect-slam):** both effects passed every automated check
  (lint 19 PASS 0 FAIL, review PASS, QA PASS) and the owner rejected both as ugly. The recorded reason, quoted from
  `pr-plugin.md`: "the owner rejected both showcase effects in the Play-mode review ("both effects look very ugly")";
  the craft-knowledge task and the plan context state it was craft, not parameters. The plan context (`warm-shimmying-aho.md`)
  adds that capture hid defects Play mode showed (the 70-frame wait masked the missing contact-frame bolt, distortion
  0.18 tore the grid, stacked `VfxImpulse` shakes displaced the camera). The owner approved a rework (tasks
  craft-knowledge to slam-v2). No per-line owner notes exist in `owner-review/` (it holds only the Unity-MCP scripts
  used to open the Showcase): NOT_AVAILABLE for any longer verbatim reason.
- **2026-11-30, second Play-mode review (chain-v2, slam-v2):** the owner approved both effects as they stood ("toi duyet",
  Vietnamese for "I approve", per `records-note.md` and the chain-v2 QA note). For chain-v2 this approval waived the
  missing contact reference frame. The owner also chose to approve the revised profile, directions, specs and the four
  textures-v2 gen-runs together with this review, so chain-v2 and slam-v2 were built with proposed runs. Gate
  `vfx-visual-review` stays HUMAN_REQUIRED in the records; no vfx approval record exists (the vfx domain had no approver
  key then, registered later by plan vfx-production-v2 task `gates`).

## Limitations

Marker: **covered** = plan `vfx-production-v2` has a task for it (task id, from `docs/plans/vfx-production-v2.json`
on the plugin integration branch `feat/vfx/production-v2`); **open** = no task owns it.

- The contact reference video of ChainLightning (YouTube `R0A0rWljTm4`) was unobtainable, so chain-v2 QA was
  BLOCKED until the owner's approval (chain-v2 lead report). **covered:** references (stored frames).
- Critique grades were written by the builder's own line of sessions and `critique.json` had no schema and no check
  (craft-knowledge lead report; plan context). **covered:** gates (schema and check), flow (independent critic).
- Capture hides Play-mode defects (70-frame wait, distortion tearing, stacked shakes). **covered:** capture-v2;
  `VfxImpulse` stale state: runtime.
- Overdraw, draw calls and GPU ms are not measured; the records declare them at the spec budget ceiling (slam-v2 and
  records reports). **covered:** capture-v2, gates (perf lint rows).
- Procedural textures conflict with "approved gen-run only"; the vfx-asset schema allows only `AGEN-` ids in
  `spec.textures`, and `vfx-asset-textures` is WARN on both records (records report). **covered:** gates (texture rule,
  approver keys).
- AI textures failed as data maps (crack read as lightning) (plan context). **covered:** texgen, flow (asset-gen art
  only, data maps never through AI).
- Core vfx purposes default to the legacy `image-generate` template, whose rendered graph fails graph-lint; template
  form `graph-lint` of an `extends` file fails (textures lead report, out-of-scope findings 1 and 2). **covered:** flow.
- Agents must run `approve-record` and the signed commit themselves after the person's yes (owner rule 2026-11-28).
  **covered:** flow. The signed approval commits made task reviews STALE (pipeline). **covered:** pipeline-fixes.
- A terminal that dies leaves uncommitted work and needs a replacement-lead resume note (chain-v2 `resume-note.md`).
  **covered:** pipeline-fixes.
- `artifact-lint` misses array item types of the kind schema, and `asset-manifest.py` checks 0 records of
  `vfx/assets/*.md` (records report). **open.**
- `Documentation~/SHOWCASE.md` still describes the fixtures on stations 1 and 3 (all UnityVFX task reports).
  **covered:** review-kit.
- Spec deviations not yet recorded in the specs: ShockBand 512x128 against spec 512x256 and the 3:1 service size;
  one strip per segment and 6x12 CPU forks against spec 12x12 GPU forks; erosion by own alpha instead of the Noise
  textures (slam-v2, chain-v2, textures-v2 reports). **open** (authoring spec revision).
- Distortion offset is raw screen UV; the crack decal and distortion are barely visible at night; dust count is GPU-event
  fed and unreliable per capture (slam-v2 report). **open** (documented in AUTHORING.md).
- Strip outputs are `experimental` in VFX Graph 17.6 (recipe-outputs report). **open.**
- `Tests/Editor/ProceduralAssetTests.cs:438` writes `GenerateAll()` into the committed `Library/`;
  an EditMode run leaves transient folders that fail a concurrent `check_metas` (recipe-outputs report). **open.**
- `THIRD-PARTY.md` lacks a `LucaBiada/vfxagent` entry and has two lines over 120 columns (recipe-outputs and
  craft-knowledge reports). **open** unless craft-import closed it (not verified here).
- All reviews are SAME_MODEL; the pipeline recorded Codex as unavailable although codex-cli answered the asset-gen
  reviews (textures-v2 limitation 5). **open** (registry agent probe).
- `comfyui_9router` is flagged outdated (installed `5f415e31`, latest `5f0d863a`); unverified and not acted on
  (textures reports). **open.**
- Missing records: the integration QA verdict files carry no Orca run id and there is no lead report for them
  (NOT_AVAILABLE in the table above).

## Follow-ups

- Reference library in `game-authoring` with golden anchors: plan vfx-production-v2 tasks `references` and
  `pilot-records` (source: chain-v2 QA note). **covered.**
- Independent critic and the eight-step loop: task `flow` (source: plan context, decision of the owner). **covered.**
- Module library so effects are composed, not rewritten (recipes of 243-285 flat ops from ~700-line generators in the
  state dir): task `module-library` (source: plan context). **covered.**
- Client readiness (pin, Android Vulkan, gameplay trigger ids, `VfxPlayer` duration from meta): tasks `runtime`,
  `client-ready`, `pilot-specs` (source: plan context). **covered.**
- Spec revision 3 for the deviations above and the stale spec remark that the crack set is 1024 px (source: slam-v2
  and chain-v2 reports). **open.**
- Fix `artifact-lint` array item types and `asset-manifest` coverage of `.md` records (source: records report).
  **open.**
- Sandbox robustness (the "Scene Backup Detected" dialog, `runInBackground` rewriting `ProjectSettings`; source:
  `chain-v2/ProjectSettings.cl2-showcase.bak`): task `review-kit`. **covered.**
- The other open limitations above go to `docs/plans/backlog.md` (written by the run lead task `flow`, topic
  vfx-showcase-effects-followups).
