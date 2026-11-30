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
