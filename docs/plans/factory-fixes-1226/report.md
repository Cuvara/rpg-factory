PASS: https://github.com/Cuvara/rpg-factory/pull/193, CI green (run 51918289202 at 540e43d7: 32 of 32 checks pass, ci-ok pass)

# Run report - factory-fixes-1226 / factory (integration)

Candidate SHA: 2b5739a574dc2781b0c728bdabab1e4c1d24891b   (`git rev-parse HEAD` in the QA tree: 2b5739a574dc2781b0c728bdabab1e4c1d24891b - equal)
QA agent: claude (claude-opus-5-5)   Implementers: gate-meta-baseline: codex
Tree: <integration checkout> (integration checkout, branch fix/pipeline/factory-fixes-1226)

## Acceptance criteria
| Task | Criterion | State | Evidence |
|---|---|---|---|
| gate-meta-baseline | folder .meta credited | PASS (by reading) | `scripts/factory-pipeline.py` `folder_meta_credit` (def at line 5045); `tests/pipeline.test.sh` cases "an owned folder and an ancestor with owned changes credit their meta files", "a sibling folder meta stays stray", "an owned folder without owned changes cannot credit its meta" (lines 4779-4791). Suite passed in CI run 51914295727 (2m7s); rerun by CI on this push. |
| gate-meta-baseline | recorded baseline accepted only when unchanged | PASS (by reading) | `integration_clean_blockers` (line 3854) and `cmd_baseline` (line 3898); baseline cases from `tests/pipeline.test.sh` line 4798. Suite run by CI. |
| gate-meta-baseline | ci-ok green | PASS | ci-ok pass in run 51918289202 at 540e43d7 (PR #193). |

## Checks
Tier command: `RPG_FACTORY_WORKSPACE=<workspace> tests/run-all.sh --workspace-only --base origin/main -j 1` - exit 1.
Summary line: `run-all: 19 checks, 4 passed, 4 failed, 11 skipped (11 not affected by the change)`.
Result record: `<state>/run-all/results/38f08b27ade3c7ef/20261226T074246Z-109442.json`.

| Tier | Check | State | Evidence |
|---|---|---|---|
| workspace | registry paths exist in workspace | FAIL_AT_BASE | `uitoolkit.runtime: missing path UIToolkit/Documentation~/HYBRID-DATA-BINDING.md`, `FAIL: 1 problem(s)` |
| workspace | orca commands cited in parallel-work.md exist in orca --help | FAIL_AT_BASE | `MISSING orca is` (only failing case of the suite) |
| workspace | routing properties over real history | PASS | 100s |
| workspace | registry facts re-probed in the repos | FAIL_AT_BASE | `migrator-tests-count: registry says '15', repo says '16'` (only failing fact) |
| workspace | skill line citations point at their symbols (integration branches) | FAIL_AT_BASE | `601 line citation(s) checked ..., 14 problem(s), 6 moved` |
| workspace | routing + history replay | PASS | 423s |
| workspace | claude plugin validate --strict . (marketplace) | PASS | 1s |
| workspace | claude plugin validate --strict .claude-plugin/plugin.json (plugin + skills) | PASS | 0s |

## Regressions
- None. The four failing checks report the same problems and counts as the base run on origin/main fb3b94a3 (plan known_failing) and as the previous integration QA at 9d3e2faa. Since 9d3e2faa the branch only moved delivery.md detail to docs/pipeline-cli.md (delivery.md now 32437 bytes, under the 32768 cap of tests/delivery-generic.test.sh).

Failing at base: registry paths exist in workspace (FAIL_AT_BASE - external UIToolkit docs drift), orca commands cited in parallel-work.md exist in orca --help (FAIL_AT_BASE - prose false positive in docs/pipeline-cli.md), registry facts re-probed in the repos (FAIL_AT_BASE - server migrator test count 16), skill line citations point at their symbols (FAIL_AT_BASE - client/server develop refactors)
Fixed: none

## Edge and failure cases
- delivery.md size cap - `wc -c skills/delivery/references/delivery.md` - 32437 bytes, below 32768.
- Folder `.meta` credit for owned folder, ancestor, sibling and owned folder without changes - read against the named tests - consistent.

## NOT_RUN
- tests/pipeline.test.sh, tests/delivery-generic.test.sh - not part of the workspace-only integration tier; CI runs them per PR.

## Findings
- none

## Gate
Command: `factory-pipeline.py gate <plan>`   Result: READY (Gate: READY_FOR_PR, exit 0)
- Blockers: none
- Commands the gate printed: `git push -u origin fix/pipeline/factory-fixes-1226`, `gh pr create --base origin/main --head fix/pipeline/factory-fixes-1226 --title 'Pipeline gate: Unity folder .meta credit and dirty-baseline allowance' --body-file <report>`, `gh pr checks <pr> --watch`

## PR
- URL: https://github.com/Cuvara/rpg-factory/pull/193 (opened by the first integrator; this push updates it)
- Title: Pipeline gate: Unity folder .meta credit and dirty-baseline allowance
- Base: main   Head: fix/pipeline/factory-fixes-1226

## CI
Command: `gh pr checks 193 --watch`
| Check | State | Link |
|---|---|---|
| ci-ok | pass | https://github.com/Cuvara/rpg-factory/actions/runs/51918289202/job/160521043818 |
| suite tests/delivery-generic.test.sh (ubuntu-24.04) | pass | https://github.com/Cuvara/rpg-factory/actions/runs/51918289202 |
| suite tests/pipeline.test.sh (ubuntu-24.04) | pass | https://github.com/Cuvara/rpg-factory/actions/runs/51918289202 |
| suite tests/parallel-policy.test.sh (ubuntu-24.04) | pass | https://github.com/Cuvara/rpg-factory/actions/runs/51918289202 |
| 28 other jobs (plan, inline checks, remaining suites on ubuntu and windows) | pass | https://github.com/Cuvara/rpg-factory/actions/runs/51918289202 |

Final state: green (32 pass, 0 fail, 0 pending) at 540e43d7; this report commit reruns CI

History: run 51914295727 at 0e83b8af was red (tests/delivery-generic.test.sh size cap 32911 > 32768; tests/parallel-policy.test.sh absolute paths in this report). Fixed by 26a6d4b5 (placeholders) and 92b70e24 (delivery.md trimmed to 32437 bytes).

## Follow-ups
- Backlog topics for the four FAIL_AT_BASE checks: `registry-path-uitoolkit-hybrid-binding`, `orca-commands-prose-false-positive`, `fact-migrator-tests-count`, `skill-citations-drift-1226`; plus `gate-pr-base-ref`.
- The gate prints `gh pr create --base origin/main`; `gh` needs the branch name `main`.

## Cost
- Sessions: task lead, verify session and three integrators (first: QA FAIL before known_failing; second: CI red on the delivery.md cap)
- Models: implementer codex; QA and integrator claude-opus-5-5
- Tokens: not recorded

VERDICT: PASS
