# VFX technique recipes (realistic style)

Layered recipes per effect family. The `vfx` lead reads them when it writes an effect's direction and spec (which
layers, which output type, which timing beats, which reference frames). The `unity-package` engine leg reads them
with `rpg-factory:vfx-graph` when it builds the recipe.

**Status: assembled, not built.** The run lead assembled these recipes from the sources below on 2026-11-29, after
the owner rejected both showcase effects for craft. Every recipe is **unproven until a capture shows it**: the
rework proves or corrects each line. When a capture disproves a line, fix the line and its source here.

Adapted text: the craft notes and the authoring method of vuthelong/unity-csharp-skills (commit `4beee0f`), the expert
notes of scenario-labs/skills (commit `0a105d2`), the layer table and timing rules of andthattoo/unreal-vfx-skill
(commit `17071e4`) and the lessons of LucaBiada/vfxagent are adapted under the MIT licence; copyright lines, commits and
file hashes are in [THIRD-PARTY.md](../../../THIRD-PARTY.md). Unity-Technologies/skills is under the Unity Companion
License: cite it, never copy it. Output and block names follow the VFX Graph version of registry fact `unityvfx-vfx-graph-version`; confirm each exact
menu name with com.cuvara.vfx `catalog` before you write a recipe op. Lines marked **[added]** are the run lead's
engineering inference with no external source: treat them as the weakest lines.

## Sources

Rows cite these keys.

- **RN**: run lead research note of 2026-11-29 for the plan `vfx-showcase-effects` (the recipes task objective in
  `docs/plans/vfx-showcase-effects.json`), sections "Technique recipes" and "Sources to cite". The note itself was
  machine-local; its findings stand in the lines that cite it and in their primary sources listed here.
- **VT**: vuthelong/unity-csharp-skills `plugins/rendering-vfx/skills/particle-vfx-authoring/references/craft.md`
  (MIT, commit `4beee0f`), sections "The bar", "The body around the effect", "Look, judge, fix" and "Element
  palettes". Upstream of craft.md: patch-gg/pixelfx (MIT, commit `5294518`; its craft rules come from Sprite Fusion by
  Hugo Duprez, MIT), named in THIRD-PARTY.md.
- **VM**: vuthelong/unity-csharp-skills `particle-vfx-authoring/SKILL.md` (sections "Measure the game first", "1. Brief"
  to "5. Check and hand over", "Pitfalls"), `references/spec.md` and `references/texgen.md` (all MIT, commit
  `4beee0f`). The method only: the `vfxgen` and `texgen.py` scripts are Shuriken tools of that repository and are never
  copied or run here.
- **VQ**: vuthelong/unity-csharp-skills `plugins/rendering-vfx/skills/optimize-3d-rendering/references/quality-tiers-mobile.md`
  (MIT, commit `4beee0f`), sections "Quality tiers" and "Mobile specifics".
- **VI**: vuthelong/unity-csharp-skills `plugins/rendering-vfx/skills/unity-texture-import/SKILL.md` (MIT, commit
  `4beee0f`), sections "Type and color space" and "Size, mips, and memory".
- **AT**: andthattoo/unreal-vfx-skill `references/effect-recipes.md` (MIT, commit `17071e4`), sections "The idea",
  "Layers", "Per-particle tricks", "Material tricks", "Effect anatomy with starting values", "Timing", "Budgets" and
  "When quads are not enough", translated from Niagara to VFX Graph. Its `scripts/vfx_tex.py` is described as a
  technique only (see "Texture technique"), never copied as code to run.
- **SC**: scenario-labs/skills `scenario-unity-vfx` `references/expert-notes.md` (MIT), cited by expert section
  (Keyser, Damjanov, Favrel and Moreau, Aguiar, Sirhaian, Hovl, Truempler, Unity documentation, "Where experts
  disagree").
- **VA**: LucaBiada/vfxagent `SKILL.md` section "Lessons" and `RECIPES.md` (MIT).
- **WGF**: web-game-factory plugin, skill `game-feel`, its source `runtime/core/craft/game-feel.md` section
  "Polish (production)" (engine-neutral timing values only).
- **SP**: this skill's [style-profile.md](style-profile.md) "Fields" and [production-loop.md](production-loop.md).
- Unity manual pages (written for the version line of fact `unityvfx-vfx-graph-version`; the URLs carry the page's own version):
  - **D-decal** Output Particle URP Lit Decal: https://docs.unity3d.com/Packages/com.unity.visualeffectgraph@17.0/manual/Context-OutputParticleURPLitDecal.html (fact `unityvfx-vfx-graph-version`)
  - **D-lit** Lit output settings (Quad, Mesh, Strip): https://docs.unity3d.com/Packages/com.unity.visualeffectgraph@17.0/manual/Context-OutputLitSettings.html (fact `unityvfx-vfx-graph-version`)
  - **D-6way** Six-way lighting: https://docs.unity3d.com/Packages/com.unity.visualeffectgraph@17.2/manual/six-way-lighting.html and https://docs.unity3d.com/Packages/com.unity.visualeffectgraph@17.0/manual/create-configure-six-way-lit-particle-system.html (fact `unityvfx-vfx-graph-version`)
  - **B-6way** Unity blog, realistic smoke with six-way lighting: https://unity.com/blog/engine-platform/realistic-smoke-with-6-way-lighting-in-vfx-graph
- Lightning: **L-branch** https://discussions.unity.com/t/connecting-multiple-particle-strip-lightning-branches-with-shared-and-unique-properties/949071 ,
  **L-video** https://www.youtube.com/watch?v=R0A0rWljTm4 , **L-bounce** https://forum.unity.com/threads/bouncing-lightning.822189/ ,
  **L-rtvfx** https://realtimevfx.com/t/need-help-with-luos-lightning-bolts-zap-zap/6510
- Slam: **S-slash** Gabriel Aguiar ground slash https://youtu.be/qh3TEYUN6cA , **S-z4gon** https://z4gon.github.io/project/ground-slash-vfx-unity ,
  **S-gdc** https://gdcvault.com/play/1017660/Technical-Artist-Bootcamp-The-VFX , **S-keyser** https://www.youtube.com/watch?v=BOE8osaPzOY ,
  **S-6way** Orson Favrel six-way GDC 2023 https://www.youtube.com/watch?v=uNzLQjpg6UE

## Authoring method

The method of VM (itself adapted from patch-gg/pixelfx and Hugo Duprez, see VT): a spec is clay, trust your eyes, feed
your references. A one-shot recipe makes a mediocre effect; drafts that are captured, looked at and refined make a good
one. The `vfx` lead and the engine leg follow these steps for every effect; the `critique.md` grade comes after the
last round, never instead of the rounds.

1. **Measure the gameplay camera first.** Before the direction: the camera the effect is seen through (perspective
   distance and field of view, or orthographic size), the unit height in metres, the ground and the draw order (what
   goes behind the body: ground marks; what goes in front: flash, sparks), and whether the effect needs the depth or
   opaque texture (VQ). These are the profile's capture viewing conditions (SP "Fields"); never guess them from a
   preview zoom. A direction without them is NEEDS_CONTEXT. (VM "Measure the game first")
2. **One-line brief.** Trigger and spawn point (caster, target, ground, projectile), one-shot or loop and the contact
   moment, element and palette, size relative to the unit, behind or in front of the body. It becomes the direction's
   `purpose`; keep it, it is the brief of the next person. (VM "1. Brief"; VM `spec.md` root keys `notes`, `hitTime`,
   `referenceHeight`)
3. **References first.** Capture or view 2-3 existing effects of the same element for the game's scale and brightness,
   and fix the reference frame of each phase (see "What a direction must name"). (VM "2. References first")
4. **2-3 divergent drafts when the direction is open.** Genuinely different (layer set, silhouette, timing), not
   parameter variants; capture all of them, show the strongest, and record why it won before refining. (VM "3. Draft")
5. **Look, judge, fix: at least 3 rounds; a showpiece takes more.** Each round: read the image, judge the silhouette of
   the busiest frame, the contact frame, the ending and the bright-background version; fix the single worst thing;
   rebuild; capture again. Use dense consecutive frames around the contact time at least once (judge motion and the hit
   from them, not from evenly spaced samples) and check nothing falls below the ground or leaves the frame by
   accident. The engine leg's report lists each round: number, worst problem, fix. (VM "4. Look, judge, fix"; VT "Look,
   judge, fix")
6. **Reads small.** On a phone the playfield is tiny: one clear focal point and a strong silhouette at the busiest
   frame. If the contact sheet cell must be enlarged to tell what the effect is, it fails in game. (VT "The bar" 8)
7. **Numbers, then hand over.** Alive peak, cover, end time and contact time from `stats.json`; then name for whoever
   wires the effect: the asset path, the contact time (damage and the hit reaction on that frame), the despawn time or
   that it loops (the caller stops it) and the spawn point (feet, centre, muzzle). (VM "5. Check and hand over")
8. **Pitfalls that cost a round.** A burst scheduled at time t first shows in the frame one sample step later: put the
   flash slightly before the contact time so it peaks on the contact frame (VM measured about 0.02 s at its 50 Hz
   step; use the capture's own sample interval). Captures fix the random seed, the game does not (VM: another seed shows
   another roll); judging a second seed before sign-off is **[added]**. Edit the recipe or effect file, never the built `.vfx` by hand: a rebuild discards hand edits.
   (VM "Pitfalls")

## Layer count and contrast

- A good hit is 4-7 layers, each with one job: flash, core, shockwave, sparks, debris, smoke, ground mark, lingering
  embers. One emitter with a nice texture looks like a sticker. (VT "The bar" 1)
- Light comes from stacking: a small, short, additive white-hot core over a bigger, softer, lower-alpha tinted glow,
  over the coloured body. Deep saturated colour goes only at the edges and in what fades last. (VT "The bar" 2)
- Dark body under additive: an alpha-blended body gives shape and contrast; darken the base so the additive layers
  have contrast. Sort order: body 0, additive 1, sparks 1, glow 2 above all else. (SC Sirhaian)
- The primary shape carries gameplay; secondary shapes add flavour and never override it. The visual boundary equals
  the damage boundary. (SC Keyser; S-keyser)
- Brightness is a budget spent by gameplay importance; review with the real density (N copies), not the effect
  alone. (SC Keyser)
- Every layer randomises something (size, speed, rotation, lifetime, start delay, colour between two values); no
  linear curves except loops; contrast fast and slow motion. (VT "The bar" 9; SC Damjanov)
- Emissive energy (sparks, arcs, flashes, trails) stays unlit; non-emissive media (smoke, dust, debris, marks) use lit
  outputs when the lighting changes. (SC Favrel and Moreau; SC "Where experts disagree", lit or unlit)
- Shaped elements (cracks, rings, trails) erode to keep a crisp silhouette; soft volumes fade by alpha. (SC "Where
  experts disagree", alpha fade or erosion)
- Element start palettes (lightning core `#ffffff`, body `#c8f0ff` `#7ab8ff`, edge `#5a4dff`; earth sparks `#fff3e0`,
  dust `#c8a07a`, debris `#6b4a33`) are start points only: the `vfx-style` palette binds. (VT "Element palettes"; SP)
- Over-life blocks after a Set block use Multiply composition, or they overwrite it. Name each output context so the
  output render order stays manageable. (SC Aguiar)

### The pixelfx bar

Six craft rules of "The bar" of patch-gg/pixelfx (MIT, commit `5294518`), whose craft rules come from Sprite Fusion by
Hugo Duprez (MIT); both are named in THIRD-PARTY.md section patch-gg/pixelfx. Plan every layer against them; the
engine leg grades them as rows B2, B5 and B17-B20 of the `vfx-graph` skill's `critique.md`.

- **Lines and light, not fills.** Draw rims, streaks, rays and thin rings, and let glow carry the light; a filled disc
  or blob reads as a sticker (B17).
- **No big flat saturated area.** Every filled shape has a value ramp: a hot centre and a darker or tinted rim; deep
  saturation only at the edges and in what fades last (B2).
- **No speckle noise inside shapes.** Interiors change smoothly; grain belongs to its own small layer outside the
  focal shape (B18).
- **Sparks stretch with speed, fall and bounce.** Length follows velocity, gravity pulls them down, the ground bounces
  them with energy loss (B5; the Sparks table below).
- **Many small varied events.** Many small particles that differ in size, lifetime, speed, start time and brightness,
  not a few big uniform ones (B19; B4).
- **A light on every spark.** Each spark has a halo or a hotter core; VFX Graph emits no light per particle, so the
  halo is an additive output or HDR colour, never one real light per spark (B20).

## Lightning and arcs

One continuous strip per bolt, a thin hot core over a wide tinted glow, re-randomised fast. The rejected ChainLightning
drew about 400 short velocity-oriented unlit quads per second and read as scratches (RN).

| Layer | Job | Output and key settings | Build notes | Source |
|---|---|---|---|---|
| Bolt data | the path of each bolt | strip system: Initialize Particle Strip, N strips x P points per strip | `stripIndex` = spawnIndex / P, fed through the Initialize context's own `stripIndex` input per particle (no block can write it); `t` = indexInStrip / (P-1); position = lerp(A, B, t) or a Bezier | RN "Technique recipes"; VA "Lessons" (particle strips); L-branch |
| Jag | the zigzag | Update, Custom HLSL or operators on position | offset perpendicular to the bolt by noise(t*f + seed) * amplitude * sin(pi*t), so both ends stay pinned; two octaves, coarse and fine | RN "Technique recipes"; L-video; L-rtvfx |
| Re-randomise | the flicker of a live arc | seed quantised in time | seed = floor(time*20) (about 20 Hz), or re-burst with about 0.05 s life; a Single Burst spawner loops on its `LoopDuration`, so set it on purpose | RN "Technique recipes"; VA "Lessons" (Single Burst) |
| Core | the white-hot line | strip output, unlit, additive, HDR well above the glow | thin; white; on the same particle data as the glow | RN "Technique recipes"; VT "The bar" 2 |
| Glow | the tinted halo | second strip output, unlit, additive, low alpha | 5-10x wider than the core, tinted with the element colour; Bloom finishes it | RN "Technique recipes"; VT "Look, judge, fix" (washed out: glow alpha 0.3-0.5) |
| Forks | branches | child strip system spawned by GPU events from random points of the main strip | shorter, smaller amplitude, dimmer than the main bolt | RN "Technique recipes"; L-branch; SC Aguiar (GPU event chaining) |
| Restrikes | the strike rhythm | 2-4 bursts per bolt on the same path | flicker scales the emissive of core and glow | RN "Technique recipes"; L-bounce |
| Light | the scene lit by the strike | a URP Light pulsed from script in sync with each strike | VFX Graph emits no URP light; drive the light from one MonoBehaviour, not from an Output Event (which disables instancing) | RN "Technique recipes"; SC Favrel and Moreau |
| Chain | bolts between targets | positions bound in world space | each segment's A and B are world positions of the targets | RN "Technique recipes"; L-bounce |
| Target hit | contact read at each target | sparks (see Sparks) and a small dark scorch decal (see Decal marks) | the scorch is dark, never a tinted soft disc | RN diagnosis and "Technique recipes" |

- A Custom HLSL operator takes at most 4 inputs (akiojin/unity-cli pitfall): pack the jag parameters. (RN "Existing
  skills" 5)

## Impact and ground slam

A slam is a choreography of layers on one contact frame, not one big quad. The rejected GroundSlamImpact had a blown-out
additive halo, an additive AI crack that looked like lightning, flat debris quads, unlit dust and no timing (RN).

| Layer | Job | Output and key settings | Build notes | Source |
|---|---|---|---|---|
| Charge | anticipation | small additive glow plus inward particles | negative radial velocity, a growing charge glow; its own system or effect when the attack has a wind-up | VT "The bar" 5; VT "The body around the effect" |
| Flash | the contact frame | unlit additive quad, one particle | life about 0.1 s, burst exactly 1, 1-2 frames white at hit time | SC Aguiar (explosion values); VT "The bar" 5 |
| Shockwave | the spreading force | ring mesh (see Shockwave) | starts on the contact frame | RN "Technique recipes"; VT "The body around the effect" |
| Crack mark | the lasting ground read | URP Lit Decal (see Decal marks) | dark albedo and a normal map; erode, never a glowing line | RN "Technique recipes" |
| Debris | mass thrown up | Lit Mesh (see Lit debris) | densest burst on the contact frame | RN "Technique recipes" |
| Dust | the volume that lingers | six-way lit quad (see Six-way smoke and dust) | spawns from the first debris collision, not one cloud per pebble | RN "Technique recipes"; SC Favrel and Moreau (activation ports) |
| Sparks | the hot edge of the hit | unlit additive, stretched (see Sparks) | burst 15-25 | SC Aguiar (explosion values) |
| Embers | follow-through | few small unlit additive particles | drift and fade over the follow-through | VT "The bar" 1 and "The body around the effect" |

- Ground snap: pivot on the ground, raycast from y + 1 (a detection distance under 1 never hits). (SC Aguiar,
  ground slash; S-slash)
- Spawn over distance skips frames above 50 units/s (VelocityThreshold): raise it for fast emitters. (SC Aguiar,
  ground slash; SC "Where experts disagree", rate over time or distance)
- Slam references: S-slash, S-z4gon, S-gdc, S-keyser. (RN "Sources to cite")

## Shockwave

A ring mesh with an eroding, scrolling texture plus a distortion pass drawn before the glow; never one soft quad (RN).

| Layer | Job | Output and key settings | Build notes | Source |
|---|---|---|---|---|
| Ring | the wave front | mesh output with a flat ring mesh on the ground, eroding texture scrolled along the ring | fast in, slow out: size curve `[[0,0.3],[0.15,1],[1,1.1]]`; alpha fades from the inside out | RN "Technique recipes"; VT "Look, judge, fix" (floaty; ring looks like a sticker) |
| Distortion | the air bending | an output that samples the opaque scene colour | drawn before the glow: drawn after an additive glow it kept only 31% of the glow's light, drawn before 100%; scene colour holds opaques only | RN "Technique recipes"; SC Hovl |
| Glow | the heat of the front | unlit additive, low alpha, sorted above all | small and short; never the blown-out halo of the rejected slam | SC Sirhaian; RN diagnosis |

- One ring mesh drew 1 layer everywhere against 5-7 layers for a puff ring: the mesh is also the cheaper overdraw.
  (SC Damjanov)
- The distortion output type for URP (a Shader Graph output reading scene colour, with the URP Opaque Texture on) is
  **[added]**: confirm it with `catalog` and a capture before you commit to it.

## Decal marks

| Layer | Job | Output and key settings | Build notes | Source |
|---|---|---|---|---|
| Scorch | the dark burn | Output Particle URP Lit Decal; needs the URP Decal Renderer Feature on the renderer | size 1.75-2x the hit; dark albedo; mask map metallic R, AO G, smoothness A; erode instead of fade | D-decal; RN "Technique recipes"; SC Aguiar (ground slash) |
| Core | the hot centre | second decal (or emissive decal output) over the scorch | size 0.75-1.3x; emissive; fades first | SC Aguiar (ground slash); RN "Technique recipes" |
| Crack | the broken ground | URP Lit Decal with the crack albedo and normal map | dark crack with relief; never a glowing additive line | RN diagnosis and "Technique recipes" |

- Shaped marks erode (alpha threshold over an erosion mask) to keep a crisp edge while they go. (SC "Where experts
  disagree", alpha fade or erosion)
- Channel-packed data (mask maps, normals) imports linear: as sRGB a 0.5 grey reads 0.21. (SC Damjanov)

## Lit debris

| Layer | Job | Output and key settings | Build notes | Source |
|---|---|---|---|---|
| Rocks | mass that tumbles and lands | Output Particle Lit Mesh with 3-5 rock meshes | random rotation and angular velocity; gravity; ground collision with bounce; shrink at end of life | RN "Technique recipes"; VT "The bar" 4; D-lit |
| Landing dust | contact with the ground | GPU event on collision into the dust system | only the first collision plus a random threshold | SC Favrel and Moreau (activation ports, collision attributes, Trigger Event On Collide) |

- Camera-facing quads as debris read as paper flakes: use meshes. (RN diagnosis)
- How one output picks a rock per particle (a mesh count setting and a per-particle mesh index) is **[added]**:
  confirm the setting and its limit with `catalog`.
- The single-mesh Output Mesh context (not a particle output) disables instancing. (SC Unity documentation,
  Instancing)

## Six-way smoke and dust

| Layer | Job | Output and key settings | Build notes | Source |
|---|---|---|---|---|
| Dust body | lit volume that survives day and night | Output Particle Lit Quad, material type Six Way Smoke Lit, two lightmaps, UV mode Flipbook with flipbook blending | swell (size up), drag, alpha fade, soft particles; slow spin | D-6way; B-6way; RN "Technique recipes"; VT "The bar" 3 |
| Contrast | volume read over life | contrast remap | high at birth, low at death | SC Favrel and Moreau (six-way); S-6way |

- Six-way textures bake light, not colour; import at matching max size, BC7, sRGB matching the exporter. Spend
  effort on texture memory, not ALU. (SC Favrel and Moreau, six-way; S-6way)
- Probe lighting is per vertex: octagons or subdivided planes avoid faceting and trim overdraw. (SC Favrel and
  Moreau, six-way)
- Smoke fades by alpha, not size. Never additive smoke: it turns into fog. (SC Hovl; VT "The bar" 3)
- Flipbooks play with a decelerating frame rate: fast at the start, slow at the end. (SC Truempler)
- Sorting costs a dispatch: turn it off on outputs where order does not matter (dark dense smoke). (SC Favrel and
  Moreau)

## Sparks

| Layer | Job | Output and key settings | Build notes | Source |
|---|---|---|---|---|
| Sparks | fast hot fragments | unlit additive quad, oriented along velocity, stretched by speed | life 0.2-0.8 s, speed 2-20, speed scale 0.03-0.08, small width; drag 2-6, gravity; shrink over life | SC Aguiar (explosion values); VT "The bar" 4 and "Look, judge, fix" (sparks look like dots); SC Sirhaian (sparks shrink) |

## Timing

Phases: anticipation, release flash, spread, decay (VT "The bar" 5). Times must also fit the `timing` share bands of
the `vfx-style` profile (SP).

| Beat | Value | Owner | Source |
|---|---|---|---|
| Anticipation | 0.2-0.4 s, or a 1-3 frame wind-up for fast actions; never delays the input acknowledgement | VFX charge layer, timed to the attack animation | RN "Technique recipes"; WGF "Polish (production)" |
| Contact frame | flash + shockwave start + densest burst on hit time; damage and the hit reaction on the same frame | VFX, synced to the animation event | RN "Technique recipes"; VT "The body around the effect" |
| Peak frame | within 0.05-0.1 s of hit time | VFX | VT "The bar" 7 |
| Hit-stop | 30-120 ms on impactful events, never more than once per about 0.5 s | game code (time scale), not VFX: name the owner in the handoff | VT "The body around the effect"; WGF "Polish (production)" |
| Camera shake | small amplitude, decays in under 250 ms; off with reduced motion | game code (camera) | RN "Technique recipes"; WGF "Polish (production)" |
| Spread | fast attack, slow release: size jumps to about 0.8 in the first 20% of life, then creeps | VFX | VT "The bar" 7 |
| Follow-through | 1.5-3 s for big hits and ultimates (hits 0.3-0.8 s total); something keeps moving: embers, rolling smoke, a fading ring | VFX | RN "Technique recipes"; VT "The bar" 7 and "The body around the effect" |

## Layer table and timing rules (any family)

From AT (`references/effect-recipes.md`, commit `17071e4`, MIT; THIRD-PARTY.md), translated from Niagara to VFX Graph.
The values are **starting points for a character-scale effect (about 1-3 m)**, not measured values: scale sizes and
speeds together for bigger or smaller effects, and confirm every block and output name with `catalog`. AT gives
centimetres; the numbers here are in metres and seconds. Short bright layers sell the hit; slower dark layers give it
weight and an aftermath. Not every effect needs every layer: a hit spark is flash + sparks, a dust landing is dust +
ring, a big hit takes 4-7 layers (VT "The bar" 1). Unproven until a capture shows it.

| Layer | Job | Typical life | Blend and VFX Graph output |
|---|---|---|---|
| Flash | one or two big glow quads, the first frame of impact | 0.05-0.15 s | additive, unlit quad |
| Core | the hot body: fire puffs or an energy ball | 0.2-0.5 s | additive, or alpha with HDR emissive |
| Ring / shockwave | one ring quad scaling up fast | 0.2-0.4 s | additive, unlit quad (the ring mesh of "Shockwave" when it must lie on the ground) |
| Sparks | many small streaks, gravity and drag | 0.3-0.8 s | additive, unlit quad oriented along velocity |
| Smoke / dust | puffs that expand, drift, erode | 0.8-3 s | alpha; six-way lit when the lighting changes |
| Debris | chips with gravity, optional bounce | 0.6-1.5 s | alpha quad, or Lit Mesh (meshes read better) |
| Light | one light, very short | 0.1-0.3 s | a URP Light pulsed from script; skip on the mobile tier (VFX Graph emits none) |
| Scorch | lingers on the ground | seconds | URP Lit Decal, or a flat quad |

### Per-particle tricks

What turns a few textures into many looks. Each maps to a recipe block or an exposed property of the master shader.

| Trick | How | Why (AT "Per-particle tricks") |
|---|---|---|
| Random flipbook frame | flipbook output with a random frame index per particle | stops a burst looking like copies |
| Random rotation and spin | random start rotation; angular velocity with a signed range | puffs turn both ways |
| Random size and lifetime | always a range, never one value | uniform lifetimes blink out all at once |
| Size over life | fast early growth, then slow: `[[0,0.3],[0.15,1],[1,1.6]]` | smoke that does not grow looks like a sticker |
| Colour and alpha over life | fade in over the first 5-10 %, fade out to zero; fire runs white, yellow, orange, dark red, then becomes smoke | particles do not pop |
| Erosion instead of fade | drive the erode input 0 to 1 late in life, with a gentler alpha fade | thin edges eat away: dissipating, where a plain alpha fade reads as a ghost |
| Velocity alignment and stretch | oriented along velocity, non-uniform size (about 0.3 x 0.04 m), length scaled by speed | a glow or streak becomes a spark |
| Drag | high start speed plus drag 2-6 | the punch-then-hang of explosions; no drag is weightless |
| Gravity with sign | down for sparks and debris, slightly up for hot smoke and embers | |
| Curl noise | low strength | smoke and magic wander; too much looks like a swarm |
| Camera offset | pull a flash toward the camera | it does not clip into the wall it hit |
| HDR emissive over 1 | colours above 1 (for example `(4, 2, 0.5)`) bloom | the difference between orange and hot; keep alpha-blended smoke at or below 1; the profile's HDR band per tier binds |
| One exposed tint | one property linked into several systems | gameplay retints the whole effect |
| Spawn shape | sphere surface, ring, box or cone | decides a burst's silhouette before anything moves |
| Staggered start | 0.03-0.1 s start delay on later layers | the flash lands first |

### Material tricks

- Additive only brightens: it never reads as smoke and washes out over bright backgrounds. Alpha darkens and occludes
  but costs sorting. Fire usually needs both: an alpha body with an additive core. (AT "Material tricks")
- Soft particles fade the quad where it meets geometry, so no hard intersection line shows. Off on mobile and for
  tiny particles. (AT "Material tricks"; VQ "Depth and opaque textures")
- Flipbook frame blending smooths a low frame count. (AT)
- Two scrolling layers times a mask: a noise texture scrolled at two speeds and multiplied flickers like energy; the mask
  gives the silhouette (a soft line for a beam, a ring for an aura). On a strip it is a trail or beam, on one stretched
  quad a slash or a pillar, on a ring mesh a shockwave band. Erode on that scroll makes a trail or slash break up along
  the noise instead of fading evenly. (AT "Material tricks")
- Reach past sprites on purpose and say so in the direction, because it costs more to author and to render: mesh
  particles for chunky debris and hero shapes (a puff with real volume lights correctly from every side), strips for
  anything that must connect over distance, a custom master shader for distortion, a colour ramp lookup from greyscale,
  polar coordinates or lit smoke. (AT "When quads are not enough", "Material tricks")

### Starting values per effect

Metres and seconds, from AT "Effect anatomy with starting values". Every life and count is a range in the recipe.

| Effect | Layer | Starting values |
|---|---|---|
| Impact / hit spark | Flash | 1 glow, life 0.08-0.12, size 1.5-2.5, scale 0.3 to 1.4 |
| | Sparks | 12-30, life 0.25-0.6, speed 3-9 from a point or a cone along the surface normal, gravity -9.8, drag 2, along velocity, size 0.3 x 0.04, HDR `(4, 2, 0.5)` |
| | Dust, ring (optional) | dust 4-8 puffs, life 0.6-1.2, size 0.6-1.2, speed 0.4-1.4, drag 1.5; ring 1, life 0.25-0.35, scale 0.2 to 3 |
| Explosion | Flash | 1-2 glows, life 0.1, size 6-10 |
| | Fireball | 10-20 flame puffs from an atlas, life 0.4-0.8, speed 2-6, drag 4, size 1.5-3 growing to 1.8x, colour white-yellow to orange to dark red, erode late |
| | Smoke | 12-20 puffs starting 0.05 s later, life 1.5-3, speed 1-3, drag 3, gravity +0.3 to +0.8, size 2-4 growing to 2.5x, dark grey, alpha in fast and out slow, erode over the last half |
| | Sparks, shockwave | sparks 30-60, life 0.5-1.2, speed 6-15, gravity -9.8, drag 1; ring 1, life 0.3, scale to 6x (ground variant: a flat quad facing up); light 1, life 0.2, only where the tier allows |
| Muzzle flash | Flash, glow | 1-2 muzzle shapes from an atlas (random frame), life 0.04-0.06, local space aligned to the barrel, random roll; 1 soft glow, life 0.05 |
| | Wisp, sparks | 2-3 small puffs, life 0.4-0.8, forward drift; 3-8 short sparks. Keep the systems in local space so they stay on the gun |
| Smoke column (loop) | Smoke | rate 6-15 per s, infinite loop, life 2-4, up 0.8-1.5, gravity +0.2, low curl noise, size 0.8 growing to 3x, slow random spin, alpha 0 to 0.5 to 0, erode over the last 40 % |
| Fire (loop) | Flames | 15-30 per s from a flame atlas, life 0.5-0.9, up 1-2, size 0.6-1.2 shrinking toward the end, yellow-white to orange to red, additive or alpha with emissive 3-6 |
| | Embers, smoke | 3-8 per s, tiny (0.04-0.08), life 1-2, up with curl noise; smoke as above, starting where the flames end |
| Magic projectile and trail | Core, trail | looping glow, emissive 5+, slight size pulse; strip with noise scrolled along U and a soft line mask, width tapering over strip age |
| | Sparkles, impact | 20-40 per s tiny glows shed behind, life 0.3-0.6, small random velocity; the impact recipe tinted with the same exposed tint |
| Slash / melee arc | Arc | one quad or a curved mesh card, streak texture scrolled across U, arc mask, erode 0 to 1 over 0.15-0.25 s so it tears away along the swing; a few sparks along the arc; under 0.3 s overall |
| Shockwave / ground ring | Ring, dust ring | 1 ring facing up, life 0.3-0.5, scale 0.2 to 5 with a cubic ease-out, alpha fading from mid-life; 12-20 dust puffs spawned on a ring shape moving outward with heavy drag |
| Aura / pickup glow (loop) | Glow, column, motes | 1 persistent glow with a slow size pulse; a scrolled ring or column; a few rising motes at a low rate |

### Timing rules

- Readability comes from contrast in time: bright layers are over in a few frames, dark layers linger. If an effect
  feels weak, shorten and brighten the flash and add drag before adding particles. If it feels noisy, cut counts and
  lengthen the smoke. (AT "Timing")
- A one-shot effect has a finite loop on every system so the effect completes and the pool gets it back; one looping
  system keeps the whole effect alive. (AT "Timing"; VM "Setup" 5, pool return) How a finished one-shot returns to a
  pool is in `recipe-format.md` "Runtime API".
- Later layers start 0.03-0.1 s after the flash. (AT "Per-particle tricks")
- Times also fit the profile's `timing` share bands (SP).

### Budgets and mobile gates

The profile's platform budgets bind (`max_alive_particles`, `max_systems`, `max_texture_memory_bytes`, SP "Fields");
these are the craft rules behind them.

- Overdraw (translucent layers covering one pixel) is the real cost, not particle count. Prefer one large quad with a
  good texture to many overlapping ones. (AT "Budgets"; SC Damjanov)
- Mobile starting point: under about 50 alive particles per effect, 3-4 systems, no lights, soft particles off, large
  quads brief. Desktop and console: hundreds per effect as a starting point, then measure against the profile's device
  budgets. VFX Graph particle simulation always uses GPU compute: size Initialize capacity for the measured alive peak
  plus burst headroom, and cut unnecessary systems and overdraw. One system can feed several outputs. A low-end target
  without compute needs a separate Shuriken/CPU particle fallback, decided in scope before graph authoring.
  (Adapted AT "Budgets": dropped Niagara's CPU/GPU simulation switch threshold; VFX Graph capacity and fallback
  mapping from `recipe-format.md` "VFX Graph rules".)
- Effects spawned often use fixed `Manual` bounds that enclose their full travel, rather than automatic bounds
  recalculated every frame; confirm the setting name with `catalog`. (Adapted AT "Budgets": use VFX Graph's manual
  bounds; UnityVFX AUTHORING.md "Pitfalls", "The default bounds mode warns on every build"; no `Recorded` default.)
- Texture sizes: 64-128 px for sparks and dots, 128-256 for glows, rings and smoke, 512 only for big ground marks.
  (VM "Procedural textures")
- Quality-tier gates (VQ "Quality tiers" and "Mobile specifics"), each checked on the lowest tier the style profile
  budgets, not only on the desktop tier:
  - HDR is off on the Low tier, so no value above 1 exists there: bloom and HDR emissive looks must still read
    (contact frame of Low and High side by side: same silhouette, same focal point).
  - Depth and opaque textures are off on Low: soft particles, distortion and depth-based decals are unavailable; the
    recipe names its fallback per output (no distortion; a flat quad instead of a decal). Enable them per camera, only
    where an output needs them.
  - Any pass that reads camera colour or depth forces an MSAA resolve and store, which raises the cost sharply; check
    the cost with the real renderer settings.
  - Bloom runs at a downscaled resolution on mobile; avoid bokeh, motion blur and screen-space effects on Low.
  - Set the target frame rate explicitly (30 or 60), and look at the overdraw view of the busiest frame.
  - Never ship a failing tier: drop the least visible layer first, then halve the counts and raise the size. (VT "Look,
    judge, fix", over budget)
- The measured numbers (alive peak, overdraw p99, GPU p95 per tier) are graded in `critique.md`.

### Texture technique

Sources: AT "The idea" and `scripts/vfx_tex.py` (commit `17071e4`, MIT; described, never copied as code to run), VM
`references/texgen.md` (commit `4beee0f`, MIT; described, never copied as code to run) and VI (MIT). Which source makes
each texture (procedural, or a gen-run through `rpg-factory:asset-gen`) is decided by the kind table and the ladder in
[production-loop.md](production-loop.md), section "Texture sources"; the table below says what each texture makes, not
who makes it.

- A small texture set covers a great deal; what makes a quad read as fire, smoke or a spark is what it does over its life
  (AT "The idea"). Kind of the table in brackets:

  | Texture | Makes |
  |---|---|
  | soft glow, radial falloff (`glow`, `mote`) | flashes, blooms, cores, soft sparks, embers |
  | streak / spark (`streak`, `spark`, `trail-band`) | sparks and debris trails stretched along velocity, speed lines |
  | ring (`ring`) | shockwaves, charge rings, ground decals |
  | smoke puffs, 4-8 variations in one atlas (`smoke-puff`, `smoke-flipbook`) | smoke, dust, steam, clouds with a random frame per particle |
  | flame or wisp shapes in an atlas (`flame`, `fire-flipbook`) | fire, magic, energy |
  | tiling noise (`noise`, always procedural) | beams, auras, trails, heat, erosion masks when scrolled |
  | hard chips or shards (`debris`) | debris, sparks with a silhouette |

- Channel layout: a shape is white RGB with the shape in alpha, so the particle colour tints it and both additive and
  alpha blends work; tiling noise is greyscale in RGB; a band (soft line across V) is the mask of a strip or beam; art
  drawn on black becomes alpha by luminance. (AT `vfx_tex.py` `shape` and `pack --luma-alpha`; VM `texgen.md` "Output
  channels")
- Flipbook: pack equal cells row-major, left to right, top to bottom, and enter the grid in the output's flipbook size.
  Generated flipbooks run over t = 0..1: a glow expands and fades, a ring expands, thickens and fades, smoke grows,
  thins and dissipates, noise scrolls one full period so it loops seamlessly; a one-shot plays one cycle. Confirm the
  frame order of the VFX Graph output in a capture. (AT `vfx_tex.py` `pack`; VM `texgen.md` "Flipbooks")
- Judge before using: procedural textures look clean and generic, good for glows, rings, sparks, smoke and noise, weak
  for stylised hand-painted shapes. Read the image; vary the seed and keep 2-3 smoke variants so repeats do not look
  identical; a shape that touches the texture edge smears under clamp wrap, so shrink it or raise the falloff. (VM
  `texgen.md` "Judge before using", "Import in Unity")
- Import (VI): colour art sRGB on, with alpha is transparency on to avoid dark fringes; data (mask maps, noise, flow)
  sRGB off; flipbooks keep mips on, Clamp wrap and a power-of-two grid; shapes Clamp, tileable noise Repeat; no mips
  only on an orthographic camera. The `import-texture` steps `luminance_to_alpha`, `resize_pot`, `flipbook`, `wrap` and
  `linear` / `srgb` set these (`recipe-format.md`, section "import-texture").

## Assets each family needs

- Crack maps as albedo, height and normal, not glowing lines; rock meshes; six-way lightmaps. (RN "Technique
  recipes", assets)
- Prefer procedural or baked maps where AI generation cannot produce the data (normal, height, six-way lightmaps);
  AI generation alone produced the failing crack texture. (RN "Technique recipes", assets)
- Noise, erosion masks and every other data map are procedural, never AI (the ladder, production-loop.md section
  "Texture sources"). AI gen-runs through `rpg-factory:asset-gen` serve organic art and albedo variation (purposes
  `vfx-sprite`, `vfx-flipbook`, `vfx-trail`, `vfx-albedo-variation`), and a shape kind only with a recorded reason.
  (RN "Technique recipes", assets; SP production-loop step 2)
- The fastest texture is one you do not make: licensed or in-house first; size each texture by its largest screen
  coverage; keep masks as separate grayscale images unless the shader contract is fixed. (SC Truempler)

## What a direction must name

The direction (and the spec built from it) names, per effect, so the engine leg can build and then critique:

- the layers, each with its one job (from the family tables above); (VT "The bar" 1; SP production-loop step 3)
- the output type per layer (unlit, lit quad, lit mesh, strip, decal, six-way); (RN diagnosis; SP production-loop step 3)
- the timing beats with times (anticipation, contact frame, peak, spread, follow-through) and the hit-stop and shake
  owners; (VT "The body around the effect"; WGF "Polish (production)")
- one stored reference frame per phase (anticipation, contact, spread, decay): a file under `vfx/references/<ref-id>/`,
  its `<ref-id>` listed in the direction's `reference_ids`, and one `constraints` line per phase saying what to match
  (`templates/vfx/vfx-direction.md`). The engine leg compares its captures with these frames and grades itself with
  the `vfx-graph` skill's `critique.md` before the owner review; a direction with no stored frame for a phase is
  NEEDS_CONTEXT. (SP production-loop steps 3 and 4)
