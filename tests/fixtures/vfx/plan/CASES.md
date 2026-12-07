# VFX plan fixtures

These fixtures are synthetic planner evidence. They do not claim a Unity build, measured performance, artistic
quality, a real owner's approval, or a real signed commit. The one-pixel reference PNGs exercise stored-frame
hash binding only. The composition describes the source-file shape; this suite does not run the module composer.

| Fixture | Expected plan |
|---|---|
| `done` | All eight steps DONE, with four approved phase refs (each with an `approvals/<ref id>/vfx-reference-approval-<rev>.json` record by a person for its current ref.json bytes), a gen-run approval, composition source, capture, independent critique, lint and current-revision owner review |
| `style-only` | Style DONE, look-target TODO; owner review needs approval |
| `empty` | Style TODO; owner review needs approval |
| `not-vfx` | NOT_VFX without an effect or production steps |

`done/project/Captures/FireBolt/seed-1234-gameplay-dusk/vfx-lint.json` is canned `rpg-factory.vfx-lint/1` input
for planner state tests. Its perf and golden rows are explicitly synthetic. It is not the expected output of
`vfx_style.py lint` on this simplified profile. The suite also runs the real lint writer against a temporary copy
and checks that missing performance and golden evidence keeps the lint step IN_PROGRESS.

The engine's `Schemas~/vfx-capture.schema.json` currently declares `cuvara.vfx-capture/1`. The fixture retains
that identity and carries the newer `quality_tiers` measurements used by the lint. A distinct `/2` identity is
not accepted until the engine schema defines it.

`tests/vfx-plan.test.sh` mutates temporary copies to cover self-grading, stale critique and lint, FAIL rows,
optional critic model metadata, draft or incomplete boards, raw recipes without composition, missing perf/golden
rows, wrong or stale human approvals, explicit reference selection, and procedural provenance. It snapshots the
source fixtures, planner directory and state directory to enforce read-only operation.

The texture source ladder cases (`Textures to make` table with a Kind column, resolved through
`scripts/vfx/data/texture-sources.json`) write the table into the body of a temporary copy of the `done` spec: no
fixture file carries such a table, so every other case keeps its table-free spec.
