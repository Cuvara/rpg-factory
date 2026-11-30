# Run report: small-lows

Tier M plan with three tasks in two waves, on branch `small-lows` (base `main` `1ecb2e8`, plan commit `5cbf886`).
It covers the review nits of session-lows-followups, Codex hook trust detection (policy-followups-leftovers), a
tier XS task inside a multi-task plan (workflow-slim-followups) and the `git -C` drive spelling
(path-audit-followups). Wave 2: xs-in-plan waited for pipeline-trust, because both own
`scripts/factory-pipeline.py` and `tests/pipeline.test.sh`.

## Summary

- **Task `pipeline-trust`.** None of the four session-lows nits had been fixed before; all four are fixed here.
  - The `nudge` usage text now says `lastError` counts only for a worker with no dispatch_input effect.
  - The released-worker leg of `Slots: LEFT BY VERIFY` counts only verify workers. It matches by Orca task title,
    read from one read-only task list per Run; an unknown title gives no opinion.
  - The `tier_of` docstring names both callers that measure lines.
  - `snapshot_lines` passes `--end-of-options` before the base, and a failed merge-base is labelled
    `HEAD (merge-base <base> HEAD failed)`.
  - **Hook trust in `agents`.** `agents` prints `codex hooks: RECORDED|UNTRUSTED|UNKNOWN in <checkout>: <note>` for
    each plan checkout, read from the `[hooks.state.'<key>']` `trusted_hash` entries of the Codex config. It never
    writes Codex config, never computes or prints a hash, and never marks Codex down. UNTRUSTED names the one-time
    trust step.
  - The key form comes from the openai/codex source: `<plugin_id>:hooks/codex-hooks.json:<event>:<group>:<handler>`,
    plus per-checkout absolute-path keys. The exact plugin_id string is unconfirmed, so both `rpg-factory` and
    `rpg-factory@*` match.
  - Docs: `docs/codex.md` "Hooks trust prompt" and `docs/pipeline-cli.md`. Changelog fragment
    `changelog.d/small-lows-trust.md`.
- **Task `xs-in-plan`.** A multi-task plan now accepts a task with tier XS when four conditions hold:
  - its owned paths are prose;
  - it is within `pipeline.tiers.XS`;
  - it has no contract or generated paths;
  - its paths are disjoint from every other task in the same checkout.

  A non-prose or oversized XS task is still refused.
  - Its review diff and the gate's XS-above check are limited to its owned paths, measured from the repo base. A
    `git log --full-diff` check of its own commits catches files outside those paths.
  - In a multi-task plan its lead QA is the task QA, and integration QA still runs.
  - `start_base` now returns the repo base for every XS task. Before this, an XS task with deps never became a
    candidate.
  - Policy: `delivery.md` section 10 step 1 and the QA tiers XS row (32383 bytes, cap 32768), and
    `docs/pipeline-cli.md`. Changelog fragment `changelog.d/small-lows-xs.md`.
- **Task `gitc-drive`.**
  - **Cause.** Windows Python and sessions started from PowerShell or Orca do not understand the Git Bash drive
    spelling. With `RPG_FACTORY_WORKSPACE` in that form, `default_workspace()` returned a path that `git -C` could not
    use.
  - **Fix.** `default_workspace()` now passes the env value through `native_path`, with a `tests/portable-paths.test.sh`
    case.
  - **Lesson.** `parallel-work.md` now says to use the drive-letter spelling in commands.
  - Changelog fragment `changelog.d/small-lows-gitc.md`.

Mode: implement. Codex was unavailable (`agents --down codex`, not logged in). By the owner's instruction, Claude
Sonnet 5.5 implemented, Claude Opus 5.5 led and reviewed (SAME_MODEL), and verify sessions ran QA.

## Sessions and verdicts

| Task | Verify | Candidate | QA run |
|---|---|---|---|
| gitc-drive | review PASS, QA PASS (re-recorded after a plan text edit) | 1e627c9 | tier command: 567 passed, 1 failed (FAIL_AT_BASE: the plan's own objective named machine paths; fixed by plan-edit `32c150b`), 147 skipped |
| pipeline-trust | review PASS, QA FAIL (30 `pipeline.test.sh` cases: a second `plan_checkouts` shadowed the status one); review PASS, QA PASS | 0b09a0a | `--affected --base cdba856 --within tests/pipeline.test.sh -j 1`: 473 passed, 0 failed, 242 skipped |
| xs-in-plan | review PASS, QA FAIL twice (parallel-policy anchors broken by delivery.md wording); review PASS, QA PASS | f5c6d12 | `--affected --within pipeline,delivery-generic,parallel-policy -j 1`: 479 passed, 0 failed, 236 skipped |
| integration:plugin | QA by the run lead | final | `--workspace-only --base 5cbf886`: 14 passed, 5 failed, 5 not affected; all five FAIL_AT_BASE (same checks and sub-failures on `main` `48180cd` with `--workspace-only`; plan `known_failing`) |

## Limitations

- Every review is SAME_MODEL (Claude implemented and reviewed).
- Hook trust: RECORDED means "trust recorded", not "the hash still matches". Codex asks again after the plugin
  content changes.
- No test covers the task-worktree rows of the trust report.
- `agents` run from a task worktree resolves no checkout, because the plan names the plugin path relative to the
  plan file (`../..`), so it prints no trust row there.
- Hook trust: a released worker titled qa does not flag LEFT BY VERIFY through the worker leg. The verdict-record
  leg still covers qa verdicts.
- gitc-drive: `find_workspace()` still reads the raw env value, and the shell twin `rpgf_default_workspace` in
  `scripts/lib/workspace.sh` was not reviewed.
- Integration QA: five workspace checks fail on `main` `48180cd` the same way, because of workspace drift. They are
  recorded as plan `known_failing` (FAIL_AT_BASE):
  - registry paths: the `game-authoring` checkout is on `feat/design/economy`;
  - registry facts: Unity package versions and a migrator test count moved;
  - skill citations: the client's `develop` moved the cited symbols;
  - routing replay: UnityVFX scenarios;
  - factory-context branch per repo: the product repos are on feature branches.

  The release gate needs them fixed or refreshed first.
- Cost: NOT_AVAILABLE.
