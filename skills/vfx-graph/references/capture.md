# Sandbox run and deterministic capture

Source: UnityVFX `Documentation~/AUTHORING.md` sections "Sandbox" and "Agent interface: `Tools~/vfxcli.py`", and
`Documentation~/CAPTURE.md` (all sections); schema `Schemas~/vfx-capture.schema.json` (`cuvara.vfx-capture/1`).
Run everything from the UnityVFX repository root. Re-read CAPTURE.md when a value here looks off: it wins.

Status of this file: the sections below describe capture as UnityVFX `Documentation~/CAPTURE.md` documents it at
commit 5acbf99 on branch `feat/vfx/production-v2`, capture v2 included (CAPTURE.md "Capture v2"). "Capture v2" at the
end lists what the engine measures now and what is still **planned**. Never report a planned item as measured; a
measure the capture could not take is left out of `stats.json` (never a placeholder) and its lint row is
`NOT_AVAILABLE`.

## The unity-mcp-cli sequence

```sh
python Tools~/setup-sandbox.py                        # links, local Unity-MCP config, NuGet state; prints JSON
OPEN="$(python Tools~/setup-sandbox.py --print-open-path)"
python Tools~/setup-sandbox.py --open                 # refuses a second editor of this clone; memory guard; waits for Unity-MCP
unity-mcp-cli status "$OPEN"                          # Unity is running (PID n), MCP server reachable
# prove the editor is the Sandbox: a script-execute that returns Application.dataPath and the process id
# must print <open path>/Assets and the PID status printed (write the input to a file, pass --input-file)
unity-mcp-cli run-tool rql-query "$OPEN" --input-file editor-state.json   # isCompiling, isUpdating false
python Tools~/vfxcli.py <verb> --json '<args>' [--out <file>]           # catalog, describe, build, ..., capture
python Tools~/setup-sandbox.py --close                # SaveAssets, normal quit of that PID, report exit code
```

- Never pass `Sandbox~` to `unity-mcp-cli`; `vfxcli.py --project Sandbox~` is fine (it resolves to the open path).
- `vfxcli.py` exit 3 means no usable editor: run what the message names (`setup-sandbox.py`), never another project.
- The user's game client editor also runs Unity-MCP on this machine: never open, drive or modify it.
- `SandboxSetup.Report()` through `script-execute` checks the project settings; `SandboxSetup.Apply()` repairs them.

## Capture inputs

| Argument | Default | Notes |
|---|---|---|
| `effect` | required | `.prefab` (one or more `VisualEffect`s) or `.vfx` |
| `seed` | 1234 | `startSeed` of every `VisualEffect`, `resetSeedOnPlay` off |
| `times` | 8 over `meta.duration_seconds` (1 s without a recipe) | at most 64 |
| `camera` | `gameplay` | `gameplay` (45 deg, 10 m), `close` (15 deg, 4 m), `side` (5 deg, 7 m from +X), `client` (the IndieRPGMMOAdventure gameplay camera: follow offset (0, 10, -8), perspective, vertical FOV 60, near 0.3, far 1000; CAPTURE.md "Presets") |
| `lighting` | `dusk` | `day`, `dusk`, `night`; ACES, bloom, post exposure |
| `out` | `<project>/Captures/<effect>/seed-<seed>-<camera>-<lighting>` | gitignored; a folder Unity would import is refused |
| `delta_time`, `width`, `height`, `columns` | 1/60, 640, 360, 4 | |
| `probe_interval`, `settle_frames`, `max_seconds`, `timeout_seconds` | 0.05, 70 (min 62), 10, 900 | |
| `hit_time` | start of the recipe's `impact` phase, else 0 | capture v2: seconds from the effect start; the sequences are sampled around it and `contact` is read at it; `stats.json` `hit.source` is `input`, `phases` or `default` |
| `sequences` | `["fps30", "fps60", "play"]` | capture v2: which frame sequences to render; `[]` turns them off (CAPTURE.md "Frame sequences") |
| `tiers` | every tier the effect has | capture v2: `High`, `Medium`, `Low`; must contain `High` |
| `character`, `target_count`, `target_spacing`, `source_socket`, `target_socket` | none, 0, 3.5, `hand_r`, `chest` | a prefab path or `placeholder`; binds every `ChainLightningBinder` |

Use the camera, lighting and seed of the approved vfx-style profile's `capture` block: `vfx-lint`'s
`capture-conditions` row compares them with `stats.json` (`scripts/vfx/vfx_lint_rules.py` `rule_capture_conditions`).
A sample character is given by its Sandbox path (`Assets/Showcase/Characters/VfxTestCharacterMale.prefab`, or the
`Samples~/Showcase/...` path through `vfxcli.py`). For a lane use `gameplay` or `close`: `side` looks down the lane.

## How it runs

`VfxCli.Run("capture")` checks the arguments in edit mode, stores the job and enters play mode (a domain reload);
the job builds the stage (other loaded scenes' roots deactivated), sets `runInBackground` and `captureDeltaTime`,
holds the effect still for `settle_frames` at every sample and probe before reading counts, writes the files, leaves
play mode and only then writes the result. `vfxcli.py` waits for it (about 15 s for BurstQuads through the editor,
30 s in batch). The editor must be in edit mode, compiled, with no other capture; a script change during a capture
fails the job.

## Outputs and how to read them

- `frame-<t>.png` per sample (sRGB, after post), `contact-sheet.png` (sample order, left to right, top to bottom).
- Capture v2: `stage.png` (the empty stage, the baseline of every lit mask) and `seq-fps30/`, `seq-fps60/`,
  `seq-play/` with `frame-NNNN.png` (4-digit index; no settle hold, so a strip born on the hit frame shows).
- `stats.json`: `effect` (project path), `recipe_sha256`, `seed`, `delta_time`, `camera`, `lighting`, `unity`,
  `vfx_graph`, `duration_seconds`, `alive` (`peak`, `samples[{t, count}]`), `bounds`, `systems[{name, capacity,
  peak}]`, `frames[{t, file, sha256, mean_luminance, max_luminance}]`, `contact_sheet`, `resolution`,
  `probe_interval`, `settle_frames`, and the optional `characters` (null without) and `binders` (empty without).
- Capture v2 fields, all optional: `hit`, `luminance`, `colors`, `gpu_platform`, `quality_tiers.<tier>` (`layers`,
  `gpu_ms`, `baseline_gpu_ms`, `overdraw`, `draw_calls`, `quality_scale`, `spawn_rate_scale`, `alive_peak`,
  `timed_frames`), `sequences[]` (`frames[]` with `lit_fraction` and `strong_fraction`, `contact`), `stage`, `play`
  (`camera_max_offset_m`, `camera_residual_m`, `impulses_fired`, `distortion_tear_px_max`, `scrambled_blocks_max`,
  `scrambled_block_share_max`, `tear`) and `bounds_coverage`. Definitions: CAPTURE.md "Capture v2" and "Outputs".

Reading order (CAPTURE.md "Reading the evidence"):

1. **Look at the contact sheet first:** does the effect read at gameplay distance, does colour change over life as
   intended, is it lost against the day backdrop or blown out at night?
2. `alive.peak` against `systems[].capacity`: a peak at capacity means dropped particles.
3. `alive.samples` against `meta.phases`, and `duration_seconds` against `meta.duration_seconds`; null duration means
   it did not end by `max_seconds` (looping) or never spawned.
4. `max_luminance` near 1: pixels at the top of the ACES curve (bright, bloomed). `mean_luminance` compares a frame
   with the empty stage (the last sample of a finished effect). HDR values of the graph are `inspect` `hdr_colors`.
5. `bounds` against the intended area (with `Manual` bounds it only repeats the box).
6. `recipe_sha256` must equal the current recipe's hash, or the evidence is of another recipe: rebuild and recapture.

## Determinism and limits

- Two captures with one seed must agree on the `alive` counts; equal PNG hashes are observed, not promised (GPU and
  driver; with characters the frames took one of two reproducible hash sets).
- Measured now (CAPTURE.md "Measures", "Limits"): per tier GPU frame time, overdraw and draw calls, the bounds
  coverage, the contact frame of the sequences and the Play-mode camera offsets and tear. They are measures of the
  Windows editor, not an effect budget.
- **Not measured:** overdraw of an effect with a six-way lit output (URP has no debug override for it; GroundSlamImpact
  has none in any tier, so `budget-overdraw` is `NOT_AVAILABLE`, or WARN naming the tier when only some budgeted tiers
  lack it); Android GPU time (`gpu_platform` is never `android` from this capture; it comes from a device run).
- **`gpu_ms` is the whole editor frame** (about 1.2 ms): subtract `baseline_gpu_ms` and expect the difference to lie
  inside the run-to-run noise for light effects; read draw calls and overdraw instead.
- **The `play` sequence is not deterministic for an effect with a `VfxImpulseCue`:** the shake ticks on wall time
  (`Time.unscaledDeltaTime`), so play frames and `play.camera_max_offset_m` differ from run to run. `fps30` and `fps60`
  are reproducible. Two captures with one seed must agree on `alive`; `gpu_ms` is a timing and always differs.
- **Contact rule:** the contact frame is the first sequence frame with `t >= hit.time`; `contact.dropped` is true when
  `strong_fraction < 0.5 * next_strong_fraction` and `next_strong_fraction > 0.001`, on the strong mask
  (`|dY'| >= 64/255` against `stage.png`; the lit mask is `|dY'| >= 4/255` and cannot see a missing bolt). At the
  `client` camera a slam can stay under the 0.001 floor, so `dropped` stays false.
- **Tear rule:** `play.tear` is true when `play.scrambled_block_share_max > 0.25` (16 x 16 blocks of the play frames
  that moved stage content without new light; shaken frames are skipped). Calibrated on one effect at 640 x 360 with
  `gameplay`: RingBand 0.06 reads at most 0.122, NoiseNormal 0.18 at least 0.44. `distortion_tear_px_max` is
  information only; `play.scrambled_blocks_max` is the largest scrambled-block count.
- No lint row grades `sequences`, `contact` or `play` today: they are capture evidence for the critic and the
  owner's Play-mode review.
- A prefab plays with its own exposed values; scene references other than chain binders (meshes, skinned meshes,
  custom binders) are not set: the Showcase covers those for the person's Play-mode review.

## Capture pitfalls

Verified failures recorded in UnityVFX `Documentation~/AUTHORING.md`, section "Pitfalls" (sub-section named):

- **Do not judge an effect from edit mode or an unfocused editor:** a script-made `VisualEffect` stays culled in edit mode, and play mode does not advance without `runInBackground`; use `capture` (`Documentation~/AUTHORING.md`, "A `VisualEffect` made by a script in edit mode does not simulate"; "Play mode in an unfocused Sandbox editor does not advance").
- **`aliveParticleCount` lags by up to 60 frames:** never read counts yourself; `capture` holds the effect for `settle_frames` (min 62) before each read (`Documentation~/AUTHORING.md`, "`aliveParticleCount` lags by up to 60 frames").
- **`ScreenCapture.CaptureScreenshot` can write a black frame** (27,260 bytes): look at every screenshot and retake (`Documentation~/AUTHORING.md`, "Other observations").

Who reads the evidence: the `vfx` lead's `/rpg-factory:vfx-lint` reads the recipe, an `inspect` result and
`stats.json` (`scripts/vfx/vfx_lint_rules.py` docstring) and the delivery record cites them.

## Capture v2 (per quality tier, frame-accurate, GPU ms, overdraw)

Capture v2 exists in UnityVFX at 5acbf99 (CAPTURE.md "Capture v2"). It feeds the lint rows `layer-count`, `value-structure`, `white-reserved`,
`palette-values`, `brightness-area`, `budget-gpu-ms`, `budget-overdraw`, `tier-parity` and `golden-histogram`. It keeps
`schema` `cuvara.vfx-capture/1`: the fields are optional additions, there is no `cuvara.vfx-capture/2`
(`scripts/vfx/data/plan.json`, `capture_schema_note`). The plugin mirror of the fields is
`docs/schemas/vfx-capture.schema.json`, which leaves every v2 field optional; their meaning is in the docstring of
`scripts/vfx/vfx_lint_rules.py`. A measure the capture could not take is left out and its row is `NOT_AVAILABLE`.

| Capability | Where it stands |
|---|---|
| One pass per quality tier (High, Medium, Low), `quality_tiers.<tier>` with `layers[]`, `gpu_ms`, `baseline_gpu_ms`, `overdraw`, `draw_calls`, `quality_scale`, `spawn_rate_scale`, `alive_peak`, `timed_frames`, plus `gpu_platform` | documented: CAPTURE.md "Passes", "Measures". Any measure that could not be taken is left out |
| Measured GPU time (FrameTimingManager) and overdraw (URP overdraw debug pass) | documented: CAPTURE.md "Measures". No overdraw for six-way lit outputs; Windows GPU time only, Android **planned** (device run) |
| `luminance`, `colors[]` over the High still frames against `stage.png` | documented: CAPTURE.md "Capture v2", computed by `Tools~/capture_metrics.py` through `Tools~/luma.py`; `luma.py --format golden` emits `rpg-factory.vfx-luma-histogram/1`, the anchor measure |
| Frame-accurate sampling around the hit | documented: input `hit_time`, sequences `fps30`, `fps60`, `play` (CAPTURE.md "Frame sequences"), `contact` and the 0.25 tear rule ("Measures") |
| `camera` `client`, `bounds_coverage`, `play` | documented: CAPTURE.md "Presets", "Measures" |
| Side-by-side and critique sheets | exist as tools: `Tools~/sidebyside.py` (captures and reference images at matching times, no nearest-frame substitution) and `Tools~/critique_sheet.py` (contact sheet, measured luma, alive counts, declared beats) |
| `vfxcli.py review <effect>`, the owner's review kit | documented: SHOWCASE.md "Review an effect" (flags in "Review kit" below); it is not in CAPTURE.md |

### Review kit (`vfxcli.py review`)

`python Tools~/vfxcli.py review <effect> --capture <capture dir> --critique <critique.json> --lint <vfx-lint.json>`
opens the Showcase at the effect's station for the owner's Play-mode review (`Documentation~/SHOWCASE.md`, "Review an
effect"; flags in the docstring of `Tools~/vfxcli.py`, schema `cuvara.vfx-review/1` of `Tools~/review_bundle.py`).

- **No auto-discovery.** The command finds nothing by itself: pass `--capture` (a folder with `stats.json`),
  `--critique` (the `rpg-factory.vfx-critique/1` file) and `--lint` (the `vfx-lint --json` output) every time. Evidence
  not passed is shown as `NOT_RUN` in the review window, and a missing `--capture` also prints a warning. Optional:
  `--sheet <png>` (wins over the capture's sheets), `--out <dir>`, `--no-open` (only builds `review.json`, needs no
  editor), `--project`, `--timeout`.
- **Editor only.** It needs the Sandbox editor open (`setup-sandbox.py --open`); without one it exits 3. Exit 1 is a
  verb error (no station for the effect, an unsaved scene, the editor already in Play mode), exit 2 an unknown effect
  or usage.
- **`gpu_ms_p99` is always null** in the bundle: capture v2 writes `p50` and `p95` only. Read per-tier GPU time as
  `gpu_ms.p95` (the `budget-gpu-ms` row does).
- Run it only after the critique and lint are saved: the owner looks at the evidence, and a panel that reads `NOT_RUN`
  is not a pass.

What to do now: capture at the profile's camera, lighting and seed with the default sequences and tiers, read
`stats.json` and the sequence frames, and report every field the capture left out as `NOT_RUN` with the reason its
warnings give. A lint row that is `NOT_AVAILABLE` for a missing v2 field is not a PASS and blocks the `lint` step of
`vfx_plan.py`. When UnityVFX documents a further field, move its row out of **planned** in the same change that cites
CAPTURE.md.
