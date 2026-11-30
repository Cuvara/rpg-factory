# Recipe format, ops, build and apply, texture import

Source: UnityVFX `Documentation~/AUTHORING.md`, sections "Recipe: build and apply", "Texture import" and
"Differences from DESIGN.md" (items 21-33), and `Schemas~/vfx-recipe.schema.json` (`cuvara.vfx-recipe/1`). When
this page and those disagree, they win: re-read them, and `catalog` prints the formats as the build reads them
(`recipe_ops`, `recipe_op_fields`, `texture_steps`, `texture_step_fields`).

## Top level

| Field | Required | Meaning |
|---|---|---|
| `schema` | yes | `"cuvara.vfx-recipe/1"`; anything else fails before any op runs |
| `id` | yes | kebab-case effect id (`chain-lightning`), the id a `VfxLibrary` entry and `VfxPlayer.Play` use; CI `check_recipes.py` enforces the pattern |
| `vfx_graph` | no | the VFX Graph major.minor written for; another installed one is a warning |
| `meta` | no | `duration_seconds`, `looping`, `tags`, `phases` (`name`, `seconds`); not read by `build`, read by capture and lint |
| `ops` | yes | run in order; the first failing op stops the build |

An unknown top-level or op field is an error. For the `vfx` lead's `/rpg-factory:vfx-lint`, `meta.tags` carry
`element:<name>` and `tier:<primary|secondary|ambient>`, and `meta.phases` use `anticipation`, `impact`,
`dissipation` summing to `duration_seconds` (`scripts/vfx/vfx_lint_rules.py` docstring and `PHASES`, `TIERS`).

## Ids and slot addresses

- Every created node has a recipe-local `id` (`^[A-Za-z_][A-Za-z0-9_-]*$`, unique); blocks have their own ids.
- `apply` starts from the ids `describe` prints (`c0`, `c0.b1`, `o2`, `p0`); new nodes may not reuse one.
- A slot is `<id>.<slot path>` (`init.bounds.center`, `burst.Count`, `tint._Color`); an unnamed slot (math operator
  output) is `<id>.#<index>`; `<id>.out` is the only output of a node with exactly one (a parameter's `o`).
- `link_slots` goes from an output slot to an input slot; `set_slot` and `slots` maps address input slots or a
  parameter's value.

## Ops

| Op | Required | Optional |
|---|---|---|
| `add_parameter` | `id`, `type`, `name` | `value`, `exposed` (default true), `category`, `tooltip` |
| `add_context` | `id`, `type` | `variant`, `label`, `settings`, `slots` |
| `add_block` | `id`, `context`, `type` | `variant`, `settings`, `slots` |
| `add_operator` | `id`, `type` | `variant`, `settings`, `slots` |
| `set_setting` | `node`, `name`, `value` | |
| `set_slot` | `slot` | `value`, `space` (`None`, `Local`, `World`) |
| `link_slots` | `from`, `to` | |
| `link_flow` | `from`, `to` | `from_slot`, `to_slot` (default 0) |
| `use_subgraph` | `id`, `asset` | `context` (required for a `.vfxblock`, refused otherwise), `slots` |
| `set_output` | `node` | `texture`, `blend_mode`, `color_mapping`, `gradient` |
| `comment` | `text` | `title` |

- **`type`** is the catalog `type` (`VFXSpawnerBurst`) or `type_full`; **`variant`** a catalog `variant.id`
  (`Spawn/Single Burst`, `Context/#2Output Basic/Output Particle|Unlit|Quad`). Without `variant` a type with several
  entries (`SetAttribute`, `AttributeFromCurve`) gets its field defaults and `settings` pick the attribute.
- **`settings` run before `slots`**: a setting can change the slots (`attribute` turns `_Lifetime` into `_Color`,
  `Random` gives `A` and `B`).
- **Values:** enums by name (flags `"A, B"` or a list); `Vector2/3/4` arrays; `Color` `[r, g, b(, a)]`, HDR above 1
  allowed, linear; `Gradient` `{"mode", "color_space", "color_keys": [{"t", "color"}], "alpha_keys": [{"t",
  "alpha"}]}` (at most 8 keys each); `AnimationCurve` `[[t, v], ...]` or `{"keys": [...], "pre_wrap", "post_wrap"}`;
  VFX structs as objects of their fields (`{"center": [0, 1, 0], "size": [4, 4, 4]}`), a one-field struct also as
  that value. A map changes only the fields it names.
- **Asset values** (texture slot, `Texture2D` parameter, `set_output` `texture`): a project path (`Assets/...`,
  `Packages/com.cuvara.vfx/...`), `{"guid": ...}` or `{"path": ...}`; a missing asset or wrong type is an error.

## Graph shapes the VFX Graph samples use

From AUTHORING.md "What Unity's sample graphs show": a system is `VFXBasicSpawner` -> `VFXBasicInitialize` ->
`VFXBasicUpdate` -> one or more outputs, joined by `link_flow`. A burst is `VFXSpawnerBurst` (`repeat` `Single` or
`Periodic`, `Count`, `Delay`); a rate is `VFXSpawnerConstantRate` (`Rate`). GPU events are slot links (`TriggerEvent`
`evt` -> a `VFXBasicGPUEvent` context). Colour over life is `AttributeFromCurve` (`attribute` `color`, `SampleMode`
`OverLife`, `Composition` `Multiply` in an output). Blend is the output setting `blendMode` (`Opaque`, `Alpha`,
`Additive`, `AlphaPremultiplied`); an additive quad is `VFXPlanarPrimitiveOutput` with an `Orient` `FaceCameraPlane`.

## Worked example

`Tests/Fixtures/BurstQuads/BurstQuads.vfxrecipe.json`: an exposed `Color` parameter `Tint`; spawner with a single
burst of 24; Initialize with `capacity` 32, `boundsMode` `Manual` and a 4 m box, lifetime `Random` `Uniform`
0.6-0.9, velocity `Random` `PerComponent`; Update; an unlit quad output with `Orient`, a `color` block fed by
`p_tint.out -> tint._Color`, colour over life, `set_output` `blend_mode` `Additive`; three `link_flow` ops.
Copy its shape, not names from memory.

## What build and apply do

Check the recipe -> create the graph in `Assets/CuvaraVfxBuildTemp/` (`apply` copies the asset there) -> bring it to
the current graph and resource versions before the first op -> run the ops through the bridge -> compile in memory,
re-import, collect node, log and shader errors (any error stops; the real asset is untouched; a logged graph
upgrade is an error for `build`) -> copy over `<Name>.vfx`, keep its `.meta` (`guid_stable`). Payload: `recipe_sha256`,
`recipe_id`, `asset`, `ops_applied`, `compile_errors`, `created`, `guid_stable`, `previous_sha256`, `sha256`,
`describe_sha256`, `systems`, and `op_error` (`index`, `op`, `message`, `valid_names`) on failure.

Subgraphs (`use_subgraph`): `.vfxoperator` -> operator `VFXSubgraphOperator`, `.vfxblock` -> block in `context`
(its `m_SuitableContexts` must allow it), `.vfx` -> context `VFXSubgraphContext`; `slots` are the subgraph's
exposed parameters. Create subgraph assets in the graph window or with `VfxGraphBridge.GraphEdit.CreateSubgraph`.

## import-texture

Arguments: `source` (PNG, absolute allowed), `target` (`.png` inside the project or the package), `transform`
(ordered steps, a name or `{"step": name, ...}`).

| Step | Parameters | Does |
|---|---|---|
| `luminance_to_alpha` | `color`: `keep`, `white`, `unpremultiply` | alpha = Rec. 709 luminance; `unpremultiply` turns an image on black into straight alpha |
| `premultiply` | none | RGB times alpha |
| `pack_channels` | `r`, `g`, `b`, `a` | each channel from a constant or `{"file", "channel"}` (`r`, `g`, `b`, `a`, `luminance`) |
| `resize_pot` | `max_size` | nearest power of two per axis, then halve to `max_size`; integer box filter |
| `flipbook` | `columns`, `rows` | records and checks the frame grid; moves no pixel |
| `wrap` | `u`, `v` or `mode` | `repeat` or `clamp` (default clamp) |
| `linear` / `srgb` | none | import as data (masks, noise, flow) or as colour (default) |

Resize straight-alpha colour after `premultiply`, or the transparent black darkens the edges. Same source and
transform give the same `output_sha256`. Import settings: Default texture, mip maps, bilinear, `npotScale` `None`
(a non-power-of-two size is a warning), compressed, not readable. A failed write restores the previous PNG and
`.meta`. Record `source_sha256` (the approved generation) and `output_sha256` (the game texture) in the delivery
record.

## Pitfalls from other VFX Graph tools

Adapted from other tools that build VFX Graph assets through the editor API: vfxagent (LucaBiada, MIT) and
scenario-unity-vfx (scenario-labs, MIT), see `THIRD-PARTY.md`, plus facts from akiojin's unity-cli (no text copied).
They are not yet reproduced through our recipe ops unless a bullet cites UnityVFX `Documentation~/AUTHORING.md`. A
pitfall reproduced in UnityVFX moves to AUTHORING.md "Pitfalls" and to the `SKILL.md` "Pitfalls" list; then the bullet
here shrinks to a pointer. Each bullet: symptom, cause, recipe-level fix, source.

- **A strip system cannot assign its particles to strips (no block does it).** Cause: no block writes a
  particle's strip index (a Custom HLSL block fails with "The attribute `stripIndex` is not writable"; a
  `Set Strip Index` block only gives a constant). Fix: feed the Initialize context's own `stripIndex` input per
  particle with `link_slots`: an operator chain from the spawn or particle index divided by the points per strip
  (a parameter), built with `add_operator` (names from `catalog`), into `init.stripIndex`; `particleIndexInStrip` then
  follows spawn order. Related, recorded in UnityVFX: AUTHORING.md "`spawnTime` cannot be stored on a particle" (a
  read-only attribute is worked around the same way, with data the graph can write). Source: vfxagent
  `SKILL.md`, "Lessons" (particle strips). Not yet reproduced in UnityVFX.
- **A one-shot effect fires again a moment later (a second burst refills the system).** Cause: a spawner with a
  `Single` burst still loops with the spawner's own `loopDuration` and `loopCount`. Fix: on the spawner
  `add_context` set `loopCount` `Constant` with slot `LoopCount` 1 (and a `LoopDuration` that covers the burst), as
  the ChainLightning and GroundSlamImpact spawners do; never leave `Infinite` on a one-shot. Source: vfxagent
  `SKILL.md`, "Lessons" (`Single Burst` spawner loops). Not yet reproduced in UnityVFX.
- **A graph with a Custom HLSL operator stops compiling.** Cause: a VFX expression takes at most 4 parents, so a
  Custom HLSL **operator** whose function has 5 or more parameters breaks the asset (a Custom HLSL **block** has no
  such limit). Fix: pack inputs into `float2`, `float3` or `float4` parameters, split the function in two operators,
  or move the work into a block. Source: akiojin unity-cli, `unity-vfx-graph` `SKILL.md`, "Hard Rules"
  (the 4-input limit). Not yet reproduced in UnityVFX.
- **A size or colour curve over life ignores the value set before it.** Cause: an over-life block (`AttributeFromCurve`
  or `SetAttribute` after a set) left on `Composition` `Overwrite` replaces the earlier value. Fix: `set_setting`
  `Composition` `Multiply` on every over-life block that scales a base value (outputs usually, Initialize keeps
  `Overwrite`); UnityVFX AUTHORING.md "What Unity's sample graphs show" ("Colour over life") records the `Multiply`
  default for outputs, and "The GroundSlamImpact dust read as a solid wall" shows `Multiply` on `alpha`. Source:
  scenario-unity-vfx `references/critique.md`, "F. Mistakes table" and `references/expert-notes.md`, "Gabriel Aguiar".
  The Overwrite symptom itself is not yet reproduced in UnityVFX.
- **`VisualEffect.Play()` spawns nothing after a custom event was wired.** Cause: wiring an Event context into
  Spawn Start removes the implicit `OnPlay` binding (the asset's event list shows only your event and `OnStop`).
  Fix: send the custom event from code (`SendEvent`), or keep an `OnPlay` event context wired to the same spawner;
  list the events with `describe` after the build. Source: scenario-unity-vfx `references/critique.md`, "F. Mistakes
  table" and `references/procedures.md`, "P5. VFX Graph asset from a template, exposed property and event, contract
  test"; akiojin unity-cli, `unity-vfx-graph` `SKILL.md`, "Preferred Flow" (runtime playback uses `OnPlay`). Not yet
  reproduced in UnityVFX.
- **An exposed parameter does nothing at runtime** (`SetFloat` is ignored, the value is not listed). Cause: a parameter
  that feeds no slot is stripped at compile. Fix: every `add_parameter` is the `from` of at least one `link_slots`
  (give each far consumer its own link); check `describe` after the build. Source: akiojin unity-cli,
  `unity-vfx-graph` `SKILL.md`, "Hard Rules" (parameters must be used to survive). Not yet reproduced in UnityVFX.
- **A `set_slot` value has no effect.** Cause: a linked input ignores its constant. Fix: set the value on the
  operator or parameter that feeds the link, or drop the `link_slots`; never both. Source: akiojin unity-cli,
  `unity-vfx-graph` `SKILL.md`, "Hard Rules" (linked slots ignore constants). Not yet reproduced in UnityVFX.
- **`build` is green but `systems` is empty, or the particles simulate and nothing renders.** Cause: a system is
  compiled only when its contexts are chained Initialize first and an Output last by `link_flow` (wrong order is
  skipped without an error), and an Output with no flow link from an Update gets its own empty particle data. Fix:
  after every build read `systems` (one entry per system you wrote) and `describe`; chain Spawner -> Initialize ->
  Update -> every Output with `link_flow`. Source: vfxagent `SKILL.md`, "Lessons" (`VFXDataParticle.CanBeCompiled`,
  disconnected Output). Not yet reproduced in UnityVFX.
- **A Custom HLSL block builds, then the GPU shader fails with `invalid subscript '<attribute>'`.** Cause: a Custom
  HLSL block reads or writes only attributes the system already stores; a new one (a seed, `particleId`, an alpha,
  a size or colour that is a graph constant) is not stored, and the in-memory compile still says success. Fix: add a
  `SetAttribute` block for that attribute in Initialize first (so the system stores it), or derive the number from a
  stored one (hash the random `lifetime`, which needs `Random` with `A` different from `B`); read the generated
  shader errors in the `build` result. Source: vfxagent `SKILL.md`, "Editing internals" and "Lessons";
  `RECIPES.md`, "Per-particle randomness in a script-added block". Not yet reproduced in UnityVFX.
- **Custom HLSL fails to generate (`syntax error: unexpected token 's'`, or `Kernel at index (0) is invalid`).**
  Cause: an apostrophe anywhere in VFX HLSL, comments included, breaks the generator; also, every Custom HLSL block
  includes its whole shader file in its own context, so a second function in a file that touches an attribute that
  context does not store breaks the other block. Fix: no apostrophes in `m_HLSLCode` or any `.hlsl` file, one
  attribute function per `.hlsl` file, a distinct helper name per file. Source: vfxagent `SKILL.md`, "Editing:
  use the op-script interpreter" and "Lessons". Not yet reproduced in UnityVFX.

## VFX Graph rules

Adapted rules for building and debugging graphs, mapped to recipe ops. Never hand-edit `.vfx` YAML and never script the
editor's internal graph model: the recipe builder (`vfxcli.py build` / `apply`, which drives `VfxGraphBridge`) is the
sanctioned way to change a graph here. The vuthelong skill says "do not script edits to the graph"; that line does not
apply to our builder and is not adopted. A rule that duplicates "Pitfalls from other VFX Graph tools" or UnityVFX
`Documentation~/AUTHORING.md` "Pitfalls" (written AUTHORING below) is cited, not repeated. Exact block and setting names come from `catalog`,
not from this page. Licenses and full texts: `THIRD-PARTY.md`.

Sources (all MIT; the tag is what the Source column names):

| Tag | Repo, file, commit |
|---|---|
| `vu-skill` | vuthelong/unity-csharp-skills, `plugins/rendering-vfx/skills/unity-vfx-graph/SKILL.md`, `4beee0f` (its own sources: a5c-ai/babysitter and AlexeyPerov/Unity-Open-MCP, MIT) |
| `vu-auth` | same repo and commit, `.../unity-vfx-graph/references/graph-authoring.md` |
| `vfa-skill` | LucaBiada/vfxagent, `Packages/com.fenyce.vfxagent/Skills~/vfx-graph/SKILL.md`, `2deebcad` |
| `vfa-rec` | same repo and commit, `.../vfx-graph/RECIPES.md` |
| `aki-rt` | akiojin/unity-cli, `.claude-plugin/plugins/unity-cli/skills/unity-vfx-graph/references/runtime-checklist.md`, `91fb3b5` |

### Rules

| Rule | In recipe terms | Source |
|---|---|---|
| VFX Graph needs compute shaders and an SRP (URP here); it does not run on Built-in or WebGL. Guard with `SystemInfo.supportsComputeShaders` and fall back to a CPU particle effect on low-end targets | Decide before the first op: an effect for a target without compute is a `vfx` scope decision (a CPU particle effect, no recipe) | `vu-skill` Workflow 1 |
| Set Initialize `capacity` and bounds first. Particles beyond capacity are dropped without a message and the full capacity is paid in memory even when none is alive. Capacity = spawn rate x maximum lifetime, plus burst headroom | `add_context` Initialize `settings` `capacity`, `boundsMode`, `bounds`; check `alive.peak` against `systems[].capacity` in `stats.json` | `vu-skill` Contexts, Capacity pitfalls |
| Bounds drive culling. `Manual` is typed, `Recorded` is recorded in the window, `Automatic` is computed on the GPU every frame and costs GPU time. Use `Automatic` only for motion you cannot bound | `boundsMode` `Manual` with `bounds` (AUTHORING "The default bounds mode warns on every build") | `vu-skill` Contexts |
| System space is per system. Local drags every live particle with a moving object; trails, smoke and anything that must stay behind need World | the context space setting (name from `catalog`) | `vu-skill` Contexts |
| Output sorting costs a GPU sort pass: off for additive outputs; strips are ordered by spawn and never sorted | the output sort setting (name from `catalog`) | `vu-skill` Contexts, Performance; `vu-auth` Strips |
| Expose every value gameplay drives. The C# name is exact and case-sensitive: PascalCase, no spaces. An exposed parameter nothing reads is stripped | `add_parameter` `name`, `exposed`; every parameter is the `from` of a `link_slots` (Pitfalls above) | `vu-skill` Workflow 5 |
| Chain systems with events, not copies. A GPU event (`Trigger Event On Die`, `Rate`, `Always` in Update) feeds another system's Initialize, and that system has its own capacity | `TriggerEvent` `evt` slot -> a `VFXBasicGPUEvent` context; AUTHORING Pitfalls: "An Initialize fed by a spawner and a GPU event spawned only the GPU-event particles", "Two GPU events from different systems into one Initialize do not compile" | `vu-skill` Contexts, Data flow |
| An Output Event context sends a named CPU event to code. It disables instancing batching for that asset | a context from `catalog`; handle it in code (Runtime API, Output events) | `vu-skill` Contexts, Performance |
| Package reusable logic as a subgraph (operator, block, context), never as a copied node cluster | `use_subgraph` | `vu-skill` Contexts |
| Custom HLSL only for logic that nodes express badly. It stores no attribute it does not already find in the system | AUTHORING Pitfalls: "Custom HLSL block inputs have a leading underscore", "A Custom HLSL operator takes at most four inputs"; Pitfalls above for the apostrophe and one-function-per-file rules | `vu-skill` Contexts; `vfa-skill` Lessons |
| A Shader Graph output needs a URP Shader Graph with Support VFX Graph on. Its exposed properties become output inputs. Keywords are limited: prefer properties and branches on uniform values | `set_output` and a Shader Graph asset value; AUTHORING Pitfalls: "`describe` does not show a Shader Graph output's graph" | `vu-auth` Shader Graph outputs |
| Depth-buffer collision and camera-dependent operators need Depth Texture on the URP Asset (and Opaque Texture to sample scene colour); without it the block does nothing | project setting, not a recipe op: name it in the effect spec when the effect collides with depth | `vu-skill` URP compatibility |
| Fast particles smear under TAA and STP unless the output generates motion vectors. HDR colour plus Bloom is the glow recipe | output setting from `catalog`; HDR colour keys as in "Values" above | `vu-skill` URP compatibility |
| Sample Mesh and Position (Mesh) read vertices only from a mesh with Read/Write enabled. A wrong mesh in a slot (GUIDs inside slot values) silently kills spawning | asset value of the slot; AUTHORING Pitfalls: "A wrong mesh in a Lit Mesh output kills spawning silently" | `vfa-skill` Editing internals, Lessons |
| The editor keeps loaded graphs in memory: a `.vfx` edited on disk is ignored until reload, and saving from an open graph window writes the in-memory copy back | close the graph window before `build` or `apply`; read the result back with `describe` | `vfa-skill` Lessons |
| Editor-baked data has no recipe op: Point Cache (`.pCache`), SDF (Texture3D), Image Sequencer flipbooks, Timeline control tracks. Bake it in the editor, then reference the asset | asset value in a slot; flipbook sheets go through `import-texture` `flipbook`; every SDF block needs the oriented box that matches the bake volume (a wrong box is the usual "particles float off the shape") | `vu-auth` Point Cache, SDF, Flipbooks, Timeline |

### Symptom, cause, fix

| Symptom | Cause | Fix in recipe terms | Source |
|---|---|---|---|
| Effect pops out when its origin leaves the screen | Bounds too small, or at the origin only | `boundsMode` `Manual` with `bounds` that cover the whole travel | `vu-skill` Capacity pitfalls |
| Particles freeze off-screen, then jump | The asset's culling flag simulates only when visible | Asset Inspector *Culling Flags*: always recompute bounds and simulate, for gameplay-critical effects. No recipe op sets it: record the manual step in the delivery record | `vu-skill` Capacity pitfalls |
| Fewer particles than the spawn rate implies | Capacity reached | Raise `capacity` to rate x maximum lifetime plus burst headroom, or shorten the lifetime; confirm with `alive.peak` | `vu-skill` Capacity pitfalls |
| A burst spawns nothing | The event never reached Spawn Start, or `Count` is 0 | `link_flow` the event context to the spawner; send the event after `OnEnable`. See also Pitfalls above ("`VisualEffect.Play()` spawns nothing after a custom event was wired") | `vu-skill` Capacity pitfalls |
| Effect follows the object it should leave behind | System in Local space | World space on that system (or only its trail system) | `vu-skill` Capacity pitfalls |
| Nothing renders in a build | Compute unsupported, or the asset was stripped | Reference the effect from a `VfxLibrary` entry, a scene, a prefab or an Addressable; check `supportsComputeShaders` | `vu-skill` Capacity pitfalls |
| A startup pop on the first frames | No prewarm | Asset Inspector *PreWarm Total Time*, or `Simulate` before showing; or start fully formed (Techniques below) | `vu-skill` Capacity pitfalls; `vfa-rec` |
| Values set from code revert to the graph defaults | A disabled and re-enabled `VisualEffect` drops its overrides | Set the values after enabling, or hold them in a small component that re-applies them each `LateUpdate` | `vfa-skill` Lessons (`VfxPropertyHold` is vfxagent's class, not ours) |
| Edit mode shows 0 alive and a manual `Simulate()` renders nothing | An unrendered effect barely simulates | Judge in `capture`, never in edit mode. AUTHORING Pitfalls: "A `VisualEffect` made by a script in edit mode does not simulate", "`aliveParticleCount` lags by up to 60 frames" | `vfa-skill` Lessons; `aki-rt` VFX Runtime Verification |
| Soft shapes read as a wall of smoke | Overdraw of large transparent quads | Shrink quads, cut transparent area, drop soft particles on mobile tiers; see Performance below | `vu-skill` Performance |

### Performance

- Budget GPU time, not particle count. Fill rate (overdraw of large transparent quads) dominates: smaller quads, alpha
  clipping, flipbooks with less transparent area, no soft particles on mobile. Overdraw and GPU time are not measured
  by `capture` (`capture.md`, "Not measured"); they are `critique.md` numbers and a human device run.
- Keep `capacity` near real need; do not use `Automatic` bounds on many instances.
- One `.vfx` asset for many identical effects: instances of one asset batch when its *Instancing* setting allows it.
  Output events and GPU events can disable it; the asset Inspector reports why.
- Pool `VisualEffect` objects: `Reinit()` then `Play()` instead of `Instantiate` and `Destroy`, which reallocate GPU
  buffers (`VfxPlayer` pools instances, AUTHORING Pitfalls "Other observations").
- Scale cost with distance through an exposed `SpawnRate` or by disabling the component; VFX Graph has no LOD.
  `VFXManager.fixedTimeStep` and `maxDeltaTime` bound simulation cost on frame spikes.
- Size to the viewer: a speck smaller than one pixel at the gameplay camera never reads, so fewer and larger particles
  beat a huge count of tiny ones (`vfa-rec` Budget; its 4M-particle and RTX 5090 timings are a hardware fact of that
  project, not a tier number for us).
- Source: `vu-skill` Performance; `vfa-rec` Budget.

### Authoring recipes

Starting shapes, not finished effects. Each is a system chain (Spawner -> Initialize -> Update -> Output, "Graph shapes
the VFX Graph samples use" above); read the real block `type` in `catalog` and copy a sample graph's shape.

| Effect | Spawn | Initialize and Update | Output | Source |
|---|---|---|---|---|
| Impact sparks | `VFXSpawnerBurst` `Single`, `Count` 30-60, fed by an `OnImpact` event with a `position` and `direction` payload | `capacity` 512; position from source; velocity `Random` in a cone around the source `direction`, speed 4-10; lifetime `Random` 0.3-0.8; HDR orange colour (intensity 4); Update: gravity, linear drag 0.5, a plane collision or collide with depth buffer (needs URP Depth Texture) | quad, `Orient` along velocity, size over life to 0, `blendMode` `Additive`, sort off | `vu-auth` Recipes |
| Ambient dust or embers | `VFXSpawnerConstantRate`, `Rate` exposed as `SpawnRate` | position in a box around the camera area, slow random velocity, long lifetime; Update: low-intensity, low-frequency turbulence or a vector field force (Texture3D) | small additive quads, alpha over life fading in and out; World space | `vu-auth` Recipes |
| Smoke column | constant rate | small circle position, upward velocity, lifetime 3-6; Update: turbulence, linear drag, size over life growing | Lit quad or Shader Graph output with a flipbook, alpha blend, sort on (alpha needs it), soft particles if depth is available; watch overdraw | `vu-auth` Recipes |
| Mesh dissolve | driven by an exposed `Progress` float | Point Cache or mesh sampling in Initialize; set alive false where `position.y > Progress` | pair with a Shader Graph dissolve on the mesh material using the same `Progress` | `vu-auth` Recipes |
| Swarm toward targets | constant rate | exposed `GraphicsBuffer` of targets plus an exposed count; sample by `particleId % count`; conform to a sphere around the sample or set velocity toward it | any | `vu-auth` Recipes; Runtime API, GraphicsBuffer rules |

Standard attributes (`vu-auth` Attributes): `position`, `velocity`, `direction`; `color` (RGB) and `alpha`; `size` and
`scale` (final size is the product); `lifetime`, `age`, `alive`; `angle`, `angularVelocity`, `pivot`; `texIndex` (flipbook
frame); `particleId`, `seed`, `spawnIndex` (stable per-particle values for random and buffer indexing); `targetPosition`,
`mass`, `oldPosition`. Velocity integrates into position in Update unless the context turns that off. A custom attribute
costs memory only when some block reads or writes it.

### Techniques that survived a real project

Adapted from `vfa-rec` (a tested 4M-particle dust field, touch ripples, ember restyle and skinned-body particles). They
use Custom HLSL blocks: one attribute function per `.hlsl` file, no apostrophe anywhere in the file, comments included,
a distinct helper name per file (Pitfalls above). Link every Custom HLSL input explicitly, and read `describe` after
`build` to see what each input is fed by.

| Technique | How | Source section in `vfa-rec` |
|---|---|---|
| Per-particle randomness in a script-added block | `seed` and `particleId` are not stored there (the GPU compile fails with `invalid subscript`). Hash the stored lifetime: `uint n = asuint(attributes.lifetime) ^ salt;` then a PCG step per draw (`n = n * 747796405u + 2891336453u; uint w = ((n >> ((n >> 28u) + 4u)) ^ n) * 277803737u; return ((w >> 22u) ^ w) / 4294967295.0;`). Needs lifetime `Random` with `A` different from `B`; a different salt per block gives independent streams. The same hash gives the same numbers every frame, so a particle keeps its frequency, phase, target or offset without storing anything | Per-particle randomness |
| Start fully formed (no fade-in of the first particles) | Initialize sets `age = lifetime * rand * StartAged` with a `StartAged` float; the first 3 frames set `StartAged` 1 and `Rate` = Count / (3 x frame time), then `StartAged` 0 and `Rate` = Count / mean lifetime | Start fully formed |
| Individual drift | Turbulence is one shared field: neighbours move together and the cloud reads as one thing. For "every speck alone", give each particle a target velocity from two sines per axis (rates and phases from the hash) and ease toward it: `velocity += (target - velocity) * saturate(Drag * dt)` | Individual drift |
| Clumps with a dense core | `offset = randomDirection * Radius * r * r` (`r` a draw); squash the clump centre, never the offset (a squashed offset makes flat discs with a bright line through them) | Galaxy-like clumps |
| Filaments from motion, not placement | Two drifting 3D noise fields `A` and `B`; move each particle down the gradient of `A*A + B*B` and along `cross(gradA, gradB)` on the curve where both are 0. Write `position`, so velocity blocks stay on top. 13 noise reads per particle per frame | Emergent filaments |
| Ripples of light from touches | Code keeps the last N touches (8 worked) as parameters (position, time on one clock); per particle and wave: `since = Time - t0 - r / Speed`, once `since >= 0`, `glow += exp(-since / Fade) * exp(-r / Range)`, then `color = base * lerp(BaseLevel, 1, saturate(glow))` | Ripples of light from touches |
| Floor collision | The LAST Update block: within `Margin` above the floor push up softly; below it clamp `position.y` to the floor and reflect `velocity.y` times `Bounce` | Floor collision |
| Twinkle | `alpha = 1 - Amount + Amount * pow(0.5 + 0.5 * sin(age * hz * 2pi + phase), Sharpness)` (Sharpness 1 breathes, 6 flashes); writing `alpha` from Update needs it stored: a `SetAttribute` on `alpha` in Initialize first | Per-particle twinkle |
| Several skinned bodies in one effect | The built-in skinned sampling takes one renderer per graph. Copy chosen vertices to a float RenderTexture (row = body, texel = point, `w` = form level) with a compute shader and pass it as a `Texture2D` parameter; read it in Custom HLSL with `VFXSampler2D` and `.t.Load(int3(k, m, 0))` | Skinned points baked to a texture |
| Restyle without touching behaviour | Change the output texture, the `Orient` mode (a setting), the stretch and the colour gradient only; first check the scene for per-instance property overrides, which hide the new graph default | Restyle a graph |
| Fly in and land on the skin | Store `targetPosition`, start outward along a hashed direction, keep turbulence and add a homing block after it: `k = pow(saturate(age / lifetime), Power); position = lerp(position, targetPosition, k); velocity *= 1 - k`. A purely kinematic path reads as dead | Inward homing |
| A shader and an effect on one procedural edge | The same noise function in the material HLSL and in the Custom HLSL, fed the same values and the same `Time.time` from code | Shader and VFX sharing one edge |
| Iterate the look live | One graph with every behaviour behind parameters (a master 0-1 mixed in, 0 = the original look), variants applied from a tuner component, a seekable clock. For us: `capture` at a fixed seed replaces judging in Play | Live look iteration |

### Runtime verification checklist

From `aki-rt` (VFX Runtime Verification); the unity-cli binary, instance and CI-host parts are not adopted, because
our driver is `vfxcli.py`.

- The rig is a scene `GameObject` with a `VisualEffect`. Bind the asset first (it loads the asset and calls
  `Reinit`); every other operation fails until an asset is bound.
- An exposed-value round trip (`SetFloat`, then `HasFloat` and `GetFloat`) is deterministic in edit mode. An object
  parameter (`SetTexture`, `SetMesh`) and any round trip survive only when the parameter is used in the graph (Pitfalls
  above: an unused one is stripped).
- `name` in `Set*` and `Get*` is the exposed name, never the type.
- `initialEventName` per instance overrides the asset default; `""` suppresses auto-play. Read it back to confirm.
- `aliveParticleCount` advances only while the effect simulates. Read a `0` as "not simulating", not "failed". A
  culled or unrendered effect barely simulates and never dispatches output events: frame it with a `Camera` and advance
  one `Simulate(0.05f, 1)` step per rendered frame, yielding a frame between steps. One call with many steps in edit
  mode spawns nothing. Output-event callbacks come from `outputEventReceived`; match `args.nameId` with
  `Shader.PropertyToID(eventName)`. The alive count is also a delayed readback (AUTHORING Pitfalls: "`aliveParticleCount`
  lags by up to 60 frames"): `capture` holds the effect still before it reads the count.

## Runtime API

How code drives a played effect (`UnityEngine.VFX`; binders and handlers in `UnityEngine.VFX.Utility`; runtime SDF in
`UnityEngine.VFX.SDF`). Adapted from vuthelong/unity-csharp-skills,
`plugins/rendering-vfx/skills/unity-vfx-graph/references/csharp-api.md` (commit `4beee0f`, MIT; `THIRD-PARTY.md`), named
`vu-api` in the Source lines below (`vu-skill` and the other tags are defined under "VFX Graph rules"), and from the `vu-skill` "Driving from C#" rules (same repo and commit,
`.../unity-vfx-graph/SKILL.md`). Our client entry is `VfxPlayer.Play` (by recipe `id`, returns a `VfxHandle`); this
section is for effect-specific components and tests (`ChainLightningBinder` is one, UnityVFX AUTHORING.md "Differences
from DESIGN.md", "Runtime and assemblies" item 7).

### Setters and ids

Each exposed type has a `Has*`, `Get*` and `Set*` triple taking `int nameID`, `string name` or `ExposedProperty`
(`vu-api` Property access).

| Blackboard type | Setter |
|---|---|
| bool; int; uint; float | `SetBool`; `SetInt`; `SetUInt`; `SetFloat` |
| Vector2, Vector3, Vector4 | `SetVector2`, `SetVector3`, `SetVector4` |
| Color | `SetVector4` (a `Color` converts implicitly) |
| Position, Direction, Vector (spaceable) | `SetVector3`; the space is set in the graph |
| Matrix4x4 | `SetMatrix4x4` |
| Transform | no single setter: `SetVector3` on `<name>_position`, `<name>_angles`, `<name>_scale` (what the Transform binder does) |
| Texture2D, Texture3D, Cubemap, Texture2DArray | `SetTexture` (a RenderTexture works at runtime) |
| Mesh; SkinnedMeshRenderer | `SetMesh`; `SetSkinnedMeshRenderer` |
| Gradient; AnimationCurve | `SetGradient`; `SetAnimationCurve` (copied to a GPU texture on set: never every frame) |
| GraphicsBuffer | `SetGraphicsBuffer` |

- Cache ids with `Shader.PropertyToID`, or serialize an `ExposedProperty` (hashes once, converts from `string`). The
  string overloads hash on every call.
- A setter on a missing or mistyped name does nothing and logs nothing. `Has*` is false for a wrong name or a wrong
  type. Check while integrating; list the real names with `VisualEffectAsset.GetExposedProperties` and `GetEvents`, or
  read them from `describe`/`inspect`.
- Other compound types (Sphere, AABox, Plane, sometimes Position and Direction) follow `<name>_<field>`: if
  `HasVector3("Name")` is false, try `HasVector3("Name_position")`.
- An override stays on the component until `ResetOverride(id)`. A pooled instance keeps it for the next play
  (AUTHORING Pitfalls, "Other observations": `VfxPlayer` pools instances).
- Source: `vu-api` Property access; `vu-skill` Driving from C#.

### Playback, time and pool return

| Member | Use |
|---|---|
| `Play()` / `Stop()` | Send `OnPlay` / `OnStop`. `Stop` halts spawning only: live particles finish their lifetime |
| `Reinit()` | Kill all particles, reset spawners and seed, re-send the initial event. Use it on a pooled instance |
| `initialEventName` | The event sent on enable and `Reinit`; empty makes the effect wait for an explicit event |
| `pause`, `playRate` | Freeze or scale one instance |
| `Simulate(stepDeltaTime, stepCount = 1)` | Advance by hand: prewarm, scrub |
| `resetSeedOnPlay`, `startSeed` | Deterministic replays (our capture uses a fixed `seed`) |
| `aliveParticleCount` | Delayed GPU particle-count readback. `vu-api` says "a few frames"; measured here up to 60 (AUTHORING Pitfalls): use for pooling or debug, never frame-exact logic |
| `HasAnySystemAwake()` | Whether any system is awake; combine with the delayed alive count and the effect's lifecycle before returning an instance to its pool |
| `culled`; `visualEffectAsset` | True when culled last frame; swapping the asset reallocates |

- Pool return: after the effect has started, call `Stop()` and allow its authored particle and child-system lifetimes
  to finish. Poll in Update or a coroutine until `!vfx.HasAnySystemAwake()` and `vfx.aliveParticleCount == 0`, then
  deactivate. An initial zero, a culled or non-simulating effect, or a delayed GPU readback is not proof of completion;
  counts from GPU-event systems are unreliable (see `capture.md` "Determinism and limits"). Keep the lifecycle
  duration as a guard and verify completion in PlayMode. Reuse: activate, `Reinit()`, set properties, `Play()`. Events
  sent while the component is disabled are lost.
- Source: adapted `vu-api` Playback and time; `vu-skill` Driving from C#, Performance. Completion API corrected
  against UnityCsReference `6000.6`, `Modules/VFX/Public/ScriptBindings/VisualEffect.bindings.cs`
  ([API declarations](https://github.com/Unity-Technologies/UnityCsReference/blob/6000.6/Modules/VFX/Public/ScriptBindings/VisualEffect.bindings.cs));
  API names verified, no Unity source text copied.

### Events and payloads

- Create the `VFXEventAttribute` once with `CreateVFXEventAttribute()` from the same `VisualEffect` that receives it
  (it is sized for that asset's attributes); `SendEvent(id, payload)` copies it, so reuse one instance.
- Built-in attribute names are lower camelCase: `position`, `velocity`, `color`, `alpha`, `size`, `scale`, `lifetime`,
  `targetPosition`, `direction`, `angle`, `texIndex`, `spawnCount`. `spawnCount` in the payload overrides the count of a
  `Single` burst that uses it.
- The payload arrives as source attributes on the Spawn -> Initialize link. Read it in Initialize with Get Attribute
  (Source) or Inherit Source; an attribute nothing reads is ignored.
- An event name no Event context listens for is a silent no-op; `GetEvents` lists the valid names.
- Source: `vu-api` Events and payloads; `vu-skill` Driving from C#.

### Output events

An Output Event context sends a named CPU event when its spawn flow fires. Subscribe in `OnEnable`, unsubscribe in
`OnDisable`:

```csharp
void OnEnable()  => _vfx.outputEventReceived += Handle;
void OnDisable() => _vfx.outputEventReceived -= Handle;
void Handle(VFXOutputEventArgs a)
{
    if (a.nameId != OnLandId) return;                       // OnLandId = Shader.PropertyToID("OnLand")
    Vector3 p = a.eventAttribute.GetVector3(Shader.PropertyToID("position"));
}
```

`UnityEngine.VFX.Utility` ships ready handlers (play audio, pooled prefab spawn, rigidbody force, Cinemachine impulse,
Unity Event). Output events break instancing batching for that asset. Source: `vu-api` Output events.

### Binder base

A binder writes one exposed property each frame, also in edit mode. Add a *VFX Property Binder* component next to the
`VisualEffect` and list binders in it. Built-in binders cover Transform, Position, Previous Position, Rigidbody
Velocity, Light, Plane and collider shapes, Raycast, Terrain, Hierarchy to Attribute Map, Multiple Position (to a
`GraphicsBuffer`), Audio Spectrum, UI and Input (legacy Input Manager only; with the Input System package drive values
from your own script). A custom binder derives from `VFXBinderBase`:

```csharp
[VFXBinder("Gameplay/Health")]
public sealed class HealthBinder : VFXBinderBase
{
    [VFXPropertyBinding("System.Single")] public ExposedProperty HealthProperty = "Health";
    public Health Target;
    public override bool IsValid(VisualEffect c) => Target != null && c.HasFloat(HealthProperty);
    public override void UpdateBinding(VisualEffect c) => c.SetFloat(HealthProperty, Target.Normalized);
}
```

Each binder is one C# call per frame. For hundreds of instances, write the properties from one manager and only when a
value changes. Source: `vu-api` Property binders.

### GraphicsBuffer rules

Pass structured data (targets, bone positions, flow-field samples) to the graph:

- Mark the struct `[VFXType(VFXTypeAttribute.Usage.GraphicsBuffer)]` and recompile; then the *Sample Graphics Buffer*
  operator offers the type. Stride is a multiple of 4 and matches the struct layout: use `float` and `Vector*` fields,
  not `bool`.
- Create with `new GraphicsBuffer(GraphicsBuffer.Target.Structured, maxCount, Marshal.SizeOf<T>())` and bind with
  `SetGraphicsBuffer(id, buffer)`.
- The graph cannot read the element count: pass it as a separate exposed `int` and clamp the index (`particleId %
  count`). Upload with `SetData(array, 0, 0, count)`.
- Never resize a bound buffer: allocate for the maximum, or release, recreate and rebind.
- Release in `OnDisable` or `OnDestroy`; a leaked buffer shows in the Memory Profiler and as a warning on domain reload.
- Source: `vu-api` GraphicsBuffer data.

### Other runtime pieces

- **Runtime SDF baking** (`MeshToSDFBaker`: `new MeshToSDFBaker(size, center, maxResolution, mesh)`, `BakeSDF()`,
  `SdfTexture`, `Dispose()`): GPU work proportional to resolution cubed (bake once or rarely; 64 is a good default, 128
  costs 8 times the memory). Pair the SDF with a Transform property that describes its box. Source: `vu-api` Runtime SDF
  baking; `vu-auth` Signed Distance Fields.
- **Custom spawner callbacks**: derive from `VFXSpawnerCallbacks` (a ScriptableObject), override `OnPlay`, `OnUpdate`,
  `OnStop`, and write `state.spawnCount` and `state.vfxEventAttribute`; runs on the CPU per instance per frame. Source:
  `vu-api` Custom spawner callbacks.
- **Audit what code can drive** without opening the graph: `AssetDatabase.FindAssets("t:VisualEffectAsset")`, then
  `GetExposedProperties` and `GetEvents` on each asset. Our `describe` lists the exposed parameters. Source:
  `vu-api` Auditing assets; `vu-skill` Inspecting assets from code.
