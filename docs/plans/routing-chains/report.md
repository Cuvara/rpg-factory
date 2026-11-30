# Run report: routing-chains

Plan `routing-chains` ran four tasks in four waves on branch `routing-chains` (plan commit `edc8cf5`, on top of
small-lows, which merged as PR 162). It was the owner's request of 2026-11-30: adopt the step-chain model routing
of their dev-flow `routing.json` (sample `docs/plans/routing-chains/routing-sample.json`). That means:

- each step has an ordered chain of agent, model and effort, where the first entry is the default and the rest are
  fallbacks;
- bounded fix rounds;
- a lead context handoff threshold;
- prices and cost accounting.

## Summary

- **Task `routes-core`** changed the registry data and `scripts/lib/model_policy.py`.
  - **Registry.** `pipeline.models` in the registry and `skills/delivery/pipeline-defaults.json` now has:
    - `routes`, one chain per step for `lead`, `planner`, `explore`, `mechanical`, `impl`, `impl-risk`,
      `ui-draft`, `qa`, `qa-risk`, `fix-1`, `fix-1-risk`, `fix-2`, `fix-2-risk`, `review` and `ui-review`;
    - `lead.handoff_at` (200000);
    - `prices` (empty in the registry: point-in-time values for the owner's personal file);
    - `token_weights`.

    `profiles` are gone, and the scope is widened to every model and effort the routes use.
  - **Resolution.** `model_policy.py` maps each role to a step and adds `resolve_step(policy, step, available,
    avoid, prefer)`:
    - it takes the first entry that is available and in scope;
    - for review and QA, `avoid` skips the implementer's family, and SAME_MODEL is reported as before;
    - `prefer` follows `agent_routing` or an explicit implementer.
  - **Checks.** `check()` covers routes, lead, prices, token weights and the runner; the registry schema and
    `check-registry` follow.
  - **Overrides.** A personal override may replace routes, lead and prices. A dev-flow routing file is read from
    `$RPG_FACTORY_ROUTING` or `<state>/routing.json` and translated: `steps`, `efforts` (which only narrow),
    `lead.handoffAt`, `prices`, and `backend` mapped to a runner.
  - **Tests and changelog.** New suite `tests/model-policy.test.py` (225 cases); changelog fragment
    `changelog.d/routing-chains-core.md`.
- **Task `routes-dispatch`** wired the routes into `scripts/factory-pipeline.py`.
  - **Dispatch.** Every dispatched session resolves through `resolve_step`: lead, planner, implement,
    review/verify, task QA and integration QA. Each one prints `model: <task> <role> -> <agent> <model> <effort>
    (step <step>: <why>)`.
  - **Options.** `--step` and a task `step` field select `ui-draft` and `ui-review`. `--agent`, `--model` and
    `--effort` stay overrides inside scope; an unavailable `--agent` warns.
  - **Fix rounds.** `fix-1`, then `fix-2` (the `-risk` steps for a heavy task); `--fix-round` overrides the round.
    After a third FAIL with no later PASS the task is BLOCKED, and dispatch and status agree on it.
  - **Routing verb.** `routing check [--file F]` validates the policy or a dev-flow file; `routing show [--plan P]`
    prints each step's resolved entry and the entries it skipped.
  - **Docs and changelog.** `docs/pipeline-cli.md`; changelog fragment `changelog.d/routing-chains-dispatch.md`.
- **Task `handoff-cost`** added transcript reading and two verbs.
  - **Transcripts.** `scripts/lib/context_usage.py` reads Claude Code and Codex transcripts read-only and never
    prints message text. In a shared worktree it prefers the calling session's own id.
  - **`context`.** Prints `context: N tokens / handoff_at M`, plus HANDOFF at or over the threshold and UNKNOWN
    without a transcript. `status` (text form) and `factory-pipeline.py orca-wait` print the same line, and the lead
    prompt tells a task lead to hand off when it says HANDOFF.
  - **`cost <plan>`.** Shows usage per model and task over the plan's checkouts since the plan's first commit. It
    reports USD where a price exists, else weighted tokens.
  - Changelog fragment `changelog.d/routing-chains-handoff.md`.
- **Task `routes-policy`** updated the policy text.
  - **`delivery.md` section 10.** "Which model" is now a role -> step table. "Model choice" covers routes, the
    personal override and routing file, fix rounds, the context handoff and cost. The file is 32757 of its
    32768-byte cap; it was over the cap at base.
  - **Other docs.** `scripts/README.md` and `parallel-work.md` follow, and the parallel-policy which-model case was
    rewritten.
  - Changelog fragment `changelog.d/routing-chains-policy.md`.

Mode: implement. Codex was unavailable (`agents --down codex`, not logged in). By the owner's instruction, Claude
Sonnet 5.5 implemented, Claude Opus 5.5 led and reviewed (SAME_MODEL), and verify sessions ran QA.

## Sessions and verdicts

| Task | Verify | Candidate | QA run |
|---|---|---|---|
| routes-core | review PASS, QA PASS | 2c44654 | `--affected --base edc8cf5 --within model-policy,subagent-policy,skills-lint,check-registry -j 1`: 636 passed, 0 failed; the two Python suites via `--only-suites`: 460 passed, 0 failed |
| routes-dispatch | review FAIL (test spacing); review PASS, QA FAIL (1 refute matched the fix-2 prompt); review PASS, QA PASS | 9d32f18 | `--affected --base f5e95ae --within tests/pipeline.test.sh -j 1`: 479 passed, 0 failed |
| handoff-cost | review PASS, QA FAIL (70 cases: a stderr Context line broke `status --json` captures); review PASS, QA PASS | bf60b8d | `--affected --base 4b90f29 --within tests/pipeline.test.sh -j 1`: 516 passed, 0 failed (pipeline suite in full, 1672 cases) |
| routes-policy | review PASS, QA PASS | d064145 | `--affected --base 5208b2e --within parallel-policy,delivery-generic,skills-lint -j 1`: 487 passed, 0 failed |
| integration:plugin | QA by the run lead | final | `--workspace-only --base edc8cf5`: 19 passed, 5 failed; all five FAIL_AT_BASE (the same checks fail on `main` `48180cd`; plan `known_failing`); the only new sub-failures were 3 skill citations moved by today's server `develop`, fixed in the release PR |

## Release preparation

- **Citation drift.** Fourteen skill citations have drifted with the client's and server's `develop`. They are fixed
  in the release PR, right before the release gate (CLAUDE.md "Operating lessons"), not in this plan.
- **Release workspace.** The release gate runs in a temporary workspace of fresh clones at each repo's integration
  branch, by the owner's choice. The other four workspace failures come from the live workspace: UnityVFX is not
  cloned there, and client, server and game-authoring are on feature branches.

## Limitations

- Every review is SAME_MODEL (Claude implemented and reviewed).
- **QA selection.** A `--within` QA command dispatched for a task left the two Python suites to CI
  (`tests/model-policy.test.py`, `tests/subagent-policy.test.py`). The verify session ran them with
  `--only-suites`. This looks like a selection gap for `.py` suites.
- **`resolve_step` gaps.** It treats a bare string of available agents as a set of characters. With `avoid` set, a
  chain with no in-scope entry of the other family reports `SAME_MODEL (fallback: <x> unavailable)` even when that
  family is up; this is only reachable with a personal file.
- **Context line coverage.**
  - `scripts/orca-wait.sh` does not print the Context line.
  - `status --json` has no Context field.
- **Cost accuracy.**
  - `cost` also counts transcripts from other plans that ran in the same checkouts in that window.
  - Claude Code's hashed long project-directory names are not handled.
- **Leftover pairing text.** `review_pairing` is still read for unrouted fallbacks and named in the plan schemas.
  `docs/pipeline-cli.md` "validate" still says "against the Which model table".
- **CI bullet trimmed.** To fit the cap, the CI bullet in `delivery.md` dropped "one matrix job per suite" and
  `--no-claude`; `.claude/CLAUDE.md` still states both.
- **Test nits.** `tests/pipeline.test.sh` has a dead `^BLOCKED` alternative, and the "one warning" case does not
  count occurrences.
- Cost of this run: NOT_AVAILABLE (the `cost` verb landed in this plan).
