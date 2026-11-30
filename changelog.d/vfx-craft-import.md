### Added

- **VFX craft import.** `skills/vfx-graph/references/recipe-format.md` gains the sections "VFX Graph rules" (rules,
  symptom-cause-fix table, performance, authoring recipes, techniques that survived a real project, runtime
  verification checklist) and "Runtime API" (setter types, pool return, output events, binder base, GraphicsBuffer
  rules), adapted from vuthelong/unity-csharp-skills, LucaBiada/vfxagent and akiojin/unity-cli. `skills/vfx/references/style-profile.md`
  gains "Style bible" (style pillars, palette traceability, value bands, brightness budget per importance tier, 60/30/10)
  from scenario-labs/skills, with matching notes in `templates/vfx/vfx-style.md`. `techniques.md` gains a layer table,
  timing rules and the authoring method (measure the gameplay camera first, at least three look, judge, fix rounds,
  divergent drafts, mobile gates) from andthattoo/unreal-vfx-skill and vuthelong. `critique.md` has three parts:
  numbers, fixed-time frames and honesty, with new rows. `templates/vfx/vfx-direction.md` asks for one stored reference
  frame per phase (anticipation, contact, spread, decay). `THIRD-PARTY.md` records every source with its commit, the
  SHA-256 of each adapted file, the plugin sections it went into and its MIT license text, including the upstream chain
  (patch-gg/pixelfx, a5c-ai/babysitter, AlexeyPerov/Unity-Open-MCP).

### Changed

- **vfx-style template.** `timing.dissipation.max` changes from 0.8 to 0.5: dissipation stays shorter than build-up.
  It also fills the optional profile fields of the capture v2 lint rows (`layer_count`, `value_structure`,
  `white_reserved`, `value_bands`, `brightness_area`, `perf_budgets`, `golden`) with unmeasured starting values.
- **critique.md.** The record section follows `rpg-factory.vfx-critique/1` and the Numbers rows name the vfx-lint
  rows that measure them (layer-count, value-structure, white-reserved, palette-values, brightness-area,
  budget-gpu-ms, budget-overdraw, tier-parity, golden-histogram).
- **vfx-production.md.** Names `critique.md` (it named the removed `vfxgraph-review.md`) and the new sections.
- **techniques.md.** No longer cites a machine-local pipeline state directory.
