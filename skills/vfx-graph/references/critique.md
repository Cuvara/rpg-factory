# Graded self-critique of a VFX Graph effect

The critique an engine leg (and the `vfx` lead) applies to a captured effect before the person's Play-mode review
(gate `vfx-visual-review`). It never replaces that review, and the lead (`unity-package` or `vfx`) owns the gates.

Attribution: sections A, B and D are adapted from scenario-labs/skills
`skills/game-engines/unity/scenario-unity-vfx` (`references/critique.md`, `references/expert-notes.md`),
https://github.com/scenario-labs/skills, MIT License (Copyright (c) 2026 Scenario Inc.). The three parts
(Numbers, Fixed-time frames, Honesty) and rows A7, A8, B15, B16, D7-D9, C-23 and C-24 adapt scenario-labs/skills
`skills/game-engines/godot/scenario-godot-vfx/references/critique.md` at commit 0a105d2 (MIT, same copyright);
lines marked [godot critique] name its row. Lines marked [vuthelong craft] adapt vuthelong/unity-csharp-skills
`plugins/rendering-vfx/skills/particle-vfx-authoring/references/craft.md` (MIT, Copyright (c) 2026 vuthelong, at
commit 4beee0f; itself adapted from patch-gg/pixelfx, MIT, Copyright (c) 2026 Patch); [vuthelong mobile] marks the
mobile defaults of `particle-vfx-authoring/SKILL.md` "Commands" at the same commit. Lines marked [pixelfx bar] adapt
"The bar" of patch-gg/pixelfx (https://github.com/patch-gg/pixelfx, MIT, commit 5294518), the craft rules it takes from
Sprite Fusion by Hugo Duprez (MIT): rows B17-B20 and the added lines of B2 and B5. Licenses, commits and file
hashes: `THIRD-PARTY.md` at the plugin root. The timing values marked [wgf game-feel] cite the web-game-factory
`game-feel` timing table. Bracketed names are the source's own attribution (talks and videos listed in the source's
`references/sources.md`); [added] is this plugin's rule.

Version note: the sources target Unity 6.3 and VFX Graph 17.3, mostly the Particle System (Shuriken) with their own
measuring helpers, and Godot for the three-part rubric. This page is rewritten for the VFX Graph line of registry
fact `unityvfx-vfx-graph-version` (17.6 when written) and for com.cuvara.vfx. Changed in the adaptation:
Shuriken-only checks (vertex streams, Custom Data, Order in Layer, Sorting Fudge, uber-shader keywords) became VFX
Graph attributes, outputs and render order; the sources' helpers (VfxBudget, ut_vfx, VfxAudit, VfxStress,
CaptureEffect, VfxSeed, `gd_review`, `gd_vfx`, `fit_aabb`) and their observation numbers (P-numbers) became our
evidence (`capture` `stats.json` and frames, `inspect`, `/rpg-factory:vfx-lint` rows, `describe`), or a
human-review item where we measure nothing; thresholds the sources measured with their own tools were dropped; the
Unity source's budget section C is replaced by the vfx-lint budget rows (section E below); its mistakes table (its
F) is not copied. Godot-only rows (kit parse, project settings, Jolt, renderer logs, `Engine.time_scale`) have no
counterpart here. Re-check the VFX Graph behaviour named here when the fact moves. UnityVFX
`Documentation~/AUTHORING.md` "Pitfalls" stays the module's copy: it is cited by section, never repeated.

## How to grade

- **Grades.** Grade every row with exactly one of `PASS`, `WARN`, `FAIL`, `N/A` or `NOT_RUN` (the grade enum of
  `docs/schemas/vfx-critique.schema.json`). `N/A` carries a `note` with the reason. `NOT_RUN` is never a pass: the
  part it sits in is not graded, and an A or B row that is `NOT_RUN` blocks the Play-mode review.
- **Evidence.** Each grade names what decided it: a capture frame (`frame-<t>.png`, t) or a number with its unit (a
  `stats.json` field, an `inspect` field, a vfx-lint row value), plus the recipe op id where one applies. A grade
  with no evidence is not a grade.
- **Order.** Part 1 (Numbers, no eyes needed), then Part 2 (Fixed-time frames, look at them), then Part 3
  (Honesty). A FAIL in Part 1 is fixed before Part 2 is graded: frames of a broken build or of another recipe grade
  nothing.
- **Row ids are stable.** A1-A8, B1-B20, C-1 to C-25, D1-D9 and E keep their meaning across revisions; a new row
  takes the next free id of its section and an id is never reused. The section letter is the row's class (A
  gameplay read, B craft, C build and evidence, D VFX Graph specific, E budget).
- **Compare with the references.** The effect's `vfx-direction` names one stored reference frame per phase
  (anticipation, contact, spread, decay; `meta.phases`). Put each reference next to the capture frame at the same
  phase and write per row what the reference shows and what the capture shows. A capture with more `times` around
  the contact frame (up to 64) is cheap; 8 even samples miss a 0.1 s flash.
- **"Reads" or "looks fine" alone is never a PASS.** Name the layer, the frame and the difference to the reference.
- **A reference frame missing from the direction** makes every row that needs it `NOT_RUN` with the note
  `needs context: <phase> reference frame`, never a PASS: ask the `vfx` lead for it.
- **Any FAIL in A (gameplay read) or B (craft) sends the effect back to the recipe**; it is not reported as done
  and not handed to the Play-mode review. A WARN is reported with its reason.
- **Record:** write `critique.json` next to `stats.json` in the capture folder and copy its rows as a table into
  the leg's report. The schema `docs/schemas/vfx-critique.schema.json` (`rpg-factory.vfx-critique/1`) is
  authoritative and allows no other property. Top level, all required except `effect` and `date`:
  - `schema`: the constant `rpg-factory.vfx-critique/1`.
  - `stats_hash`: the SHA-256 (lowercase hex) of the `stats.json` the critique graded; it must equal the asset's
    `spec.capture.stats_hash` and the SHA-256 of the resolved `stats.json`. A new capture makes the critique STALE:
    grade the new capture again.
  - `grader_session` and `builder_session`: two non-empty ids that differ (C-25).
  - `references`: at least one reference id or path the grader compared the capture with (the direction's reference
    frames, golden anchors).
  - `rows`: at least one row; optional `effect` (effect id or project path) and `date` (date-time).
  Each row has `id`, `tier` (enum A, B, C, D) and `grade` (the grade enum above), plus optional `evidence` and `note`.
  `evidence` is either `{"frame": "<file>"}` (a `stats.json` `frames[].file` or the contact sheet file; any other
  name FAILs) or `{"number": <value>, "unit": "<unit>"}` (`unit` optional in the schema, always give it here).
  `tier` is the row class, with one mapping: row E records `D`. The record has no recipe hash field: the recipe is
  bound through the capture (C-14).
  The asset's `spec.critique` is `{path, sha256}` of the file. Check `vfx-critique` requires the checklist
  **A1-A6 and B1-B14**, each at its fixed tier A or B (`$defs.required_rows`); a missing or mis-tiered required row
  FAILs. A7, A8, B15-B20 and the C, D, E rows are advisory for presence, but a recorded row of tier A or B follows
  the same rules, so leave an advisory A or B row out of the record when it was not run and name it `NOT_RUN` in the
  report. The check FAILs on: a `stats_hash` mismatch, a duplicate row id, an A or B row graded `NOT_RUN`, an A or B
  row graded `N/A` without a `note`, an A or B row graded anything but `N/A` without `evidence`, any row graded
  `FAIL` (any tier), a grader equal to the builder, or a `spec.critique.sha256` that no longer matches the file. A
  `WARN` row is reported, not failed; a C or D row graded `NOT_RUN` is a warning. No critique at all FAILs unless the
  asset's status is draft, rejected, blocked, superseded or deprecated.

## Part 1. Numbers (no eyes needed)

Rows graded from numbers only, before any frame is opened: section C (C-1 to C-22), A4 (in and out in time), the
numeric half of A2 (luminance and HDR peak), section D and section E. The four numbers the Godot rubric requires
[godot critique A4, A5, A8, A9] are D3 (bounds), D7 (lifecycle back to baseline), D8 (overdraw p99 per quality
tier) and D9 (GPU p95 per quality tier).

"Tier" means three things here: the row class (the `tier` field of a critique row, above), the importance tier
(`tier:` tag in `meta.tags`: primary, secondary, ambient; it sets brightness) and the quality tier (Low, Medium,
High; it sets the layer count and the GPU and overdraw budgets).
Per-quality-tier numbers come from the capture v2 fields listed at the top of `scripts/vfx/vfx_lint_rules.py` and
are graded by the vfx-lint rows named in its `RULES`; until a capture reports a field, its row is `NOT_RUN`.

#### Capture v2 lint rows

Ten vfx-lint rows (`scripts/vfx/vfx_lint_rules.py`, fields of `docs/schemas/vfx-capture.schema.json`) measure what
the rubric used to leave to the eye. Run `vfx-lint` with `--stats` (and `--golden <dir>` for the last row), copy each
row's state and evidence into the critique row it feeds, and never regrade it by eye: PASS, WARN and FAIL carry
over, and a `NOT_AVAILABLE` row (profile field or capture field absent) is `NOT_RUN` here with the row's own
reason, never a PASS. Luminance is luma Y' = 0.2126 R' + 0.7152 G' + 0.0722 B' of the 8-bit sRGB-encoded channels
divided by 255 (not linearized, alpha ignored), over every captured frame of the High pass.

| vfx-lint row | Capture v2 fields it reads | Profile field | Feeds |
|---|---|---|---|
| `layer-count` | `quality_tiers.<highest captured>.layers[]` (`name`, `role`); the recipe tag `tier:` | `layer_count.<tier>` (`min`, `max`) | B1 |
| `value-structure` | `luminance.core`, `luminance.fringe` | `value_structure.min_core_to_fringe_ratio` | B2, A5 |
| `white-reserved` | `luminance.near_white_fraction`, `luminance.near_white_outside_core_fraction` (`near_white_threshold` is evidence) | `white_reserved` (`max_near_white_fraction`, `max_outside_core_fraction`, default 0) | A2, A3 |
| `palette-values` | `colors[]` (`srgb`, `share`) | `value_bands[]` (`name`, `min`, `max`, luma 0..1; greys too) | B15, A2 |
| `brightness-area` | `luminance.mean_lit` x `luminance.lit_fraction`; the recipe tag `tier:` | `brightness_area.<tier>.max` | A2 |
| `budget-gpu-ms` | `quality_tiers.<q>.gpu_ms.p95`, `gpu_platform` | `perf_budgets.<platform>.<q>.max_gpu_ms_p95` | D9 |
| `budget-overdraw` | `quality_tiers.<q>.overdraw.p99` | `perf_budgets.<platform>.<q>.max_overdraw_p99` | D8 |
| `timing-loop` | `meta.phases` (exactly `onset`, `sustain`, `fade-out`: a loop recipe), `meta.duration_seconds` | `timing.loop` (bands of the three phases); `timing-ratios` is NOT_AVAILABLE for a loop recipe | A4 |
| `tier-parity` | `quality_tiers.<q>.layers[]` of two or more passes | none | A8 |
| `golden-histogram` | `luminance.histogram` (equal-width luma bins, all frames summed) | `golden` (`max_histogram_distance`, `dir`) | A3 (look drift) |

`<q>` is a quality tier (High, Medium, Low); `<tier>` an importance tier (primary, secondary, ambient). A row whose
profile field or capture field is absent is NOT_AVAILABLE, not a FAIL.

### C. Build and evidence

Each item names where the fact comes from. Grade them before A and B: evidence of another recipe grades nothing.
The ids follow the order of the items; C-19 and C-23 to C-25 are the honesty rows of Part 3.

#### Source and build

- **C-1** The recipe is the change: `<Name>.vfx` differs only because its recipe changed, and no `.vfx`, `.prefab` or
  `.meta` YAML was written by hand (`Effects/README.md`; registry rules of `unityvfx.effects`).
- **C-2** Layout and names: `Effects/<Name>/` in PascalCase, recipe `id` kebab-case, textures `<Name>_<Purpose>.png`,
  shared pieces in `Library/` (`Effects/README.md`).
- **C-3** The recipe validates against `Schemas~/vfx-recipe.schema.json` and every type, variant, setting and slot
  name is a `catalog` name (an unknown name is a build error, not a warning).
- **C-4** The build result is `ok` with no `compile_errors` and no `compile:` warnings (a `Recorded` bounds warning
  means `boundsMode` was left at its default); `guid_stable` true for an existing asset.
- **C-5** Graph identity is checked by `describe_sha256` (build, apply, inspect), not by the `.vfx` file hash.

#### Graph

- **C-6** Each system is spawner -> Initialize -> Update -> output(s) with flow links; `capacity` and `boundsMode`
  (`Manual` with a box, or `Automatic`) are set on Initialize (AUTHORING.md "Catalog listed no settings for
  Initialize although `capacity` is set there", "The default bounds mode warns on every build").
- **C-7** Random vector attributes that should fill a volume use `PerComponent`, not `Uniform` (AUTHORING.md
  "Pitfalls").
- **C-8** Colours are linear values as VFX Graph stores them; HDR peaks match the tier in the style profile
  (`inspect` `hdr_colors` `intensity` = log2 of the peak; `vfx-lint` row `hdr-intensity`).
- **C-9** Output: `blendMode` intended (`Additive` for glows, `Alpha`/`AlphaPremultiplied` for smoke), `inspect`
  `effective.sorted` and `soft_particles` as intended, shader present (`inspect` `outputs[].shader`).
- **C-10** Exposed properties have clear names and categories; a prefab's overrides match an exposed name
  (`inspect` warns on an orphan override). A chain effect exposes `SourcePosition` / `TargetPosition0..7` /
  `HopCount` for `ChainLightningBinder` (`Runtime/ChainLightningBinder.cs`).
- **C-11** `meta.duration_seconds`, `meta.phases` and `meta.tags` (`element:`, `tier:`) are set for capture and lint
  (`scripts/vfx/vfx_lint_rules.py` docstring).

#### Textures

- **C-12** Imported with `import-texture` from the approved generation; `source_sha256` and `output_sha256`
  recorded.
- **C-13** Power-of-two size within the profile's limit, `srgb` for colour and `linear` for masks, noise and flow,
  `premultiply` before `resize_pot` for straight-alpha colour, a `flipbook` grid that divides the size
  (AUTHORING.md "Texture import"; `inspect` `textures[]` `srgb`, `size`, `estimated_bytes`).

#### Capture evidence

- **C-14** A capture exists for the current recipe: `stats.json` `recipe_sha256` equals the recipe file's SHA-256.
- **C-15** Camera, lighting and seed are the style profile's `capture` values (`vfx-lint` row
  `capture-conditions`).
- **C-16** The reviewer looked at `contact-sheet.png` and the reference frames side by side and graded A and B
  (readability at gameplay distance, colour over life, day and night if the profile asks), not only the numbers.
- **C-17** `alive.peak` below every system's `capacity`; `duration_seconds` close to `meta.duration_seconds` (null
  only for a looping effect); `bounds` inside the intended area.
- **C-18** A second capture with the same seed gave the same `alive` counts when determinism is claimed.
- **C-19** Anything not run (Sandbox unavailable, `unity-mcp-cli` missing) is `NOT_RUN` with the exact command
  (Part 3).

#### Runtime and Showcase

- **C-20** The prefab holds the `VisualEffect` (and a `ChainLightningBinder` when it needs source and targets); a
  `VfxLibrary` entry has the id, prefab, duration and tags, and `VfxLibrary.Validate()` reports nothing
  (`Documentation~/SHOWCASE.md`, "Add an effect").
- **C-21** Scene and library edits were made through Unity in the Sandbox (`Assets/Showcase` junction), so the
  committed `.meta` files stay; a library reference set by script was checked in the saved scene (AUTHORING.md
  "Pitfalls").
- **C-22** The EditMode and PlayMode tests that cover a changed verb or runtime type ran on the open Sandbox, or are
  `NOT_RUN` with the command.

### D. VFX Graph specific [docs; Orson Favrel]

- **D1 Contract.** Every exposed property and event the game uses exists with the right type: `inspect`
  `exposed_properties[]` (`name`, `type`, `category`, `overrides`), the event contexts in `describe`; a prefab
  override names an exposed property. Gameplay code caches property ids instead of strings per frame: a code
  review item for the client leg.
- **D2 Capacity.** `stats.json` `systems[].peak` close to but under `systems[].capacity`, not 10 x over-allocated
  [Orson Favrel: memory is stored attributes x capacity]; vfx-lint `budget-capacity` and `budget-alive` against
  the profile. A system fed by GPU events reports an unreliable count (`capture.md` "Determinism and limits").
- **D3 Bounds and culling.** `boundsMode` `Manual` with a box that holds every frame of the effect (`stats.json`
  `bounds`; nothing clipped at the frame edge of the stage), or `Automatic` with its reason in a recipe `comment`
  (it recomputes bounds every frame); never the `Recorded` default. Culling after the camera turns away and no
  popping at screen edges: a human-review item in the Showcase [docs; Orson: bounds too big disable culling;
  godot critique A4: the box encloses every live frame].
- **D4 Instancing kept.** No Output Event Handler and no `Output Mesh` context (it differs from a particle mesh
  output) unless needed: they disable instancing (`inspect` `outputs[].type`) [docs]. A light pulse is driven from
  a script beside the effect, not from an output event [Orson]. Batched and unbatched counts are not measured.
- **D5 Waits.** Counts only from `capture`, which holds the effect for `settle_frames` (at least 62) before each
  read; never read `aliveParticleCount` yourself, and treat -1 as unknown [observed in the source; AUTHORING.md
  "`aliveParticleCount` lags by up to 60 frames"].
- **D6 Hygiene.** No `Recorded` bounds, capacity near the alive peak (D2), sorting off where order does not matter
  (`inspect` `outputs[].effective.sorted`; dense dark smoke) [Orson], at least one exposed property; child spawns
  gated (dust only on the first collision, not one cloud per pebble) [Orson].
- **D7 Lifecycle back to baseline [godot critique A5].** After N plays of the prefab (N at least 3, two of them
  overlapping), the alive count returns to 0 and the count of live `VisualEffect` instances returns to the count
  before the first play: a pooled instance goes back to its pool, a one-shot is destroyed after its duration, a
  loop stops when its owner stops it. Evidence: the capture or PlayMode test that counts instances before and after
  (number, unit `instances`). No vfx-lint row measures it. The single-capture `alive.samples` reaching 0 is A4, not
  this row.
- **D8 Overdraw p99 per quality tier [godot critique A8].** The 99th percentile of the per-pixel overdraw count
  over the effect's frames, per quality tier, from the URP overdraw measurement of capture v2. Measured by vfx-lint
  `budget-overdraw`: `quality_tiers.<q>.overdraw.p99` against `perf_budgets.<platform>.<q>.max_overdraw_p99` on every
  platform the profile budgets. Copy its number (unit `overdraw per pixel`). Low never heavier than Medium, Medium
  never heavier than High: a human read of the three numbers, the row does not compare tiers. Row `NOT_AVAILABLE`
  (no profile cell or no capture field): `NOT_RUN`.
- **D9 GPU p95 per quality tier [godot critique A9].** The 95th percentile of GPU milliseconds per frame, per
  quality tier, on the same device, graphics API, quality tier and camera. Measured by vfx-lint `budget-gpu-ms`:
  `quality_tiers.<q>.gpu_ms.p95` against `perf_budgets.<platform>.<q>.max_gpu_ms_p95`, graded only on the capture's
  `gpu_platform` (the row lists the other platforms as not graded: they stay `NOT_RUN`). A number from the Editor is
  labelled as an Editor number, never a device number; Android counts only on Vulkan (VFX Graph does not run on
  GLES3). Name the empty-stage baseline when the capture does not subtract it. Row `NOT_AVAILABLE`: `NOT_RUN`.

### E. Budget

The source's measured budgets (overdraw, draw calls, frame time, its particle and texture limits) are not copied:
the limits are the style profile's, graded by vfx-lint `budget-capacity`, `budget-systems`,
`budget-texture-memory` and `budget-alive`, and per quality tier by `budget-overdraw` (D8) and `budget-gpu-ms` (D9)
from the profile's `perf_budgets`. Draw calls are not measured by `capture` (`capture.md` "Determinism and limits"): a human-review item, never a
PASS. A profile with no Low-tier budget yet is graded against the mobile defaults [vuthelong mobile]: at most 60
alive particles at the peak (more than 120 is FAIL), textures at most 512 px; such a grade is at best WARN and says
which defaults it used.

## Part 2. Fixed-time frames (look at them)

### Frame set

Capture every quality tier with the profile's camera, lighting and seed and the same `delta_time` (1/60 s) at fixed
times from the effect's start [godot critique B]: 0.03, 0.1, 0.2, 0.35, 0.6, 1.0, 1.5 and 2.2 s (those inside the
duration, plus the last frame), each `meta.phases` start, and three consecutive frames (1/60 s apart) around the
contact frame. A projectile also at mid-flight and at impact. Equal times across tiers and revisions make frames
comparable; a reference frame is compared with the capture frame of its phase.

The four frame rows the Godot rubric requires [godot critique B1, B2, B3, B9] are A7 (read order), A3
(silhouette), B3 (popping) and A8 (tier parity); every other A and B row is graded on the same frames.

### A. Gameplay read [Jason Keyser; Nikola Damjanov]

The review question is always "can the player tell what is happening, where the danger is, and whether it is
still active" [Keyser].

- **A1 Primary shape = gameplay boundary.** The primary layer's edge at the contact frame sits at the gameplay
  radius or path of the `vfx-spec`, read against the capture stage's grid (`gameplay` camera); secondary layers
  (glow, sparks, dust) may cross it but read as secondary [Keyser: the visual boundary equals the damage boundary].
  A chain bolt starts at the source socket and ends at each target socket (`stats.json` `binders`, `characters`).
- **A2 Brightness follows importance.** `tier:` tag in `meta.tags`; vfx-lint `hdr-intensity` (HDR peak inside
  the style profile's band for the tier); `max_luminance` and `mean_luminance` of the contact frame against other
  effects captured with the same camera, lighting and seed; vfx-lint `brightness-area` (mean lit luminance x lit
  share of the frame under the tier's `brightness_area` cap), `white-reserved` (near-white share of the lit pixels
  under `white_reserved`) and `palette-values` (sampled colours inside the profile's `value_bands`). A frequent
  effect is never brighter than a rare damaging one; ultimates are "in and out fast" [Keyser].
- **A3 Reads in context.** On the contact sheet at `gameplay` distance, under `day` and `night` (the profile's
  lighting set): one clear focal point and a strong silhouette at the busiest frame, not mush [Nordeus; vuthelong
  craft]; not a white blob from stacked additive HDR, not a flat card [godot critique B2]; not lost against the
  day backdrop, not a white blow-out at night (`max_luminance` at 1 over a large area of the frame; vfx-lint
  `white-reserved`, `golden-histogram` for a look that drifted from every approved effect). Many copies at
  the game's real spacing: capture cannot stage them, so this is a human-review item in the Showcase [Keyser:
  context sets the amount].
- **A4 In and out in time.** `stats.json` `duration_seconds` close to `meta.duration_seconds`; `alive.samples`
  reach 0 when the effect ends; vfx-lint `timing-sum` and `timing-ratios` PASS (a loop recipe: `timing-sum` and `timing-loop`). A loop ends when its gameplay state
  ends; lingering makes players wonder whether it still deals damage [Keyser].
- **A5 Value and contrast at the head.** The hottest, most contrasted point is where gameplay acts: the bolt core,
  the impact point, a projectile's head; the trail or glow falls off behind it, stays attached and fades [added,
  from Nordeus; godot critique B7].
- **A6 Orientation from gameplay data.** Ground marks and rings lie on the ground (`side` camera frame), a hit
  faces the surface normal, nothing is cut by the ground plane; sparks do not pass through the floor, debris does
  not float or stick [Gabriel Aguiar; godot critique B5, B6].
- **A7 Read order [godot critique B1].** Across the fixed frames the layers peak in sequence: flash, then core,
  then sparks and smoke or dust, then the aftermath (mark, debris, embers), matching `meta.phases` and the
  direction's reference frames. FAIL when every layer peaks on the same frame, or when smoke or dust covers the
  core in the spread frames (around 0.2 s for a hit). The frame that sells the hit lands within 0.05-0.1 s of the
  contact time [vuthelong craft].
- **A8 Tier parity [godot critique B9].** At the same fixed times, Low and Medium keep High's read order (A7),
  phase timing and silhouette with fewer layers or particles: a lower tier drops layers, never adds one or swaps a
  layer's role. The vfx-lint `tier-parity` row measures that half from `quality_tiers.<q>.layers[]` (FAIL when a
  lower pass adds a layer name the higher pass lacks or gives a layer another role; it lists the dropped layers);
  read order, timing and silhouette stay on the frames. Evidence: the row result plus one frame per tier at the
  contact and spread phases. Parity without the frames of each tier is `NOT_RUN` (C-24).

### B. Craft [Sirhaian; Gabriel Aguiar; Hovl; Truempler; Orson Favrel; pixelfx bar: patch-gg/pixelfx, Sprite Fusion by Hugo Duprez]

- **B1 Layers, one job each.** Flash, core, shockwave, sparks, debris, smoke or dust, ground mark: each is its own
  output (named by its job in the recipe `label`, so `inspect` `outputs[].label` lists them) and visible in the
  stepped frames with a reason to exist [Sirhaian, Gabriel]. vfx-lint `layer-count` grades the number of layers
  against the profile's `layer_count` for the tier. "A good hit is 4-7 layers ... One emitter with a nice
  texture looks like a sticker" [vuthelong craft].
- **B2 Contrast.** A white-hot core (small, additive, short) over a tinted glow (bigger, softer, lower alpha) over
  the coloured body; saturated colour only at the edges and in what fades last [vuthelong craft]. vfx-lint
  `value-structure` grades core luminance over fringe luminance against `value_structure`. No big flat area of one
  saturated colour: a saturated fill with no value change inside it is FAIL, the area is hot in the middle and
  darker or tinted at the rim [pixelfx bar]; read it on the peak frame and on `luminance.mean_lit` over
  `luminance.lit_fraction`. A dark or
  alpha-blended body under the additive layers so they have contrast; the glow draws last [Sirhaian]. Draw order
  is the asset's Output Render Order (asset inspector), which `inspect` does not report: a human-review item, with
  the frame that shows the order.
- **B3 Never pop.** Every layer fades in and out (colour or alpha over life, `Composition` `Multiply` after a Set
  [Gabriel], or erosion); no frame where a layer appears or vanishes at full opacity, except the contact flash
  [consensus; vuthelong craft: alpha from 0 over the first 5-10 %]. Also FAIL: a ring that stops growing before it
  has faded, a trail tail that jumps [godot critique B3].
- **B4 Randomness.** Ranges on size, angle, lifetime, velocity and `texIndex` on every layer (recipe `Random`
  blocks, `PerComponent` on vectors); captures with two seeds differ [consensus].
- **B5 Motion.** No linear curves except loops (recipe `AnimationCurve` values); fast and slow elements mixed;
  something always moving; sparks fast, stretched and shrinking; dust swells and slows (drag); debris tumbles and
  falls; fast in, slow out [Nordeus, Sirhaian; vuthelong craft]. Sparks stretch with their speed (length follows
  velocity, so a slowing spark shortens to a dot), fall under gravity and bounce off the ground they hit, losing speed
  at each bounce; a spark that keeps one length, flies straight and never lands is FAIL [pixelfx bar]. The source's
  speed-contrast ratio is dropped: judge it on the frames.
- **B6 Flipbooks.** A variant sheet gives one random fixed cell per particle (`texIndex` set once in Initialize);
  an animated sheet plays with frame blending (output UV mode with flipbook blend; take the setting name from
  `catalog`) and a decelerating rate, fast at the start, slow at the end [Truempler, Sirhaian]. `inspect`
  `outputs[].effective.flipbook`; vfx-lint `texture-flipbook-grid`.
- **B7 Texture.** Clear shape, a range of values, soft edges from motion blur rather than Gaussian, nothing
  touching the cell border [Sirhaian]; masks, noise, flow and normal data imported linear (`inspect`
  `textures[].srgb`; vfx-lint `texture-color-space`); size from the closest screen coverage, checked on a `close`
  camera frame (the source's texel ratio is dropped: a human-review item) [Truempler]. The data matches the job:
  a crack is albedo, height and normal of a dark fissure, not a glowing line [added].
- **B8 Hard intersections.** No straight cut where smoke, dust or a ring meets the ground: soft particles on those
  outputs (`inspect` `outputs[].effective.soft_particles`; needs the depth texture) [added; Gabriel uses soft
  particles 0.5].
- **B9 Lighting fit.** Emissive energy (core, glow, sparks, arcs) unlit; non-emissive media lit: dust and smoke
  Six-way Smoke Lit or a lit quad, debris a lit mesh, marks a lit decal [Orson Favrel]. Evidence: `inspect`
  `outputs[].type` and `shader`; vfx-lint `output-type`; the `day` and `night` captures: lit dust changes with the
  light, flat unlit dust does not.
- **B10 Variation per instance.** Consecutive instances differ: the prefab's `VisualEffect` keeps `resetSeedOnPlay`
  on (capture pins the seed itself); per-particle values come from attributes, not from copies of a material
  [Hovl, Nordeus]. Two seeds differ, one seed repeats its `alive` counts (`capture.md` "Determinism and limits").
- **B11 Distortion.** A heat or shock distortion samples the scene colour, which holds no transparents: it draws
  before the glow it surrounds or it hides that glow [Hovl; observed in the source]. `inspect`
  `outputs[].shader_graph`; the order is a human-review item (B2).
- **B12 Ground and wall marks.** Two stacked marks on the hit surface: a dark scorch (1.75-2 x) under a smaller
  hot core (0.75-1.3 x) that fades first [Gabriel Aguiar qh3]; on our URP tier a lit decal output (it needs the
  URP Decal Renderer Feature) and erosion instead of a flat fade for shaped marks.
- **B13 Primitive fits the element [added].** A bolt is a continuous strip (strip data, one strip per bolt or
  fork) re-randomised over time, a shockwave a ring mesh with an eroding scrolling texture, debris lit meshes,
  dust six-way lit, sparks stretched additive quads (`inspect` `outputs[].type`, `effective.strips`). Not every
  output `Output Particle|Unlit|Quad`.
- **B14 Timing [vuthelong craft; wgf game-feel].** Anticipation before the release (a gathering or charge in the
  `anticipation` phase; the game-feel table: a 1-3 frame wind-up); the contact frame carries the flash, the
  shockwave start and the densest burst; follow-through keeps something moving after the hit. Hit-stop
  (40-120 ms, game-feel; 0.03-0.12 s, vuthelong craft) and camera shake (decays in under 250 ms) are runtime
  features, not VFX: the `vfx-spec` handoff names them and the person checks them in the Showcase.
- **B15 Smoke and dust value [godot critique B8].** Alpha-blended smoke and dust sit in the profile's mid value
  band against the scene under `day` and `night`: never near black or near white compared with the backdrop, never
  additive over a light background (it turns into fog) [vuthelong craft]. vfx-lint `palette-values` grades the
  sampled colours against the profile's `value_bands`.
- **B16 Quad fill [godot critique B10].** At the peak frame no big layered quads cover much of the screen, and no
  quad is much larger than the visible part of its texture (trim the texture or shrink the quad). It is the frame
  side of D8 (the [vuthelong mobile] quad-cover numbers measure its own stand-in unit and are dropped).
- **B17 Lines and light, not fills [pixelfx bar].** The read comes from thin lines (rims, streaks, rays, ring edges,
  bolt cores) and the light around them, not from filled discs, blobs or whole-card fills. On the contact and spread
  frames the bright pixels sit on edges and strokes; an opaque filled shape with a flat interior is FAIL (it reads as
  a sticker). Look at: the shockwave (a thin ring band, not a disc), the flash (a small core and a soft glow, not a
  solid blob), the bolt (a thin core inside its glow). Fix: swap the filled texture for a ring or band mask, thin the
  layer, give the glow its own softer layer (B2).
- **B18 No speckle noise inside shapes [pixelfx bar].** Inside a core, glow or body the value changes smoothly; no
  salt-and-pepper grain, no isolated one-pixel dots, no hard-edged noise holes that read as dirt. Look at the
  contact-frame crop of each layer at the `close` camera (a speckled interior also fails A3 at gameplay distance).
  Intended grain belongs to a named layer (embers, dust motes) and sits outside the focal shape. Fix: a smoother
  noise (lower frequency or a blurred mask), `Erode` with a soft edge instead of a hard threshold, a texture
  without baked-in noise (B7).
- **B19 Many small varied events [pixelfx bar].** The effect is many small events that differ in size, lifetime,
  speed, start time and brightness, not a few big uniform ones: at the spread frame a count of small particles per
  layer (`stats.json` `alive.peak` against the layer's `capacity`) with visible size and brightness variety, and
  start times spread over the phase (not all at one frame). Three uniform big sprites is FAIL. It extends B4 from
  ranges to the event count. Fix: more particles at a smaller size, a start delay range, a size and brightness range
  per particle (B4), a second smaller layer; stay inside the profile's budget rows (section E).
- **B20 A light on every spark [pixelfx bar].** Each spark carries its own glow: a small soft additive halo, or a
  brighter core inside the streak, so it lights the dust and the ground near it; a hard dark streak with no halo is
  FAIL. On the frames the spark's halo is visible against the day backdrop and the area near the ground brightens
  under a spark. VFX Graph emits no URP light per particle: the glow is a halo on the spark output (a second
  additive output on the spark data, or HDR colour bloom, within the tier's HDR band: A2), a scripted light only for
  the one strongest spark (D4), none on the Low tier. Fix: add the halo output or raise the core HDR, shrink the
  halo; never one real light per spark.

#### Craft failures the owner rejected (each is a FAIL)

From the Play-mode review of the first ChainLightning and GroundSlamImpact (run lead research note, 2026-11-29):

- B13: a bolt made of short velocity-oriented quads instead of a continuous strip (reads as scratches).
- B12: a soft disc used as a scorch.
- B13: a single additive soft quad as a shockwave (a blown-out halo, also A2).
- B7, B12: a glowing additive crack instead of a dark decal with a normal.
- B9, B13: camera-facing flat debris (paper flakes) instead of lit meshes.
- B9: flat unlit alpha dust (no volume, no change between `day` and `night`).
- B13: every output `Output Particle|Unlit|Quad`.
- B14: no anticipation, no hit-stop, no camera shake.
- Process: the lead and QA wrote "reads" and passed; no line was graded against a reference.

#### Fix for a frame FAIL [vuthelong craft, "Look, judge, fix"]

| Row | Seen on the frames | Fix in the recipe |
|---|---|---|
| A3 | mush at gameplay distance | fewer layers, one focal point, bigger and fewer particles, less glow around the core |
| A7, B5 | floaty, no punch | fast in, slow out (size curve near full by 15-20 % of life); a 2-3 frame flash at contact; shorter lifetimes; drag |
| B4 | stiff, mechanical | ranges on every attribute and on spawn delays; a secondary layer (sparks, smoke, debris) |
| A2, A3 | washed out | glow alpha 0.3-0.5, a smaller flash, white only in the core |
| B1 | flat | a dim, larger back layer and a bright, small front layer; a ground mark |
| B15 | smoke reads as fog or glows | alpha blend, a smoke texture, a darker colour with alpha below 1 |
| B3 | pops off at the end / in at the start | size or alpha to 0 before the lifetime ends; alpha from 0 over the first 5-10 % (not the flash) |
| B13 | sparks read as dots | stretched along velocity, higher speed, small width |
| B5, B20 | sparks fly straight, no halo, never land | length scaled by speed, gravity and ground bounce with energy loss, a soft halo or HDR core per spark |
| B17 | a disc or blob, reads as a sticker | a ring or band mask, a thinner layer, a separate soft glow layer |
| B2 | a flat saturated area | hot centre, darker or tinted rim, a value ramp over the shape and over life |
| B18 | grain or dots inside a shape | lower-frequency or blurred noise, soft erosion edge, a texture without baked-in noise |
| B19 | a few big uniform sprites | more, smaller particles; ranges on size, lifetime, speed and start delay |
| A4 | loop shows a seam | constant rate instead of bursts, lifetimes shorter than the loop |
| A7 | hit out of sync | flash and shockwave bursts at the contact time from `meta.phases`, not a time read off a frame |
| E | over budget | drop the least visible layer first, then halve counts and raise size; never ship a FAIL |

## Part 3. Honesty

Rows of class C, graded last; they make the grades above trustworthy [godot critique C].

- **C-19 Not run, named** (in "Capture evidence" above): anything not run is `NOT_RUN` with the exact command and
  the reason.
- **C-23 Numbers with their context.** Every number in Part 1 states resolution, quality tier, graphics API, device
  or Editor, camera and seed (`stats.json` `camera`, `seed`, `unity`, `vfx_graph`). A number without its context is
  `NOT_RUN`, not a PASS.
- **C-24 Parity only with frames.** A claim that tiers, platforms or lightings match (A8, `day` and `night`) needs
  the frames of each; an effect tuned by eye on one tier or one platform is re-checked on the others. No frames:
  `NOT_RUN`. The `tier-parity` lint row compares layer names and roles only; it is not a parity claim on its own.
- **C-25 Grader is not the builder.** `grader_session` differs from `builder_session` and both are set; a builder
  grading its own effect is FAIL (check `vfx-critique`). The record's `stats_hash` is the SHA-256 of the graded
  capture's `stats.json`; a recapture voids the critique.
- **Not run is never a pass.** Name every row graded `NOT_RUN` in the report (device GPU, Low-tier capture,
  overdraw pass, Showcase review) with its command and reason; a verdict over `NOT_RUN` rows is not a PASS.
