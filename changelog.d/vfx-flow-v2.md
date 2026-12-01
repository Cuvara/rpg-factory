### Added

- Register the six wire.proto GameEventType names (GAME_EVENT_TYPE_ABILITY_CAST, PROJECTILE_HIT, DAMAGE, HEAL, STATUS_APPLIED, STATUS_REMOVED) as VFX spec trigger ids (registry domains.vfx.engineering_event_ids), next to the two showcase ids.
- `rpg-factory.vfx-critique/1` records optional `grader_model` and `independence` (CROSS_MODEL, SAME_MODEL) and tier E for budget rows (D stays valid); the vfx-style schema gets optional structured fields for saturation order, the 60/30/10 colour budget, HDR band order and the dissipation-to-build-up ratio (templates/vfx/vfx-style.md points at them).

### Changed

- The core vfx asset-gen purposes default to the new grouped `staged-vfx` template (the legacy `image-generate` graph did not pass graph-lint); render-golden requires every core purpose default to pass graph-lint with 0 WARN and 0 FAIL. New purpose `vfx-albedo-variation`; `vfx-noise-tileable` is legacy (data maps come from the UnityVFX procedural generators).
- Approval wording: after the person's explicit yes in chat the run lead runs `approve-record` and the SSH-signed commit with the owner's key; no agent approves on its own (asset-gen, asset-style, engine and check messages, registry). docs/architecture/domains/assetgen.md names the registered approver; asset-gen states that VFX purposes are art only.
- `scripts/vfx/vfx_plan.py` runs eight steps: style, look-target (reference board and textures in one owner approval), compose (module library), capture, critic (an independent critique; never DONE when grader_session equals builder_session), lint (incl. perf and golden rows), review (the owner Play-mode review with the review kit), record. Plan cases move to the new suite `tests/vfx-plan.test.sh`.
- The vfx and vfx-graph skills and production-loop.md describe the eight-step loop: two owner touchpoints, the independent critic (grader_model, independence), compose before raw ops, every lint row incl. the nine v2 rows, the three critique parts, factory-core first; capture.md records capture v2 status.
- New suite `tests/vfx-plan.test.sh` is registered in run-all and affected.py; the `/rpg-factory:vfx-plan` help names the eight steps.

### Fixed

- `/rpg-factory:vfx-lint` (factory-cmd.py, commands/vfx-lint.md) passes `--golden` to vfx_style.py lint, so the golden-histogram row can be graded.
- The owner's Play-mode review of a vfx-asset can be recorded: `scripts/assetgen/approval.py approve-record --artifact <vfx-asset> --by <principal>` sets the asset to approved and writes `approvals/<id>/vfx-visual-review-<rev>.json`, the record artifact-trace verifies and vfx_plan.py step 7 reads. It refuses another kind, an agent name and a principal that is not a registered approver of domain vfx. production-loop.md and plan.json give the exact procedure (record, then one SSH-signed commit without an agent co-author trailer); production-loop.md records new budget rows with critique tier E (D is legacy) and lists `vfx-noise-tileable` as legacy only.
- `rpg-factory.vfx-critique/1` requires the rows A7 (read order), A8 (tier parity), B15 (smoke and dust value) and B16 (quad fill) that skills/vfx-graph/references/critique.md already documented; a critique without them fails the vfx-critique check. tests/vfx-workflow.test.sh restores the registered trigger ids from a copy (it restored the mutated list) and its critique fixtures match the current capture.
