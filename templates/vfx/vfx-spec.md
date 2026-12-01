---json
{
  "id": "VFX-spec-001",
  "kind": "vfx-spec",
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
    "style": "VFX-style-001",
    "purpose": "TBD: effect purpose",
    "triggers": [
      "TBD: event id"
    ],
    "duration_seconds": 1,
    "phases": [
      {
        "name": "active",
        "duration_seconds": 1
      }
    ],
    "curves": [
      {
        "property": "intensity",
        "keyframes": [
          {
            "time": 0,
            "value": 0
          },
          {
            "time": 1,
            "value": 1
          }
        ]
      }
    ],
    "particle_systems": [
      {
        "id": "main",
        "max_particles": 0,
        "lifetime_seconds": 1,
        "spawn_per_second": 0
      }
    ],
    "materials": [],
    "platforms": {
      "default": {
        "budget": {
          "max_particles": 0,
          "max_overdraw": 1,
          "max_draw_calls": 0,
          "max_ms": 1
        },
        "constraints": []
      }
    },
    "platform_constraints": [],
    "dependencies": []
  }
}
---

## Textures to make

Every texture of the effect is one row. The `Kind` names a kind of `scripts/vfx/data/texture-sources.json`; the kind's
class decides the `Source`: data kinds (noise, mask, erosion, ramp, height, normal, distortion, flow, sixway, crack)
are procedural only, shape kinds (glow, mote, soft-disc, ring, streak, spark, slash-arc, glint, trail-band,
lumpy-burst, dissolve-sheet) are procedural first and a `gen-run` needs a `Reason` that names the procedural candidate
and the critic or side-by-side row it failed, organic kinds (flame, smoke-puff, painted-shape, debris, fire-flipbook,
smoke-flipbook) take a `gen-run` through `rpg-factory:asset-gen`, and `albedo-variation` is a `gen-run`. An empty
`Source` or `Generator` takes the kind's default. `scripts/vfx/vfx_plan.py` resolves each row and prints the exact
command or purpose. The rule and its examples: `skills/vfx/references/production-loop.md` section "Texture sources".

`Generator` is one of: a texspec path built with `python Tools~/texgen/texgen.py build <spec>` in UnityVFX,
`editor-procedural:<kind>`, or (for a `gen-run`) an asset-gen purpose such as `vfx-sprite`.

| Texture id | Kind | Source | Generator | Reason | Engine file | Purpose in the effect | Size | Colour source |
|---|---|---|---|---|---|---|---|---|
| tex.TBD.erosion-noise | noise | procedural | `Textures/TBD_Noise.texspec.json` | - | TBD | TBD: erosion drive of the dissolve | 256 x 256 | luminance, colour from the profile ramp |
| tex.TBD.core-glow | glow | procedural | `Textures/TBD_Glow.texspec.json` | - | TBD | TBD: flash core | 128 x 128 | luminance, colour from the profile ramp |
| tex.TBD.flame-puff | flame | gen-run | vfx-sprite | - | TBD | TBD: painted flame body | 256 x 256 | luminance, colour from the profile ramp |

TBD: replace the example rows with this effect's textures before the spec is proposed.
