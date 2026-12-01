# Run report: vfx-graph-production

VFX Graph production: the `com.cuvara.vfx` package (repo UnityVFX) and the Factory workflow that reads a style profile,
generates textures, builds effects from recipes, captures and lints them, and hands them to a person for a Play-mode
review. Plan: `docs/plans/vfx-graph-production.json` (tier L, 14 tasks, repos `plugin` and `unityvfx`). Integration
branch `feat/skills/vfx-graph`, base `main` (plugin) and `main` (UnityVFX). The plugin side merged into `main` as PR #161
(`48180cd`, parent `1ecb2e8`, integration head `cb048b2`). UnityVFX stayed on its local branch `feat/skills/vfx-graph`
(head `9c1bdf5`, not pushed by any task, no tag).

Source records: the plan file and the pipeline state dir `vfx-graph-production/` (`*__lead-report.json`,
`*__review*.json`, `*__qa*.json`, `*__reviewer__*.model.json`, `*__implementer.model.json`, `reports/`), plus
`git log --merges` of this repo. This report was written after the run from those records; nothing was re-run.

Cost: NOT_AVAILABLE (no token or cost records are kept by the pipeline)

## Outcome

- **pkg-core** (unityvfx): the package core of `Documentation~/DESIGN.md`: runtime, editor build/apply/describe/inspect,
  recipe format and schemas, `import-texture`, deterministic capture, `Tools~/setup-sandbox.py` and the agent-owned
  `Sandbox~` project, CI scripts. A verify FAIL at `dffcf68` (graphs saved at resource version 0 were upgraded at every
  compile and converted gradient colours with `Color.linear`) was fixed in `d081f08` (`SanitizeGraph` before the first
  op, `resource_version` in `describe`). Differences from DESIGN.md are listed in `Documentation~/AUTHORING.md`
  (43 items).
- **assetgen-vfx-purposes** (plugin): purposes `vfx-flipbook`, `vfx-noise-tileable`, `vfx-trail`, `vfx-sprite`
  (handoff domain vfx, opaque black background) and the QA checks `png-flipbook-grid`, `png-black-background`,
  `qa.tileable.axis`. A medium finding at `62eb98e` (pooled border mean) was fixed in `eb77051`.
- **pkg-showcase** (unityvfx): the Showcase sample (four stations, six CC0 characters, lighting and camera presets,
  grid shader, overlay, 7 smoke tests), `THIRD-PARTY.md`, NuGet restore, capture-stage isolation fix.
- **repo-unityvfx** (plugin): `repos.unityvfx`, engineering repos, `unity-test` resource, no-worktree marker for
  `Sandbox~`, facts, known issues, `com.cuvara.vfx` in `factory-status`, `pin-plan` and `package-ready`.
- **vfx-engine** (plugin): the `vfx-style` profile format, the VFX Graph text adapter, `vfx_plan.py` (five-step planner),
  `vfx_style.py show|lint` (19 rules), the `vfx-production` suite.
- **vfx-style-kind** (plugin): artifact kind `vfx-style`, authoring module `authoring.vfx-style`, gate
  `vfx-visual-review`, modules `unityvfx.effects|library|samples`, checks for style, capture, lint and textures evidence,
  `engineering_event_ids` for the two showcase effects.
- **vfx-commands** (plugin): read-only verbs `vfx-plan` and `vfx-lint`; the `vfx-production` suite registered in
  `run-all`, `affected.py` and the Windows CI list.
- **skill-vfx-graph** (plugin): the tech skill `vfx-graph`, the vfx lead running the five-step loop with both human
  gates, three fixes to the planner, the capture schema and the asset template.
- **touchpoints** (plugin): every touchpoint of the new skill (factory-core, skill-contract, README, overview, routing
  scenarios and golden, dogfood, eval), `docs/architecture/vfx-production.md`, `NOKILL` word-bounded in
  `tests/pipeline.test.sh`, the plan-signal fix for gameplay stat words, the backlog topic
  `vfx-graph-production-followups`.
- **context-argv** (plugin): `factory-context --json` failed with WinError 206 on Windows for a large changed-file list
  (integration QA at `b5a544b`); `scripts/lib/context.py` now passes the routing input to `jq` on stdin; new case
  `large-paths` in `tests/routing.test.sh`.
- **sync-main** (plugin): merge of `origin/main` (`1ecb2e8`, 802 commits ahead) into the topic after PR #161 conflicted,
  14 conflict files resolved, three semantic breaks fixed (duplicate skill order, `context.py` line budget, workspace
  reader guard in `vfx_plan.py`).
- **ci-gpu** (unityvfx): the UnityVFX CI runner has no GPU and renders with Mesa llvmpipe, which reports compute
  support, so VFX Graph crashed the editor in `VFXManager::Update`. Fix: `GraphicsRequirement` guard with test category
  `GPU` and `CUVARA_VFX_SKIP_GPU_TESTS`, game-ci jobs run `-testCategory !GPU`, counts in the step summary.
- **lint-keywords** (plugin): the fallback schema validator (no `jsonschema` package, Windows CI) now enforces the draft
  2020-12 keywords the repo schemas use, with a guard case that fails when a schema uses an unsupported keyword.

## Sessions and verdicts

All implementers, task leads, reviewers and QA sessions ran on Claude (agents.json: Codex stops at the "Hooks need
review" trust prompt, which the owner had not trusted), so every review is SAME_MODEL and recorded as such. Task
leads: Claude Opus 5.5 for most tasks; `pkg-showcase` had a first lead Claude Fable 5.2 (`run_b36712b1ac0b`) and a second
lead Claude Opus 5.5. Review and QA models below are the `model` and `effort` fields of the review and QA records.
Orca Run is the task lead's run as named in its lead report; NOT_AVAILABLE where the report names none. The owner
revoked the plan-scoped Fable/Opus override on 2026-11-27; `pkg-core`, `assetgen-vfx-purposes` and `repo-unityvfx`
were implemented under it and keep their verdicts.

| Task | Orca Run | Review | QA |
|---|---|---|---|
| pkg-core | run_2792c58eb754 (first lead), run_01db9a5d1c2a (resumed lead) | FAIL dffcf68, PASS d081f08 (claude-opus-5-5 high) | PASS d081f08 (claude-opus-5-5 high) |
| assetgen-vfx-purposes | run_0f21f9fa9eec (resumed lead) | PASS 62eb98e, PASS eb77051 (claude-opus-5-5 high) | FAIL 62eb98e, PASS eb77051 (claude-opus-5-5 high) |
| pkg-showcase | run_b36712b1ac0b (first lead), run_e9d997f4aa3b | PASS 45b80fc (claude-opus-5-5 high) | PASS 45b80fc (claude-opus-5-5 high) |
| repo-unityvfx | run_91a9c2786195 | PASS 3544a57, PASS a37d78c (claude-opus-5-5 high) | FAIL 3544a57, PASS a37d78c (claude-opus-5-5 high) |
| vfx-engine | run_ba5e65d00b02 | PASS 5b563b8, FAIL af840c4, FAIL b39f8ff, PASS fdaddc8 (claude-opus-5-5 high) | FAIL 5b563b8, PASS fdaddc8 (claude-opus-5-5 high) |
| vfx-style-kind | run_a320343c0513 | PASS 1f6734f (claude-opus-5-5 high) | PASS 1f6734f (claude-opus-5-5 high) |
| vfx-commands | run_7c4850e41df1 | PASS 35a8eea, PASS 8088245 (claude-opus-5-5 medium) | FAIL 35a8eea, PASS 8088245 (claude-opus-5-5 medium) |
| skill-vfx-graph | run_a960ff88d5cc | PASS 3eb40c1 (claude-opus-5-5 high) | PASS 3eb40c1 (claude-opus-5-5 high) |
| touchpoints | run_f0bac1a3c496 | PASS 493694e (claude-opus-5-5 medium) | PASS 493694e (claude-opus-5-5 medium) |
| context-argv | run_6affd08d2135 | PASS 3e5a036, PASS e12b81b (claude-opus-5-5 medium) | FAIL 3e5a036, PASS e12b81b (claude-opus-5-5 medium) |
| sync-main | run_548655c3dab2 | PASS fc669a6, PASS fc172f3 (claude-opus-5-5 high) | FAIL fc669a6, PASS fc172f3 (claude-opus-5-5 high) |
| ci-gpu | run_6c8cd387f82f | PASS 9c1bdf5 (claude-opus-5-5 high) | PASS 9c1bdf5 (claude-opus-5-5 high) |
| lint-keywords | run_7ead2cea487e | FAIL 25b4c8d, PASS 17bad6e (claude-opus-5-5 medium) | PASS 17bad6e (claude-opus-5-5 medium) |
| integration:plugin | NOT_AVAILABLE (no lead report) | n/a | PASS b764458, PASS ed10355, PASS cb048b2 (claude-sonnet-5-5 high) |
| integration:unityvfx | NOT_AVAILABLE (no lead report) | n/a | PASS 45b80fc, PASS 9c1bdf5 (claude-sonnet-5-5 high) |

Notes on the table:

- Review verdicts at a SHA the QA later failed on stay PASS (review and QA are recorded separately). The vfx-engine
  review records at `af840c4` and `b39f8ff` are review FAILs; no QA record exists for those SHAs.
- Implementer models, from the lead reports: `pkg-core` Opus 5.5 high except `scaffold` (Sonnet 5.5); `pkg-showcase`
  Opus 5.5 high except `packaging-fallbacks` and `evidence-docs` (Sonnet 5.5 high); `vfx-engine` and `skill-vfx-graph`
  heavy subtasks Opus 5.5 high, light and standard subtasks Sonnet 5.5; `vfx-commands`, `touchpoints`, `context-argv`,
  `lint-keywords` Sonnet 5.5 high; `ci-gpu` `guard-package` Opus 5.5 high and the rest Sonnet 5.5 high; `sync-main`
  `docs` and fix subtasks Sonnet, `code` and `assetgen` Opus. The `*__implementer.model.json` records name only the agent
  (`claude`) and the owned paths, not a model; the model names come from the lead reports.
- The task `repo-unityvfx` and `touchpoints` QA were recorded again for a changed task fingerprint (same report, same
  SHA, no rerun); the `note` field of those records says so.
- A pkg-core report-path collision (`reports/pkg-core-verify-dffcf68.md`, written only by the first lead's stopped
  session `ctx_40b69fc5b29f`) was checked by the resumed lead: no verdict was read from that file.
- Planning was done in plan mode with scout and Plan agents instead of a dispatched planner worker (plan `goal`).

## Checks

Counts as recorded in the lead reports and the QA records; none re-run for this report.

| Check | Result |
|---|---|
| UnityVFX EditMode, all categories, at `45b80fc` and `9c1bdf5` | 129 total, 129 passed, 0 failed |
| UnityVFX PlayMode, all categories, at `45b80fc` and `9c1bdf5` | 89 total, 89 passed, 0 failed |
| UnityVFX `-testCategory !GPU` (CI argument), at `9c1bdf5` | EditMode 126/126, PlayMode 82/82, 0 failed |
| UnityVFX GPU category with `CUVARA_VFX_SKIP_GPU_TESTS=1` | PlayMode 7 ignored, EditMode 3 ignored, 0 failed |
| UnityVFX CI run 45982059029 (integration:unityvfx note) | green |
| UnityVFX repo scripts at `d081f08` (`check_metas`, `check_package_json`, `check_changelog`, `check_asmdefs`, `check_schemas`, `check_recipes`) | exit 0 |
| pkg-core capture of the fixture recipe, seed 1234, two captures | `alive.peak` 24 and 24, all 9 PNG hashes equal |
| `tests/assetgen.test.sh` at `eb77051` | 561 passed, 0 failed |
| `tests/vfx-production.test.sh` at `fdaddc8` | 125 passed, 0 failed |
| `tests/commands.test.sh` at `8088245` | 192 run, 192 passed, 0 failed |
| `tests/vfx-production.test.sh` and `tests/artifacts.test.sh` with `jsonschema` hidden, at `17bad6e` | 143/143 and 105/105 |
| lint-keywords tier at `17bad6e` | 529 passed, 0 failed, 185 skipped |
| context-argv tier at `e12b81b` | 596 checks, 594 passed, 0 failed, 2 skipped |
| sync-main tier at `fc172f3` | 719 checks, 716 passed, 1 failed (FAIL_AT_BASE: skill citations of go-backend and server-services against rpg-mmo-server `origin/develop`), 2 skipped |
| integration:plugin at `b764458` | workspace-only 24 checks: 23 passed, 0 failed, 1 skipped; affected 596: 594 passed, 0 failed, 2 skipped |
| integration:plugin at `ed10355` | workspace-only 24: 22 passed, 1 failed (FAIL_AT_BASE skill citations), 1 skipped |
| integration:plugin at `cb048b2` (final) | workspace-only 24: 22 passed, 1 failed (FAIL_AT_BASE citations), 1 skipped; affected against `origin/main` 703: 695 passed, 0 failed, 8 skipped; `jsonschema` hidden: vfx-production 143, artifacts 105 |

Per-task tier runs with failures that were not caused by the task: `pipeline.test.sh` slot-line `kill` refutes
(`NOKILL` matched `kill` in the checkout path `feat-skills-*`; fixed by `touchpoints`, word-bounded with a self-test),
`factory-context --json` WinError 206 (fixed by `context-argv`), and `parallel-policy.test.sh` portable paths at the
merge base (fixed at base tip `67566d5`). Not run: `vfxcli` batch mode (pkg-core: the session rules allow an editor
start only through `setup-sandbox.py`), the game-ci jobs before ci-gpu (no remote, no `UNITY_LICENSE` secret), and
`run-checks.py --repo unityvfx` (repo not registered at that time; registered by `repo-unityvfx`).

## Limitations

Each bullet names its source record; "open" means the described condition was still present when this report was
written, "closed" that a later task of this plan or the current tree shows it fixed, "not re-checked" that no check
was made.

- Same-model review only: Codex was unavailable for the whole plan (`agents.json`, hooks trust prompt). Every
  verdict above is Claude on Claude. Not applicable as a code defect; open as a process limit.
- `.vfx` bytes change on every build (Unity assigns new sub-asset file ids); determinism holds at the `describe` level
  only (pkg-core lead report). Open.
- `aliveParticleCount` refreshes every 60 frames, so alive counts of systems fed by GPU events are unreliable (pkg-core
  lead report). Open.
- Luminance in `stats.json` is measured after ACES tonemapping (pkg-core lead report). Open, documented.
- Frame-hash equality across runs is observed on one machine, not guaranteed across GPUs or drivers; character captures
  fall into two reproducible hash sets (pkg-showcase lead report, limitation 1). Open, documented in CAPTURE.md
  "Determinism".
- About 4 of some 50 `ScreenCapture` frames came out fully black and were retaken (pkg-showcase lead report). Open,
  cause not established.
- The GPU guard was not observed on a machine without a GPU, and the Linux and macOS paths of `setup-sandbox.py` and
  `ci_sandbox.py` were written but not run (pkg-core lead report); `ci-gpu` confirmed the guard locally only (ci-gpu
  lead report: "not yet confirmed on a real GPU-less runner"), but the integration note names CI run 45982059029
  green. Linux and macOS paths: not re-checked.
- `FixtureStation_HasAliveParticles_AfterItsTrigger` sees 0 alive particles in `-batchmode` (88/89), because no camera
  renders; the GPU category needs an editor that renders (ci-gpu lead report). Open, documented in `CI.md`.
- `apply` on an asset saved at resource version 0 and the `describe` warning on an out-of-date graph have no automated
  test (pkg-core lead report, finding 1). Not re-checked.
- `vfx-lint` prints a short summary without `--json`; a relative `--style` or `--spec` that does not exist from the cwd
  resolves under the authoring repo (vfx-commands lead report). Open (backlog line).
- `vfx_plan.py` classified "Make a fire burst" as NOT_VFX; fixed by `skill-vfx-graph` (fire-burst requests plan as
  VFX, `46134ef`). Closed.
- `tests/vfx-production.test.sh` was not registered in `run-all.sh`, `affected.py` or the Windows CI list until
  `vfx-commands` (vfx-engine lead report). Closed.
- Fixtures under `tests/fixtures/vfx` (vfx-spec, gen-run, vfx-asset) pass no artifact lint and no suite lints them
  (vfx-engine lead report). Open (backlog line).
- Profile numeric fields are not type-checked at resolve time (a bad value gives a lint FAIL row, exit 1, not exit 3);
  the plan `IN_PROGRESS` fixture uses the non-lifecycle status `in-review` (vfx-engine lead report;
  `tests/vfx-production.test.sh:712` still writes it). Open.
- Lint reads tier and element from recipe `meta.tags` because vfx-spec has no tier field (vfx-engine lead report). Open
  (backlog line).
- A fresh `vfx-asset` template fails `vfx-asset-style-lint` on its zero `blob_revision` placeholder;
  `vfx-asset-capture` passes on format alone when no `stats.json` is found; the relint uses the first linked vfx-spec;
  capture `characters: null` is untested because the artifact-lint mini validator cannot evaluate that `anyOf`
  (vfx-style-kind and skill-vfx-graph lead reports). Open (backlog lines).
- Fixture and test nits left open at verify: `tests/artifacts.test.sh:322` guard checks only for empty output (a crash
  after the per-keyword cases drops its PASS line without a FAIL; lint-keywords lead report); the line is still present.
  Open.
- `scripts/factory-pipeline.py:841` still passes `--argjson files` to `resolve.jq` through argv (context-argv lead
  report; owned paths only, small lists). Open, low.
- The sync-main verify used `--base feat/skills/vfx-graph`, not `origin/main` as the task acceptance names; CI on PR
  #161 was the breadth gate (sync-main lead report). Closed by the integration:plugin QA against `origin/main` at
  `cb048b2`.
- Skill citations of `skills/go-backend` and `skills/server-services` drift against rpg-mmo-server `origin/develop`
  (FAIL_AT_BASE in every integration QA and in sync-main). Not re-checked; needs a `skill-citations.py --fix` task.
- `tests/fixtures/assetgen/agserver.py` writes `ID.rc` in text mode (CRLF on Windows); worked around on the reader side
  in `tests/assetgen.test.sh`; `assetgen` is not in the Windows CI suite list (sync-main lead report). Not re-checked.
- `scripts/README.md` does not list `scripts/lib/routing_engine.py` (sync-main lead report). Not re-checked.
- `dogfood tech-vfx` and `evals/vfx-graph-effect` were syntax-checked only, not run live (touchpoints lead report).
  Open.

## Follow-ups

One bullet each, with its source record. `docs/plans/backlog.md` topic `vfx-graph-production-followups` already carries
ten of the plugin-side lines; the unityvfx-side and release lines below are the ones it does not (this plan does not
edit the backlog).

- Add `unityvfx` to the package-pins contract and the pin-bump repos once the owner tags UnityVFX and the client pins
  it (repo-unityvfx lead report). Open (UnityVFX is untagged).
- `tests/run-all.sh` loops `package-ready` over Netcode, UnityDots and UIToolkit only: add UnityVFX with
  `--first-release` semantics (repo-unityvfx lead report). Open (`tests/run-all.sh:1642` area, repo list not re-read).
- `scripts/factory-cmd.py:616` and `tests/commands.test.sh:320` still use `vfx/styles/`; the registered path is
  `vfx/style/` (touchpoints lead report). Open.
- `.github/scripts/check_package_json.py` does not check `files`, so the `Sandbox~` exclusion in `package.json` has no CI
  gate (pkg-showcase lead report). Open (no `files` check found in the script).
- Owner decisions before a public release: the Quaternius QAL site page against the CC0 archive licence, and the Rql
  DLLs under PolyForm Shield 1.0.0; both have fallbacks (placeholder mannequin, NuGet restore); `THIRD-PARTY.md` lists
  the 45 committed NuGet DLL licences (pkg-core and pkg-showcase lead reports). Open, owner decision.
- `Library/Grid/CuvaraVfxGrid.shader` lit pass is tagged `UniversalForward` without `UniversalGBuffer`: tag
  `UniversalForwardOnly` or document it (pkg-showcase lead report, non-blocking finding 1). Open.
- `Samples~/Showcase/Scripts/ShowcaseOverlay.cs` effect stepping, replay and time scale have no test; Station 1 caster
  is out of frame in `close` and `side` camera presets (pkg-showcase lead report, findings 2 and 3). Open.
- Add a test for `apply` and `describe` on an old-version asset (lower `m_ResourceVersion` through `SerializedObject`
  on a built scratch asset); fix the README cleanup sentence that says "while the editor is open"; confirm the brown
  band along each contact-sheet cell top edge is the intended backdrop (pkg-core lead report, findings 1 to 3). Open.
- `ci-gpu` low findings: two `CHANGELOG.md` bullets (`GraphicsRequirement`, assert script) could sit under
  Changed/Added instead of Fixed (ci-gpu lead report). Open, low.
- Confirm the ci-gpu guard on a real GPU-less runner after the push (ci-gpu lead report, limitation 1). Closed by CI run
  45982059029 (integration:unityvfx note).
- Re-run `skill-citations.py --fix` for `go-backend` and `server-services` in a separate task, right before a release
  gate (sync-main lead report). Not re-checked.
- Register `unity-mcp-cli` and `unity-mcp` `used_by` for `unity-client-tech` with Tools bullets; `touchpoints`
  registered both for `vfx-graph` (repo-unityvfx and touchpoints lead reports). Closed for `vfx-graph`; the
  `unity-client-tech` part is not re-checked.
- Findings of `assetgen-vfx-purposes`: `changelog.d/assetgen-vfx-purposes.md:9` wording "optionally per edge" reads as
  if per-edge grading is optional (assetgen-vfx-purposes lead report). Not re-checked, nit.
