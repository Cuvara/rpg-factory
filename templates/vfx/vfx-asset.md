---json
{
  "id": "VFX-asset-001",
  "kind": "vfx-asset",
  "domain": "vfx",
  "schema_version": 2,
  "status": "draft",
  "source_uri": "TBD",
  "license": "TBD",
  "provenance": "authored",
  "delivery": {
    "repo": "client",
    "path": "Assets/VFX/TBD.prefab"
  },
  "authors": [
    {
      "kind": "agent",
      "id": "author"
    }
  ],
  "sources": [],
  "spec": {
    "engine": "Unity",
    "asset_path": "Assets/VFX/TBD.prefab",
    "hash": "0000000000000000000000000000000000000000",
    "stats": {
      "default": {
        "particles": 0,
        "overdraw": 0,
        "draw_calls": 0,
        "ms": 0
      }
    },
    "checks": [],
    "capture": {
      "stats_hash": "0000000000000000000000000000000000000000000000000000000000000000",
      "seed": 0,
      "alive_peak": 0,
      "contact_sheet_hash": "0000000000000000000000000000000000000000000000000000000000000000"
    },
    "textures": [
      {
        "gen_run_id": "AGEN-TBD",
        "output_hash": "0000000000000000000000000000000000000000000000000000000000000000",
        "transform": "luminance_to_alpha",
        "game_texture_hash": "0000000000000000000000000000000000000000000000000000000000000000"
      }
    ]
  },
  "source_rev": "TBD"
}
---

## Style and lint evidence

TBD: add `spec.style` and `spec.lint` after the capture exists. Run `scripts/vfx/vfx_style.py lint` against the
approved vfx-style profile with the recipe, inspect result and `--stats`, then record
`spec.style` = `{"profile_id": "<vfx-style id>", "blob_revision": "<40-hex git blob id of the profile>"}` and
`spec.lint` = `{"state": "PASS|WARN|FAIL", "report_hash": "<SHA-256 of the lint result JSON>"}`. The template leaves
both out on purpose: a placeholder blob revision is a FAIL of `vfx-asset-style-lint`, an absent record is a WARN while
the asset is a draft.

## Independent critique

TBD: add `spec.critique` after the capture exists. A session other than the builder grades the capture against its
references and writes an `rpg-factory.vfx-critique/1` record (`docs/schemas/vfx-critique.schema.json`) next to the
capture's `stats.json`: `grader_session`, `builder_session`, `references` and one row per critique item
(`id`, `tier` A|B|C|D, `grade` PASS|WARN|FAIL|N/A|NOT_RUN, `evidence` `{"frame": "<capture frame file>"}` or
`{"number": <value>, "unit": "<unit>"}`, `note`). Then record
`spec.critique` = `{"path": "<critique JSON path>", "sha256": "<SHA-256 of the critique JSON>"}`. Check `vfx-critique`
FAILs when the grader is the builder, an A or B row is ungraded (NOT_RUN, or N/A without a note) or has no evidence,
or any row is FAIL. The template leaves it out on purpose: an absent critique is a WARN while the asset is a draft and
a FAIL past draft.

## Procedural textures

A texture made by a generator instead of an asset-gen run replaces its `spec.textures` entry with
`{"source": "procedural", "id": "<texture id>", "path": "<texture file>", "sha256": "<SHA-256 of the file>",
"provenance": "<provenance JSON path>"}`. The provenance JSON holds `generator`, `version`, `params` (object) and the
`sha256` of the texture file; `vfx-asset-textures` FAILs when the file's SHA-256 differs from either hash or the
provenance or one of its fields is missing.
