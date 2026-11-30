---
name: asset-gen
description: Use when an image asset is to be generated with AI for the game - a 2D concept or sprite, an icon, a UI element part, a tileable texture, a 3D reference turnaround or an edit of a reference image - from a purpose, a game style and a ComfyUI workflow template, through a reviewed prompt, a comfy-mcp run, image QA and review, to a gen-run record a person approves and hands off. Not for hand-made art direction, specs or exports (art-2d, art-3d, ui-ux, vfx own those), not for Unity import (engineering), and never for approving a run.
argument-hint: "[asset to generate]"
allowed-tools: Bash(bash ${CLAUDE_PLUGIN_ROOT}/scripts/factory-context.sh:*), Bash(python3 ${CLAUDE_PLUGIN_ROOT}/scripts/assetgen/assetgen.py:*), Bash(python3 ${CLAUDE_PLUGIN_ROOT}/scripts/checks/artifact-quality.py:*), Bash(codex exec:*), mcp__comfy-mcp__server_info, mcp__comfy-mcp__validate_workflow, mcp__comfy-mcp__upload_file, mcp__comfy-mcp__run_workflow, mcp__comfy-mcp__job, mcp__comfy-mcp__fetch_outputs, mcp__comfy-mcp__nodes
---

# Asset generation (ComfyUI through comfy-mcp)

> **Prerequisite:** follow `rpg-factory:factory-core` for this task. If it has not run in this task yet, invoke it first. Honour the declared Factory mode: in `analyze`, `plan` and `review` apply this skill's workflow, rules and checklist to produce the analysis, plan or findings - change nothing; in `validate` only run and grade checks. Also invoke `rpg-factory:comfyui` first, in every mode (a `plan` or `analyze` task too, even when nothing will run): the template format, the comfy-mcp sequence and the image node's pitfalls are there, and a plan that skips them is wrong.

Task: $ARGUMENTS

`assetgen.py` below is `python3 ${CLAUDE_PLUGIN_ROOT}/scripts/assetgen/assetgen.py` (its docstring documents every
verb, the data layers and the run directory). `<A>` is the authoring repo root from the snapshot.

## Applies when / Not when

- **Applies:** generating or regenerating an image for the game with ComfyUI, reviewing a generation run, recording it as a `gen-run`, or tuning a purpose, style or workflow template in the game layer `assetgen/`.
- **Not when:** art direction, asset specs and exports (`art-2d`, `art-3d`), UI specs (`ui-ux`), effect specs (`vfx`), Unity import (engineering), or how ComfyUI, the template format and the image node work (`rpg-factory:comfyui`).

## Scope

Repo `authoring`, module `authoring.assetgen` (`assetgen/`): game layer `{purposes,styles,templates}/`, run directories `runs/<run-id>/`, style lock (`project.json`, `styles/<style-id>/` anchors and rejections). Core data (`templates/assetgen/`) changes only through a plugin task. Drives the handoffs `assetgen-to-art2d`, `-art3d`, `-ui` and `-vfx`. Effect textures use the vfx purposes `vfx-flipbook`, `vfx-trail`, `vfx-sprite` and `vfx-albedo-variation` (the vfx-style profile's `assetgen_style`), handed after approval to `rpg-factory:vfx` through `assetgen-to-vfx`.
**VFX art only:** the vfx purposes make art: shapes, flipbooks and albedo variation (`vfx-albedo-variation`). Data maps (noise, erosion, height, normal, flow) never go through AI: they come from the UnityVFX procedural generators with a provenance file (`rpg-factory:vfx-graph`). `vfx-noise-tileable` is a legacy purpose kept only so existing runs still resolve (its description says so: "Do not use for new runs"); never start a new run with it.

## Workflow delta

1. **Route and pick.** `factory-context.sh --domain assetgen` (lead, gates, the `comfy-mcp` and `codex` tool states).
   Invoke `rpg-factory:comfyui` now. Pick a purpose (`assetgen.py list --authoring <A>`, game layer first; ask when
   none fits) and the family. `<A>/assetgen/project.json` picks the style; without it pick one, or bootstrap a game
   style first when the user wants one (`rpg-factory:asset-style`). Run id `<slug>-NNN`,
   next free under `runs/` (`--run`: the id, under `<A>/assetgen/runs/` with `--authoring <A>`, or the path).
2. **Resolve.** `assetgen.py resolve --purpose P [--family F] [--style S] [--template T] [--max-outputs N] --authoring
   <A> --out <run>/spec.json`. A style outside `project.json` or a deprecated one is refused: `--style-override REASON`
   only when the user asks. It prints a summary (style lock, references, rejections, key params, warnings; an anchor of
   another family warns, and `anchor_family_fallback: false` in the purpose or `project.json` forbids one); `--verbose`
   or `--json` adds each field's and param's source file (game layer wins). A run directory copied under a new id needs
   `resolve --out` again (`filename_prefix`). The purpose's `constraints` (`scripts/assetgen/data/precedence.json`) win
   over the style's hints; `resolve` marks each overridden style hint (`spec.hints`), the prompt uses the purpose's. **Hybrid and local:** run `rpg-factory:comfy-desktop-setup` `--check` first and read its `gpu`, `torch` and `profile` rows, then add `--profile auto|<id the profile row printed>` (`scripts/assetgen/assetgen.py` `choose_profile`; `auto` reads the saved `hardware-profile.json`, the save step is in that skill). Never run a local template on a lower profile (resolve refuses it, also with `--template`); UNTESTED on RTX 5060. Detail: `rpg-factory:comfyui` Idioms "Hybrid and local runs".
3. **Prompt.** Write `<run>/prompt.md` (the prompt text only) from the purpose's `prompt.guidance`, `must_include`
   and `avoid` (`assetgen.py show --kind purpose <id> --authoring <A>`: an id like `image-edit` is both a purpose and
   a template, so always pass `--kind`), the style prefix and suffix, `spec.hints` (never an overridden one), the
   style's `forbidden`, the direction rejections and the user's subject. No text, logos or brands unless asked for.
   **Sheet mode** (experimental, icon and sprite grids): `assetgen.py sheet-hint --rows R --cols C` prints a prompt snippet (writes nothing; 1..8 per side, at least two cells) to paste into `prompt.md` before the prompt review.
4. **Prompt review (Codex).** `assetgen.py review-cmd --phase prompt --run <run>` prints a read-only `codex exec`
   command (absolute paths); run it as printed -> `<run>/review-prompt.json`. On `FAIL` fix `prompt.md` and review
   again, at most 2 fix rounds; still `FAIL` -> report `BLOCKED`, ask the user. `codex` not OK or failing: review
   it yourself against the same text (`review-cmd --json`, field `stdin`), verdict with its `binding` fields and
   `"by": "SAME_MODEL:claude"` - it grades `WARN`, never `PASS`; say so. A verdict binds the prompt, rendered params
   and images it saw: change any (a `render --param` too) and it is stale until it runs again.
5. **Render.** `assetgen.py render --run <run> [--param name=value]` writes `<run>/workflow.json` (API format, the one
   comfy-mcp runs; strict: an undeclared or missing param is an error) and `<run>/workflow.ui.json` (laid out for the
   ComfyUI frontend; the prompt node's title shows the prompt review state, `rpg-factory:comfyui`). `image-edit`: copy
   the original into `<run>/references/` (the image review binds its sha256), upload it (step 6), pass `--param
   reference_image=<name it returned>`. `render --run` copies and wires each selected anchor (`references/anchor-*`).
6. **Generate** (spends image credits: only when the task asks). comfy-mcp: `server_info` (ComfyUI up, image node present;
   an outdated `comfyui_9router` pack: report its version, never update or reinstall it; comfy-mcp or the node missing:
   `rpg-factory:comfy-desktop-setup`) -> `assetgen.py graph-lint --run <run>` (a local run: also the template with `--profile <resolved>`; exit 1: no `run_workflow`, report it) ->
   `validate_workflow` on `<run>/workflow.json` -> `upload_file` of each `<run>/references/*` file under its name ->
   `assetgen.py budget --run <run>` before each `run_workflow` (`scripts/assetgen/assetgen.py` `run_budget`: outputs plus the series' failed attempts against
   `resolve --max-outputs N`, default 4; exit 1 or `remaining 0` (at-limit): no `run_workflow`, stop and ask the user) ->
   `run_workflow` (wait) -> `job` until done -> `fetch_outputs` with `out_dir` `<run>/outputs`, then with `url_only=true`
   (free, read-only, same `prompt_id`): save the result verbatim as `<run>/fetch.json` (a batch: a JSON list of those results) -> `assetgen.py finalize --run
   <run> [--rows R --cols C] [--pixel-grid [--max-colors N]] [--discard-qa-fail]`: filter (PreviewImage files to `<run>/previews/`, excluded from budget), slice (only with `--rows/--cols`), fit (`qa.size.fit` pad: pads to the
   expected aspect, originals in `raw/`), defringe (alpha purposes, `defringe.json`; skipped with `--pixel-grid`), pixel-grid (only with `--pixel-grid`), embed (UI workflow into each PNG) and qa, in that
   fixed order (never `qa` before `embed`); it stops at the first FAIL naming the step, exits like qa and prints the budget
   line. **Batch** (several outputs): the image node returns one image per call (`n` is not honoured), so a batch is repeated `run_workflow` calls, `budget` before each, each `fetch_outputs` into `<run>/outputs`, then one `finalize`; `--max-outputs N` caps the series, and a batch beyond the request needs the user's yes. Optional: `assetgen.py publish --run <run> --comfy-url <URL>` uploads `workflow.ui.json` to Workflows > assetgen
   (`run_workflow` opens no tab; exit 3 if unreachable, blocks nothing). Tool not OK: render only, `NOT_RUN`; a person may
   run `workflow.ui.json` in ComfyUI and drop the PNGs into `outputs/`, then `finalize`. Never claim an unrun generation.
7. **Check the images.** `finalize` wrote `qa.json` (exit 0 PASS, 1 FAIL, 3 NOT_AVAILABLE); `style-*` rows are soft
   (`WARN`: report it; a style `FAIL` fails QA). `png-edge-fringe` FAIL (coloured low-alpha edge pixels): `qa.json`
   binds the outputs, so `assetgen.py defringe --run <run> --force [--alpha-floor N]` (lists the records it made stale),
   then `finalize` (`embed`, `qa`), then both image reviews again (`review-cmd --phase image`,
   `review-image-claude.json`); `finalize --force` for bound outputs needing fit or defringe. `review-cmd --phase
   image --run <run>`, run as printed -> `review-image.json` (SAME_MODEL fallback as step 4): its prompt states each
   output's true pixel size and attaches the anchors, the alpha composites `<run>/review/composite-dark.png` and
   `-light.png` (edges judged on both), a tileable purpose's `tile-2x2.png` (`/rpg-factory:assetgen review-cmd` adds
   `--no-write`: exit 2 on a missing or stale preview). Look at every PNG yourself (Read; alpha: the two composites)
   against the purpose's `image_rubric` (with anchors also the anchor and `Not repeated:` items) and write
   `<run>/review-image-claude.json` (review schema, `"by": "claude"`, binding from `review-cmd --phase image --json`);
   it never replaces the Codex review. **Review tier** (`scripts/assetgen/data/review-tiers.json`, applied by the
   checks): `icon`, `ui-element`, `texture-tileable` without selected anchors are light (your file optional, a present
   one still validated), the rest full (missing: WARN); the Codex prompt and image reviews are required in every tier.
   Neither review grades size or QA's other deterministic checks again. Any FAIL: fix the prompt or params and
   regenerate in a new run directory (next free NNN) with a new prompt review, at most 2 regenerations, then stop and
   report; failed attempts get no `run.md`; `manifest` lists them in `spec.trace.failed_attempts`. A service-caused FAIL
   (`rpg-factory:comfyui` Pitfalls): stop regenerating, `manifest` the last attempt with its QA FAIL visible, report.
   **Discard:** `assetgen.py discard --run <run> --output N|name --reason TEXT` moves one output to `outputs-rejected/` (never overwrites or deletes), appends `discards.json` and names the stale records (`qa.json`, image reviews: re-run them); it refuses an approved `run.md`, a blank reason and the last output. After a QA FAIL, `finalize --discard-qa-fail` discards the outputs with an output-specific FAIL row and grades the rest again (all failing: nothing discarded). `manifest` records `spec.trace.discarded` and a `- Discarded:` body line, `gen-run-outputs` checks them. `budget` counts `outputs/*.png` only, so a discard frees a slot: never discard to make room.
   **Pixel grid** (pixel-art style or purpose): `finalize --pixel-grid [--max-colors N]` (2..256, default 16; a structured style palette wins) detects the grid, downsamples to one pixel per cell, binarizes alpha and limits colours; originals in `outputs-raw/pixelgrid/`, record `pixelgrid.json`, QA row `png-pixel-grid` (no grid found: WARN, output untouched); 8-bit PNGs only (others skipped untouched with the reason); `png-size` grades a gridded output at its recorded source size.
   **Sheet:** `finalize --rows R --cols C` (or `slice --run <run> --rows R --cols C`) slices every output as one sheet at content gutters into `outputs/<stem>-r<R>c<C>.png`; the sheet moves to `sheets/`, `sheet.json` records hashes and boxes. All-or-nothing (a wrong cell count is a FAIL row and writes nothing); a sliced sheet counts as one generation for `budget`; `manifest` adds a `- Sheet:` body line.
8. **Record.** `assetgen.py manifest --run <run> [--title T]` writes `run.md` (`gen-run`, status `proposed`); never
   hand-edit it: fix the run, rerun `manifest`. Run the fast checks (validation delta). A person approves (gate below):
   only on their explicit yes in chat, quoted in the report. After that yes the run lead (never a task session, never
   without the quote) runs `assetgen.py approve-record --run <run> --by <their name> [--note T]` (writes the approval
   record and status `approved`) and commits `run.md` and the record in one SSH-signed commit (`git commit -S`) with the
   person's key, whose signer principal is that name (the registered approver `principal`); until then
   `HUMAN_REQUIRED`. `manifest` keeps `approved` only while `run.md` stays byte-identical. Then hand
   off to the lead of `spec.handoff_domain` through its contract (art2d, art3d, ui, vfx: `rpg-factory:art-2d`, `art-3d`,
   `ui-ux`, `vfx`) with the gen-run ID, output paths and SHA-256. Before approval the images are concept drafts only.
9. **Promote** a tuned purpose, style or template into the game layer (`extends` with only the changed fields) only
   when the user asks, then `lint`. **Style lock** (`rpg-factory:asset-style`): `promote-anchor` when a person
   picks an anchor, `reject` when a person rejects, `drift` after a style change.

## Rules

- The prompt author and the reviewer are different models; Claude writes, Codex reviews (domain doc
  `docs/architecture/domains/assetgen.md` "Same-model fallback (decision)").
- Model ids, sizes and quality are template or purpose params, never prompt text; a ComfyUI node reads its own
  provider settings, so nothing about the provider goes into `<A>/assetgen/`.
- Generated images reach production only through an approved gen-run and its handoff (`docs/architecture/domains/art2d.md`).
- comfy-mcp runs only `<run>/workflow.json` rendered from the purpose's template (core or game-layer `extends`), after
  `graph-lint` and a live `validate_workflow`; a `set_workflow_slot` patch or hand edit runs only after a new `render`;
  no free-form graph (gallery templates, `generate_image`): `rpg-factory:comfyui` Idioms "Authoring rule". Never install a pack (`install_node`), download a model (`download_model`, a manual download, the cut-out node's first-run weight) or update ComfyUI without the user's yes: list what is missing and ask, never swap a model silently.

## Generated & protected paths

- `<run>/spec.json`, `workflow.json`, `workflow.ui.json`, `references/anchor-*.png`, `outputs-raw/` (`pixelgrid/`), `outputs-rejected/`, `sheets/`, `raw/`, `previews/`, `defringe.json`, `pixelgrid.json`, `sheet.json`, `discards.json`, `finalize.json`, `qa.json`, `review/*.png` (tile and composite previews), `run.md`: `assetgen.py`.
- `<run>/review-prompt.json`, `review-image.json`: the reviewer's (`-o` of the printed command); `review-image-claude.json`, `fetch.json`: yours.
- `<run>/outputs/*.png`: comfy-mcp `fetch_outputs`, then only `finalize` or `discard` (filter to `previews/`, slice, fit, defringe, pixel-grid, embed); the SHA-256 after it is the record.
- `approvals/AGEN-<run_id>/`: `approve-record` after a person's explicit yes in chat (quoted); the run lead then makes the SSH-signed commit with the person's key.
- `assetgen/styles/<style-id>/anchors/`: `promote-anchor` writes `proposed`; only a person sets `active`,
  `approved_by`, `approved_on`. `rejections/`: `reject`, on a person's word.

## Validation delta

- Fast: `artifact-lint`, `artifact-trace`, `assetgen-quality`, `assetgen-lint` (`assetgen.py lint --authoring <A>`)
  (`python3 ${CLAUDE_PLUGIN_ROOT}/scripts/checks/artifact-quality.py <A> --registry ${CLAUDE_PLUGIN_ROOT}/registry.json --domain assetgen --json`).
  Read `gen-run-prompt-review`, `-image-review`, `-claude-review`, `-qa`, `-outputs`, `-provenance`, `-style`, `-refs`;
  resolve every `FAIL` (`-claude-review` only WARNs: your visual review stale, or missing in the full tier).
- comfy-mcp `validate_workflow` is the live node check (without comfy-mcp generation is `NOT_RUN`). `qa.json` state per
  output; size follows the purpose's size mode (`rpg-factory:comfyui`); a `SAME_MODEL` review: `WARN`, named.

## Human gates

- `assetgen-approval`: a person approves the gen-run; stop at `proposed` and ask. The decision is the person's and no
  agent approves on its own: `approve-record` and the SSH-signed commit with the person's key run only after their
  explicit yes in chat, quoted in the report, and only the run lead runs them; a task session stops at `proposed`.
- Anchors: a person picks and activates them; `project.json` and a new style version only on the user's request.
- Generating spends credits on the user's provider; a batch beyond the task's request or over `budget` needs their yes.

## Review checklist

- [ ] Purpose, style and template fit the asset; the game layer was used when it has the id.
- [ ] `prompt.md` follows purpose and style, no overridden style hint; Codex-reviewed (or a marked SAME_MODEL fallback).
- [ ] `workflow.json` graph-linted and validated live; `budget` OK (remaining > 0) before each run, no discard used to make room; outputs passed through `finalize` (never a skipped embed); a pixel-art run used `--pixel-grid`.
- [ ] QA PASS for every output (alpha: `png-edge-fringe`, edges judged on both composites by both reviews).
- [ ] Codex image review present; `review-image-claude.json` per the tier; their findings agree or are listed.
- [ ] Style lock: the project's style (override only on request), anchors uploaded and judged, no anchor activated by an agent.
- [ ] `run.md` `proposed` (failed attempts have none, in `spec.trace`), checks pass, no handoff before human approval.

## Report additions

Run id and gen-run ID, purpose / style / template with their layer, the prompt, the prompt and image review states and
reviewers (SAME_MODEL named), the review tier, tool states (comfy-mcp, codex), outputs (path, size, SHA-256), QA table,
your visual findings, budget line, regenerations and failed attempt ids, discards (output, reason), finalize (defringe state, pixel-grid state, sheet rows x cols, a FAIL's step), style
ref, family, override, selected anchors (cross-family named), drift items, publish state, an outdated `comfyui_9router`
pack, record status, approval (the person's quoted yes, committed and signed or not) and handoff target. A local or hybrid run adds the profile (`spec.profile`: id, source), the local models (`spec.generation.local`: checkpoint, LoRAs, hashes or "unverified") and the seed, and states "UNTESTED on RTX 5060" with no VRAM, timing or quality claim until the user confirms.

## Tools

- `comfy-mcp`: step 6 (server_info, validate_workflow, upload_file, run_workflow, job, fetch_outputs). Not OK: render only, `NOT_RUN`.
- `codex`: the prompt and image reviews (steps 4, 7) through `codex exec`. Not OK: the marked `SAME_MODEL:claude` review.
