# Backlog

Topics for the next plugin plans (base `main`). A topic leaves this file when a plan task covers it; the list
below says where each earlier topic went. Conventions: `docs/plans/README.md`.

When a topic becomes a plan task, its `checks` name the task's own suites or
`tests/run-all.sh --affected --base <task base> -j 2`, never a full `tests/run-all.sh`, and its acceptance never
requires a full run: the one full run of a batch is integration QA (`skills/delivery/references/delivery.md` section 10, "QA tiers").

## In plan

None.

## Open

### lead-load-followups

From plan lead-load (`docs/plans/lead-load/report.md`):

- `skills/delivery/references/delivery.md` is at 32214 of the 32768 bytes `tests/delivery-generic.test.sh` allows;
  the next policy change needs a split or a trim first.
- `dispatch --fix-round` accepts only 0-2: a fix round the run lead approves after a BLOCKED third FAIL has no form of
  its own and reuses `--fix-round 2` (board needed rounds 3 and 4).
- `tests/parallel-policy.test.sh` matches policy phrases per line, so a re-wrap of `delivery.md` breaks it (lead-policy
  spent its third FAIL on one).
- The plan has no per-task `orca_run`: the run lead found task-lead Runs by `orca orchestration run-list`.
- `dispatch --phase lead --resume` does not stop the old lead's session, Run and workers; closing the terminal is not
  enough (Orca respawned the old integrator-phase lead after a restart and it ran a conflicting verify).
- `delivery.md` section 6 shows `--sha <head>` with `--phase integrate`, and `dispatch_integrator` silently accepts
  `--sha`.
- `scripts/lib/pipeline_integrate.py`: the lock is keyed by repo key, not by integration checkout path; an rmtree error
  in lock cleanup changes the exit code.
- An aborted verify session left its run-all holding test slot 1 (the task lead stopped the PID by hand).

### drift-followups-nits

From plan drift-followups (`docs/plans/drift-followups/report.md`), review nits, none blocking:

- `skills/unity-package/references/packages.md`: the "Verified 2026-09-30" header predates the refreshed Deps rows;
  the UIToolkit Deps row omits its optional `com.unity.entities` 6.6.0 (`x-optionalDependencies`); the UIToolkit
  section says "CI, 5 check runs" but `ci.yml` on main also has a "Figma connector tests" job.
- `scripts/release-check.py` short body says "below GitHub's 125000-character limit" also for a section of exactly
  125000 characters ("not over" would be exact).

### test-flakes-followups

From plan test-flakes (`docs/plans/test-flakes/report.md`):

- The test_lab idle-host CPU assertion branch has not run on this host (busy during QA).

### test-speed-followups

From plan test-speed (`docs/plans/test-speed/report.md`):

- Full `tests/assetgen.test.sh` wall times before and after were never measured (every full run was killed for low
  memory); measure once on a quiet machine.

### core-style-v2

Bump the six core styles under `templates/assetgen/styles/` to structured v2 (`palette.colors`, `tone`, `canvas`),
and only after a game project has real derived values from `assetgen.py style derive`. Reason: the bump changes every
core style hash, so every existing run, anchor and rejection recorded against a core style drifts
(`assetgen.py drift` reports `older-version`: the bump moves the six core styles from version 1 to version 2, and the
version is checked before the hash).

### assetgen-run-followups

Left open by the plans assetgen-hybrid, assetgen-style and assetgen-batch (review notes and lead reports, none
blocking). Plan assetgen-followups covered the rest (see Covered); what remains:

- The local SDXL, IPAdapter and ControlNet paths of plan assetgen-hybrid have never run on the target hardware:
  the owner runs `docs/plans/assetgen-hybrid/e2e-local.md` on the RTX 5060.

### agent-runtime-quirks

Seen while running plan plugin-flow-2, not reproduced yet: Codex under PowerShell resolves `bash` to WSL instead of
Git Bash (CLAUDE.md "Operating lessons": Git Bash, never WSL). Find the cause; make dispatch detect or prevent it. The
unsubmitted start prompt of the same report is covered by `factory-pipeline.py nudge` (plan runtime-quirks).

### codex-subagent-model-enforce

`orca orchestration worker-start` and `orca agent launch` take no Codex `-c` override, so a Codex dispatch cannot set
`agents.default_subagent_model`; doctor only warns (`codex-subagents`). Ask Orca for a pass-through of agent CLI
config, or write the model into the session prompt as a hard rule, and re-check doctor's reach (project
`.codex/config.toml`, active Codex profile).

### plugin-flow-5-followups

Follow-ups and lows from plan plugin-flow-5 (`docs/plans/plugin-flow-5/report.md`):

- The integration QA verdict is not a clean pass on this host: `wire-parity` (Netcode `406a1b6` against server
  `633a792`) fails because the sibling repos drift. Reconcile Netcode and server before the next workspace gate.

### session-lows-followups

From plan session-lows (`docs/plans/session-lows/report.md`):

- The integration workspace check `registry paths exist in workspace` fails while the `game-authoring` checkout is
  on a branch without `assetgen/runs/` and `ui/requirements/` (seen in plans session-lows and small-lows, also on
  main): decide whether empty handoff directories belong in the authoring repo or the check should skip absent ones.

### small-lows-followups

From plan small-lows (`docs/plans/small-lows/report.md`):

- `find_workspace()` still reads the raw `RPG_FACTORY_WORKSPACE` value; the shell twin `rpgf_default_workspace`
  (`scripts/lib/workspace.sh`) was not reviewed for the drive spelling.
- Codex hook trust: the exact Codex plugin_id string is unconfirmed (both forms match); no test covers the
  task-worktree rows; `agents` from a task worktree resolves no checkout because the plan names the plugin path
  relative to the plan file.
- A lead-side pre-check that compares every `tests/parallel-policy.test.sh` mutation anchor against the old and new
  `delivery.md` would have saved two verify rounds in xs-in-plan.

### routing-chains-followups

From plan routing-chains (`docs/plans/routing-chains/report.md`):

- A dispatched `--within` QA command left the Python suites (`tests/model-policy.test.py`,
  `tests/subagent-policy.test.py`) to CI; check the `.py` suite selection in `tests/affected.py` or
  `factory-pipeline.py`.
- `model_policy.resolve_step`: a bare string of available agents is read as characters; with `avoid`, a chain with no
  in-scope entry of the other family reports SAME_MODEL "unavailable" while that family is up.
- `scripts/orca-wait.sh` prints no Context line; `status --json` has no context field; `cost` counts other plans'
  transcripts in the same checkouts and misses Claude Code's hashed long project-dir names.
- `review_pairing` is still read for unrouted fallbacks and named in the plan and subplan schemas;
  `docs/pipeline-cli.md` "validate" still names the Which model table; the delivery.md CI bullet lost "one matrix
  job per suite" and `--no-claude` for the size cap.
- Test nits in `tests/pipeline.test.sh`: a dead `^BLOCKED` alternative and a "one warning" case that does not count.

### vfx-graph-production-followups

From plan vfx-graph-production (task reports):

- Add `unityvfx` to the package-pins contract upstream and pin-bump repos once the owner tags UnityVFX and the client
  pins it.
- `tests/run-all.sh` loops package-ready over Netcode, UnityDots and UIToolkit only: add UnityVFX with
  `--first-release` semantics.
- `scripts/lib/context.py` passes the changed-file list as argv, so `factory-context --json` fails with WinError 206
  on a large branch diff on Windows.
- Fixtures under `tests/fixtures/vfx` (vfx-spec, the gen-run, vfx-asset) are not artifact-linted by any suite.
- `vfx_style.py` does not type-check numeric profile fields at resolve time (a bad value gives a lint FAIL row and
  exit 1, not exit 3).
- The vfx_plan IN_PROGRESS fixture uses the non-lifecycle status `in-review`.
- Lint reads tier and element from recipe `meta.tags` because vfx-spec has no tier field: decide whether vfx-spec
  gets one.
- `vfx-lint` resolves a relative `--style` or `--spec` that does not exist from the cwd under the authoring repo.
- `vfx-asset-capture` passes on format alone when no `stats.json` is found, and the relint uses the first linked
  vfx-spec only.
- A capture with `characters` null is untested because the artifact-lint mini validator cannot evaluate that anyOf.
- `scripts/factory-cmd.py` and `tests/commands.test.sh` still use `vfx/styles/`; the registered path is `vfx/style/`
  (report, Follow-ups).
- `.github/scripts/check_package_json.py` (UnityVFX) does not check `files`, so the `Sandbox~` exclusion has no CI gate.
- Owner decision before a public UnityVFX release: the Quaternius QAL page against the CC0 archive licence, and the
  Rql DLLs under PolyForm Shield 1.0.0.
- UnityVFX test and sample gaps: `apply` and `describe` on an old-version asset, `ShowcaseOverlay.cs` stepping and
  replay, the Station 1 caster out of frame in `close` and `side` presets, `Library/Grid/CuvaraVfxGrid.shader`
  `UniversalForwardOnly` tag.
- `skill-citations.py --fix` for `go-backend` and `server-services` (drift against rpg-mmo-server `develop`), in a
  separate task right before a release gate.
- `tests/fixtures/assetgen/agserver.py` writes `ID.rc` in text mode (CRLF on Windows); `assetgen` is not in the
  Windows CI suite list.
- `scripts/README.md` does not list `scripts/lib/routing_engine.py`; `scripts/factory-pipeline.py` still passes
  `--argjson files` to `resolve.jq` through argv.
- `dogfood tech-vfx` and `evals/vfx-graph-effect` were syntax-checked only, never run live.

### vfx-showcase-effects-followups

From plan vfx-showcase-effects (`docs/plans/vfx-showcase-effects/report.md`, Limitations and Follow-ups):

- `artifact-lint` misses array item types of the kind schema, and `asset-manifest.py` checks 0 records of
  `vfx/assets/*.md`.
- Spec revision 3 in game-authoring: record the deviations (ShockBand 512x128 against 512x256, one strip per segment
  and 6x12 CPU forks against 12x12 GPU forks, erosion by own alpha) and the stale remark that the crack set is
  1024 px.
- Distortion offset is raw screen UV; crack decal and distortion are barely visible at night; dust count is
  GPU-event fed and unreliable per capture (documented in UnityVFX AUTHORING.md).
- Strip outputs are `experimental` in VFX Graph 17.6.
- UnityVFX `Tests/Editor/ProceduralAssetTests.cs` writes `GenerateAll()` into the committed `Library/`; an EditMode
  run leaves transient folders that fail a concurrent `check_metas`.
- UnityVFX `THIRD-PARTY.md` lacks a `LucaBiada/vfxagent` entry and has two lines over 120 columns.
- All reviews were SAME_MODEL although codex-cli answered the asset-gen reviews: the registry agent probe recorded
  Codex as unavailable.
- `comfyui_9router` is flagged outdated (installed `5f415e31`, latest `5f0d863a`); unverified.
- The integration QA verdict files carry no Orca run id and have no lead report.

Covered by plan vfx-production-v2 (not open): the contact reference frames (task references), the independent critic
and the eight-step loop (flow), critique schema and check, perf lint rows and the procedural texture rule (gates,
capture-v2), the module library (module-library), client readiness (runtime, client-ready, pilot-specs), sandbox
robustness and SHOWCASE.md (review-kit), the data-map texture rule (texgen, flow), approve-record by the agent
(flow), signed-commit review staleness and replacement-lead resume notes (pipeline-fixes).

### process-guard-pid-liveness

From plan factory-fixes-1225 (`docs/plans/factory-fixes-1225/report.md`), pre-existing:

- `scripts/lib/rpgf_guard/process.py` flags `kill -9 <pid>; ps -p <pid> >/dev/null && echo alive || echo gone` as
  kill-by-pattern: the `ps` branch treats the redirect token `>/dev/null` as a name selector. A PID kill followed by a
  PID liveness check should stay silent (new case in `tests/git-guard.test.sh`).

### git-safety-kill-by-pattern

From plan factory-fixes-1225 (kill-pattern-advisory lead report):

- `skills/factory-core/references/git-safety.md` does not name the `kill-by-pattern` rule the guard advisory now
  names.
- `tests/installed-safety.sh` asserts the level only, so it passes against an installed copy that predates the
  advisory text change; the text is covered by `kill_reason_has` in `tests/git-guard.test.sh` only.

### report-path-followups

From plan factory-fixes-1225 (report-path lead report):

- `skills/delivery/references/delivery.md` (section 8/10 report path) still names only `docs/plans/<id>/report.md`;
  it should name `Documentation~/plans/<id>/report.md` for a Unity package repo.
- Unity package detection reads the root `package.json` `unity` field from the working tree, not the registry module
  kind.

### testlab-external-scratch-followups

From plan factory-fixes-1225 (testlab-external-scratch lead report):

- No live run against a real external stack host yet (unit tests with a fake remote only): run one external scenario.
- Players still reach Nakama over plaintext; only the readiness probe handles a TLS scratch Nakama.
- The refresh is a full additive tar copy (~44 MB) on every non-reused up; files deleted in `backend/deploy` stay in
  the copy.
- `tls/certs` is copied into the scratch copy (0700 root) and survives teardown.
- `testlab/README.md` section "External stack" still describes running `stack.sh` in `backend/deploy` and does not
  link `testlab/docs/EXTERNAL-STACK.md`.

### integrator-report-portable-paths

From plan factory-fixes-1225 (`docs/plans/factory-fixes-1225/report.md`), recurring (also plan s6-h5-testlab-g3-fixes):

- The integrator wrote the integration checkout and the plan file by absolute path into the run report (`Tree:` and
  the gate `Command:` line), and CI failed `tests/parallel-policy.test.sh` case portable-plans after the PR was open.
  The integrator spec or `templates/pipeline/integrator-report.md` should say "directory or file name only", and the
  integrator should run the portable-plans check (`scripts/lib/plan_paths.py` `machine_path_hit`) on the report
  before it commits.

### workspace-drift-1225

From plan gate-run-lead-files (`docs/plans/gate-run-lead-files/report.md`), accepted as FAIL_AT_BASE by the run lead:

- Skill line citations: 44 problems, 24 moved (server, client, netcode, uitoolkit drift); run
  `python3 -B scripts/checks/skill-citations.py --fix` and fix the remaining drifts by hand.
- Registry fact `migrator-tests-count`: registry says 15, the repo says 16; re-probe and update it.
- Registry path `UIToolkit/Documentation~/HYBRID-DATA-BINDING.md` (module `uitoolkit.runtime`) no longer exists; fix or
  remove it.

### delivery-run-lead-files-backlog

From plan gate-run-lead-files (`docs/plans/gate-run-lead-files/report.md`), review nit:

- `skills/delivery/references/delivery.md` section 4 ("Same-repo tasks that share owned paths") lists the plan file,
  its `report.md` and `backlog.md` as run lead files but not `docs/plans/backlog.md` by path, which `run_lead_files`
  and `docs/pipeline-cli.md` include; name it there.

### mvvm-rollout-followups

From plan mvvm-rollout (client PR Cuvara/IndieRPGMMOAdventure#200, plugin #188, bridge
Cuvara/penpot-uitoolkit-bridge#18; run report `docs/plans/mvvm-rollout/report.md` in each repo):

- The client csc harness falls back to the main checkout's `Library/ScriptAssemblies`, so assemblies of a removed
  package still resolve (it hid `3rd.IAP` after `com.gdk.3rd` was removed). Make the harness deny assemblies of
  removed packages, or drop the fallback for them.
- An asmdef-name grep in the client checks must accept names that start with a digit (`3rd.*`).
- A local csc pass does not compile embedded third-party test assemblies (`com.gdk.core` tests broke only in Unity
  CI); either compile them or say so in the QA report.
- Timing flakes in package testables run by the client 01-ci: uitoolkit
  `PrototypeRunnerTests.AfterDelayTriggerFiresOnItsOwn` ("Expected: \"Menu\" But was: \"Timer\""), netcode
  `TransportReceivePacingTests.AReceiveLoopContinuedOnTheFrameContext_ReadsTheBacklog(False)` ("Expected: 30 But was:
  31"). Both passed on a re-run of the failed jobs.
- A post-merge cleanup removed the UIToolkit integration worktree three times while the plan was still open; the gate
  then reports the topic missing or its fast checks STALE. The gate should treat a topic already merged into its
  base as done.
- The gate blocks a no-worktree repo that uses one linked worktree by owner decision (client
  `wt/client-mvvm-rollout`); it needs a recorded waiver form instead of a per-run owner waiver.
- `cleanup --after-merge` compares task and topic branches with the local base branch, so a stale local `main`
  reports merged branches as "not in main"; compare with `origin/<base>` after a fetch.
- A review verdict recorded by a task lead without the codex fallback blocked the gate as "cross-model review needs
  codex" while codex was off for the plan; the run lead re-recorded it. `verdict` should take the plan's routing
  (codex off) into account.
- Client follow-up for the next client plan: `com.frostbun` is still in the manifest `scopedRegistries`,
  `ProjectSettings/PackageManagerSettings.asset` and `CLAUDE.md` after the GameFoundation removal; `CurrencyHudPresenter`
  and `SessionStatusPresenter` still need the MVVM conversion.

### registry-path-uitoolkit-hybrid-binding

From plan factory-fixes-1226 (`docs/plans/factory-fixes-1226/report.md`), known failing at origin/main fb3b94a3:

- `registry paths exist in workspace` fails: `uitoolkit.runtime: missing path
  UIToolkit/Documentation~/HYBRID-DATA-BINDING.md`. Verify the current UIToolkit docs layout and refresh the
  registry fragment, then rebuild `registry.json`.

### orca-commands-prose-false-positive

From plan factory-fixes-1226, known failing at origin/main fb3b94a3:

- `orca commands cited in parallel-work.md exist in orca --help` fails with `MISSING orca is`: the prose "orca is
  NOT_AVAILABLE" in `docs/pipeline-cli.md` is read as an orca command. Reword the prose or teach
  `tests/orca-commands.test.sh` to skip it.

### fact-migrator-tests-count

From plan factory-fixes-1226, known failing at origin/main fb3b94a3:

- `registry facts re-probed in the repos` fails: `migrator-tests-count: registry says '15', repo says '16'`. Re-probe
  the server repo and update the fact.

### skill-citations-drift-1226

From plan factory-fixes-1226, known failing at origin/main fb3b94a3:

- `skill line citations point at their symbols` reports 14 problems and 6 moved citations in the client-integration,
  ui-toolkit-screen, unity-client-tech, go-backend and server-realtime skills (client `develop` refactors). Run
  `python3 -B scripts/checks/skill-citations.py --fix` and fix the rest by hand; check the client's open PRs first.

### gate-pr-base-ref

From plan factory-fixes-1226:

- `factory-pipeline.py gate` prints `gh pr create --base origin/main`; `gh pr create --base` takes a branch name
  (`main`). Print the plan base without the remote prefix.

## Covered

- **release-notes-limit-followups** (pointer wording between budget and limit, summary-cut test, README line):
  shipped in plan drift-followups (`changelog.d/release-notes-followups.md`).

- **routing-chains** (owner request 2026-11-30: dev-flow step-chain routing with fallbacks, fix rounds, lead context
  handoff, prices and cost): shipped in plan routing-chains (`changelog.d/routing-chains-core.md`,
  `changelog.d/routing-chains-dispatch.md`, `changelog.d/routing-chains-handoff.md`,
  `changelog.d/routing-chains-policy.md`).

- **small-lows** (session-lows review nits, Codex hook trust detection in `agents`, a tier XS task inside a
  multi-task plan, the workspace env drive spelling): shipped in plan small-lows (`changelog.d/small-lows-trust.md`,
  `changelog.d/small-lows-xs.md`, `changelog.d/small-lows-gitc.md`).

- **session-lows** (a verify run left holding its test slot, stalled and silent workers, plain `tier` line count,
  the base health line in the lead spec, the Codex runner name, the style lock dollar word, five suites run-all never
  ran): shipped in plan session-lows (`changelog.d/session-lows-dispatch.md`, `changelog.d/session-lows-tier.md`,
  `changelog.d/session-lows-defaults.md`, `changelog.d/session-lows-suites.md`).

- **flow-lows-2** (Orca lineage wait, cleanup order, concise worker rows, plan-edit and validate lows, the
  `pipeline_route.py` case map, the follow-up worker lesson, the reader guard selection; `plan_branch` was already
  fixed by `Lineage.owns`): shipped in plan flow-lows-2 (`changelog.d/flow-lows-2-orca.md`,
  `changelog.d/flow-lows-2-plan.md`, `changelog.d/flow-lows-2-guard.md`).

- **pipeline-lows** (status fields, pipeline CLI docs, dispatch and gate lows of plugin-flow-5-followups,
  policy-followups-leftovers, workflow-slim-followups and qa-reach-followups-2): shipped in plan pipeline-lows
  (`changelog.d/pipeline-lows-status.md`, `changelog.d/pipeline-lows-dispatch.md`).

- **qa-reach-followups** (qa-reach-followups except the reader-guard selection note, external-path-dollar,
  generic-explorer-name): shipped in plan qa-reach-followups (`changelog.d/qa-reach-followups-pipeline.md`,
  `changelog.d/qa-reach-followups-ci.md`, `changelog.d/external-path-dollar.md`, `changelog.d/generic-explorer-name.md`).

- **qa-reach** (pipeline-speed-followups except the reader-guard selection note; the case reach item of
  test-speed-followups): shipped in plan qa-reach (`changelog.d/qa-reach-slot-progress.md`,
  `changelog.d/qa-reach-lows.md`, `changelog.d/qa-reach-cases.md`).

- **pipeline-speed** (the pipeline start cost and the re-QA scope of test-speed-followups; run-lows-followups; the
  reader guard, guard-script spec text, `extra_model_paths.yaml`, `file:` URL host and `cd x && git -C` items of
  test-flakes-followups): shipped in plan pipeline-speed (`changelog.d/pipeline-speed.md`,
  `changelog.d/pipeline-speed-reader-guard.md`, `changelog.d/pipeline-speed-path-gaps.md`,
  `changelog.d/pipeline-speed-model-hashes.md`).

- **qa-guards** (the scoped-QA enforcement gap, the netcode prune mapping and the doctor near-duplicate of
  test-flakes-followups; the model-hash cache writer of assetgen-run-followups): shipped in plan qa-guards
  (`changelog.d/qa-guards-within.md`, `changelog.d/qa-guards-model-hashes.md`, `changelog.d/qa-guards-doctor.md`).

- **external-path-uri**, the start-prompt item of **agent-runtime-quirks** and the environment note of
  **assetgen-run-followups**: shipped in plan runtime-quirks (task external-path-uri,
  `changelog.d/external-path-uri.md`: `file:` URIs and environment-variable paths are refused in external sources;
  tasks launch-note-file and stuck-prompt-nudge, `changelog.d/launch-note-file.md` and
  `changelog.d/stuck-prompt-nudge.md`: launch notes travel through the spec file, `factory-pipeline.py nudge` finds
  and submits stuck start prompts; task quirks-docs, `changelog.d/runtime-quirks-docs.md`). Evidence for the
  environment note: the check "registry paths exist in workspace" was fixed by 6b1ba64 "shell callers convert the
  registry workspace default"; every recorded failure ran on a tree without it, and task QA in Orca terminals passes
  since.

- **test-flakes** (load-sensitive flakes of netcode-headless, routing, test_lab and orca-wait; the orca-wait INT
  skip; slot message, netcode prune order, doctor setup faults, scripts README conventions; MACHINE_PATH file: URLs,
  relative git -C english-only scope, the facts LFS note): shipped in plan test-flakes (`changelog.d/test-flakes-load.md`,
  `changelog.d/test-flakes-runall-doctor.md`, `changelog.d/test-flakes-guard-paths.md`).

- **test-speed** (owner request 2026-11-18; the checks-contain-suites item of workflow-slim-followups, the
  low-memory lesson of path-audit-followups): shipped in plan test-speed (`changelog.d/test-speed-runall.md`,
  `changelog.d/test-speed-policy.md`, `changelog.d/test-speed-pipeline.md`, `changelog.d/test-speed-assetgen.md`).

- **run-lows** (flow-lows-followups; the root_default, slot_holders, status-on-QA-FAIL and frontmatter items of
  plugin-flow-5-followups; the cleanup, dead slot, run-all log and git timeout items of path-audit-followups; the
  status foreign worktree item of workflow-slim-followups; most `model_scope_widen` lows): shipped in plan run-lows
  (`changelog.d/run-lows-paths.md`, `changelog.d/run-lows-evidence.md`, `changelog.d/run-lows-pipeline.md`).

- **review-base-topic** and **run-all-orphan-after-reap**: shipped in plan assetgen-followups (task topic-start-base,
  `changelog.d/topic-start-base.md`: a task whose deps are all integrated starts from the topic and gets no stack
  record; task run-all-result-record, `changelog.d/run-all-result-record.md`: the run-all result record,
  `--last-result`, duplicate-run detection and the `parallel-work.md` lesson).

- **assetgen-run-followups** (engine, hybrid templates, comfy-desktop-setup, batch, style report and docs notes):
  shipped in plan assetgen-followups (tasks engine-notes, batch-report-notes and followup-docs;
  `changelog.d/assetgen-engine-notes.md`, `changelog.d/assetgen-batch-report-notes.md`,
  `changelog.d/assetgen-followup-docs.md`: comfy-desktop-setup ends with saving `hardware-profile.json`, the
  architecture doc states the tech skill count); the owner's local e2e run and the missing
  model-hash cache writer stay under assetgen-run-followups in Open (the environment note moved to the
  runtime-quirks entry above).

- **delivery.md headroom** (plan-edit-followups, workflow-slim-followups), the `tests/README.md` QA tiers restatement
  and four plugin-flow-5-followups lows (hook-perf `.new`, gitcfg re-snapshot, netcode-headless evidence, `/mnt/`
  segment in `plan_paths.py`): shipped in plan flow-lows (`changelog.d/flow-lows.md`, delivery.md at 31497 bytes);
  the lows moved to flow-lows-followups.

- **plan-edit-verb**, **plan-edit-commit-guard** and **run-lead-waiter-reaped**: shipped in plan plan-edit
  (`changelog.d/plan-edit-verb.md`, the waiter lesson in `skills/factory-core/references/parallel-work.md`); the lows
  moved to plan-edit-followups.

- **policy-followups-leftovers, the two owner decisions of 2026-11-17**: shipped in plan owner-policy
  (`changelog.d/owner-policy-scope-widen.md`, `changelog.d/owner-policy-english-scope.md`); the lows stay in
  policy-followups-leftovers.

- **repo-path-audit**: shipped in plan path-audit (`changelog.d/path-audit-pattern.md`,
  `changelog.d/path-audit-check.md`, `changelog.d/path-audit-affected.md`); the lows moved to path-audit-followups.

- **language-policy-followups**: shipped in plan policy-followups (`changelog.d/policy-file-guard-allowlist.md`,
  `changelog.d/policy-git-guard-lows.md`, `changelog.d/policy-language-line.md`, `changelog.d/policy-pipeline-orca.md`);
  the two owner decisions and the low findings moved to policy-followups-leftovers.

- **affected-selection-followups**: shipped in plan affected-followups (`changelog.d/affected-rpgf-guard.md`); the
  two-hop `workspace.sh` callers stay accepted (they run in a full run).

- **workspace-leftovers-followups**: shipped in plan leftovers-followups
  (`changelog.d/leftovers-gate-allowlist-case.md`, `changelog.d/leftovers-affected-syspath.md`,
  `changelog.d/leftovers-tmpdir.md`); the two-hop `workspace.sh` callers were accepted as they are.

- **workspace-followups-leftovers**: shipped in plan workspace-leftovers (`changelog.d/workspace-leftovers-cygwin.md`,
  `changelog.d/workspace-leftovers-gate-english.md`, `changelog.d/workspace-leftovers-affected.md`,
  `changelog.d/workspace-leftovers-pin-loader.md`).

- **workspace-default-followups**: shipped in plan workspace-followups
  (`changelog.d/workspace-default-followups.md`).

- **workspace-default-by-platform**: shipped in plan workspace-default (`changelog.d/workspace-default.md`,
  `changelog.d/gate-lead-files.md`).

- **ci-backlog-followups**: shipped in plan ci-backlog-followups (`changelog.d/routing-workspace.md`,
  `changelog.d/alias-probe.md`, `changelog.d/codex-config-reuse.md`).

- **ci-matrix-followups** and the Codex availability item of plugin-flow-5-followups: shipped in plans ci-followups
  (`changelog.d/ci-cases.md`, `changelog.d/pipeline-followups.md`, `changelog.d/orca-wait-stall.md`) and ci-backlog
  (`changelog.d/dispatch-notes.md`, `changelog.d/codex-detect.md`, delivery.md trimmed to 1582 bytes under its cap).

- **child-worktree-when-needed** (Orca child worktrees per subtask, UTF-8 BOM in plan and subplan loaders,
  per-candidate verdict records): shipped in plan plugin-flow (`changelog.d/child-worktrees.md`).
- **guard-polish** (duplicate import, generic package name, stale docs index, blank end-of-file lines, standalone
  `tests/artifact-quality.test.sh`): shipped in plan plugin-flow, except guard-package-rename above.
- **flaky-wall-clock-tests** (`run-checks.py --timeout 1` wall-clock bound, `ui-commands` `components settings`):
  shipped in plan plugin-flow.
- **Verdict file name collision** (task `a__sub-b` against task `a` subtask `b`): shipped; a subtask's verdict is
  `<task>@<subtask>__<phase>.json`, and no task id contains `@`.
- **model-fallback** and **agent-routing** (routing by model strength, `available_agents`, `RPG_FACTORY_AGENTS`,
  `SAME_MODEL (fallback: <model> unavailable)`): plan plugin-flow-2 task agent-routing.
- **agent-routing follow-ups and own-start-qa-only lows** (legacy verdict suppression prefix, QA PASS comment):
  plan plugin-flow-2 task routing-followups.
- **work-state-in-repo** (plans and backlog in the repo, portable repo paths, the run lead's waiter, run reports,
  atomic plan edits; the orca-wait suite runs inside `tests/parallel-policy.test.sh`): plan plugin-flow-2 task
  work-state-in-repo.
- **run-all-robust** (`run-all -j` hang on a dead suite, `tests/git-guard.test.sh` empty-output flake under load,
  shared `.git/config` changes by other sessions): plan plugin-flow-2 task run-all-robust, except
  run-all-robust-lows above.
- **Facts probe of the committed tree** (an uncommitted Unity `EditorSettings.asset` change failed
  `enter-playmode-options`): plan plugin-flow-2 task checks-hygiene, except checks-hygiene-lows above.
- **Gate and status on multi-wave plans** (review attribution by merge commits, true implementer, task QA in
  `status`, `verdict --note`, agent-routing changelog entries under Added, kind enum copies tied to the plan
  schema): plan plugin-flow-2 task gate-multiwave.
- **wave-close** (subtask review staleness with multi-wave attribution and the subtask's own paths, `verdict
  --fallback` after the fact, `plan_paths.resolve_repo_path` in `repo_info`, CR-stripped skill names in
  `tests/routing.test.sh`, `tests/affected.py` selection for orca-wait, `scripts/orca-wait.sh` in
  `scripts/README.md`, `merge --no-ff` for later waves and the `verdict` options in `parallel-work.md`, now `delivery.md`): plan
  plugin-flow-2 task wave-close.
- **plugin-flow-5** (`delivery-generic` in run-all and `affected.py`, bare-bash probes, `routing-golden --update`
  on Windows, run-all-robust lows, narrower selection for `factory-pipeline.py`; task-lead reports reaching the run
  lead and `status`, released-worker and slot-holder notes, tier-plan-arg, implementer-refusal-scope,
  `pipeline.test.sh --help`, orca-wait lows, Orca `externalWorktreeVisibility`, `verdict --fallback` text,
  model-unavailable probe; checks-hygiene lows, plan-paths-native, guard package rename): plan plugin-flow-5, except
  plugin-flow-5-followups above.
