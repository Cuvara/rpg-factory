# VFX style profile (`vfx-style`)

The project's one binding description of how its effects look and what they may cost. Every effect spec names it,
the lint grades every effect against it, and the delivery record binds to the revision it was graded against.
Schema: `docs/schemas/kinds/vfx-style.schema.json`; skeleton: `templates/vfx/vfx-style.md`; module
`authoring.vfx-style` (query its path with `factory-context.sh --kind vfx-style`).

## Lifecycle

- One live profile per authoring repo, with `binding_values: true`; a second live profile, or one that does not
  resolve, fails `vfx-style-profile`. Replace a profile through a new revision, not a sibling file.
- It is binding, so it needs a person's approval record before any effect counts as graded against it
  (vfx-plan step `style` stays NEEDS_APPROVAL until then). No agent approves on its own: after the owner's explicit
  yes in chat the run lead runs `approve-record` and makes the SSH-signed commit with the owner's key.
- `python3 ${CLAUDE_PLUGIN_ROOT}/scripts/vfx/vfx_style.py show --style <profile>` prints the resolved profile
  (`rpg-factory.vfx-style/1`) with defaults filled in. It is the same reader the lint and the quality check use, so a
  profile that `show` rejects fails every downstream step. Exit 3 means the file is missing or not a profile.
- A profile change makes every recorded lint of it STALE: its `vfx-asset` records carry the old `style.blob_revision`
  (`git hash-object <profile>`), and `vfx-asset-style-lint` FAILs until the effect is linted again.

## Fields (spec body)

| Field | What it binds | Graded by lint rows |
|---|---|---|
| `purpose` | the game, art direction and effects the profile covers | none (review) |
| `assetgen_style` | asset-gen style id the effect textures are generated with | none (asset-gen step) |
| `vfx_graph` | VFX Graph `major.minor` every recipe and capture targets | `vfx-graph-version` |
| `palette` | `hue_tolerance_degrees`, `elements.<name>.colors` (`#RRGGBB`), `ramp` (colour names) and `ramp_order` (`over-life` default, or `luminance`) | `palette` |
| `hdr_intensity` | `primary`, `secondary`, `ambient` bands (`min`/`max`, log2 of the largest channel) | `hdr-intensity` |
| `timing` | `anticipation`, `impact`, `dissipation` share bands of the duration; `sum_tolerance_seconds`; optional `loop` (seconds bands, below) | `timing-sum`, `timing-ratios` (one-shot), `timing-loop` (loop) |
| `textures` | `max_size`, `flipbook_grids`, `channel_packing`, `color_space`, `linear_textures` | `texture-size`, `texture-flipbook-grid`, `texture-color-space` |
| `outputs` | allowed output context `types`, `blend_modes`, `shaders` (globs) | `output-type`, `blend-mode`, `shader` |
| `budgets` | per platform id: `max_alive_particles`, `max_systems`, `max_texture_memory_bytes` | `budget-capacity`, `budget-alive`, `budget-systems`, `budget-texture-memory` |
| `capture` | `camera` (`gameplay`, `close`, `side`, `client`: the IndieRPGMMOAdventure gameplay camera, follow offset (0, 10, -8) looking at the target, perspective, vertical FOV 60), `lighting` (`day`, `dusk`, `night`), `seed` | `capture-conditions` |
| `layer_count` (optional) | `primary`, `secondary`, `ambient`: `min`/`max` render layers of an effect of that importance tier | `layer-count` |
| `value_structure` (optional) | `min_core_to_fringe_ratio` (at least 1): core luminance over fringe luminance | `value-structure` |
| `white_reserved` (optional) | `max_near_white_fraction` of the lit pixels; `max_outside_core_fraction` (default 0) of near-white outside the core | `white-reserved` |
| `value_bands` (optional) | list of `{name, min, max}` in luma Y' 0..1 that every sampled colour falls in, greys included | `palette-values` |
| `brightness_area` (optional) | `primary`, `secondary`, `ambient`: `max` of mean lit luminance x lit share of the frame | `brightness-area` |
| `perf_budgets` (optional) | per platform id and quality tier (`High`, `Medium`, `Low`): `max_gpu_ms_p95`, `max_overdraw_p99` | `budget-gpu-ms`, `budget-overdraw` |
| `golden` (optional) | `max_histogram_distance` (0..1) to the nearest golden anchor; `dir` of the anchors relative to the profile | `golden-histogram` |
| `notes` | free text | none |

The seven optional fields feed the capture v2 lint rows: each reads fields of the capture's `stats.json`
(`luminance`, `colors`, `quality_tiers`, `gpu_platform`; list and meaning at the top of
`scripts/vfx/vfx_lint_rules.py`, table in `skills/vfx-graph/references/critique.md` "Capture v2 lint rows"). A
profile that omits a field leaves its row NOT_AVAILABLE, so a rule stays unmeasured and the reviewer grades it by eye
and says so. A ninth row, `tier-parity`, needs no profile field: it compares the layer names and roles of two or more
quality passes (a lower tier drops layers, never adds one or swaps a role). Luminance is luma Y' of the sRGB-encoded
channels (Rec.709 coefficients, not linearized), the measure of the golden histograms.

The remaining lint rows (`recipe-schema`, `recipe-hash`, `spec-match`) check the recipe and its spec, not a profile
field. Each row is PASS, FAIL, WARN or NOT_AVAILABLE (its optional input is absent); the row ids come from
`scripts/vfx/vfx_lint_rules.py`.

### Loop timing (`timing.loop`)

A looping effect (an aura, a heal field) has no impact or dissipation share, so the one-shot share bands do not apply.
`timing.loop` (optional object) binds seconds bands instead: `phases` (always `onset`, `sustain`, `fade-out`, in this
order), `onset_seconds`, `period_seconds` and `fade_out_seconds` (each `{min, max}`, `min <= max`, `min >= 0`, period
`min > 0`) and `max_fade_out_to_build_up_ratio` (build-up is the onset plus one sustain period). Rev 3 of the project
profile: onset 0.2-0.6, period 1.5-4.0, fade-out 0.3-1.2, ratio 1.0.

- A recipe (`meta.phases`) or a spec (`spec.phases`) is a loop when its phase names are exactly `onset`, `sustain`,
  `fade-out` in this order; the `sustain` seconds are one period. Any other phase set is graded as a one-shot.
- Lint row `timing-loop` grades a loop recipe against the bands and the ratio; `timing-ratios` no longer grades it
  (it never passed a loop). A loop recipe with a profile that has no `timing.loop` is FAIL (the row names the missing field).
- A loop spec carries a top-level `loop` object (`onset_seconds`, `period_seconds`, `fade_out_seconds`,
  `steady_brightness` 0..1, all four required). `vfx-spec-style` grades its bands, requires the phase seconds to equal
  the `loop` values within `timing.sum_tolerance_seconds` (default 0.02) and does not apply the share bands.

### Ramp order (`ramp_order`)

An element's `ramp` lists colour names. `ramp_order` (optional) says how to read them: `over-life` (default) is
birth-to-death; `luminance` is a gradient map for a luminance-only texture, listed by strictly ascending Rec. 709 luma
Y' of the sRGB hex (the over-life order is that list read backwards). A `luminance` element whose ramp is not strictly
ascending is a profile FAIL (`vfx-style-profile`).

A `vfx-asset` texture (gen-run or procedural entry) has optional `use` (`color` default, or `luminance`) and
`gradient` (`{element, ramp_order}`, both required). A texture with `use: luminance` is coloured from a profile ramp, so
it must name `gradient`: the element must exist in the profile palette and `gradient.ramp_order` must equal that
element's `ramp_order` (absent = `over-life`). `vfx-asset-textures` FAILs a missing or mismatched gradient.

## How an effect meets the profile

- The recipe names its element and tier in `meta.tags` as `element:<name>` and `tier:primary|secondary|ambient`;
  without them `palette` and `hdr-intensity` FAIL. The element must be a key of `palette.elements`.
- The spec names the profile id in `spec.style`; `vfx-spec-style` then checks the spec's platform budgets and phase
  shares against the profile before any engine work starts. A platform the profile does not budget is a WARN.
- Textures are generated with `assetgen_style` and imported within `textures` (size, grid, colour space); the
  capture uses exactly the `capture` camera, lighting and seed, or `capture-conditions` FAILs.

## Writing one

Start from the skeleton, replace its placeholder purpose, derive palette, ramps and HDR bands from the approved art
direction (cite it in `upstream`), and set budgets for every target platform the game ships. Values not yet approved
stay labelled proposals in `notes`; the profile goes to review only when `show` resolves it and
`artifact-quality.py --domain vfx` reports no FAIL.

## Style bible

The rules a profile and every effect against it follow, so quality does not depend on one author's taste. Adapted
from scenario-labs/skills `skills/game-engines/unreal/scenario-unreal-vfx/references/expert-notes.md` (MIT, commit
`0a105d2`, Copyright (c) 2026 Scenario Inc.; copyright line, commit and file hash in
[THIRD-PARTY.md](../../../THIRD-PARTY.md)). That file digests talks; the ids in brackets are its own: Keyser #1 to #5
(Jason Keyser, Artistic Principles of VFX), Firsova (Sonia Firsova, Composition) and Shishido (Jonathan Shishido,
Crafting VFX in TFT), each with `[hh:mm:ss]`. Only engine-neutral principles are taken; the Unreal numbers do not
transfer. **[added]** marks this plugin's mapping onto the profile, not the source's words.

Each rule says what carries it in the profile and whether a lint row (`scripts/vfx/vfx_lint_rules.py`) can FAIL it.
**Review** means the reviewer checks it on the capture's fixed-time frames and no row sees it: report such a rule as
reviewed or not reviewed, never as a PASS of the lint. The capture v2 rows (`value-structure`, `white-reserved`,
`palette-values`, `brightness-area`, `layer-count`, `budget-gpu-ms`, `budget-overdraw`, `tier-parity`,
`golden-histogram`) measure the rules that were review-only; they grade only when the profile sets their optional
field (table above) and the capture reports the fields they read, otherwise the row is NOT_AVAILABLE and the rule
is review again.

- **Style pillars.** Three concrete, observable pillars for the game, not "stylized" or "realistic" (Keyser #1
  [00:04:44]-[00:05:54]); each is a sentence a reviewer answers yes or no on a frame.
  Carried by `purpose` (the game) and one `notes` entry per pillar. Review.
- **Palette traceability.** Every colour of an effect traces to a named colour of its element: the recipe tags
  `element:<name>`, the profile lists that element's `colors` and `ramp`. Give an element several hues when many
  elements or skins exist (Keyser #4 [00:01:39]-[00:04:25]); of a complementary pair keep one side weaker or they
  vibrate (Keyser #4 [00:07:34]-[00:09:10]).
  Carried by `palette.elements.<name>.colors`, `ramp`, `hue_tolerance_degrees`. Graded by the `palette` row for hue
  only; saturation, value and the weaker-side rule are review. The row skips achromatic colours, so a pure white
  passes it.
- **Value bands.** VFX use the widest value range of the game but never 0 % or 100 %: near white, never white, and
  white is reserved for UI (Keyser #3 slide [00:02:19], [00:06:29]). Never a fully saturated 255 colour (Keyser #4
  [00:06:29]).
  Carried by the `#RRGGBB` values of `palette` colours: none is `#FFFFFF`, `#000000` or a 255 channel at full
  saturation **[added]**, and, measured on the capture, by `value_bands` (every sampled colour of `colors` falls in
  a named luma band; the bands leave out 0 and 1) graded by `palette-values`, and by `white_reserved` (near-white
  share of the lit pixels, and outside the core) graded by `white-reserved`: white is reserved for UI and, at most,
  the core. The `#RRGGBB` values of the palette itself stay review.
- **Brightness budget per tier.** Brightness is a budget set by importance and inverse frequency: idle, basic,
  defensive, damaging, game changer, ultimate (Keyser #1 [00:12:03]-[00:14:47]); flair also depends on how many
  copies share the screen, right for 200 copies is too quiet for one hero (Keyser #1 [00:16:25]).
  Carried by `hdr_intensity.primary`, `secondary`, `ambient` and the recipe tag `tier:<name>`. **[added]** Idle is
  `ambient`, basic and defensive are `secondary`, damaging and above are `primary`, and the band maxima descend
  `primary` > `secondary` > `ambient`. Graded by the `hdr-intensity` row for HDR colours (log2 of the largest channel,
  above 1), and by `brightness_area` for what the eye sees: mean lit luminance times the lit share of the frame, a cap
  per tier, graded by `brightness-area` (a tier with a larger cap than a more important tier is a profile bug). The
  copy count on screen is review.
- **Contrast where the gameplay is.** Highest contrast at the missile head and the area rim (Keyser #3 [00:08:13],
  [00:10:06]); the primary shape sits on the gameplay boundary, and a tapered visual over a square hitbox is a bug in
  the visual (Keyser #1 [00:09:11]-[00:11:55]); a bright, contrasty trail reads as a damage zone (Keyser #3
  [00:11:27]).
  Carried by the `capture.camera` `gameplay` frames and the spec's radius and hitbox. Review.
- **Saturated fringe, near-white core.** The most saturated colour sits in the glow and fringe and the core is near
  white (Keyser #4 [00:12:46]-[00:14:27]); a dark saturated halo supports the core (Keyser #4 [00:19:55]); good values
  can hide bad saturation, so check saturation under a correct grayscale (Keyser #4 [00:15:36]); fire runs hot core,
  orange, red, smoky brown (Keyser #4 [00:10:35]).
  Carried by named roles in `palette.elements.<name>.colors`: `core` is lightest and least saturated, `body` carries
  the main colour, and `edge` the saturated fringe; the core takes the highest intensity of its tier band **[added]**.
  Describe these spatial roles in `notes`. The separate `ramp` lists colour names in temporal birth-to-death order
  (`docs/schemas/kinds/vfx-style.schema.json`, element definition); it does not define spatial placement. The `palette`
  row grades the hue of each colour; `value_structure` (`min_core_to_fringe_ratio`, at least 1) carries core against
  fringe on the captured frames, graded by `value-structure` from `luminance.core` and `luminance.fringe`. Spatial role
  placement, fringe saturation and the grayscale read are review.
- **Dissipation shorter than build-up.** Anticipation, overload at the awaited moment, time to process; dissipation is
  shorter than build-up (Keyser #5 [00:00:57]-[00:02:06], [00:18:07]). Explosions peak at the first instant,
  "intensity is not size" (Keyser #5 [00:14:34]); sharp first, soft after (Keyser #2 [00:08:10]); get in and out, a
  lingering effect says "still doing damage?" (Keyser #1 [00:15:21]). Firsova's long slow tail around the main beat
  (Firsova [00:11:51]-[00:12:25]) is a contrast of speed: keep the tail slow inside the dissipation share, not longer
  than the build-up **[added]**.
  Carried by `timing`. **[added]** Build-up is anticipation plus impact. With only the three profile phases their
  shares sum to 1, so `dissipation.max` of 0.5 or less forces dissipation to be no longer than the build-up; the
  template caps it at 0.5. Graded by `timing-sum` and `timing-ratios`. An extra phase makes `timing-ratios` WARN and
  voids the guarantee: the reviewer then reads the phase seconds.
- **60 / 30 / 10.** Colour in 60 / 30 / 10 with the accent near the focal point (Firsova [00:14:39]-[00:16:24]); few
  big, more medium, many small, the ratio held over time (Firsova [00:04:31]-[00:05:05]); maximum value contrast only
  at the point of interest (Firsova [00:12:25]).
  Carried by one `notes` entry per element naming its dominant (60), secondary (30) and accent (10) palette colour
  **[added]**. Review.
- **Blow-out fix.** A blow-out to white comes from stacked additive duplicates: remove the duplicates, then fake
  saturation with an alpha-blended saturated layer behind the additive core (Shishido [00:17:12]-[00:18:14]). Fade by
  opacity from mid-life, never by shrinking, or single cards pop (Shishido [00:11:24], [00:39:23]); build-up stops
  spawning exactly at the hit and consequences spawn after causes (Shishido [00:30:00], [00:37:02]).
  Carried by `outputs.blend_modes`, which must allow `Additive` and the alpha layer's mode (`AlphaPremultiplied`), and
  by `hdr_intensity`, which caps the core. Graded by `blend-mode` (a disallowed mode) and `hdr-intensity` (an over-band
  core). The blow-out itself is measured: `white_reserved` caps the near-white share (`white-reserved`) and
  `layer_count` bounds how many layers an effect of a tier stacks (`layer-count`). Duplicates inside the allowed
  count, popcorning and spawn order are review on the fixed-time frames.

Writing a profile: fill `purpose`, `palette`, `hdr_intensity`, `timing` and `outputs` so each rule has its carrier, and
put the review-only rules in `notes` (the skeleton has one line per rule). Reviewing an effect: grade the review rules
on the capture frames and say which were not reviewed. A review rule becomes a lint row only when the schema carries
its field.
