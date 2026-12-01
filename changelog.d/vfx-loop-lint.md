### Added

- **VFX loop timing.** The `vfx-style` profile has an optional `timing.loop` (onset, period and fade-out seconds bands and a
  fade-out to build-up ratio), the `vfx-spec` an optional `loop` object (fade-in, period, fade-out, steady brightness), and
  the lint a row `timing-loop` that grades a looping recipe (phases `onset`, `sustain`, `fade-out`) on its loop.
- **VFX ramp order.** A palette element has an optional `ramp_order` (`over-life` or `luminance`), and a `vfx-asset` texture
  an optional `use` and `gradient` (`element`, `ramp_order`); `vfx-asset-textures` FAILs a luminance texture without a
  gradient or with one that does not match the element's ramp order.
- **VFX reference approval.** `approval.py approve-record --reference` writes the `vfx-reference-approval` record of an
  approved reference board (the approver principal is checked like `--artifact`), and the human gate
  `vfx-reference-approval` is registered; `vfx_plan` look-target reaches DONE with that record.

### Changed

- **VFX timing.** `timing-ratios` no longer grades loop recipes, and `vfx-spec-style` grades loop specs on their loop
  object instead of the one-shot share bands.
- **VFX critique.** `vfx-critique` requires `grader_model` and `independence`, as the plan check does; `vfx_plan` counts a
  reference with status `approved` only when its approval record exists.
- **Approval wording.** The architecture docs, registry rules, style-profile reference and design registry now state the owner
  rule: after the owner's explicit yes the run lead runs `approve-record` and makes the SSH-signed commit with the owner's key;
  no agent approves on its own, and approval records stay immutable.
