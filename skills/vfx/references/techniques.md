# VFX technique recipes (realistic style)

Layered recipes per effect family. The `vfx` lead reads them when it writes an effect's direction and spec (which
layers, which output type, which timing beats, which reference frames). The `unity-package` engine leg reads them
with `rpg-factory:vfx-graph` when it builds the recipe.

**Status: assembled, not built.** The run lead assembled these recipes from the sources below on 2026-11-29, after
the owner rejected both showcase effects for craft. Every recipe is **unproven until a capture shows it**: the
rework proves or corrects each line. When a capture disproves a line, fix the line and its source here.

Adapted text: the craft notes of vuthelong/unity-csharp-skills, the expert notes of scenario-labs/skills and the
lessons of LucaBiada/vfxagent are adapted under the MIT licence; notices are in [THIRD-PARTY.md](../../../THIRD-PARTY.md).
Output and block names follow the VFX Graph version of registry fact `unityvfx-vfx-graph-version`; confirm each exact
menu name with com.cuvara.vfx `catalog` before you write a recipe op. Lines marked **[added]** are the run lead's
engineering inference with no external source: treat them as the weakest lines.

## Sources

Rows cite these keys.

- **RN**: run lead research note 2026-11-29 (`vfx-showcase-effects/research/vfx-craft-research.md` in the pipeline
  state dir), sections "Technique recipes" and "Sources to cite".
- **VT**: vuthelong/unity-csharp-skills `particle-vfx-authoring/references/craft.md` (MIT), sections "The bar",
  "The body around the effect", "Look, judge, fix" and "Element palettes".
- **SC**: scenario-labs/skills `scenario-unity-vfx` `references/expert-notes.md` (MIT), cited by expert section
  (Keyser, Damjanov, Favrel and Moreau, Aguiar, Sirhaian, Hovl, Truempler, Unity documentation, "Where experts
  disagree").
- **VA**: LucaBiada/vfxagent `SKILL.md` section "Pitfalls" and `RECIPES.md` (MIT).
- **WGF**: web-game-factory plugin, skill `game-feel`, its source `runtime/core/craft/game-feel.md` section
  "Polish (production)" (engine-neutral timing values only).
- **SP**: this skill's [style-profile.md](style-profile.md) "Fields" and [production-loop.md](production-loop.md).
- Unity manual pages (written for the version line of fact `unityvfx-vfx-graph-version`; the URLs carry the page's own version):
  - **D-decal** Output Particle URP Lit Decal: https://docs.unity3d.com/Packages/com.unity.visualeffectgraph@17.0/manual/Context-OutputParticleURPLitDecal.html (fact `unityvfx-vfx-graph-version`)
  - **D-lit** Lit output settings (Quad, Mesh, Strip): https://docs.unity3d.com/Packages/com.unity.visualeffectgraph@17.0/manual/Context-OutputLitSettings.html (fact `unityvfx-vfx-graph-version`)
  - **D-6way** Six-way lighting: https://docs.unity3d.com/Packages/com.unity.visualeffectgraph@17.2/manual/six-way-lighting.html and https://docs.unity3d.com/Packages/com.unity.visualeffectgraph@17.0//manual/create-configure-six-way-lit-particle-system.html (fact `unityvfx-vfx-graph-version`)
  - **B-6way** Unity blog, realistic smoke with six-way lighting: https://unity.com/blog/engine-platform/realistic-smoke-with-6-way-lighting-in-vfx-graph
- Lightning: **L-branch** https://discussions.unity.com/t/connecting-multiple-particle-strip-lightning-branches-with-shared-and-unique-properties/949071 ,
  **L-video** https://www.youtube.com/watch?v=R0A0rWljTm4 , **L-bounce** https://forum.unity.com/threads/bouncing-lightning.822189/ ,
  **L-rtvfx** https://realtimevfx.com/t/need-help-with-luos-lightning-bolts-zap-zap/6510
- Slam: **S-slash** Gabriel Aguiar ground slash https://youtu.be/qh3TEYUN6cA , **S-z4gon** https://z4gon.github.io/project/ground-slash-vfx-unity ,
  **S-gdc** https://gdcvault.com/play/1017660/Technical-Artist-Bootcamp-The-VFX , **S-keyser** https://www.youtube.com/watch?v=BOE8osaPzOY ,
  **S-6way** Orson Favrel six-way GDC 2023 https://www.youtube.com/watch?v=uNzLQjpg6UE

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

## Lightning and arcs

One continuous strip per bolt, a thin hot core over a wide tinted glow, re-randomised fast. The rejected ChainLightning
drew about 400 short velocity-oriented unlit quads per second and read as scratches (RN).

| Layer | Job | Output and key settings | Build notes | Source |
|---|---|---|---|---|
| Bolt data | the path of each bolt | strip system: Initialize Particle Strip, N strips x P points per strip | `stripIndex` = spawnIndex / P, fed through the Initialize context's own `stripIndex` input per particle (no block can write it); `t` = indexInStrip / (P-1); position = lerp(A, B, t) or a Bezier | RN "Technique recipes"; VA "Pitfalls" (particle strips); L-branch |
| Jag | the zigzag | Update, Custom HLSL or operators on position | offset perpendicular to the bolt by noise(t*f + seed) * amplitude * sin(pi*t), so both ends stay pinned; two octaves, coarse and fine | RN "Technique recipes"; L-video; L-rtvfx |
| Re-randomise | the flicker of a live arc | seed quantised in time | seed = floor(time*20) (about 20 Hz), or re-burst with about 0.05 s life; a Single Burst spawner loops on its `LoopDuration`, so set it on purpose | RN "Technique recipes"; VA "Pitfalls" (Single Burst) |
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

## Assets each family needs

- Crack maps as albedo, height and normal, not glowing lines; rock meshes; six-way lightmaps. (RN "Technique
  recipes", assets)
- Prefer procedural or baked maps where AI generation cannot produce the data (normal, height, six-way lightmaps);
  AI generation alone produced the failing crack texture. (RN "Technique recipes", assets)
- Use AI gen-runs through `rpg-factory:asset-gen` where it can produce the data: albedo variation, noise, erosion
  masks (purposes `vfx-noise-tileable`, `vfx-sprite`, `vfx-flipbook`, `vfx-trail`). (RN "Technique recipes", assets; SP
  production-loop step 2)
- The fastest texture is one you do not make: licensed or in-house first; size each texture by its largest screen
  coverage; keep masks as separate grayscale images unless the shader contract is fixed. (SC Truempler)

## What a direction must name

The direction (and the spec built from it) names, per effect, so the engine leg can build and then critique:

- the layers, each with its one job (from the family tables above); (VT "The bar" 1; SP production-loop step 3)
- the output type per layer (unlit, lit quad, lit mesh, strip, decal, six-way); (RN diagnosis; SP production-loop step 3)
- the timing beats with times (anticipation, contact frame, peak, spread, follow-through) and the hit-stop and shake
  owners; (VT "The body around the effect"; WGF "Polish (production)")
- at least one reference frame per phase (anticipation, release flash, spread, decay): an artifact ID or path plus
  what to match. The engine leg compares its captures with these frames and grades itself with the `vfx-graph`
  skill's `critique.md` before the owner review; a direction with no reference frame is NEEDS_CONTEXT. (SP
  production-loop steps 3 and 4)
