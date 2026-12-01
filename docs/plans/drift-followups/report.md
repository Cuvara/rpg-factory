# Run report: drift-followups

Tier M plan, three tasks in one wave, on branch `drift-followups` (base `main` `6d0bc76`, the merge of plan
release-notes-limit, PR #167). Owner request (2026-12-01): clear what plan release-notes-limit left open: the
workspace drift behind its five FAIL_AT_BASE checks and backlog topic `release-notes-limit-followups`.

## Summary

- Run lead, outside the plugin: the main checkout fast-forwarded to `6d0bc76`, and the missing UnityVFX checkout was
  cloned again from `Cuvara/UnityVFX` into the workspace (its path in the plan vfx-showcase-effects).
- `registry-facts`: eight client facts refreshed to what their probes print against the client's `develop`
  (`dd49c75`, Unity 6000.6.7f1): Entities, Collections, Physics and Performance Testing 6.6.0, Burst 2.0.0,
  VContainer 1.18.0, UniTask 2.5.11; the Entities and Collections notes no longer name the old version lines.
- `skill-drift`: the unity-dots passage on managed state now describes the unmanaged `EntityViewRegistryReference`
  holder that replaced managed singleton components (UnityDots `762fd74`, Entities 6.6 deprecates class
  `IComponentData`); three moved citations rewritten; `packages.md` Deps rows match each package.json.
- `notes-followups`: the short release body's pointer line is true between the budget and GitHub's limit, the
  summary-cut branch is tested, and `scripts/README.md` names `--notes-file`.

Mode: implement. Codex was down (owner): Claude Sonnet 5.5 implemented, Claude Opus 5.5 led and verified, so every
review is SAME_MODEL (fallback: codex unavailable), owner-approved.

## Sessions and verdicts

| Task | Implementer | Verify (review + QA) | Candidate | Tier run |
|---|---|---|---|---|
| registry-facts | claude-sonnet-5-5 medium | claude-opus-5-5 high: PASS | a259e56 | facts, check-registry, registry-fragments: 638 passed, 0 failed, 84 skipped |
| skill-drift | claude-sonnet-5-5 medium (2 subtasks) | claude-opus-5-5 high: PASS | b0412d4 | skills-lint: 476 passed, 0 failed, 246 skipped; skill-citations.py (also `--strict`): 467 citations, 0 problems, 0 moved |
| notes-followups | claude-sonnet-5-5 medium (2 subtasks) | claude-opus-5-5 high: PASS | 8ae20e2 | release-check: 477 passed, 0 failed, 245 skipped |
| integration | - | run lead | fc84792 | `--workspace-only --base main`: 24 checks, 23 passed, 1 failed (FAIL_AT_BASE) |

Task leads: Orca Runs `run_3e02c5620d0a`, `run_f5a40df6960d`, `run_75d51ea062e5` (all workers released); run lead
Run `run_7f34229d007f`. Test runs were serialized machine-wide (`RPG_FACTORY_TEST_SLOTS=1`, low memory).

## Limitations

- Integration QA: `registry paths exist in workspace` still fails, as at the base, on six game-authoring paths that
  exist on its `main` but not on the checked-out user branch `feat/design/economy` (user state, plan
  `known_failing`). The other four checks that failed in plan release-notes-limit now pass.
- Open follow-ups (review nits): `docs/plans/backlog.md` "drift-followups-nits".

## Cost

| Session | Model | Weighted tokens |
|---|---|---|
| run lead | claude-opus-5-5 | 761986 |
| task leads and their sessions | - | NOT_AVAILABLE (`cost` attributed no usage to them after their worktrees were removed) |
