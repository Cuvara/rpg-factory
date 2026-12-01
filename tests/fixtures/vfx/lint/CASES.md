# vfx_style.py lint fixtures

Fixtures of `scripts/vfx/vfx_style.py lint`. The style profile is `tests/fixtures/vfx/style/profile.json`
(`profile.md` is the same profile as a vfx-style artifact). The effect is `fire-burst`: element `fire`, tier
`primary` (recipe `meta.tags`). All recipe, inspect and stats `.json` files validate against the com.cuvara.vfx
schemas (`Schemas~/vfx-recipe`, `vfx-inspect`, `vfx-capture`) and the `.vfx-spec.md` specs against
`docs/schemas/kinds/vfx-spec.schema.json`, except `bad-recipe-schema.vfxrecipe.json` (its `schema` is wrong) and
`bad-vfx-graph-version-unparsable.vfxrecipe.json` (its `vfx_graph` is not a version), both on purpose. The three
`bad-profile-*.style.json` files are `profile.json` with one field broken (exit 3 cases):
`bad-profile-vfx-graph.style.json` also breaks the vfx-style schema pattern, `bad-profile-ramp.style.json` and
`bad-profile-band.style.json` pass it (the schema cannot check that ramp names exist in `colors` or that a band's
`min` is not above its `max`; `vfx_style.py` does).

Loop timing and gradient order (task loop-lint): `style/loop-profile.json` is `profile.json` plus `timing.loop` with the
style profile rev 3 values (onset 0.2..0.6 s, period 1.5..4 s, fade-out 0.3..1.2 s, ratio 1), `good-loop.vfxrecipe.json` is
`good.vfxrecipe.json` as a loop (phases onset 0.4, sustain 2, fade-out 1 s; `meta.looping` true) and
`bad-timing-loop.vfxrecipe.json` the same with fade-out 2.5 s. `style/luminance-profile.json` is `profile.json` plus
the element `fire-ramp` with `ramp_order` luminance, and `bad-profile-ramp-order.style.json` is that profile with the ramp
out of luma order (exit 3, like the other `bad-profile-*.style.json`; it passes the vfx-style schema, only `vfx_style.py`
compares the luma). A loop recipe is only graded against a profile that has `timing.loop`: against `profile.json`
`timing-loop` FAILs naming the missing field. These recipes carry no inspect or stats (their hash is not in the good files).

`good.inspect.json` and `good.stats.json` carry the SHA-256 of the bytes of `good.vfxrecipe.json`
(`90e40473da6c49fe17e07e05c61757033988975b8ac3d845e78e75d26a57fb02`). `.gitattributes` keeps every file here
byte for byte (`-text`), so a checkout with `core.autocrlf true` does not change that hash. Editing
`good.vfxrecipe.json` changes the hash: update `recipe.sha256` in every `*.inspect.json` and `recipe_sha256` in
every `*.stats.json` to match.

`good-characters.stats.json` is `good.stats.json` plus the optional `characters` and `binders` fields of the capture schema (added 2026-11-27); it only feeds the schema cases of `tests/vfx-production.test.sh`.

`good-v2-play.stats.json` is `good.stats.json` shaped like a GroundSlamImpact capture of capture v2 (2026-12): camera `client`, no `overdraw` in any quality tier (six-way lit outputs cannot be debug-rendered), the per-pass `baseline_gpu_ms`, `quality_scale`, `spawn_rate_scale`, `alive_peak` and `timed_frames`, and the evidence objects `hit`, `stage`, `sequences` (with `contact`), `play` (`scrambled_blocks_max`, `scrambled_block_share_max`, `tear`) and `bounds_coverage`. It feeds the schema cases and one lint case of `tests/vfx-production.test.sh`; its camera is not the profile's, so it is not a lint-clean capture.

`good.stats.json` also carries the optional capture v2 fields (`luminance`, `colors`, `gpu_platform`,
`quality_tiers` High, Medium and Low; names and meaning in the docstring of `scripts/vfx/vfx_lint_rules.py`), and
`profile.json` the optional profile fields of the capture v2 rows (`layer_count`, `value_structure`,
`white_reserved`, `value_bands`, `brightness_area`, `perf_budgets`, `golden`). The profile's `golden.dir` is
`../golden`: the golden anchors `tests/fixtures/vfx/golden/<id>/histogram.json` (`rpg-factory.vfx-luma-histogram/1`, the
format of the authoring `vfx/golden/` anchors cut to 8 bins and the fields the lint reads: luma Y' histograms;
`ember-burst` is 0.02 from the good capture, `frost-nova` 0.36). The other `*.stats.json`
files of the v1 rows stay capture v1 (no v2 field): with them the capture v2 rows are NOT_AVAILABLE.

`invalid/capture-ranges.json` contains mutations of `good.stats.json` for negative GPU time and overdraw
percentiles in every quality tier, fractions and luminance outside [0, 1], negative histogram counts, invalid
draw counts and invalid numeric types. Each entry names its JSON path, replacement value, expected failing row
and expected range text. The production suite applies these mutations for both schema rejection and lint
rejection, including when a profile has no corresponding threshold; it also checks zero/endpoints, non-finite
values and absent measurements separately.

## Good cases (exit 0, no FAIL, no WARN)

| Case | Arguments after `lint --style <profile>` | Rows |
|---|---|---|
| all inputs | `--recipe good.vfxrecipe.json --inspect good.inspect.json --stats good.stats.json --spec good.vfx-spec.md` | 28 PASS (the 19 v1 rows and the 9 capture v2 rows), 1 NOT_AVAILABLE (`timing-loop`: the recipe is a one-shot effect) |
| recipe only | `--recipe good.vfxrecipe.json` | 11 PASS, 18 NOT_AVAILABLE (timing-loop, texture-size, texture-color-space, shader, budget-texture-memory, budget-alive, capture-conditions, recipe-hash, spec-match and the 9 capture v2 rows need their input; hdr-intensity, output-type, blend-mode, budget-capacity, budget-systems fall back to the recipe) |
| artifact profile | `--style tests/fixtures/vfx/style/profile.md` with the all-inputs arguments minus `--spec` | 27 PASS, 2 NOT_AVAILABLE (timing-loop, spec-match) |
| good loop | `--style style/loop-profile.json --recipe good-loop.vfxrecipe.json` | `timing-loop` PASS (onset 0.4 s in 0.2..0.6, sustain 2 s in 1.5..4, fade-out 1 s in 0.3..1.2, 1 <= 1 x 2.4), `timing-ratios` NOT_AVAILABLE (a loop is not graded by the one-shot shares), status PASS |
| luminance ramp in order | `--style style/luminance-profile.json --recipe good.vfxrecipe.json` | status PASS; the profile's element `fire-ramp` (ember `#4A1A0F`, edge `#B5441F`, body `#EE9A45`, core `#F6E6C8`, `ramp_order` luminance) lists its colours by ascending luma (0.139, 0.350, 0.650, 0.907) |
| output event (edge) | `--recipe edge-output-event.vfxrecipe.json` | as recipe only; the good recipe plus a `VFXOutputEvent` context, which renders nothing: output-type and blend-mode grade only `output` |

## Bad cases (exit 1, exactly the named rule FAILs)

Each bad file breaks one rule. A bad recipe is linted alone (`--recipe <file>`), because the good inspect and
stats files carry the hash of the good recipe. A bad inspect or stats file is linted with `--recipe
good.vfxrecipe.json`; a bad stats file also with `--inspect good.inspect.json`. A bad spec is linted with
`--recipe good.vfxrecipe.json --spec <file>`.

| File | Arguments after `lint --style <profile>` | Rule that FAILs | What is broken |
|---|---|---|---|
| `bad-recipe-schema.vfxrecipe.json` | `--recipe <file>` | `recipe-schema` | `schema` is `cuvara.vfx-recipe/2` |
| `bad-vfx-graph-version.vfxrecipe.json` | `--recipe <file>` | `vfx-graph-version` | `vfx_graph` 17.4, profile 17.6 |
| `bad-vfx-graph-version-unparsable.vfxrecipe.json` | `--recipe <file>` | `vfx-graph-version` | `vfx_graph` `latest`, not a major.minor version |
| `bad-timing-sum.vfxrecipe.json` | `--recipe <file>` | `timing-sum` | phases sum to 0.8 s, duration 1 s (ratios stay inside the bands) |
| `bad-timing-ratios.vfxrecipe.json` | `--recipe <file>` | `timing-ratios` | anticipation 0.4 of 1 s, band 0..0.25 |
| `bad-timing-loop.vfxrecipe.json` | `--style style/loop-profile.json --recipe <file>` | `timing-loop` | a loop (onset 0.4 s, sustain 2 s, fade-out 2.5 s, duration 4.9 s): fade-out above its band 0.3..1.2 and above 1 x (onset + period) = 2.4 s; `timing-ratios` is NOT_AVAILABLE (not graded) |
| `bad-hdr-intensity.vfxrecipe.json` | `--recipe <file>` | `hdr-intensity` | `Tint` is 32 times the flame colour: intensity 5, primary band 1..4 (recipe fallback, no inspect) |
| `bad-palette.vfxrecipe.json` | `--recipe <file>` | `palette` | a colour-over-life key is green (hue 127 deg), far from every fire colour |
| `bad-texture-flipbook-grid.vfxrecipe.json` | `--recipe <file>` | `texture-flipbook-grid` | `flipBookSize` 3x3, allowed 2x2, 4x4, 8x8 |
| `bad-blend-mode.vfxrecipe.json` | `--recipe <file>` | `blend-mode` | `set_output` `blend_mode` Opaque (recipe fallback) |
| `bad-output-type.vfxrecipe.json` | `--recipe <file>` | `output-type` | output context `VFXComposedParticleOutput` (recipe fallback) |
| `bad-budget-capacity.vfxrecipe.json` | `--recipe <file>` | `budget-capacity` | Initialize `capacity` 2500, android budget 2000 (recipe fallback) |
| `bad-hdr-intensity.inspect.json` | `--recipe good.vfxrecipe.json --inspect <file>` | `hdr-intensity` | `hdr_colors` intensity 5, primary band 1..4 |
| `bad-texture-size.inspect.json` | `--recipe good.vfxrecipe.json --inspect <file>` | `texture-size` | flipbook texture 1024x1024, `max_size` 512 (DXT5, so texture memory stays inside the budget) |
| `bad-texture-color-space.inspect.json` | `--recipe good.vfxrecipe.json --inspect <file>` | `texture-color-space` | `FireBurst_Mask.png` is sRGB but matches `linear_textures` `*_Mask.png` |
| `bad-output-type.inspect.json` | `--recipe good.vfxrecipe.json --inspect <file>` | `output-type` | output `VFXComposedParticleOutput` |
| `bad-blend-mode.inspect.json` | `--recipe good.vfxrecipe.json --inspect <file>` | `blend-mode` | output `blend_mode` Opaque |
| `bad-shader.inspect.json` | `--recipe good.vfxrecipe.json --inspect <file>` | `shader` | shader `Custom/FireUnlit`, allowed `Hidden/VFX/*` |
| `bad-budget-capacity.inspect.json` | `--recipe good.vfxrecipe.json --inspect <file>` | `budget-capacity` | capacity 2500, android budget 2000 |
| `bad-budget-systems.inspect.json` | `--recipe good.vfxrecipe.json --inspect <file>` | `budget-systems` | 5 particle systems (capacity 100 each), android and webgl budget 4 |
| `bad-budget-texture-memory.inspect.json` | `--recipe good.vfxrecipe.json --inspect <file>` | `budget-texture-memory` | 4281681 texture bytes, android and webgl budget 4194304 |
| `bad-budget-alive.stats.json` | `--recipe good.vfxrecipe.json --inspect good.inspect.json --stats <file>` | `budget-alive` | `alive.peak` 2400, android budget 2000 |
| `bad-capture-conditions.stats.json` | `--recipe good.vfxrecipe.json --inspect good.inspect.json --stats <file>` | `capture-conditions` | `lighting` day, profile dusk |
| `bad-recipe-hash.stats.json` | `--recipe good.vfxrecipe.json --inspect good.inspect.json --stats <file>` | `recipe-hash` | `recipe_sha256` of another recipe |
| `bad-spec-match.vfx-spec.md` | `--recipe good.vfxrecipe.json --spec <file>` | `spec-match` | spec duration 1.5 s and other phase seconds |
| `bad-layer-count.stats.json` | `--recipe good.vfxrecipe.json --inspect good.inspect.json --stats <file>` | `layer-count` | quality tier High has 7 render layers, primary band 3..6 |
| `bad-value-structure.stats.json` | `--recipe good.vfxrecipe.json --inspect good.inspect.json --stats <file>` | `value-structure` | `luminance.core` 0.35, fringe 0.3: ratio 1.17, profile minimum 1.5 |
| `bad-white-reserved.stats.json` | `--recipe good.vfxrecipe.json --inspect good.inspect.json --stats <file>` | `white-reserved` | `luminance.near_white_outside_core_fraction` 0.004, profile cap 0 (white outside the core) |
| `bad-palette-values.stats.json` | `--recipe good.vfxrecipe.json --inspect good.inspect.json --stats <file>` | `palette-values` | sampled grey `#F4F4F4` (luma 0.9569) is above every value band (light ends at 0.92) |
| `bad-brightness-area.stats.json` | `--recipe good.vfxrecipe.json --inspect good.inspect.json --stats <file>` | `brightness-area` | `luminance.lit_fraction` 0.3: 0.45 x 0.3 = 0.135, primary cap 0.08 |
| `bad-budget-gpu-ms.stats.json` | `--recipe good.vfxrecipe.json --inspect good.inspect.json --stats <file>` | `budget-gpu-ms` | High `gpu_ms.p95` 1.4 on windows, windows High budget 1.0 |
| `bad-budget-overdraw.stats.json` | `--recipe good.vfxrecipe.json --inspect good.inspect.json --stats <file>` | `budget-overdraw` | Low `overdraw.p99` 3.5, android Low budget 3 (windows Low 4 passes) |
| `bad-tier-parity.stats.json` | `--recipe good.vfxrecipe.json --inspect good.inspect.json --stats <file>` | `tier-parity` | quality tier Low swaps layer `glow` from role glow to flash |
| `bad-golden-histogram.stats.json` | `--recipe good.vfxrecipe.json --inspect good.inspect.json --stats <file>` | `golden-histogram` | luminance histogram mass in the top bins: nearest anchor frost-nova at 0.4, profile max 0.25 |

## Capture v2 rows: NOT_AVAILABLE and other cases (built by the suite from the good files)

| Case | Rows |
|---|---|
| `good.stats.json` without `luminance`, `colors`, `gpu_platform` and `quality_tiers` (a capture v1) | the 9 capture v2 rows NOT_AVAILABLE, the 19 others PASS |
| `profile.json` without the capture v2 profile fields | the 8 rows graded against a profile field NOT_AVAILABLE; tier-parity (no profile field) PASS |
| stats without `luminance` | value-structure, white-reserved, brightness-area, golden-histogram NOT_AVAILABLE |
| stats without `colors` and `quality_tiers` | layer-count, palette-values, budget-gpu-ms, budget-overdraw, tier-parity NOT_AVAILABLE |
| only the High quality pass | tier-parity NOT_AVAILABLE; budget-gpu-ms and budget-overdraw WARN (a budgeted tier not captured) |
| stats without `gpu_platform` / with `gpu_platform` linux | budget-gpu-ms NOT_AVAILABLE / WARN (no GPU budget for linux) |
| `near_white_fraction` 0.05 | white-reserved FAIL (cap 0.02) |
| a Low layer that High and Medium do not have | tier-parity FAIL (adds a layer) |
| the recipe tagged `tier:ambient` | layer-count FAIL (band 1..3) and brightness-area FAIL (cap 0.02) |
| `--golden tests/fixtures/vfx/golden/frost-nova` (one anchor folder) | golden-histogram FAIL (0.36 > 0.25), `inputs.golden` names the folder |
| a profile copy whose `golden.dir` does not exist / with `--golden tests/fixtures/vfx/golden` | golden-histogram NOT_AVAILABLE / PASS |
| `--golden` folder whose anchors have 16 bins, or an anchor whose `method.bins.count` is not its bin count | golden-histogram FAIL |

## Exit 3 and 2

| Arguments | Exit |
|---|---|
| `lint --style <profile> --recipe missing.json` (no such file) | 3 |
| `lint --style missing.json --recipe good.vfxrecipe.json` | 3 |
| `lint --style good.vfxrecipe.json --recipe good.vfxrecipe.json` (not a profile) | 3 |
| `lint ... --stats good.inspect.json` (wrong schema id) or `--spec <a vfx-style artifact>` (wrong kind) | 3 |
| `lint ... --golden <a path that is not a directory>` | 3 |
| a profile with a malformed capture v2 field (`layer_count.primary` min above max, a `perf_budgets` quality tier not High, Medium or Low) | 3 |
| `lint --style bad-profile-vfx-graph.style.json --recipe good.vfxrecipe.json` (profile `vfx_graph` `latest`, not a major.minor version) | 3 |
| `lint` or `show` with `--style bad-profile-ramp.style.json` (`palette.elements.fire.ramp` names `ember_glow`, not in fire's `colors`) | 3 |
| `lint` or `show` with `--style bad-profile-ramp-order.style.json` (`palette.elements.fire-ramp` has `ramp_order` luminance, but its ramp ember, body, edge, core is not in ascending luma: 0.139, 0.650, 0.350, 0.907; same colours as `style/luminance-profile.json`, which passes) | 3 |
| a profile whose `timing.loop` is malformed (`phases` not onset, sustain, fade-out; `period_seconds.min` 0; a band with min above max; no `max_fade_out_to_build_up_ratio`), or an element with a `ramp_order` that is not over-life or luminance | 3 |
| `lint --style bad-profile-band.style.json --recipe good.vfxrecipe.json` (`hdr_intensity.primary` min 4.0 above max 1.0; every `hdr_intensity` and `timing` band must be an object with numeric `min` <= `max`, timing shares in 0..1) | 3 |
| no command, an unknown command, an unknown option, an option without a value, `lint` without `--recipe`, `show` without `--style` | 2 |
