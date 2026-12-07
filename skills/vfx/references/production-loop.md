# VFX production loop

The eight steps of one effect, as `scripts/vfx/vfx_plan.py` reports them (rules in `scripts/vfx/data/plan.json`):
`style`, `look-target`, `compose`, `capture`, `critic`, `lint`, `review`, `record`. Each step has a lead, an output,
the evidence that proves it and the state the plan gives it (the `states` map of `plan.json`: DONE, IN_PROGRESS,
NEEDS_APPROVAL, STALE, FAIL, BLOCKED, NOT_AVAILABLE, or the not-started state when the output does not exist yet). Work the first step that is not DONE;
never skip a NEEDS_APPROVAL step.

The owner touches an effect twice: `look-target` (reference board and textures, one approval) and `review` (the
Play-mode review). Every other step runs without asking. The owner only says yes in chat; the run lead then runs
`approve-record` and the SSH-signed commit with the owner's key (see "Approval after the owner's yes"). No agent
approves on its own.

## 1. Style profile (`style`, lead `vfx`)

- Output: the approved `vfx-style` profile ([style-profile.md](style-profile.md)).
- Evidence: `vfx_style.py show` resolves it; its approval record matches its current revision.
- NEEDS_APPROVAL: finished but not approved. Stop and ask the owner.

## 2. Look target (`look-target`, leads `vfx` and `asset-gen`; owner touchpoint 1)

- Output, together: the **reference board** and the **textures**.
  - Reference board: stored frames for each phase (`anticipation`, `contact`, `spread`, `decay`) in the authoring
    repo `vfx/references/<ref-id>/` (`rpg-factory.vfx-reference/1`, status `draft` until approved). A direction with no
    reference frame is NEEDS_CONTEXT.
  - Textures: one source per spec texture row, resolved through the kind table (section "Texture sources" below):
    procedural first (`texgen build <texspec>` or `editor-procedural:<kind>`); a gen-run only for the kinds and
    reasons the ladder allows. A gen-run is made by `rpg-factory:asset-gen` with a vfx purpose and the profile's
    `assetgen_style`:

| Purpose | Use |
|---|---|
| `vfx-flipbook` | animated sheet, a 4 x 4 grid of frames |
| `vfx-sprite` | one centred glow, flare, puff or debris shape |
| `vfx-trail` | landscape strip, tileable on the x axis only |
| `vfx-albedo-variation` | colour variation of an existing albedo or debris surface |

  - Data maps (noise, masks, erosion, gradients, distortion fields, exact-value ramps) never go through AI: they are
    procedural and record provenance (generator, parameters and SHA-256). A texture is one or the other.
  - `vfx-noise-tileable` is legacy only: it stays so that existing gen-runs still resolve. It is not a new-run
    choice; never start a run with it (noise is a data kind, always procedural).
- All AI purposes render on an opaque pure-black background. Alpha extraction, channel packing and the power-of-two
  resize are not asset-gen's job: the engine leg applies them with com.cuvara.vfx `import-texture`, which records the
  source and output SHA-256.
- One approval, one yes: show the owner the board and the textures together. Until the owner says yes the images are
  concept drafts and the step is NEEDS_APPROVAL. After the yes, the run lead approves every gen-run and sets the
  references to `approved` in one signed commit. Then cite each `AGEN-<run id>` in the `sources` of the effect's
  `vfx-spec` (handoff `assetgen-to-vfx`).
- Golden anchors (authoring `vfx/golden/<effect>/`) are the approved look the later steps compare with.

## Texture sources

The one copy of the rule that decides which source makes a VFX texture. The data is
`scripts/vfx/data/texture-sources.json` (schema `rpg-factory.vfx-texture-sources/1`): the kind list, the class of each
kind and its default generator or purpose. Read the kinds from that file; this section does not repeat the list.
`vfx_plan.py` resolves every spec row through the table and the `vfx-asset-textures` check enforces it. Simple textures
are made by algorithm, organic art by ComfyUI; the table decides, not the session. All textures are luminance; colour
comes from the profile ramp.

### The four classes

| Class | Allowed sources | Gen-run |
|---|---|---|
| data | procedural | FAIL |
| shape | procedural, then gen-run | needs a reason |
| organic | gen-run, procedural | allowed |
| albedo | gen-run | required (purpose `vfx-albedo-variation`, staged edit, colour only) |

The kinds of each class live only in `scripts/vfx/data/texture-sources.json` (`kinds.<name>.class`): read the file, never
copy the list into prose.

- **Reason rule (shape):** a gen-run for a shape kind records `reason` in the `vfx-asset` `textures[]` entry. The reason
  names the procedural candidate (the texgen hint or texspec) and the critic line or side-by-side row it failed.
  Without it the check is FAIL, and WARN in lenient states.
- **Divergent drafts (organic with a procedural candidate):** `fire-flipbook` and `smoke-puff` carry a
  `procedural_candidate` (the texgen heat-field sheet, task texgen-v2 item 9b). The loop's 2-3 divergent drafts include
  that sheet next to the gen-run and the critic picks. A gen-run stays allowed without a reason.
- **Default per kind:** each kind names a `texgen` hint (a `texgen-v2:` prefix marks a shape texgen 1.1.0 cannot make
  yet), an `editor` kind (`editor-procedural:<kind>`, a bake in the Editor) or an asset-gen `purpose`.
- **Legacy:** an entry without `kind` is a WARN that names this ladder in every state. Old records (ChainLightning,
  GroundSlamImpact) stay valid.

### How a spec row declares it

The spec body table "Textures to make" has the columns `Texture id | Kind | Source | Generator | Reason`:

- `Kind`: a kind of the table. `Source`: `procedural` or `gen-run`.
- `Generator`: a texspec path built with `python Tools~/texgen/texgen.py build <spec>` in UnityVFX,
  `editor-procedural:<kind>`, or an asset-gen purpose (`vfx-sprite`, `vfx-flipbook`, `vfx-trail`,
  `vfx-albedo-variation`) for a gen-run.
- `Reason`: required for a shape gen-run (the rule above), empty otherwise.

The `vfx-asset` `textures[]` entry carries `kind` and, for a shape gen-run, `reason`. A procedural entry carries its
generator and provenance: `texgen` with a version, or `editor-procedural:<kind>`. Other generator strings are FAIL.
`vfx-noise-tileable` is legacy: noise is a data kind, made by texgen; the purpose stays only so old gen-runs resolve.

### Known generators and rebuild

| Generator | Provenance writes | Rebuild |
|---|---|---|
| texgen | `Tools~/texgen/texgen.py` (or `texgen`) with a version, and a `texspec` path | re-runs `texgen.py build <texspec> --out <out>`, compares SHA-256 |
| editor-procedural | `editor-procedural:<kind>`, the kind must be in the table and equal the entry's own `kind` | no rebuild (Editor bake; the SHA-256 is the evidence) |

Rebuild is opt-in: `RPG_FACTORY_VFX_REBUILD=1` makes the check re-run texgen from the texspec named in the provenance and
compare SHA-256; a mismatch is FAIL. `RPG_FACTORY_TEXGEN` overrides the path of `texgen.py`. The table's `rebuild`
object holds the exact command.

### Worked examples (pilot specs, read only)

| Texture | Kind | Source today | Note |
|---|---|---|---|
| heal mote | mote | procedural (texgen glow) | the approved gen-run is replaced |
| sword spark, sword hit-flash, heal pool, sword ribbon streak, fireball trail | spark, glint, soft-disc, trail-band, streak | procedural after small texgen-v2 extensions | the approved gen-runs are grandfathered (see below) |
| fireball head, fireball flash | flame, painted-shape | gen-run (organic; no reason needed) | genuinely organic |
| fireball flipbook | fire-flipbook | gen-run next to the heat-sheet draft | the critic picks |
| fireball six-way | sixway | `editor-procedural:sixway` | not texgen |
| heal RingBand and Column masks | mask | texspec built by texgen-v2 | not AI |

The pilot gen-runs that predate the ladder keep `reason: owner-approved before the ladder (2026-12-01)`. They are
grandfathered by owner decision 2026-12-01 item 4 and are not a model for new records: a new shape gen-run needs the full
reason form (the procedural candidate it lost to and the critic line or side-by-side row it failed, for example
`texgen spark candidate failed critic row A3 (flat core, no bloom) in the side-by-side of the contact frame`).

## 3. Compose (`compose`, engine leg)

- Handoff: `vfx-spec-to-impl` to the `unity-package` lead, which invokes `rpg-factory:vfx-graph`. Hand over the
  approved spec ID and revision, the profile ID, the approved references, and per texture the gen-run ID (or
  procedural provenance), output path, output SHA-256 and the transform wanted (for example `luminance_to_alpha`).
  Also hand over the direction's layers, output types and timing beats from [techniques.md](techniques.md).
- The leg writes `<Name>.vfxeffect.json` (`cuvara.vfx-effect/1`), a composition of modules from the UnityVFX module
  library, and runs `vfxcli.py compose` to get `<Name>.vfxrecipe.json` (`cuvara.vfx-recipe/1`, `id` = the effect id,
  `meta.tags` with element and tier). It then builds `<Name>.vfx` next to it, imports the textures and runs `inspect`.
- Raw recipe ops are not the way to make an effect: they go only inside a new module that has tests. A missing module
  or a module defect is a package change through `rpg-factory:unity-package`.
- This skill writes none of these files and never launches Unity.

## 4. Capture (`capture`, engine leg)

- Output: the capture folder with `stats.json` (`cuvara.vfx-capture/1`, carries `recipe_sha256` and the alive peak),
  `contact-sheet.png`, the per-sample PNGs and the `inspect` result (`cuvara.vfx-inspect/1`), taken at the profile's
  camera, lighting and seed, once per quality tier (High, Medium, Low).
- Capture v2 measurements (luminance, colours, per-tier layers, GPU ms and overdraw) feed the lint rows; see
  [capture.md](../../vfx-graph/references/capture.md) for what exists and what is planned.
- Bound to the current recipe: a capture whose `recipe_sha256` differs from the recipe's hash is STALE; capture
  again.

## 5. Independent critic (`critic`; a fresh session)

- Input: only the frames, the stored references, the golden anchors and the rubric
  ([critique.md](../../vfx-graph/references/critique.md)). The critic never saw the recipe or the builder's report and
  never opens the recipe, the effect composition or the builder's notes.
- Who: Codex when it is available; else a fresh `SAME_MODEL` context (a new session of the same model, with no
  history of the build). The run lead dispatches it and records which one ran.
- Output: `critique.json` (`rpg-factory.vfx-critique/1`) next to `stats.json`. The schema
  `docs/schemas/vfx-critique.schema.json` is authoritative for its fields; it records `grader_session`,
  `builder_session`, `stats_hash` of the graded capture, the references compared and one row per rubric line. The plan
  also reads `grader_model` and `independence` (`CROSS_MODEL` when the grader is another model than the builder,
  `SAME_MODEL` when it is a fresh context of the same model); record both.
- The critique grades three parts: Part 1 numbers (no eyes needed), Part 2 fixed-time frames (look at them: A gameplay
  read and B craft), Part 3 honesty. Every required A and B row needs a grade and the deciding frame or number. The
  tier column of the schema holds A, B, C, D or E. Record new budget and performance rows (section E of the rubric)
  with tier E. Tier D on a budget row is legacy: critiques written before tier E existed stay valid, but new rows do
  not use it.
- The step is not DONE when `grader_session` equals `builder_session` (FAIL: the builder cannot be the critic), when
  `stats_hash` is not the current capture's (STALE), or when any row is FAIL, ungraded or without evidence. A FAIL
  goes back to `compose` with the row ids; the owner is not shown the effect. The builder never records its own pass.
- The critique is a grade, not a gate: it never replaces `vfx-visual-review`, and "reads" alone is never a pass.

## 6. Lint (`lint`, lead `vfx`)

- Run `/rpg-factory:vfx-lint --style <profile> --recipe <recipe> --inspect <inspect> --stats <stats.json> --spec
  <spec> --golden <anchor>` for a summary, or `python3 ${CLAUDE_PLUGIN_ROOT}/scripts/vfx/vfx_style.py lint` with the
  same arguments for the `rpg-factory.vfx-lint/1` JSON. Save that JSON as `vfx-lint.json` in the capture folder, next
  to `stats.json`; the quality check finds the pair there. Exit 1 is a FAIL row; exit 3 is a missing input.
- Rows (`scripts/vfx/vfx_lint_rules.py`, `RULES`): `recipe-schema`, `vfx-graph-version`, `timing-sum`,
  `timing-ratios`, `hdr-intensity`, `palette`, `texture-size`, `texture-flipbook-grid`, `texture-color-space`,
  `output-type`, `blend-mode`, `shader`, `budget-capacity`, `budget-systems`, `budget-texture-memory`, `budget-alive`,
  `capture-conditions`, `recipe-hash`, `spec-match`, and the capture v2 rows: the style rows `layer-count`,
  `value-structure`, `white-reserved`, `palette-values` and `brightness-area`, and the performance and golden rows
  `budget-gpu-ms`, `budget-overdraw`, `tier-parity` and `golden-histogram`. A row whose input is absent is
  `NOT_AVAILABLE`, never PASS.
- A required performance or golden row that is `NOT_AVAILABLE` blocks the step; resolve the missing input (a capture
  field, a profile field, a golden anchor) instead of waiving it.
- A FAIL row sends the effect back to `compose` with the row ids and evidence. A lint of another recipe (its
  `inputs.recipe.sha256` differs from the capture's `recipe_sha256`) is STALE: capture and lint again.

## 7. Review (`review`; owner touchpoint 2, gate `vfx-visual-review`)

- Only after the critic and the lint have no FAIL, the owner opens the effect in Play mode with the review kit,
  `Tools~/vfxcli.py review <effect>` (planned in UnityVFX when this text was written: the capture and the contact
  sheet, the critique and the lint rows stand in until it exists): Showcase station, side-by-side sheet against the
  stored references, the critique, the lint and perf rows per tier, and a replay. The owner judges look,
  readability, overdraw and frame time. These stay `HUMAN_REQUIRED` in every check.
- The review binds one `vfx-asset` revision, so write that record first (section 8) with status `review` or
  `reviewed` and `binding_values: true`; any edit after the yes is another revision.
- After the owner's explicit yes for this asset revision, the run lead records it (see below). A change to the
  recipe, capture or textures after the yes makes the review STALE.

## 8. Record (`record`, lead `vfx`)

Write the `vfx-asset` from `templates/vfx/vfx-asset.md`: `asset_path` of the built effect, its content hash, the
stats, `checks` (include `vfx-lint` and the critique), and `sources` citing the `vfx-spec` and every gen-run. Production
evidence:

| Field | Value | Checked by |
|---|---|---|
| `capture.stats_hash` | SHA-256 of the capture's `stats.json` | `vfx-asset-capture` (equal to the file when found under a `Captures/` folder) |
| `capture.seed`, `capture.alive_peak` | the capture seed and `alive.peak` | `vfx-asset-capture` |
| `capture.contact_sheet_hash` | SHA-256 of `contact-sheet.png` | `vfx-asset-capture` |
| `style.profile_id`, `style.blob_revision` | the profile id and `git hash-object <profile>` | `vfx-asset-style-lint` |
| `textures[].gen_run_id`, `output_hash` | the approved gen-run and the output SHA-256 it recorded | `vfx-asset-textures` |
| `textures[].transform`, `game_texture_hash` | the `import-texture` transform and the written texture's SHA-256 | `vfx-asset-textures` |
| `lint.state`, `lint.report_hash` | the lint status and the SHA-256 of `vfx-lint.json` | `vfx-asset-style-lint` |

`vfx-asset-style-lint` recomputes the lint from the bound profile, recipe and capture; a different result, another
profile revision or a capture the report did not grade is FAIL, and a capture or report it cannot find is
NOT_AVAILABLE. A `.vfx` asset without capture evidence is HUMAN_REQUIRED. A texture whose gen-run is not approved
WARNs while the record is a draft and FAILs past it. Look, readability, overdraw and frame time stay HUMAN_REQUIRED.

## Approval after the owner's yes

Three gates end at the owner: `vfx-reference-approval` (`look-target`), `vfx-artifact-approval` (the `style`, direction
and spec approvals) and `vfx-visual-review` (`review`). At each the owner gives an explicit yes in chat and does
nothing else. Then the run lead (not a worker, not the critic, not the builder) records the yes and commits it:

1. Record it in the authoring repo.
   - `look-target`: for each gen-run, `python3 -B ${CLAUDE_PLUGIN_ROOT}/scripts/assetgen/assetgen.py approve-record
     --run <run dir> --by <principal>` (sets `run.md` to approved, writes
     `approvals/AGEN-<run id>/assetgen-approval-<rev>.json`); then, for each reference of the board,
     `python3 -B ${CLAUDE_PLUGIN_ROOT}/scripts/assetgen/approval.py approve-record --reference
     <authoring>/vfx/references/<ref-id>/ref.json --by <principal> [--note <text>]` (the option repeats: one call can
     take the whole board). It sets the top-level `status` of `ref.json` to `approved` (no other byte changes) and
     writes `approvals/<ref id>/vfx-reference-approval-<rev>.json` = `{artifact, gate, scope, rev, date, by, note}`,
     where `rev` is the git blob id of the approved `ref.json`: the record the plan's `look-target` step counts (a
     status set by hand, a record of another gate or one without a person's name does not count). It refuses a file
     that is not a `ref.json`, an agent name and a `--by` that is not a registered approver principal of domain
     `vfx`; one refusal writes nothing, also for the other references of the call.
   - `style` (and the direction and the spec): for each vfx-style profile, vfx-direction or vfx-spec revision the owner
     approved, `python3 -B ${CLAUDE_PLUGIN_ROOT}/scripts/assetgen/approval.py approve-record --artifact
     <authoring>/vfx/style/<profile>.md --by <principal> [--note <text>]` (a direction: `vfx/directions/`, a spec:
     `vfx/specs/`). It sets the document's status from `review` or `reviewed` to `approved` (no other byte changes) and
     writes `approvals/<id>/vfx-artifact-approval-<rev>.json` = `{artifact, gate, scope, rev, date, by, note}`, where
     `rev` is the git blob id of the approved document: the record the plan's `style` step counts for a binding
     profile and `artifact-trace` verifies. It refuses a document of another kind, a draft (it goes to `review`
     first), an agent name and a `--by` that is not a registered approver principal of domain `vfx`; a refusal writes
     nothing.
   - `review`: for the vfx-asset revision the owner saw, `python3 -B ${CLAUDE_PLUGIN_ROOT}/scripts/assetgen/approval.py
     approve-record --artifact <authoring>/vfx/assets/<effect>.md --by <principal> [--note <text>]`. It sets the
     asset's status from `review` or `reviewed` to `approved` and writes
     `approvals/<VFX id>/vfx-visual-review-<rev>.json` = `{artifact, gate, scope, rev, date, by, note}`, where `rev`
     is the git blob id of the approved asset: the record `artifact-trace` verifies and the plan's `review` step
     reads. It refuses a document that is not a `vfx-asset` (or one of the three kinds above), an agent name and a `--by` that is not a registered
     approver principal of domain `vfx` (registry `domains.vfx.approvers`); a refusal writes nothing.
2. Commit it: stage only the changed artifacts and their new records, and commit them together with `git commit -S`,
   signed with the owner's key (the approver key registered for the domain; its principal is `--by`). The message
   has no `Co-Authored-By` trailer naming an agent: `artifact-trace` rejects such an approval commit. Until that
   commit the checks report "approval present but not committed/signed". Do not edit the artifact or the record
   before it.

### Approval order (top-down)

Upstream pins are exact git blob ids that include the status line, so approving an upstream document changes its blob
and makes every downstream pin stale. The lifecycle of vfx-style, vfx-direction, vfx-spec and vfx-asset is `draft`,
`review`, `approved` (then `in-implementation`, `verified`, `released`; registry `artifact_lifecycles`). Approve
top-down, one level per signed commit, and never move `draft` to `approved` in one commit:

1. Profile: set status `review`, commit; then `approve-record --artifact` on the profile, signed commit.
2. Directions: `python3 -B ${CLAUDE_PLUGIN_ROOT}/scripts/assetgen/approval.py repin <direction files>` (rewrites each
   upstream rev to the current blob of that upstream id), set `review`, commit; then `approve-record --artifact`
   on each, signed commit.
3. Specs: `repin` the spec files, set `review`, commit; then `approve-record --artifact` on each, signed commit.
4. Assets: `repin` the asset files; they reach `approved` only through the `review` gate after the Play-mode yes.

Never tell the owner to commit, sign or run a command. Without the yes nothing is approved; a yes for one revision
does not cover another.
