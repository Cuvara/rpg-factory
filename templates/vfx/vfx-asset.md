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
        "kind": "flame",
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

## Texture kind and source

Every `spec.textures` entry names `kind`, a key of `scripts/vfx/data/texture-sources.json`; the kind's class decides the
source (rule and examples: `skills/vfx/references/production-loop.md` section "Texture sources"). `vfx-asset-textures` FAILs a gen-run of a data kind, a
gen-run of a shape kind without a non-empty `reason` (WARN while the asset is a draft; the reason names the procedural
candidate and the critic or side-by-side row it failed), an unknown kind and a procedural texture of the albedo class.
An entry without `kind` is a legacy record: a WARN naming the ladder in every state. The `flame` example above is an
organic kind, whose gen-run needs no reason.

## Procedural textures

A texture made by a generator instead of an asset-gen run replaces its `spec.textures` entry with
`{"kind": "<kind>", "source": "procedural", "id": "<texture id>", "path": "<texture file>", "sha256": "<SHA-256 of the file>",
"provenance": "<provenance JSON path>"}`. The provenance JSON holds `generator`, `version`, `params` (object), the
`sha256` of the texture file and, for a texgen texture, the optional `texspec` it was built from. `generator` is `texgen`
(with a non-empty `version`) or `editor-procedural:<kind>` with a kind of the table; any other generator FAILs.
`vfx-asset-textures` FAILs when the file's SHA-256 differs from either hash or the provenance or one of its fields is
missing. With `RPG_FACTORY_VFX_REBUILD=1` the check rebuilds the texture from the provenance `texspec` with texgen (path in
`RPG_FACTORY_TEXGEN`, else `Tools~/texgen/texgen.py` under a registered repo root) into a temp dir and FAILs when its
SHA-256 differs from the entry's (drift).
