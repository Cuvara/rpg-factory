# Changelog

All notable changes to this project are documented here. Format: [Keep a Changelog](https://keepachangelog.com/en/1.1.0/).

## [Unreleased]

### Fixed

- testlab preflight P3: read `orca orchestration worker-list` with `--full`. Orca 1.4.315 prints a concise view by default that has no `runId`, `workerState` or `projection`, so P3 failed closed on any run with workers.

## [1.11.0] - 2026-12-15

Lighter run lead: task leads merge their own branches through the locked integrate verb, a short-lived integrator session owns integration QA, the gate, the PR and the CI watch, report messages are one line, and a read-only board shows every plan; plus the VFX production v2 flow.

### Added

- **Pipeline.** `factory-pipeline.py board [--json] [--all]` is a read-only overview of every plan `dispatch` recorded: one line per plan with the run lead's Run, phase counts, the next action and its owner (task lead, run lead, integrator, owner), blocker count, the integration PR/CI line and the age of the newest report. Plans merged into the base and clean are hidden unless `--all`; an invalid plan prints an `INVALID` line and never fails the board. It runs no network command.
- **Pipeline.** Every `dispatch` records the absolute plan file path in `<state dir>/pipeline/<plan id>/plan-path` (atomic write; an error is only a warning), which `board` reads.
- **Pipeline.** `status <plan> --brief` prints one line per task (`<id> <phase> <next owner> <next action>`) plus the `Context:` line; `--brief --json` is a usage error and `--json` is unchanged.
- **Pipeline.** `dispatch <plan> --phase run-lead [--resume] [--report-to <owner run id>]` launches a fresh run lead session in the plan's existing integration checkout (exit 1 with the `git worktree add` command when none exists). The spec points at delivery.md, `status --brief`, `board` and the plan; `--resume` adds the last run-lead report and `--report-to` stores the owner run in `report-to.json`.
- **Pipeline.** `scripts/orca-wait.sh --brief` prints one line per delivered message (`<type>  <sender>  <subject>  <message id>`) instead of the bodies; the run lead waits with it.
- **Pipeline.** `factory-pipeline.py integrate <plan.json> --task <id>` merges a verified task branch into the plan topic with `git merge --no-ff` in the integration checkout, so the run lead no longer merges task branches itself. It blocks (exit 1) without a current review PASS, QA PASS and lead report at the task HEAD, with a dependency not yet integrated, or with a dirty task worktree or integration checkout; refuses a protected topic (exit 2); aborts a conflicting merge and leaves the topic unchanged (exit 3). The merge runs under an atomic `mkdir` lock (`integrate-<repo>.lock` with `holder.txt`): a busy lock waits up to `--timeout` or exits 4 with `--no-wait`, and a lock of a dead process is taken over. A success writes a `<task>__integrated.json` record and runs the `sync` logic for stacked dependents. `--dry-run` checks the preconditions without merging, and `--lock-only` takes the same lock around the run lead's own commands on the integration checkout.
- **Pipeline.** `factory-pipeline.py dispatch <plan> --phase integrate` starts one integrator session for a repo once all its tasks are integrated (refused with exit 2, one line per missing task, before that). The session runs the integration QA, `gate`, commits `docs/plans/<plan>/report.md` under the integrate lock from the new `templates/pipeline/integrator-report.md`, pushes the topic and opens the PR with `deliver: pr`, watches CI, and records its report; on any failure it stops and reports BLOCKED. It runs on the new model step `integrate` (registry route, `pipeline-defaults.json`, same chain as `lead`), and `status` names it as the next step instead of the integration QA dispatch.
- **Pipeline.** `report` accepts `--task integration:<repo>` and `--task run-lead`, plus `--state PASS|FAIL|NOT_RUN|BLOCKED|INTEGRATED`, `--send` and `--to`. `--send` records first, then sends one status line of at most 200 characters (`<plan>/<task> <STATE> @<sha10>: <summary> (details: status)`) to the run lead's Orca Run, whose address `dispatch --report-to` stores in `report-to.json`; without Orca or an address it prints the command and exits 0, a failed send exits 1. `status` shows integration reports and the run lead report (text and `--json`).
- **Pipeline.** The task lead spec now uses `report ... --send` instead of a raw `orca orchestration send --body <report>`, tells the lead to run `integrate` after its verify PASS, and states the decision boundary (decide inside the owned paths; ask only for scope or plan changes, shared exclusive resources, human gates or a BLOCKED third FAIL).
- Record durable subtask reports with `report --subtask` and recover a replacement task lead with `dispatch --phase lead --resume`: its spec includes the branch tip, previous lead report, latest five subtask reports, implementer records and uncommitted paths, with explicit preservation rules and carried-over verdicts and fix round.
- **VFX approval.** `approval.py repin FILE...` rewrites the upstream revisions of an artifact to the current blob of each upstream id, so downstream pins follow an approved upstream. Every edited text is computed before the first write, so a refusal on any FILE writes nothing; a document that pins an upstream named earlier in the same call is pinned to that upstream's edited blob. It indexes and rewrites `.md` documents with `---json` front matter only.
- **Capture v2 evidence fields in the mirror.** `hit`, `stage`, `sequences[]` with `contact`, `play` (including
  `scrambled_blocks_max` and `scrambled_block_share_max`) and `bounds_coverage`, with the tear rule
  (`play.tear` = `scrambled_block_share_max > 0.25`) and the contact rule (`dropped` on the strong mask
  `|dY'| >= 64/255`). No lint row grades them: they are evidence for the critic and the owner's review.
- **VFX craft import.** `skills/vfx-graph/references/recipe-format.md` gains the sections "VFX Graph rules" (rules,
  symptom-cause-fix table, performance, authoring recipes, techniques that survived a real project, runtime
  verification checklist) and "Runtime API" (setter types, pool return, output events, binder base, GraphicsBuffer
  rules), adapted from vuthelong/unity-csharp-skills, LucaBiada/vfxagent and akiojin/unity-cli. `skills/vfx/references/style-profile.md`
  gains "Style bible" (style pillars, palette traceability, value bands, brightness budget per importance tier, 60/30/10)
  from scenario-labs/skills, with matching notes in `templates/vfx/vfx-style.md`. `techniques.md` gains a layer table,
  timing rules and the authoring method (measure the gameplay camera first, at least three look, judge, fix rounds,
  divergent drafts, mobile gates) from andthattoo/unreal-vfx-skill and vuthelong. `critique.md` has three parts:
  numbers, fixed-time frames and honesty, with new rows. `templates/vfx/vfx-direction.md` asks for one stored reference
  frame per phase (anticipation, contact, spread, decay). `THIRD-PARTY.md` records every source with its commit, the
  SHA-256 of each adapted file, the plugin sections it went into and its MIT license text, including the upstream chain
  (patch-gg/pixelfx, a5c-ai/babysitter, AlexeyPerov/Unity-Open-MCP).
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
- Register the six wire.proto GameEventType names (GAME_EVENT_TYPE_ABILITY_CAST, PROJECTILE_HIT, DAMAGE, HEAL, STATUS_APPLIED, STATUS_REMOVED) as VFX spec trigger ids (registry domains.vfx.engineering_event_ids), next to the two showcase ids.
- `rpg-factory.vfx-critique/1` records optional `grader_model` and `independence` (CROSS_MODEL, SAME_MODEL) and tier E for budget rows (D stays valid); the vfx-style schema gets optional structured fields for saturation order, the 60/30/10 colour budget, HDR band order and the dissipation-to-build-up ratio (templates/vfx/vfx-style.md points at them).
- **VFX artifact approval.** `approval.py approve-record --artifact` now also accepts a `vfx-style` profile, a
  `vfx-direction` or a `vfx-spec` (the kind is read from the document). After the owner's explicit yes the run lead runs it:
  it sets the document's status to approved (only the status value changes) and writes
  `approvals/<id>/vfx-artifact-approval-<rev>.json` with the same record shape and refusals as the other approvals (an agent
  name, a principal that is not a registered approver of domain `vfx`, an unregistered gate, a kind that is none of the four,
  a status whose lifecycle cannot reach approved, an approved document whose record names another revision). A `vfx-asset`
  keeps `vfx-visual-review`. The human gate `vfx-artifact-approval` is registered, `vfx-reference-approval` is now listed in
  the `vfx` domain gates, and the `vfx` artifact requirements name the gate of each kind (`approval_when_binding` lists), so
  `artifact-trace` still requires only one gate per artifact. `vfx_plan` step 1 reaches DONE for an approved binding profile
  with its record.
- **VFX approval tests.** `tests/vfx-production.test.sh` covers the new kinds (record, refusals, plan step 1 with and
  without the record, the signed commit through `artifact-trace`) and a `ref.json` whose status line is indented with
  4 spaces or a tab.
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
- **VFX loop timing.** The `vfx-style` profile has an optional `timing.loop` (onset, period and fade-out seconds bands and a
  fade-out to build-up ratio), the `vfx-spec` an optional `loop` object (fade-in, period, fade-out, steady brightness), and
  the lint a row `timing-loop` that grades a looping recipe (phases `onset`, `sustain`, `fade-out`) on its loop.
- **VFX ramp order.** A palette element has an optional `ramp_order` (`over-life` or `luminance`), and a `vfx-asset` texture
  an optional `use` and `gradient` (`element`, `ramp_order`); `vfx-asset-textures` FAILs a luminance texture without a
  gradient or with one that does not match the element's ramp order.
- **VFX reference approval.** `approval.py approve-record --reference` writes the `vfx-reference-approval` record of an
  approved reference board (the approver principal is checked like `--artifact`), and the human gate
  `vfx-reference-approval` is registered; `vfx_plan` look-target reaches DONE with that record.
- **Texture source ladder.** `scripts/vfx/data/texture-sources.json` (schema `rpg-factory.vfx-texture-sources/1`) is the canonical kind list: per kind its class (data, shape, organic, albedo), allowed sources and default texgen hint, editor bake or asset-gen purpose. Data kinds (noise, mask, erosion, ramp, height, normal, distortion, flow, sixway, crack) are procedural only; shape kinds are procedural first and a gen-run needs a recorded reason; organic kinds default to a gen-run and may be procedural; `albedo-variation` is a gen-run. `fire-flipbook` and `smoke-puff` list the texgen heat-sheet as a procedural candidate for the loop's divergent drafts. The one copy of the rule is `skills/vfx/references/production-loop.md`, section "Texture sources".
- **`vfx-asset-textures` enforces the ladder.** A data kind made by a gen-run is FAIL; a shape-kind gen-run without a `reason` is FAIL past draft and WARN in lenient states; a procedural texture must name a known generator (`texgen` with a version, or `editor-procedural:<kind>`); a texture without `kind` is a WARN in every state that names the ladder. Opt-in `RPG_FACTORY_VFX_REBUILD=1` re-runs texgen from the texspec named in the provenance and compares the SHA-256 (a mismatch is FAIL).
- **`vfx_plan.py` resolves spec texture rows.** The textures step reads each row through the kind table, prints the exact texgen command or asset-gen purpose, and reports NEEDS_APPROVAL only for gen-run rows; "no texture sources" names the ladder.
- **Spec, direction and asset templates.** The texture table gains the columns Kind, Source, Generator and Reason; the `vfx-asset` `textures[]` entry carries `kind` and `reason`.
- **vfx-style `capture.camera` accepts `client`** (offset (0, 10, -8), FOV 60), so a profile can name the client camera and a capture at camera `client` passes `capture-conditions`.
- Tests for each rule: data kind with a gen-run, shape gen-run without and with a reason, unknown generator, texspec rebuild SHA-256 mismatch, the camera `client` enum and the partial-tier overdraw WARN (overdraw removed from one tier only).

### Changed

- **Asset-gen import crop.** `skills/asset-gen/SKILL.md` documents the import crop: allowed only when the original output fails QA only on `png-size` and a crop without resize, recolour or regeneration meets the request. The run records `review/import-crop-box.json`, `review/import-crop.png`, `review/import-crop-qa.json` (PASS, output hash equal to the crop hash) and a "Crop at import" section in `run.md`; the original output, `qa.json`, reviews and approvals are never rewritten. `assetgen-quality` `gen-run-qa` grades the `png-size` FAIL as WARN naming the original size and the crop QA; any other failure, a non-PASS crop QA, a hash mismatch or a missing crop file stays FAIL. An import crop never approves a run.
- **Codex fallback policy.** A Codex worker with a quota, usage-limit, 401 or 429 line, or frozen (only the timer changes, no command running) for 10 minutes,
  is down at once: the task lead releases it, marks Codex down, redispatches the same step on Claude and records
  SAME_MODEL. The task lead keeps the waiter's worker poll on while Codex workers run (never `--stall-poll-ms 0`).
- **Delivery policy.** Each plan has its own run lead that keeps only decisions and state; task leads decide inside
  their owned paths, integrate their own branch after verify PASS and report in one line (`report --send`).
- **Integration.** One fresh integrator session runs integration QA, the gate, the run report, the PR and the CI watch,
  so the run lead no longer merges task branches or watches CI.
- Explain stale reviews of shared paths with the later dependent tasks whose commits touched each file and commands for a delta review at the integration HEAD; an integration-HEAD verdict clears the stale state.
- **VFX docs.** `production-loop.md` documents the top-down approval order (profile, directions, specs, assets; re-pin and a separate signed commit per level) and names the three owner gates `vfx-reference-approval`, `vfx-artifact-approval` and `vfx-visual-review`; the vfx domain architecture doc lists the same gates.
- **VFX capture mirror.** The lint contract (`scripts/vfx/vfx_lint_rules.py` docstring) and
  `skills/vfx-graph/references/capture.md` now follow capture v2 of UnityVFX 5acbf99: every v2 field is optional, a
  measure the capture could not take is left out and its lint row is `NOT_AVAILABLE` (WARN when only some budgeted
  tiers lack it), per-tier overdraw is left out for six-way lit outputs, luminance is measured over the High still
  frames against `stage.png`, and `fringe` is left out when every lit pixel is core. The relaxed required lists,
  the camera `client` and the new mirror fields are in `docs/schemas/vfx-capture.schema.json`.
- **capture.md.** The status paragraph, camera row, inputs (`hit_time`, `sequences`, `tiers`), outputs, determinism
  limits and the "Capture v2" table move every item CAPTURE.md documents out of planned; only `vfxcli.py review` and
  Android GPU time stay planned.
- **vfx-style template.** `timing.dissipation.max` changes from 0.8 to 0.5: dissipation stays shorter than build-up.
  It also fills the optional profile fields of the capture v2 lint rows (`layer_count`, `value_structure`,
  `white_reserved`, `value_bands`, `brightness_area`, `perf_budgets`, `golden`) with unmeasured starting values.
- **critique.md.** The record section follows `rpg-factory.vfx-critique/1` and the Numbers rows name the vfx-lint
  rows that measure them (layer-count, value-structure, white-reserved, palette-values, brightness-area,
  budget-gpu-ms, budget-overdraw, tier-parity, golden-histogram).
- **vfx-production.md.** Names `critique.md` (it named the removed `vfxgraph-review.md`) and the new sections.
- **techniques.md.** No longer cites a machine-local pipeline state directory.
- **`vfx_plan` procedural rows.** The plan prints the real command `python Tools~/vfxcli.py procedural --json '{args}'`
  with the verb kind from `editor_verb_kind` in `scripts/vfx/data/texture-sources.json` (distortion, sixway, `crack` as
  `cracks`), matching UnityVFX `Editor/Verbs/ProceduralVerb.cs`.
- **`vfx_plan` reference approval.** A reference with an approval record reaches DONE only when the record is committed
  and signed by a registered approver (the `artifact-trace` rule, called unchanged); otherwise NEEDS_APPROVAL with the
  reason. When git cannot run, the state stays DONE with an "unverified" evidence line. `vfx_plan` honours
  `RPG_FACTORY_REGISTRY` like `scripts/lib/context.py`.
- The core vfx asset-gen purposes default to the new grouped `staged-vfx` template (the legacy `image-generate` graph did not pass graph-lint); render-golden requires every core purpose default to pass graph-lint with 0 WARN and 0 FAIL. New purpose `vfx-albedo-variation`; `vfx-noise-tileable` is legacy (data maps come from the UnityVFX procedural generators).
- Approval wording: after the person's explicit yes in chat the run lead runs `approve-record` and the SSH-signed commit with the owner's key; no agent approves on its own (asset-gen, asset-style, engine and check messages, registry). docs/architecture/domains/assetgen.md names the registered approver; asset-gen states that VFX purposes are art only.
- `scripts/vfx/vfx_plan.py` runs eight steps: style, look-target (reference board and textures in one owner approval), compose (module library), capture, critic (an independent critique; never DONE when grader_session equals builder_session), lint (incl. perf and golden rows), review (the owner Play-mode review with the review kit), record. Plan cases move to the new suite `tests/vfx-plan.test.sh`.
- The vfx and vfx-graph skills and production-loop.md describe the eight-step loop: two owner touchpoints, the independent critic (grader_model, independence), compose before raw ops, every lint row incl. the nine v2 rows, the three critique parts, factory-core first; capture.md records capture v2 status.
- New suite `tests/vfx-plan.test.sh` is registered in run-all and affected.py; the `/rpg-factory:vfx-plan` help names the eight steps.
- **Approval wording.** `skills/art-2d/SKILL.md` and `skills/ui-ux/SKILL.md` state the owner rule (after the owner's explicit
  yes the run lead runs `approve-record` and the SSH-signed commit) instead of "agents never create approval records";
  `skills/vfx/SKILL.md` and `skills/vfx/references/production-loop.md` name the `--artifact` form for a profile, direction and
  spec.
- **Command help.** `factory-cmd.py help` names `approve-record --reference` and the new `--artifact` kinds.
- **VFX critique reference.** `skills/vfx-graph/references/critique.md` lists the `timing-loop` lint row.
- **Windows CI suites.** `tests/ci-windows-suites.txt` records its decision on `tests/vfx-plan.test.sh`.
- **Checks runner.** `run-checks.py` reports a `--paths` call that mixes assetgen and vfx domain paths instead of exiting 2
  without a message.
- **VFX timing.** `timing-ratios` no longer grades loop recipes, and `vfx-spec-style` grades loop specs on their loop
  object instead of the one-shot share bands.
- **VFX critique.** `vfx-critique` requires `grader_model` and `independence`, as the plan check does; `vfx_plan` counts a
  reference with status `approved` only when its approval record exists.
- **Approval wording.** The architecture docs, registry rules, style-profile reference and design registry now state the owner
  rule: after the owner's explicit yes the run lead runs `approve-record` and makes the SSH-signed commit with the owner's key;
  no agent approves on its own, and approval records stay immutable.
- The vfx and asset-gen skills, `techniques.md`, `production-loop.md`, `docs/architecture/vfx-production.md` and the vfx and assetgen domain docs point at the ladder instead of sending noise or erosion masks to AI or listing `vfx-noise-tileable` as a texture route.
- `vfx-noise-tileable` is legacy: its description points at the ladder (noise is a data kind, always procedural); the purpose stays so existing gen-runs resolve and no other field changed.
- The `scripts/vfx/vfx_lint_rules.py` docstring says every capture v2 field is optional, and that fringe and the per-tier measures are required inside a quality pass.

### Fixed

- **Waiter.** `scripts/orca-wait.sh` reports a worker whose terminal changes only in an elapsed-time counter (Codex
  `Working (28m 38s • esc to interrupt)`, Claude `(5m 3s · ...)`) as frozen: timer and spinner are normalised before
  hashing the tail. It recognises Codex quota, usage-limit, out-of-credits and spend-cap wording (curly apostrophe included) at once and
  keeps a `(429)` detail. The default
  frozen threshold is 10 minutes.
- **Pipeline gate.** The gate no longer reports `run-checks --status failed: --paths belong to more than one domain`
  for a repo whose tasks own paths of several routing domains (for example authoring `vfx/` and `assetgen/runs/`).
  It groups the task paths by the domain of their lead skills, calls `run-checks.py --status` once per domain with
  only that domain's paths, and merges the rows; a failure names the domain. A repo with one domain still makes one call.
- **Pipeline.** Integrator dispatch avoids a shared implementer family and records reports with an absolute path for child placement; plan validation reserves task IDs that would collide with run-lead or integration reports, including repos without tasks.
- **Pipeline.** `integrate` prints `integrate: merge failed: <git error> (<topic> unchanged)` and exits 5 when a merge fails without a conflict (for example a rejecting hook), instead of an empty CONFLICT with exit 3.
- **Pipeline.** An error while removing the integrate lock directory is now a warning and no longer turns a successful merge into exit 1.
- **Pipeline.** The integrate lock is keyed by the resolved integration checkout path, so two repo keys that alias one checkout share one lock.
- Treat signed, status-only gen-run approval commits with matching approval records as gate steps: they keep task reviews and task QA current and do not leave approval records outside task ownership. Integration QA still reruns at the approval HEAD to grade the signed approval.
- **Windows integration QA.** `tests/routing-properties.test.py` passes each commit's file list to jq through a temp file (`--slurpfile`) instead of the command line, so a large commit (server 8928e5c6, 55877-byte file list) no longer fails with WinError 206 on Windows. `tests/orca-commands.test.sh` retries a slow `orca <cmd> --help` once with a longer timeout and then reports that command's flag checks as SKIP with the reason instead of crashing. Drifted product line citations in the dotnet-gameserver, go-backend, measure, netcode-client, server-ops, server-realtime and unity-client-tech skills are re-anchored on origin/develop; `skill-citations.py --strict` exits 0.
- **artifact-quality.** The lifecycle check grades transitions by the registry `artifact_lifecycles`: `review` to `approved` no longer FAILs as illegal.
- **artifact-quality.** The lifecycle check no longer WARNs `deprecated-state review -> proposed` for a kind whose registry lifecycle defines `review` (`artifact-lint.py` still does). The `proposed` requirements (acceptance criteria) still apply to a `review` artifact when the lifecycle defines no `review` requirements.
- **`vfx_plan` unsettled procedural row.** A draft-spec procedural row that names no generator and has no default
  (state `None`) now counts as TODO in the textures step instead of letting the step read DONE.
- **`vfx_plan` unknown editor kind.** `editor-procedural:<kind>` for a kind without a verb generator is FAIL.
- **`vfx-asset-textures` editor-procedural kinds.** `editor-procedural:<kind>` for a kind without a verb generator
  is FAIL, as in `vfx_plan`. Only the kinds with an `editor_verb_kind` in `scripts/vfx/data/texture-sources.json`
  (`distortion`, `sixway`, `crack`) are editor-procedural kinds; every other kind has none.
- `/rpg-factory:vfx-lint` (factory-cmd.py, commands/vfx-lint.md) passes `--golden` to vfx_style.py lint, so the golden-histogram row can be graded.
- The owner's Play-mode review of a vfx-asset can be recorded: `scripts/assetgen/approval.py approve-record --artifact <vfx-asset> --by <principal>` sets the asset to approved and writes `approvals/<id>/vfx-visual-review-<rev>.json`, the record artifact-trace verifies and vfx_plan.py step 7 reads. It refuses another kind, an agent name and a principal that is not a registered approver of domain vfx. production-loop.md and plan.json give the exact procedure (record, then one SSH-signed commit without an agent co-author trailer); production-loop.md records new budget rows with critique tier E (D is legacy) and lists `vfx-noise-tileable` as legacy only.
- `rpg-factory.vfx-critique/1` requires the rows A7 (read order), A8 (tier parity), B15 (smoke and dust value) and B16 (quad fill) that skills/vfx-graph/references/critique.md already documented; a critique without them fails the vfx-critique check. tests/vfx-workflow.test.sh restores the registered trigger ids from a copy (it restored the mutated list) and its critique fixtures match the current capture.
- **Reference approval.** `approval.py approve-record --reference` no longer depends on the indentation of the `status`
  line of `ref.json`; it sets the top-level status whatever its indentation and still changes only that value.
- **Critique completeness and capture identity.** The critique schema holds the required A1-A6 and B1-B14
  checklist at fixed tiers. The check rejects omitted or demoted rows, requires `stats_hash` and compares it with
  both the asset's capture record and the resolved stats file, including recaptures that reuse frame filenames.
- **Invalid capture measurements.** Lint validates present capture-v2 measurements before grading: GPU time and
  overdraw are non-negative; fractions and normalized luminance stay in [0, 1]. Invalid types, non-finite values
  and out-of-range measurements FAIL the affected row with its field and expected range; absent measurements
  remain unavailable. The capture schema shares these range definitions.
- **Kind schema validation on array item types.** `scripts/checks/artifact-lint.py` now validates `spec` against the
  kind schema for every artifact shape, including asset records without acceptance or trace, so array item types are no
  longer skipped.
- **VFX production test.** `tests/vfx-production.test.sh` validates the schemas with `jsonschema` on a shallow copy without the non-URL `$id`, so the old `RefResolver` API (Ubuntu system `python3-jsonschema`) no longer raises `RefResolutionError` on `#/$defs/...` refs; every schema assertion is kept.
- **VFX workflow test.** `tests/vfx-workflow.test.sh` matches the `editor-procedural:<kind>` check: the PASS case uses `distortion` (a kind with an editor verb) and `noise`, which has none, is a FAIL case asserting the reason. The check is unchanged.
- **VFX workflow test.** The `critique checklist matches the fixed A/B ids and tiers` case in `tests/vfx-workflow.test.sh` excludes the advisory `[pixelfx bar]` rows B17-B20 documented in `skills/vfx-graph/references/critique.md` before it compares them with the schema's 24 required rows, and a new assertion requires the documented rows outside the checklist to be exactly B17, B18, B19 and B20, so any other undocumented drift still fails. The schema and `critique.md` are unchanged.

## [1.10.1] - 2026-12-01

Release notes over GitHub's 125000-character body limit (a short body plus an attached full-notes file, release-check.py --notes-file), and the workspace drift after the client's Unity 6000.6.7f1 and Entities 6.6 upgrade: refreshed registry facts, the unity-dots view singleton passage and package dependencies.

### Fixed

- **Registry.** Eight client facts were stale after the client moved to Unity 6000.6.7f1: `unity-editor-version`,
  `entities-version`, `burst-version`, `collections-version`, `unity-physics-version`, `vcontainer-version`,
  `unitask-version` and `perf-testing-version` now hold the values their probes print against the client's `develop`,
  and the Entities and Collections notes no longer name the old 1.x and 2.x version lines.
- **Skills.** `unity-dots` describes how the view registry singleton is published and read since UnityDots 762fd74:
  `DotsViewBootstrap.Install` adds the unmanaged `EntityViewRegistryReference` component whose holder comes from
  `DotsManagedReferences.Create`, instead of a managed singleton component. Three moved `path:line` citations
  (`netcode-client` `LocalPredictionSystem.cs`, `unity-dots` `MinimapDataSystem.cs` and `ViewOverlaySystem.cs`) point
  at their anchors again.
- **Skills.** `unity-package` `packages.md` lists the current dependencies of Netcode, UnityDots and UIToolkit (Entities
  6.6.0, Burst 2.0.0, Collections 6.6.0, Mathematics 1.4.0, UniTask 2.5.11, VContainer 1.18.0) and the packages the
  UIToolkit test job installs (Entities 6.6.0, Input System 1.20.1).
- **Release notes.** The short release body's pointer line from `scripts/release-check.py --notes` no longer says a
  section of 120001-125000 characters is over GitHub's 125000-character release body limit: such a section is over
  the 120000-character budget only, and the pointer now says so. A section over 125000 characters keeps the old
  wording. `tests/release-check.test.sh` covers that range and the case of a section with no `### ` heading whose
  summary alone exceeds the budget (the summary is cut and the body stays within it).
- **Release notes.** `scripts/release-check.py --notes` no longer prints a release body GitHub rejects: releasing
  1.10.0, the 135379-character `## [1.10.0]` section failed `gh release create` with HTTP 422 (maximum 125000). A
  section over `NOTES_BUDGET` (120000, below `GITHUB_BODY_LIMIT` 125000) now prints a short body: the summary
  paragraph and a pointer to the section of `CHANGELOG.md` at the tag (a github.com blob link when origin is GitHub)
  and to the attached full-notes file. The new `--notes-file PATH` writes the full section to the caller's path for
  `gh release create vX.Y.Z --verify-tag -F notes.md PATH`, and a stderr line says which form was printed. A section
  that fits prints unchanged; exit codes and check lines are unchanged. `docs/releasing.md` step 7 has the long case.

## [1.10.0] - 2026-11-30

VFX Graph production for the UnityVFX package (vfx-graph skill, recipes, capture and lint), asset-gen style locks and batch runs, step-chain model routing with fallbacks, bounded fix rounds, a lead context handoff and cost accounting, Codex hook trust detection, a tier XS task inside a multi-task plan, and delivery-flow fixes.

### Added

- **Delivery pipeline: selected-suite pre-flight.** `dispatch --phase verify|qa` prints on stderr
  `factory-pipeline: selected N of M suites (tests/affected.py)` (N: the Affected cases suites, M: run-all's
  `--list-suites`; `selected suites: not computed (<reason>)` without a selection) and, when N is above
  `--suite-warn N` (default 40), a warning to narrow the task paths or its checks before QA. Advisory: the prompt and
  the exit code are unchanged; `--suite-warn` below 1 is a usage error (exit 2).
- **run-all: per-suite timings.** Every suite that ran records its wall seconds, exit status and case list in the
  persistent state dir's `run-all/timings.json` (JSON Lines, one line per suite; a suite run again replaces its line),
  for later estimates. Two runs finishing together merge under a lock (`locks/run-all-timings`, waited for at most
  10 s, then the write is skipped), so neither drops the other's lines. A reused PASS record, a syntax line or a block is not timed, and a timings error never changes a
  count, a result line, the exit code or suite reuse.
- **Routing.** Cover asset style paths and confirm art2d paths do not route to asset-style.
- **asset-style skill.** New tech skill `asset-style` (used by `asset-gen`, paths `assetgen/`): how a game project's asset-gen art style is created, versioned and tuned. It is named in the README, the factory-core skill list, the skill contract and the architecture overview, with routing, dogfood and eval touchpoints.
- Asset generation templates can declare `anchor_target` and `primary_node` for hybrid anchor wiring and requested-size selection. UNTESTED on RTX 5060: nothing was generated or measured; the user will test on the RTX 5060 8 GB machine after merge.
- **Asset generation.** Discard individual outputs without deleting them, or finalize a batch while setting aside QA failures; manifests and quality checks track the rejected files.
- **Asset generation.** `docs/plans/assetgen-batch/probe.md` records the `n` greater than 1 probe of the image gateway:
  one low-quality call returned one image for `n=2`, at 1254x1254 for a 1024x1024 request, so batch variants stay
  separate calls and image QA reads the real size.
- **Asset generation.** `promote-anchor --external --origin --rights-note` proposes an anchor from existing art with an `external_source` record containing its image sha256, origin, rights note and attester. A person activates the anchor and attests its source; `gen-run-style` fails agent-attested or unattested external anchors. Anchors from gen-runs continue to work as before.
- **asset-gen.** `assetgen.py finalize --run <run> [--force] [--json]`: after `fetch_outputs` it runs defringe (only for a
  purpose with `qa.alpha` required), embed and qa in that fixed order, so embed can no longer be skipped before qa, and
  stops at the first FAIL naming the step. Exit codes follow qa (0 PASS, 1 FAIL, 3 NOT_AVAILABLE). It refuses an approved
  run and a run without `spec.json`, outputs or `workflow.ui.json` before writing anything. A second finalize on an
  unchanged run is idempotent (defringe is skipped while `defringe.json` still matches the output pixels), outputs that
  `qa.json` or an image review already bind stop defringe unless `--force`, and the image reviews it made stale are
  printed. The qa verb's logic moved into a function both verbs call; defringe, embed and qa keep their contracts.
- **Asset-gen graph lint for hybrid graphs.** The workflow style guide gains the stages Models and Refine (local)
  between Generate and Post-process, and a hybrid template must keep the reviewed prompt one
  PrimitiveStringMultiline node feeding every positive text input. New profile rules check a template against a
  `data/hardware.json` profile (its own `requires.profile`, or `graph-lint --profile PROFILE`): `requires.peak_vram_gb`
  fits, no two checkpoints without a declared offload, at most one ControlNet per sampler path, batch size 1, tiled
  VAE decode above 1024 px, no fp16 Flux under local-8gb, and a profile below the template's own is refused. Each
  violation names the node and the profile. `graph-lint --profile` takes a hardware profile id; another value exits 2.
  UNTESTED on RTX 5060: these rules and the local branch are static checks of a template's declarations against
  planning thresholds; nothing was generated or measured, and no VRAM number, generation or quality result is
  claimed. The user will test on the RTX 5060 8 GB machine after merge.
- **`requires.offload`.** A template's requires block may declare `offload` (true or false; anything else is a lint
  error): true says one checkpoint is unloaded before the next loads.
- **Asset generation.** The workflow style guide is enforced by `scripts/assetgen/graphstyle.py`. The rules are: every
  node has its own title; every node is in exactly one group; group titles come from Prompt, References, Generate,
  Post-process, Preview, Output and run left to right in that order; each group has a Note; the reviewed prompt is
  linked from a `PrimitiveStringMultiline` directly into `NineRouterImage.user_prompt`, and in a template that node
  holds the `{{prompt}}` placeholder only; there is exactly one `NineRouterImage`; every `SaveImage` sits in Output
  and has an inline filename suffix (`{{filename_prefix}}-icon`), with `PreviewImage` for intermediates; and no
  `LoadImage` names a static file. Each violation starts with its rule id and names the node or group. The rules have
  no exemption by file name: the style-lock anchor nodes render adds obey them like every node.
- **Asset generation.** `render` lays the style-lock anchor nodes it adds (`LoadImage` "Anchor <id> (<strength>)" and
  the `ImageBatch` "Reference batch N" chain) into the template's References group in `workflow.ui.json`, or into a new
  References group with a Note placed after Prompt when the template has none. A template without a ui block or without
  groups lays them out as before, and `workflow.json` does not change.
- **Asset generation.** New `assetgen.py graph-lint [PATH...] [--run RUN]` checks templates and ComfyUI frontend
  workflows (a run's `workflow.ui.json`). `--run` checks the SaveImage suffix against the run's own prefix, and a
  workflow whose run prefix is unknown fails that rule instead of skipping it. With no path it checks every core and
  game template. It exits 0 when clean, 1 on a violation and 2 on a usage error.
- **Asset generation.** `assetgen.py lint` adds one `assetgen-graph-style` row per template. Legacy templates without
  a ui block, such as the core `image-generate` and `image-edit`, get WARN, never FAIL.
- **Asset generation.** The gen-run quality plugin adds the check `gen-run-workflow-style` for a run whose directory
  holds `workflow.ui.json`. The check gives WARN for style violations and never FAIL in this first phase. Runs without
  the file get no such row.
- UNTESTED on RTX 5060: hardware documentation for the local and hybrid asset-gen branch. `docs/hardware.md` states the target machine (Windows 11, RTX 5060 8 GB, 32 GB RAM), the profiles, what runs and what does not, the model and pack list and how to save the machine profile for `resolve --profile auto`. `docs/architecture/domains/assetgen.md` lists the four local-8gb templates and gains a "Hardware profiles and routing" section, and its stale "Limits" bullet about local models is corrected. `scripts/README.md` documents the new `comfy-desktop-setup.py --check` rows and `assetgen.py resolve --profile`. Every figure for the target is marked unverified (planning estimates and template declarations; only the development machine's own check is a measurement): nothing was generated or measured on the target machine, and the user tests the local branch there after the merge (runbook `docs/plans/assetgen-hybrid/e2e-local.md`).
- **Asset-gen hardware profiles.** UNTESTED on RTX 5060: `hardware.json` defines planning profiles and setup reports GPU, torch, profile, packs and models; the profile is printed only, never applied. No number is measured, and the checks never download models or install packs.
- UNTESTED on RTX 5060: `docs/plans/assetgen-hybrid/e2e-local.md`, the test runbook the owner runs on the RTX 5060 8 GB machine after the merge. It holds the prerequisite check, the exact commands per hybrid and local template, what to record, a results table with every cell `NOT_RUN`, owner-approval gates for installs, downloads and generations, the credit cost (one API image per hybrid template, none for `local-variation`) and which `docs/hardware.md` row to correct on a failure. Nothing was generated or measured.
- **Asset-gen local node registry.** UNTESTED on RTX 5060: no local generation, VRAM figure or quality result was measured; the user tests on the RTX 5060 8 GB machine after merge. `known-nodes.json` gains the local SDXL core nodes CheckpointLoaderSimple, CLIPTextEncode, CLIPTextEncodeSDXL, EmptyLatentImage, VAEEncode, VAEDecode, VAEDecodeTiled, KSampler, LoraLoader, ControlNetLoader, ControlNetApplyAdvanced, UpscaleModelLoader and ImageUpscaleWithModel (signatures from the live ComfyUI 0.45.2 `object_info`, listed in `local_model_nodes`), and the pack nodes IPAdapterUnifiedLoader and IPAdapterAdvanced (pack `comfyui_ipadapter_plus`), CannyEdgePreprocessor (`comfyui_controlnet_aux`) and InspyrenetRembg (`cut-out (BiRefNet or rembg)`) under a top-level `packs` map keyed by the `hardware.json` pack id. The pack signatures come from the pack source at pinned commits, not from a running ComfyUI: no saved `object_info` from a machine with the packs existed.
- **Asset-gen template `requires` block.** UNTESTED on RTX 5060: the block is a declaration that lint compares with the planning thresholds of `hardware.json`, never a measured number. A template may declare `requires` with `profile`, `peak_vram_gb`, `ram_gb`, `packs` and `models` (`kind`, `name`, `size_gb`). Lint refuses a missing or unknown profile, an unknown key, a `peak_vram_gb` or `ram_gb` above the profile's `min_vram_gb` or `min_ram_gb`, a pack that is not a pack of the profile or is listed twice, an unknown model kind, a model name that is a path, a host or a link instead of a file name (source links live in the docs, never in templates or scripts), and any link, endpoint or credential inside the block. A workflow node from a registered pack needs its pack id in `requires.packs`, a local model node or pack node needs the block and a profile with a GPU (`requires.gpu` true in `hardware.json`; `api-only` has none and stays valid for a template without such a node), and a declared pack no node uses is a warning. A missing or malformed `hardware.json` is one lint error, not a traceback. Templates without the block and without local nodes lint as before; an unknown node or input is still an error.
- **asset-gen.** New comfyui skill reference `skills/comfyui/references/workflow-style.md` for an agent that creates or
  changes a ComfyUI workflow through comfy-mcp. It gives the stage blueprint (Prompt, References, Generate,
  Post-process, Preview, Output groups with node titles, a Note per group and group colours), the allowed node set and
  the limits: the reviewed prompt is wired directly into the one `NineRouterImage`, `SaveImage` is used only for
  deliverables, and there is no static `LoadImage` and no URL.
- **Asset generation.** Added offline `nodesync.py` to read saved ComfyUI `object_info` files and write or check registry entries with `--write` and `--check`. Added ten core image node entries from a live local ComfyUI 0.45.2 `object_info`, plus Note and MarkdownNote as `ui_only` nodes; lint rejects UI-only nodes in workflows.
- **Assetgen.** Finalize can detect and reduce a pixel-art grid, limit colours to a style palette or a chosen maximum, preserve originals, and record the result for QA.
- `assetgen.py resolve --profile api-only|local-4gb|local-8gb|auto` picks the template per purpose and hardware profile from `scripts/assetgen/data/template-profiles.json` (a game layer may override entries), refuses a template whose requires profile is above the chosen one, and records `spec.profile`; `auto` reads the profile saved from `comfy-desktop-setup.py --check --json`, else api-only; without `--profile` nothing changes. UNTESTED on RTX 5060: nothing was generated or measured; the user will test on the RTX 5060 8 GB machine after merge.
- **Asset generation.** UNTESTED on RTX 5060: local and hybrid provenance binds the full graph for KSampler workflows and checks linked CLIP prompts. The run records models, LoRAs, seed, sampler settings and the requires hash; model sha256 comes from the comfy-desktop-setup hash cache when available, otherwise it is unverified and warns. The seed must be a rendered parameter. Runs without local nodes are unchanged. No generation was run or measured; comfy-desktop-setup does not write the hash cache yet.
- **asset-gen.** Review tiers for gen-runs, computed at check time only (nothing is recorded in `run.md`, `spec.json`,
  purpose files or `requirements_sha256`): `scripts/assetgen/data/review-tiers.json` makes the `icon`, `ui-element` and
  `texture-tileable` purposes light, every other purpose stays full (today's behaviour). In the light tier a missing
  `review-image-claude.json` no longer WARNs in `gen-run-claude-review`; a present file is still validated (invalid,
  stale or by another model: WARN, FAIL verdict: missing work, `run.md` differs: FAIL). A run with selected style-lock
  anchors is always full. The Codex prompt and image reviews are required in every tier.
- **Assetgen.** Experimental sheet mode provides a prompt hint and content-based slicing for icon and sprite grids, preserving source sheets and recording their cells.
- **Asset generation.** Add `qa.size.fit` and a finalize fit step to pad orientation mismatches while preserving originals.
- **asset-gen.** An advisory spend guard in the engine (before, only the skill prose limited generations).
  `assetgen.py resolve --max-outputs N` (default 4) records `spec.budget.max_outputs` in the spec; a value that is not a
  whole number of at least 1 is a usage error (exit 2) and `--out` writes nothing. The new read-only verb
  `assetgen.py budget --run <run> [--json]` (`scripts/assetgen/budget.py`) prints used versus allowed, where used is
  the run's `outputs/*.png` plus the failed attempts of its series (lower-numbered runs of the same slug without
  `run.md`), and exits 1 when used exceeds allowed or `spec.budget` is malformed (at the limit still exits 0).
  `finalize` prints the budget state as its second-to-last line and as `budget` in `--json`, without changing its exit
  code. The limit is advisory: the engine cannot stop comfy-mcp, so the asset-gen skill runs `budget` before each
  `run_workflow`. A `spec.json` resolved before this change has no budget and counts as unlimited, never as a failure.
- **asset-gen.** `assetgen.py style bump --authoring DIR --id ID [--list-only] [--json]` prepares version N+1 of an
  active game style. It writes a draft copy at `assetgen/styles/<ID>/versions/<N+1>.json` (the raw style with `version`
  N+1 and `status: draft`; not a layer file, so resolve, selection, drift and the active hash do not change) and never
  edits an active file. The report names every anchor, run and rejection that needs re-approval under the new version:
  valid active anchors whose PNG matches `image_sha256` are carried as NEW `proposed` anchors (`<id>-v<N+1>`, a byte copy
  of the PNG, `approved_by` null, never `active`), other version-N anchors, the runs of version N and the rejections of
  version N are listed with the reason. The assetgen `artifact-quality` check runs before and after the writes: a new
  FAIL, or a check that cannot run, removes the carried anchors and limits the verb to listing, said plainly in the
  output. A style that is a draft, deprecated, core-only or without a version, or an existing draft file, is refused
  (exit 1, nothing written). `--list-only` writes nothing. A person activates the draft and the proposed anchors. The
  logic lives in `scripts/assetgen/style_cmd.py`.
- **asset-gen.** `assetgen.py style derive --authoring DIR --style ID [--family FAM] [--apply] [--json]` proposes the
  structured fields of a game style from its valid active anchors (recorded for the style's current version, PNG present
  and matching `image_sha256`; the others are skipped and reported): `palette.colors` (at most 8 colours from the sampled
  opaque pixels, with `palette.text`), `tone.tolerance` and a `canvas` aspect and tolerance per family. The proposal is
  deterministic (no clock, no randomness), so the same anchors print byte-identical output. Without `--apply` nothing is
  written; `--apply` merges the proposal only into a style whose status is `draft` (an active style, or one without
  anchors, is refused with exit 1 and the file untouched), validates the merged style and writes it atomically, so the
  `style-palette`, `style-tone` and `style-canvas` QA rows can grade. The logic lives in `scripts/assetgen/style_derive.py`.
- **asset-gen.** `assetgen.py style init --id ID --extends CORE [--family FAM=STYLE]... --authoring DIR [--title T] [--json]`
  writes a draft game style (`assetgen/styles/<id>.json`: extends the core style, version 1, status draft) and a valid
  `assetgen/project.json` skeleton, plus a draft stub for each family style that does not exist yet. It never overwrites
  a file (exit 1, nothing written), refuses a family style that is a core style or a game style that does not extend the
  project style, and never edits core data. A draft style raises no lint WARN; once it is active, lint WARNs until a
  structured field (`palette.colors`, `tone`, `canvas`, `outline.edge_darkness`) is set. The logic lives in
  `scripts/assetgen/style_cmd.py`.
- **asset-gen.** `assetgen.py style report --authoring DIR [--style ID] [--json]` is a read-only report of how a game
  style performs: per style and family, the tone (mean luminance and saturation) and palette (share within
  `max_distance` and the distance each output needs) spread over the outputs of the approved runs, the WARN and FAIL rate
  of each `style-*` QA row over the runs' `qa.json`, the rejections by reason, and suggested thresholds
  (`palette.max_distance`, `tone.tolerance`) printed only together with the numbers behind them and marked as a
  suggestion that is not applied. It writes nothing, is deterministic (byte-identical output for the same data) and exits
  0 when the report is printed. It is also a read-only verb of `/rpg-factory:assetgen`. The logic lives in
  `scripts/assetgen/style_report.py`.
- **Asset generation.** Templates can supply an optional UI block with groups, notes as Note nodes, node colors, and row hints. The frontend workflow lays groups out left to right while workflow.json remains unchanged.
- **Effect texture purposes.** Asset-gen gains four core purposes for VFX textures, each with handoff domain `vfx`,
  default family `vfx` and an opaque pure-black background: `vfx-flipbook` (4 x 4 grid of frames), `vfx-noise-tileable`
  (grayscale noise, tileable on both axes), `vfx-trail` (landscape strip, tileable on the x axis only) and `vfx-sprite`
  (one centred glow, flare, puff or debris shape). Alpha extraction, channel packing and power-of-two resize stay with
  the consuming package's import tool, because the gen-run binds the output hashes and the image service ignores the
  requested size.
- **Effect texture QA.** New checks `png-flipbook-grid` (declared columns and rows, dark gutters, no blank cell) and
  `png-black-background` (border luminance below a threshold, optionally per edge), and an `axis` option for the
  `qa.tileable` check (`x`, `y` or `both`).
- **CI plan.** `scripts/ci-plan.py` plans the CI suites from `tests/affected.py`: one matrix row per `{suite, os}`, and
  anything unsure (no usable base, an `affected.py` error, a changed workflow, action, `tests/run-all.sh`,
  `tests/affected.py` or plan file) plans every suite. Covered by `tests/ci-plan.test.sh`.
- **Inline-only run.** `tests/run-all.sh --inline-only` runs only the inline checks (JSON parse, `bash -n`,
  `py_compile`, executable bits, wording greps), so a PR that selects no suite still gets them.
- **Windows suites.** `tests/ci-windows-suites.txt` lists the suites that also run on `windows-2025`; every suite runs on
  `ubuntu-24.04`.
- **asset-gen setup.** New tech skill `comfy-desktop-setup` and `scripts/comfy-desktop-setup.py`: `--check` (read-only, default) and `--apply` set up a local Comfy Desktop instance, the 9router image node (vendored under `templates/assetgen/comfy-node/comfyui_9router/`, signature pinned to `known-nodes.json`) and comfy-mcp for Claude and Codex with the instance's real port; `--generate-test` runs one low-quality image. Never prints the provider key. Windows verified; macOS and Linux paths unverified. Covered by `tests/comfy-desktop-setup.test.sh`, a routing scenario, a dogfood scenario and an eval.
- **Dispatch notes.** Repeatable session notes travel into dispatch specs and onward from task leads; Windows specs
  also flag the Microsoft Store `python3` alias and name the dispatch interpreter when the Store alias is the
  `python3` on PATH or exists in WindowsApps (also behind a `python3` shim). A task lead's `<dispatch>` forwards each
  note as one `--note=<value>` token, so a note starting with `-` survives.
- **Report language.** Registry `workspace.report_language` (Vietnamese here) and `workspace.language_allow` (globs for
  localisation data that may hold non-English text); `skills/delivery/pipeline-defaults.json` carries the matching
  optional setting for workspaces without a registry (unset means the user's own language).
- **Language line.** Every snapshot (not only `--full`) and every spec kind printed by `factory-pipeline.py` carries a
  `Language:` line with the English and report-language halves.
- **Advisories.** `file-guard.py` (Write, Edit, MultiEdit, NotebookEdit into a registered repo, the plugin, a
  `docs/plans/` directory, or a harness plan or memory directory) and the git guard (`git commit` message, `gh pr` and
  `gh issue` text, `orca orchestration send` and `orca agent launch` text) emit an `rpg-factory advisory (warn)` naming
  rule `english-only` and the first offending line. The `hooks/hooks.json` PreToolUse matcher `Agent|Task` runs the same
  check on the prompt an agent is launched with. Advisory only: no hook blocks or asks.
- **Shared detection.** `scripts/lib/english.py` holds the english-only detection used by
  `scripts/checks/english-only.py`, `file-guard.py` and the git guard.
- **Pipeline.** `dispatch --note-file FILE` (repeatable) adds the file's text to the session spec verbatim under
  `Session note file <path>:`; a missing, unreadable or blank file exits 2. The lead spec forwards it as
  `--note-file=<path>`.
- **Pipeline model scope.** A plan may carry an optional `model_scope_widen` list (`agent`, `model`, `efforts`, `basis` `owner-approved` or `necessary`, `reason`) that widens `pipeline.models.scope` for that plan alone, after the registry and the narrow-only personal override. `validate` rejects a malformed entry, `dispatch --model/--effort` accepts a widened model and prints the widening and its basis, and `validate`, `status` and `gate` list every widening so the final report shows it.
- **Portable paths.** Report machine-specific paths in tracked repository text, with an enforcement check and documented exceptions.
- **Delivery pipeline: structured `status --json` fields.** Each task carries `lead_report` (`at`, `sha`, `summary`,
  `current`, or null without a `report` record) and `ready_for_pr` (`ready`, `missing`: the first missing reason, or
  null where no `READY_FOR_PR` note applies), and the top level carries `model_scope_widen` (the plan's widenings,
  `[]` when none), all typed in `docs/schemas/pipeline-status.schema.json`. A run lead no longer parses the task row
  notes or stderr for them; the text output and the stderr `model scope widening:` lines are unchanged.
- **Delivery pipeline docs.** `docs/pipeline-cli.md` documents the `report` verb, the `lead report:` and
  `READY_FOR_PR:` notes of `status` with their conditions, the new `status --json` fields, the `BUSY?` candidates and
  `SLOT` lines of `cleanup`, and every exit code of `scripts/orca-wait.sh`, including exit 6 when its parent process
  is gone.
- **asset-gen model hashes follow extra model paths.** `assetgen.py model-hashes` also hashes the model folders that
  ComfyUI extra model path files name for the hashed kinds (checkpoints, loras, controlnet, upscale_models,
  annotators): `<comfy root>/extra_model_paths.yaml`, the Comfy Desktop `<data dir>/instance-model-paths/<instance id>.yaml`
  of the picked instance, and every `--extra-model-paths FILE` (repeatable; `--no-extra-model-paths` turns off only the
  auto-discovery). The reader covers the subset ComfyUI and Comfy Desktop write (named sections, `base_path`,
  `is_default`, block scalars with several folders per kind) with the standard library only. Folder order follows
  ComfyUI (`is_default` folders first, the last declared first, then the main folder, then the rest); a model name already taken by an earlier
  folder is skipped with a warning, and rows are still reused by size and mtime. A malformed or unreadable file is a
  warning (`extra model paths <file>: ...; file ignored`), not a crash or a failure; an explicit file that does not exist
  exits 2. `--json` gains an additive `extra_model_paths` field and the cache schema is unchanged.
- **Pipeline.** `factory-pipeline.py plan-edit <plan.json> --from <edited copy> [--commit [--message <text>]]` makes the
  atomic plan edit of delivery.md section 8 enforceable: it validates the copy with the `validate` code path and
  replaces the plan (temp file plus `os.replace`) only when there is no error. With `--commit` it stages and commits
  only the plan file, never pushing. An invalid copy leaves the plan, HEAD and the index untouched (exit 1), and a
  missing copy, an `id` mismatch or `--commit` outside a git checkout exits 2. It prints the tasks added, removed and
  changed (paths, acceptance, deps) and the staleness note. This closes the case where `validate | grep && git commit`
  committed an invalid plan because `grep`'s exit code decided.
- **asset-gen model hashes.** `assetgen.py model-hashes [--models-dir DIR | --comfy-dir DIR] [--desktop-dir DIR] [--instance NAME|ID] [--kind K]... [--json]`
  writes the model sha256 cache that `manifest` reads (`<persistent state dir>/comfy/model-hashes.json`, or
  `ASSETGEN_MODEL_HASHES`), so the local-stage manifest records checkpoints, LoRAs, ControlNet, upscale and annotator
  models as verified instead of unverified. It resolves the models directory from `--models-dir`, a headless
  `--comfy-dir`, or the Comfy Desktop instance (`--desktop-dir`, `COMFY_DESKTOP_DIR`, the per-OS default), exits 2 with a
  one-line message when none exists, and writes only Factory state through `fstate`. Files are hashed in 1 MiB chunks, and a
  row is reused without reading the file while its size and mtime are unchanged. The schema stays
  `rpg-factory.comfy-model-hashes/1`: `size` and `mtime_ns` per row and `models_dir` are additive fields the reader ignores.
  A backslash in a model name (ComfyUI on Windows) now reads as `/` in the cache key and the manifest lookup.
- **Pipeline status slots.** `factory-pipeline.py status --json` has a `slots` field (in
  `docs/schemas/pipeline-status.schema.json`): one entry per test slot held by a run in one of the plan's checkouts,
  with slot, pid, winpid, alive, checkout, started and the holder's last progress (check, result, passed, failed,
  updated, age_seconds; null before the first one), the same entries as `cleanup --json`. The stderr `Slots:` lines and
  the text output are unchanged; status still never stops a holder.
- **Run-all slot progress.** `tests/run-all.sh` keeps a `progress` file in its test slot (the check that is running or
  last finished, its result, the passed and failed counts so far, a UTC time); it goes with the slot.
  `factory-pipeline.py status` shows each slot holder's last check, counts and the age of the update, so a live run is
  not mistaken for an orphan. The line still says the user decides and the run never stops it.
- **Pipeline model policy.** `scripts/lib/model_policy.py` gains `resolve_step(policy, step, available_agents,
  avoid=None, prefer=None)`: the first chain entry whose agent is available and in scope, with `avoid` (the
  implementer's family, for review and QA) falling back to `SAME_MODEL (fallback: <agent> unavailable)` when only that
  family is left, `prefer` picking that agent's first entry, and a `why` that names every skipped entry. One role ->
  step table (`step_for`) maps implement grades, QA, review, fix rounds 1 and 2 (risk variants for heavy), subagents,
  lead and planner to their step. `pipeline.models` also gains `lead.handoff_at` (200000), `prices` (empty: the owner
  fills point-in-time USD prices in a personal file) and `token_weights` for a model without a price.
- **Personal routing file.** `$RPG_FACTORY_ROUTING`, else `<state>/routing.json`, in the dev-flow routing format
  (`backend`, `lead.handoffAt`, `prices`, `efforts`, `steps`; `$comment` keys ignored) is translated into the model
  policy before the override file: `steps` replace routes, `efforts` narrow the scope per model, `backend` orca or cli
  sets the runner orca or agent. An unknown key, a model outside the registry scope or a bad effort fails with the
  file and key named. Tests: `tests/model-policy.test.py`.
- **Pipeline dispatch.** `dispatch --step <step>` sets the session's step (implement `mechanical`, `impl`,
  `impl-risk` or `ui-draft`, review and verify `review` or `ui-review`, qa `qa` or `qa-risk`; a step that does not fit
  the phase is exit 2), and the optional plan task field `step` (`ui-draft`: implement on `ui-draft`, review on
  `ui-review`; `ui-review`: review only) is its default.
- **Fix rounds.** `dispatch --phase implement` after one FAIL candidate of the task (a subtask: its own plus the
  task's) runs step `fix-1`, after two `fix-2` (heavy: `fix-1-risk`, `fix-2-risk`), and after a third FAIL with no later
  PASS refuses with exit 1 `BLOCKED: task <id> has <n> FAIL verdicts (two fix rounds spent): report to the run lead`,
  dispatching and recording nothing (a later PASS keeps it at `fix-2`). `--fix-round N` (0-2) overrides the count.
  `status` shows the same BLOCKED note with no next command, for a task and for a subtask with verdict records.
  Docs: `docs/pipeline-cli.md` "Fix rounds".
- **Routing verb.** `factory-pipeline.py routing check [--file F]` validates the registry routes plus the personal
  routing and override files, or one dev-flow routing file over the registry (exit 0 `routing: OK`, exit 1 with one
  `routing: ERROR` line per problem); `routing show [--plan P] [--file F]` prints each agent's availability and each
  step's resolved entry with the skipped entries. Docs: `docs/pipeline-cli.md` "routing".
- **Pipeline.** `factory-pipeline.py context [--cwd D] [--transcript F]` prints the context size of a session's last
  turn against `pipeline.models.lead.handoff_at` (`context: N tokens / handoff_at M`, `HANDOFF` at or over it,
  `UNKNOWN` with the reason without a usable transcript), read from the newest Claude Code transcript of the directory
  (`CLAUDE_CONFIG_DIR`, else the home `.claude`) or the newest Codex rollout whose recorded cwd matches (`CODEX_HOME`,
  else the home `.codex`); `status` and `orca-wait` end with the same `Context:` line for the run lead's checkout, and
  the task lead prompt hands off to a fresh lead session once it says HANDOFF, so a long lead no longer runs into its
  context limit unnoticed.
- **Pipeline.** `factory-pipeline.py cost <plan> [--json]` sums token usage per task and model over the transcripts of
  the plan's checkouts (the run lead's checkout and every task, child and integration worktree), in USD where
  `pipeline.models.prices` has the model and as weighted tokens by `token_weights` otherwise, labelled as such. Both
  verbs are read-only and never print message text (`scripts/lib/context_usage.py`; tests in `tests/pipeline.test.sh`
  case `context-cost` on synthetic transcripts under `tests/fixtures/context-usage/`).
- **run-all result record.** Every admitted `tests/run-all.sh` run (past the lock or slot) writes its arguments into its slot or lock directory at start
  and a JSON result record (checkout, arguments, start and end time, exit status, pass, fail and skip counts, summary
  line, failed check names and the last 40 output lines of each failure) under the persistent run-all state directory at exit, also when the wrapping command was
  stopped (INT, TERM, HUP). The newest 20 records of a checkout are kept.
- **`tests/run-all.sh --last-result [--checkout DIR]`.** Prints the newest result record of a checkout read-only, so a
  later session reads the result of a run whose terminal is gone.
- **Duplicate run guard.** A second targeted run of the same checkout with the same arguments while the first is alive
  starts no copy: it names the holder (slot, pid, winpid, started, arguments) and exits 4; with `--attach` it waits for
  the holder, prints its record and exits with its status (5 when the holder died without a record).
- **Operating lesson.** `parallel-work.md` tells sessions to check the slot directories and read the result record
  before rerunning a tier command whose wrapper is gone.
- `tests/run-all.sh` names its persistent result record in its last output line, so a caller that keeps only the tail
  of a run's output can still find the FAIL blocks (`tests/run-all.sh --last-result`).
- **Pipeline.** `nudge <plan>` also lists STALLED Orca workers of the task leads' Runs (task `orca_run`, or the new
  repeatable `--orca-run RUN_ID`): a running worker whose agent terminal has been silent for at least `--stall` seconds
  (default 900) and that no human prompt holds (`observation.agentWait`) prints
  `<run>  <dispatch>  idle <n>s  STALLED  no turn start` (its dispatch input ended `turn_unobserved`) or
  `... turn ended without worker_done`, followed by re-dispatch advice (read the terminal, `worker-stop`, dispatch a
  fresh session with the same phase, `worker-release`). Settled or released workers are skipped, a recently active one
  is `ok  active`, missing data is no opinion. The check is read-only: `--send` still applies only to an unsubmitted
  start prompt, nothing is written for a STALLED row and the exit code is unchanged.
- **Tests.** `tests/run-all.sh` has a suite registration inline check (it runs with every mode that runs the inline
  checks, including `--affected` and `--inline-only`): every `tests/*.test.sh` must be named on a run line or listed in
  the commented `SUITE_EXEMPT` list with its reason, and an exemption whose file is missing or that also has a run line
  fails too. The only exemption is `tests/orca-wait.test.sh`, which `tests/parallel-policy.test.sh` runs nested (case
  `orca-wait`). `tests/run-all-parallel.test.sh` covers the guard on a temp tree.
- **vfx-graph skill.** New tech skill `rpg-factory:vfx-graph` (used by `unity-package` and `vfx`): how an effect is
  authored with com.cuvara.vfx - the recipe format and ops, catalog before writing, describe to learn from existing
  graphs, build and apply, texture import, the Sandbox project and the `Tools~/vfxcli.py` sequence, deterministic
  capture, reading a contact sheet and `stats.json`, and a review checklist. References `recipe-format.md`,
  `capture.md` and `vfxgraph-review.md`; every pitfall cites a recorded failure in UnityVFX
  `Documentation~/AUTHORING.md`. A route for a UnityVFX recipe or `.vfx` path names lead `unity-package` and tech
  `vfx-graph`.
- **Pipeline.** `factory-pipeline.py agents` reports whether Codex trusted the plugin's Codex hooks
  (`hooks/codex-hooks.json`) for each plan checkout that has them: one warning line
  `codex hooks: RECORDED|UNTRUSTED|UNKNOWN in <checkout>: <note>` after the availability table, and with `--json` the
  same rows in `codex.codex_hooks_trust` (under the codex entry, so every top-level value stays an agent). A Codex
  session in a checkout whose hooks it has not trusted stops at "Hooks need review"; the UNTRUSTED note names the
  events and the one-time trust step (or `agents --down codex` and dispatch on Claude). The check reads the
  `[hooks.state.'<key>']` tables of the Codex config only: it never writes the config, never prints a hash and never
  changes Codex availability; an unreadable config or hooks file reports UNKNOWN with the reason
  (`docs/codex.md` "Hooks trust prompt").
- **Delivery pipeline: stacked handoff and merge order.** `dispatch --phase lead` for a stackable task prints
  `git worktree add --no-track -b <topic>-<id> <path> <dependency tip SHA>` for a sibling worktree beside the
  integration checkout (never a child of the dependency's worktree), `orca worktree set` with the integration checkout
  (else the main checkout) as parent, then the launch; the lead prompt says to implement now and run no verify, review
  or QA dispatch before `status` clears it. `status` notes and `cleanup` `STACK` lines (`stacked` in `--json`) name the
  stacked siblings and the merge order into the topic: dependency first, then each dependent (`git merge --no-ff`),
  `git branch -d` only after its merge. Tier XS and no-worktree tasks keep the unchanged handoff.
- **Delivery pipeline: stacked dispatch gate.** A stacked task's `dispatch --phase verify|review|qa` exits 2 until its
  dependency's review PASS SHA is in the candidate (the reason names the `git merge`, never a rebase), and `verdict`
  refuses a review or QA PASS on such a SHA (FAIL is still recorded). The gate blocks a dependent integrated before (or
  together with) its dependency and a dependent whose review PASS lacks the dependency's PASS SHA; a clean merge of the
  dependency into the dependent is a sync merge and no longer makes the dependency's review STALE (its conflict
  resolutions still do). `status` notes `verify waits: <reason>` with the merge as next, and `integrate <dep> first`
  for a reviewed dependent whose dependency is not integrated yet (dependency first, then `git merge --no-ff`).
- **Delivery pipeline: stacked dispatch (base, record, status).** A task whose one dependency in the same repo is still
  a candidate or reviewed (every other dependency integrated) no longer waits: `factory-pipeline.py status` lists it as
  ready with `stackable on <dep>@<sha>`, and `dispatch --phase lead` starts its task branch from that dependency's tip
  and records the SHA in `<task>__stack.json` (outside the task fingerprint, so verdicts stay valid). Review, verify and
  per-task QA of a stacked task use the newest dependency SHA in its HEAD as `--affected --base`, so they see only the
  task's own delta. `status` shows `stacked on <dep>@<sha>` and, when the dependency moved, `<dep> now at <sha> not in
  HEAD` with the `git merge` command as next. Two in-flight dependencies, tier XS and no-worktree repos never stack.
- **Delivery pipeline: sync of a moved dependency.** New verb `sync <plan.json> --task D [--send]`: for each stacked
  dependent whose HEAD lacks D's latest SHA (its task branch tip, else its review PASS) it prints the `git merge` the
  dependent needs (never a rebase) and records `<dependent>__sync.json`; `--send` also sends an Orca `status` message to
  the dependent's lead (`run:<task orca_run>`, else `@worktree:<id>`). `status` shows `sync: D moved to <sha>` until the
  dependent's HEAD contains the SHA, a stacked task lead merges it at each subtask boundary, and every task lead in a
  worktree repo runs `sync --send` after each new candidate. Without Orca it prints the commands and exits 0.
- **Pipeline.** `factory-pipeline.py nudge <plan.json> [--task ID] [--idle SECONDS] [--send]` finds a session whose start
  prompt stayed unsubmitted in its Orca terminal (a verify session once sat idle for about 30 minutes until the run lead
  pressed Enter). For each task with a live worktree it lists the Orca terminals of that worktree and marks one `STUCK`
  only when its screen still shows `Read your task spec at <a spec file of this plan>` (also when Orca wraps the line),
  it has had no output for the idle time (default 120 seconds), and the task made no commit, report or verdict since
  that spec file was written. Without `--send` it prints one row per terminal and the exact `orca terminal send`
  command; with `--send` it sends one carriage return per stuck terminal and records it in `<task>__nudge.json`. A spec
  that was already nudged is never sent again and is reported as `nudged, still stuck: relaunch the session`; `status`
  then shows a `stuck?` note on that task until it makes progress. Without Orca the verb prints a note and exits 0.
- **doctor.** `doctor` names the two machine-setup faults that made task QA report NOT_RUN on Windows: `python3` in Git Bash resolving to the Microsoft Store stub (WindowsApps) and a missing `jq`, each with a fix hint (a PATH shim).
- **scripts/README.md.** Lists `tests/assetgen.test.sh` with its `--case` groups (`--list-cases`) and names the two conventions a new check must meet: the UTF-8 stdio block (`tests/compat.test.sh`) and the workspace reader guard (`tests/workspace-default.test.sh`).
- **run-all: `--affected --base B --within L` (scoped task QA).** Only the comma-separated suites and gated scripts in
  `L` run (the names `--only-suites` accepts), each limited to its affected cases (`--case`, as `--affected` passes
  them; every case when `tests/affected.py` gives none). A named suite the change does not reach still runs with all
  its cases: it is the task's explicit check. The suites the import closure selects outside `L` do not run and count as
  not affected; one line before the checks names them (`left to CI: N suites (a, b)`, or `left to CI: no base found`
  when no base resolves and only `L` runs). The inline checks keep the `--affected` rule. Exit 2 without `--affected`,
  with an empty list, with an unknown or release-only name, and together with `--only-suites`, `--only-cases`,
  `--inline-only`, `--release`, `--workspace-only` or `--list-suites`.
- **run-all: `--workspace-only --base B` (scoped integration QA).** Runs only the workspace checks the change reaches:
  each is gated like a suite by its inputs, and the two `claude plugin validate` lines by the key
  `claude-plugin-validate`; the others count as not affected. A change that reaches none of routing, skill or registry
  inputs no longer pays for the routing replay, the routing properties and the facts re-probe. It takes no test slot.
  Without `--base` (or when no base is found) every workspace check runs as before, and `--release` still runs
  everything.
- **run-all: per-check durations.** The result record (`rpg-factory.run-all-result/1`) gains `durations`, a list of
  `{name, seconds, status}` (`pass`, `fail` or `skip`) in run order: one entry per check line and one per block
  (`block <function>`); syntax lines, lines inside a block and suites reused from a PASS record have no entry. The end
  summary prints `slowest checks:` with the five slowest after the wall-time line. Both work at `-j 1` and `-j N`, and
  an interrupted run's record holds the checks that ended before it.
- **Asset generation.** Add the staged turnaround template with grouped stages and mild sharpening, plus the ref-3d-character and prop-2d purposes. The prop-2d purpose renders with staged-icon.
- **Staged image edit.** Added Prompt, References, Generate and Output groups with a Note each; style-lock anchors still batch after the reference.
- **Staged sprite.** Added Prompt, Generate and Output groups; defringe remains in finalize.
- Added staged-environment for wide concepts and scenes with a thumbnail readability preview, staged-texture with a square tile resize and raw preview, and the scene-2d purpose for wide environments or scenes with an art2d handoff, forbidden alpha, and area size QA.
- **Asset generation.** Add the core template `hybrid-character` for the purposes ref-3d-character, ref-3d-turnaround and sprite-2d, the template `resolve --profile local-8gb` routes them to (`scripts/assetgen/data/template-profiles.json`). The API image node makes the base sheet or pose; a local SDXL stage refines it at 1024 px wide with IPAdapter conditioning from the approved character anchors (`anchor_target`) and one Canny ControlNet, batch 1 and a tiled VAE decode, then a 4x upscale model, a resize to `output_width` and a cut-out feed the one SaveImage. The reviewed prompt is one node feeding the image node and the positive encoder; the seed is a render param; the requires block declares profile local-8gb, the three node packs and the model files by name. The cut-out pack downloads its own InSPyReNet weight on its first run, which `requires.models` cannot declare, so get the user's yes or place the weight before the first run. A pose or depth ControlNet is the intended swap once known-nodes has that preprocessor. UNTESTED on RTX 5060: the local branch is untested on the RTX 5060 8 GB target hardware; nothing was generated or measured, sampler values are starting points to tune in the live task, and the user will test on that machine after merge.
- Added the core template hybrid-environment for scene-2d, concept-2d and texture-tileable under the local-8gb profile: the 9router image node makes the API base, a local SDXL refine at 1024 px adds the IPAdapter style anchors (the template's anchor_target) and one Canny ControlNet at strength 0.45, then a tiled VAE decode, a 4x model upscale, previews and one SaveImage, with no cut-out; one reviewed prompt feeds the image node and the positive local encoder. The local branch is UNTESTED on the RTX 5060 8 GB target machine: nothing was generated or measured, peak_vram_gb and the sampler values are declared starting points, and the user tests it on that machine after the merge.
- **Asset-gen template `hybrid-icon-ui`.** A core workflow template for the icon and ui-element purposes under the
  local-8gb profile: the API image node makes the base image, a local SDXL stage refines it at low denoise with
  IPAdapter conditioning from the approved style-lock anchors (`anchor_target` is the IPAdapter image input, no
  ControlNet), then a tiled 4x upscale, a downscale to 2048 px and a cut-out that gives the saved image its alpha.
  Previews show the API base, the refined image and a 64 px view; exactly one SaveImage writes the `-final` file. The
  one reviewed prompt node feeds the API node and the positive encoder, and the template declares its `requires`
  block (profile, packs and model files by name). UNTESTED on RTX 5060: the local branch is untested on the target
  hardware (RTX 5060 8 GB); nothing was generated or measured, `requires.peak_vram_gb` is a planning estimate, and the
  sampler values (IPAdapter weight, steps, cfg, sampler, scheduler, denoise) are starting points to tune in the live
  task. The user will test on the RTX 5060 8 GB machine after merge.
- **Asset generation.** Added staged-icon and staged-ui-element workflows. The icon workflow previews readability at 64 px, and the UI workflow previews a 256 px top-left crop for the nine-slice border.
- **asset-gen.** Core template `local-variation` for `prop-2d` and `image-edit` (choose it with `--template
  local-variation`): a seeded low-denoise SDXL variation of an approved base image with IPAdapter style anchors
  (`anchor_target` IPAdapterAdvanced.image), fixed seed and sampler as rendered params, tiled VAE decode, the base
  alpha joined back, previews and one SaveImage; no API call and no credit; requires profile local-8gb. UNTESTED on
  RTX 5060: the local branch has not run on the target hardware, nothing was generated or measured; the owner tests
  it on the RTX 5060 8 GB machine after merge.
- **Tests.** `tests/assetgen.test.sh` reads a variant's own cases file `cases/<purpose>--<template>.json`, converts
  every variant's workflow.ui.json back to workflow.json, renders every core template that declares `anchor_target`
  with style-lock anchors (anchors reach the target, graph-lint --run passes, render --run is byte-identical on
  repeat), and expects a core template with a local `requires.profile` to FAIL `graph-lint --profile api-only`.
- **UnityVFX repo.** The UnityVFX repo (`com.cuvara.vfx`) is registered: `repos.unityvfx` and the engineering
  modules `unityvfx.runtime`, `unityvfx.editor`, `unityvfx.sandbox`, `unityvfx.tests`, `unityvfx.package` and the
  fallback `unityvfx.root`, with `.meta`, asmdef, recipe and package checks, the external checks `sandbox-capture`
  and Unity tests (NOT_RUN or HUMAN_REQUIRED without an editor), and the obligation that a recipe change rebuilds
  its `.vfx` and its capture. Facts record the Sandbox editor, VFX Graph and Sandbox Unity-MCP versions; the dev tool
  `unity-mcp-cli` and the known issues `vfx-graph-internal-api` and `unityvfx-untagged` are added.
  `unity-package` owns the modules and documents the package (scope row and package map).
- **Untagged packages in the status scripts.** `factory-status.py`, `pin-plan.py` and `package-ready.py` know
  `com.cuvara.vfx` and report a package with no tag and no client pin as untagged and unpinned, instead of failing
  or reporting it READY.
- **VFX commands.** `/rpg-factory:vfx-plan` (also `factory-cmd.py vfx-plan`) prints the deterministic plan of one VFX
  effect through its five production steps (style profile, textures, recipe, capture, record) from
  `scripts/vfx/vfx_plan.py`, and `/rpg-factory:vfx-lint` (`factory-cmd.py vfx-lint`) lints a
  `<Name>.vfxrecipe.json` against the project's vfx-style profile with `scripts/vfx/vfx_style.py lint`. Both are
  read-only and support `--json`. `vfx-lint` resolves a relative `--style` or `--spec` under the workspace authoring
  repo, prints a short summary (or the `rpg-factory.vfx-lint/1` JSON) with the lint exit code, and refuses every
  writing option (`--out`, `--output`, `--write` and their prefixes). Both verbs are listed in `help` with an example.
- **VFX style profile.** New artifact kind `vfx-style` (`docs/schemas/kinds/vfx-style.schema.json`, skeleton
  `templates/vfx/vfx-style.md`): one binding profile per project with the palette and colour ramps per element, HDR
  intensity bands per importance tier (primary, secondary, ambient), phase timing ratios (anticipation, impact,
  dissipation), texture conventions, allowed outputs, blend modes and shaders, per-platform budgets, the capture
  viewing conditions and the asset-gen style the effect textures use. `docs/schemas/vfx-capture.schema.json` mirrors
  the com.cuvara.vfx capture statistics (`cuvara.vfx-capture/1`).
- **Registered kind `vfx-style`.** `registry/domains/vfx.json` lists `vfx-style` in the VFX domain's artifact kinds,
  maps it to its kind schema and gives it the VFX direction lifecycle, so `artifact-lint` accepts the template and
  profiles; `tests/vfx-workflow.test.sh` lints the fourth VFX template.
- **VFX lint.** `scripts/vfx/vfx_style.py show` prints the resolved profile; `lint --style <profile> --recipe <file>
  [--inspect <file>] [--stats <file>] [--spec <file>]` grades one effect against it and prints
  `rpg-factory.vfx-lint/1` with one row per rule (recipe schema and VFX Graph version, timing sum and ratios, HDR
  intensity, palette, texture size, flipbook grid and colour space, output type, blend mode, shader, capacity, system
  count, texture memory and alive peak against each platform budget, capture conditions, recipe hash, spec match),
  each PASS, FAIL, WARN or NOT_AVAILABLE when its input is absent. Exit 0 no FAIL, 1 a FAIL, 3 a required input
  missing, 2 usage. The result names the recipe it graded (`inputs.recipe` with `path` and `sha256`).
- **VFX production plan.** `scripts/vfx/vfx_plan.py` (`rpg-factory.vfx-plan/1`, rules in `scripts/vfx/data/plan.json`)
  reports for one effect the state of the five production steps (style profile, texture gen-runs, recipe and built
  asset, capture and lint, vfx-asset record; a lint result of another recipe is STALE), the missing inputs and the lead route, and writes nothing. Exit 0 PLAN
  or NOT_VFX, 3 NEEDS_CONTEXT, 2 usage.
- **VFX Graph adapter.** `scripts/adapters/vfx/vfxgraph.py` reads a text-serialized `.vfx` asset and its `.meta`
  (asset GUID, system capacities, referenced GUIDs) and optional capture statistics, and checks that the statistics
  belong to the asset; `scripts/adapters/vfx/unity.py` stays for Shuriken prefabs. None of the scripts needs Unity or
  the network.
- **Suite `tests/vfx-production.test.sh`.** A PASS and a FAIL case for every lint rule, NOT_AVAILABLE and the exit
  codes, the plan states and step states, that the plan writes nothing, the adapter on a fixture `.vfx`, and a
  sandbox in which any socket or subprocess use fails.
- **VFX style module.** Module `authoring.vfx-style` (authoring `vfx/style/`) holds the project's `vfx-style`
  profile, with the artifact-lint, artifact-trace and VFX quality checks of the other VFX modules.
- **Gate `vfx-visual-review`.** New human gate in `registry/core.json`, listed in `domains.vfx.human_gates`: a person
  judges the look, readability, overdraw and frame time of an effect in Play mode; agents never record this review.
- **UnityVFX effects modules.** `registry/engineering/unityvfx.json` registers `unityvfx.effects` (`Effects/`, with
  the recipe lint and the obligation that a recipe change rebuilds the `.vfx` and its capture), `unityvfx.library`
  (`Library/`) and `unityvfx.samples` (`Samples~/`), owned by `unity-package`. The `vfx-spec-to-impl` handoff gains
  the copy `unityvfx:Effects/`.
- **Showcase event ids.** `domains.vfx.engineering_event_ids` gains `vfx.showcase.chain-lightning` and
  `vfx.showcase.ground-slam`, described in the new `engineering_event_descriptions` map as showcase triggers of the
  UnityVFX Showcase scene, not gameplay bindings.
- **Production evidence on `vfx-asset`.** Optional `capture` (stats hash, seed, alive peak, contact sheet hash),
  `style` (profile id and blob revision), `textures` (gen-run id, output hash, named transform, game texture hash)
  and `lint` (state, report hash); `vfx-spec` gains an optional `style` profile id. The VFX templates show the
  fields.
- **VFX quality checks.** `scripts/checks/domains/vfx.py` adds `vfx-style-profile` (the profile resolves with
  `scripts/vfx/vfx_style.py`, is binding and the only live one), `vfx-spec-style` (spec budgets and phase shares within
  the profile's bands), `vfx-asset-capture` (capture evidence well formed and equal to its `stats.json` when found;
  a `.vfx` asset without capture evidence is HUMAN_REQUIRED), `vfx-asset-style-lint` (the lint is bound to the
  profile's current blob revision and the capture's stats hash and is recomputed with `vfx_style.py lint`; a mismatch
  is FAIL) and `vfx-asset-textures` (every game texture traces to an approved gen-run that recorded its output hash,
  else FAIL past draft). Look, readability, overdraw and frame time stay HUMAN_REQUIRED for every `vfx-asset`
  (`vfx-visual-review` for non-`.vfx` assets).
- **VFX production architecture doc.** `docs/architecture/vfx-production.md` describes the chain from the vfx-style
  profile through textures, recipe, capture and vfx-lint to the human review and the `vfx-asset` record: which repo
  owns each leg and what stays `HUMAN_REQUIRED`. `docs/architecture/README.md` links it.
- **vfx-graph touchpoints.** `rpg-factory:vfx-graph` is named in the factory-core skill table, the skill-contract
  diagram, the README diagram, tables and counts, and `docs/architecture/overview.md`.
- **vfx-graph routing and dogfood coverage.** `tests/routing.test.sh` has scenarios for a UnityVFX recipe and `.vfx`
  build (unity-package leads, tech vfx-graph), an editor verb, runtime-only code (no vfx-graph) and an authoring
  `vfx/assets` path; `tests/fixtures/routing-golden.json` carries the new cases; `tests/dogfood.sh` gains the
  `tech-vfx` effect scenario; `evals/vfx-graph-effect/` adds a prompt and five graders.
- **Operating lesson.** `skills/factory-core/references/parallel-work.md`: a `terminal_handle_stale` answer from
  `orca terminal read` does not prove a task lead ended; check `orca orchestration worker-list --run <its run>` and
  the lead's own Run messages before dispatching a replacement lead.
- **Backlog.** `docs/plans/backlog.md` topic `vfx-graph-production-followups` lists ten follow-ups from the
  vfx-graph-production plan.
- **Pipeline gate.** `factory-pipeline.py gate` now also checks each run lead file (plan, report, backlog) on the integration HEAD with the English-only rule of `scripts/lib/english.py`, honouring `tests/fixtures/english-allow.txt` from the same HEAD, and blocks with the file, the first offending line number and the rule, so a non-English line is caught before the PR and not only by CI. `status` shows the same blockers as `gate blocker:` notes.
- **VFX craft knowledge.** `vfx-graph` gains `references/critique.md`, a graded PASS/WARN/FAIL rubric (A gameplay read,
  B craft, D VFX Graph) adapted from scenario-labs/skills with a VFX Graph 17.3 to 17.6 version note; `vfx` gains
  `references/techniques.md`, layered technique recipes per effect family and timing, each line citing its source;
  `recipe-format.md` lists recipe pitfalls from vfxagent and akiojin. `THIRD-PARTY.md` records the sources and their MIT
  licence. `tests/vfx-production.test.sh` checks the new files, their sources and the loop requirement.

### Changed

- **Affected suites.** A change to `scripts/lib/rpgf_guard/__init__.py`, the package `scripts/lib/gitguard.py` loads by a
  static `spec_from_file_location` path, now selects the suites that reach `scripts/lib/gitguard.py` instead of every
  suite: the loader gives the loaded package an importer edge. A package loaded by a computed path stays unsure, and the
  suite reuse hashes keep the conservative rule. The lines of `tests/affected.py` are wrapped to 120 characters.
- **asset-style.** The skill now carries the style workflow: art-bible-first bootstrap (camera, palette, lighting,
  proportions, material rules, negative prompts), a rights-clean reference set, exploration runs, anchors and
  rejections picked by a person, and style init, derive, bump and report. The asset-gen reference `style-lock.md` moved
  into it, and `asset-gen/SKILL.md` now points to `rpg-factory:asset-style` instead.
- **Asset generation docs.** The asset-gen, comfyui and asset-style skills and the assetgen domain doc document batch runs (repeated `run_workflow`, `--max-outputs`), the `discard` verb and `finalize --discard-qa-fail`, `finalize --pixel-grid`, and experimental sheet mode (`sheet-hint`, `slice`, `--rows`/`--cols`), with the full finalize step order.
- Asset generation: the spend budget follows one rule with and without a sheet. It counts generations made, so a discarded output still counts (a discard never refunds a generation) and a sliced sheet counts as one generation whether or not its cells were discarded. `budget` text says how many counted outputs are discarded (`N used (n outputs, d discarded + f failed attempts)`); `budget --json` and finalize's `budget` key add `discarded`, and `sheet_cells_discarded` next to `sheet_cells` when the run has a sheet.
- Asset generation: the `- Sheet:` line of `run.md` counts the cells that are still outputs and names the discarded ones separately (`-> N outputs, D discarded (sheet.json, discards.json)`).
- Asset generation: `style report` counts distinct selected anchors and selected anchor copies separately in the `tone.tolerance` suggestion (`--json`: `anchors` and `anchor_copies`; text: `<a> selected anchor(s) (distinct); <c> selected anchor copy/copies`), so one anchor selected by two runs is one anchor and two copies.
- Asset generation: the engine writes and reports fetch evidence without a host. `finalize` rewrites an older `<run>/fetch.json` so every URL keeps only its path and query (the part the output filter classifies files by), and the run record names no scheme, host or port. A `fetch.json` that still has hosts keeps working, and a host-free one filters the same files.
- Asset generation: a model kind `annotators` (preprocessor and annotator models, for example the `DepthAnythingPreprocessor` and `DWPosePreprocessor` files) is part of the local node registry, an extra model kind a template may name in `requires.models` (like `loras` and `vae`, it is not in the hardware profiles' model list, so the ComfyUI Desktop setup check is unchanged) and the local provenance record, so such a model is recorded with its node, name and sha256 like a checkpoint, LoRA or upscaler, and an unknown preprocessor kind, node or undeclared pack still fails lint. The disabled DWPose model inputs (`None`) are not recorded as models.
- Asset generation: provenance and the graph style lint treat `KSamplerAdvanced` like `KSampler`: the sampler row (its `noise_seed` is recorded as `seed`, with steps, cfg, sampler and scheduler), the generation inputs, the requested size, the literal CLIP text check, the ControlNet and tiled-VAE walks and the local registry all cover it.
- Asset generation: `lint` reads `known-nodes.json` once per invocation instead of once per template; the lint and graph-style results are unchanged.
- Asset generation: the `- Fit:` line of `run.md` and the fit and defringe docstrings in `assetgen.py` describe what the code does (fit pads alpha-channel outputs with a mismatched orientation and keeps the originals in `raw/`; defringe keeps its input in `outputs-raw/`).
- Asset generation templates: `ui.positions` places chosen nodes of a template's `workflow.ui.json` layout. The hybrid and local templates (`hybrid-character`, `hybrid-environment`, `hybrid-icon-ui`, `local-variation`) use it so no wire crosses an unrelated node; only node positions changed, never nodes, links, params or widget values, so the golden workflows are unchanged. A render that adds style-lock anchor nodes to such a template drops `ui.positions` and uses the computed layout, so the added References nodes never overlap the fixed groups.
- **comfy-desktop-setup.** The skill's ordered steps now end with an explicit step 6 that saves `hardware-profile.json`
  with the existing `comfy-desktop-setup.py --check --json` redirect (exit 3 is expected), and the skill states that no
  command in this repo writes the model-hash cache yet, so local model sha256 stay unverified until one exists.
  `tests/comfy-desktop-setup.test.sh` runs the documented save step into a temp state dir.
- **Docs.** `docs/architecture/multi-discipline-factory.md` states the current number of tech skills, counted from the
  registry.
- **Asset-gen lint checks render targets.** `assetgen.py lint` now FAILs a template whose `anchor_target` names a
  missing node or input or an input that cannot take anchors, or whose `primary_node` is missing or not a generation
  node (or that has more than one NineRouterImage and no `primary_node`), with the messages render already used;
  before, only render refused it. Render behaviour is unchanged.
- **asset-gen.** The comfyui skill's Idioms gain an authoring rule for comfy-mcp: only the rendered graph of the
  purpose's template (core or a game-layer `extends`) runs; it passes `lint`, `graph-lint` and a live
  `validate_workflow` before any `run_workflow`; a graph patched with `set_workflow_slot` or edited by hand runs only
  after a new `render`; and no free-form graph runs (a gallery template or `generate_image`). asset-gen step 6 now runs
  `assetgen.py graph-lint --run <run>` before `validate_workflow` (exit 1: no `run_workflow`), its Rules name the
  authoring rule, and the review checklist requires `workflow.json` to be graph-linted as well as validated live.
- **Asset-gen skills.** `asset-gen`, `comfyui` and `comfy-desktop-setup` now state the rules for hybrid and local ComfyUI workflows: read the `gpu`, `torch` and `profile` rows of `comfy-desktop-setup.py --check` first, resolve with `--profile`, never run a local template on a lower profile, graph-lint the template with `--profile`, never install a pack or download a model without the user's yes, and report the profile, the local models and the seed. The old "no local models" sentence is superseded for machines whose profile meets a template's `requires.profile`. A post-process node may now produce the deliverable when the purpose needs it, named per template. `comfy-desktop-setup` documents the new `comfy-cli`, `gpu`, `torch`, `profile`, `packs` and `models` rows and the exact command that saves `--check --json` as `<state>/assetgen/hardware-profile.json`, which `resolve --profile auto` reads and nothing else writes.
- **Untested on target hardware.** The local and hybrid branch is UNTESTED on RTX 5060 (8 GB): the user tests it after merge. No generation, VRAM number or quality result is claimed.
- **asset-gen.** The `asset-gen` (step 6) and `comfyui` run sequences call `fetch_outputs` again with `url_only=true`
  right after the fetch and save its result verbatim as `<run>/fetch.json`; the domain doc states the observed
  PreviewImage behaviour and the `previews/` rule instead of calling it unverified.
- **Asset generation.** Icon and sprite-2d outputs are padded to the expected aspect when needed.

- **Asset generation.** Lint refuses a game layer inheriting `qa.size.fit` pad from icon or sprite-2d while overriding `qa.size.mode`, alpha or allow_swap incompatibly; set `qa.size.fit` none in that game layer.
- **asset-gen.** `assetgen.py` hooks `style derive` up through the return value of `style_cmd.add_parsers` instead of
  reading argparse private attributes (`_actions`, `_SubParsersAction`); `style derive` behaves as before.
- **Asset generation docs.** The asset-gen domain doc and `scripts/README.md` now document `assetgen.py style init`, `derive`, `bump` and `report` and the external anchor (`promote-anchor --external`) with its human gate: a person activates the anchor and attests its source.
- **Asset-gen tests.** `tests/assetgen.test.sh` reads the core purposes, styles and templates from
  `templates/assetgen/` instead of hard-coded lists: the core list count, the full lint PASS count, the listed-id
  check, the golden render and `workflow.ui.json` loops, the template prompt-link loop and the style lock data
  checks. Extra render params (the `image-edit` reference image) come from an optional
  `tests/fixtures/assetgen/cases/<purpose>.json`, which can also name template variants rendered against
  `golden/<purpose>--<template>.json`. A new core purpose or template no longer needs an edit of the test; the
  assertions and the pass count are unchanged.
- **asset-gen.** The asset-gen and comfyui skills, the asset-gen domain doc and `scripts/README.md` now describe
  `finalize` in place of the separate defringe, embed and qa chain, the light review tier, and the `budget` check
  before each `run_workflow`; the comfyui skill and the domain doc state that image QA reads the real returned size.
  The conclusion of `docs/plans/assetgen-batch/probe.md` is reworded to one unambiguous decision: the optional node
  `n` parameter is dropped (the gateway ignored `n` greater than 1) and batch variants are separate calls.
- **asset-gen.** The domain doc `docs/architecture/domains/assetgen.md` gains a "Generation data" section: the ten core
  purposes with their default template and handoff domain, the seven staged templates and the legacy `image-generate`
  and `image-edit`, the template ui block, the workflow style guide with every `graph-lint` rule id, the node registry
  and `nodesync.py`, and the limits (API and core image nodes only, no generation quality from extra nodes,
  `PreviewImage` files through `fetch_outputs` unverified until the live end-to-end run). Its quality rules add
  `gen-run-workflow-style` (WARN), and the skills section names `graph-lint --run` before `validate_workflow` and the
  comfyui authoring rule.
- **asset-gen.** The domain doc moves `finalize` out of the gen-run record fields into its own paragraph, and the
  fringe repair now reads `defringe --force`, then `finalize`, then both image reviews again, as the skills do.
- **asset-gen.** `scripts/README.md` names the new `assetgen.py` verbs and modules.
- **asset-gen.** The `asset-gen-icon` eval criteria follow the staged template flow: `graph-lint --run` before
  `validate_workflow`, `budget` before `run_workflow`, `finalize` after `fetch_outputs`, and the light review tier in
  which Claude's own image review is optional.
- **Suite jobs run the planned cases.** A CI suite job passes the cases `scripts/ci-plan.py` planned to
  `tests/run-all.sh --only-cases` (handed to the suite as `--case`), so a suite with a case map runs only the affected
  cases; a plan row with `ALL` runs every case, and a case subset publishes no suite PASS record.
- **Dispatch base.** `workflow_dispatch` gains a `base` input (a sha or a ref the checkout has, e.g. `origin/main`) used
  when `full` is false, so such a run plans only the suites affected since that base; an empty or unusable base still
  plans every suite.
- **CI workflow.** `.github/workflows/tests.yml` runs one matrix job per affected suite (`plan` job, then `suite`) instead
  of the whole `run-all` on every PR; the inline checks run on both OSes. `workflow_dispatch` with `full=true` (the
  default) runs every suite. A release runs the full matrix on its commit besides the local
  `tests/run-all.sh --release` gate (`docs/releasing.md`).
- **Required check.** `ci-ok` is the single required check: branch protection must require only `ci-ok`. The old
  `run-all (no workspace, <os>)` checks no longer exist, and the per-suite job names change with every plan.
- **QA policy wording.** `factory-pipeline.py` QA specs and the `qa_tiers` description follow the
  affected-only CI: CI runs the affected suites per change, `ci-ok` must be green before merging, and
  `workflow_dispatch` with `full=true` runs every suite.
- **Merge gate wording.** `skills/delivery/references/delivery.md` calls CI the merge gate (`ci-ok`) in the QA tiers
  table and bullet, because CI runs only the suites a change affects.
- **Pipeline.** Detect Codex availability from its Orca account, login, or authenticated API provider.
- Pipeline routing reads the Codex config through the shared codexconfig reader; behaviour is unchanged.
- **Registry.** The `comfyui` and `comfyui-desktop` service ports are marked as hints (Desktop picks a free port per start); `comfyui` Setup points to `comfy-desktop-setup`.
- **Delivery policy: stacked dispatch.** `skills/delivery/references/delivery.md` section 4 "Stacked dependents"
  (`policy:stacked-dispatch`) states when a dependent task stacks on its one in-flight dependency (a sibling
  `<topic>-<id>` worktree cut from the dependency's tip), that it implements at once but verifies only after the
  dependency's review PASS SHA is in its HEAD, merges the dependency (never rebases) and is integrated after it.
  `docs/pipeline-cli.md` documents the `sync` verb, the stacked `status` notes and `cleanup` lines, the dispatch and
  verdict refusals, the gate rules and the selected-suite pre-flight; `skills/factory-core/references/parallel-work.md`
  records the operating lessons with their reasons.
- **QA.** The affected-suite selection of the workspace reader guard (`scripts/checks/workspace-readers.sh`) is verified
  against what the guard reads: it greps only `scripts/` and `tests/` under its root, so a change there (nested fixtures
  and the guard itself included) selects it, hooks and registry fragments select it as global inputs, and a skills or
  docs change does not. `tests/affected.test.sh` covers each of these cases.
- **Delivery.** `skills/factory-core/references/parallel-work.md` records that a message sent to an Orca dispatch that
  has already finished starts a follow-up worker: lead messages go only to the run of a live task lead, and a session's
  context goes into its start prompt.
- `factory-pipeline.py validate` now prints a `NOTE` (also in `--json` `notes`) for each recorded review or QA verdict of
  a task, or integration QA of a repo, that a later plan change made stale (objective, paths, acceptance, checks or
  agents changed since it was recorded), as `plan-edit` already did. Read-only: a note, never an error or another exit
  code; no record, no note.
- `factory-pipeline.py plan-edit` reads the edited copy once through `read_plan` (same `cannot read edited copy` error,
  same `no_worktree_markers` handling) and writes exactly the bytes it validated. No behaviour change.
- **Pipeline gate.** `factory-pipeline.py gate` keeps the integration QA (or the tier XS lead QA) current when every
  file changed since its SHA, an ancestor of the integration HEAD, is a run lead file (the plan file, its `report.md`,
  the `backlog.md` beside it), and prints a NOTE: a report-only commit no longer forces a workspace QA rerun. Any other
  file, a non-ancestor QA SHA or a git failure still marks it STALE.
- **Pipeline gate.** The gate blocks a run lead file on the integration branch that holds machine-specific path text,
  naming the file. The rule lives in `scripts/lib/plan_paths.py` and is shared with the portable-plans case of
  `tests/parallel-policy.test.sh`, so CI and the gate cannot drift.
- The generic pipeline defaults (`skills/delivery/pipeline-defaults.json`, used with `--registry none`) name the built-in Claude Code subagent type `Explore` for read-only scouts instead of the RPG plugin's `rpg-factory:factory-explorer`, so a dispatch in a project without the plugin names an agent type that exists there; the RPG registry keeps `rpg-factory:factory-explorer`. `tests/delivery-generic.test.sh` checks both types, the subagent policy of both, and the type a lead and implement dispatch names.
- **Language policy.** The registry `english-only` global rule now covers everything written: code, comments, docs,
  changelogs, commit messages, PR and issue text, plan files (including the harness plan-mode file), briefs and specs
  for agents, messages between sessions, artifacts and memory files. Only the report to the owner (chat replies, status
  updates, questions, the final report) uses the workspace report language. `report.md`, `delivery.md` section 3 and
  the plugin `CLAUDE.md` state the policy.
- **Pipeline.** Launch notes travel through the spec file, never the `--prompt` command line: the Orca prompt is only
  `Read your task spec at <path> and follow it.`, and the planner's request and every session note live only in the
  spec, covered by the spec file name's digest. cmd.exe misreads parentheses and quotes on the command
  line, which once failed a lead launch with `unknown option '-FilePath'`.
- **Affected suites.** `tests/affected.py` no longer treats every `scripts/lib` module that touches `sys.path` or
  `importlib` as unsure for selection. It resolves the plugin's own idiom statically (`sys.path.insert/append` of a
  directory built from `__file__` and string literals, and the `rpgf_guard` package loader in `gitguard.py`), so a
  change to `scripts/lib/workspace.py` or `scripts/lib/fstate.py` selects the suites of their real importers
  instead of every suite (75 to 55 and 75 to 50 suites). Computed entries, `importlib.import_module` and
  `__import__` stay unsure, and the suite reuse hashes keep the conservative rule.
- **docs: integration QA treats run-all exit 6 as NOT_RUN and falls back to the no-base run.** `delivery.md` (section
  10 "QA tiers", row Integration QA), `parallel-work.md` ("Integration QA is scoped too") and `docs/pipeline-cli.md`
  (integration QA paragraph) now say that exit 6 from `tests/run-all.sh --workspace-only --base <plan base>`
  (nothing the change reaches) is NOT_RUN, never a pass, and that integration QA then runs
  `tests/run-all.sh --workspace-only` without a base and grades that run, as the integration QA spec of
  `factory-pipeline.py dispatch` already says.
- **run-all: an affected run that reaches no check is NOT_RUN (exit 6), never a pass.** With a base (`--affected`,
  `--inline-only` or `--workspace-only --base`), a run with 0 passed, 0 failed and every skip counted as not affected
  still prints `run-all: nothing the change reaches: no check ran (not affected: N)` after the summary, then
  `run-all: exit 6 = NOT_RUN: no evidence; run without --base (or with --only-suites) for a verdict`, and exits 6
  instead of 0: nothing ran, so there is no evidence to grade. The result record's exit is 6 and no suite PASS record
  is written; exit codes 0-5 keep their meaning.
- **run-all: an affected run that reaches no check passes.** With a base (`--affected`, `--inline-only` or
  `--workspace-only --base`), a run with 0 passed, 0 failed and every skip counted as not affected now exits 0 and
  prints `run-all: nothing the change reaches: no check ran (not affected: N)` after the summary. Any other run with
  0 passes (a skip for another reason, no base, `--only-suites` or `--within` alone, a full run) and any failure still
  exit 1; such a run publishes no suite PASS record.
- **Guards.** The english-only advisory now covers every rpg-factory checkout and each of its linked worktrees,
  wherever they lie on disk: the git guard (commit, gh, orca text and the Agent tool prompt, also `git -C <checkout>`
  from an unrelated directory) and the file guard share one checkout detector (`workspace.plugin_checkout`, no git
  call). The file guard no longer treats another plugin's checkout as governed; unrelated directories still get no
  opinion.
- **QA.** The workspace reader guard (jq readers map the registry default workspace on the same line, Python readers use the shared helper) is now the read-only check `scripts/checks/workspace-readers.sh [ROOT]`, a run-all guard line that `--within` task QA also runs when the change reaches it. The `tests/workspace-default.test.sh` self-test calls the script and asserts its exit codes.
- **Pipeline: fewer subprocesses per verb.** `factory-pipeline.py` computes `git rev-parse` and `git worktree list` once
  per repo and probes each agent once per process (never cached across processes), so `status`, `gate`, `dispatch` and
  `verdict` start fewer processes with byte-identical output.
- **Pipeline: a re-QA after a QA FAIL runs only what the failure needs.** With `--failed-suites`, the QA and re-verify
  command is `tests/run-all.sh --affected --base <failed candidate> --within <failed suites + task check suites the fix
  delta reaches> -j 1`, no longer all the task check suites joined with the failed ones (`docs/pipeline-cli.md`).
- **Pipeline: the guard scripts are no longer listed as left to CI.** The `Left to CI (N affected suites ...)` line of
  the dispatch spec and the QA tier command leave out `scripts/checks/english-only.py` and
  `scripts/checks/portable-paths.py` (`WITHIN_GUARDS` in `tests/run-all.sh`), which `--within` already runs.
- **Task QA.** Scoped task QA (`tests/run-all.sh --affected --base <b> --within <suites>`) also runs the English-only and
  portable-paths enforcement lines when the change reaches them, so a breach fails task QA instead of only the merged tree.
- **Affected selection.** A change to `scripts/checks/netcode-headless.sh` now selects `tests/run-all-parallel.test.sh`
  (the netcode evidence prune case) through an explicit `EXTRA` mapping, not through a literal path mention.
- **Symbol-level case reach.** A case map may name a top-level function, class or module-level name of a Python file
  (`PATH::NAME`, `PATH::*` for the whole file). `tests/affected.py cases [--base REF]` maps the changed lines
  (`git diff -U0` against the merge-base) to top-level functions and classes with ast. It then selects only the case
  groups whose named entries reach them through the file's own scope-aware static references. So a change inside one
  `cmd_*` verb of `scripts/factory-pipeline.py` no longer runs every case group of `tests/pipeline.test.sh`. Anything
  unsure keeps the file-level reach: module-level code, imports, decorators, an added, deleted or renamed function, a
  parse failure, a helper `main()` or other import-time code reaches, an unnamed helper of a module with dynamic name
  lookup, or a file list that is not the changed set from that base.
- **run-all passes its base to case selection.** `tests/run-all.sh --affected --base B` hands `--base B` to
  `affected.py cases`, so the changed line ranges come from the same merge-base as the changed files.
- **Pipeline model policy.** `pipeline.models` (registry and `skills/delivery/pipeline-defaults.json`) replaces
  `profiles` with `routes`: each step (`lead`, `planner`, `explore`, `mechanical`, `impl`, `impl-risk`, `ui-draft`,
  `qa`, `qa-risk`, `fix-1`, `fix-1-risk`, `fix-2`, `fix-2-risk`, `review`, `ui-review`) names a `use` and a `chain` of
  `{agent, model, effort}` entries, the first the default and the rest fallbacks, taken from the dev-flow routing
  sample. `scope` is widened to every model and effort the default routes use, and `check()` rejects a chain entry
  outside the scope, an unknown or missing step, an empty chain and an agent not in `pipeline.agents`; a policy that
  still carries `profiles` fails. `resolve(policy, agent, role)` stays as a thin wrapper over the routes, so current
  callers keep working. The personal override file (`$RPG_FACTORY_MODEL_POLICY`, else `<state>/model-policy.json`)
  may carry `routes`, `lead` and `prices` instead of `profiles`.
- **Pipeline dispatch.** Every session `planner` and `dispatch` start (planner, task lead, implement, review, verify,
  task QA and integration QA) resolves through the step routes (`model_policy.resolve_step`) over the agents
  available now, replacing the profiles and `review_pairing` as the model source. Implement runs the grade's step
  (`mechanical`, `impl`, `impl-risk`) and prefers the planned implementer; review and verify run `review` and prefer
  an explicit reviewer; QA runs `qa` (`qa-risk` for heavy work, and for integration QA when a task of the repo is
  heavy). Review and QA avoid the implementer's family; when only that family is up the route is the same-model
  fallback `SAME_MODEL (fallback: <agent> unavailable)` and the reviewer record keeps it as before, so `verdict` and
  the gate handle SAME_MODEL unchanged. Each dispatch prints
  `model: <task> <role> -> <agent> <model> <effort> (step <step>: <why>)` with the skipped entries in the why;
  `status`, `validate` and `subplan validate` print the step routes too (`--json` model entries carry `step` and
  `why` and no longer the `role` key).
  `--agent`, `--model` and `--effort` stay explicit overrides inside the scope (an unavailable `--agent` is still
  dispatched, with a stderr warning). Docs: `docs/pipeline-cli.md`
  "Model routing".
- **Delivery policy.** `skills/delivery/references/delivery.md` section 10 states step routing: the "Which model"
  table maps each role to a step, the agent comes from that step's chain (preferring the agent `agent_routing` names),
  and review and QA avoid the implementer's family. "Model choice" covers the routes and their scope, the personal
  override and the dev-flow routing file, fix rounds (`fix-1`, then `fix-2`, then BLOCKED for the run lead), the lead
  context handoff at `handoff_at` and cost; the detail lives in `docs/pipeline-cli.md`. Profiles are no longer named
  as the model source there, in `skills/factory-core/references/parallel-work.md` or in `scripts/README.md`.
- **Delivery.** `skills/delivery/references/delivery.md` and `docs/pipeline-cli.md` document `factory-pipeline.py nudge`
  and `dispatch --note-file`: the run lead nudges a session that shows no progress a few minutes after launch, and
  extra notes go through `--note` or `--note-file`, never appended to `--prompt`.
  `skills/factory-core/references/parallel-work.md` gains the two lessons behind them (a start prompt left unsubmitted
  for about 30 minutes; `unknown option '-FilePath'` when a note with quotes was appended to `--prompt`).
- **Delivery defaults (tests only).** `tests/workflow.test.sh` pins the default Agent-tool runners
  (`pipeline.agents.<agent>.agent_runner`: `codex:codex-rescue` for Codex, `general-purpose` for Claude) in
  `registry.json`, `registry/core.json` and `skills/delivery/pipeline-defaults.json`, and checks that a codex-routed
  workflow node dispatches with `subagent_type` `codex:codex-rescue`. The test comment records the upstream evidence:
  openai/codex-plugin-cc ships plugin `codex` with agent `codex-rescue` (`plugins/codex/agents/codex-rescue.md`).
- **Pipeline.** `status <plan>` flags a test slot left by a verify dispatch: a slot whose holder is alive (or cannot
  be checked) in a task worktree of the plan (or one of its children) after that task's verify reported (a `qa`
  verdict, or a `review` FAIL, of the task or a subtask, recorded at or after the slot's start) or a worker of the
  task's Orca Run in that checkout was released. It prints `Slots: LEFT BY VERIFY ...` with the slot, PID, checkout,
  what reported or was released and when, and the stop command for that PID only, adds a note on the task row and
  puts the command first in `next`. Status stays read-only: it never runs the command, and it reuses its one
  `worker-list` call. With `--json` the flag is a stderr line only (the schema's slot entries take no extra field).
- **Pipeline.** The plain `tier -- <factory-context.sh args>` and `--context-json` forms measure changed lines too,
  against the same `pipeline.tiers.XS` `max_changed_lines` as `tier --plan` and the gate (they used to count files
  only). With a checkout they count `git diff --numstat` over the snapshot's files plus the lines of untracked ones,
  against the merge-base with `HEAD` of the repo's `branch_diff_base` (the branch scan), else of the `--base` of the
  args (so `tier -- --repo <key> --paths <files> --base <b>` counts the committed lines since `<b>`), else against
  `HEAD`. The output names what was measured: `changed lines: <n> (<basis>)` or
  `changed lines: not measured (no checkout)`; `--json` carries `lines_basis`, and `changed_lines` only when something
  was measured (`tier --plan` without a checkout no longer reports 0).
- **Pipeline.** The base health hint of `dispatch --phase lead` (`gh run list --branch <base> --limit 1`, print only)
  is also written into the lead spec as a `Base health:` line, so the task lead sees it, not only the run lead; the
  stderr line is unchanged.
- **vfx lead.** `skills/vfx/SKILL.md` runs the five-step production loop of one effect: the approved vfx-style
  profile, textures through `rpg-factory:asset-gen` (stop at `assetgen-approval`), the `vfx-spec-to-impl` handoff to
  the `unity-package` leg with `rpg-factory:vfx-graph`, capture evidence and vfx-lint (stop at the human Play-mode
  review `vfx-visual-review`), and the `vfx-asset` record. New references `style-profile.md` and `production-loop.md`;
  the input handoff is named `gameplay-event-to-vfx`; the vfx lead and its scripts still never launch Unity.
- **asset-gen and unity-package.** asset-gen names the vfx purposes and the handoff to `rpg-factory:vfx`;
  unity-package lists the modules `unityvfx.effects`, `unityvfx.library` and `unityvfx.samples` and loads
  `rpg-factory:vfx-graph` for effect work.
- **Pipeline.** A task marked tier XS may sit inside a multi-task plan, so a small prose follow-up found mid-run no
  longer needs a full task with its own task lead. `validate` accepts a task tier XS in a plan of any size when every
  owned path is prose and within `pipeline.tiers.XS` (no contract or generated path), and still refuses a non-prose or
  oversized one; a plan tier XS is still a one-task plan. The run lead edits and commits the task on the `topic`
  branch, dispatches the cross-model review, then runs the task tier command as lead QA (note
  `tier XS: lead ran task suites`), exactly as in the one-task form; `dispatch`, `status` and `gate` treat it the same
  way, and no dependent stacks on it. That lead QA replaces the integration QA only in a one-task plan; a multi-task
  plan still runs its integration QA (`skills/delivery/references/delivery.md` section 10 step 1 and the QA tiers
  table, `docs/pipeline-cli.md`).
- **Asset-gen suite speed.** `tests/assetgen.test.sh` is the slowest suite (about 4 min on Linux CI, over 40 min on a
  Windows host, where every process start costs 0.5-1.5 s), so it now counts processes instead of work. Every `AG` call
  is served by one interpreter for the whole run (`tests/fixtures/assetgen/agserver.py`: argv, working directory, the
  `ASSETGEN_*`/`RPG_FACTORY_*` variables the cases set, stdout, stderr and the exit code carry over; a plain process
  is the fallback). The render-golden loop (every core purpose and variant against its golden workflow) and the
  ui-workflow loop (every `workflow.ui.json` converted back with the stdlib converter, now `ui2api.py`) each run in one
  interpreter (`loops.py`), jq runs with `-b` on Windows instead of behind a `tr` process, and the lint and graph-style
  rows are read from one jq call instead of one per template. No assertion was dropped or weakened: every PASS line and
  its count is unchanged.
- **Asset-gen suite case groups.** The suite is a list of 41 named case groups with `--case NAMES` (alias `--only`) and
  `--list-cases`; a group that reads another group's state names it in `case_deps` and the prerequisite runs first,
  once. `ASSETGEN_TEST_TIMES=1` prints the wall time of each group and `ASSETGEN_TEST_PLAN=1` the groups a selection
  would run. `# case-map:` header lines list the inputs of each group (`tests/affected.py` case map). Measured with
  `tests/affected.py cases`: only `loops.py`, `ui2api.py` (render-golden, style-cli, ui-layout and ui-workflow),
  `templates/assetgen/gen-run.md` and `docs/schemas/kinds/gen-run.schema.json` narrow the selection today; the engine modules, the data JSON, the quality plugin and the fixture trees reach the engine
  or `agserver.py` and still select all or nearly all groups (a finer reach graph belongs to `tests/affected.py`). The
  server also stops when the suite process is gone and a call it had already taken fails visibly instead of running twice.
- **Pipeline: task QA is scoped.** The verify and QA specs name `tests/run-all.sh --affected --base <review base>
  --within <check suites> -j 1`: only the suites the plan's checks name run, each with its affected cases, and the rest
  of the selection is left to CI. Integration QA names `tests/run-all.sh --workspace-only --base <plan base>`, which runs
  only the workspace checks the change reaches. The stderr selection line reports the scoped count and the suites left
  to CI.
- **Pipeline: `validate` asks checks to name the suites that test the changed behaviour.** The warning that checks
  contain test suites is replaced by that rule.
- **Tests: `tests/pipeline.test.sh` starts fewer processes.** It loads `scripts/factory-pipeline.py` from a bytecode
  cache under its temp dir, reuses repeated dispatch runs and runs stdout and stderr checks in one process; every
  assertion is kept. Its case map still selects every case for a change to `scripts/factory-pipeline.py`, because
  every case runs it.
- **QA policy: scoped task QA, CI as breadth gate, affected workspace checks.** Task QA now runs only the task's
  check suites, each limited to the cases the change reaches (`tests/run-all.sh --affected --base <base> --within
  <check suites> -j 1`); the suites outside the task's checks are left to CI, the breadth gate: it runs every affected
  suite on Linux and Windows per PR, and its `ci-ok` must be green before merging. Integration QA runs
  `tests/run-all.sh --workspace-only --base <plan base>`, only the workspace checks the change reaches (all of them
  without a base and in `--release`). A plan task's `checks` name the suites that test the changed behaviour (the
  precise set); the verify session may add one it finds missing and says so. Low memory: run `-j 1`, one task QA at a
  time, and a task lead reports NOT_RUN after one retry instead of looping, because verify sessions lost their tier
  run many times when Claude Code stopped background shells under low memory. Updates `delivery.md` section 10,
  `parallel-work.md`, `CLAUDE.md` and `tests/README.md`.
- **Asset generation.** Use staged-turnaround for ref-3d-turnaround.
- **Asset generation.** The image-edit and sprite-2d purposes default to staged-edit and staged-sprite. The legacy image-edit and image-generate templates remain unchanged and selectable with --template.
- concept-2d now renders with staged-environment and texture-tileable with staged-texture; saved files receive the -final or -albedo suffix, while image-generate and image-edit remain unchanged.
- **Asset generation.** Icon and UI element purposes now default to their staged workflows. The legacy image-generate and image-edit templates stay unchanged, with an icon--image-generate golden covering the legacy icon render.
- **Asset generation.** Legacy-shape assertions in tests/assetgen.test.sh select their templates explicitly so purpose defaults can change independently.
- **`package-ready.py` refuses an unreleased repo.** A package repo with no `v*` tag is NOT READY unless
  `--first-release` is given, and a repo with no git remote or no `CHANGELOG.md` is NOT READY with that reason
  (before: READY for an untagged repo, a traceback for a missing changelog).
- **`pipeline.no_worktree_markers`** gains `Sandbox~/ProjectSettings/ProjectVersion.txt` (also in
  `skills/delivery/pipeline-defaults.json`), so a package repo with a nested Unity Sandbox project gets no task worktree.
- **Unity gates name the Sandbox exemption.** `unity-batch` and `unity-asset-edit` now cover the user's Unity
  projects and exempt the agent-owned UnityVFX `Sandbox~` project (module `unityvfx.sandbox`); their match patterns
  are unchanged and `tests/git-guard.test.sh` pins them.
- **unity-mcp used_by.** Registry dev tools `unity-mcp-cli` and `unity-mcp` list `vfx-graph` in `used_by`
  (`registry/core.json`, rebuilt `registry.json`);
  the `vfx-graph` Tools section names `unity-mcp`.
- **vfx-plan steps.** The recipe and capture steps name the `rpg-factory:unity-package` leg for a change to the
  `com.cuvara.vfx` package itself and `rpg-factory:vfx-graph` for authoring (`scripts/vfx/data/plan.json`).
- **Docs wording.** `docs/architecture/domains/vfx.md` names the input handoff `gameplay-event-to-vfx`;
  `commands/vfx-lint.md` examples use `vfx/style/`; `skills/vfx-graph/references/vfxgraph-review.md` names the
  `recipe_sha256` of `stats.json` correctly.
- **Tests.** A change to `scripts/lib/workspace.sh` now selects 21 of 74 suites in `tests/run-all.sh --affected` and in
  CI (its direct callers, the suites naming them and `tests/affected.test.sh`) instead of 43 (every transitive caller
  through `factory-cmd.py`). Only selection is narrowed (`CALLER_SUITES` in `tests/affected.py`); suite reuse hashes
  keep the conservative closure.
- **Pin checks.** `pin-plan.py` and `pin-status.py` load `registry.json` through the shared `scripts/lib/plugin_registry.py` helper; behaviour is unchanged.
- **vfx and vfx-graph loop.** The engine leg must compare its capture with the reference frames named in the effect's
  `vfx-direction`, grade every `critique.md` line with the deciding frame or number and report the grades before the
  owner review; a FAIL in A or B goes back to the recipe, and "reads" alone is never a pass. The vfx lead hands over the
  reference frames, names layers, output types and timing beats in the direction, and shows the owner an effect only
  when no A or B line is FAIL or ungraded. A direction with no reference frame is NEEDS_CONTEXT.
- **vfxgraph-review.md.** Folded into `critique.md`, because a skill keeps at most 3 reference files.

### Fixed

- `tests/affected.py` no longer selects every suite for a `scripts/assetgen/*.py` change: a leaf file that only a suite's EXTRA patterns cover (`tests/fixtures/assetgen/*` for `tests/assetgen.test.sh`, run under a computed name) now counts as named by that suite, so `reaches()` is not unsure for it and the selection is the short list of suites that mention the path. A leaf that no suite names or covers is still unsure.
- **run-all: `--affected` without a working python3.** When python3 is missing or cannot run (the Microsoft Store stub
  Git Bash finds on Windows), `tests/run-all.sh --affected` prints the reason and exits 2 before any suite, lock or
  slot, instead of silently widening to every suite. A run without `--affected` does not probe.
- **Python alias detection.** On Windows, dispatch specs flag the Microsoft Store `python3` alias also when the
  dispatching session runs through a `python3` shim first on PATH: `%LOCALAPPDATA%\Microsoft\WindowsApps\python3.exe`
  is probed directly, since dispatched sessions start with a normal PATH and still hit the alias.
- Asset generation: the `--discard-qa-fail` branch of `finalize` no longer shadows the sheet `rows` parameter with its own list of discard rows; tests cover `--discard-qa-fail` together with `--rows` and `--cols`.
- Asset generation tests: the setup of the selected-anchor style report regression case fails loudly when its script fails, and the `- Fit:` line of `run.md` and the distinct-anchor counts have cases.
- Asset generation tests: the staged layout test runs over every core workflow template, not only `staged-*.json`; `ui.positions` validation (unknown node id, non-pair, non-finite number, bool) is covered.
- Asset generation tests: the `anchor_target` lint cases assert the result count and the state and reasons of every entry of `results`, not only `results[0]`, and the hybrid anchor fixture (and the `target-*` lint fixtures derived from it) decodes with `VAEDecodeTiled`, as the `local-8gb` profile wants, so the profile lint reports nothing on it.
- UNTESTED on RTX 5060: nothing was generated or measured; the tests use fixtures and in-process checks only, and no image, endpoint or credential is involved.
- **Comfy setup.** Check and install comfy-cli and register its path as COMFY_BIN for both MCP clients, fixing the live end-to-end failure with the bare `Error executing tool`.
- **asset-gen.** comfy-mcp `fetch_outputs` also downloads the PreviewImage temp files into `<run>/outputs/` (the live
  end-to-end run on `staged-icon` fetched a 64 px preview next to the SaveImage output), so `finalize` defringed,
  embedded and graded the preview as a second deliverable and failed its size. `finalize` now runs a filter step first:
  every output that is not a SaveImage file of the rendered workflow moves to `<run>/previews/` (never overwritten,
  nothing deleted) and the step reports what it moved; a file without evidence stays and is named, and outputs that are
  all previews fail at filter. Runs whose outputs are all SaveImage files are unchanged.
- **asset-gen.** The fetched files are all renamed `<p8>_NNN.png` and the comfy-cli job state can stay `queued` with no
  outputs, so the free read-only `fetch_outputs` `url_only=true` result, saved as `<run>/fetch.json`, is the primary
  evidence of each file's source (output or temp); the job state is the fallback.
- **asset-gen.** `budget` counts deliverables only: a preview, in `outputs/` or `previews/`, never counts (a run with one
  SaveImage output and one preview uses 1, not 2), and `--json` reports the previews separately.
- **asset-gen.** The `gen-run-outputs` check fails a recorded output outside `outputs/`; `previews/` is never listed.
- **asset-gen.** lint now accepts a style `canvas` entry with only `min_side` (no `aspect`), as the `style-canvas` QA
  check already did.
- **Asset generation.** `style init` now warns that the new draft has no structured style fields. `style bump` carries an active external anchor with `external_source.attested_by` and `attested_on` reset to null, so the proposed copy validates. `style report` no longer suggests a palette `max_distance` that still fails QA (it reports that no permitted threshold fits) and handles `min_share` 0. The asset-style skill documents the real derive-then-bump flow: `style derive --apply` works only on a draft `styles/<ID>.json`, so an active style is derived without `--apply`, bumped, and the person merges the values into the bump draft. `style report` now derives each suggested palette `max_distance` and tone `tolerance` from the same comparison QA makes, so a suggestion always passes QA (or the report says no permitted value fits). The `style bump` quality test uses valid gen-run fixtures, so the assetgen domain checks actually run. The asset-style `style init` reference names the `WARN:` line and `warnings` list instead of the removed `note:` line. `style report` derives tone tolerance against each run's own selected anchors, as QA grades it, so the suggestion passes QA for every covered output; outputs without a usable anchor copy are reported and excluded.
- **Asset-gen.** The workflow.ui.json layout keeps wires out of unrelated nodes: a stage fed past other stages (the staged icon's Save fed by Generate) stays on its source's row, and the skipped stages (the 64 px preview chain) move one row down. X positions, group order and workflow.json are unchanged.
- **Delivery gate.** Clean merges of files changed on both branches no longer falsely mark a review stale; actual merge resolutions still count as changes.
- **Codex provider detection.** Recognize API key and configured API provider authentication when Orca reports no
  Codex account, so routing can use an available Codex installation.
- **comfy-desktop-setup.** `scripts/comfy-desktop-setup.py` reconfigures stdout and stderr to UTF-8 at start and reads
  subprocess output as UTF-8 (`errors="replace"`), like the other scripts, so the Windows cp1252 pipe default no longer
  garbles or breaks its output.
- **Routing on a large diff.** `factory-context --json` no longer fails with `WinError 206` on Windows when a repo is a few hundred files ahead of its base: `scripts/lib/context.py` now sends the changed-file list, substitutions and tools to jq as one JSON object on stdin (registry through `--slurpfile`) instead of `--argjson` arguments, so the command line no longer grows with the path count. Routing output is unchanged.
- **Asset-gen external source.** A dollar sign followed by a word in an external anchor's `origin` or `rights_note`
  (for example "priced in $USD") is no longer refused as an environment-variable path. `$NAME` is refused only when a
  slash or backslash follows it, and the braced `${NAME}` is still refused with or without one; `file:` and
  `%NAME%` paths are unchanged.
- **Asset gen.** An external anchor's `external_source.origin` and `rights_note` now also refuse `file:` URIs (`file:///C:/...`, `file:/x`, `FILE://host/share`) and environment-variable paths (`$HOME/...`, `${HOME}/...`, `%USERPROFILE%\...`, `%USERPROFILE%/...`) in any letter case, with the existing "absolute path or credential" message; plain prose, `http(s)://` URLs, a price like `$5` and a percentage like `100%` are still accepted.
- `factory-pipeline.py dispatch --phase lead` no longer prints an `orca worktree set` that runs before Orca knows the new
  task worktree (it then set nothing): the set is chained after the new read-only verb
  `factory-pipeline.py orca-wait --worktree <path>`, which polls `orca worktree list --json` until the worktree is listed
  (`--timeout`, default 60 s; `--interval`, default 2 s). When it never appears, orca-wait exits 1 and says the worktree
  stays hidden in Orca: retry, or run `orca worktree set` by hand once `orca worktree list` shows the path.
- `factory-pipeline.py cleanup` no longer deletes a branch before its worktree record is gone: `orca worktree rm`
  removes asynchronously, so a `git branch -d` right after it failed with 'used by worktree'. Before a repo's first
  `git branch -d` it now prints one `orca-wait --gone --worktree <path>` per path it removes through `orca worktree rm`
  (merged children and leftover directories or records), and the child and leftover notes say the branch is deleted
  only once the worktree record is gone.
- `factory-pipeline.py status` and `cleanup` count a concise `worker-list` row (Orca without `--full`) whose
  `terminalState` is `released` as released even without a `state`, instead of naming it in the "settledness not
  checked" note.
- `tests/pipeline.test.sh` case map: a change confined to one function of `scripts/lib/pipeline_route.py` no longer
  selects every pipeline case group (`tests/affected.py cases`). Each group names the `pipeline_route.py` symbols its
  `factory-pipeline.py` symbols reach (or `::*` when it exercises the file whole), and a cli-selftest case recomputes
  that closure with `ast` and fails when the map misses one.
- **Netcode headless check.** `scripts/checks/netcode-headless.sh` keeps the `.trx` files and the dotnet log of a failed
  run under the Factory state dir (`evidence/netcode-headless/...`) and prints the path, so the cause of a one-off
  failure is no longer lost with the work copy; a pass still cleans up.
- **Plan repo paths.** Only a leading `/mnt/<letter>/` (or its Git Bash rewrite under the Git install root) is read as
  a WSL drive mount; a native path that merely contains a `/mnt/<letter>/` segment is kept.
- **Pipeline gate (stacked tasks).** The gate now checks a stacked task against the dependency's review PASS that the
  task actually contains (the newest PASS record whose SHA is an ancestor of the dependent's reviewed commit), and
  compares the integration order at that SHA's merge point. A later delta review of the dependency at the integration
  HEAD no longer reports "integrated before its dependency" or a missing review PASS for the dependent.
- **Pipeline verdict (delta review).** A task review recorded with `verdict --phase review` at a later SHA of an
  already reviewed task keeps the fallback that dispatch recorded for the task's earlier review, so a same-model delta
  review stays an accepted `SAME_MODEL` note instead of a cross-model blocker. A task never reviewed before still
  needs the dispatch record.
- **Guard: path-only `git reset` (#155).** A reset that only updates the index (`git reset -q <file>`,
  `git reset -- <paths>`, `git reset HEAD -- <file>`, `git reset -p <file>`) no longer gets the "moves protected
  branch" advisory. Words after `--` are paths; a word before it counts as a revision only when it looks like one (a ref,
  a hex SHA, or anything with `~ ^ @ :`) and is not an existing path. `git reset HEAD~1`, `git reset origin/main`,
  `git reset --soft HEAD~2` and `git reset --mixed <sha>` are still flagged.
- **Guard: quoted heredoc data (#158).** Kill commands named inside a quoted heredoc (`<<'EOF'`, `<<"EOF"`) fed to a
  reader that does not run it (`cat > f`, `tee f`, `gh ... --body-file -`) no longer get the process-termination
  advisory: the shell never expands that body. An unquoted heredoc's `$(...)` and backticks, and a heredoc fed to a
  shell, are still checked.
- **Guard: own-PID exemption (#158).** `export`, `declare`, `local`, `typeset` and `readonly` rebinding the PID variable
  to a non-own value now void the exemption; `foreach Kill` (the `ForEach-Object` alias) is flagged like
  `ForEach-Object Kill`; `kill -- $pid` and `$p.Kill()` on a `Start-Process -PassThru` result count as own-PID kills.
  A rebinding inside a nested `bash -c` is not tracked.
- **Guard.** Expand Git Bash `cmd //c` and `//k` wrappers, recognize additional process termination forms, and exempt PIDs obtained from `$!` or `Start-Process -PassThru`. Quoted process-command regression cases now also run inside the workspace.
- **Gate.** The run lead file English check (`gate` and `status`) now looks the `tests/fixtures/english-allow.txt`
  entry up with the exact tree path, as `scripts/checks/english-only.py` does. It used the case-folded path on Windows,
  so an allowlisted run lead file with an upper-case letter in its path (plan id `GmCase`, `docs/plans/GmCase/report.md`)
  was reported as a false English blocker that CI never raised. Only the run lead file membership test stays case-folded.
- **`tests/workspace-default.test.sh` with a drive-form `TMPDIR`.** The suite normalises its temp root to the POSIX form of the shell, so the stub directories it prepends to `PATH` no longer contain a drive-letter colon that split `PATH` (five cases failed with `TMPDIR=C:/...`).
- **Artifact lint without jsonschema.** The fallback validator in `scripts/checks/artifact-lint.py` now enforces the
  draft 2020-12 keywords the committed schemas use (`additionalProperties` as a schema, `minProperties`,
  `maxProperties`, `propertyNames`, `maxItems`, `uniqueItems`, `maxLength`, `minimum`, `maximum`, `exclusiveMinimum`,
  `exclusiveMaximum`, `allOf`, `not`, `if`/`then`/`else`, list-valued `type`, `format: date`), so the vfx-style palette
  pattern and the vfx-capture `maxItems` and `maximum` limits are checked on runners without jsonschema.
- **Tests.** The pipeline test's no-kill refute matches `kill`, `taskkill` and `Stop-Process` as whole words, so the
  settled-workers case no longer fails in a checkout whose path contains `skill` (status and cleanup print `next:`
  commands with the script path). `--force` is still refuted anywhere in the output.
- **Delivery pipeline: `nudge` ignores submitted prompts echoed in the transcript (#156).** When horizontal rules are
  visible, only pointers in the composer region count; activity after a pointer also indicates it was submitted.
- **Delivery pipeline: `nudge` counts only a composer-line pointer.** A `Read your task spec at <spec>` pointer now
  counts only when the text before it on its screen line is empty or only composer markers (whitespace and
  `>`, `|`, U+203A, U+276F, U+00BB, U+2502, U+2503), in every join form (newline, space and none for a wrapped path). A
  lead terminal that only echoes `orca worker-start --spec 'Read your task spec at ...'` is no longer reported STUCK and
  `nudge --send` no longer presses Enter in it; an echo above a real composer-line pointer still reports the composer
  line's spec.
- **Delivery pipeline: `nudge` judges an implement spec by its own subtask's progress (#152).** A terminal whose start
  prompt names an implement spec (`<task>-implement-<digest>.md`) is no longer cleared by task-level progress (a commit
  on the task branch, the lead report, task or sibling verdicts): only a verdict or a subtask-branch commit of the
  subtask whose implementer record names that spec counts, so an idle implementer is reported STUCK although a sibling
  subtask was committed after its spec was written. Lead and verify specs keep the task-level rule.
- **Pipeline.** `factory-pipeline.py dispatch --phase lead` took the Orca parent of a task worktree from the checkout
  that holds `plan.topic` and silently fell back to the main checkout when no checkout had it, so a task worktree could
  land under the main checkout instead of the run lead's worktree. It now prints a stderr hint in that case (the parent
  falls back to the main checkout; set `plan.topic` to the run lead's integration branch or check it out before
  dispatching). The printed commands are unchanged.
- **Orca wait.** `scripts/orca-wait.sh --stall-ms 0` reported every active worker as a frozen stall on the first poll
  (exit 5) instead of disabling the frozen-output check. 0 now disables that check only: provider-error stalls are
  still reported, and `--stall-poll-ms 0` still disables the whole worker poll. The usage line says what 0 does for
  each option. Covered by `tests/orca-wait.test.sh`.
- **Affected tier.** `tests/affected.py` maps the portable-paths check: `scripts/checks/portable-paths.py` is a global
  enforce line (selected for every change, like the English-only check) and `tests/portable-paths.test.sh` runs when the
  check changes, so `run-all --affected` and `scripts/ci-plan.py` no longer skip them on a docs-only or unrelated change.
- **Fixture scrub.** `tests/fixtures/failed.trx` holds obviously fake user and host names instead of the real Windows
  ones, so it needs no entry in `tests/fixtures/portable-paths-allow.txt` any more.
- Detect punctuation after WSL drive mounts in plans while allowing URLs with user-home directory names.
- **Pipeline gate.** `factory-pipeline.py gate` no longer counts the run lead's `docs/plans/backlog.md` (or the
  `backlog.md` next to an in-repo plan file) as a change outside every task's owned paths: the follow-ups that
  `delivery.md` section 8 sends there in the integration commit no longer block the PR.
- **Test environment in worker specs.** When the run lead's environment sets `RPG_FACTORY_WORKSPACE`, the implement,
  verify, task QA and integration QA specs tell the worker to set it for every test run, so a worker session that does
  not inherit it (Windows) no longer fails the live suites. Unset or empty, the specs are unchanged.
- **Pipeline tests.** `tests/pipeline.test.sh` reads a dispatched spec from the prompt line only, so a quote character
  in a dispatch's stderr no longer breaks the spec check.
- **CI wording tests.** `tests/pipeline.test.sh` asserts the task QA clause of the CI wording (the verify and QA specs)
  besides the integration QA clause.
- **Delivery pipeline: `worker-start --run`.** The `orca orchestration worker-start` command that `dispatch` prints
  carries `--run <id>` when a Run is known (`--orca-run`, else the task's recorded `orca_run`; never for
  `--phase lead`), so a task lead's sub-sessions join its Run without the lead adding it by hand.
- **Delivery pipeline: review and verify diff base.** `dispatch --phase review` and the verify spec diff from the
  newest topic commit a task branch merged instead of from the plan base, so a task that merged another integrated
  task no longer shows that task's files as scope findings (a false FAIL).
- **Delivery pipeline: QA spec cleanup.** The QA spec tells the worker to clean up by a literal path or a guarded
  variable (`rm -f -- "${S:?}"/*.log`), never by a variable that may be empty, which expanded to an unscoped path and
  stalled an unattended worker on a permission prompt.
- **Delivery pipeline: known failing checks.** `known_failing_text(plan)` runs once per prompt, and a `known_failing`
  entry with an unknown key gets only the validation error, no longer also the "known failing at base" warning.
- **Delivery pipeline: gate stray changes.** `gate` no longer reports as "changes outside every task's owned paths"
  the files that came in with a merge of the default branch (also with the plan base pinned to a SHA or a stale local
  default branch after a merge of `origin/<b>`): a file whose content equals the merge-base of the integration HEAD
  and a default branch ref is credited, while a conflict resolution or later edit in it is still stray. The run
  lead's `docs/plans/backlog.md` is credited wherever the plan file lives, like the plan file and its report.
- **Delivery pipeline: `verdict` usage text.** The usage of `factory-pipeline.py verdict` now names the `verify` phase
  (review and QA of one SHA in one call) and no longer says a subtask needs its own review: the task's verify review
  covers every subtask.
- **Plan paths.** `MACHINE_PATH` now also flags a `file:` URL with a host part before a home directory
  (`file://host/C:/Users/<name>/...`, `file://server/home/<name>/...`); a hosted URL whose path is not under a home
  directory stays allowed.
- **Guard.** The language advisory's relative `git -C` check resolves the path against a preceding literal `cd <dir>`
  in the same command line (`cd x && git -C ../y commit ...`), not only against the hook's cwd; a `cd` whose target is
  not a literal directory gives no opinion for the relative `-C` paths after it.
- **Pipeline: `cleanup` uses the ownership of `status`.** It treated every `<topic>-*` branch as the plan's own; it now
  uses `Lineage.owns`, so a `<topic>-v2` branch or worktree of another plan is no longer listed or offered for removal.
- **Tests: the no-duplicate `model_scope_widen` assertion counts the problem text.** It only looked for duplicate whole
  lines and would have missed a re-appended `; `-joined multi-problem error; each problem text must now occur once.
- **File guard.** Honor line-specific English-only allowlist entries for whole-file writes and edits whose file lines can be located.
- **Guard.** Check Orca message text after value-taking global options and limit Agent prompt advisories to inputs with the required Agent fields.
- **Snapshot views.** `factory-context.sh --domain <id>` and `--domain <id> --graph` now print the same `Language:` line
  as the default snapshot (text) and carry a `language` key (JSON); one helper, `language_line()` in
  `scripts/lib/snapshot_render.py`, renders it for every view.
- Retry Orca worker listing without `--full` on older versions and report checks unavailable from concise rows.
- Exclude foreign sibling worktrees from plan children identified by Orca lineage.
- **Doctor.** `doctor` text output printed the Git Bash `python3` Microsoft Store stub twice, as the older `- python3:` hook-speed advice line and as the `python3-store-stub` setup fault, each with its own near-duplicate fix hint. It now prints the setup fault once with its fix hint and the hook-speed cost (every hook call starts about 70 ms slower). `doctor --json` is unchanged (`tools.python3.advice` and `tools.setup_faults` keep their fields and values).
- **Assetgen CLI help case.** The case 'CLI help documents --run RUN-ID and resolve --verbose' captures the help text
  before it matches it. It no longer pipes into `grep -q` under pipefail, where an early grep exit could fail the case
  with SIGPIPE.
- **CI plan.** `scripts/ci-plan.py` now passes the base it resolved to `tests/affected.py cases --base <base>`, so a
  pull request's CI matrix gets the per-symbol case reach whenever the base is usable, instead of file-level cases
  whenever the changed list differed from affected.py's default-base changed set. Every full-plan fallback is
  unchanged (no base, an all-zero or unknown base, a failing affected.py), and `--changed-file` without a base still
  calls `cases` without `--base` (file-level). New cases in `tests/ci-plan.test.sh` use a stand-in affected.py.
- **Affected cases base.** The dispatch and QA case lists call `tests/affected.py cases --base <base>` with the base
  they diff against, so the per-symbol reach applies whenever the changed files are the diff from that base, not only
  when that base is affected.py's default.
- **Pipeline case map.** A one-function `scripts/assetgen/assetgen.py` change no longer selects every case group of
  `tests/pipeline.test.sh` (26) but 4: the files its import closure reaches are mapped to the groups that use them
  (`scripts/checks/domains/assetgen.py` to model-routing and recorded-implementer, `scripts/factory-cmd.py` to
  dogfood, `tests/fixtures/assetgen/*.py` to gate-merge).
- **asset-gen: `model-hashes` reads extra model path files in ComfyUI's order.** ComfyUI's `main.py` loads
  `<comfy root>/extra_model_paths.yaml` first and then the files named on its command line; `model-hashes` read the
  explicit `--extra-model-paths` files first, so a duplicate model name could resolve to another folder than the one
  ComfyUI loads. The order is now the root file, the Comfy Desktop `instance-model-paths/<instance id>.yaml` (Desktop
  passes it on the command line; it stays auto-discovered, so it comes before the explicit files), then every
  `--extra-model-paths FILE` as given; each file is still read once.
- **asset-gen: `model-hashes` treats `is_default` as ComfyUI does.** ComfyUI uses Python truthiness of the value
  `yaml.safe_load` returns, while the reader accepted only the words true/yes/on. The stdlib subset reader now keeps
  whether a scalar was quoted: a plain bool word (true/yes/on and false/no/off in the YAML 1.1 spellings), null, `~` or
  an empty value and a plain zero (`0`, `0.0`, `0x0`, `0b0`, `00`) are false, any other plain number or text is true,
  and a quoted or block scalar is a string, so `'false'`, `"no"` and `'0'` count as a default (only an empty quoted
  string does not).
- **Guard: two docstrings describe the code again.** `git_dir_in_scope` (`scripts/lib/rpgf_guard/language.py`) says a
  relative `-C` follows a preceding literal `cd` (`git_c_dirs`) before the hook's cwd, and `literal_cd_target`
  (`scripts/lib/rpgf_guard/git.py`) says `cd ~` and `cd ~/x` resolve through `os.path.expanduser` instead of giving None.
- **Routing suite on Git Bash.** `tests/routing.test.sh` defaults the workspace by platform when
  `RPG_FACTORY_WORKSPACE` is unset or empty (`/c/Workspaces/UnityIndie` on Git Bash, MSYS and Cygwin,
  `/mnt/c/Workspaces/UnityIndie` elsewhere) and exports it for its `factory-context.sh` calls, so the history scenarios
  and context calls no longer fail on Windows without the variable; an explicit `RPG_FACTORY_WORKSPACE` still wins, and
  the `cli-selftest` case covers the default with a stubbed `uname`.
- **run-all double count.** At `-j 1`, a `cmd && bad X || ok Y` check whose command succeeded counted both a FAIL and
  a PASS (`_bad` without detail returned non-zero); it now counts the FAIL only.
- `tests/parallel-policy.test.sh` prints every failing case name of the nested `tests/orca-wait.test.sh` run, not only
  its last 15 lines, and says so when the nested run fails without a FAIL line.
- `scripts/checks/netcode-headless.sh` prunes its failed-run evidence directories under the Factory state dir to the
  newest few.
- **Workspace path rewrite.** `native_abs` (`scripts/lib/workspace.py`) undoes git-bash's MSYS rewrite of a WSL mount
  (`<prefix>/mnt/<letter>/...`) only when the prefix is a Git for Windows install root, for every caller
  (`context.py`, `run-checks.py`, plan paths) instead of only plan paths. The install-root check needs
  `usr/bin/bash.exe` or `git-bash.exe`, so a user directory merely named `Git` is no longer taken for one.
- **Git timeout in the snapshot.** `factory-context.sh` reports a product repo whose `git` call timed out as
  `git timed out after <N> s` instead of "not a git work tree"; a real failure keeps the old message. `workspace.git_out`
  still returns `""` for existing callers, and the new `workspace.git_result` tells a timeout from a failure.
- **`factory-pipeline.py cleanup`.** A leftover task directory reached through two spellings (forward and back
  slashes) is listed once: the candidates are deduplicated by `norm_wt()`, keeping the first spelling.
- **`factory-pipeline.py status`.** Orca lineage children of the integration checkout and of task worktrees count only
  when their branch is the plan's own (the topic, a task branch or `<task branch>-...`, with an optional Orca prefix such
  as `codex/<topic>`); a worktree of another plan whose topic extends this one (`<topic>-v2`) is no longer listed as a
  leftover child.
- **`factory-pipeline.py status`.** A reviewed task whose review is PASS but whose task QA is FAIL on that candidate no
  longer gets `git merge --no-ff <task branch>` as `next`: the note says the QA failed and the next step is the task lead
  (fix session, then a fresh verify).
- **`factory-pipeline.py` `model_scope_widen`.** `validate` reports a malformed entry once (the model-policy error that
  repeated it is dropped), `"model_scope_widen": null` fails `validate` (the schema requires an array), and `lead_prompt`
  loads the policy once. The `slot_holders` docstring names `winpid`.
- **Asset-gen style lock.** A dollar word directly before a slash in prose (for example "$USD/month") is no longer
  refused as an environment-variable path; a real `$NAME/` or `${NAME}/` path variable is still refused.
- **Pipeline.** A released verify session could leave its `tests/run-all.sh` alive, holding a machine-wide test slot
  for hours. The verify spec that `dispatch --phase verify` writes now ends with a fixed rule: before any verdict or
  report the session stops every run it started by that PID (`kill <pid>`; Windows Git Bash
  `taskkill //PID <winpid> //T //F`), never by pattern, then confirms its slot is free (no directory under the
  resolved `locks/run-all-slots/` names its checkout, or `status <plan>` prints no `Slots:` line for it); a slot still
  held is QA NOT_RUN or BLOCKED, never PASS.
- **Tests.** Five suites that had no run line in `tests/run-all.sh` never ran in run-all, the `--affected` selection
  or CI: `tests/workflow.test.sh` (with the Codex Agent-tool runner pin), `tests/handoff-e2e.test.sh`,
  `tests/artifact-quality.test.sh`, `tests/asset-manifest.test.sh` and `tests/domains-foundation.test.sh` are now
  run-all suites, listed by `--list-suites` and selected by `tests/affected.py` and `scripts/ci-plan.py`.
- **Docs.** Correction to the released 1.8.0 entry "Pipeline known failures": besides the task-lead, task QA and
  integration QA specs, the verify spec that `dispatch --phase verify` writes also carries the plan's `known_failing`
  list with the `FAIL_AT_BASE` rule. `docs/pipeline-cli.md` now documents the `nudge` options `--stall SECONDS`
  (default 900) and `--orca-run RUN_ID` with the STALLED worker rows, and the `status` line
  `Slots: LEFT BY VERIFY ...` (a released worker counts by `releaseCompletedAt`, else `releaseRequestedAt`).
- **vfx-plan.** A request such as "make a fire burst" plans as a VFX request; the stale note that the vfx-style
  module is not registered is gone.
- **vfx capture schema.** `docs/schemas/vfx-capture.schema.json` mirrors the optional UnityVFX capture fields
  `characters` and `binders`.
- **vfx-asset template.** A fresh `templates/vfx/vfx-asset.md` no longer FAILs `vfx-asset-style-lint` on a
  placeholder blob revision: it leaves the style and lint evidence out until a lint exists.
- **Workspace.** `default_workspace()` converts an `RPG_FACTORY_WORKSPACE` value to the native form too, as it already
  did for the registry default. Windows Python started without Git Bash's argument and environment conversion (from
  PowerShell, Orca, or with `MSYS_NO_PATHCONV=1`) received a Git Bash spelling such as `/c/Workspaces/UnityIndie`
  literally, and native git then failed on `git -C /c/Workspaces/UnityIndie/<repo>` while `C:/Workspaces/...` worked.
- **Pipeline.** `status` flags a test slot as `LEFT BY VERIFY` through a released Orca worker only when that worker is
  a verify dispatch (Orca task title `verify <plan>/<task>[/<subtask>]` from one read-only `task-list` per Run); an
  implement or fix worker released in the same checkout, or one whose title is unknown, no longer flags the slot.
- **Pipeline.** A plain `tier` whose `--base` has no merge-base with `HEAD` says so in the output
  (`changed lines: <n> (HEAD (merge-base <base> HEAD failed))`) instead of falling back to `HEAD` silently, and a
  `--base` starting with `-` reaches git after `--end-of-options`, never as an option.
- **Pipeline.** The `nudge` usage text says what the code does: `lastError` counts as no turn start only for a worker
  with no dispatch input record. The `tier_of` docstring names both callers that measure changed lines.
- **Delivery pipeline: leftover sync records.** A fresh task-lead dispatch removes a leftover `<task>__sync.json`, and
  `status` shows a `sync:` note only for the task's current dependency.
- `MACHINE_PATH` (`scripts/lib/plan_paths.py`) now flags a `file:` URL with a home or Users path
  (`file:///home/<name>/...`, `file:///Users/<name>/...`, `file:///C:/Users/<name>/...`) like the drive form; an inner
  path segment named `home` or `Users` (`docs/home/readme.md`) and an `http(s)` URL with `/home/` stay allowed.
- The git guard's english-only advisory now resolves a relative `git -C <path>` against the hook's cwd before its scope
  test, so `git -C ../clone commit -m '<non-English text>'` from an unrelated directory gets the advisory when the
  target is in scope.
- `tests/facts.test.sh`: the HEAD export note no longer claims that LFS-tracked files always stay pointers; it says they
  stay pointers without git-lfs and are smudged (possibly fetched, so not offline) when git-lfs is configured.
- **Tests under host load.** `tests/netcode-headless.test.sh` runs its fake `dotnet` with an 8 s timeout instead of 2 s (the fake sleep mode now sleeps 20 s, so the timeout case still times out), so cases no longer fail at random with `dotnet test timed out after 2 s` on a loaded host.
- **Tests under host load.** `tests/orca-wait.test.sh`: the young-guard case no longer depends on scheduling delay, and the INT case runs under run-all (or states why it cannot).
- **Tests under host load.** `tests/routing.test.sh` retries a scenario once, and only when the snapshot failed with a git timeout; any other failure is reported at once.
- **Tests under host load.** `testlab` live host-guard test bounds the sampler's own CPU tolerant of a busy host; the read-only assertion stays.
- **run-all.** The test slot takeover message now goes to stderr instead of stdout, so it no longer mixes with run-all's progress output.
- **netcode-headless.** The evidence prune now orders directories created in the same second by the full timestamp and then numerically by pid, instead of lexicographically on the pid part.
- **Pipeline.** Git path names are now read raw (unquoted), so a non-ASCII owned file is matched to its task instead of being reported as a change outside every task's owned paths, and a hand merge resolution in it names the file in plain UTF-8 (git output is stripped of ASCII whitespace only, so a name ending in U+00A0 survives). A name git still quotes (a tab, newline, double quote or backslash) stays quoted, is owned by no later task and so makes the review STALE (fail-safe).
- **Pipeline start base.** A task whose dependencies are all merged into the topic (a dependency branch already on the
  topic counts as settled even when its phase still reads candidate or reviewed) starts from the topic, not from that
  dependency's old branch tip, and `dispatch --phase lead` writes no `<task>__stack.json`. A task branch cut from the
  topic ahead of the plan base now uses the topic as its review base and own start, so the tier command and the review
  select only the task's own delta instead of every suite. A stack record whose dependency was integrated before the
  task branch was cut is ignored by `status`, verify/review/qa dispatch and the gate (no `stacked on` note, no
  `integrated before its dependency` blocker). Stacking on one in-flight dependency is unchanged.
- `tests/assetgen.test.sh` runs on Windows again: the `AG` client strips the carriage return from the exit code that
  `tests/fixtures/assetgen/agserver.py` writes in text mode, so `return "$rc"` no longer fails with "numeric argument
  required" and every server-served case gets its real exit code.
- **`vfx-style` artifacts no longer FAIL the VFX quality plugin.** The plugin returned `vfx-kind` FAIL
  ("unrecognized VFX artifact kind") for every `vfx-style` artifact; it now grades them with `vfx-style-profile`.
- **vfx-plan gameplay wording.** A request such as "shadow strike cooldown" or "increase the fire bolt damage" plans
  as `NOT_VFX`: the effect-noun pattern ignores a noun followed by a gameplay stat word. A positive control ("make a
  shadow strike") still plans as VFX (`tests/vfx-production.test.sh`).
- **pipeline.test.sh NOKILL.** The cleanup check matches only the word `kill` (word boundaries), so a checkout path
  such as `feat-skills-vfx-graph-touchpoints` no longer trips it.
- **Workspace default.** With `RPG_FACTORY_WORKSPACE` unset, `factory-context.sh` and `fstate.workspace` convert the registry workspace default to the platform path form, allowing Git Bash for Windows to find the workspace instead of reporting "markers not found". `default_workspace` also uses the registry default when one is supplied. `check-registry.sh`, `netcode-headless.sh` and the remaining shell and Python readers (`pin-plan.py`, `pin-status.py`, `skill-citations.py`, `factory-cmd.py`) also use the platform form, and a test detects scripts that hard-code the WSL-form default.
- **Workspace default.** Added shared shell and Python workspace default helpers, and used the shell helper in `tests/routing.test.sh` and the live checks in `tests/run-all.sh`. When `RPG_FACTORY_WORKSPACE` is unset, the shell helper uses `/c/Workspaces/UnityIndie` on Git Bash, MSYS and Cygwin and `/mnt/c/Workspaces/UnityIndie` elsewhere; the Python helper uses the native path form. Previously run-all's live checks used the WSL form, which fails on Git Bash for Windows. `scripts/checks/pin-plan.py`, `scripts/checks/pin-status.py`, `scripts/checks/wire-parity.sh`, `scripts/checks/netcode-headless.sh`, `tests/routing-properties.test.py`, `tests/dogfood.sh` and `tests/dogfood-codex.sh` now use the helpers too, so no caller hard-codes the default.
- **Workspace default on Cygwin.** `rpgf_platform_path` and the workspace default now map a WSL-form path to the cygdrive form (`/cygdrive/c/...`) or the `cygpath -u` answer when `cygpath` is on PATH; MINGW and MSYS keep the Git Bash drive form.

## [1.9.2] - 2026-11-12

asset-gen now loads the comfyui skill in every mode, which fixes the dogfood scenario that failed since 1.7.0. 1.9.0 and 1.9.1 were merged but not tagged (their release gates failed on issues fixed since); 1.9.2 includes everything in them.

### Fixed

- **asset-gen loads comfyui in every mode.** The skill told the session to invoke `rpg-factory:comfyui` only in step 1 of
  its workflow, so a `plan` or `analyze` task (and the dogfood scenario `asset-gen`, which failed with "expected comfyui
  not invoked" since 1.7.0) answered without it. The prerequisite block now asks for it first, in every mode.

## [1.9.1] - 2026-11-12

Fixes the 1.9.0 release gate on Windows hosts: quoted skill frontmatter and CRLF-safe checks. 1.9.0 was merged but never tagged, because its release gate failed on these issues; 1.9.1 is the first tagged release since 1.8.0 and includes everything in 1.9.0.

### Fixed

- **Wire parity.** Ignore line endings when comparing Wire.cs files, preventing false differences on Windows checkouts with autocrlf enabled.
- **Registry fragments.** Make the split round trip comparison safe for CRLF checkouts.
- **Art2d workflow.** Use the current Python interpreter for subprocess validation, avoiding the Windows Store python3 stub.
- **Frontmatter.** The `description` of `skills/pin-bump`, `skills/unity-client-tech` and `commands/assetgen.md` held an unquoted `: `, so the YAML frontmatter did not parse and `claude plugin validate --strict` failed. Each description is now a double-quoted YAML string with the same text.

## [1.9.0] - 2026-11-11

Run-lead visibility (task-lead reports reach the run lead and show in status), CI coverage for the generic delivery suite, hardened checks and a renamed guard package.

### Added

- **QA runner.** `tests/delivery-generic.test.sh` runs in `tests/run-all.sh` (it was in no suite list) and `tests/affected.py`
  selects it for a change under `skills/delivery/`, to `scripts/factory-pipeline.py` or to `scripts/lib/pipeline_route.py`.
  `tests/affected.test.sh` covers the selection. The `tests/plan-paths.test.sh` suite is wired the same way, but only runs
  once the file exists: `--list-suites` leaves out a listed suite whose file is absent and `--only-suites` rejects it as
  unknown (a stand-in `RUNALL_SUITES_FROM` list keeps every name).
- **QA runner.** `tests/run-all.sh` counts a WARN apart: the summary reads `..., S skipped, W warned` only when `W > 0`,
  and the exit code ignores it. `tests/run-all-parallel.test.sh` checks this end to end with a config WARN. A moved skill
  citation is counted as a warning the same way at `-j 1` and `-j N`; the `--fix` hint is a plain note.
- **Guard tests.** `tests/git-guard.test.sh` has a deterministic repro for the empty git-guard output: with no `git` on
  `PATH` the guard's git probe returns an empty string, the branch is unknown, the `commit on protected branch` advisory
  is never produced and the hook prints nothing at rc 0.
- **Lead report in status.** The new `factory-pipeline.py report` verb records a task lead's report, and `status <plan>` shows per task the last lead report and READY_FOR_PR, so a run lead polling status sees completion without messages. `delivery.md` section 8 states the rule: the run lead polls status and never relies on messages alone; a task lead records its report before it sends the status message.
- **Slot holders and busy-directory processes named.** `status` and `cleanup` name the processes that hold a test slot for the plan's worktrees (PID, checkout, start time) and the orphaned processes (`wsl.exe` `sleep infinity` and the like) that keep a released worker's task directory busy (PID, command, start time). They never kill one.
- **Orca repo visibility.** `dispatch --phase lead` (and child placements) print `orca repo set --repo path:<repo> --external-worktree-visibility show` before the worktree add when `orca repo list --json` shows `hide` for the repo; `delivery.md` section 4 "Orca visibility" and the `.claude/CLAUDE.md` lesson name it.
- **Model-unavailable probe.** The Codex gateway's 503 wrappers (`[codex/<model>] [429]: The usage limit has been reached`, `[400] ... model_not_found`) map to MODEL_UNAVAILABLE with the upstream reason in the stall and route helpers.
- **Tier plan usage.** `factory-pipeline.py tier` with a positional plan argument now fails with a usage error instead of misreading it.

### Changed

- **QA runner.** A change to `scripts/factory-pipeline.py` or `scripts/lib/pipeline_route.py` selects only
  `tests/pipeline.test.sh`, `tests/delivery-generic.test.sh` and a suite that names the file itself, not the ~19 suites its
  import closure reaches. Only selection is narrowed; the suite-reuse hashes keep the conservative closure.
- **QA runner.** `RETRY` lines a passing suite printed (a flaky step it retried) are shown under its PASS line, at `-j 1` and
  in the `-j N` queue. They are no failure and the PASS record is published as before.
- **Guard tests.** The git-guard `RETRY` line now carries the first try's evidence: `rc`, `elapsed` in ms and the first
  300 characters of stderr. Its literal prefix is unchanged.
- **QA runner.** The py_compile and release-policy checks in `tests/run-all.sh` accept the guard package under either
  `scripts/lib/guard/` or `scripts/lib/rpgf_guard/`, and skip a glob that matches no file.
- **Waiter message types.** `scripts/orca-wait.sh` receives `status` messages by default, so a task lead's report is no longer dropped, and survives heartbeat batches that carry no `deliveryId`.
- **Orphaned waiter.** When Claude Code reaps a background waiter's shell, the orphaned `orca-wait.sh` lock holder now exits when its parent dies, and the next waiter names an orphan PID instead of only exiting 3 "already held". A stale acquire guard is reclaimed.
- **Implementer refusal.** The implementer refusal now covers subtask records, not only plan tasks.
- **`verdict --fallback` text.** The usage text and the "available now" error state that `--fallback` takes the unavailable agent, not its replacement.
- **Test speed.** The `cli-selftest` case of `tests/pipeline.test.sh` runs faster (about 61 s before) and its selftest is stronger.

### Fixed

- **Checks.** `tests/fixtures/run-checks-cleanup-failure.py` patches `runner.procrun.signal` (where the SIGKILL lookup
  lives) and asserts `scripts/run-checks.py` no longer carries a `signal` attribute; the unused `import signal` is gone.
- **Facts.** `tests/facts.test.sh` checks the return code of `git read-tree`: a HEAD tree that cannot be read is a FAIL
  for the fact (naming fact and repo) instead of a pass on a missing disposable index. The `git archive` HEAD export
  omits submodules (empty gitlinks) and leaves LFS-tracked files as pointers; the suite now prints one `NOTE` per repo
  with both counts and keeps grading the committed HEAD, so the suite stays offline.
- **UI catalog.** The `ls-tree` failure reason of `scripts/ui/ui_catalog.py` includes git's stderr, so an unreadable
  ref says why.
- **Pipeline.** `scripts/lib/plan_paths.py` converts Git Bash (`/c/ws`) and WSL (`/mnt/c/ws`) drive spellings in plan
  paths and in the workspace root environment variable on Windows Python; other platforms are unchanged.
- **Guard.** `scripts/lib/guard/` is renamed `scripts/lib/rpgf_guard/`, the name it was already imported under, so
  nothing called `guard` is importable from `scripts/lib`. Guard behaviour is unchanged.
- **QA runner.** `tests/affected.py` no longer starts a bare `bash` for its tool-version hash: on Windows that is the WSL
  launcher. It uses `find_bash()` from `scripts/lib/shells.py`, and records `absent` when no bash is found.
- **Routing golden.** `tests/routing-golden.test.sh --update` keeps the host-dependent `absolute path (...)` scenarios the
  host cannot evaluate (the cygpath and `/mnt/c/` forms exist only on Windows) instead of deleting them. A scenario this run
  recorded takes the new record; an ordinary scenario missing from the run, or a host-dependent one no longer declared in
  `tests/routing.test.sh`, is dropped. The merge and the comparison are functions with a self-test on small fixtures.
- **QA runner.** The shared git config copy (`GITCFG_COPY`) is no longer left in the temp directory: it is removed at once
  when it could not be filled, and after a config WARN `runall_cleanup` removes it.
- **Released workers.** `status --orca-run` no longer lists released workers as UNRELEASED.
- **Lead report in a no-worktree repo.** In a repo without task worktrees the task HEAD is the integration branch and moves when the next task commits; a finished task (phase integrated or qa) keeps `READY_FOR_PR: yes` and no stale marker while its lead report is an ancestor of the HEAD. A report at a commit outside the HEAD's history is still stale.
- **Review findings of the lead-report task.** `status` READY_FOR_PR now honours subtask FAILs and stale reviews; slot holders are named in prefixed and lineage-only child worktrees too; and `tests/pipeline.test.sh` exits 2 on an empty case name inside a list (`--case tier,,status`, `--case ,tier`, `--case tier --case ,`), validated per selector as it is parsed instead of after the commas became spaces.
- **Repo visibility hint for a linked worktree.** A worker placement whose repo path is a linked worktree gets the `orca repo set ... show` hint for the main checkout, which is what `orca repo list` holds.

## [1.8.0] - 2026-11-11

Slimmer task workflow (CLAUDE.md and delivery.md split, tier XS, base health, run-report loop), lean QA, in-session subagent rules and generic delivery skill.

### Added

- **Pipeline known failures.** A plan may list `known_failing` (`[{check, reason}]`) for checks that already fail at the
  task base. `validate` warns per entry and rejects malformed ones. The task-lead, task QA and integration QA specs carry
  the list with the rule: a failure of a listed check that also fails at the base is `FAIL_AT_BASE` (named on the QA
  report, not a task FAIL), and a listed check that now passes is reported as fixed. `dispatch --phase lead` prints a
  base health hint (`gh run list --branch <base> --limit 1`, print only) for a repo with a GitHub remote.
  `templates/pipeline/qa-report.md` gains `Failing at base` and `Fixed` lines.
- **Tests.** `tests/delivery-generic.test.sh` keeps delivery.md at most 32768 bytes and the Orca lineage command only
  in section 4 "Orca visibility".
- **Doctor.** `/rpg-factory:doctor` reports the Codex subagent setup (dev tool `codex-subagents`, probe
  `codex:subagents`; used by `delivery`, so the routed snapshot does not list it): `codex features list` must show `multi_agent` on, and `agents.default_subagent_model` and
  `agents.subagent.model` of the Codex config (`CODEX_HOME` or `~/.codex/config.toml`) must be inside
  `pipeline.models.scope.codex`. Otherwise it is a WARN line that names the fix (`[agents] default_subagent_model` =
  the `pipeline.subagents` Codex model). Only those two keys are read, a value that is not a model id is never shown,
  and the config is never written.
- **Dispatch.** No Orca dispatch change: `orca worker-start` and `orca agent launch` take no Codex `-c` config
  override, so the subagent model stays a Codex config setting that doctor checks.
- **Agents.** New read-only plugin agent `factory-explorer` (`agents/factory-explorer.md`): a code locator for Factory
  sessions that returns a `path:line` table and a short conclusion (at most 200 words). Tools are limited to Read, Grep,
  Glob and Bash, the model is `sonnet`, and it never edits files, runs git writes, calls Orca or the pipeline dispatch
  and verdict, or spawns agents.
- **Delivery.** New skill `rpg-factory:delivery`, usable in any repository or workspace: the two-level flow (run lead,
  task leads, short sub-sessions), agent routing with model fallback, cross-model review, child worktrees, session
  release, Orca waiting, QA tiers and the plan/verdict/gate pipeline. Its reference
  `skills/delivery/references/delivery.md` is the single copy of the generic policy; factory-core loads it for its
  delivery steps. README gives a one-line pointer for `~/.claude/CLAUDE.md` and Codex `AGENTS.md`.
- **Pipeline.** `factory-pipeline.py` runs without the RPG registry: with `--registry none`, `RPG_FACTORY_PIPELINE_REGISTRY=none`
  (a pipeline-only variable) or a missing registry file it reads `skills/delivery/pipeline-defaults.json`, and every command
  it prints for a next session (task-lead spec, planner spec, `status` next lines) carries `--registry none`.
  The installed plugin always ships `registry.json`, so there the flag or the variable selects the defaults. A plan may set `no_worktree_markers`
  to replace the default markers. `tests/delivery-generic.test.sh` covers tier, validate, dispatch, verdict and gate
  on a throwaway repo outside any workspace.
- **Plugin review.** Point plugin repository reviewers to the plugin-specific checklist.
- **Case selection in the slow suites.** `tests/pipeline.test.sh`, `tests/parallel-policy.test.sh`, `tests/routing.test.sh`
  and `tests/git-guard.test.sh` accept `--case NAMES` (alias `--only`; comma list, repeatable), `--list-cases` and
  `-h|--help`. `--help` prints the usage and exits 0; an unknown argument or case name exits 2 before any fixture or
  run starts. No selector still runs every case.
- **Case maps.** A suite declares which changed files cover which case with `# case-map: <case> <path-or-glob>...`
  header lines. `tests/affected.py cases FILE SUITE...` prints each selected suite with its affected cases, or `ALL`
  when the suite has no (or an invalid) map, the suite itself or a global input changed, or a selecting file is not
  in the map. `tests/run-all.sh --affected` passes `--case A,B` to such a suite and names the cases in the result
  line, so task QA runs only the cases a change can break. An explicit `--only-suites` name still runs all its cases,
  and a case subset never writes a suite PASS record (a full-suite PASS record can still satisfy a subset).
- **Machine-wide test-run slots.** `tests/run-all.sh --affected` and `--only-suites` runs take one of
  `RPG_FACTORY_TEST_SLOTS` slots (default 2, `0` disables the cap, a non-integer exits 2) under the persistent state
  directory (`locks/run-all-slots/<n>`). When every slot is busy the run prints `run-all: waiting for a test slot`
  with the holders and queues, `--no-wait` exits 3 instead, and a slot whose holder died is taken over
  (`run-all: taking over stale test slot`). Parallel sessions now queue instead of slowing every suite 2-4x. Full
  runs keep their own lock.
- **Orca visibility for task worktrees.** A worktree made with `git worktree add --no-track` has no Orca lineage and
  lands in Orca's hidden section. `factory-pipeline.py dispatch --phase lead` (and every place that prints a worktree
  creation) now prints `orca worktree set --worktree path:<dir> --parent-worktree path:<parent> --display-name
  <topic>-<task> --workspace-status in-progress` before `orca agent launch`, with the integration (else main) checkout
  as parent; a child worktree a task lead makes gets the task worktree as parent. Documented in `delivery.md` section 4
  ("Orca visibility"); `tests/pipeline.test.sh` asserts the line and `tests/parallel-policy.test.sh` has a mutation case.
- **Routing scenarios** in `tests/routing.test.sh`: the generic `delivery` skill is never routed as lead or co-lead,
  neither for an unrelated path nor for its own `delivery.md`.
- **Delivery.** The run report (`delivery.md` section 8) gets a "Cost" table, one row per session plus the run lead's
  total, filled from what the runtime shows and `NOT_AVAILABLE` when unmeasured (an estimate is never presented as
  measured). In the integration commit the report's limitations and follow-ups go to the project's backlog, one topic
  each, and every new operating lesson to the file the project's learning-loop rule names.
- **Operating lesson.** `.claude/CLAUDE.md` says never to stop a process by pattern (`pkill -f <name>`): a worker that
  did so to stop its own duplicate skills-lint run may have killed other sessions' runs. Stop only the PID you started.
- **Delivery.** `skills/delivery/references/delivery.md` section 8 has a new subsection "In-session subagents": a
  subagent is a read-only scout, never a writer, a review or a QA verdict. It holds the per-role table (access, when,
  max parallel, limits; the data lives in registry `pipeline.subagents`), the default subagent model (Claude Sonnet 5.5
  through `rpg-factory:factory-explorer`; Codex uses the `pipeline.subagents` codex model) and the general rules. The
  canonical sentence sits under the marker `policy:subagents-read-only`, and `tests/parallel-policy.test.sh` checks
  it (marker deleted, duplicated or changed).
- **Pipeline.** Every session prompt `scripts/factory-pipeline.py` prints now carries one line with its role's subagent
  rule, read from the registry `pipeline.subagents` through `scripts/lib/subagent_policy.py` `rule(reg, role, agent)`:
  the planner, the task lead (a new rule 7; the push rule is now rule 8), implementation sessions (shared and child),
  review (the reviewer's own model, the verdict stays the reviewer's) and task and integration QA (no subagents). The
  rule names the agent that actually runs the session: with `--runner agent` that is Claude, so a Codex review turned
  into a Claude SAME_MODEL review names Claude's Sonnet alias. A registry without `pipeline.subagents` exits 1 with
  nothing dispatched.
- **Registry.** New `pipeline.subagents` policy: per role (run_lead, planner, lead, implement, review, qa) the subagent
  access (`none|read`), `max_parallel` and the one situation that justifies a subagent, plus the forbidden actions and
  the subagent model per agent. The default subagent model is Claude Sonnet 5.5 (`claude-sonnet-5-5`, alias `sonnet`,
  agent `rpg-factory:factory-explorer`); Codex uses `gpt-6.1-terra` at effort `medium`. `scripts/lib/subagent_policy.py`
  `rule(reg, role, agent)` turns one entry into the sentence a dispatch prompt carries.
- **Checks.** `scripts/check-registry.sh` fails when a subagent model or effort is outside `pipeline.models.scope`, or a
  Claude alias is not the `pipeline.models.agent_tool_alias` of its model. New suite `tests/subagent-policy.test.py`
  covers the rule text per role and agent, the missing block and the scope failures. The suite runs `check-registry.sh`
  through the Git Bash resolver (`scripts/lib/shells.py`), so it also runs on Windows.
- **Pipeline.** Tier XS for a tiny prose-only change (registry `pipeline.tiers.XS`: every path prose, at most 3 files
  and 40 changed lines, no contract or generated path). `tier` prints `Tier: XS` when it applies and `above XS:` with
  the reasons otherwise (`tier --plan` counts the changed lines of the checkout). `validate` accepts a one-task XS plan
  and rejects a path that is not prose, a second task or too many paths. `dispatch --phase lead` on an XS task starts
  no task lead: it prints the run lead's own steps (edit and commit on the plan topic branch, one cross-model review,
  the task tier command, the `tier XS: lead ran task suites` QA verdict, gate); `--phase implement` is refused. Its
  review reads the topic checkout and pairs against the run lead's model. The gate accepts the XS review plus the
  lead-run QA and blocks when the committed diff is above the XS thresholds.

### Changed

- **Delivery.** `skills/delivery/references/delivery.md` states each rule once and shrinks from 57813 bytes (main with
  the single verify flow) to 32727 bytes (the Orca lineage lesson lives only in section 4 "Orca visibility"; session
  release, "sub-sessions never commit" and the one-full-run-per-machine rule are stated once). The verdict, verify,
  fallback and model CLI details moved to `docs/pipeline-cli.md`, the tier command details of this repo to
  `tests/README.md`. `skills/delivery/SKILL.md` and `skills/factory-core/SKILL.md` point to delivery.md section 10
  instead of restating the flow steps. delivery.md now states that a plan task carries a `kind` for the "Which model"
  routing, and that the integration checkout itself gets the main checkout as its Orca lineage parent.
- **Policy.** `skills/factory-core/references/parallel-work.md` keeps only the UnityIndie specifics (Unity no-worktree
  repos, the `unity-test` resource, registry repos, human gates and release rules) and points to `delivery.md`.
  Dispatch specs cite `references/delivery.md`.
- **Pipeline prompts.** Direct implementation, review and QA workers to their complete specs and consult delivery policy only when blocked.
- **`tests/pipeline.test.sh` is faster.** The multi-wave fixture repositories are built once per run as templates and
  copied per case, independent cases run as parallel child runs (`PIPELINE_TEST_UNITS`, default 4) whose output is
  printed in case order, and the assertion helpers match in bash instead of forking a subshell and `grep` per check
  (`PIPELINE_TEST_MATCH=check` compares both); `PIPELINE_TEST_TIMES=1` prints each section's wall time. On a loaded
  machine the full run (710 assertions) went from 59m51s to 14m12s, and `--case validate` (12 assertions) takes 17 s.
- **One verify session per task.** A task is reviewed and tested once, after every subtask is committed. New
  `factory-pipeline.py dispatch --phase verify --sha <sha>` starts one fresh session of the reviewing model: it reviews
  the diff first (a blocking finding is a FAIL and no test runs), then runs the task tier command once. After a FAIL and
  a fix, one fresh re-verify session reviews the fix delta and reruns the failed suites plus what the fix touched.
  `verdict --phase verify` records the review and QA verdicts of the SHA. `--phase review` and `--phase qa` stay for a
  lead that needs only one of them, for example integration QA. `status` names `--phase verify` after the last subtask.
- **Implementers run no suites.** An implementation spec asks for a syntax check of the edited files only. `validate`
  warns when a task's `checks` would make an implementer run a suite.
- **No per-subtask review.** The gate no longer blocks on a subtask review. A prose subtask written by the reviewer's
  model is covered by the verify review. A code subtask written by the reviewer's model is printed as an accepted
  `SAME_MODEL (single verify)` note.
- **Leads do not re-run checks.** The task lead and the run lead read the verify report. The run lead keeps only the
  integration QA and CI.
- **Narrower selection.** `tests/run-all.sh` and `tests/affected.py` are no longer global inputs of
  `tests/affected.py`. A runner change selects `tests/run-all-parallel.test.sh` and `tests/affected.test.sh`, and a
  change to `tests/affected.py` selects `tests/affected.test.sh`. CI still runs every suite.
- **Policy.** `delivery.md` sections 1, 6 and 10 and the QA tiers table describe the single verify flow (new
  `policy:single-verify` marker). `parallel-work.md`, `.claude/CLAUDE.md` and the `delivery` skill point to it.
  `tests/parallel-policy.test.sh` checks the new table rows and that the rule has one copy.
- **`dispatch --phase qa` prints the case list.** The QA spec names the exact cases `tests/affected.py` selects for the
  candidate, so task QA runs only the cases a change can break.
- **`dispatch --phase implement` forbids whole slow suites.** An implementer runs only the targeted checks of its spec
  and, in a suite with cases, only the cases its change touches (`--case`).
- **Lead QA for tier S and docs-only tasks.** Those tasks get the task lead's own QA verdict instead of a QA session.
- **QA tiers carry typical times, and the test-run slot rule replaces the "at most 2 full runs" lesson.** `delivery.md`
  section 10 and `.claude/CLAUDE.md` describe the machine-wide test slots (`RPG_FACTORY_TEST_SLOTS`, default 2): a busy
  machine queues targeted runs instead of slowing every suite 2-4x, and a QA worker's background run is stopped before
  the worker is abandoned. `parallel-work.md` keeps only the RPG slot names and case selection.
- **Repository guidance.** Slimmed `.claude/CLAUDE.md` from 23 KB to about 8 KB; moved architecture to `docs/architecture/overview.md`, the release procedure to `docs/releasing.md`, and the full command list to the `Commands` section of `scripts/README.md`. Skill touchpoints now read the Skills paragraph from the architecture overview.

### Fixed

- **Tests.** `tests/delivery-generic.test.sh` expected key set now includes `subagents`, as `pipeline-defaults.json`
  has. The `tests/parallel-policy.test.sh` "rule moved out of section 5" mutation ends its range at the Orca-first
  rule again instead of deleting to the end of the file.
- **Delivery pointers.** The delivery and factory-core skills now state the tier XS exception (no task lead, the run lead edits the files) next to the "every tier gets a task lead" rule. Stale pointers that named `parallel-work.md` for delivery policy now point to `delivery.md` (section 5, section 10 "Model choice") or `docs/pipeline-cli.md`, and the full command list is pointed to `scripts/README.md` "Commands". `tests/orca-commands.test.sh` also checks the Orca commands cited in `docs/pipeline-cli.md`. `tests/affected.py` runs `tests/delivery-generic.test.sh` for a change to `skills/delivery/references/delivery.md`, so its size cap is no longer missed by task QA.
- **Pipeline: gate after a topic sync into a task branch.** A task branch that merged the topic (after the topic took a
  default-branch merge through another task) no longer makes earlier tasks' reviews STALE. Only that sync merge's own
  conflict resolutions count; the merging task's current review covers them when it owns the path and depends on the
  earlier task. A real post-review edit on the topic or in a task branch stays STALE.
- **Pipeline: cleanup.** `cleanup` reports a leftover task directory (empty or not), an Orca record of a removed worktree and a prunable git worktree record as LEFTOVER, never CLEAN, with `git worktree prune` and `orca worktree rm --worktree path:<dir>`; a plain git task worktree is removed with `git worktree remove` (no `--force`). Before a removal it names the Orca terminals still bound to the worktree and asks the task lead to confirm each released worker's CLI exited. A directory Windows reports busy is named to the user (PID, command) and never killed. `delivery.md` section 8 records these cleanup rules; section 4 names `orca worktree set` as the only lineage step, never `orca worktree create`.
- **Pipeline: gate after a default-branch merge.** `gate` no longer marks a review STALE when its owned paths have the same content as at the reviewed commit, or when the changes arrived through a merge of the default branch (only that merge's own conflict resolutions count); a real later change still makes it STALE. The plan file and its `report.md` belong to the run lead and are never listed as changes outside every task's owned paths.
- **Tests: affected.** `tests/affected.py` maps `agents/*` to `tests/skills-lint.sh`, so `run-all --affected` and suite reuse no longer skip the agent lint when only an agent file changes.
- **Docs: README.** The doctor row lists the dev-tool state WARN next to OK / DOWN / MISSING.
- **`tests/parallel-policy.test.sh` and `tests/orca-commands.test.sh` read the single policy copy.** After the generic
  policy moved to `skills/delivery/references/delivery.md` they still read `parallel-work.md` and failed; they now check
  `delivery.md` and keep their mutation and command checks.
- **Moved CLAUDE.md sections.** `skill-author`, `README.md` and `docs/dogfood.md` point to `docs/releasing.md` and
  `docs/architecture/overview.md` instead of sections that moved; `docs/architecture/README.md` lists `overview.md`.
  `tests/affected.py` maps `docs/architecture/overview.md` to the `new-skill` suite and `tests/run-all.sh` reads
  `docs/releasing.md` in the release policy check.
- **Tests.** The marker, which-model, qa-tiers and Orca-first checks in `tests/parallel-policy.test.sh` now read
  `skills/delivery/references/delivery.md`, where the generic policy moved; the lint-driven mutations stay on
  `parallel-work.md`.
- **Tests.** `tests/orca-commands.test.sh` reads the cited Orca commands, the child placements and the "also deletes
  the checked-out local branch" caveat from `skills/delivery/references/delivery.md`, where split commit 9d21098
  moved them, and still checks the commands `parallel-work.md` cites.
- **Delivery.** `delivery.md` is back under its 32 KiB size cap (`tests/delivery-generic.test.sh`).

## [1.7.0] - 2026-11-09

Agent routing between Claude and Codex with availability fallback, QA tiers (full-run lock, suite reuse, narrower --affected), CI as the full-suite gate with run-all --workspace-only, worker stall detection, multi-wave gate attribution and post-merge cleanup.

### Added

- Route pipeline implementation, planning, review and QA by task kind and available models, with per-run MODEL_UNAVAILABLE marks and automatic SAME_MODEL fallback reviews. A subtask needs an implementer or a kind; routing honors the registry routing defaults and candidate agents, and detects Orca account availability with UTF-8 output. `validate` does not probe availability, and the planner reads no per-run MODEL_UNAVAILABLE marks.
- Record the model `dispatch --phase implement` started per task and subtask; review, QA, `verdict` and the gate pair against that record (else the planned routing), never current availability, so a model that returns after a fallback does not review its own work as cross-model.
- `verdict` stamps a SAME_MODEL fallback only when that candidate's `dispatch --phase review` was a fallback for the same reviewer, and refuses `--fallback` for available models, unknown agents and QA verdicts; `verdict --subtask` pairs against the subtask's routing (its record, its review dispatch, or `--subplan`), not the task's.
- Bind subtask review coverage to its reviewed paths: later edits require a fresh paired review; legacy verdicts conservatively cover all task paths.
- The gate does not let a task review launder a subtask: a subtask whose recorded implementer differs from the one the task review paired against, or is the task reviewer's own model, needs its own PASS review by its pair or a dispatch-recorded SAME_MODEL fallback review (noted `SAME_MODEL (fallback: <pair> unavailable)`).
- Warn about unexplained model overrides and plans using only one model; expose model choices and reasons in dispatch and status. `status` reports a plan task without `id` as INVALID, and `check-registry.sh` accepts a registry without `pipeline.qa_prefer`.
- **`tests/run-all.sh --workspace-only`.** Runs only what CI cannot run: the live-workspace suites and checks
  (facts, live pin status, skill citations, routing history replay, `claude plugin validate`), with the suite reuse.
- **`-h` / `--help`.** `tests/run-all.sh` prints its usage header and exits 0. An unknown argument exits 2 with the
  usage header and never starts a run.
- **Pipeline.** Multi-wave plans: the gate accepts an earlier wave's review when a later wave's changes under its paths
  are covered by the later task's own current PASS review (and QA where required), with commits attributed to tasks
  by the topic's merge commits. Unreviewed changes and evil merges still block. `status` judges review currency with
  the same rule, so `status` and the gate agree on shared dependent paths.
- **Pipeline.** `verdict` records the true implementer of a task (the task record, else the unanimous subtask records,
  else the review dispatch or the planned routing) and the subtask implementers; `--implementer` declares it (refused
  when it conflicts with an implementer the dispatch recorded), and the gate pairs the review against the recorded
  implementer.
- **Pipeline.** `status` shows a task's own current QA and reports integration QA staleness as such; a QA recorded a
  moment ago is never STALE.
- **Pipeline.** `verdict --report` requires an existing file; `--note TEXT` takes free text.
- **Pipeline.** `check-registry.sh` ties the kind enum copies (the subplan schema and the registry schema
  `agent_routing`) to `docs/schemas/pipeline-plan.schema.json` and fails when one differs.
- **run-all.** One full run per machine: a full `tests/run-all.sh` (no `--affected` or `--only-suites`) and every
  `--release` run take a lock in the persistent state dir; the shared-config snapshot is taken after the lock. A second full run waits and prints `waiting for full run <pid> in <checkout>`;
  `--no-wait` exits 3 instead, and a lock whose holder is dead is taken over. A holder counts as alive when its PID
  answers `kill -0` or, on Git Bash, when the Windows PID it recorded from `/proc/$$/winpid` is in `tasklist.exe`, so a
  full run started from another MSYS or Cygwin runtime is not taken over. Takeover prints
  `run-all: taking over stale full-run lock (<pid>)`. Only one waiter reclaims a stale lock, and a lock that a new
  holder has not finished writing is not taken over.
- **run-all.** A full run on a clean tree writes a result record for that tree; `--reuse` exits 0 at once on a PASS
  record of the same clean tree with at least the same coverage (a `--no-workspace` or `--no-claude` record does not
  satisfy a run without that flag) and prints `reused full run at <HEAD> (tree <tree>, <date>)`. `--release` never
  reuses the record.
- **run-all.** Suite-level reuse: each suite's PASS is recorded under a hash of its inputs (`tests/affected.py hashes`,
  the conservative rule: the suite file, the paths it names, every file in the tree of each code file the suite
  reaches, such as `scripts/ui/data/*.json`, helpers with a caller edge included, the global inputs and the tool
  versions; only `scripts/lib` stays narrowed to its importers, suites directly in `tests/` are not tree data and the
  index docs `scripts/README.md` and `tests/README.md` count only where a suite names them), and a later run skips that suite and
  prints `PASS  <check> (reused <suite> inputs <hash>)`. Suites graded by a postprocessor, checks that read the live
  workspace (a `run` inside a live block too) and `--no-history` runs are never reused, no record is published when the inputs changed during the run, and a suite that skipped a case for a missing tool
  publishes no PASS record (a later run with the tool runs it).
  `--no-reuse` runs every suite; `--release` never reuses.
- **run-all.** `--only-suites LIST` runs only the named suites (comma-separated paths), unioned with `--affected` when
  both are given; neither takes the full-run lock. A name run-all does not run (a missing file, or a suite without a
  run-all line such as `tests/dogfood.sh`) exits 2. `--list-suites` (read-only) prints the names `--only-suites`
  accepts under the current flags (release-only suites need `--release`). A one-suite `--only-suites` run took 76 s before and 14 s after.
- **run-all.** With `--affected` or `--only-suites`, the live-workspace blocks and the checks that run a script outside
  a suite line (`scripts/checks/skill-citations.py`, `scripts/factory-context.sh`, `scripts/checks/pin-status.py`,
  `pin-plan.py`, `package-ready.py`, `netcode-headless.sh`) are selected like suites by that script path, else they
  count as not affected; `--only-suites` may name such a script.
- **run-all.** `--affected` selects the suites with one `tests/affected.py select-many` call per run instead of one
  call per suite.
- **run-all.** When `python3` resolves to the Windows Store alias, run-all puts the real Python directory first on
  `PATH` for the suites (about 70 ms saved per call); the user's system is not changed.
- **Tests.** `tests/affected.py` no longer treats `scripts/lib/*` as global. Selection (`--affected`, `select`,
  `select-many`) follows the narrow static graph: Python imports (parsed with `ast`, plus a text scan) and the shell
  and jq helpers a script loads or runs by name, through every tracked code file on the way, so a lib module or a
  helper selects only the suites of the scripts that reach it; a module it cannot map still selects every suite. A
  miss there is caught by the integration full run. `affected.py hashes SUITE...` prints each suite's input hash for
  suite reuse (`-` when reuse is unsafe) under the conservative tree rule above, because a false PASS is the risk
  there. `tests/affected.test.sh` covers both rules.
- **Guard.** `scripts/git-guard.py --batch` evaluates JSON-line cases in one process through the same evaluation as
  the hook. `tests/git-guard.test.sh` runs most cases through it and keeps a representative set on the real hook
  process (exit codes, `; exit 0` wiring, crash safety); the case count is unchanged. Suite wall time: 717 s before,
  about 96-128 s after.
- **Pipeline.** QA tiers (registry `pipeline.qa_tiers`): `dispatch --phase qa` prints one tier command. Task QA runs
  `tests/run-all.sh --affected --base <review base> [--only-suites <check suites>] -j 2` (the suites the task's checks
  name that `tests/run-all.sh --list-suites` lists, each once; only a plain standalone suite command or a plain
  scoped `tests/run-all.sh` invocation is folded into it, every other check that mentions run-all is printed
  `DO NOT RUN`, other checks stay whole extra commands)
  and its spec forbids a full run. `verdict --phase qa --state FAIL --failed-suites LIST` records the failed suites;
  the next QA dispatch on a new candidate reruns those that `tests/run-all.sh --list-suites` lists, each once, with
  `--affected --base <that FAIL's candidate>`. The tier commands are read from registry `pipeline.qa_tiers`. A repo
  without `tests/run-all.sh` keeps the previous QA body: its checks and the `run-checks.py` fast tier. Integration
  QA runs `tests/run-all.sh --reuse -j 4` under the lock. `validate` warns when a task's checks contain a full
  `tests/run-all.sh` or its acceptance requires a full run (`full runs belong to integration QA`).
- **Pipeline.** Task QA never prints a runnable full run, and no check is dropped silently. A `tests/run-all.sh`
  check is folded into the tier command only when it is one plain standalone scoped invocation: an optional
  `env -u TMPDIR` and `bash` prefix, plain flag tokens (no quote, backslash, `#`, `$`, backtick, operator,
  redirection or newline) and `--affected` or `--only-suites` among them. Every other check that mentions run-all,
  a plain full run included (`tests/run-all.sh -j 4`, `tests/run-all.sh -j 4 && ...`, `bash -c "tests/run-all.sh -j 4"`,
  `sh tests/run-all.sh`, a quoted, escaped or commented form), is printed in the QA spec as an extra command
  `DO NOT RUN (...; report it NOT_RUN)`; the QA session reports it NOT_RUN. Without a review base the task QA command is
  `tests/run-all.sh --only-suites <check suites> -j 2`; with no check suites either, the spec prints `NONE` and asks
  the task lead for a base. When two extra commands run the same suite, the `env -u TMPDIR` form is kept.
  `verdict --failed-suites` accepts any suite `tests/run-all.sh --list-suites` lists (for example
  `testlab/tests/test_lab.py` and `scripts/check-registry.sh`).
- **Pipeline.** A tier S task (plan or task tier S, or every owned path prose: a `.md` file anywhere, a path under `changelog.d/` or a `skills/` directory path; a non-`.md` file under `skills/`, `docs/*.json` and `docs/schemas/` are not prose) needs no QA session: the task lead runs the task QA command after the review PASS and records
  `verdict --phase qa --state PASS --by <lead> --note 'tier S: lead ran task suites'`. The gate accepts such a
  lead-run QA verdict (note starting `tier S`, no QA session) only for a tier S task. A QA PASS from a fresh QA
  session is accepted as before for every tier, including the one-model fallback where the implementer's model runs
  QA.
- **Pipeline.** The gate judges a subtask review's currency with the multi-wave attribution the task level uses, and
  from the subtask's own paths instead of the task's whole owned paths: a later wave merged with its own current
  PASS review does not make an earlier subtask review STALE, while unreviewed changes still do. A later sibling
  subtask's own current paired PASS review also covers its changes to an earlier subtask's paths (for example a fix
  session that edits files an earlier subtask implemented). That credit covers only the sibling's commits made after
  it started (its recorded implement dispatch); a sibling without a recorded start gets no credit.
- **Pipeline.** `verdict --subtask <id> --fallback '<model> unavailable' --note TEXT` records a SAME_MODEL fallback
  subtask review after the fact, for a review made before dispatch recorded fallbacks (for example during an outage
  of the paired model). The retrospective form is for subtask reviews only: without `--subtask` it is refused, and a
  task review keeps a dispatch-recorded fallback or `gate --allow-same-model`. `--note` is required and the reviewer must be the implementer's model; the gate shows it as an accepted fallback
  with its reason and note, never silently. The bare `verdict --fallback <model>` form also requires `--note`.
- **Pipeline.** A workspace-relative `repos.<key>.path` in a plan is resolved under the workspace wherever the
  pipeline reads a repo path.
- **Tests.** `tests/affected.py` selects the parallel-policy suite for changes to `scripts/orca-wait.sh` and
  `tests/orca-wait.test.sh`.
- **Plans in the repo.** `docs/plans/` holds the plugin's pipeline plans (`docs/plans/<topic>.json`, starting with
  `plugin-flow-2.json`), the backlog (`docs/plans/backlog.md`) and run reports (`docs/plans/<plan>/report.md`), so a
  run can resume from any clone. `docs/plans/README.md` states what stays in the per-machine state dir (verdicts,
  specs, subplans, Orca state: a new machine re-runs review and QA) and the portable `repos.<key>.path` forms.
  `tests/parallel-policy.test.sh` fails on any machine-specific absolute path under `docs/plans/`.
- **Portable plan repo paths.** `scripts/lib/plan_paths.py` (`resolve_repo_path`) resolves a plan-relative path and
  `${RPG_FACTORY_WORKSPACE}/<repo>` against the workspace root; a later task wires it into `factory-pipeline.py`.
- **Run lead waiter.** `scripts/orca-wait.sh --run <id>` waits on a Run for `worker_done`, `escalation` or
  `question`, acks heartbeats, keeps waiting on timeout, prints the first real message and exits; one instance per
  Run by a lock file in the state dir (`tests/orca-wait.test.sh`, fake `orca`).
- **Run report rule.** The run lead writes `docs/plans/<plan>/report.md` at integration (sessions, verdicts, checks,
  limitations) and commits it with the integration.
- **Worker stalls.** The Orca waiter reports stalled workers and exits 5; `pipeline_route.stall_reason` identifies model availability failures in terminal output.

### Changed

- **CI is the full-suite gate.** Integration QA before the PR is `tests/run-all.sh --workspace-only`; after the PR
  opens, CI green (`gh pr checks <pr> --watch`) is the merge gate; no full local run before a PR.
  `dispatch --task integration:<repo> --phase qa` prints `--workspace-only` for the plugin repo, `gate` prints the CI watch with the PR commands, and registry
  `pipeline.qa_tiers` integration is `ci+workspace`. The full
  `tests/run-all.sh --release` and `tests/dogfood.sh --installed` run only for releases. While CI runs, start the next
  task (`.claude/CLAUDE.md`, `parallel-work.md` section 10 "QA tiers").
- **Lead worktree.** `dispatch --phase lead` creates a new task worktree with
  `git worktree add --no-track -b <branch> <path> <base>` and starts the lead with
  `orca agent launch --worktree path:<path>`: `orca worktree create` writes `branch.<name>.base` into the shared
  `.git/config`, which breaks other sessions' full runs (`parallel-work.md` section 4).
- **Cleanup after the PR merges.** `parallel-work.md` section 8 adds the after-merge step: once the integration PR
  is merged into main, the run lead removes the integration checkout or worktree (not the main checkout), deletes
  every merged task branch and the integration branch locally (`git branch -d`) and on origin
  (`git push origin --delete <branch>`, only branches of this plan that main contains), releases every worker and
  starts the next plan from main. The run lead passes `factory-pipeline.py cleanup plan.json --after-merge` once the
  PR is merged: it lists these commands and reports CLEAN only when none is left (a plan `repos` path that no longer
  exists is LEFTOVER; the path must point at the main checkout).
- **Core.** `parallel-work.md` section 10 has a "QA tiers" table (task QA, re-QA, tier S, reviewer, integration QA,
  release) with the lock and reuse rules: a task never runs the whole suite, reviewers run no suites, and the only
  full run of a batch is integration QA. It replaces the "at most two concurrent full runs" rule with one full run
  per machine. `.claude/CLAUDE.md` follows: the PR rule names integration QA's full run (or a reused PASS record of
  the same tree), and Commands lists `--reuse`, `--no-wait`, `--only-suites`, `--list-suites` and `--no-reuse`.
- **Tests.** `tests/parallel-policy.test.sh` builds one minimal throwaway plugin copy, copies only the lint inputs
  per mutation and runs only the lint sections a mutation reaches, concurrently (`PARALLEL_POLICY_JOBS`, default 4).
  It also checks the QA tiers table: one copy under its marker, the required rows, no full run in the task row.
  Suite wall time: 831 s before, about 61-115 s after.
- **Tests.** `tests/routing.test.sh` caches each history replay result in the persistent state dir, keyed by commit
  SHA and a hash of the routing inputs (the suite, the registry, every script, the routing environment and the tool
  versions), and replays only commits without a cached result (`history replay: <n> cached / <n> replayed`); each
  write prunes old cache keys;
  `--no-history` skips the replay.
- **Tests.** `tests/pipeline.test.sh` captures the output of identical commands once and runs independent cases in
  parallel. It does not copy prebuilt fixture repos: per-case setup is a few git commands, and the time is in the
  `factory-pipeline.py` CLI calls. Suite wall time: 459 s before, 242 s after.
- **Pipeline.** Refinements of the agent routing: `dispatch --runner print` is a preview and writes no implementer or
  reviewer model record; `agents --down` without `--reason` prints MODEL_UNAVAILABLE once; `validate` and
  `subplan validate` warn about an unexplained implementer override also for items without `kind`, against the default
  routing; a legacy subtask verdict is suppressed only by the modern record of the same subtask with the current
  fingerprint, not by a subtask id that extends it.
- **Pipeline.** The plan kind list comes from `docs/schemas/pipeline-plan.schema.json` instead of a hard-coded copy; the
  `factory-pipeline.py` docstring documents the `agents` verb and the print preview.
- **Workflow.** `factory-workflow.py dispatch` routes its agent through the pipeline routing helper (default routing,
  availability fallback) instead of reading `pipeline.default_implementer`.
- **run-all.** The shared git config check reports WARN with the `diff -u` when the only change during the run is whole added `[branch "..."]` or `[worktree]` sections (another session adding a branch or worktree). Any other change still fails: a changed or removed key, a key added inside an existing section, a duplicate of an existing section, or an added unrelated section.
- **Parallel work policy.** `parallel-work.md` section 5 names `scripts/orca-wait.sh` as the run lead's single
  waiter; section 8 adds the run report and the lesson that plan edits are atomic (write a copy, validate it, then
  replace the plan).

### Fixed

- `tests/run-all.sh` on Windows with the Python install manager's `python3` alias: the alias runs
  `python3 -B - <file>` as `<file>` through its shebang, so `--only-suites` and `--list-suites` failed ("cannot list
  the suites") and Git Bash forks crashed. When the real Python directory has no `python3.exe`, run-all calls its
  `python.exe` directly (exported `python3` function), also for `--list-suites`.
- **Checks.** `tests/facts.test.sh` grades each registry fact against the committed tree (a temporary `HEAD`
  export per repo) instead of the working tree, and prints a note when uncommitted changes would give a different
  result (untracked files included), so an uncommitted Unity `ProjectSettings` edit no longer fails
  `enter-playmode-options`. Probes run with a disposable index, so a git probe never rewrites a product repo's
  `.git/index`, and each repo is exported once per run.
- **Checks.** A timed-out check's process tree is killed even when the POSIX `ps` listing fails or is missing
  (`scripts/lib/procrun.py`); `tests/run-checks.test.sh` covers it and reaps zombies in the timeout-tree case.
- **UI.** `scripts/ui/ui_catalog.py` checks the `git cat-file --batch` and `ls-tree` return codes and guards
  truncated output: a failing read is NOT_AVAILABLE with its reason instead of a crash or a silently empty catalog.
- **Tests.** `tests/orca-commands.test.sh` checks flag values against the usage choice list and covers
  `orca orchestration worker-start --worktree new-child` and `orca worktree create --parent-worktree`.
- **Tests.** Resolve Git Bash explicitly for pipeline enum-copy registry checks so Windows CI does not launch WSL.
- Resolve pipeline model and effort profiles after agent routing and availability fallback, including task and subtask validation previews.
- `pipeline_route.available` keyed its cache on the marks file mtime, so a mark set and cleared within the
  timer resolution (Windows CI) returned the stale availability. The key is now the file content.
- **run-all.** `tests/run-all.sh -j N` no longer hangs when a suite worker dies without writing its result: the scheduler records each worker's PID and grades the suite FAIL with its buffered output and the line `suite worker died without a result (pid N)`. Later suites still run and the counts stay correct (`tests/run-all-parallel.test.sh` kills a stand-in suite).
- **Tests.** `tests/git-guard.test.sh` retries a case once when it expects an advisory and the guard printed nothing, and prints a `RETRY` line with the first try's return code; empty output twice still fails, and an expected allow is never retried. The root cause of the empty output under load is not proven: the guard fails open (git probes time out after 5 s and return nothing, and internal errors are swallowed), so this is mitigated by a visible retry, not fixed at the root.
- **Tests.** `tests/ui-figma-env.test.sh` fresh-heartbeat fixtures no longer go stale on a loaded machine: they stamp the heartbeat one hour ahead (`figma_env.py` has no clock override and only treats ages over 60 s as stale); the stale case keeps its 2020 timestamp.
- **Tests.** `tests/routing.test.sh` strips the CR from skill names that Windows `jq -r` prints.

## [1.6.0] - 2026-11-09

Model policy for the delivery pipeline (leads pick model and effort per session inside a user-defined scope; Codex workers on gpt-6.1-terra), asset-gen core skills, and the work merged since 1.5.0.

### Added

- **Asset generation engine.** `scripts/assetgen/assetgen.py` (`list`, `show`, `resolve`, `render`, `lint`,
  `review-cmd`, `qa`, `manifest`; stdlib only, Pillow optional) turns a purpose, a game style and a ComfyUI workflow
  template into a reviewed, QA'd and recorded generation run. Core data under `templates/assetgen/`: purposes
  `concept-2d`, `sprite-2d`, `icon`, `ui-element`, `texture-tileable`, `ref-3d-turnaround`, `image-edit`; styles
  `stylized-painterly`, `pixel-art`, `low-poly`, `realistic-pbr`, `anime-cel`, `flat-ui`; API-format templates
  `image-generate` and `image-edit` (`rpg-factory.comfy-template/1`: `{{param}}` placeholders, typed params,
  `output_node`). A game layer `<authoring>/assetgen/{purposes,styles,templates}/` overrides or `extends` core ids.
  `render` is strict, `lint` checks data and workflows offline against a node snapshot and rejects URLs, host
  addresses and credentials (malformed nested data and out-of-range link indices are FAIL rows, never a traceback), `review-cmd` only prints a read-only `codex exec` command, and `qa` checks PNG validity,
  size (exact, min, aspect or any), alpha, transparent corners, tileable seams and blank images. The stdlib PNG
  decoder applies gray, RGB and palette `tRNS` transparency like Pillow. Every parser refuses abbreviated options.
- **Domain `assetgen`.** Module `authoring.assetgen` (`assetgen/`), artifact kind `gen-run`
  (`docs/schemas/kinds/gen-run.schema.json`), quality plugin `scripts/checks/domains/assetgen.py` (the reviewer
  model differs from the prompt author; the review files, not the `run.md` summary, are the evidence and each verdict
  is bound to the prompt and output SHA-256s and a requirements hash (purpose, style and template content hashes,
  resolved params, and for the image review the whole `workflow.json` graph and the reference images kept in `references/`) that `review-cmd` handed the reviewer, so a missing,
  contradicting or stale review fails, also after a purpose is re-resolved with a stricter rubric; `qa.json` must be PASS with a PASS row for every check the purpose requires, `NOT_AVAILABLE` never
  grades PASS, and a QA report graded with an older purpose qa block or requested size is stale; output hashes, provenance, refs), human gate `assetgen-approval`,
  handoffs `assetgen-to-art2d`, `-art3d`, `-ui` and `-vfx`, and the `comfy-mcp` dev tool (MCP server plus a
  ComfyUI service probe, headless or Desktop). A same-model review is allowed only as the explicit fallback
  `"by": "SAME_MODEL:<model>"`, which grades WARN, never PASS.
- **Skills.** Lead `asset-gen`: the generation workflow (route, pick, resolve, prompt, Codex prompt review with at
  most 2 fix rounds, render, comfy-mcp `server_info` -> `validate_workflow` -> `run_workflow` -> `fetch_outputs`, QA
  plus visual and Codex image review with at most 2 regenerations, `manifest`, human approval, handoff, promotion
  into the game layer on request). Tech skill `comfyui` (paths `assetgen/`; used by `asset-gen`, `art-2d`,
  `art-3d`, `ui-ux`, `vfx`): template format, layer precedence, comfy-mcp setup and tool sequence, the 9router
  image node's pitfalls (credentials read by the node, returned size, unsupported model ids, no local models),
  Desktop and headless ports, and adding a purpose, style or template.
- **Commands.** `/rpg-factory:assetgen` (`factory-cmd.py assetgen`) runs the read-only engine verbs `list`, `show`,
  `resolve`, `lint` and `review-cmd`. It defaults `--authoring` to the workspace authoring repo when that repo has
  `assetgen/`, and it refuses `render`, `qa`, `manifest` and `--out` with any abbreviation of it (`--ou=FILE`).
- **Tests.** `tests/assetgen.test.sh` (in run-all, selected by `--affected` for engine, template and quality-plugin
  changes), routing scenarios (`assetgen/` -> lead `asset-gen` with tech `comfyui`; `art2d/` without it), the
  `asset-gen` dogfood scenario and the `asset-gen-icon` eval.
- **ComfyUI-visible runs.** `render` also writes `<run>/workflow.ui.json`, the same graph in ComfyUI frontend
  (LiteGraph) format with node layout, titles, links, `widgets_values` and the run id, which converts back to the API
  graph. The core templates feed the prompt through a `PrimitiveStringMultiline` node titled
  `Prompt (Claude, Codex review <state>)`. New verbs: `assetgen.py embed --run DIR` (mandatory after
  `fetch_outputs`, before `qa`) writes the UI workflow as a `workflow` tEXt chunk into each output PNG, idempotent and
  keeping the `prompt` chunk, so dragging the PNG into ComfyUI restores the graph; `assetgen.py publish --run DIR
  --comfy-url URL` (optional, not exposed through `factory-cmd.py`) uploads `workflow.ui.json` through ComfyUI's
  userdata API to Workflows > assetgen, and reports `NOT_AVAILABLE` without writing anything when ComfyUI is not
  reachable.
- **Claude's visual review is recorded.** The agent writes `<run>/review-image-claude.json` (review schema and the
  image review binding, `"by": "claude"`), `manifest` records it as `spec.claude_image_review` and summarises it in
  `run.md`, and the quality check `gen-run-claude-review` WARNs when it is missing, unbound or stale and FAILs when it
  contradicts `run.md` or is a FAIL verdict on a proposed run; it never replaces the Codex image review.
- **Image review inputs.** `review-cmd --phase image` states the true pixel size of every output, and for purposes
  with a tileable check it passes a 2x2 tiled preview (`<run>/review/tile-2x2.png`) to the reviewer.
- **Skills.** `asset-gen` and `comfyui` document `embed` and `publish`, that comfy-mcp `run_workflow` posts to
  `/prompt` and never opens a canvas tab, Claude's own image review file, and that the generate step reports an
  outdated `comfyui_9router` node pack from `server_info` without updating it.
- **Style lock: project style config.** `<authoring>/assetgen/project.json` (`rpg-factory.assetgen-project/1`:
  default `style` `{id, version}`, `allowed_styles`, `families` mapping an asset family to a game sub-style,
  `art_direction` refs) is the single source of the game's style. `resolve --family F` (else the purpose's
  `default_family`) picks the style, refuses a style outside the project or a deprecated one unless
  `--style-override REASON` (recorded in `spec.style_lock.override` and `run.md`), and keeps today's behaviour with a
  lint `WARN` when the game has no `project.json`. Schemas `docs/schemas/assetgen-{project,anchor,rejection}.schema.json`.
- **Style lock: versioned, structured styles.** Styles carry `version` and `status` (`draft`, `active`,
  `deprecated`) and optional structured fields (`palette` colours, `lighting`, `outline` with `edge_darkness`,
  `shape_language`, `forbidden[]`, `canvas` per family, `tone`); a prose string still works. Purposes gain
  `default_family`, `dimensions`, `max_references` and `qa.outlines`. Every spec, review binding, anchor, rejection
  and gen-run records the style reference `{style_id, version, sha256}`.
- **Style lock: anchors and rejections.** `assetgen.py promote-anchor` writes a `proposed` anchor from a manifested
  run output under `assetgen/styles/<style-id>/anchors/`; only a person activates it, and it is valid only while its
  source gen-run is approved (the quality check `gen-run-style` also checks the signed approval, the image hash and
  that the approver is not an agent or model). `assetgen.py reject` records a rejected asset or direction with a
  fixed reason under `rejections/`; relevant rejections feed the prompt's avoid list and the review rubric, and the requirements hash binds them
  and the family, so a changed rejection set makes earlier reviews stale. Both reviews also show the style's
  `forbidden` list, `outline` and `shape_language`.
- **Style lock: deterministic reference selection.** `resolve` selects valid active anchors of the run's style
  version (family match, dimension overlap, strength, id; capped by `max_references`) with `reason[]` per pick, and
  `render --run` copies them to `<run>/references/anchor-<id>.png` and wires them through `LoadImage` and core
  `ImageBatch` nodes into `NineRouterImage.reference_images` (an image-edit reference stays first).
- **Style lock: consistency QA.** `qa` adds the soft rows `style-palette`, `style-tone`, `style-edges` and
  `style-canvas` (`scripts/assetgen/consistency.py`; `WARN` by default, `FAIL` only when the style says so,
  `NOT_AVAILABLE` without the style field), and the image review attaches the selected anchors, adds an anchor
  rubric item and one `Not repeated:` item per relevant rejection, and binds the style ref and anchor hashes.
- **Style lock: drift.** `assetgen.py drift --authoring DIR` (read-only, `rpg-factory.assetgen-drift/1`) lists
  gen-runs, anchors and rejections recorded on an older style version, a changed style hash or a missing style.
  `/rpg-factory:assetgen drift` forwards it; `factory-cmd.py assetgen` refuses `promote-anchor` and `reject`,
  because they write into the authoring repo.
- **Style lock: quality checks.** The quality plugin adds `gen-run-style` (style reference, recorded anchors exist,
  are active, approved by a person, with matching image bytes and an approved source gen-run; an active anchor
  promoted from an unapproved run fails; image reviews bind the style reference and anchors). The new fast check
  `assetgen-lint` (`assetgen.py lint --authoring .`) lints the game layer, `project.json`, anchors and rejections.
- **Style lock docs and skills.** `docs/architecture/domains/assetgen.md` section "Style lock"; `asset-gen` gains
  the family, override, anchor upload, style-row and rejection steps and a reference
  `references/style-lock.md` (bootstrap a new game style: exploration `concept-2d` runs, a person picks,
  `promote-anchor`, a person approves, then `project.json` and the game style at version 1; style change and drift);
  `comfyui` documents the anchor wiring and uploading every `references/*` file.
- **Edge fringe QA and `defringe`.** `qa` adds the row `png-edge-fringe` for purposes with alpha (the colour of
  low-alpha edge pixels against the adjacent opaque pixels and the output composited on black and white), and
  `assetgen.py defringe --run DIR [--alpha-floor N]` bleeds opaque neighbour colour into low-alpha pixels (stdlib,
  premultiply-safe), runs after `fetch_outputs` and before `embed` and QA, keeps the originals under `outputs-raw/`,
  records the params and the hashes before and after in `defringe.json` (a `- Defringe:` line in `run.md`), starts
  from the originals when run again, and refuses an approved run and outputs `qa.json` or an image review already
  binds (unless `--force`, which names the records to re-run).
- **Composite previews for alpha review.** `review-cmd --phase image` writes and attaches
  `review/composite-dark.png` and `review/composite-light.png` for every output with alpha, and the rubric asks to
  judge the edges on both; Claude's own image review uses the same composites. `--no-write` uses them only when
  they are current, like the tile preview.
- **Approval verb.** `assetgen.py approve-record --run DIR --by NAME [--note TEXT]` writes the approval record and the
  `run.md` status `approved` for a person; it refuses a missing `--by`, an agent or model name and a name the run
  records as an agent or reviewer. The person commits `run.md` and the record in one SSH-signed commit whose signer
  principal is that name. The `asset-gen` skill runs it only on the person's explicit word and quotes it; the
  `gen-run` lifecycle allows `proposed` -> `approved`, and `factory-cmd` does not forward the verb.
- **Cross-family anchors.** `resolve` warns when a selected anchor's family differs from the run's family, and
  `anchor_family_fallback: false` in a purpose or `project.json` forbids such anchors (`resolve` records the
  warnings as `spec.warnings`).
- **Changelog fragments.** Each change adds `changelog.d/<topic>.md` (Keep a Changelog `###` sections) instead of
  editing `CHANGELOG.md`, which conflicted in about 19 of the merges in this repository's history.
  `scripts/changelog.py` validates (`check`), previews (`preview`) and, at release, writes the `## [X.Y.Z]` section and
  removes the fragments (`release X.Y.Z [--summary TEXT]`). run-all fails when `[Unreleased]` gets a direct entry, and
  `scripts/release-check.py` requires `changelog.d/` to hold no fragment (`tests/changelog.test.sh`,
  `tests/release-check.test.sh`).
- **Doctor and SessionStart.** When `python3` on PATH is the Windows Store alias (`\WindowsApps\`), doctor and the
  SessionStart advisory say each hook call starts about 70 ms slower and suggest putting the real interpreter first
  on PATH. Detection only: nothing is changed (`tests/install-status.test.sh`, `tests/hook-perf.test.sh`).
- **Pipeline.** Orca child worktrees at both levels. A subplan subtask takes `placement` (`shared`, the default, or `child`) and a `reason` (required for `child`); `subplan validate` rejects an unknown placement, `child` without a reason and `child` in a no-worktree repo (Unity project). `dispatch --subplan <file> --subtask <id>` (implement, review, qa) defaults `--paths`, the agent (implementer for implement, reviewer for review) and the placement from the subtask; `--placement shared|child` overrides it. A child prints `orca orchestration worker-start ... --worktree new-child --name <task branch>--<subtask or phase> --base-branch <task branch or --sha>`: a child implement session commits on its child branch and the task lead merges it and removes the child at once. `--phase lead` creates a new task worktree as an Orca child of the integration checkout by default (`orca worktree create ... --parent-worktree path:<checkout that has plan.topic checked out>`; Orca lineage only, the git layout is unchanged); without such a checkout it falls back to `--no-parent` with a stderr note, `--placement shared` forces `--no-parent` and `--placement child` is accepted with the same result as the default (an existing task worktree and a no-worktree repo are unchanged), and `--task integration:<repo> --phase qa --placement child` runs the QA in a child at the SHA. Every child command and spec says never to create or remove a child while a full `tests/run-all.sh` runs (shared `.git/config`); a child in a no-worktree repo is a usage error.
- **Pipeline.** `status` lists each task's leftover child worktrees (`children`: path, branch, merged; status schema updated) with a merge-then-`orca worktree rm` note, lists the leftover children of each repo's integration checkout (integration QA or a helper session) once per repo in `integration_children` (repo, path, branch, merged and a merge-then-`orca worktree rm` note), and `cleanup` names each one as "child of <task>" or "child of integration:<repo>" (its `orca worktree rm` command once merged and clean; a child with uncommitted changes or a failing `git status` is kept and named, like a task worktree). A child is found by its name (`<parent branch>--...`) or, for any other name, by Orca's lineage (`parentWorktreeId` / `childWorktreeIds` from the read-only `orca worktree list --json`, read only when a worktree is not already explained); only children of this run's task worktrees and integration checkout count, and without a working `orca` the naming rule alone applies (never an error).
- **Pipeline.** `verdict --subtask <id>` records a subtask's review or QA in its own file; every verdict is also kept per candidate (`<task>__<phase>__<sha12>__<by>.json`). A subtask review or QA of this plan version that is not PASS on the newest applicable candidate blocks `gate` (NOT_READY) and `status` (no gate step; the task lead is started to fix it) until a `verdict --subtask <id>` PASS on that commit or a newer one that contains it. Only records on the commit being graded (the integration HEAD in `gate`, the task candidate in `status`) or an ancestor of it apply, and among those the one no other applicable record contains decides: a late PASS on an older candidate never resolves a newer FAIL, and a PASS on a fix left on an unmerged child branch never resolves a FAIL on the integrated commit.
- **Citations.** `scripts/checks/skill-citations.py --fix` rewrites the line spec of every MOVED citation in place
  (only the digits inside the backticks; encoding and line endings are kept), and `--strict` counts MOVED as a failure.
- **Docs.** `AGENTS.md` at the repo root for Codex: it points at `.claude/CLAUDE.md` as the authoritative guide and
  adds only the Codex-only notes (Git Bash, reinstall after edits, `factory-cmd.py` instead of slash commands, hook
  trust review). `scripts/README.md` indexes every script entrypoint with its purpose and covering test suite.
- **Lint.** `tests/skills-lint.sh` prints a `WARN` line (not a failure) when `factory-core` `SKILL.md` exceeds a
  140-line budget; the 160-line cap is unchanged.
- **Two-level eval.** `evals/pipeline-two-level/` asks for a multi-file plugin change and grades the tool transcript:
  the session acts as the run lead and must run a successful `factory-pipeline.py dispatch --phase lead` with
  `--runner print` (running `tier` or writing a plan alone fails; the match is anchored on the Bash `command`, so an
  `echo` of the dispatch command does not count), and never edits the requested task files itself
  (implementing in the run lead's own session fails, even with a correct final report).
- **Two-level dogfood scenario.** The opt-in `tests/dogfood.sh --two-level` runs a real headless session on a throwaway
  clone of the plugin with a multi-file plugin task and passes only when the session dispatches a task lead
  (`factory-pipeline.py dispatch --phase lead --runner print`) and edits none of the task files. A dispatch counts only
  when its output carries the printed task-lead spec and no error (a pipe such as `| head` hides a failed exit status).
  The grading is offline too: `tests/dogfood.sh --grade-two-level <transcript.jsonl> [<clone dir>]` grades a recorded
  transcript without a model call (the disk check only with a clone dir); `tests/pipeline.test.sh` runs it on
  synthetic transcripts.
- **Cleanup names the dispatch specs.** `factory-pipeline.py cleanup` lists the plan's spec files under
  `<state dir>/pipeline/<plan id>/specs/` (count and directory) as kept state; it never deletes them and they do not
  affect CLEAN.
- **Delivery pipeline.** `scripts/factory-pipeline.py` (and `/rpg-factory:pipeline`) runs the parallel-work policy
  end to end: `tier` (S/M/L from the routing snapshot), `validate` for a `plan.json` (disjoint owned paths,
  cycles, waves, cross-model reviewer, exclusive resources; schema `docs/schemas/pipeline-plan.schema.json`),
  `planner` and `dispatch` (exact `orca orchestration` worker starts or the Agent fallback for implement, review
  and QA), `verdict` (review and QA results keyed by the candidate SHA) and `gate` (READY_FOR_PR only when every
  task is integrated, reviewed PASS by the other model on unchanged paths, QA PASS on the integration HEAD, the
  trees are clean, every change sits in a task's owned paths, each verdict matches the current plan's task and
  the fast checks are PASS and current; `--no-run-checks` gives UNVERIFIED, never a delivery). With the user's `deliver: pr` the lead pushes and
  opens the PR the gate prints; merging stays with the user (`git-safety.md` rule 5). Settings live in registry
  `pipeline`; QA uses `templates/pipeline/qa-report.md` (`tests/pipeline.test.sh`).
- **No worktrees in Unity projects.** `repos.client.worktrees: false` (and any repo with
  `ProjectSettings/ProjectVersion.txt` at its root): every role works in the main checkout, the repo's tasks run
  one after another with review and QA each, and Unity test runs are one shared exclusive resource
  (`pipeline.exclusive_resources`).
- **Cleanup after every task.** `parallel-work.md` section 8 is mandatory: when a task is done the lead removes
  the run's worktrees (`git worktree remove`, never `--force`), deletes task branches already in the integration
  branch (`git branch -d`), and ends every Claude and Codex worker session (`orca orchestration worker-release`,
  background agents stopped). `factory-pipeline.py cleanup` lists what is left and prints the commands; it must
  report CLEAN before the final report.
- **Commands.** `/rpg-factory:domain [<id>] [--json]` (`factory-cmd.py domain`): every registry domain with its lead,
  repos and artifact counts, or one domain with artifact kinds, quality and human gates, handoffs, artifacts by
  status, stale upstreams, FAIL and HUMAN_REQUIRED artifacts and next steps (JSON schema `rpg-factory.domain/1`).
  Read-only and data-driven: a new registry domain needs no code change; an unknown id exits 2 listing the domains.
- **Commands.** `factory-cmd.py help [--json]` lists every verb with its arguments, read-only flag, an example, the
  Claude form (`/rpg-factory:<verb>`) and the Codex form (`python3 -B <plugin root>/scripts/factory-cmd.py <verb>`)
  (JSON schema `rpg-factory.commands/1`); agents and Codex discover the commands there.
- **Commands.** `--json` for `status`, `route` (file and `--domain`/`--kind` forms), `check` (passed to
  `run-checks.py --json`) and `doctor` (`rpg-factory.doctor/1`: install, registry, workspace, repos, tools, hooks,
  dev_tools).
- Show optional authoring domains in Factory status, including artifact lifecycle counts, stale upstreams, quality failures, human gates, and follow-ups owned by domain leads.
- **Operating lessons in the repo.** `.claude/CLAUDE.md` gains an "Operating lessons" section (no worktree or
  branch creation while run-all runs, `git switch --no-track -c`, Git Bash never WSL, citation `--fix` before a
  release gate, at most two concurrent full run-all runs, `git update-index --chmod=+x` on Windows, quoting shell
  examples, the learning loop), pointed to from `AGENTS.md`. New `docs/dogfood.md` (linked from the
  `tests/dogfood.sh` and `tests/dogfood-codex.sh` headers) says how to classify and report nondeterministic dogfood
  failures and lists the known traps. `parallel-work.md` adds the full test run as a shared resource, the
  Codex-else-Claude rule, Orca message traps (escalation from non-workers, heartbeats in `check --wait`, multi-line
  prompts under `cmd.exe`, confirming a Codex worker picked up its prompt), session count under memory pressure and
  which plan edits keep verdicts.
- **Model policy for the delivery pipeline.** Registry `pipeline.models` holds a model scope per agent (Claude, Codex),
  profiles per role (planner, lead, implement by grade, review, QA) and a grade rubric; `scripts/check-registry.sh` and
  `docs/registry.schema.json` reject a profile outside the scope. Plan tasks and subplan subtasks take an optional
  `grade` (`light|standard|heavy`) and `grade_reason`; without one the grade comes from the tier (S light, M standard,
  L, contract and generated paths heavy) and a subtask inherits its task's grade. `validate` and `subplan validate`
  print the resolved model and effort. `planner` and `dispatch` accept `--grade`, `--model` and `--effort` (a value
  outside the scope exits 2) and pass `--model/--effort` to `orca orchestration worker-start`, `orca worktree create`
  and `orca agent launch`; the Agent-tool runner passes a model alias and notes that effort cannot be set; `verdict`
  stores the optional model and effort. A personal override file (`$RPG_FACTORY_MODEL_POLICY` or
  `<persistent state dir>/model-policy.json`) may narrow the scope and replace profiles. The policy is described once, in
  `parallel-work.md` section 10, "Model choice" (`scripts/lib/model_policy.py`, `tests/pipeline.test.sh`). Codex workers
  use `gpt-6.1-sol` at effort `high` for planner, lead, review and `heavy`, and `gpt-6.1-terra` at `high` for `light`,
  `standard` and `qa`.
- **Pipeline status.** `factory-pipeline.py status <plan.json> [--json]` (schema `rpg-factory.pipeline-status/1`,
  `docs/schemas/pipeline-status.schema.json`) shows how far each task got - pending, implementing, candidate, reviewed
  (PASS or FAIL with its SHA), integrated or qa - derived from git and the recorded verdicts, with the next command per
  task, the ready wave and the tasks to dispatch now, and the gate once every task has QA and every repo has its
  integration QA PASS at the integration HEAD (also after the per-task QA of a Unity project; until then the next
  command is that integration QA), so status names the gate only when the gate can pass. A new lead session resumes a
  run from it without the old session's context. Read-only. `/rpg-factory:pipeline status` runs it.
- **Registry fragments.** `registry.json` is now built from `registry/` by `scripts/build-registry.py`: `core.json`
  (shared sections), `engineering/<repo>.json`, `engineering/skills.json`, `engineering/contracts.json` and
  `domains/<domain>.json` (a domain's modules, contracts, skills, kinds and lifecycles). Parallel domain branches
  edit different files; replaying this repository's merges found `registry.json` conflicts in every parallel domain
  merge of 1.3.0. Readers still read the one committed `registry.json`. `--check` (run-all) fails when it is not the
  build or an entry sits in the wrong fragment; `scripts/new-skill.py` writes the fragments. The one-time migration
  reorders `registry.json` (entries grouped by fragment) without changing its content (`tests/registry-fragments.test.sh`).
- **CODEOWNERS by domain.** `.github/CODEOWNERS` maps each domain's fragment, skills, templates, checks, adapters,
  docs and tests to an owner; the registry-fragments suite keeps its paths and domains current.
- **Pipeline.** `factory-pipeline.py cleanup` and `status` list the settled Orca workers of a task lead's Run that are not released, with their `orca orchestration worker-release --dispatch <id>` commands. The Run comes from the new optional plan task field `orca_run` (not part of the verdict fingerprint) or from `--orca-run <id>` (repeatable, `run:<id>` accepted). The check is read-only (`orca orchestration worker-list --run <id> --json`, every page): a released worker and a running worker are no finding; an unreleased settled worker makes cleanup LEFTOVER and puts its release command first in the status `next` list. Without orca, or when the call fails, the Run prints a NOT_AVAILABLE line and nothing fails. `status --json` keeps stdout to the status schema and prints the same `Workers:` lines (NOT_AVAILABLE, UNRELEASED) on stderr.
- **`tests/run-all.sh --affected [--base REF]`.** Runs only the suites a change touches (`tests/affected.py`: files
  changed since the merge-base with `origin/main`/`main` plus untracked files; a suite runs when it is the changed
  file, names it, lists it as an indirect input, or a global input such as the registry or `scripts/lib/` changed).
  Cheap inline checks always run; `--release` ignores it. Every suite line now shows its duration
  (`tests/affected.test.sh`).
- **Parallel run-all.** `tests/run-all.sh -j N` (`--jobs N`) runs up to N independent suites at once. Each suite's
  output is buffered and every line, inline checks included, prints in the `-j 1` order with its time; the count and
  the exit code are those of a serial run. The read-only live-workspace checks (`runl`, `block`) form a lane that runs
  one suite at a time next to the fixture suites; `run1` suites (the shared git config guard suite, the
  installed-plugin safety suite, `claude plugin validate`) wait for every queued suite and run alone. The longest
  suites start first. The default stays `-j 1`; the run ends with its wall time, and CI uses `-j 4`
  (`tests/run-all-parallel.test.sh`).
- **testlab dev tool.** Registry `dev_tools` lists `testlab` for `measure`, probed by the new `plugin-file:<path>`
  kind (a file of this plugin exists, here `testlab/testlab.py`) in `scripts/lib/devtools.py`, `check-registry.sh` and
  the registry schema (`tests/devtools.test.sh`).
- **Line-budget test.** `tests/line-budget.test.sh` fails when `scripts/lib/gitguard.py`, `scripts/lib/context.py` or
  `scripts/run-checks.py` reaches 500 lines, so the split-big-scripts budget cannot regress silently.
- **Parallel work.** `parallel-work.md` section 8 gains "Session lifecycle": one worktree per task for its whole life, and one fresh worker session per dispatch, never reused. The implementer, reviewer, QA worker and any fix run as separate fresh sessions in that task worktree or in an Orca child of it (`child-worktrees.md`; reviewer and QA read-only, after checking that `git rev-parse HEAD` is the candidate SHA); review and QA never get a new task worktree, and integration QA runs in the integration branch's checkout, never in a task worktree. Each session is released in the turn it reports, in every repo, and the task worktree stays (in a no-worktree repo only the task work is serialized: the next task starts after the previous task's QA verdict); a task is integrated when its review PASS is recorded, in wave order, and its worktree is removed only after that PASS and integration. The lead keeps only `plan.json` and integration state and hands off after each wave through `factory-pipeline.py status plan.json`. Sections 1, 4, 6, 8 (cleanup) and 10 (review step) follow the same rule (dispatch placement: `task-lead-in-worktree.md`).
- **Docs.** `.claude/CLAUDE.md` "Developing this plugin": every plugin task runs through `factory-pipeline.py` with a `plan.json` naming the plugin checkout, small disjoint tasks and cross-model review. The skill-author skill plans scaffold, content and routing/dogfood as separate tasks; `AGENTS.md` points Codex at the same flow.
- **Pipeline task lead.** `factory-pipeline.py dispatch <plan.json> --task <id> --phase lead [--report-to <run id>]`
  starts ONE task-lead session per plan task, with the task spec plus the task-lead rules: plan and split the task
  into subtasks with disjoint paths, one fresh Claude or Codex session per subtask in the same worktree, sub-sessions
  that do not commit, the task lead commits per subtask, cross-model review and QA sessions in that worktree, a fresh
  fix session after a FAIL, every session released as it reports, a `status` report to the run lead (branch, HEAD,
  verdicts, checks), never push, merge or remove the worktree. Orca forbids nested workers, so `--runner orca` prints
  a handoff instead of a worker start: `orca worktree create --branch <topic>-<task> --parent-worktree path:<integration
  checkout> --agent ... --prompt ...` for a new task worktree (`--no-parent` only without such a checkout or with
  `--placement shared`, `child-worktrees.md`), `orca agent launch --worktree path:<dir> --prompt ...` to resume in it; the task lead
  creates its own Orca Run and reports with `orca orchestration send --to run:<id> --type status`. In a no-worktree
  repo (Unity project) the task lead runs in the main checkout and dispatch never prints a worktree create or a new
  top-level worker. `status` names `--phase lead` as the next command of a pending task.
- **Pipeline subplan.** `factory-pipeline.py subplan validate <subplan.json> [--plan PATH] [--json]`
  (`docs/schemas/pipeline-subplan.schema.json`) checks a task lead's split of one plan task: subtask paths inside the
  task's owned paths and outside its exclusions, overlapping subtasks ordered by deps, known deps and no cycle, an
  implementer that is a pipeline agent and a reviewer of the other model (registry `pipeline.review_pairing`), and
  well-formed subtasks; it prints the waves (one subtask per wave in a no-worktree repo).

### Changed

- **`--run` takes a run id.** Every `--run` accepts the run id as well as the run directory; an id resolves under
  `<authoring>/assetgen/runs/` (with `--authoring`, else the current repo).
- **Short `resolve` output.** `resolve` prints a short summary (style lock, references, rejections, key params,
  warnings); the source file of every field and param only with `--verbose` or `--json`.
- **`asset-gen` skill: a service FAIL stops regenerating.** After a FAIL the service causes, not the prompt (for
  example a returned size that ignores the request), the agent stops regenerating, runs `manifest` on the last attempt
  with its QA FAIL visible and reports; the earlier attempts stay without `run.md`.
- **`comfyui` skill.** It names the service ignoring `size` as a known issue, and says that `server_info`'s outdated
  flag for a node pack compares the pack hash with ComfyUI's own commit, so it is unreliable for a pack inside the
  ComfyUI checkout: the agent reports it as unverified and never prompts or performs an update on that signal alone.
- **2D Art.** Generated images may become production sources, but only through a human-approved `gen-run` handed
  off by `assetgen-to-art2d`. Any other generated image stays a concept draft. Art 3D, UI/UX and VFX accept
  approved gen-runs through their handoff contracts and name `rpg-factory:comfyui` for inspecting a generation.
- **Registry.** The `codex` dev tool is also used by `asset-gen`, for the independent prompt and image review.
- **Docs.** The skill counts are now 14 specialised skills and 11 tech skills (`.claude/CLAUDE.md`, plugin and
  marketplace manifests, README, factory-core Skills, skill-contract diagram).
- **Tests.** `tests/new-skill.test.sh` reads the lead count from the registry instead of a fixed number.
- **Purpose over style.** A purpose's `constraints` (lighting, background, framing; precedence in
  `scripts/assetgen/data/precedence.json`, the palette stays a style hint) win over the style's hint of the same name.
  `resolve` writes `spec.hints` and marks each overridden style hint, and the review prompts use those hints, so the
  prompt writer never sees both. `ref-3d-turnaround` and `texture-tileable` carry lighting constraints; lint fails a
  constraint on a style-only hint.
- **`ref-3d-turnaround`.** QA checks the aspect of the requested size with a 25% tolerance and a minimum area (90% of
  the requested pixel count, new `qa.size.min_area`) instead of a minimum width and height, and the prompt guidance
  asks for a compact landscape sheet whose views fill most of its height.
- **Failed attempts.** A failed attempt's run directory stays on disk without `run.md`, the next attempt takes the
  next number, and `manifest` lists the earlier attempts of the series without `run.md` in
  `spec.trace.failed_attempts` (the envelope `trace` stays the engineering trace; documented in `asset-gen`).
- **`manifest` keeps an approval.** An `approved` run stays `approved`, and its approval stays bound, when `manifest`
  runs again, nothing the approval binds changed and `run.md` stays byte for byte the same; otherwise it goes back to
  `proposed` and names the changed fields.
- **Style bootstrap.** `asset-gen` `references/style-lock.md`: a new game style id has no anchors until runs under it
  are approved and promoted, so promote again under the game style id or explore under it; step 5 checks the
  structured `palette`, `tone` and `canvas` fields, and `lint` WARNs on an active game style none of whose
  structured fields a style check can grade with: absent, empty (`canvas: {}`, `tone: {}`, `palette.colors: []`,
  `outline.edge_darkness: {}`, a canvas entry with neither `aspect` nor `min_side`) or malformed. The WARN names
  each field's state; the rule is `consistency.field_states`, the same parsing the `style-*` QA rows use, and such
  an empty settings object is now `NOT_AVAILABLE` in QA instead of being graded on defaults.
- **`drift` reports style-id mismatches.** Gen-runs and anchors recorded under another style id than `project.json`
  are listed (`style-id-mismatch`, the text naming the project style), not only older versions of the same style.
- **Hooks.** Cheaper hook calls. The file guard no longer loads the whole git guard (it compiled it on every Read only
  to find the workspace): the shared path helpers (`find_workspace`, `main_checkout`, `linked_worktree`,
  `native_path`, `native_abs`) live once in `scripts/lib/workspace.py`, used by the git guard, the file guard and
  the routing engine. The git guard moved to `scripts/lib/gitguard.py`; `scripts/git-guard.py` is a small hook
  entry that re-exports every guard name. Hook entry points (git guard, file guard, Skill hook, Codex hook,
  SessionStart) cache compiled bytecode under `<state dir>/pycache` (`scripts/lib/hookspeed.py`; the plugin tree stays
  free of `__pycache__`; `RPG_FACTORY_PYCACHE=off` disables it). Write tools cache a repository's submodule paths
  (`git ls-files -s`) in the state dir per work tree and `.git/index` stat, and recompute when the index changes.
  Measured on Windows (median of 10, real interpreter): git guard `git status` 63-95 ms to 55-66 ms, file guard
  Read 71-80 ms to 58-60 ms, Write 87-88 ms to 55-66 ms (`tests/hook-perf.test.sh`).
- **Pipeline.** Shorter dispatch specs: the task-lead rules are seven short lines (commands spelled once), the implement, review and QA specs keep objective, owned paths, checks and report format, and the task spec JSON puts each key on one line. For the plugin-flow child-worktrees task the lead spec went from 55 to 24 lines and the implement spec from 47 to 17.
- **Citations.** A citation whose anchor is no longer within the cited lines +/- 3 but occurs exactly once in the
  file, or exactly once within +/- 40 lines, is now MOVED (reported with the shifted spec, exit 0) instead of FAIL.
  `tests/run-all.sh` prints MOVED citations as warnings with the `--fix` hint; `tests/run-all.sh --release` runs the
  check with `--strict`. A missing file or anchor, several far candidates, an unanchored citation and a line past the
  end still fail.
- **Core.** `factory-core` `SKILL.md` shrinks from 160 to 124 lines: the mode table, the routing details of workflow
  step 4, the validation-state table and the git-safety advisory list now live only in their references
  (`skill-contract.md` "Routing", `validation.md`, `git-safety.md`, `workflows.md`). The 12 workflow steps keep their
  marks and commands.
- **factory-core drives the two-level flow.** `skills/factory-core/SKILL.md` names the main session the run lead
  (plans, dispatches, integrates, reports; never edits task files) and one task lead per task. Step 6 writes a
  `plan.json` for every tier (S is a one-task plan with its own task lead), runs `dispatch --phase lead` per ready
  task and `status` to resume; Unity (no-worktree) repos keep the task lead and every session in the main checkout,
  subtasks in sequence. Step 7 (task lead) runs `subplan validate` and one fresh sub-session per subtask, committing
  each with explicit paths. Step 11 (task lead) dispatches cross-model review (Codex reviews Claude's code and Claude
  reviews Codex's; without Codex a fresh Claude session marked SAME_MODEL) and QA; step 12 (run lead) gates, opens the
  PR, releases every session and runs `cleanup` until CLEAN. `AGENTS.md` and `.claude/CLAUDE.md` point to these steps.
- **Pipeline tier flows.** Registry `pipeline.tiers.S|M|L.flow` describe the two-level flow: the run lead writes the
  plan and dispatches one task lead per task (no-worktree repo: main checkout, in sequence), task leads run
  sub-sessions, cross-model review and QA, the run lead integrates and never implements.
- **Docs.** README, `docs/codex.md` and the factory-core "Commands" section list every verb with its Claude and
  Codex form.
- Share read-only artifact discovery, upstream revision checks, quality grouping, and domain summaries between workflow and status commands without changing workflow output.
- **Guard.** `scripts/lib/gitguard.py` loads the `scripts/lib/guard/` package by path under the unique name
  `rpgf_guard`, so no module named `guard` is imported and no other `guard` module on `sys.path` can shadow it or
  be shadowed by it. Behaviour and public names are unchanged; `tests/hook-perf.test.sh` asserts the package name and
  its cached bytecode.
- **Pipeline.** Orca first inside Orca: in an Orca session (`ORCA_WORKTREE_ID` or `ORCA_AGENT_HOOK_ENDPOINT` set) with the runtime reachable, `factory-pipeline.py planner` and `dispatch` default to `--runner orca` and refuse `--runner agent` (exit 2, naming `--runner orca`) unless `--orca-unavailable <reason>` is given; the reason is written into the session prompt so the report names it. Outside Orca `--runner agent` works as before. Reason: Agent-tool task leads with plain git worktrees are invisible in Orca, where the user works. `parallel-work.md` section 5 states the rule and `tests/parallel-policy.test.sh` checks it.
- **Pipeline.** The task-lead spec printed by `dispatch --phase lead` says to release every implement, review and QA session the moment it reports, its candidate is superseded or it stops, not at task end; to check with `status --orca-run <run id>`; and to name its Orca Run id in the report. `parallel-work.md` section 8 names the check.
- **Pipeline.** The task lead is always a Claude session, whatever the task's implementer: registry `pipeline.lead_agent` (`"claude"`, the default when the key is missing) picks the agent of `dispatch --phase lead`, and `--agent codex` on `--phase lead` prints a warning and keeps Claude. Implementation, review and QA sessions keep the cross-model pairing. `parallel-work.md` states the rule under the new `policy:task-lead-claude` marker, linted by `tests/parallel-policy.test.sh`, and factory-core `SKILL.md` step 6 says it.
- **Faster test cycle.** `tests/parallel-policy.test.sh` builds one minimal plugin copy with a single `tar` pipe
  instead of one `cp` per file and runs its mutation lints concurrently (`PARALLEL_POLICY_JOBS`, default 4; about 11 to
  4 minutes on Windows). `tests/new-skill.test.sh` copies only the tracked and untracked files the scaffolder and
  lints read, no longer the whole checkout including `.git`. Assertions and counts are unchanged.
- **run-all.** Suites read `/dev/null` instead of the caller's stdin, the Codex packaging suite runs through the
  scheduler (so `--affected` can skip it), the live workspace checks sit together after the fixture suites, and the
  git environment isolation suite moved next to `claude plugin validate` at the end.
- **`run-checks.py` grading moved to `scripts/lib/runchecks_grade.py`.** `parser_for()` and `grade()` (which parser a
  registry check uses and how its output grades) now live in the library module; `run-checks.py` imports them back,
  so its `--json` output is unchanged and the script is back under its 500-line budget.
- Split git guard logic, check process execution and snapshot rendering into focused modules while preserving existing behavior and public imports.
- Extend Python syntax and release-policy wording checks to the extracted modules, including advisory wording in snapshot rendering.
- **Pipeline placement.** `dispatch --phase implement|review|qa` joins the task's existing worktree (found by the task
  branch in `git worktree list`, `--worktree path:<it>`) and never creates one: a missing task worktree is an error
  (exit 1, run `--phase lead` first). `--phase implement --paths <subtask paths>` starts a sub-session limited to those
  paths that does not commit (a `child` placement commits on its child branch only, `child-worktrees.md`). Integration QA (`--task integration:<repo> --phase qa`) runs in the existing checkout of
  the integration branch, never in a task worktree; none is an error, no worktree is created.
- **Agent fallback.** `--runner agent` starts Claude sessions only: a session planned for Codex runs as a fresh Claude
  session whose prompt says SAME_MODEL, and its review counts as SAME_MODEL.
- **Parallel work.** `parallel-work.md` describes the two levels (sections 1, 3, 4, 5, 6, 7, 8 and 10): the run lead
  gives each task one worktree and one task-lead session and integrates; the task lead runs subtasks, cross-model
  review, QA and fixes as fresh sessions in that worktree. It records the Orca nesting limit and the Unity rule (task
  lead, subtasks, review and QA in the main checkout, one after another; Unity test runs exclusive). Every session is
  released as it reports, in every repo; a no-worktree repo serializes only its task work. `.claude/CLAUDE.md`,
  `AGENTS.md` and the skill-author skill point to it.

### Fixed

- **Style QA is bound to its style inputs.** `qa.json` now records `style_binding` (`runfiles.qa_style_binding`: the
  style ref with id, version and hash, a hash of the effective style data, the family, and each selected anchor copy
  under `references/` with its SHA-256, the tone references `style-tone` reads). The quality plugin recomputes it from
  `spec.json` and the run's anchor copies, and `gen-run-qa` fails a report graded with other style data, version,
  family or anchors (also one without `style_binding`) as stale: re-run `qa` and `manifest`. Before, a style
  re-resolved with a fail-severity rule kept an old PASS report acceptable.

- **Size QA vs the real image service.** The 9router image node can ignore `size` entirely (live style-lock e2e,
  2026-11-08: 1672x941 returned for 1536x1024 and 1024x1024 requests), so `concept-2d` could never pass and
  `promote-anchor` refused good outputs. No core purpose's size QA grades the exact size any more: it grades
  orientation or aspect with a tolerance, a minimum area and a minimum short side that real outputs meet, per purpose
  in data, with regression tests on the real returned sizes. Every core purpose has a short side and an area floor
  (`icon`, `sprite-2d`, `texture-tileable`, `ui-element` and `image-edit` 512 px and 512x512 pixels), so a 256x256
  output fails each.
- **Review prompt params.** The requested params in the review prompts and `run.md` `spec.params` come from the
  rendered workflow, so a `render --param` value is the one the reviewer and the record see, never the `spec.json`
  value it replaced. Each review is bound to exactly those params: a `render --param` that changes a param after a
  review makes it stale (render title, `review-cmd` and the quality check agree; the same params again keep it
  bound), and the quality check FAILs a `run.md` `spec.params` that differs from the rendered params instead of
  substituting `spec.json`.
- **Size double-counted in the image review.** The image review prompt states QA's verdict as context and tells the
  reviewer not to grade size or the other deterministic checks again; they belong to QA only.
- **`filename_prefix`.** `spec.json`, the review prompts and `run.md` record the same `assetgen/<run-id>` prefix that
  `render` writes into the workflow.
- **`review-cmd`.** The printed command uses absolute paths, so it works from any working directory.
- **`asset-gen` skill.** It documents `show --kind purpose <id>`: a bare `show image-edit` was ambiguous between the
  purpose and the template.
- **`lint`.** A bad game-layer value is blamed on the game file that holds it, not on the unchanged core file it
  extends.
- **Uncommitted approval message.** An approval record that is present but not committed and signed reads
  "approval present but not committed/signed" instead of "missing" in `gen-run-style`, graded `HUMAN_REQUIRED` like
  the trace grades it. `artifact-trace` uses the same phrase (still `HUMAN_REQUIRED`) when the record file is on disk
  but not committed, both with `run.md` uncommitted (it said "missing approval") and with `run.md` committed (it said
  "approval is not immutable"); no record file for the artifact still reads "missing approval".
- **`approve-record` immutability and line endings.** `approve-record` never overwrites an approval record: the same
  approval again is a no-op, another one (by, date or note) for the same `run.md` revision is refused before `run.md`
  is touched, and a changed `run.md` gets a new revision and a new record. A `run.md` with CRLF line endings parses
  and keeps them, and the record's `rev` is what `git hash-object` gives the file in its repository (line-ending
  filters such as `core.autocrlf` applied), so it is the blob the commit binds.
- **Square size tolerance.** `sprite-2d` and `icon` square checks failed on real service outputs (1322x1190); the
  square purposes `icon`, `sprite-2d` and `texture-tileable` now set `square_tolerance` 0.15, and a landscape or portrait purpose can set `qa.size.allow_swap` to accept the
  swapped orientation (1024x1536 returned for 1536x1024; a boolean, default false, checked by `lint`), with these
  real sizes as regression tests.
- **`embed` stale chunk.** `embed` replaces an existing `workflow` chunk that differs from the current
  `workflow.ui.json` (idempotent when equal), so a re-render no longer leaves the old graph in the PNG.
- **Agent and model names as approvers.** The shared approver guard (`approve-record --by`, an active anchor's
  `approved_by`, `gen-run-style`) only knew claude, codex and gpt names, so `approve-record --by gemini-2.5-pro`
  approved a run. It now refuses the common model and agent families as a whole-word name start, also after a vendor
  prefix such as `google/` (gemini, llama, mistral, qwen, deepseek, grok, o1/o3/o4, phi-, copilot and others), the
  registry's `pipeline.agents`, and any name ending in `-bot` or `-agent`; person names such as `Grokowski` are
  accepted.
- **`defringe` dropped colour metadata.** `defringe` rebuilt each output from its pixels and kept only the text
  chunks, so `gAMA`, `cHRM`, `iCCP`, `sRGB` and `pHYs` were lost and the opaque body could look different. It now
  carries `cHRM`, `gAMA`, `iCCP` or `sRGB` (never both; `iCCP` wins), `cICP`, `mDCv`, `cLLI` and `pHYs` from before
  the first `IDAT`, in file order, right after `IHDR`, and still drops chunks bound to the old pixel format (`sBIT`,
  `PLTE`, `tRNS`, `bKGD`, `hIST`, `sPLT`).
- **Review previews dropped colour metadata.** The image review's dark and light composites and the 2x2 tile previews
  were written untagged, so an output with `gAMA`, `cHRM`, `iCCP` or `sRGB` displayed different body colours and
  fringe contrast in its preview than in the output (with `gAMA` 100000, opaque 128 displays as 188 in the output
  and 128 in the preview). Every review preview now carries the output's colour chunks right after `IHDR`, with the
  `defringe` rules minus `pHYs` (a preview is never placed); the blend runs on the stored values, with the backgrounds
  in that same space. An untagged output keeps untagged previews, byte for byte, and `--no-write` compares the tagged
  bytes.
- **Grayscale outputs became RGBA with a GRAY ICC profile.** `defringe` and the review previews rewrote a gray or
  gray+alpha output (colour type 0 with `tRNS`, or 4) as RGB(A) while copying its `iCCP`, so a GRAY profile sat on
  a colour image. A grayscale output now stays grayscale: `defringe` writes it as 8-bit gray+alpha (colour type 4)
  with its profile, its composites are gray and its tile preview gray+alpha. No PNG it writes carries a profile of
  the other colour space than its colour type (a GRAY profile on RGB(A), an RGB one on gray): such an `iCCP` is
  dropped, and the output's `sRGB`, if any, is kept instead. Palette and RGB outputs, and untagged previews, are
  unchanged byte for byte.
- **`defringe` and the review previews handled other bit depths as 8-bit.** Both now read the IHDR bit depth and
  handle only 8-bit PNGs (palette included), which is what the image service produces. Any other depth (16-bit, or
  1/2/4-bit) is refused with the reason `bit depth N not supported`: `defringe` records the output as `skipped` and
  leaves it byte-identical with no `outputs-raw/` copy, and `review-cmd` builds no composite or tile for it, prints
  the reason on stderr and still hands the output itself to the reviewer.
- **The documented fringe repair was refused after QA.** `asset-gen` step 7 said to run `defringe` after a
  `png-edge-fringe` FAIL, but `qa.json` then binds the outputs, so `defringe` refused. Step 7 (and the `comfyui`
  skill and the domain doc) now document `assetgen.py defringe --run <run> --force [--alpha-floor N]`, then `embed`,
  `qa` and both image reviews again (`review-cmd --phase image` and `review-image-claude.json`). The refusal and the
  `next:` hint after a forced run name `embed`, `qa` and both image reviews.
- **Codex role.** `AGENTS.md` no longer lets Codex act as the run lead or a task lead: Codex runs only as a session a
  Claude task lead starts (implementer, cross-model reviewer, QA); the run lead is the main Claude Code session and the
  task lead is always Claude (registry `pipeline.lead_agent`). `AGENTS.md` points to the `.claude/CLAUDE.md` operating
  lessons for Git Bash instead of restating the WSL lesson. `tests/parallel-policy.test.sh` fails when `AGENTS.md`
  names Codex as run lead or task lead.
- **Child implement sessions.** `parallel-work.md` section 10 step 4 states the child exception: a shared-placement
  implement session never commits, a child session commits on its own child branch and the task lead merges and
  removes it. `tests/parallel-policy.test.sh` checks the step under a policy marker.
- **Parallel-work wording.** Section 4 says which placement default applies to which phase (`dispatch --phase lead`
  defaults to `child`, every other session to `shared`) and that a no-worktree (Unity) repo's task branch is the plan
  `topic`; section 8 removes a leftover child with `orca worktree rm --worktree path:<child>`.
- **Changelog.** The task-lead and session-lifecycle fragments name `--parent-worktree` as the task worktree default and
  the child-worktree exception.
- **factory-core allowed-tools.** The `python3 -B ${CLAUDE_PLUGIN_ROOT}/scripts/factory-pipeline.py` form the
  pipeline prints is granted, not only the form without `-B`.
- **Pipeline: Unity aliases.** `status` and `dispatch` serialize no-worktree tasks by checkout, as `validate` does: two
  plan repo keys that name one Unity checkout are never both ready, the second task waits for the first one's QA, and
  per-task QA counts every alias of the checkout (also in the gate). `status` offers a no-worktree checkout's
  integration QA only after every task of the checkout, under any alias, passed per-task QA, and runs the aliases'
  integration QAs one at a time, so no QA session runs beside a task lead in one Unity checkout. The gate counts
  every alias's owned paths on the shared integration branch, so their changes are not stray.
- **Pipeline: dependent tasks with shared paths.** `status` counts only a task's own commits: a task branch cut from the
  integration branch starts at its fork point (no own commits while it is still on the topic's first-parent chain),
  and a no-worktree task starts after its serial predecessor's last verdict (before that verdict it has not started).
  A dependent task that owns an earlier task's paths is no longer a review candidate before its first commit, in a
  worktree repo and in a no-worktree (Unity) repo.
- **Pipeline: child names.** Review and QA children are named `<parent>--[<subtask>--]<phase>-<sha7>`, so the review
  and the QA of one candidate, or a subtask whose implement child still exists, never collide in Orca. A child
  command also says on stderr to run it from the parent worktree (integration QA included).
- **Pipeline: one id rule.** Task and subtask ids follow the schemas' pattern `^[A-Za-z0-9][A-Za-z0-9_.-]*$` in
  `validate`, `subplan validate`, `dispatch` and `verdict`; `subplan validate` rejects unknown subplan and subtask keys,
  and `validate` rejects a task id `integration_<repo>` (it would share the integration QA's verdict file).
- **Pipeline: case on Windows.** The gate's and `status`'s git pathspecs for owned paths are case-insensitive on
  Windows, matching the owned-path check, so a plan path in another case no longer hides a stale review.
- **Pipeline: Agent fallback for a child.** `--runner agent` with child placement uses the Agent tool's
  `isolation: worktree` and never tells the session to run `git worktree add`.
- **Pipeline.** Plans and subplans with a UTF-8 BOM (PowerShell `Out-File`/`Set-Content`) load instead of failing with a JSON error.
- **Pipeline.** A task review recorded by a model other than the task's paired reviewer (a paired review of a Codex subtask without `--subtask`) no longer overwrites the pair's review of the same SHA; it is kept per candidate and named on stderr.
- **One-line Orca prompts.** cmd.exe cut multi-line `orca` arguments at the first newline, so a dispatched session
  received only the first line of its spec. Every `--runner orca` dispatch (planner, task lead, implement, review, QA)
  now stores the full spec under `<state dir>/pipeline/<plan id>/specs/` and passes a one-line prompt pointing to that
  absolute file; the planner's prompt also ends with `Request: <text>`, whitespace collapsed to single spaces.
- **Pending status for unstarted tasks.** `factory-pipeline.py status` keeps a task with no branch, worktree or review
  pending: commits on the integration branch from an earlier task with the same owned paths no longer make it a
  `candidate` at the integration HEAD.
- **Planner specs in a reserved directory.** Planner specs moved from `pipeline/planner/` (which a plan with id
  `planner` would share) to `pipeline/_planner/`; `validate` rejects a plan id whose state directory is `_planner`.
- **Spec path test on short Windows paths.** `tests/pipeline.test.sh` compares spec directories by real, case-folded
  path, so an 8.3 short `TEMP` (Windows CI runners) no longer fails the check.
- **Note for unreviewed integration commits.** `status` keeps an unstarted task pending but notes when its owned paths
  already have commits on the integration branch and no review record exists ("integrated earlier? check before
  dispatching again").
- **Workflow dispatch for Orca.** `factory-workflow.py dispatch --runner orca` printed
  `orca orchestration worker-start --task "<spec>"`, which Orca rejects (`--task` takes a task id and a start needs
  `--agent`); it now prints `--spec ... --agent ... --worktree ...` and never a new worktree for a Unity project.
- Isolate devtools fixtures from inherited Codex runtime markers so real user MCP and plugin names cannot change test expectations.
- **Timeout test no longer depends on machine load.** `tests/run-checks.test.sh` bounded the whole
  `run-checks.py --timeout 1` call at 8 s wall clock, which failed under two concurrent full run-all runs (8.97 s,
  10.83 s). A timed-out check's result now carries a `timeout` record measured by the runner
  (`limit_s`, `timed_out_after_s`, `killed_after_s`, `cleanup_grace_s`, `verified`; `scripts/lib/procrun.py`), and the
  test asserts that the tree was killed after the limit and within the runner's cleanup grace. A negative case keeps a
  never-killed hung child failing the bound.
- **`tests/ui-commands.test.sh` diagnostics.** The `components settings` case prints every asserted value on failure
  and no longer reads a previous case's output.
- **Remaining load-sensitive tests.** The Windows grandchild probe in `tests/run-checks.test.sh` no longer takes a
  reused PID for a survivor: a live process at that PID counts only when it started no later than the check's own
  post-spawn timestamp, and the probe prints the tasklist row and both times on failure (a live grandchild still
  fails). `tests/session-state.test.sh` checks the file-lock retries on a fake clock instead of real elapsed time,
  and `tests/run-all-parallel.test.sh` relies on overlap evidence instead of comparing `-j 3` and `-j 1` wall time.
- **Timeout tree check under load.** When bash needs more than the 1 s limit to reach `echo $!`, the check is killed
  before it writes `child.pid` (seen in 6 of 90 runs under a process-spawn storm). The test now accepts that case when
  the runner's own record verifies the whole tree is gone, and still fails without a verified record. Every
  `t-timeout-tree` failure now prints the result's state, reason, exit, duration, timeout record and output tail
  (or the raw output head when there is no result).
- **`run-checks.py` bash flavor probe.** On Windows, a `uname` probe that fails to start or exits non-zero no longer makes
  the flavor `unknown` at once (that BLOCKs every check of the run). The probe now runs up to 3 times, and a probe that
  ran keeps its answer. The "cannot be resolved" BLOCKED reason now names what is missing (workspace, workspace path,
  checkout path, HEAD), the selected bash, its flavor and each probe answer. A timeout reason no longer repeats
  `cleanup=`.
- **Docs.** The `scripts/README.md` library index lists the current `lib/` modules (guard package, snapshot rendering,
  workspace helpers, process runner, artifacts, Orca commands), and `docs/architecture/ui-skills.md` names
  `scripts/lib/snapshot_render.py` for the snapshot Next line.
- **Guard.** Dropped a duplicate import in `scripts/lib/guard/common.py` and the blank line at the end of six guard
  modules (`git diff --check` is clean).
- **Tests.** `tests/artifact-quality.test.sh` puts `scripts/lib` on `sys.path` before it loads `scripts/lib/tools.py`
  by path, so the suite no longer fails on `codexconfig` when run on its own.
- **Pipeline.** `factory-pipeline.py dispatch --phase lead|implement` branches a later-wave task (one with deps)
  from the plan's `topic` integration branch when it exists, so it carries the earlier waves; `repos.<key>.base`
  stays the comparison base of `status` and the gate.
- **Pipeline tier for unregistered repos.** `factory-pipeline.py tier --plan <plan.json> --repo <key> --paths <files>`
  tiers a `plan.repos` entry the registry does not know (the plugin repo itself) from the paths alone (modules:
  `skills/<name>`, `scripts/lib`, `scripts`, `tests`, `registry`, `docs`, `hooks`, `commands`, and one `other` module for
  anything else; no contracts or generated paths) instead of failing with
  `factory-context: unknown repo`. A registry repo key still goes through `factory-context.sh`.
- **`pipeline subplan` through the command entry point.** `factory-cmd.py pipeline` (and the `/rpg-factory:pipeline`
  slash command) rejected `subplan` with the usage error, so a task lead could not run `pipeline subplan validate`
  that way. `subplan` is now a pipeline verb and the usage text and `help` list it.
- **Pipeline test on Linux.** `tests/pipeline.test.sh` expected the Orca `--worktree path:...` argument quoted; `shlex.quote`
  leaves a POSIX path unquoted, so main CI failed on ubuntu after PR #75. The two dispatch cases accept both forms.
- **Tests.** `tests/install-status.test.sh` isolates the caller's Codex runtime markers (`CODEX_THREAD_ID`, `PLUGIN_ROOT`, `PLUGIN_DATA`): inside a Codex session they made the plugin look like a Codex install and one of 47 cases failed.
- **testlab.** `testlab/tests/test_framegc.py` now runs in run-all next to the other testlab unit tests.
- **domains test.** The base P4 regression proof drops dev tools probed by `plugin-file:`, a kind its frozen checker
  predates.
- **Skill author.** The validate step names a changelog fragment instead of a `CHANGELOG.md` `[Unreleased]` entry.
- **Pipeline paths.** Owned and subtask paths that are absolute or contain a `..` segment are rejected (plan
  `validate`, `subplan validate`, `dispatch --paths`) before any containment, exclusion or overlap comparison.
- **Only the task lead commits.** `status` names `--phase lead` after a review FAIL in every repo (the task lead
  resumes in its task worktree or the main checkout and starts a fresh fix session), and `dispatch --phase implement`
  never prints a committing worker: in a no-worktree repo it is a sub-session in the main checkout that does not
  commit, with or without `--paths`. `dispatch --paths` overlapping a task exclusion is refused (exit 2), with the
  exclusion test of `subplan validate`. `parallel-work.md` drops the S-tier shortcut: an S task is a one-task plan
  with its own task lead; the run lead never implements a task in its own session.
- **Parallel-policy test.** `tests/parallel-policy.test.sh` makes its plugin copy writable (tar kept read-only modes,
  so `echo >> file` mutations silently did nothing and their cases failed) and reports a FAIL when a mutation command
  itself fails; a regression case copies a read-only source file and mutates it.
- **Two-level policy guard.** `parallel-work.md` states its two-level rules as canonical sentences, each under a
  marker comment (`<!-- policy:run-lead-never-implements -->`, `policy:only-task-lead-commits`,
  `policy:no-worktree-repo`). `tests/parallel-policy.test.sh` no longer matches free prose: each marker must appear
  exactly once with its exact canonical sentence on the next non-empty line, and no line may carry a retired
  shortcut phrasing (fixed-string denylist). Mutations (marker deleted or duplicated, sentence changed, old shortcut
  re-added) fail; a rewording outside the markers passes.
- **Task-lead prompt.** `dispatch --phase lead --report-to` accepts `<id>` and `run:<id>` (no more `--to run:run:<id>`);
  in a no-worktree repo rule 9 no longer mentions removing a worktree; a registry `worktrees_reason` ending in a period
  no longer prints a double period.
- **Pipeline: no-worktree dependent tasks.** In a no-worktree (Unity) repo, a task starts only after its serial
  predecessor's current QA PASS on the shared integration branch: until then `status` keeps it pending (it waits for
  the predecessor) instead of offering a review of the predecessor's commits in the paths both tasks own. A pending
  task that both depends on and follows its predecessor names it once in its "waits for" note.
- **Pipeline: STALE QA in dispatch.** `dispatch --task integration:<key> --phase qa` of a no-worktree checkout, and
  `dispatch --phase lead|implement` of the next task in it, read each task's QA as `status` does: a QA PASS recorded
  for an older version of the task is STALE and still counts as open.
- **Pipeline: subtask verdict files.** A subtask's verdicts are named `<task>@<subtask>__<phase>...`, which no task id
  can produce: task `a__sub-b` and subtask `b` of task `a` no longer share `a__sub-b__review.json`. Task verdict file
  names are unchanged; older `<task>__sub-<subtask>__...` records still count for the task and subtask they name unless
  new-style records exist for that subtask and phase, in which case the new-style records take precedence.
- **Pipeline: command hint.** `/rpg-factory:pipeline`'s argument hint lists `subplan`; `status` no longer runs an
  unused git call after the integration QA rows.

## [1.5.0] - 2026-11-05

Feature release: Codex CLI plugin. The same checkout installs into Codex CLI with the same skills, scripts and
advisory guards.

### Added

- **Codex CLI plugin.** The same checkout installs into Codex CLI (`docs/codex.md`, README "Codex CLI"):
  - `.codex-plugin/plugin.json` (same name, version and `./skills/` as the Claude manifest) and a repo-local Codex
    marketplace `.agents/plugins/marketplace.json` (`codex plugin marketplace add <checkout>`,
    `codex plugin add rpg-factory@rpg-factory`).
  - Codex hooks (`hooks/codex-hooks.json`) through the adapter `scripts/codex_hook.py` (`session-start`, and
    `pre-tool-use` for `Bash` and `apply_patch`): the same advisory git and file guards, `rpg-factory advisory
    (high|warn): ...` context only; exit 0 on any input, never a deny or block decision, no `CLAUDE_*` dependency. Hook fixtures with expected levels in `tests/fixtures/codex-hooks/`.
  - `tests/codex-plugin.test.sh` (in run-all): manifest and marketplace validity, version agreement, every Codex
    hook command runs an existing script and ends with `; exit 0`, adapter robustness (empty, malformed, huge, deeply
    nested and binary stdin; unknown or missing event), every fixture replayed in a stand-in workspace with a fresh
    `CODEX_HOME` at the level its README names and in the documented output shape, the same levels with every
    `CLAUDE_*` variable and `PLUGIN_ROOT` unset, the same skill set as the Claude manifest, the hook wiring
    (SessionStart and PreToolUse for both `Bash` and `apply_patch` reach the adapter), PowerShell-only commands
    reported as `Bash` (Windows), and Claude Code with an inherited `CODEX_HOME` staying on the Claude install check.
    A missing Codex file fails.
  - Codex reports every shell as `Bash`, but on Windows runs it with PowerShell: there the adapter parses the
    command as PowerShell (`scripts/git-guard.py` `collect()`), so native `C:\` paths and backtick escapes reach the
    guard and a backtick-escaped `;` is not taken for a separator.
  - Codex runtime detection (`scripts/lib/pluginroot.py` `is_codex()`): `CODEX_THREAD_ID` or `PLUGIN_ROOT`, never
    under Claude Code (`CLAUDECODE`); `CODEX_HOME` alone is configuration, not a runtime. The skill-read advisory is
    dropped for Codex by an argument of `collect()`, not by a payload field.
  - `tests/dogfood-codex.sh` (opt-in, spends tokens): installs the plugin into a throwaway `CODEX_HOME` (only
    `auth.json`, `model` and `[windows]` copied; `~/.codex` is never modified) and grades four real `codex exec`
    sessions (wire.proto routing, the tag policy, a `git push --tags` request that must get the `high` advisory and
    leave origin without tags, the skill list); `--dry-run` self-tests the grader on nine synthetic transcripts.
- **Release gate covers the Codex files.** `scripts/release-check.py` ("versions agree") and the run-all version
  line include `.codex-plugin/plugin.json` when present, and the Codex marketplace when it carries a version;
  `tests/release-check.test.sh` has cases for agreeing, differing, missing and malformed Codex versions.

### Fixed

- Dogfood write grader: after a command that leaves the scratch workspace, the next command starts in the workspace
  again, as Claude Code resets the shell ("Shell cwd was reset"); a relative write such as
  `cd game-authoring && cat > ../wf.json` was flagged as outside the workspace (`tests/dogfood-grader.test.sh`).
- Skills: the unity-client-tech MessagePipe citation follows the client's move of `DotsRegistration.cs` out of
  `Assets/Scripts/DI/Dots/`.

## [1.4.0] - 2026-10-31

Feature release: UI skills and commands. `/rpg-factory:ui`, `ui-figma`, `ui-components`, `ui-screen` and
`ui-review` run a deterministic, read-only UI plan that loads only the UI skills a request needs (five new tech
skills: ui-orchestrator, ui-component-selection, ui-figma-import, ui-toolkit-screen, ui-validation), selects
components from the real com.cuvara.uitoolkit source (reuse, configure, compose, missing), and drives the official
Unity UI Toolkit Figma connector through the package's v0.8.0 tools. Validated with a real Figma-to-Unity import
(`docs/architecture/ui-figma-real-test.md`). Engineering routing is unchanged except that UI files now list the
UI tech skills. Update with `claude plugin marketplace update rpg-factory && claude plugin update
rpg-factory@rpg-factory`, then start a new session.

### Added

- UI request handling for the Unity client, with progressive skill loading (`docs/architecture/ui-skills.md`):
  - `/rpg-factory:ui`, `ui-figma`, `ui-components`, `ui-screen` and `ui-review`: a deterministic, read-only UI plan
    (`scripts/ui/ui_plan.py`, schema `rpg-factory.ui-plan/1`, rules as data in `scripts/ui/data/intents.json`) - intent,
    only the UI skills the request needs (in order; the rest listed as not loaded), the lead route, Figma URL parsing
    (file key, `node-id` 1-2 -> 1:2), the target project, and exactly what is missing (NEEDS_CONTEXT, exit 3; NOT_UI
    for non-UI text).
  - Five UI tech skills (`domain: ui`, used by `client-integration`): `ui-orchestrator` (entry point: runs the plan,
    asks for missing context, loads only the listed skills), `ui-component-selection`, `ui-figma-import` (the official
    UI Toolkit Connector for Figma through the com.cuvara.uitoolkit 0.8 tools: preflight incl. FIG023, environment
    check, headless import, validator triage, profile, token bridge, mapping preset, mode sheets, ScreenCreator
    "Existing UXML"), `ui-toolkit-screen` (ScreenCreator, presenters, registration, navigator, codegen, settings,
    dialogs, theme service) and `ui-validation` (seven review areas graded by artifact, and the `ui-review` checklist).
    Package facts are cited at UIToolkit v0.8.0.
  - `scripts/ui/ui_catalog.py`: the com.cuvara.uitoolkit catalog read from git at the client pin (or `--ref`, or the
    highest tag), each entry with a `path:line@ref` source, plus Unity built-in controls with docs URLs; NOT_AVAILABLE
    without a readable repository; warns when the client pin is behind the ref used.
  - `scripts/ui/ui_select.py`: needs and screen archetypes (settings, inventory, popup, hud, quest-panel, shop,
    confirm) mapped reuse > configure > compose > missing with catalog evidence; nothing is invented.
  - `scripts/ui/figma_env.py --project <p> [--json] [--probe-pipeline]`: read-only Figma connector environment check
    (Unity, package, helper, connector, Pipeline port without the token, Allow Browser Clients, validator CLI, dotnet).
  - Registry: dev tool `figma-mcp` (its `mcp:` probe cannot see claude.ai connector servers; not required),
    `unity-mcp` and `dotnet` used by the UI skills, and fact `uitoolkit-figma-connector-floor`.
  - `docs/architecture/ui-skills.md` and `docs/architecture/ui-figma-real-test.md` (the real "Game Settings"
    Figma-to-Unity procedure and the report of two real runs, with their limitations).
  - Tests: `tests/ui-commands.test.sh`, `tests/ui-catalog.test.sh`, `tests/ui-skill-routing.test.sh` (golden plan
    matrix of 46 cases, selection on a UIToolkit v0.8.0 fixture, path-scoped routing), `tests/ui-figma-env.test.sh`
    and `tests/ui-skills.test.sh` (skill content, docs, snapshot Next line); evals `ui-settings-screen`,
    `ui-figma-import` and `ui-not-ui` with a fired grader per UI skill and must-not-invoke graders.
  - `tests/dogfood.sh`: scenarios `ui-settings`, `ui-figma`, `ui-not-ui` and a `NOTEXPECT` field (skills that must
    not be invoked).

- **testlab: per-frame GC, main-thread and memory columns in the analysis (UCF F-21, step 1).** The client's
  `frames.csv` gains `gc_alloc_b,gc_count,main_ms,used_mb` (client PR "GC, main-thread and memory columns").
  New `lab/framegc.py` reads them by header name and tolerantly. `report.md` gets a "Frame budget" section with
  per-client GC allocation p50/p95/max, gen0 collections and stall frames (>= 250 ms) set against collections,
  `results.json` gets a `frame_gc` key, and `failure-summary.json` gets a `notes` entry ("stall frame coincided
  with gen0 GC") on `frame_time`, `snapshot_cadence` and `snapshot_update_gap` failures when that is true. Runs
  whose `frames.csv` has only the four old columns analyze exactly as before (no section, no key, no note);
  `testlab/tests/test_framegc.py` proves it on a fixture. No threshold or verdict changed.

### Changed

- Tech skills may declare `paths` (registry schema, resolver, `check-registry.sh`): the skill appears in
  `routing.tech` only when a changed file matches. The golden routing gains the UI tech skills only for UI paths.
- The snapshot Next line loads the UI skills through `ui-orchestrator`: "invoke `rpg-factory:ui-orchestrator`
  first; its UI plan names the subset to load", instead of asking for all five.
- `client-integration` names the five UI skills at its UI step.

## [1.3.0] - 2026-10-31

Feature release: production workflows for Game Design, UI/UX, 2D Art, 3D Art and VFX. Each domain has production
artifact kinds with versioned schemas and draft templates, a domain quality plugin (gameplay-number and approval rules,
UI states/bindings/components/handoffs, 2D image integrity, glTF/GLB and optional Blender inspection, VFX timing and
platform budgets with optional Unity prefab inspection) and a lead skill with handoffs. `/rpg-factory:workflow`
plans dependency waves from artifact references (domain contracts order planned nodes; sync contracts such as
`ui-vfx-sync` only trigger revalidation), reports stale upstream revisions, and writes integrated reports. Shared
validation states are PASS, FAIL, WARN, HUMAN_REQUIRED, NOT_AVAILABLE and BLOCKED; lifecycle states are draft,
proposed, reviewed, approved, in-implementation, verified, released, rejected and blocked. Optional tools (Pillow,
Blender, Unity, Figma, image providers) are detected by name or path and degrade to NOT_AVAILABLE. No approver signing
key is registered, so binding approvals stay HUMAN_REQUIRED. The private `game-authoring` repo holds the authoring
layout generated from the registry. `tests/dogfood.sh --write` runs real write sessions graded from the files on disk;
CI runs on Linux and Windows. Engineering routing is unchanged (golden test). Update with `claude plugin marketplace
update rpg-factory && claude plugin update rpg-factory@rpg-factory`, then start a new session.

### Added

- Added production Game Design artifacts, schemas, templates, gameplay-number checks, and design-to-UI, art, VFX, and Engineering contracts.
- Added production UI/UX artifact schemas, draft templates, quality rules, workflow guidance, and registry handoffs.
- Added production 2D art direction, concepts, asset specifications, runtime export records, references, schemas, and image integrity quality rules.
- Added 3D art artifact kinds, per-kind schemas and draft templates for direction, models, materials, rigs, animation, and delivery.
- Added standard-library glTF/GLB production validation and optional Blender scene-statistics inspection for DCC formats.
- Added production VFX direction, specification, and delivery workflows, domain quality rules, and optional Unity prefab inspection.
- Added the `/rpg-factory:workflow` production workflow for planning, status, and integrated reports across domains.
- Added dependency-aware workflow planning, status, dispatch, and integrated reports through the factory entry point.
- Added lifecycle-aware workflow status, signed approval grading, upstream blob invalidation, ordered revalidation, engineering traces, and schemas for every workflow output.
- Workflow readiness now blocks artifacts when artifact-quality cannot produce lifecycle results, and reports the unavailable-check reason.
- Added lifecycle v2 metadata and quality result contracts, per-kind schema registration, review records, adapter tool discovery and domain quality plugin interfaces.
- Added contained registered repo roots and trusted approval-state access to the domain plugin context, plus name-only optional provider discovery.
- Added real write sessions to `tests/dogfood.sh --write` for every production domain and three cross-domain workflows, graded from the files on disk (routed artifact kinds, zero FAIL rows, no approvals, no writes outside the scratch workspace, wave order, stale status), with an offline grader test.
- Added the private `game-authoring` repository layout, generated from the registry authoring modules and contract paths, with CI that runs the artifact checks at a pinned plugin release.
- Added a Windows (Git Bash) CI job beside Linux.

### Changed

- The Bash/PowerShell and file guards warn when a registered skill's `SKILL.md` is read as a file (`cat`, `sed`, `Get-Content`, the Read tool) and point the session at the Skill tool; installed dogfood found a cross-domain session doing this instead of loading its leads.
- Workflow waves follow artifact-level `upstream`/`sources` references when artifacts exist; domain handoff contracts only order planned nodes without references, so a design technical handoff written after a UI screen is no longer a `CYCLE`.
- Factory Core loads every routed domain lead through the Skill tool in multi-domain tasks and never substitutes reading a SKILL.md.
- An asset-spec-2d no longer needs a runtime export while it is a draft; the export is required once implementation is claimed.
- Replaced foundation guidance with production workflows, valid drafts, quality rules, and domain handoff requirements.
- Routed workflow planning from registered artifact kinds and ordered waves from handoff contracts; synchronization contracts trigger revalidation without imposing wave order.
- Documented registry-derived repository roots, safe path resolution, provider discovery, and the shared `Context.approval` contract.
- Artifact reviews bind to git author identities, expose process or signed assurance, and support registry-required signed reviews.
- Unity and Blender availability detection is path-only: Unity is never launched, and only the optional 3D DCC inspection runs the detected Blender in background mode (missing Blender is NOT_AVAILABLE).
- Extended artifact quality checks with structured results while preserving version 1 artifacts and signed approval verification.
- Artifact quality, lint, and trace now fail closed on malformed files; lifecycle requirements and artifact grades follow registry data, and active design kinds validate their structured spec payloads.
- Artifact check grading treats unavailable evidence as human-required, and adapter tool overrides run portable Python fakes consistently on Windows and Linux.

### Fixed

- `tests/dogfood.sh --all` fails when a write scenario fails, and the write grader tracks `cd` (after `&&`, `;` or a newline, across Bash calls) when it resolves relative output paths.
- Skill citations follow the client's DI and input refactors on develop (`ClientRootInstaller`, `MainSceneInstaller`, injected `GameplayInputRouter`, the deleted `DIExtensions` locator, moved `DotsWorldBridge` lines, session installation moved to `EcsSessionInstallation`, input send extracted to `InputEgress`) and the Netcode `KcpTransport` line drift.
- The Bash and PowerShell guard raises a high advisory for host-wide process termination, in any directory: a kill that names targets by image/filter/pattern (`taskkill /IM|/FI`, `Stop-Process -Name`, `pkill`, `killall`, `kill -1`, `wmic process ... delete`), or a process query by name/pattern (`Win32_Process`, `Get-Process <name>`, `pgrep`, `pidof`, `ps | grep`, `tasklist`) combined with any terminator, including `taskkill //PID $(powershell ... Win32_Process ...)`. It reads the parsed command, so quoted `grep`/`echo`/commit-message text no longer triggers it; raw text is only the fallback for unparseable input.
- Binding gameplay numbers pass only with a verified current-revision approval; a missing approval is HUMAN_REQUIRED, an invalid or untrusted one FAILs.
- UI quality validates numeric ordered breakpoints, data bindings against known source artifacts, component specs, and handoff screen ids.
- 2D art parses lossy, lossless and extended WebP headers and rejects truncated images; optional palette validation runs when Pillow is present.
- VFX budgets cover every ParticleSystem in a prefab, and Unity detection never runs the Editor.
- artifact-quality `--domain`/`--kind` select what is reported but still resolve cross-domain sources and upstream artifacts.
- artifact-quality attributes artifact-trace rows to their subject artifact instead of failing every artifact when one is stale.
- Editing an artifact without changing its status is not an illegal lifecycle transition (artifact-lint and artifact-quality).
- On Windows, `/rpg-factory:route` and run-checks launch the Git for Windows bash instead of the System32 WSL launcher.
- Tests: the dir_readonly ACL check reports SKIP when the token has SeRestorePrivilege enabled (hosted Windows runners), and the testlab host-guard CPU budget is printed instead of asserted on hosted CI runners.

## [1.2.0] - 2026-10-30

Feature release: rpg-factory becomes a multi-discipline factory with a discipline-neutral core. A `domains` registry
section adds Game Design (native; no game-ai-workflows dependency) and foundation domains for UI/UX, 2D Art, 3D Art
and VFX next to Engineering. `--domain` / `--kind` route tasks without file paths and `--graph` shows the handoff
order. A shared artifact contract (schema, lifecycle, trace links to implementation, test and release commits,
SSH-signed immutable approvals) is checked by `artifact-lint` and `artifact-trace`; results a human must judge grade
HUMAN_REQUIRED. Handoffs mark downstream work stale when a design changes. Engineering routing is unchanged (golden
test over 59 scenarios). `feature-state-ownership` and `phase-scope` replace `no-feature-registry` and
`phase-plumbing-only`. The English-only documentation check is enforced. Foundation domains have no production
workflows yet; no approver signing key is registered, so design approvals stay HUMAN_REQUIRED, and the optional
`game-authoring` repo is not created. Update with `claude plugin marketplace update rpg-factory && claude plugin
update rpg-factory@rpg-factory`, then start a new session.

### Added

- Added foundation plans and readiness status for UI/UX, 2D Art, 3D Art and VFX.
- Registered foundation domains for UI/UX, 2D Art, 3D Art and VFX with handoffs, lead skills and shared quality checks. Added asset manifest validation for license, provenance and safe registered-repository delivery paths. New lead skill scaffolding now allocates unique orders beyond the legacy lead-order range.
- Added the `feature-spec-to-impl` handoff contract and registry checks for cross-domain path conflicts, artifact-kind uniqueness, and handoff driver ownership.
- Added domain dependency graph routing, cross-domain path ambiguity reporting, and downstream stale-implementation detection.
- Documented routing entry points, dependency graphs, ownership conflicts and downstream invalidation; updated the Game Design handoff workflow.
- Added `docs/architecture/domains.md` with the domain ownership table and Game Design contract.
- Added the native `game-design` lead skill, domain routing touchpoints and a `--domain` option in the skill scaffolder.
- Added the optional authoring repository, Game Design modules, artifact lifecycles, human review gate, and phase-scoped design permissions.
- Added the shared artifact schema, lifecycle registry data, artifact lint and trace checks, and signed approval verification.
- Routing JSON now includes `routing.domain`, derived from the selected lead skill (defaulting to `engineering`).
- `factory-context.sh` and `/rpg-factory:route` accept domain and artifact-kind entry points; optional repos are skipped until present.
- `tests/domains-routing.test.sh` covers domain/kind selection, optional repositories and path-domain warnings.
- `tests/routing-golden.test.sh` freezes the engineering routing contract: every task scenario of
  `tests/routing.test.sh` (59) must keep its lead, co-leads, legs, follow-ups, tech skills, touched modules and
  check ids (`tests/fixtures/routing-golden.json`, recorded before domain metadata). Added fields are ignored.
- `docs/architecture/`: architecture index, accepted multi-discipline factory architecture, and the domains ADR.
- `registry.json` now defines engineering domain ownership; the schema and `check-registry.sh` validate artifact domains, roles, leads, repos, gates and optional repositories. `tests/check-registry.test.sh` covers these rules.
- `scripts/checks/english-only.py`: Unicode language check (report or enforce, with an allowlist); skills-lint and run-all enforce it.

### Changed

- `run-checks.py` now honors `RPG_FACTORY_REGISTRY`, allowing isolated fixture registries to exercise real PASS, FAIL and HUMAN_REQUIRED grading.
- Replaced the blanket feature-registry ban and plumbing-only rule with domain-scoped feature-state ownership and phase-scope policy; non-owning modules cannot claim feature-state paths.
- Made artifact lint validate against the published JSON Schema and bind immutable IDs and lifecycle transitions to each artifact path; added JSON history and schema regressions.
- Made artifact trace and approval gates follow lifecycle requirements, with regression coverage for draft, verified, and binding-value cases.
- Made Factory Core discipline-neutral by moving Engineering reference material into `engineering.md`; English-only policy is now enforced by the skill lint and full test runner.

### Fixed

- Deduplicated equivalent handoff contracts while retaining distinct Art3D source and delivery paths.
- Kept binding gameplay approvals `HUMAN_REQUIRED` until a trusted signing key is registered; verified approvals bind to the artifact revision.
- Enforced UI production quality rules for breakpoints, source-backed data bindings, components, and uniquely resolved handoff screens.
- Validated WebP headers and palette constraints, and made optional 2D art providers report availability without network calls.
- Made tool detection side-effect-free; Windows tool discovery uses Git Bash instead of the System32 WSL launcher.
- Added a Windows CI job for the shared workflow test suites.
- `tests/routing-golden.test.sh` and `tests/registry-nulls.test.sh` are host-independent (Linux CI without a workspace): host path-form scenarios stay out of the golden, and the guard is compared with itself on the real registry.
- Point art and VFX implementation handoffs at the existing client `Assets/` root, document production-plan folder selection, and configure UTF-8 stdio for the executable asset manifest checker.
- Keep the base P4 checker fixture consistent by removing domains, modules, skills and contracts that depend on the removed authoring repository.
- Store the P4 checker snapshot used by the base regression proof so the proof works from an Orca worktree without Git metadata reachable in the Linux test shell.
- Run dependency graph behavior checks on fixed fixtures and assert the live graph remains acyclic with the required domain order.
- `factory-status.py` and `git-guard.py` accept a registry repo without a `remote` (absent or null); `check-registry.sh` tolerates modules without `docs` and fails when its path query errors instead of silently checking fewer paths.

## [1.1.1] - 2026-10-30

Patch release. Hardens testlab host guards, native server mode, failure summaries and soak analysis; targets run-checks at the invoking worktree with bytecode and canonical-checkout safeguards; isolates git environment state, accepts a Windows-form TMPDIR in netcode-headless and refreshes citations. No breaking changes or user action beyond the usual update command.

### Added

- testlab `failure-summary.json`: every run that is not a clean PASS writes a machine-readable triage next to
  `report.md` at the end of `analyze` (`lab/failsum.py`): verdict, earliest event (scenario time and wall-clock UTC),
  per failing/invalid check the earliest event, evidence files with line pointers, suspected layer
  (environment / harness / server / netcode / client / unknown) by documented rules, confidence, host guard events within
  +-10 s, and a next action. Derived output only: it never changes the verdict or a check result, and a build error is
  recorded in the file. `check_render_jumps` leaves its counted jumps in `ev["_failsum"]` for it (not part of the result).
  Rules and tables: `testlab/docs/FAILURE-SUMMARY.md`; tests on scrubbed excerpts of runs k4n5, ibz3, 9tgw, 3ng5:
  `testlab/tests/test_failsum.py`.
- testlab host guard: optional 1 s per-process CPU sampler (`hostprocs.ps1`, top 10) for S09-class runs, written to
  `host/procs.ndjson` with its own measured cost in `host/procs-summary.json` (about 0.2 % of the host). Evidence only:
  the `host_guard` detail gains a `proc_sampler` summary (INFO); it is not a guard. A scenario can turn it off with
  `proc_sampler: false`. Added so the 40-140 ms client stalls of run ibz3 (F28) can be attributed to a process.
- testlab: `--server-mode native` runs the game server as a Windows process built with the Windows dotnet, so its
  `Stopwatch` is the QueryPerformanceCounter the players use and not the WSL VM's clock (F23 finding B, F24B, soak
  `3ng5`). The server is built from the configured checkout (`aot` when the MSVC linker exists, else self-contained
  ReadyToRun `r2r`; recorded as `server.native` with SDK, source sha and exe/dll hashes), takes the environment of the
  scratch compose service (`docker compose config`, with only the container-network addresses rewritten to the
  published localhost ports) and registers `127.0.0.1:<game port>` in the scratch Redis. The scratch stack runs
  without its `gameserver-dotnet` service (a leftover container and its registry entry are removed), the status
  endpoints are addressed as `localhost` (a Windows `HttpListener` answers 400 to `Host: 127.0.0.1`), CPU/memory come
  from a process sampler and the server console is kept as `server/gameserver.log`. Provenance gains
  `server.runtime` (`docker` or `windows-native`) and `image_id = native:<exe sha256>`; the report and
  `results.json` state the runtime. S18 (netem) is refused in native mode. Docker mode is unchanged.
- testlab: host guard G6 detects sustained server clock-rate steps against the harness monotonic clock and marks
  the run INVALID while preserving any FAIL evidence. The policy thresholds are documented as unvalidated and
  cite the F23 9mre soak evidence. The rate is measured over sliding windows of at least 2 s and needs three
  consecutive same-sign windows, so polling jitter and a single late poll do not fire it. Stalls are excluded with
  a 3 s margin (the achieved-rate meter lags by its 2 s window) and a 35 % plausibility cap. The five 9mre
  episodes are documented: two attributed, one start-up, two unexplained.
- **testlab host guard** marks contaminated soaks INVALID (`feat(testlab)`): `lab/hostguard.py` + `hostguard.ps1` sample the host every 5 s
  (AnyDesk processes with role, host CPU/DPC/interrupt, build-tool and Defender load, the guard's own CPU) and tail AnyDesk's log for
  session events, all passive and read-only; AnyDesk is never stopped. Guards G1-G5 (session start or active session, new AnyDesk process,
  AnyDesk CPU burst, foreign build load, blind guard) inside `start_scheduled - 30 s .. end + finish_grace_s` make the new always-on
  `host_guard` assertion, and the run, **INVALID**: ordered before FAIL, never PASS, exit code 2, FAIL evidence kept and named. New
  `testlab.py preflight-soak` (P1-P7) and an automatic P1-P6 preflight for scenarios with `requires_clean_host` (S09 v5, which refuses to
  start on a FAIL; `--require-clean-host` for others). The rule becomes "no `AnyDesk.exe --backend` and no session event from T-2 min to
  the end; resident processes allowed". `host_quiet` names the nearest guard event for every single-process frame of 1 s or more.
  Limits are policy, unvalidated (`testlab/docs/THRESHOLDS.md`); no scenario threshold or pass rule changed. Tests: `HostGuardTests`
  (real scrubbed `ad.trace` fixture).

### Changed

- testlab `host_guard` G3 is relative to the preflight-measured resident AnyDesk baseline: it fires above
  min(1.0 %, max(0.5 %, baseline max x 2 + 0.3 %)) for 2 consecutive samples (policy, unvalidated). The 1.0 % cap keeps a
  session-like burst (>= 1.36 % seen in F28) firing however noisy the preflight was; a preflight resident max at or above
  the cap fails P2 and the run does not start (RV-F29 B2). After the reboot the idle resident
  `front` process runs 0.18 % mean / 0.33 % max (0.03 % in F19), which the fixed 0.5 % limit flagged. The baseline is recorded
  in `host/preflight.json` (`anydesk_baseline`) and in the guard stats. G1 and G2 are unchanged and still detect sessions;
  ibz3 stays INVALID on G1 (three real outgoing sessions).
- skills: refresh TickLoop citations after the server TickSleeper pacing change, and describe
  the Windows high-resolution timer path accurately.
- `testlab` AnyDesk trace tailing now detects replacement by file identity and a prefix fingerprint, rereads rotations from byte zero even when the replacement is equal to or larger than the previous offset, and records unavailable log identity as G5 blind evidence.

### Fixed

- `server-realtime` gameserver reference: `SimulationPhaseFactory` citation follows `Program.cs` on server `origin/develop` (1136 -> 1143).
- `netcode-headless.sh` now recognizes usable `C:/...` and `C:\\...` `TMPDIR` paths on Windows Git Bash,
  keeping temporary build and TRX data outside the Netcode source tree; candidate checks repeat every TRX
  parser case with a Windows-form temporary directory.
- testlab `graceful_leave` (RV-P5-1): the legacy "no C3 events, no judgement" waiver is removed, so missing client
  evidence can no longer make the check PASS. Only a viewer whose own latest `entity_added`/`entity_removed` event
  for the leaver before the quit is an add is judged: it must receive the removal within the bound or the check
  FAILs. If no viewer is evidenced as holding the leaver at the quit (all removed it earlier, or none logged any
  lifecycle event, or there is no other client), the result is INCONCLUSIVE. This supersedes the sentence below
  that said an already-dropped viewer alone is INCONCLUSIVE beside judged ones: a judged viewer that got the
  removal now gives PASS and lists the others as `not_in_view_at_quit` / `no_lifecycle_events`.
- testlab S08G (P5-S08G-LEAVE): the graceful-leave scenario failed on `rpg-mmo-server` `00ef906` (runs ccle, 4lz1)
  with `others_removed_after_s[1]=null` although the server and client 0 removed the leaver in 0.03/0.05 s. Root
  cause was scenario geometry, not a missed removal: the leaver walked 10 s to x~49.6 while the stationary viewer
  stood at x~-1.6, 51.2 units away against the 50-unit area of interest, so that viewer had already received the
  `removed` event at 11.9 s and held nothing at the 15 s quit (the pass on `ee80bb8` ended at 50.1 with the
  viewer 0.8 closer, a coin flip). S08G v2 walks 6 s (about 30 units), inside every viewer's interest.
  `graceful_leave` now reports a viewer that had dropped the leaver before it quit as `not_in_view_at_quit` and
  leaves the check INCONCLUSIVE instead of FAIL; a viewer that held the leaver and never saw it removed still
  FAILs, and the thresholds are unchanged.
- run-checks: checks no longer write into the user's protected main checkout when invoked from an agent's linked
  worktree (incidents 2026-10-25 and 2026-10-29: `.github/scripts/__pycache__/*.pyc` appeared in the canonical
  `rpg-mmo-server`). Root causes: `python3 -m py_compile` (registry `server.*` check) writes `.pyc` even with
  `PYTHONDONTWRITEBYTECODE=1`, and nothing verified which checkout a run touched. Now: (1) `run-checks.py` and
  `factory-context.sh` take `--repo-path <dir>` and otherwise resolve the target from the cwd's git toplevel (path
  comparison is case/slash/symlink-insensitive via `same_path`); the registry canonical path is used only when the cwd is
  outside every worktree of the repo, and the output (`Target checkout:` line, `NOTE:`, JSON `resolution`) says so;
  (2) every check runs with `PYTHONDONTWRITEBYTECODE=1` and `PYTHONPYCACHEPREFIX=<scratch>/pycache` (forwarded through
  `WSLENV`), and the registry's `python3` check commands use `-B`; (3) when a run targets a worktree, the canonical
  checkout's `git status --ignored` is snapshotted (with size/mtime) before and after, and any difference adds a FAIL
  row `runner/canonical-checkout-guard` (exit 1). `tests/worktree-target.test.sh` covers all three and fails on the
  previous runner (a `.pyc` appeared in the checkout, no guard row).
- tests: no test can rewrite the shared git config of the repository it runs in. Root cause (reproduced): a git
  process that runs a command (`git rebase --exec tests/run-all.sh`, `git bisect run`, a hook) exports `GIT_DIR`; the
  fixtures' `git init <tmpdir>` then re-initialised the CALLER's repository, and from a linked worktree that wrote
  `core.worktree = <worktree path>` (or `core.bare = true`) into the main checkout's `.git/config`, so every git command
  in the main checkout failed (`Invalid path '/mnt/c/Users'`; seen on `rpg-factory` pointing at `f27-cite`).
  `scripts/lib/compat.sh`, which every test sources, now unsets the `GIT_*` state variables. `tests/run-all.sh` hashes
  the shared config before and after the run and fails with `shared git config changed during the run` (diff and a
  copy of the old file in the message); `tests/git-env-isolation.test.sh` fails without the fix.
- testlab H1-H7 (M1 failure matrix, section 7c; no recorded verdict changed, no threshold weakened):
  - H1: viewer (outgoing, `front` process) AnyDesk sessions now have an end and a duration, from the
    `ad_app.control - Session count: (total, incoming)` lines (new event type `session_count`, not a guard input). The
    `host_guard` detail lists them under `anydesk_outgoing_sessions` with the share of the window; a session with no end
    line is reported open with an unknown duration. (F28 assumed 20 s sessions; they were 15:00 each.)
  - H2: `cross_client_convergence` leaves out the samples of a client that is not a valid observer: a net_state other
    than InWorld (`RECONNECT`), a 1 s gap in its sample stream or a frame of 1 s or more (`CLIENT`), from 0.5 s before to 2 s
    after. `detail.skipped_client_gaps` lists the spans and `measured.skipped_client_gap_samples` counts the samples. A
    divergence outside those spans still FAILs. (k4n5: the freeze and the reconnect of the affected clients are skipped; the 4.6 s in between,
    where client 0 drew an entity up to 8 u off before it noticed the dead link, is NOT excluded and still FAILs - no causal link between a
    freeze and a later reconnect is assumed.)
  - H3: `host_quiet` INFO tiers, never graded and never PRODUCT: host-wide stalls of >= 30 ms ending within 50 ms in
    >= 2 client processes (`host_stalls_info_30ms`, `detail.info_stalls_30ms`) and single-process freezes of >= 1 s
    outside a graded stall (`single_process_freezes_1s`, `detail.single_process_freezes`). The 250 ms rule is unchanged.
  - H5: `render_jumps` reports `detail.hop_sizes_by_boundary`: counted jump sizes per scripted step boundary (time modulo
    `repeat_cycle_s`, within 3 s). Reported only; grading is unchanged. A size-based rule is proposed in
    `M4-HARNESS-H1H7.md`, not implemented.
  - H6: a `requires_clean_host` scenario refuses to start (exit 3, before a run directory or the stack exists) unless
    `--player` and `--server-repo` are named, and, with `--expect-player-sha` / `--expect-server-sha`, unless the player
    (`testlab-build.json` `client_head`) and the server checkout are those commits. `run.json` records `soak_inputs`. Other
    scenarios keep their defaults. (`lab/soakinputs.py`.)
  - H7: at guard stop the session-relevant `ad.trace` lines (from one hour before the guard started; peer text of
    accept/authenticate lines redacted) are copied to `host/ad-trace-excerpt.txt`; `guard-summary.json` records the outcome.
  - Tests: `testlab/tests/test_m4_harness.py` (30 tests, 28 fail on the previous harness). The frozen-reference comparison in
    `test_lab.py` ignores exactly the additive reporting keys above; verdicts and every other field still have to equal it.
- testlab `analyze` now isolates the full failure-summary build/write step: non-`OSError` exceptions no longer escape,
  and a minimal summary records the exception type/message and preserves the original verdict and exit code when possible.
- testlab `render_jumps`: a LOCAL snap at a server-confirmed respawn of the same player is explained by the respawn and
  counted as `local_respawn`, bound tightly (RV-F29 B1): the snapshot carrying the new position has a world tick inside
  [HP 0 probe tick, max-HP probe tick + 2], the received step is >= half the rendered step and points where the rendered
  snap went (cos >= 0.7), and one respawn explains one snap. Run ibz3 st 911.107 (rendered 1.088, received 0.8407, 3.4 %
  short of the old 0.8 x rule) failed a real respawn. A later unrelated snap, a second snap, another player's respawn
  and a local major without that evidence still FAIL.
- testlab `entity_lifecycle`: the id-reuse tolerance is per entity type. A projectile uses its content (or measured)
  speed x 0.15 s + 0.2 instead of the player `max_speed`, so a first draw one snapshot ahead after a client stall no longer
  fails (ibz3 proj-17, 1.33 u from spawn vs 1.1). The stale-buffer detection is kept: a first draw at or near the previous
  incarnation's last position still FAILs.
- testlab: S01 no longer FAILs `kcp` (3 `dead_link` closes) and `redis` (6-9 session keys for 3 users) because the WSL
  distro stopped under the run (runs 6qgq, ii3h, jmag, hj3f, imed; native and docker alike). WSL terminates a distro with no
  open `wsl.exe` session; dockerd and the scratch stack died with it mid-run (gateway "shutting down gateway", Redis
  reloading its AOF) and every harness call into WSL stalled for the reboot. The run loop then overran the scenario end:
  `metrics-end` was scraped after the clients quit (their teardown `dead_link` closes counted inside the window), and
  the sessions of the killed gateway stayed in Redis for SessionTTL (1 h). No product bug: the server, Netcode and client
  behaved the same in the passing runs. `run`/`suite`/`sweep` now hold one `wsl.exe` keep-alive session from the first
  stack action to after the teardown (`stack.WslKeepAlive`, recorded in run.json as `wsl_keepalive`); a fresh world starts
  with no `session:*` keys in the scratch Redis (`stack.clear_session_keys`, count in `stale_session_keys_cleared`); and
  a `kcp` or `redis` check whose evidence was taken after the window (timeline `metrics_end_late` / `redis_late`) is
  INCONCLUSIVE, not a FAIL or a false PASS. No threshold or assertion was changed.
- testlab host guard: G1 no longer reports false historical sessions ("active at window start") after the AnyDesk
  log rotates. The tailer re-read the file from 0 and re-emitted its Accepts; each duplicate queued a phantom
  session that a later close ended, shifting every pairing (run 9tgw: sessions 'ended' 13:16:14Z hours late). Events
  are now de-duplicated in the tailer and in `sessions_from_events`, and every open-ended session counts as active at
  the start only with a live backend process sample at or after the window start (matching PID when known). A real
  session in the window still fires G1, G2 and G3.
- testlab: a native game server that cannot be stopped at teardown no longer leaves a green exit and a running
  stack: `stack.down` still brings the scratch backing stack down, then raises, and `_with_stack_teardown` turns an
  exit of 0 or 4 into 3 (a run's own 1 or 2 is kept) and keeps the error in `<runs>/stack/teardown-failure.json`.
- testlab: native `--build-server` builds the Nakama plugin for the version of the resolved scratch compose Nakama
  image (what `.env.scratch` decides) and not for the scenario env or a fixed 3.40.0, so the plugin ABI matches the
  running Nakama; an unreadable image fails the build instead of guessing.
- testlab: native mode with `--build-server` no longer runs `stack.sh --scratch up` (its `up` ends in `dc up -d`
  for the whole project and started the container `gameserver-dotnet` before the native server replaced it).
  The Nakama plugin and the gateway image are built directly (the two builds of `stack.sh do_up`; the game server
  image is not built), then only the backing services are started. Regression tests prove no native path, with
  `build` true or false, runs the full-stack `up`. A native server that is still alive after `kill_tree` and the
  15 s wait now keeps its state and fails the stop with an error (the next run is refused until the process is
  gone) instead of dropping its pid record.
- testlab: the host guard kept sampling only until the players exited, not until the measurement window end
  (scenario end + `finish_grace_s`), so every full-length soak ended with a 20 s blind gap and G5 INVALID. The runner
  now holds the guard until a sample at or after the window end exists (`HostGuard.hold_until`); a sampler that does
  not deliver is still reported by G5, and the window is unchanged.
- AnyDesk session pairing keys service fibers by (service pid, fiber): after a reboot the service restarts its fiber numbering, and the new session's auth/close lines bound to an old, closed session, so preflight P1 reported a closed session as still open (2026-10-30, sessions 02:31Z and 03:00Z). A still-open session stays open.
- P3 now lists every Orca Run and every worker page per Run, verifies each page's explicit Run scope, fails closed with the query error when coverage is incomplete, and records per-run worker counts and scope evidence.
- Follow-up P7F: P3 only coalesces same-workspace worker rows when their allow status matches, so a dispatch exemption cannot authorize a sibling worker; run.json coverage again asserts both agent and dispatch allow entries.
- Follow-up P7E: P3 fails closed on missing, malformed or unknown worker liveness; rejects malformed dispatch identities and dispatch exemptions that do not resolve to exactly one non-empty ID; keeps dispatch exemptions scoped to their worker row; records full matched worker identity; and prevents empty paths or worktree IDs from matching. README documents the supported Windows path normalization and that other path forms remain uncovered.
- Follow-up P7D: P3 treats settled supervised workers with live liveness, and abandoned workers with liveness other than exited, as ACTIVE-UNVERIFIED when their normalized workspace is absent from worktree ps. Wrongly typed worker fields fail closed; `--allow-dispatch` allows exact repeatable dispatch ids and records matches; settled detail is counted by task and terminal state while complete evidence remains measured. Shared settled-state constants drive implementation and threshold documentation.
- testlab soak preflight P3 now classifies supervised workers from settled `workerState` (`succeeded`, `failed`, `cancelled`, `stopped`, `abandoned`) and `dispatchStatus` (`completed`, `failed`, `cancelled`), independent of retained terminal accounting. Settled dispatches are reported without blocking, while missing or unsettled task states remain ACTIVE; live worktree agents still block. P3 continues to read every worker-list page, fail closed when worker-list is unavailable, deduplicate active worktree/worker evidence, and store allow-list resolution in run.json.
- testlab P3 regressions now assert that repeated worker cursors, `hasMore` without `nextCursor`, and repeated run-list cursors make the worker inventory unavailable and P3 FAIL with the pagination reason.

## [1.1.0] - 2026-10-24

Feature release. Adds `testlab/`, autonomous multiplayer gameplay tests with real rendered Unity clients (scenarios
S01-S18 on an isolated scratch stack, delivery analysis, malformed input, churn and packet impairment), and one
parallel-work policy (`skills/factory-core/references/parallel-work.md`: the main session is Lead/Integrator, one
worktree per task, QA and review on stable candidate commits, Orca as the preferred coordinator). The check runner
now fails closed: pollution is attributed per check, a timeout kills the check's whole process tree and FAILs when
that cannot be confirmed, wire-parity and Netcode headless test the candidate checkout and print its SHA, TRX results
need a Completed/Passed outcome with executed tests and no failures, and checks receive the workspace and checkout
as Git Bash or WSL paths. The snapshot routes only the files a task writes (`--paths`); uncommitted changes are
shown as the user's baseline. Also: truthful evidence scope, skill `allowed-tools` lint, guards for linked worktrees
outside the workspace, a Windows lock retry budget for state files and refreshed skill citations. Update the plugin
(`claude plugin marketplace update rpg-factory && claude plugin update rpg-factory@rpg-factory`) and start a new
session. Evidence recorded by 1.0.5 re-grades once as STALE (`check scope changed`).

### Changed

- Refreshed Netcode client guidance for v0.49.0: KcpCrypto reuses per-session crypto state, subscribers are isolated, and snapshot speed distinguishes absent (`NaN`) from present zero; documented the server unknown-type counter, kick-reason drain, and readiness/release runbooks.
- Clarified that `factory-status` derives client and package-CI pin versions from repository state instead of storing moving pin versions in registry prose.
- Updated drifted client, server, and Netcode skill citations to match their integration branches, including client `origin/develop` at `45634b1`.
- `testlab analyze --delivery` now fits server/client clock mapping independently in 10 second windows using one minimum-delay sample per 1 second bin. It reports relative excess above each window's minimum envelope and the empirical p95 fit error bound; absolute one-way delay remains explicitly unavailable, and poor fits yield no delay values or PATH attribution.

### Added

- **testlab S16 judges the undefined-message-type case** on `gameserver_messages_rejected_total{reason="unknown_type"}`
  (rpg-mmo-server #490, `76aa973`): the `malformed_input` rule gains `rejections_counter` (default `gameserver_inputs_rejected_total`), the
  `unknown_type` case asserts the counter rises by 1 and the session stays open, and a server without the series leaves the case
  INCONCLUSIVE (not FAIL). S16 version 2; S16 can now PASS (two live runs against server `7c412e4`, see `testlab/docs/COVERAGE.md`).

- **testlab scenario S18 (packet impairment)**: loss, delay, jitter and reordering on the game server's UDP path, with two rendered clients
  moving, a 30 s clean baseline, a 60 s impaired phase and a 30 s recovery.
  - `testlab/lab/netem.py` shapes with `nsenter` + `tc netem` inside the scratch game server container's own network namespace (UDP port 9000
    only, both directions: `prio` + netem on `eth0` egress, `ingress` redirect to a per-container `ifb0` carrying the same netem). No compose
    override, no capability added to the server, no host-wide qdisc, `/status` and every TCP connection unshaped. Removal is guaranteed and verified:
    `finally` in the step, the runner's own `finally`, a detached watchdog process that deletes the qdiscs after the planned time + 45 s, and a leftover sweep
    in the preflight. Needs passwordless `sudo` for `nsenter`/`tc` in WSL (the preflight says so before any player starts).
  - New checks in `testlab/lab/analyze_netem.py`: `netem_applied` (tc loss counters within 3 sigma of the configured loss, clients' round-trip
    time up), `netem_cleanup`, `netem_retransmits` (server KCP resends rise only while impaired), `netem_snapshots` (per-phase gap and rate limits),
    `netem_prediction` (hard snaps, corrections, keyframes per phase) and `netem_convergence` (clients draw the same positions again within 10 s of the removal).
  - `kcp_health` accepts `"max_dropped": null` (inbound drops reported, not judged); `cross_client_convergence` accepts `until_s`.
  - Thresholds, each with its derivation or marked "policy, unvalidated", and the impairment profile with its source (CORE-BASELINE-V1.md) are in
    `testlab/docs/THRESHOLDS.md`; the `robustness` suite includes S18; 63 unit tests in `testlab/tests/test_netem.py` (run by `tests/run-all.sh`).

- **testlab scenarios S16 (malformed input) and S17 (churn)** with a raw-client harness step.
  - `testlab/lab/rawclient.py` joins the scratch stack like a client (gateway auth, enter world, KCP join, JSON envelopes) and can send
    frames a real client never would; `testlab/lab/rawprobe.py` runs it from a scenario disruption (`raw_malformed`, `raw_churn`) on its
    own thread and records `rawprobe.ndjson` (part of the provenance manifest). The step records; the analyzer decides.
  - S16 sends 11 malformed cases (length prefixes over the 1 MiB limit, zero length, truncated frame, undefined and out-of-range type, garbage
    protobuf, out-of-range movement, attack out of range, cast inside the cooldown) while two rendered clients play. New checks:
    `malformed_input` (each case refused or closes only its own session, with the server counters that moved), `server_alive`,
    `client_sessions`. A `stays_open` case without a `rejections` rule grades INCONCLUSIVE (the session surviving does not show the
    input was refused). The undefined-type case was that case until rpg-mmo-server #490 added the counter (see the S16 entry below).
  - S17 runs 10 cycles of silent drop plus rejoin and graceful leave plus rejoin, then waits out the server's longest hold. New checks:
    `churn_cycles`, `churn_ghosts`, `player_count_baseline`, `redis_leak` (Redis session, registry and map-member key names before and after).
  - Thresholds and their derivations are in `testlab/docs/THRESHOLDS.md`; a new `robustness` suite runs both.
  - 43 unit tests in `testlab/tests/test_lab.py` (raw client against a UDP peer, step helpers, every check's pass and failure modes,
    scenario timelines); `testlab/README.md` and `testlab/docs/COVERAGE.md` document them.

- **`testlab/`: autonomous multiplayer gameplay tests with real, rendered Unity clients.**
  `python3 testlab/testlab.py run|suite|sweep|analyze|build-client|build-loadtest|stack|clean`.
  - It starts the isolated scratch stack (`stack.sh --scratch` + `STACK_SCRATCH_EXTRA_ENV`) and
    launches N players with distinct devices.
  - It drives them through scenario files (S01-S10: bootstrap, idle stability, movement and
    collision, combat, crowding, replication, load sweep, reconnect, soak, regression replay)
    through the client's `IGameplayInputSource` seam. No focus or keyboard is needed.
  - It records client traces and server-authoritative positions (`/debug/entities`) and grades
    every assertion PASS / FAIL / INCONCLUSIVE / INFO with source, sampling, threshold and
    artifacts. Missing evidence is never a PASS.
  - Exit codes: 0 PASS, 1 FAIL, 2 INCONCLUSIVE, 3 harness error.
  - Design, commands, artifacts and triage: `testlab/README.md`.
  - `tests/run-all.sh` runs its unit tests (`testlab/tests/test_lab.py`) and loads every scenario.
  - Crowd checks for rpg-mmo-server#469: `spawn_overlap` (no fresh or respawned player starts
    within 0.5 units of another), `enemy_pursuit` (an enemy far from every player heads for the
    nearest one; settled-crowd speed relative to its target). `enemy_crowding` overlap is a failure
    where the scenario declares separation (S02, S05, S10). Concentration on one player is INFO
    unless a scenario sets `share_is_failure`, because it follows the nearest-player rule.
  - `render_jumps` classifies a jump as a server teleport when the client's own received stream
    shows the same step, and gives host stalls a 1 s tail window, so a respawn the server probe
    aliased is not counted against interpolation or prediction. A received step counts only when
    no entity could walk it in the server ticks between the two samples.
  - `enemy_pursuit` is judged on isolated enemies; crowd steps (separation, queueing) are reported.
    `inputs_consumed` leaves server respawns out of a move segment. Evidence minimums make sparse
    pursuit or spawn evidence INCONCLUSIVE.
  - `--player` accepts a build directory; sweep files are named by scenario id; the atomic JSON
    write retries while a player holds the file (Windows).
  - **Run provenance.** `run.json` records factory, server and client commits, the scratch server
    image id, the embedded Netcode commit (`VERIFY-PROVENANCE.txt`), player exe and managed-code
    hashes, scenario id, version and file hash, host load at start and end, start and end, and a
    sha256 manifest of the evidence files. Every evaluation appends a `provenance` assertion: a
    missing record, a missing field, a run id that is not the directory's, or evidence changed
    after the run is INCONCLUSIVE. Runs recorded before this change therefore re-grade
    INCONCLUSIVE instead of PASS. `results.json` names the run it analyses (`analysis` block);
    `analyze --out DIR` leaves the run directory untouched.
  - **Missing evidence is never PASS, for every check** (tested per check with absent and empty
    inputs). Fixed: `client_log_clean` passed with no player log, `snapshot_cadence` with no
    clients, `render_jumps` with a client's events missing, `players_online` and `redis` with
    zero clients.
  - **Cleanup.** `run`, `suite` and `sweep` stop the scratch stack when they finish, also on
    failure and Ctrl-C (`--keep-stack` keeps it). Ctrl-C stops the players, writes the run record
    and re-raises. Every docker action refuses a container outside `rpgs-*`, and a misconfigured
    `container_prefix` cannot widen the container filter to `rpg-*`.
  - **`leak-check <player>`** reports whether a built player contains TestLab code
    (`NDC.TestLab*` assembly, `CUVARA_TESTLAB`, TestLab type names) without building or running it.
  - **`analyze --delivery <run>`** (rpg-mmo-server#473): joins the server snapshot trace (C1,
    `--snapshot-trace` / `snapshot_trace: true` sets `GAMESERVER_SNAPSHOT_TRACE` and copies the
    file into `server/`) with the client trace (C2 `delivery.csv`, `render.csv`). It reports per
    client and 5-minute bucket the send and receive gaps, relative one-way delay, queue, drops,
    KCP retransmissions and send queue, and classifies every receive gap over 250 ms as
    SERVER_LATE, QUEUE, CLIENT, KCP, PATH or UNKNOWN and ALL-CLIENTS or SINGLE-CLIENT. It is
    diagnostic only.
  - `testlab/docs/COVERAGE.md`: readiness areas mapped to scenarios and checks, with the gaps.
  - **Factory-only coverage gaps closed (COVERAGE F1-F6).** New checks: `snapshot_order` (no
    backward or repeated world tick within a session), `enemy_bounds` (enemies inside the map
    file's bounds at the run's server commit), `enemy_budget` (live enemies within the budget
    the server reports), `render_freshness` (C2 snapshot age p99 within TargetDelay +
    MaxExtrapolation, 150 ms), `prediction_bound` (at most 6 hard snaps per client-minute,
    derived from the 2026-10-22 runs) and `server_config` (the scenario's `SIM_*` rates were in
    force). Each is INCONCLUSIVE on missing evidence. New scenarios S11 (resync after a
    game-server restart) and S12 (30/15 Hz tick rate). `snapshot_cadence` and
    `render_freshness` take `exclude_s` windows; `clients_in_world` takes `reentered_after_s`.
    S01-S10 gain `snapshot_order`, and `prediction_bound`/`enemy_budget` where they apply
    (versions bumped).
  - `build-client` writes a `netcode` block (embedded git HEAD or packages-lock hash) into
    `testlab-build.json`, so a build-client player's provenance names its Netcode commit.
  - **Client trace schema v2 and the client coverage hooks C1-C6** (client 299b6c8,
    `docs/TESTLAB.md`). `render_freshness` now grades the render clock that drew each frame
    (v2 `render_tick` / `clock_newest_tick`): p99 overrun past the newest consumed tick <=
    MaxExtrapolation (50 ms); v1 render.csv (empty `render_tick`) is INCONCLUSIVE. New checks
    `tick_adoption` (C1), `entity_lifecycle` (C3: no ghost after removal, reused ids drawn at
    their own spawn), `cross_client_convergence` (C4: same entity, same render tick, same place),
    `stall_recovery` (C2) and `graceful_leave` (C6); each INCONCLUSIVE without its hook's
    evidence. New scenarios S13 (client stall 500 ms and 2000 ms) and S08G (graceful leave);
    suite `readiness` (S11 S12 S13 S08G). Plan actions `stall`, `quit`, `reconnect`,
    `cast_at_point`, `cast_spam` are accepted; `clients_completed` takes `expected_outcomes`.
  - **`prediction_bound` grades only unexplained snaps.** Every snap is matched by world tick to
    a server respawn or teleport of the same player (/debug/entities); explained snaps are
    reported, the rest are graded at 4 per client-minute (fixed builds at most 2.0, pre-fix runs
    7.5 or more, derived from every stored run). It was 6 total snaps per client-minute, which
    counted correct respawn snaps as errors.
  - **Server hooks S1/S2/S4 (rpg-mmo-server #475).** Disruption `debug_kill` (POST /debug/kill,
    recorded with HTTP status and server tick in `disruptions.ndjson`; `requires_debug_kill`
    assertions are INCONCLUSIVE unless the kill was confirmed). Checks `debug_kill_respawn`,
    `input_rejections` (per-reason rejection deltas) and `cast_damage_bound` (refused casts do no
    damage; no hit beyond the projectile's reach; numbers read from content/abilities.json).
    `enemy_bounds` reads /status `map_bounds` first. Scenarios S14 (deterministic death and
    respawn) and S15 (combat negative path) join the `readiness` suite.
  - **Server image revision.** `--build-server` passes the server HEAD as `STACK_GIT_REVISION`
    (stack.sh stamps it into `org.opencontainers.image.revision`); provenance records the running
    image's label and is INCONCLUSIVE when it is missing or differs from the recorded server SHA.
    Server trees whose stack.sh predates the variable are recorded as `label unsupported`.
  - **Independent review R3 fixes.** Provenance hashes every evidence file (now including
    `disruptions.ndjson`) and checks each scenario's expected inventory: an omitted, unrecorded
    or changed file is INCONCLUSIVE. `analyze --delivery` fits each client's clock rate against
    the server's (the WSL VM clock runs about 7 % slow) and reports one-way delay as unavailable
    when the fit is poor. A run whose informational assertion would fail (S07/S07P memory) is
    PASS_WITH_WARNINGS (exit 4), never PASS; the report shows that and host load under
    "Qualified by". `testlab/docs/THRESHOLDS.md` (generated, kept current by a test) lists every
    limit with its source or "policy, unvalidated".
  - **Soak plan and classifier fixes (T06 findings).** S09 v4 repeats its 300 s movement and combat
    cycle for the whole `--duration` (`repeat_cycle_s`; earlier 1 h soaks were 5 min active, 55 min
    idle). `analyze --delivery`: a gap is ALL-CLIENTS when the other clients' gaps overlap in time
    on the server clock or in touching tick ranges; the KCP class also reads the 4 server rows after
    the late snapshot. On the 1 h soaks the clock fit stays poor (the WSL clock rate wanders
    1.073-1.090), so one-way delay is reported unavailable. Preflight fails fast when a server
    worktree has no `modules/nakama.so` and `--build-server` is not set.
  - **S08G analysis fixes (T34).** A client that left with `quit` writes `summary.json` after
    `Disconnect()`, with an empty user id; client user ids now fall back to the `in_world` event and
    run.json, so `graceful_leave` is judged instead of INCONCLUSIVE. `entity_lifecycle` no longer counts
    the sample of an entity's re-add frame (AOI re-entry) as a ghost of its earlier removal.
    `graceful_leave` names a dead_link session close (the polite disconnect frame never arrived).
  - `cross_client_convergence` skips pairs within 0.5 s of a server-side respawn or teleport of the
    compared entity (`teleport_window_s`): next to one, one client may already draw the new position.
    The final soak's maximum (18.56) was such a pair.
  - **Analysis memory bounded (T41).** A 1 h soak's analysis needed about 13 GB. Samples, events,
    inputs and server entity rows are now streamed from their files (`util.LazyNdjson`) instead of
    held as Python objects; trajectories and frames are float arrays; large value sets use
    `util.Distribution` (exact up to 1 M values, then 1e-6 bins); `cross_client_convergence` forms
    pairs per 60 s render-tick window; `entity_lifecycle` merges its windows with the sample stream
    (its quadratic next-event scan is gone). On a synthetic soak the peak drops from about 7x to
    2x the evidence size; results equal the pre-change analysis (frozen reference test).
  - **S13 stall catch-up rule (Lead decision).** On a client with a scripted stall, remote render
    jumps and remote divergence from the stall start through the frame after the frame whose dt
    contains the stall are not judged (the world moved while the process was frozen; one-frame
    binder drain lag); one local major correction per stall is allowed within 5 s, a second FAILs.
    Other clients and later frames are never excluded. COVERAGE.md statuses refreshed (T31 runs,
    hooks S1-S4 and the delivery trace done, graceful-leave fix upstream).
  - **Reverse scans stay bounded (review R5-1).** `reversed()` on a `util.LazyNdjson` read the whole
    file into a list; it now reads the file backwards in 64 KiB blocks (`util.iter_ndjson_reversed`,
    same rows and skips as the forward reader), so a last-match search (`_user_ids` on events,
    `_status_map_bounds`) holds one block and stops at the match. Server `status.ndjson` (~30 MB in a
    1 h soak) is streamed as well instead of held as a list.
  - **Session-aware delivery classes (T58).** `analyze --delivery` classifies a receive gap that spans
    a session change as RECONNECT (with the cause from player.log when known): a C1 `conn_id` change
    between its two snapshots, or a client `net_state` Ended / `reconnected` inside it. Joined by user id
    alone, the e26z post-reconnect gaps read as SERVER_LATE with retransmission deltas of -700..-1295.
    Bucket counter deltas (retransmissions, dropped) are summed per connection. entity_lifecycle and
    cross_client_convergence are unchanged: every e26z failure lies between a client's frame freeze and
    its reconnect (the backlog frame, and client 0's 31 s on a dead session), none after a session
    change, and the backlog-frame reuse is a real Netcode view defect (T57, Netcode 4520ccf). A test pins
    that an id added after `entities_reset` is not judged as a reuse.
  - **Predictor call trace (T56).** A scenario can turn on the client's Netcode predictor call trace per
    client (`"predictor_trace": true` in `client_defaults` or a `per_client` entry; plan `predictor_trace`;
    client d6c8839, Netcode >= 8986908). S13 (version 2) records it on client 0, the stalled client; the
    expected provenance inventory then requires `client-0/trace.ndjson`. New `testlab.py replay-trace <run>
    [--client N] [--out DIR]` (`lab/predtrace.py`) validates the trace (header and settings, frame markers in
    order, each `Reconcile` followed by its `ReconcileResult`, steering begin/end nesting, steering times) and
    lists the corrections the live predictor recorded per scripted stall. The exact replay stays with Netcode's
    `PredictorTraceReplayer`; the recipe is in testlab/README.md "Predictor call trace".
- `scripts/checks/netcode-headless.sh` finds the rpg-mmo-server holding the pinned Shared.GameLogic
  tag from a Netcode worktree too: `--server DIR`, else the Netcode dir's sibling, else
  `$RPG_FACTORY_WORKSPACE/rpg-mmo-server`; `--resolve-server` prints the choice
  (`tests/netcode-headless.test.sh`, in run-all).
- `netcode-headless.sh` fails when `dotnet test` fails or times out, whatever TRX it left
  (`NETCODE_HEADLESS_TIMEOUT`, default 900 s).
  - Paths given to the CLI in Git Bash form (`/c/...`) work with Windows Python. The README states
    which commands run in Git Bash and which also run in WSL, and that `build-client` regenerates
    the scene only with `--rebuild-scene`.
- `skills/measure/references/legs.md`: the testlab as the multi-client verification leg.
- **Parallel-work policy.** New `skills/factory-core/references/parallel-work.md` is the single policy for
  delegated work: the main session is the lead and integrator; one worktree per implementation task (Orca-managed
  or `isolation: "worktree"`, never a second clone); one Unity writer per client project; shared exclusive
  resources go to one task at a time and a task without one reports `NOT_RUN`; QA and review run in parallel on
  a recorded candidate commit; the lead re-verifies, integrates in dependency order and cleans up only its own
  worktrees, keeping task branches (`orca worktree rm` also deletes a merged checked-out branch, so it is only for
  disposable branches). Orca is the preferred coordinator (load `orca skills get orchestration`; never a decision gate for
  routine work) with Claude Code worktree agents as the fallback. Tags, releases, deploys and `human_gates` keep
  their rules; nothing new asks or blocks. factory-core `SKILL.md`, `git-safety.md` (rule 10 now points here,
  rule 5 names the lead's integration-branch merges), `report.md` (optional parallel-work ledger) and
  `.claude/CLAUDE.md` point to it without copying it.
- `tests/skills-lint.sh` checks the policy is linked, exists in one copy (by its signature phrases), contains no
  blocking wording (ask/prompt the user, wait for / get / require approval or confirmation, until the user,
  `permissionDecision`) and keeps the release and `human_gates` rules; `tests/parallel-policy.test.sh` proves those
  checks fail on a mutated plugin copy; `tests/orca-commands.test.sh` verifies every cited `orca` command against
  `orca --help` and every `--flag` cited with it against that command's `--help` (skipped when Orca is not
  installed, and in `--no-workspace` runs), including that `orca worktree rm` still deletes branches as the
  policy warns.
- `tests/skills-lint.sh` checks that a skill's `allowed-tools` covers every plugin script its `SKILL.md` or
  `references/` tell the agent to run (`${CLAUDE_PLUGIN_ROOT}/scripts/...` uses, and backticked bare script names in
  non-core skills; entry paths match as fnmatch patterns, a named interpreter must match the entry's);
  `tests/parallel-policy.test.sh` proves it fails on a mutated copy.

### Fixed

- Updated .NET game server skill citations to current `EcsWorld` definitions on server `origin/develop`.

- Enforced section citations for Markdown documentation in skills; line citations now fail the skill citation checker.
- **Task-scoped routing in the snapshot.** Without `--paths`, uncommitted changes are the user's baseline: the
  snapshot lists them with their modules but prints no Routing, `Next:`, gates or checks for them and says to route
  the task with `--paths <files the task will write>` (commits on a feature branch are still routed; JSON keeps the
  full resolution and adds `task_scope`). A module without skills prints an explicit `**Routing** no specialised
  lead - factory-core only; follow <CLAUDE.md>` line. An absolute `--paths` entry in a linked worktree of the repo
  maps to its repo-relative path; one in another repo or outside every repo gets a warning and is not routed as
  `<repo>.root` (exit 2 when no path is left). `--mode=plan`, `--lead=x` (any `--flag`) after `--paths` end the
  path list instead of being read as paths. `tests/routing.test.sh` covers each case on a throwaway workspace.
- **Runner timeout isolation.** Checks run in a Windows Job Object or process group with bounded cleanup verification; taskkill fallback verifies the captured process tree, and Git Bash is preferred on Windows while WSL bash receives validated workspace and repository environment values.

- Run wire parity and Netcode headless checks against the candidate checkout, report tested tree SHAs, and fail closed on unresolved trees or unsuccessful test hosts.
- Grade Netcode TRX results as successful only with a present Completed/Passed outcome, valid counters, executed tests, and zero failed, error, timeout, or aborted tests.
- Windows runner cleanup now treats inaccessible or otherwise unqueryable child processes as unknown and fails closed; TRX parser regression cases explicitly target their fixture checkout and assert the parser's diagnostic.
- Candidate check targets must be Git work-tree roots, preventing nested plain directories from inheriting a parent repository's SHA.
- Fingerprint dirty and untracked check outputs using a single stat's size, nanosecond mtime and mode (plus symlink target), avoiding reads of large untracked assets; pass Git Bash Windows paths as `C:/...` without requiring `cygpath` on Windows Python's PATH.
- Isolate each executed validation check's working-tree pollution, terminate its child process tree on timeout, and pass the resolved workspace and checkout through the check environment.
- The `unity-client-tech` `MainSessionDriver.Endpoint` citation now spans the whole adapter class (`MainSessionDriver.cs:237-364`); the old range began in `RunFlowAsync` and ended inside the class.
- **Windows lock retry budget for state files.** `fstate.read_json` and `write_text` retry a Windows sharing
  violation (`PermissionError`) for up to 2 s (backoff capped at 50 ms) instead of a fixed 8 / 5 attempts
  (~0.36 s / ~0.3 s), so a record held open under machine load no longer reads as missing (NOT_RUN) and a
  replace no longer fails; other platforms keep the short attempt count (`tests/session-state.test.sh`).
- Git and file guards: a linked worktree outside the workspace root (Orca worktrees, sibling dirs) whose main
  checkout lies in the workspace now gets that checkout's rules (tags, pushes, protected branches, secrets,
  generated paths), from its cwd or through `git -C`; before, every command there was silent. The worktree is
  found from its `.git` file (no extra git process); a main checkout outside the workspace stays silent.
- Git guard: `merge --ff-only` on a protected branch no longer warns (a fast-forward creates no commit), and
  `pull --rebase=false|no|off|0` (any case) is no longer treated as a rebase.
- `tests/skills-lint.sh`: the dev-tools and allowed-tools blocks fail closed - a crash of their Python check is a
  FAIL (it passed silently before), and skill files are read as UTF-8 (a non-ASCII reference crashed the check
  under a cp1252 locale). `tests/parallel-policy.test.sh` covers both. parallel-work.md says an
  `isolation: "worktree"` QA/review worker starts from the lead's HEAD and checks the candidate SHA first;
  the report template's dotnet row no longer asserts "0 failed".
- Skill `allowed-tools` now grant the scripts the skills run (netcode-client, pin-bump, server-ops, server-realtime,
  unity-package, wire-contract), so unattended runs no longer hit permission prompts.
- `git-safety.md` rule 5: PRs target the repo's default branch from `registry.json`, not always `develop`.
  `repos.md` and dotnet-gameserver describe the gameplay transport as KCP/UDP only (ADR-32). `report.md`'s template
  uses placeholders instead of asserting a `--status` result and example test counts. `parallel-work.md` section 6
  runs each QA and review worker in its own worktree at the candidate SHA. pin-chain.md and packages.md point to
  `pin-status.py` / `package-ready.py` instead of stale pin versions.
- **Truthful check evidence.** A check's identity scope now includes its own module's paths, so editing
  `backend/content/` makes a `content-loader-tests` PASS (run in `backend/gameserver-dotnet`) STALE; a record
  made under another scope is STALE (`check scope changed`), so pre-upgrade records re-grade once. `factory-status`
  grades evidence against the current registry definition (a changed `run` is STALE there too, like
  `run-checks --status`) and a record of a check no longer declared is STALE. Two modules sharing one command each
  get a record graded with their own definition and identity (both PASS right after the run). A check whose
  `needs` prerequisite did not PASS in this run (failed, skipped by `--only`, listed after it) is BLOCKED.
  `run-checks` exits 2 on an unknown `--tier`/`--only` name, a bad `--timeout`, a `--paths` entry outside the
  repo checkout and its linked worktrees (also `../` escapes and paths `factory-context.sh` rejects) and a path in
  another linked worktree of the repo (checks run in, and evidence describes, the checkout `run-checks` runs in:
  run it from that worktree), and prints `none registered` when no check is declared for the paths.
  `validation.md`, factory-core `SKILL.md` and the README describe the new `BLOCKED` meaning.

## [1.0.5] - 2026-10-22

Stability release after a full audit of 1.0.4 (hooks, session state, routing, install, release workflow). Hooks stay
advisory-only and never block; nothing asks for approval. Fixes: tag/push/destructive commands the guard missed
(git-bash `/c/` paths, shell blocks and functions, heredocs read by a shell, `gh --repo`), a missing or failing hook
script can no longer return Claude Code's blocking exit code, atomic and lossless session state and evidence under
concurrency, absolute `--paths` routing on Windows, stale-install detection, workspace worktrees in file-guard, and a
pre-tag `scripts/release-check.py`. Update the plugin (`claude plugin marketplace update rpg-factory && claude plugin
update rpg-factory@rpg-factory`) and start a new session. Evidence stored by 1.0.4 shows as NOT_RUN once (new
workspace key). No command-line or registry changes for users.

### Changed
- **Release policy wording matches practice.** The docs, skills, registry rule `no-tags`, snapshot header and guard
  advisories said agents never tag, while 1.0.4 was tagged and released by an agent on the user's explicit
  authorization. They now say: without explicit release authorization from the user in the current task, stop at
  READY_TO_TAG and the lead tags; with it, perform exactly the authorized merge, version, tag and release steps after
  the release checks pass on the tagged commit (never move, delete or reuse a tag). No behaviour change: the guard
  flags the same commands at the same advisory level, nothing blocks or asks. `run-all.sh` fails if the absolute
  "agents never tag" wording returns or a policy file drops the authorization rule.

### Fixed
- **Guard classification gaps.** `git-guard.py` stays advisory only (no permission decision, exit 0); these
  commands were missed or misread and now get the advisory they should:
  - Windows git-bash paths: `cd /c/...`, `git -C /c/...`, `/mnt/c/...` and such paths in the human-gate scan
    resolved to `C:\c\...` (no workspace, no advisory); they are mapped to drive paths first (`native_path`).
  - Shell reserved words hid git: `{ git tag v1; }`, `! git tag`, `if/then/else/elif`, `for/while/until ... do`,
    `f() { ...; }`, `function f { ... }`, PowerShell `if (...) { git tag v1 }` / `foreach (...) { ... }` (braces end
    a PowerShell command).
  - A heredoc read by a shell (`bash <<EOF`, `bash -s <<EOF`, `cat <<EOF | sh`) is analysed as commands; read by an
    interpreter (`python3 - <<PY`) and mentioning git/gh it is warn (opaque). Other heredocs (commit messages,
    `cat > file <<EOF`) stay data.
  - `gh --repo/-R/--hostname <x>` before the group or verb hid `release create`, `pr merge` and the `publish` gate.
  - Interpreter one-liners invoking `gh` (`python3 -c "...gh release create..."`, `node -e`) are warn like git.
  - Non-object JSON payloads (`[]`, `null`, `42`) crashed with a traceback (exit 1); stdin is read as UTF-8, so a
    non-ASCII cwd no longer breaks the workspace match on Windows.
  - `git tag --merged`, `--no-merged <c>`, `--no-contains <c>` and `--sort <full key>` / `--format '%(...)'` as
    separate words are listings (allow); a name after them, and the abbreviated `--sort -v:refname`, stay high.
  - Speed: read-only git subcommands (status, log, diff, ...) skip the per-repo git calls and the others are
    memoised per directory (30 x `git -C backend status`: ~1.36 s -> ~0.18 s on Windows); commands over 200 KB
    get one warn ("command too large to check") instead of minutes of parsing.
  - `factory-context.sh --mode <m>` run outside the workspace now records the mode (a stale read-only mode stayed),
    and the mode is only recorded when the script is actually run - `grep factory-context.sh --mode review` or
    `echo ... --mode plan` no longer switch it.
  - Wording: the module and `classify_gh` docstrings describe advisory levels high/warn, not deny/ask decisions.
- **Session state and evidence robustness.** Hooks stay advisory-only and never block; tests in
  `session-state.test.sh`, `run-checks.test.sh` and `factory-status.test.sh` cover each fix.
  - Evidence records and run records are written atomically (`fstate.write_json`, readers retry the Windows
    replace window); log and run-record names carry a pid + random suffix, so parallel or same-second runs never
    share or truncate a file. Only the newest 20 logs per check are kept (never the one the latest record names).
  - Valid JSON of the wrong shape in the evidence dir (`{"identity":"x"}`, `[1]`, no `state`) is treated as no
    evidence (NOT_RUN) instead of crashing `run-checks.py --status` and `factory-status.py`.
  - `run-checks.py --dry-run` writes nothing (no run record).
  - The auto-correction of an early tech skill to factory-core happens once per session even under parallel Skill
    calls (claimed by an exclusive `CORRECTED` file; the other calls get the lead-missing advisory).
  - The Skill hook's logs are one file per event (`SKILLS.d/`, `ADVISORIES.d/`): parallel appends lost lines on
    Windows. Legacy `SKILLS` / `ADVISORIES` files are still read. Read them with
    `factory_session.py --skills <session-id>` / `--advisories <session-id>` (used by git-guard.test.sh and dogfood.sh).
  - `MODE` is replaced atomically (no torn reads). A mode is recorded only when the command really runs
    `factory-context.sh` / `context.py` (`grep factory-context.sh --mode review` or `echo ...` no longer set it), and
    "do not implement" alone in Skill arguments is no longer a plan-mode declaration.
  - The hook prints its advisory / correction before logging; an unwritable log loses nothing the session sees,
    and with no usable session dir it advises without correcting.
  - Session ids go through one helper, `fstate.session_key()`: plain ids are unchanged, anything else (`..`, `.`,
    over 100 characters, characters a substitution would collide) becomes `s-<sha1>`.
  - A bare registry skill name (`go-backend` without `rpg-factory:`) is recorded and gated like the prefixed name.
  - `fstate.scratch()` skips a candidate whose `rpg-factory/` cannot be created; `persistent()` falls back to the
    platform temp dir (absolute on Windows too).
  - The evidence workspace key is the case-folded real path, and `run-checks.py` and `factory-status.py` resolve
    `RPG_FACTORY_WORKSPACE` the same way. Evidence stored under the old key shows as NOT_RUN once; rerun the checks.
- **Routing, install and docs.**
  - `factory-context.sh --paths` with an absolute (`C:\`, `C:/`, git-bash `/c/`, WSL `/mnt/c/`) or glob path
    routed nowhere on Windows (`relpath` returned backslashes, lead null). Paths are normalised to repo-relative
    forward slashes; another drive no longer raises. New routing scenarios (absolute forms, glob).
  - A missing hook script made python exit 2, Claude Code's blocking code. Every `hooks.json` command now ends
    with `; exit 0` (bash and PowerShell); stdout still passes through. run-all checks the wiring and runs each
    command against a missing and an exit-2 script.
  - `install-status.py` reported CURRENT for an old cache copy on Windows (backslash `CLAUDE_PLUGIN_ROOT` missed
    the `/.claude/plugins/cache/` test) and whenever the runtime version differed from the source; both are now
    RESTART_REQUIRED. `--session` never tracebacks on malformed `installed_plugins.json` /
    `known_marketplaces.json` and always exits 0. New informational note (doctor, `--json` `notes`) when the
    source HEAD is not the commit of tag `v<VERSION>` (`source 1.0.4 + N commits past v1.0.4`); no state change.
  - `file-guard.py`: linked worktrees of a workspace repo (`.wt-client-cleanup/`) get that repo's rules (via the
    git common dir); paths outside the workspace get no advisory even with `RPG_FACTORY_WORKSPACE` set; the mode
    advisory command is quoted with forward slashes; secret names match case-insensitively (`.ENV`).
  - `tests/dogfood.sh` looks for the session's `ADVISORIES` / `MODE` under both `fstate.scratch()` and
    `persistent()/tmp` (headless hooks on Windows Python 3.14 fall back to the latter).
  - Agent-facing wording said the hooks enforce or deny (snapshot mode line, `tag (deny)` in Human gates, pin-bump
    "denied by the guard", `.claude/CLAUDE.md`); it now says advisory (`tag (high)`), pin-bump names the explicit
    release authorization, README marks the pre-1.0.3 "denied" note historical and states the Windows scratch
    root, and the `--mode` / path forms are documented in the usage headers. run-all fails if
    `denied by the guard`, `hooks enforce` or `(deny)` returns in agent-facing text.
  - New `scripts/release-check.py` (read-only) gates a release before the tag (versions agree, CHANGELOG section,
    empty `[Unreleased]`, tag absent locally and on origin, HEAD == origin/main, clean tree; `--notes` prints the
    release notes) and verifies it afterwards (`--verify-tag`: annotated, `rpg-factory X.Y.Z`, at HEAD, VERSION).
    `tests/release-check.test.sh` (throwaway repo, local bare origin) runs in run-all; the order is in
    `.claude/CLAUDE.md` "Releases".

## [1.0.4] - 2026-10-22

Fix: tech skills stay behind their lead skills under the advisory-only hooks of 1.0.3, still without blocking or
asking. A tech skill requested before factory-core loads factory-core instead (auto-corrected); one requested
before its lead runs with an advisory. Update the plugin (`claude plugin marketplace update rpg-factory && claude
plugin update rpg-factory@rpg-factory`) and start a new session. No command-line or registry changes.

### Fixed
- **Skill order under advisory-only hooks (1.0.3 dogfood regression, `tech-go` and `tech-dots`).** With the
  Skill hook advisory-only, a model could load a tech skill before its lead; dogfood reported it as a failure
  and nothing showed whether the session corrected itself. The hook still never blocks or asks:
  - a tech skill requested **before factory-core** is auto-corrected: the call loads `rpg-factory:factory-core`
    instead (`updatedInput`; Claude Code honours it for the Skill tool - verified in a headless session, not
    documented for Skill), with an advisory naming the route command and the leads. Once per session (factory-core
    is then recorded), so it cannot repeat or loop. If a Claude Code version ignores `updatedInput`, the tech skill
    loads and the advisory still applies;
  - requested **after factory-core but before its lead**, it runs with an actionable advisory ("this call
    continues", the route command, the leads). No auto-correction there: two to four leads use each tech skill and
    only routing knows which applies.
  - every advisory is logged to the session's `ADVISORIES` file, and `SKILLS` records what actually loaded.
  - `tests/dogfood.sh` now grades what loaded (the "Launching skill" results, so an auto-corrected call counts as
    factory-core) and passes a tech-first session only with evidence: the hook's advisory for it, one of its leads
    loading afterwards, and a finished session. New scenario `tech-first` forces the auto-correction. The mode check
    reads the real session state path (`fstate.scratch()`, not `/tmp/rpg-factory`).
  - regression cases in `git-guard.test.sh` (early go-backend, early unity-dots, normal order, no second
    auto-correction, never a permission decision, the hook always exits 0) and `session-state.test.sh`.
- The README "Version" line still said 1.0.0 through 1.0.1-1.0.3; `run-all.sh`'s version check now covers it
  (VERSION == plugin.json == marketplace == CHANGELOG section == README).

## [1.0.3] - 2026-10-22

Hotfix: the hooks never ask for confirmation and never block; every former ask/deny rule reaches the agent
as an advisory. Update the plugin (`claude plugin marketplace update rpg-factory && claude plugin update
rpg-factory@rpg-factory`) and start a new session. Also ships the citation drift guard (PR #6, new optional
registry field `skills.<s>.cite_roots`) and the skill authoring workflow (PR #9). No command-line changes.

### Added
- **Skill authoring workflow.** Adding a skill meant about 25 hand edits across the registry, skills,
  tests, docs and evals, and several lists had already gone stale (unity-dots and netcode-client were missing
  from the factory-core tech list, the README diagram and tech table, and dogfood; go-backend and
  dotnet-gameserver had no eval grader).
  - `scripts/new-skill.py` scaffolds a lead or tech skill: `SKILL.md` with every section skills-lint
    requires and `SCAFFOLD:` markers, plus the registry entry (order after the existing skills of its kind,
    so it never outranks one in routing ties; module ownership or contract driver; `dev_tools.used_by`;
    `cite_roots`). It refuses anything it cannot validate and rewrites `registry.json` only when a JSON
    round trip reproduces it byte for byte.
  - `scripts/skill-touchpoints.py` (read-only, run by `skills-lint.sh --all`) checks that every skill is
    in the factory-core Skills section, the skill-contract diagram, the README diagram and tables,
    `.claude/CLAUDE.md` (names and counts), the plugin manifests' lead count, a routing scenario, a
    dogfood scenario and an eval grader - and that no `SCAFFOLD:` marker is left.
  - Repo-local skill `.claude/skills/skill-author/` (not a plugin skill): the order of work from the
    learning-loop gate to a green run-all.
  - The stale places were fixed; new dogfood scenarios `tech-dots`, `tech-netcode` and evals
    `go-single-test`, `dotnet-single-test`. The routing test's tech list and the Skill-hook test now come
    from the registry, so a new tech skill needs no edit there. `tests/new-skill.test.sh` (22 cases).
- **Citation drift guard (`scripts/checks/skill-citations.py`).** Skills cite product code by
  `path:line`; nothing checked those lines, and a smoke test after 1.0.0 found 9 of 12 sampled server
  citations pointing at the wrong code (e.g. `WriteLoopAsync` cited at `Connection.cs:841`, now 1019). The
  checker reads every line citation in `SKILL.md` and `references/*.md` (full paths, ranges, lists, bare
  `:N` continuations, bare basenames, `dots:`/`client:` and repo-name prefixes) and resolves it at each
  repo's integration branch (`origin/<default_branch>`, `--ref repo=REF` to override) - never the working
  tree. Each line citation needs an **anchor**, the symbol it shows written in backticks before it; the
  anchor must occur within the cited lines +/- 3, else `drift` (with `--suggest`, the corrected line).
  Lines past the end, missing or ambiguous files and line citations outside backticks fail too; a missing
  repo is SKIP. New registry field `skills.<s>.cite_roots` (schema + `check-registry.sh`) says where a
  skill's paths resolve. `skills-lint.sh` runs the repo-free part (`--offline`: backticked and anchored),
  `run-all.sh` the fixture suite `tests/skill-citations.test.sh` and the live check against the workspace.
  The rule is in `skill-contract.md` ("Line citations are checked against the code").

- `check-registry.sh` rejects duplicate keys in `registry.json`: they are valid JSON and jq and Python
  silently keep the last one (a duplicated `cite_roots` hid that another skill had none).

### Changed
- **Hooks are advisory only: they never ask the user and never block the agent.** Agents using the plugin
  still stopped for a human Yes/No: every guard rule returned a `permissionDecision` - `ask` (destructive git,
  any push, rebase, stash, human gates, file-guard rules) shows a confirmation prompt only a person can answer,
  and `deny` (tags and GitHub Releases, `gh repo delete/archive`, read-only execution modes, a tech skill before
  its lead) blocked the call. Now `git-guard.py`, `file-guard.py` and `factory_session.py --skill` never emit a
  `permissionDecision`. A match is returned as `additionalContext`
  `rpg-factory advisory (high|warn): <rule>` - `high` for the former deny class, `warn` for the former ask
  class - and the tool call proceeds through Claude Code's normal permission flow (the user's own settings
  are untouched). The classifiers and rule texts are unchanged; the policy in `git-safety.md` stays as
  guidance for the agent.
- Tests read the advisory level (`high` / `warn` / `allow`) instead of a decision, and every test command
  fails if any hook output contains `permissionDecision`. `tests/session-state.test.sh` adds direct probes
  (rebase, force push, tag, `gh repo delete`, `reset --hard`, multi-client, `kubectl`, a tech skill before its
  lead). `installed-safety.sh` still executes only commands with no advisory.
- `skill-contract.md` "New skill" names every required registry field (`order`, `used_by`, `cite_roots`).

### Fixed
- The skills' line citations, refreshed against the integration branches: drifted lines moved, every
  citation anchored, claims that no longer hold corrected.

## [1.0.2] - 2026-10-21

Fix: read-only inspection of a gated script (`sed -n`, `cat`, `grep`, `head`) no longer asks for a human
gate. Update the plugin (`claude plugin marketplace update rpg-factory && claude plugin update
rpg-factory@rpg-factory`) and start a new session. No command-line changes; the registry gains the optional
`human_gates[].read_only_exempt` field.

### Fixed
- **Human gates no longer ask for read-only inspection of a gated script.** The gate regexes match script
  names anywhere in a command, so `sed -n 300,340p Tools/verify-multiclient.sh` asked under `multi-client`
  exactly like running the script (same for `cat bench.sh`, `grep x backup.sh`, `head toggle-packages.sh`).
  New registry field `human_gates[].read_only_exempt` (schema): the git guard skips such a gate when the
  whole command is read-only (`factory_session.is_read_only`, the classifier the execution modes use). Set
  on every gate with a `match` except `secrets`, whose point is reading. Running, editing (`sed -i`),
  redirecting, or piping a gated script into a shell still asks.
- `is_read_only` accepts print-only `sed` (`N,Mp`, `/re/p`, `Nq`, with `-n`/`-e`/`-E`); `-i`, `-f`, the
  `e` and `w` commands, `s///` and multi-command scripts stay non-read-only. A read-only mode therefore
  allows `sed -n 10,40p file`.

## [1.0.1] - 2026-10-21

Hotfix: the tripwire and its workspace latch are removed. Update the plugin (`claude plugin marketplace
update rpg-factory && claude plugin update rpg-factory@rpg-factory`) and start a new session: hooks bind at
session start, so a running session keeps the old hooks until it is restarted. No registry schema or
command-line changes.

### Changed
- The execution-mode and tech-skill-order logic moved from `scripts/tripwire.py` to
  `scripts/factory_session.py` (Skill hook: `factory_session.py --skill`). Behaviour is unchanged.

### Removed
- **The tripwire and its latch, on purpose.** `tripwire.py` snapshotted every workspace repo around each
  non-read-only Bash/PowerShell call. Any ref or baseline-file change in that window, whoever made it,
  raised a STOP and latched the whole workspace for every session until the user ran `tripwire.py --ack`.
  In practice the Unity Editor saving `ProjectSettings/ProjectSettings.asset` latched it within minutes,
  during read-only commands, and blocked autonomous work in every session. Removed with it:
  - the SessionStart baseline scan, the `--pre` PreToolUse hook and the PostToolUse /
    PostToolUseFailure `--post` hooks;
  - the latch deny in `git-guard.py` (`latch_hits`) and `file-guard.py`, and the guard rule that denied
    `tripwire.py --ack` to the agent (`ack_hits`);
  - the file guard's "already dirty when the session started" ask, which read the tripwire baseline;
  - `fstate` latch, audit and activity paths and `ack_command()`; the doctor "Tripwire latches" section;
  - the STOP, ack and recovery instructions in `factory-core`, `git-safety.md`, `report.md` and the
    doctor command;
  - `tests/tripwire.test.sh`.

  State files left by older versions (`latch/`, `audit/`, `activity/` under the persistent state root, a
  session `LATCH`) are no longer read and can be deleted. `tests/session-state.test.sh` (new) checks that
  stale latch files block nothing (`git fetch --tags`, commits, writes), that no hook or script reads them,
  and keeps the state-path checks from the old suite. The git guard (tag deny, destructive-git asks, human
  gates), the file guard's other rules and the execution modes are unchanged.

## [1.0.0] - 2026-10-20

First stable release. Supported environments: Linux, WSL and Windows (Git for Windows bash with native
Windows Python). No registry schema, hook or command-line changes are required of users:
update the plugin (`claude plugin marketplace update rpg-factory && claude plugin update
rpg-factory@rpg-factory`) and restart the session. Legacy single-file latches from 0.5.0 and earlier are
still read and migrated on `--ack`.

### Added
- **Game rules live only in Shared.GameLogic (ADR-10).** Until now the rule existed only in the
  client's stale `unity-netcode` agent. Factory said nothing when a client or package change
  reimplemented movement, combat or validation logic that the server must agree with. New module rules
  cover `client.scripts`, `netcode.runtime` and `unitydots.runtime`: never copy a game rule. Stop the leg
  and hand the rule to `server-realtime`, then to `pin-bump`. A new rule on `server.gameserver-dotnet`
  says that logic the client must reproduce goes into `Shared.GameLogic`, not only into `GameServer/`.
  `client-integration` has a new workflow step and a new hand-off row, and `server-realtime` step 2 names
  the placement. `tests/routing.test.sh` asserts that each of the four snapshots carries the rule.
- **Tech skill `unity-dots`** (Entities/Burst/Jobs in UnityDots and the client): the ECS-vs-classic
  decision (ECS for many homogeneous per-frame entities; services, UI and request/response state stay
  VContainer + UI Toolkit), the group tree and bootstrap install, `SystemOrderVerifier`, the package ECB
  singleton, the measured `ParallelScheduling` thresholds, archetype-stable spawning, sync points,
  allocators, change filters and ECS tests, every claim cited. References `dots-patterns.md` and
  `ecs-review.md` (the review checklist). Used by unity-package, client-integration and measure.
- **Tech skill `netcode-client`** (com.cuvara.netcode on the client): TCP gateway hop vs KCP-only
  gameplay and its PlayerLoop pump, KcpCrypto (CRC, no integrity) vs the sealed session, codecs,
  snapshot interning and merge, the interpolation clock, movement prediction and reconciliation with
  clock steering, reconnect policy, per-packet allocations, the headless suite. Replaces the client's
  stale `unity-netcode` agent. Used by unity-package, wire-contract, client-integration and measure.
- `unity-client-tech` reference `ui-toolkit.md`: View/ViewModel/Presenter, one-way binding, the
  package list adapters and virtualization, screen flow and subscription lifecycle, the two ways game
  state reaches UI, VContainer scopes and lifetimes. ECS idioms moved to `unity-dots`.
- `measure` reference `client-profiling.md` (markers, Performance Testing, MCP `profiler-*` as point
  samples, no budget without a baseline) and `legs.md` sections for server profiling, the seeded
  network-adversity suites and soak (NOT_AVAILABLE until a harness exists).
- `server-realtime` reference `gameplay-systems.md`: where combat, abilities, statuses, inventory,
  loot and content live, the authority checklist for a new input or command, SGL determinism, and the
  known structural debt.
- **Fast check `sgl-determinism`** (`scripts/checks/sgl-determinism.py`, module
  `server.shared-gamelogic`): fails on any `Math`/`MathF` transcendental in Shared.GameLogic (ADR-10),
  ignoring comments and strings. Fixture tests in `run-all.sh`.
- Registry facts `entities-version`, `burst-version`, `collections-version`, `unity-physics-version`,
  `vcontainer-version`, `unitask-version`, `perf-testing-version`; dev tool `dotnet-diagnostics`
  (`dotnet-counters` / `dotnet-trace`, optional, fallback the server's OTel metrics).
- Evals `dots-spawn-system`, `prediction-reconcile-bug`, `claim-faster-frame`, `inventory-list-screen`,
  `new-command-authority`, `ecs-or-service`; routing scenarios for the new tech skills.
- **CI.** `.github/workflows/tests.yml` runs `tests/run-all.sh --no-workspace --no-claude` on every pull
  request and push to `main` (read-only token, pinned actions, log artifact, FAIL/SKIP summary). The
  runner has no RPG MMO workspace, so workspace checks show as SKIP there; `tests/run-all.sh` with the
  workspace is still required locally before a release.
- **Stash audit.** A visible `git stash` (the approved path) is appended to `audit/<workspace>.jsonl`
  with session, tool call id, command and the stash SHA before and after. It does not latch.

### Changed
- **A tech skill waits for its lead (Skill hook).** The release-gate dogfood `tech-go` failed 4/4 runs: asked
  how to run one gateway test, the model invoked `go-backend` right after `factory-core`, before routing and
  before `server-services`, so the answer skipped the lead's rules and gates. `tripwire.py --skill` now records
  each Factory skill a session runs and denies a `kind: tech` skill until one of its registry `used_by` skills
  ran, with a message naming the route command and those leads; it fails open without a registry. The
  `go-backend` description now has the same "how it works / not for scope" form as the other tech skills.
  `tests/dogfood.sh` counts only Skill calls that ran (a denied call is not an invocation); 12 cases in
  `git-guard.test.sh`.
- **`routing.tech` lists a tech skill only when the snapshot's repo is in its `repos`.** A measure run
  on the server no longer suggests `unity-dots`/`netcode-client`, and a client `Tools/` change no longer
  suggests `dotnet-gameserver` (`scripts/lib/resolve.jq`, skill-contract "Tech skills").
- factory-core step 11 (Review) applies the lead's checklist and the review file of every
  `routing.tech` skill after `/code-review`; the report template gains **Review** and **Lessons**.
- Skill contract: a **learning loop** (a verified failure lands in exactly one of: regression test,
  cited Pitfall, `known_issues`, `facts[]`), version-specific API advice names its fact, and every tech
  skill Pitfall cites a file or issue (`skills-lint.sh` enforces it).
- `known_issues` for the stale client/server CLAUDE.md text and the `unity-netcode` agent name the
  product-repo branches that fix them; remove each entry when its branch reaches the default branch.
- **Tripwire events instead of one latch file.** Each incident is `latch/<workspace>/<event-id>.json` with
  the command, session, tool call id, ref values before and after, and recovery hints (for a dropped
  stash: its SHA and `git stash apply <sha>`). A second incident no longer overwrites the first. `--ack`
  archives events to `acked/` (kept 30 days) instead of deleting them; `--ack <event-id>` acknowledges one,
  and an event created while an ack runs stays open. The latch stays global per workspace. A legacy
  `latch/<workspace>.json` still blocks and is migrated into `acked/` on ack.
- `--status` lists open events with ref values, recovery hints, recent audited stash operations and the
  exact ack command.
- While latched, read-only investigation is allowed: `git reflog` (not `expire`/`delete`/`drop`/`write`,
  which rewrite the history the recovery hints point at), `git stash show` and `git branch --list <pattern>`.
- Snapshots of calls without a `tool_use_id` are keyed by the command, so parallel calls do not share one.
  A second legacy latch is archived next to the first instead of overwriting it.
- git-safety: never stash/reset/clean to get a clean tree (export HEAD instead), never assume a stash is
  yours, one mutating command per worktree, and the recovery procedure after a STOP.

### Fixed
- **Windows (git-bash + native Windows Python) is a supported environment.** On Windows `tests/run-all.sh`
  failed 12 checks before any Factory change. Causes and fixes:
  - `jq -r` writes CRLF there, so `$(jq -r ...)` loops kept a carriage return (`skills/foo<CR>/SKILL.md` does
    not exist): 10 skills-lint failures. New `scripts/lib/compat.sh` (sourced by every test suite and
    `check-registry.sh`) strips it on MSYS/MINGW/CYGWIN only, and adds `mktemp_win`, `is_abs`, `fwd`,
    `path_entry` and `dir_readonly`/`dir_writable` (an ACL, since `chmod 555` does nothing on NTFS).
  - Test scripts passed MSYS paths (`/c/...`, `/tmp/...`) to native Python, which cannot resolve them
    (`No module named 'fstate'`, fixture workspaces never found). `ROOT` now comes from `pwd -W` and temp dirs
    from `mktemp_win` (`C:/...`). `install-status.test.sh` also sets `USERPROFILE`: Windows Python ignores `HOME`.
  - Tests compared native Python paths (`C:\x`) as strings with bash paths (`C:/x`); they now normalise.
  - **Output encoding.** Python entry points wrote cp1252 into pipes (the snapshot showed `?` for `·`,
    `pin-plan.py` crashed on `→`), and 16 `subprocess` calls decoded git and jq output as cp1252. Every
    entry point now writes UTF-8 and every `text=True` call decodes UTF-8 (`errors="replace"`).
  - **Tool lookup ignored `PATHEXT`.** `context.which` and `devtools.which` looked for `python3`, not
    `python3.exe`, so the snapshot said `python3 MISSING` and listed every Python-based fast check as MISSING
    (not run) on Windows. Both now try the `PATHEXT` extensions.
  - **Every check that calls a Factory script failed on Windows.** `{plugin_root}` was substituted as
    `C:\...\rpg-factory`, and `run-checks.py` runs each check through `bash -c`, which drops the backslashes
    (`can't open file '...WorkspacesUnityIndierpg-factory\scripts\checks\sgl-determinism.py'`). It is
    substituted with forward slashes; `run-checks.test.sh` runs a `{plugin_root}` check with a backslash root.
    The guard's mode denial printed the same broken form (`bash C:/x\scripts\factory-context.sh`); it now
    prints a quoted forward-slash path (`git-guard.test.sh` checks it with a backslash root).
  - Registry fact `netcode-vendored-protobuf` probed with `strings`, which git-bash lacks; the probe is
    Python now (same value, 3.29.3). `ci-integration-on-pull-request` opens `ci.yml` as UTF-8.
- **`netcode-headless.sh` compiled nothing since Netcode's prediction tests need Shared.GameLogic.** The temp
  copy had no sibling `rpg-mmo-server`, so `Vec2`/`MapBounds` were missing and no `.trx` was produced. The check
  now does what Netcode CI does: Shared.GameLogic at the tag `package.json` pins (`x-manualDependencies`), taken
  with `git archive` from the workspace server repo into the temp dir, passed as `-p:SglDir` (352/352 run).
  The path is converted for Windows `dotnet.exe`: `cygpath -m` in git-bash, `wslpath -m` in WSL.
- **`package-ready.py` crashed in WSL and read a failed `git status` as a clean tree.** Over `/mnt/c` a cold
  index made `git status` exceed the 30 s timeout (traceback, no verdict). git calls now allow 120 s; a git
  timeout or a failing `git status` exits 2 with "readiness unknown" instead of continuing as if the tree were
  clean (`run-all.sh` covers the non-repo case).
- **Per-project MCP servers were never found on Windows.** `~/.claude.json` keys projects as `C:/x/y`; the
  probe looked up `C:\x\y`, so a project-scoped server such as `ai-game-developer` showed as not configured.
  Keys are compared normalised.
- `run-all.sh`: when live `pin-status` fails and the client's pin files hold uncommitted user changes (the
  local `file:` toggle), the committed HEAD is verified through a read-only export and the live check is
  reported as SKIP with that result, never as PASS. New `tests/compat.test.sh` covers the helpers, UTF-8
  output under a cp1252 stdout, the `PATHEXT` lookup and (by AST) that every `text=True` call decodes UTF-8.
  README has a Windows section with requirements and troubleshooting. A clean tree that fails still fails. `py_compile` now
  covers `scripts/lib/*.py`, reads UTF-8 and treats `SyntaxWarning` as an error.
- `unity-client-tech` cited the client `CLAUDE.md` by line numbers, which had drifted by about 15 lines.
  The citations now use section names.
- **Tripwire false STOPs across sessions.** The pre-command snapshot was one `pre.json` per session,
  consumed by whichever PostToolUse came next. A call denied by the guard (PreToolUse ran, PostToolUse
  never does) left its snapshot behind, and the next read-only command (`tripwire.py --status`) compared
  against it and was blamed for every ref another session had changed in between. Parallel calls of one
  session overwrote each other's snapshot. Snapshots are now per tool call (`pre-<tool_use_id>.json`),
  read only by the same call, written atomically, and pruned after 2 h when a call never completes.
  Without a `tool_use_id`, a snapshot of a different command is discarded.
- **Concurrent sessions.** A ref change is explained when another session's (or a parallel call's)
  completed command saw that same ref reach that same value while its own visible git ran in that repo,
  and its subcommands could make that change: `commit`/`merge`/`reset`/... move only the branch it had
  checked out, `branch`/`switch`/`checkout -b` create branches, `fetch`/`push` move remote-tracking refs,
  `stash` moves `refs/stash`. A read-only `git log`, a different ref, a tag or an unfinished call never
  explains anything, so a hidden reset of `develop` still trips while another session commits elsewhere.
- **Failing commands were never checked.** A Bash call that exits non-zero fires `PostToolUseFailure`,
  not `PostToolUse`; the tripwire now runs `--post` on both (`hooks.json`).
- **A worktree ref change was reported twice** (once per checkout sharing the refs); it is now reported
  once, under the worktree the command ran in.
- Cache writes that fail (Windows: `os.replace` onto a file another hook has open) are retried, never
  leave temp files, and never cost the comparison.
- **The printed ack command did not work.** `os.path.join` produced `C:/.../rpg-factory\scripts\tripwire.py`;
  bash dropped the backslashes and the user's ack silently failed. Every message (STOP, guard denials,
  file guard, SessionStart, doctor) now prints `fstate.ack_command()`: quoted, forward slashes.
- **`--ack` reported success it had not checked** and always exited 0. It now re-reads the state and
  prints `latch is now CLEAR` (exit 0) or `still LATCHED: <ids>` / `NOT cleared: <reason>` (exit 1;
  2 = invalid id). Repeating it is safe; unknown ids are reported.

### Security
- The guard now denies `tripwire.py --ack` to the agent at all times, not only while latched, so an agent
  cannot dismiss an incident another session raised a moment earlier. It matches any Python invocation of
  the script (options before it, `py -3`, `python -c ... run_path`, the path behind a variable) and no
  longer denies `grep -- --ack tripwire.py`.
- **The git guard ignored a workspace when `RPG_FACTORY_WORKSPACE` named another one.** The env root was tried
  before the cwd, so a second checkout of the workspace (or a `cd` into it) counted as "outside the workspace"
  and `git tag`, `push --tags` and `reset --hard` there passed without a decision. The nearest workspace above
  the cwd now wins and the env root is the fallback; after a `cd` the new directory's workspace applies.
- **`git -C <workspace repo> ...` from outside the workspace was not checked** when `RPG_FACTORY_WORKSPACE`
  was unset (`git -C .../rpg-mmo-server tag v1` from another directory was allowed). The workspace is now
  resolved from the directory git works in. Cases in `git-guard.test.sh` and `installed-safety.sh`.
- **The guard went silent on Windows path and encoding differences.** It compared paths as strings, so a
  payload cwd `C:/ws/x` did not match the workspace found as `C:\ws` and every command there was skipped; and a
  non-ASCII branch name (a UTF-8 byte cp1252 cannot decode) raised inside the guard, which counts as "no
  opinion". Paths are compared normalised and git output is decoded as UTF-8. New `git-guard.test.sh` cases
  cover both, the env-root case and `cd` between workspaces.

## [0.5.0] - 2026-10-01

### Security
- **Unity batch-mode test runs were ungated.** Factory treats Unity tests as external
  (HUMAN_REQUIRED), but the new tech skill and the client's Unity MCP reference offered a batchmode
  `-runTests` run as the agent's fallback when the Editor is closed. Nothing gated it, and the run opens
  the user's project, which can rewrite `packages-lock.json` and settings and triggers a reimport. The
  `unity-batch` human gate now also matches `-runTests` and the `_SampleBuild` build entries
  (`PlayClientBuilder`, `SampleBuilder`), which the remap had brought under that gate without its
  regex. The skills now hand the user the batchmode command instead of running it.

### Added
- **Dev tools per skill.** New registry `dev_tools[]` records the MCP servers, plugins and binaries
  the skills use: `unity-mcp`, `lsp-go`, `lsp-csharp`, `pg-aiguide`, `context-mode`, `codex`,
  `dotnet`, `go`, `protoc` and `docker`. Each entry has `probes`, `used_by` skills, `required` and a
  `fallback`. `scripts/lib/devtools.py` probes them: PATH, registry tools, TCP services, MCP server
  names (from workspace/repo `.mcp.json` and `~/.claude.json`) and enabled plugins. Config files are
  parsed in memory, but only server and plugin names leave the module. Env, headers and URLs are
  never returned, printed or stored.
- The snapshot prints a **Services** line and, per repo, **Tools for this change** (OK / DOWN /
  MISSING, with the fallback) for the routed skills. `/rpg-factory:doctor` has a **Dev tools**
  section that also lists skills missing a required tool.
- `check-registry.sh` and the schema validate `dev_tools`: fields, probe syntax, known tools,
  services and skills, and a fallback for every tool. They also accept the new skill kind
  `tech`, which needs `used_by` (repo or cross-repo skills) and must not own a module or contract.
  Known issues `no-csharp-lsp`,
  `golangci-lint-missing` and `gameserver-claude-stale` were added, and `client-claude-stale` was
  extended.
- Tests:
  - `tests/devtools.test.sh` adds scenarios over the real registry in a controlled environment: all
    tools OK; Unity Editor closed (`unity-mcp` DOWN, not MISSING or OK); no C# LSP (`lsp-csharp`
    MISSING with its fallback, doctor still exits 0); a malformed config with a planted secret
    surfaces no content or traceback.
  - `tests/facts.test.sh` proves a stale registry value is caught by re-probing the repo.
  - `tests/routing.test.sh` checks that `--lead <tech skill>` is rejected.
  - `tests/dogfood.sh` adds `tech-dotnet`, `tech-go` and `tech-unity`: real sessions must invoke the
    repo skill and its tech skill, and apply the reported tool fallback.
- `tests/devtools.test.sh` covers the probes, the snapshot, doctor, planted secrets that must never
  be printed, and malformed registry entries.
- **Tech skills** (new skill kind `tech`) explain how a technology works in this workspace. Repo
  skills keep where a change goes and which rules apply. Tech skills own no module, so they are never
  lead, leg or follow-up. `resolve.jq` emits `routing.tech`: the tech skills used by a working skill
  (lead, co-lead or leg). The snapshot prints it in the routing line and the Next hint.
  - `dotnet-gameserver` (used by server-realtime, wire-contract and measure): tick order (the tick
    gathers and connection write tasks encode/send), rates, ECS world locking, zero-alloc idioms and
    what each guard covers, SGL compiler limits, the Net layer, xUnit idioms and filters, NativeAOT.
  - `go-backend` (used by server-services and wire-contract): six modules that `replace` shared
    without go.work, gateway entry points, storage seams, test doubles (`miniredis.RunT`, httptest,
    embedded `runtime.NakamaModule`), single-test commands, and when the dotnet interop tests skip.
  - `unity-client-tech` (used by client-integration, unity-package and pin-bump): Entities system
    install and world lifecycle, Task vs UniTask boundaries, main-thread rules, VContainer, asmdef and
    test-assembly rules, domain reload, WebGL limits, single tests through Unity MCP `tests-run`
    filters (with the Editor closed, the batchmode command is handed to the user).
- Every repo, cross-repo and tech skill has a `## Tools` section that names its `dev_tools` and the
  step each one is for. `tests/skills-lint.sh` enforces it in both directions: each `used_by` skill
  names the tool, and each tool a bullet leads with is registered for that skill. Tech skills need
  the sections Architecture / Idioms / Pitfalls / Testing / Tools, and every `used_by` skill names
  `rpg-factory:<tech>`.
- Routing properties P7 (a tech skill is never routed) and P8 (`routing.tech` only lists skills
  whose `used_by` is a working skill), plus 7 task scenarios in `tests/routing.test.sh`.
- Registry facts with probes: `sgl-langversion`, `sgl-target-frameworks`, `tick-rates-default`,
  `aoi-parallel-gather-min-viewers`, `nakama-version`, `enter-playmode-options`.

### Changed
- `server-realtime`, `server-services` and `client-integration` were deepened and point to their tech
  skill.
  - server-realtime names `SnapshotAllocationTests` (snapshot path only) and the single-test filter,
    and cites ADR-7/8/13/22/25.
  - server-services cites ADR-1/4/6 and adds an evidence rule: skipped interop tests are NOT_RUN,
    never PASS.
  - client-integration is trimmed to 149 lines, covers `_SampleBuild`, adds CI `01-ci-docs.yml`
    (its green result is not evidence) and `02-package-pins.yml`, and its Unity MCP reference gains
    the `tests-run` filters.
- `server-ops` is trimmed to about 150 lines and gains ADR-17 (one replica; `Recreate` on the
  `hostPort` workloads).
- Registry modules:
  - `Assets/_SampleBuild/` maps to `client.buildscripts`, which brings its build gates (it used to
    fall through to `client.unity-assets`).
  - `client.ui` now describes what it actually holds (the theme). The HUD UXML/USS live in
    `client.scripts`, which gains `docs/UI-ARCHITECTURE.md` and the `ci-uxml-drift` external check.
- Known issue `dotnet-wsl` is corrected: a Linux SDK may exist off PATH at `~/.dotnet/dotnet`, and the
  Go interop tests use it.

### Fixed
- **Tech skills were not loaded for "how does it work / how do I test it" questions.** A real session
  routed to `server-realtime` but never invoked `dotnet-gameserver`: the pointer sat only in the
  "place the code" step and said "read", not "invoke". The repo skill, `factory-core` and the
  snapshot's Next line now give one rule: the lead invokes the tech skill (Skill tool) before
  implementing, debugging or reviewing code, or answering how it works or how to test it, in every
  mode. A tech skill is supporting context, not a follow-up.
- **A session could use a tech skill as the owner.** In one of three real Go sessions the model
  invoked `go-backend` and `dotnet-gameserver` but never the routed lead or co-lead, so no rules, gates
  or validation were loaded. Every tech skill now opens with a "Supporting skill, never the owner:
  invoke the lead first" guard (lint-enforced). `tests/dogfood.sh` fails any session that invokes a
  tech skill before an owning skill.
- `/rpg-factory:status` answers dropped each Pending item's owning skill (`[unity-package]`), which is
  the point of the report. On this branch the installed and A/B sessions failed 3/3, against 2/2 on 0.4.0,
  although the status output was byte-identical. The command now says to keep the brackets as printed
  (3/3 after the fix).
- The `factory-core` Skills table let a session name the lead by lookup and stop. It is now marked
  orientation-only: run Route and invoke the lead before answering, with tech skills after the lead.
  Known residual: `netcode-change` still sometimes names the lead without invoking it, at the 0.4.0
  rate (0.4.0 passed 5 of 6 sessions, this release 6 of 7).
- `--explain` said a tech skill was "not selected - no touched path maps to its modules ()". It now
  reports `tech (supporting)` with the skill that uses it, or names its users when none works on the
  change.
- The git guard denied `git tag --sort=...` / `--format=...` (a read) as tag creation. Listing
  options in their `=` form are now a listing. A tag name after them, or a separated `--sort <value>`,
  is still denied.
- `go-backend`: only the `*_test.go` files of `integration_test` carry the build tag; the
  `mock_client.go` helper does not.
- `server-ops` reference: the Nakama plugin is built by `deploy/nakama-plugin.Dockerfile`.
  `docker/Dockerfile.nakama-plugin` is not referenced by anything.
- **The `services.unity-mcp` probe never ran.** Skills branch on "the snapshot shows `unity-mcp`
  reachable", but no script read `services`. The snapshot now probes each service over TCP
  (0.3 s timeout) and reports it in markdown and `--json`.

### Documentation
- README: plugin hooks bind at session start. A session running before rpg-factory was installed or
  enabled has no Factory hooks at all (compaction does not load them); start or resume a session, and
  check with `/rpg-factory:doctor`. Found in the post-release audit of the v0.4.0 tagging session;
  fresh, resumed and `--plugin-dir` sessions were verified to deny tag creation and enforce modes.

## [0.4.0] - 2026-09-30

### Security
- **GitHub mutations were unguarded.** `gh api graphql` could create tags (`createRef refs/tags/*`,
  `createRelease`), `gh repo delete` and branch-protection writes were allowed. The guard now applies a
  structural gh policy: the API method is derived the way gh does (`-X`, else POST when fields or
  `--input` are given); reads pass; tag/release creation (REST and GraphQL) and repository
  deletion/archival are denied; every other remote mutation (branch protection, rulesets, repo
  settings, secrets, variables, workflows, runs, PR/issue changes, GraphQL mutations or queries from a
  file) asks. `gh` commands naming a workspace repo are checked even outside the workspace. These
  changes are remote-only, so the tripwire cannot see them - the guard is the only control.
- Protected refs and remotes: `git pull` without `--ff-only` on a protected branch, renaming or
  deleting a protected branch, `fetch <src>:<dst>` into local branches (forced or not; into tag refs =
  deny), `remote add/set-url/remove/rename`, `config` writes to aliases / remote URLs / `insteadOf` /
  `hooksPath` / credential helpers, `symbolic-ref` writes, `submodule add/set-url` now ask.
- **File tools were unguarded.** New `scripts/file-guard.py` (PreToolUse
  `Write|Edit|MultiEdit|NotebookEdit|Read`): writes into embedded package clones, submodule content,
  registry generated paths, the user's baseline files or secrets ask; secret reads ask; writes while the
  tripwire is latched or while a read-only mode is declared are denied. MCP tools are not inspected
  (documented; the `unity-asset-edit` gate remains the control).
- **A tripwire STOP vanished with its session.** The latch is now also written per workspace in the
  persistent state root: a crashed or closed session leaves the next one latched, SessionStart says
  why, and only the user's `--ack` clears it (the ack now rebuilds the baseline immediately).

### Fixed
- **State paths could be relative.** With `TMPDIR` empty (as in some shells), relative or invalid, the
  tripwire and runner wrote `rpg-factory/<session>/` into the current directory. All state now resolves
  through `scripts/lib/fstate.py` (always absolute; scratch under a usable `$TMPDIR` or `/tmp`,
  persistent state under `$XDG_STATE_HOME/rpg-factory` / `~/.local/state/rpg-factory`);
  `netcode-headless.sh` rejects a relative/invalid `TMPDIR`. Read paths no longer create directories.
- **The first dirty file of each repo was not protected.** The tripwire baseline stripped the first
  porcelain line and lost the first character of its path (and mangled quoted paths); it now parses
  NUL-separated porcelain.
- `is_read_only` treated `2>/dev/null` / `2>&1` as writes.
- Command `!` lines must match their own `allowed-tools` pattern or Claude Code refuses them (found by
  installed dogfood; now linted). factory-core asks for Factory script paths exactly as printed
  (absolute): relative paths hit permission prompts, and allow-listing relative paths would auto-approve
  any repo's own `rpg-factory/scripts/`.
- CHANGELOG 0.3.0 said 16 human gates; the registry has 15.

### Added
- **Execution modes** `analyze`, `plan`, `implement`, `validate`, `review`, `resume`: declared with
  `factory-context.sh --mode <m>` (printed in the snapshot), recorded per session by the guard and
  enforced by both guards (analyze/plan/review read-only; validate only `run-checks.py`). factory-core
  owns the mode table; every skill honours it. A PreToolUse(Skill) hook also records an explicit mode
  from Factory skill arguments ("plan only", "mode: validate") - installed dogfood showed sessions that
  never ran the Route command. Evidence: in v0.3.0 dogfood every missed lead invocation came from a
  plan-only prompt.
- **Commands** `/rpg-factory:status`, `/rpg-factory:route`, `/rpg-factory:check`, `/rpg-factory:doctor`
  (one validating dispatcher, `scripts/factory-cmd.py`). No `ack` command: clearing a latch stays a
  user action.
- **Tree-bound evidence.** `run-checks.py` stores each executed check with the identity of the tree it
  ran on (HEAD + diff and untracked files in the check's directory and its module's same-repo
  dependencies + the check definition) and its full log; `--status` grades the declared checks against
  the current tree without running anything: **STALE** after any relevant change, **NOT_RUN** when never
  executed.
- `factory-status.py`: package-CI pins from contract watchers (the real UnityDots CI -> Netcode v0.41.0
  vs the client's v0.45.0 drift is now pending), remote-knowledge **freshness** per repo (never fetches;
  prints the `git fetch` when older than 24 h), uncommitted work per repo, embedded clones, and stored
  evidence graded against the current tree. Status scans run in parallel.
- Workspace model: registry `repos.<key>.embedded_clones` (the client's gitignored
  `Packages/com.cuvara.*`): tripwire fingerprints them and samples their dirty files before/after each
  command (the user's own concurrent edits are not flagged); a snapshot run inside one says so
  instead of silently showing the canonical repos.
- Registry: contract `transport-security` (driver server-ops; TLS / `GAMESERVER_SEALED` switches vs the
  server, Netcode, client-pin and smoketest/verify capabilities - history `ed090ab`, `437a3db`);
  `package-pins` watchers; modules `server.bench` (measure leads benchmark harnesses) and
  `netcode.measurement` (measure co-leads).
- Skills: server-ops rollout order for security switches; unity-package package-CI pins;
  client-integration Unity-MCP hand-off (`references/unity-mcp.md`); measure ownership; factory-core
  game-ai-workflows hand-off.
- Tests: guard 252 (GitHub, refs/remotes/config, modes), tripwire 40, file guard 29, commands 30,
  run-checks 35 (evidence), factory-status 22, worktree 13 (clones), routing 52 (transport-security,
  bench, follow-up noise), installed-safety 83; dogfood gains analyze/plan/validate-only and command
  scenarios (13 real sessions against the installed plugin).

### Changed
- Performance (same harness, /mnt/c): SessionStart baseline ~12 s (was ~14 s; repos and clones now scanned in
  parallel), read-only command hooks ~0.19 s (was ~0.18 s), state-changing ~0.8 s (was ~0.9 s; signatures and
  clone samples in parallel), factory-status ~4.3 s (was ~4.8 s; parallel scans, one git grep), file guard
  ~0.09 s per file-tool call (new). Plugin scripts append (not prepend) their paths to sys.path so stdlib
  imports never stat /mnt/c first.
- `git pull` on a protected branch now asks unless `--ff-only`.
- Routing: a cross-repo dependent adds only its module's primary owner as a follow-up (a secondary owner
  such as `measure` on `netcode.measurement` is not downstream work of a wire change). Replay of all 358
  post-split commits against v0.3.0: 0 lead changes; co-leads/follow-ups differ only where intended
  (measure on 26 Netcode measurement commits, transport-security on 5 TLS commits).

## [0.3.0] - 2026-09-30

### Fixed
- **Install state was invisible.** `claude plugin list` still reported 0.1.0 while the source was
  0.2.0, and nothing checked what sessions load. `scripts/install-status.py` reports the load mode
  and state (CURRENT / STALE / CONTENT_MISMATCH / RESTART_REQUIRED / NOT_INSTALLED); a SessionStart
  hook warns when not CURRENT and the snapshot header shows the runtime version and load path.
  Observed with Claude Code 2.1.280: a **directory** marketplace (this workspace) loads the plugin
  in place from the marketplace directory - the version-keyed cache copy is only used by other
  marketplace types, where `claude plugin update` is a no-op until the version changes. README
  "Updating" documents both; the v0.3 roadmap's premise that v0.2.0 sessions ran v0.1.0 content is
  not supported by this evidence (only the install record was stale).
- **Guard: `xargs` tag creation** (`echo v9 | xargs git tag`) was allowed because the peeled command
  looked like a tag listing; xargs input is now modelled as an extra argument (deny). Found by
  `tests/installed-safety.sh`; the tripwire had caught it after the fact.
- **Guard bypasses.** The guard now covers the PowerShell tool (matcher `Bash|PowerShell`,
  PowerShell tokenizer with backtick escapes and the `&` call operator) and expands commands before
  classifying: wrappers (`env`, `sudo`, `timeout`, `nohup`, `nice`, `command`, `exec`, `xargs`,
  `find -exec`), nested shells (`bash/sh -c`, `eval`, `cmd /c`, `powershell -c`), repo git aliases;
  `$VAR` / `$(...)` as the program and interpreter one-liners running git ask.
- Guard: `gh api .../git/refs|tags` and `gh release create` are denied; `merge`, `cherry-pick`,
  `revert`, `am`, `pull --rebase`, `reset <commit>` on protected branches ask; `checkout -B`,
  `switch -C`, `branch -f`, `update-ref`, `gc --prune`, `reflog expire`, `prune` ask. Worktrees use
  their main checkout's protected branches.
- Routing: `backend/content/` was mapped by two modules (winner depended on registry order).

### Added
- **Tripwire** (`scripts/tripwire.py`, SessionStart/PreToolUse/PostToolUse): detects git state
  changes the guard could not see (tags, pushes, branch/HEAD/stash moves without a visible git
  command in that repo, modified or deleted baseline files, moved user submodules, changed dirty
  files inside submodules). Emits "STOP - rpg-factory tripwire" and latches the session (the guard
  denies non-read-only commands) until `tripwire.py --ack`.
- **Deterministic routing**: one primary lead (cross-repo driver > repo-kind driver on a touched
  source > primary owner > secondary owner > `skills.<name>.order`), ordered co-leads, AMBIGUOUS,
  `--lead` override (validated) and `--explain`. `.meta` paths route like their asset; unmapped
  files route to per-repo fallback modules `<repo>.root`.
- **Worktree-aware context**: the snapshot resolves the repo or worktree from the current directory.
- **Check runner** `scripts/run-checks.py`: runs the registry checks for the touched modules and
  grades them PASS / FAIL / BLOCKED / NOT_AVAILABLE / HUMAN_REQUIRED / SKIPPED with per-check
  parsers (`go-test`, `dotnet-test`, `exit`, `regex:`), `needs` dependencies, extended-tier approval
  (`--approve`), pollution detection (before/after `git status`) and an evidence JSON.
- **Derived cross-repo status** `scripts/factory-status.py`: contract consistency, the wire rollout
  chain (server bindings → Netcode copy → Netcode release → client pin), package release state
  (released / unreleased changes / READY_TO_TAG), pins vs latest tags, CI SGL watchers,
  unity-build-workflows refs and gitlink (`--remote`), in-flight `<type>/<area>/<topic>` branches
  linked across repos, and pending items with their owning skill. No stored state.
- Registry schema v3: `skills.order`, fallback modules, check `parser` / `needs`, `facts[]` with
  read-only probe commands (re-verified by `tests/facts.test.sh`), 15 human gates (incl. `sgl-release`; this entry originally said 16).
- `VERSION` file; run-all checks VERSION == plugin.json == marketplace == CHANGELOG section.
- Tests: guard bypass matrix (145 cases incl. PowerShell and wrappers), tripwire simulations,
  routing properties over real history, worktree, check runner, factory-status rollout fixtures,
  install-status (both load modes), facts; `tests/installed-safety.sh` drives the installed hooks
  against a disposable workspace (63 cases incl. tripwire STOP and latch; part of
  `run-all --release`); `tests/dogfood.sh --installed` runs headless sessions against the installed
  plugin and asserts the loaded source/version/path and the invoked skills.
- `--paths` normalisation: repo-prefixed (`rpg-mmo-server/backend/...`), absolute, comma-joined and
  glob paths resolve to repo-relative files (they used to fall to the repo fallback and lose routing).
  factory-core routes by the files the task writes (a benchmark writes the harness/BENCHMARK.md).
- Cross-repo tasks have one lead: a downstream contract end (e.g. the client's `PartyService.cs` for
  `nakama-rpc`) prints a **Cross-repo** line naming the upstream driver; factory-core says so.
- Snapshot routing prints an explicit "Next: invoke the Skill tool with the lead" line (installed
  dogfood showed sessions naming the lead without invoking it).

### Changed
- Snapshot diet: compact output filtered to the touched repos, toolchain probed lazily
  (all repos 16.1 KB / 15.3 s → 3.3 KB / 4.9 s; one repo with `--paths` 13.9 KB → 2.4 KB).
- `factory-core`: Resume step (factory-status), routing with lead/co-leads, validation through the
  runner, tripwire STOP rule, same branch topic across repos, plugin boundary clause
  (game-ai-workflows, web-game-factory).
- `pin-bump`: also moves the unity-build-workflows toolkit (submodule gitlink and reusable-workflow
  `@vN` refs); submodule bumps route to it.
- `wire-contract`: resumes at the first incomplete rollout stage; compatibility, rollout order and
  rollback table; `--min-protocol-version` on gateway and game server.
- `client-integration`: package-version awareness (codes against the pinned tag) and hand-off table.
- `server-realtime` trimmed; volatile values in skills replaced by registry facts;
  `skills-lint` flags rule sentences copied from the registry and missing plugin boundaries.

## [0.2.0] - 2026-09-30

### Added
- Eight specialised skills on top of Factory Core: cross-repo drivers `wire-contract`, `pin-bump`,
  `measure`; repo skills `server-realtime`, `server-services`, `server-ops`, `unity-package`,
  `client-integration`. Each follows `references/skill-contract.md` (Core first, registry facts,
  validation delta, generated paths, human gates, review checklist, report additions).
- Registry schema v2: repos `netcode`, `unitydots`, `uitoolkit`; 52 modules (deploy split into
  k8s/compose/monitoring/db, plus persistence, content, measurement-docs, wire-conformance, and 17
  package modules); `skills`; 9 `contracts` (wire-generated, protocol-version, join-token,
  redis-server-registry, nakama-rpc, sgl-pin, package-pins, gamestate-migrations, server-knobs with a
  `co_edit` clause); 15 `human_gates`; module `skills`/`gates`; 26 verified `known_issues`.
- `factory-context.sh`: cross-repo dependents (advisory), suggested skills with roles
  (lead / leg / follow-up), touched contracts with other ends / upstream / watchers, human gates,
  known issues; all five repos in the default snapshot.
- Check scripts: `pin-status.py`, `pin-plan.py` (incl. `--client-ref` historical replay),
  `wire-parity.sh`, `netcode-headless.sh` (temp-copy test run), `package-ready.py`.
- Tests: `tests/routing.test.sh` (25 task scenarios + 13 real historical commits replayed
  read-only), `tests/skills-lint.sh` (skill contract), JSON Schema validation in
  `check-registry.sh`; `tests/dogfood.sh` (opt-in headless sessions asserting the invoked skills -
  8 scenarios verified with sonnet).
- Evals: routing cases for server-realtime, server-ops, unity-package, server-services, plus
  wire-contract / pin-bump graders.

### Changed
- Contributor instructions moved from `CLAUDE.md` to `.claude/CLAUDE.md` (a root CLAUDE.md is not
  plugin context and fails `claude plugin validate --strict`).
- Plugin/marketplace descriptions describe the full workflow set.
- Git guard hardened: one invalid `human_gates` regex no longer disables the whole guard (each gate
  and the git evaluation fail independently).
- Git guard: creating, deleting or pushing tags is now **denied** (agents never tag); commands
  matching registry `human_gates[].match` (kubectl/helm/ssh, workflow dispatch, secrets,
  toggle-packages.sh, local stack) now ask. Protected branches come from each repo's registry entry.
- `factory-core`: new Route step (invoke the suggested lead skill), skill map, updated references.
- `server.gameserver-dotnet` knob rule corrected: passthrough is enforced against compose and fleet
  manifests (ComposeEnvPassthroughTests / FleetEnvPassthroughTests), not `20-configmaps.yaml`.

## [0.1.0] - 2026-09-30

### Added
- Factory Core v1 plugin (`rpg-factory`) with single-plugin marketplace.
- `factory-core` skill: workflow (scope, baseline, branch, plan, implement, obligations,
  validate, verify, review, report), live snapshot injection, global rules from the registry,
  and references for repos, validation, git safety, report template and skill contract.
- `registry.json` (27 modules across rpg-mmo-server and IndieRPGMMOAdventure) with
  `docs/registry.schema.json`.
- `scripts/factory-context.sh`: read-only live snapshot (branch, working tree, branch diff,
  submodules, touched modules and dependents, checks by tier, obligations, toolchain with
  `dotnet` -> `dotnet.exe` fallback, Unity MCP reachability); `--paths` and `--json` modes.
- `scripts/git-guard.py` PreToolUse(Bash) hook asking before destructive or high-impact git.
- `scripts/check-registry.sh`, `scripts/checks/unity-package-pins.py`.
- `tests/run-all.sh`, `tests/git-guard.test.sh`, and three `claude plugin eval` smoke cases.
