# Texture source ladder

The one copy of the rule that decides which source makes a VFX texture. The data is
`scripts/vfx/data/texture-sources.json` (schema `rpg-factory.vfx-texture-sources/1`): the kind list, the class of each
kind and its default generator or purpose. Read the kinds from that file; this page does not repeat the list.
`vfx_plan.py` resolves every spec row through the table and the `vfx-asset-textures` check enforces it. Simple textures
are made by algorithm, organic art by ComfyUI; the table decides, not the session. All textures are luminance; colour
comes from the profile ramp.

## The four classes

| Class | Kinds (see the table) | Allowed sources | Gen-run |
|---|---|---|---|
| data | noise, mask, erosion, ramp, height, normal, distortion, flow, sixway, crack | procedural | FAIL |
| shape | glow, mote, soft-disc, ring, streak, spark, slash-arc, glint, trail-band, lumpy-burst, dissolve-sheet | procedural, then gen-run | needs a reason |
| organic | flame, smoke-puff, painted-shape, debris, fire-flipbook, smoke-flipbook | gen-run, procedural | allowed |
| albedo | albedo-variation | gen-run | required (purpose `vfx-albedo-variation`, staged edit, colour only) |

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

## How a spec row declares it

The spec body table "Textures to make" has the columns `Texture id | Kind | Source | Generator | Reason`:

- `Kind`: a kind of the table. `Source`: `procedural` or `gen-run`.
- `Generator`: a texspec path built with `python Tools~/texgen/texgen.py build <spec>` in UnityVFX,
  `editor-procedural:<kind>`, or an asset-gen purpose (`vfx-sprite`, `vfx-flipbook`, `vfx-trail`,
  `vfx-albedo-variation`) for a gen-run.
- `Reason`: required for a shape gen-run (the rule above), empty otherwise.

The `vfx-asset` `textures[]` entry carries `kind` and, for a shape gen-run, `reason`. A procedural entry carries its
generator and provenance: `texgen` with a version, or `editor-procedural:<kind>`. Other generator strings are FAIL.
`vfx-noise-tileable` is retired: noise is a data kind, made by texgen.

## Known generators and rebuild

| Generator | Provenance writes | Rebuild |
|---|---|---|
| texgen | `Tools~/texgen/texgen.py` (or `texgen`) with a version, and a `texspec` path | re-runs `texgen.py build <texspec> --out <out>`, compares SHA-256 |
| editor-procedural | `editor-procedural:<kind>`, the kind must be in the table | no rebuild (Editor bake; the SHA-256 is the evidence) |

Rebuild is opt-in: `RPG_FACTORY_VFX_REBUILD=1` makes the check re-run texgen from the texspec named in the provenance and
compare SHA-256; a mismatch is FAIL. `RPG_FACTORY_TEXGEN` overrides the path of `texgen.py`. The table's `rebuild`
object holds the exact command.

## Worked examples (pilot specs, read only)

| Texture | Kind | Source today | Note |
|---|---|---|---|
| heal mote | mote | procedural (texgen glow) | the approved gen-run is replaced |
| sword spark, sword hit-flash, heal pool, sword ribbon streak, fireball trail | spark, glint, soft-disc, trail-band, streak | procedural after small texgen-v2 extensions | the approved gen-runs keep `reason: owner-approved before the ladder (2026-12-01)` |
| fireball head, fireball flash | flame, painted-shape | gen-run (organic; no reason needed) | genuinely organic |
| fireball flipbook | fire-flipbook | gen-run next to the heat-sheet draft | the critic picks |
| fireball six-way | sixway | `editor-procedural:sixway` | not texgen |
| heal RingBand and Column masks | mask | texspec built by texgen-v2 | not AI |
