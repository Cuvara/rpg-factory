---json
{
  "id": "VFX-direction-001",
  "kind": "vfx-direction",
  "domain": "vfx",
  "schema_version": 2,
  "status": "draft",
  "title": "Effect title",
  "upstream": [],
  "sources": [],
  "authors": [
    {
      "kind": "agent",
      "id": "author"
    }
  ],
  "acceptance": [
    {
      "id": "AC-1",
      "text": "Effect matches approved intent",
      "verify": "review"
    }
  ],
  "trace": [],
  "spec": {
    "purpose": "TBD: effect purpose",
    "visual_language": "TBD: describe visual treatment",
    "palette": [
      "TBD: element colours of the vfx-style profile"
    ],
    "reference_ids": [
      "VFX-style-001",
      "TBD: ref-id of the anticipation frame (folder vfx/references/<ref-id>/)",
      "TBD: ref-id of the contact frame",
      "TBD: ref-id of the spread frame",
      "TBD: ref-id of the decay frame"
    ],
    "constraints": [
      "TBD: anticipation frame <ref-id>/<file>: what the capture must match",
      "TBD: contact frame <ref-id>/<file>: what the capture must match",
      "TBD: spread frame <ref-id>/<file>: what the capture must match",
      "TBD: decay frame <ref-id>/<file>: what the capture must match"
    ]
  }
}
---

## Reference frames

One stored frame per phase, each a file under `vfx/references/<ref-id>/` with its `ref.json` (the folder is the
reference's identity; its `<ref-id>` is the entry in `reference_ids` above). The engine leg compares its captures with
these frames and grades itself with `critique.md` before the owner review; a phase with no stored frame is
NEEDS_CONTEXT. The `spec` keys stay `purpose`, `visual_language`, `palette`, `reference_ids` and `constraints`: the
schema allows no others, so the per-phase match goes in the matching `constraints` line and in this table.

| Phase | Reference frame (`vfx/references/<ref-id>/<file>`) | What the capture must match |
|---|---|---|
| anticipation | TBD | TBD: charge glow, inward motion, no flash yet |
| contact | TBD | TBD: flash, shockwave start, densest burst on the contact frame |
| spread | TBD | TBD: size, shape, colour at the widest point |
| decay | TBD | TBD: what lingers and how it leaves |

TBD: replace each row before the direction is proposed. Source and licence of each frame are in its `ref.json`
(internal moodboard frames are never shipped).

## Texture decisions

One row per texture the effect needs, decided here and made in the spec's "Textures to make" table. The `Kind` is a
kind of `scripts/vfx/data/texture-sources.json`; its class decides the `Source` (data kinds are procedural only, shape
kinds are procedural first, organic kinds take a gen-run through `rpg-factory:asset-gen`, `albedo-variation` is a
gen-run). `Generator` is a texspec path built with `python Tools~/texgen/texgen.py build <spec>` in UnityVFX,
`editor-procedural:<kind>`, or an asset-gen purpose. `Reason` is required for a shape kind made by a gen-run: name the
procedural candidate and the critic or side-by-side row it failed. The rule: `skills/vfx/references/production-loop.md`
section "Texture sources". These columns live in this body table only: the `spec` keys stay as above.

| Texture | Kind | Source | Generator | Reason | Used by layer |
|---|---|---|---|---|---|
| TBD: texture id | TBD: kind from texture-sources.json | procedural or gen-run | TBD: texspec path, editor-procedural:<kind> or purpose | - | TBD |
