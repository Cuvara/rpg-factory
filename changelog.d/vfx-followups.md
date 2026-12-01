### Added

- **VFX artifact approval.** `approval.py approve-record --artifact` now also accepts a `vfx-style` profile, a
  `vfx-direction` or a `vfx-spec` (the kind is read from the document). After the owner's explicit yes the run lead runs it:
  it sets the document's status to approved (only the status value changes) and writes
  `approvals/<id>/vfx-artifact-approval-<rev>.json` with the same record shape and refusals as the other approvals (an agent
  name, a principal that is not a registered approver of domain `vfx`, an unregistered gate, a kind that is none of the four,
  a status whose lifecycle cannot reach approved, an approved document whose record names another revision). A `vfx-asset`
  keeps `vfx-visual-review`. The human gate `vfx-artifact-approval` is registered, `vfx-reference-approval` is now listed in
  the `vfx` domain gates, and the `vfx` artifact requirements name the gate of each kind (`approval_when_binding` lists), so
  `artifact-trace` still requires only one gate per artifact. `vfx_plan` step 1 reaches DONE for an approved binding profile
  with its record.
- **VFX approval tests.** `tests/vfx-production.test.sh` covers the new kinds (record, refusals, plan step 1 with and
  without the record, the signed commit through `artifact-trace`) and a `ref.json` whose status line is indented with
  4 spaces or a tab.

### Changed

- **Approval wording.** `skills/art-2d/SKILL.md` and `skills/ui-ux/SKILL.md` state the owner rule (after the owner's explicit
  yes the run lead runs `approve-record` and the SSH-signed commit) instead of "agents never create approval records";
  `skills/vfx/SKILL.md` and `skills/vfx/references/production-loop.md` name the `--artifact` form for a profile, direction and
  spec.
- **Command help.** `factory-cmd.py help` names `approve-record --reference` and the new `--artifact` kinds.
- **VFX critique reference.** `skills/vfx-graph/references/critique.md` lists the `timing-loop` lint row.
- **Windows CI suites.** `tests/ci-windows-suites.txt` records its decision on `tests/vfx-plan.test.sh`.
- **Checks runner.** `run-checks.py` reports a `--paths` call that mixes assetgen and vfx domain paths instead of exiting 2
  without a message.

### Fixed

- **Reference approval.** `approval.py approve-record --reference` no longer depends on the indentation of the `status`
  line of `ref.json`; it sets the top-level status whatever its indentation and still changes only that value.
