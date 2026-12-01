---
name: vfx
description: Use when planning, specifying, reviewing, or recording production visual effects in the registered VFX authoring domain - the style profile, effect direction and specs, the production loop from approved textures through the engine leg's capture and lint to the human Play-mode review, and the delivery record. Not for implementing engine runtime integration, authoring VFX Graph recipes or editing production assets directly.
argument-hint: "[effect or artifact task]"
allowed-tools: Bash(bash ${CLAUDE_PLUGIN_ROOT}/scripts/factory-context.sh:*), Bash(python3 ${CLAUDE_PLUGIN_ROOT}/scripts/checks/artifact-quality.py:*), Bash(python3 ${CLAUDE_PLUGIN_ROOT}/scripts/vfx/vfx_style.py:*), Bash(python3 ${CLAUDE_PLUGIN_ROOT}/scripts/vfx/vfx_plan.py:*), Bash(python3 ${CLAUDE_PLUGIN_ROOT}/scripts/adapters/vfx/*:*)
---

# VFX production

> **Prerequisite:** follow `rpg-factory:factory-core` for this task. If it has not run in this task yet, invoke it first. Respect the active Factory mode.

Task: $ARGUMENTS

## Applies when / Not when

- **Applies:** the project's VFX style profile, effect direction, trigger and timing specifications, production
  budgets, the production loop of one effect (look target, engine handoff, capture evidence, independent critic, lint,
  human review) and the delivered effect record.
- **Not when:** writing runtime code, VFX Graph recipes or `.vfx` assets, or authoring engine-ready client paths; that
  is the Engineering leg (`unity-package` with `rpg-factory:vfx-graph`).

## Scope

Use only the routed `authoring` paths `vfx/style/`, `vfx/directions/`, `vfx/specs/` and `vfx/assets/`. Engine files,
recipes, textures in the package and captures stay in paths owned by Engineering; this skill reads their evidence.

## Workflow

1. **Route.** `/rpg-factory:vfx-plan <request>` (or `python3 ${CLAUDE_PLUGIN_ROOT}/scripts/vfx/vfx_plan.py`) prints
   the state of the eight production steps for one effect (`style`, `look-target`, `compose`, `capture`, `critic`,
   `lint`, `review`, `record`), what is missing and the lead of each step; `factory-context.sh --domain vfx` (or
   `--kind vfx-spec`) routes. NEEDS_CONTEXT: ask for exactly the missing items. Dependencies: `/rpg-factory:workflow`.
2. **Direction (`vfx-direction`):** cite design/art references by artifact ID and revision; set visual language,
   palette, and constraints. Keep unapproved values labelled proposals or explicitly unresolved. For each effect name
   its layers, output types and timing beats per phase from [references/techniques.md](references/techniques.md), and
   at least one reference frame per phase (artifact ID or path plus what to match). A direction with no reference
   frame is NEEDS_CONTEXT: the engine leg has nothing to grade against.
3. **Specification (`vfx-spec`):** identify every gameplay event by the ID of a real design artifact present in the
   authoring repo (or a registered engineering event ID); put that ID in `spec.triggers` and record its current blob
   revision in `upstream` or `sources` using `git hash-object <path>`. An unresolved placeholder in `triggers` fails
   quality checks; when no event source exists, report that blocker instead of writing an invalid placeholder. Define
   total duration and phases, normalized curves, emitters, materials, per-platform budgets and constraints, plus UI/audio
   sync IDs, and name the profile in `spec.style`. Never invent gameplay binding values (Rules).
4. **Production loop** of one effect ([references/production-loop.md](references/production-loop.md)), the eight
   steps of `vfx_plan.py` (rules in `scripts/vfx/data/plan.json`), each gated on the one before. The owner touches an
   effect twice: at `look-target` and at `review`; everything else runs without asking.
   1. **`style`.** Read the approved `vfx-style` profile (one live profile per project,
      [references/style-profile.md](references/style-profile.md)); check it with
      `python3 ${CLAUDE_PLUGIN_ROOT}/scripts/vfx/vfx_style.py show --style <profile>`. No approved profile: author it
      from `templates/vfx/vfx-style.md` and stop until a person approves it.
   2. **`look-target` (owner touchpoint 1).** Store the reference board (frames for anticipation, contact, spread and
      decay in authoring `vfx/references/<ref-id>/`, status `draft` until approved) and make the art textures through
      `rpg-factory:asset-gen` with a vfx purpose and the profile's `assetgen_style` (purposes in the loop reference).
      Art only (shapes, flipbooks, albedo variation); data maps (masks, gradients, distortion) never go through AI:
      they are procedural, with provenance. Show the owner the board and the textures together: one approval. **Stop
      at gates `assetgen-approval` and `vfx-reference-approval`.** After the owner's explicit yes the run lead records
      both: `assetgen.py approve-record --run` per gen-run and `approval.py approve-record --reference` per ref.json
      (Rules); then cite each gen-run ID in the spec's `sources` (`assetgen-to-vfx`). Invoke `rpg-factory:comfyui`
      to inspect a run's template, params and returned size.
   3. **`compose`.** Hand the approved spec, profile, references and gen-run IDs (output paths and SHA-256) through
      `vfx-spec-to-impl` to the `unity-package` leg, which invokes `rpg-factory:vfx-graph`. The leg composes
      `<Name>.vfxeffect.json` (`cuvara.vfx-effect/1`) from the UnityVFX module library with `vfxcli.py compose`
      into `<Name>.vfxrecipe.json` and builds `<Name>.vfx`. Raw recipe ops are allowed only inside a new module that
      has tests. A package defect goes through `rpg-factory:unity-package`.
   4. **`capture`.** The leg captures the built effect at the profile's camera, lighting and seed, per quality tier,
      and keeps `stats.json` and the frames (the `rpg-factory:vfx-graph` capture reference, `capture.md`). The capture is bound
      to the current recipe SHA-256.
   5. **`critic`.** A fresh session that never saw the recipe or the builder's report grades the capture with
      `critique.md` from only the frames, the stored references, the golden anchors and the rubric (Rules). It writes
      `critique.json` (`rpg-factory.vfx-critique/1`, next to `stats.json`, bound to the current `stats_hash`) with
      `grader_session`, `builder_session`, `grader_model` and `independence`; `grader_session` equal to
      `builder_session` is FAIL. A FAIL, ungraded or evidence-free A or B row goes back to `compose`.
   6. **`lint`.** Run `/rpg-factory:vfx-lint` (or `vfx_style.py lint`) with `--recipe`, `--inspect`, `--stats` and
      `--golden <anchor>`; save its JSON as `vfx-lint.json` next to `stats.json`. Resolve every FAIL and every missing
      performance or golden row before the review. The rows (`scripts/vfx/vfx_lint_rules.py`, `RULES`) are listed in
      the loop reference, section 6; a row whose input is absent is `NOT_AVAILABLE`, never PASS.
   7. **`review` (owner touchpoint 2).** Show the owner the review kit (`vfxcli.py review <effect>`: Showcase
      station, side-by-side sheet, critique, lint and perf per tier, replay). **Stop at gate `vfx-visual-review`:** a
      person judges the effect in Play mode, only after the critic and the lint have no FAIL. "Reads" alone is never
      a pass. The review binds the `vfx-asset` revision written before it (status `review` or `reviewed`,
      `binding_values: true`); after the person's explicit yes for it, the run lead records it (Rules).
   8. **`record`.** Write the `vfx-asset` from `templates/vfx/vfx-asset.md` with its `capture`, `style`, `textures`
      (or procedural provenance), critique and `lint` evidence, the source spec ID and revision; the engine,
      project-relative asset path, content hash, per-platform measured or declared stats and the checks performed.
5. Use the matching skeleton under `templates/vfx/`, retain `schema_version`, `sources`, and `authors`, and author
   valid draft JSON before advancing lifecycle state. Write an approval record only as the run lead, with
   `approve-record`, after the owner's explicit yes (Rules); never by hand and never without that yes.
6. Run artifact schema/lifecycle/trace checks and `artifact-quality.py --domain vfx`; resolve every `FAIL` and rerun
   until none remain. A Shuriken prefab in an available Unity project: `scripts/adapters/vfx/unity.py <project-root>
   <prefab-path>`; a `.vfx` asset: `scripts/adapters/vfx/vfxgraph.py` (both read text only).
7. Request independent review for artistic readability, gameplay legibility, budget suitability, dependency sync, and
   platform limitations.

## Inputs and outputs

- Inputs: design gameplay events (`gameplay-event-to-vfx`), approved gen-runs (`assetgen-to-vfx`), 3D asset IDs
  (`art3d-asset-to-vfx`), and UI/audio cue IDs (`ui-vfx-sync`), each with artifact ID and revision; capture and inspect
  evidence from the `unity-package` leg.
- Outputs: the style profile, reference board, direction and spec artifacts for design/UI/Engineering; delivery records
  and the runtime integration handoff (`vfx-spec-to-impl`) for Engineering. VFX authors no engine-ready paths.

## Rules

- Keep concept proposals distinct from approved production values. Mark unresolved requirements explicitly; do not
  turn illustrative values into binding gameplay facts.
- Phase durations must sum to total duration within tolerance. Curve times are normalized, sorted, and numeric. Every
  target platform declares all four budget limits; a spec that names a profile stays inside its budget and timing bands.
- Every art texture traces to an approved gen-run that recorded its output hash; never use an unapproved image. A
  data map is procedural with provenance and never comes from AI.
- A record, an approval commit or a signature is never left to the owner to type: after the owner's explicit yes in
  chat the run lead runs `approve-record` (gen-runs: `assetgen.py approve-record --run`; each approved reference
  board: `approval.py approve-record --reference <ref.json>`; the profile, direction and spec: `approval.py
  approve-record --artifact <vfx-style, vfx-direction or vfx-spec file>`; the asset review: `approval.py
  approve-record --artifact <vfx-asset file>`) and the SSH-signed commit with the owner's key (loop reference, "Approval
  after the owner's yes"). Without that yes nothing is approved, and no agent approves on its own.
- The builder never grades its own effect: the critic is a fresh session that never saw the recipe or the builder's
  report; Codex when available, else `SAME_MODEL` fresh context, recorded in the critique.
- A lint result is bound to one recipe, one capture and one profile revision; any of them changes: lint again.
- Unavailable tools or files report `NOT_AVAILABLE`; non-automatable visual/performance review reports
  `HUMAN_REQUIRED`. Never treat either as PASS.
- If upstream revisions change, refresh affected assumptions and references, then rerun checks and review.

## Validation

CORE validates the shared artifact envelope, schema, lifecycle, trace, approvals, and staleness. The VFX plugin checks
event references, timing sums, curves, platform particle maxima, UI/audio dependencies, delivery stats, verification
evidence and the loop checks `vfx-style-profile`, `vfx-spec-style`, `vfx-asset-capture`, `vfx-asset-style-lint` and
`vfx-asset-textures` ([references/production-loop.md](references/production-loop.md)). `FAIL` blocks progression;
`NOT_AVAILABLE` means an input/tool is absent; `HUMAN_REQUIRED` needs a documented human result. Recover rejected work
in a new draft revision; resolve blockers and stale upstream references before resubmission.

## Human gates

- `assetgen-approval` with the reference board: the owner approves the board and the art gen-runs in one yes
  (`look-target`, step 4.2).
- `vfx-visual-review`: a person judges look, readability, overdraw and frame time in Play mode (`review`, step 4.7);
  these stay `HUMAN_REQUIRED` in every check, and the agent never forms the judgment itself.
- `vfx-artifact-approval`: the owner approves a style profile, a direction or a spec by a yes in chat; after it the run
  lead runs `approval.py approve-record --artifact <vfx-style, vfx-direction or vfx-spec file>` (Rules; the profile is
  step 4.1).
- A person approves the style profile, the direction, the spec and the record by a yes in chat; the run lead records
  it (Rules).

## Review checklist

- [ ] The spec names the approved style profile; its budgets and phase shares sit inside the profile's bands.
- [ ] Trigger IDs and source revisions resolve to approved upstream intent.
- [ ] Timing, normalized curves, emitter limits, materials, and platform constraints match the gameplay purpose.
- [ ] Every texture cites an approved gen-run; its transform and game texture hash are recorded.
- [ ] Capture evidence, the lint result (no FAIL, no missing performance or golden row) and the profile revision agree
  with each other and with the record.
- [ ] The independent critique (`grader_session` differs from `builder_session`, `grader_model` and `independence` recorded) covers every line, each grade cites its deciding frame or number, no A or B line is FAIL, and the stored references and golden anchors were compared.
- [ ] UI/audio sync IDs are valid or explicitly unresolved; effect reads clearly at target scale.
- [ ] Asset path/hash and measured stats are recorded and within every declared budget.
- [ ] Both human gates and the Engineering handoff are recorded.

## Report additions

Report artifact IDs/revisions, the style profile ID and blob revision, upstream IDs, gen-run IDs and approval states,
the plan's step states, effect duration and platform budgets, capture stats hash and seed, lint status with FAIL/WARN
rows, the critique's three parts (Part 1 numbers, Part 2 fixed-time frames with A and B grades, Part 3 honesty) with their deciding frames or numbers, the critic's `grader_model` and `independence`, the owner's look-target and review approvals, validation states, adapter availability, human gates, and Engineering handoff destinations.

## Tools

The VFX lead and the plugin scripts never launch Unity; Unity Editor availability is detected for reporting only.
Only the `unity-package` leg drives the agent-owned UnityVFX Sandbox, through `rpg-factory:vfx-graph`.
