BLOCKED: CI red - suite tests/delivery-generic.test.sh (delivery.md size cap: 32911 > 32768 bytes); PR https://github.com/Cuvara/rpg-factory/pull/193

# Run report - factory-fixes-1226 / factory (integration)

Candidate SHA: 9d3e2faaa584963f665f242d659adecf2e871292   (`git rev-parse HEAD` in the QA tree: 9d3e2faaa584963f665f242d659adecf2e871292 - equal)
QA agent: claude (claude-opus-5-5)   Implementers: gate-meta-baseline: codex
Tree: <integration checkout> (integration checkout, branch fix/pipeline/factory-fixes-1226)

## Acceptance criteria
| Task | Criterion | State | Evidence |
|---|---|---|---|
| gate-meta-baseline | folder .meta credited | PASS (by reading) | `scripts/factory-pipeline.py` `folder_meta_credit`: `<d>.meta` is credited only when `<d>` is an owned path or an ancestor of one and the same diff holds an owned change under `<d>/`; `gate()` excludes credited paths from `stray`. `tests/pipeline.test.sh` adds cases for an owned folder, an ancestor, a sibling `.meta` (stays stray) and an owned folder without changes (stays stray). Suite run by CI. |
| gate-meta-baseline | recorded baseline accepted only when unchanged | PASS (by reading) | `integration_clean_blockers` blocks dirty paths outside the baseline, changed hashes, baseline files committed on the topic and an invalid baseline record; `cmd_baseline` refuses worktree repos and capture after the first task verdict or report. Tests in `tests/pipeline.test.sh` cover each case. Suite run by CI. |
| gate-meta-baseline | ci-ok green | NOT_RUN at QA | Checked after the PR opens (integrator step 4). |

## Checks
Tier command: `RPG_FACTORY_WORKSPACE=<workspace> tests/run-all.sh --workspace-only --base origin/main` - exit 1, wall time 513s (-j 1).
Summary line: `run-all: 19 checks, 4 passed, 4 failed, 11 skipped (11 not affected by the change)`.
Result record: `<state>/run-all/results/38f08b27ade3c7ef/20261226T070613Z-65523.json`.

| Tier | Check | State | Evidence |
|---|---|---|---|
| workspace | registry paths exist in workspace | FAIL_AT_BASE | `uitoolkit.runtime: missing path UIToolkit/Documentation~/HYBRID-DATA-BINDING.md`, `FAIL: 1 problem(s)` |
| workspace | orca commands cited in parallel-work.md exist in orca --help | FAIL_AT_BASE | `orca-commands: 11 checks, 10 passed, 1 failed` - `MISSING orca is` |
| workspace | routing properties over real history | PASS | 59s |
| workspace | registry facts re-probed in the repos | FAIL_AT_BASE | `migrator-tests-count: registry says '15', repo says '16'` |
| workspace | skill line citations point at their symbols (integration branches) | FAIL_AT_BASE | `601 line citation(s) checked ..., 14 problem(s), 6 moved` |
| workspace | routing + history replay | PASS | 328s |
| workspace | claude plugin validate --strict . (marketplace) | PASS | 2s |
| workspace | claude plugin validate --strict .claude-plugin/plugin.json (plugin + skills) | PASS | 0s |

## Regressions
- None. The four failing checks report the same problems and counts as the base run on a `git archive` of origin/main fb3b94a3 (first integrator, recorded in plan known_failing). The branch touches none of the failing files (diff: `changelog.d/gate-meta-baseline.md`, `docs/schemas/pipeline-baseline.schema.json`, `scripts/README.md`, `scripts/factory-pipeline.py`, `skills/delivery/references/delivery.md`, `tests/pipeline.test.sh`).

Failing at base: registry paths exist in workspace (FAIL_AT_BASE - external UIToolkit docs drift), orca commands cited in parallel-work.md exist in orca --help (FAIL_AT_BASE - prose false positive in docs/pipeline-cli.md), registry facts re-probed in the repos (FAIL_AT_BASE - server migrator test count 16), skill line citations point at their symbols (FAIL_AT_BASE - client/server develop refactors)
Fixed: none

## Edge and failure cases
- Ancestor folder `.meta` credit, sibling `.meta`, owned folder with no change - read `folder_meta_credit` against the named tests - consistent.
- Rename/copy porcelain (`R`/`C` takes the second NUL entry), nested checkout hashed via HEAD plus status hash, missing base for the committed-baseline check (blocks) - read in `dirty_paths`, `baseline_hash`, `integration_clean_blockers` - consistent.

## NOT_RUN
- tests/pipeline.test.sh - `tests/run-all.sh --only-suites tests/pipeline.test.sh` - not part of the workspace-only integration tier; CI runs it per PR.

## Findings
- none (the four FAIL_AT_BASE checks get backlog topics in the run report commit)

## Gate
Command: `factory-pipeline.py gate <plan>`   Result: READY (Gate: READY_FOR_PR, exit 0)
- Blockers: none
- Commands the gate printed: `git push -u origin fix/pipeline/factory-fixes-1226`, `gh pr create --base origin/main --head fix/pipeline/factory-fixes-1226 --title 'Pipeline gate: Unity folder .meta credit and dirty-baseline allowance' --body-file <report>`, `gh pr checks <pr> --watch`

## PR
- URL: https://github.com/Cuvara/rpg-factory/pull/193
- Title: Pipeline gate: Unity folder .meta credit and dirty-baseline allowance
- Base: main   Head: fix/pipeline/factory-fixes-1226

## CI
Command: `gh pr checks <pr> --watch`
| Check | State | Link |
|---|---|---|
| ci-ok | fail | https://github.com/Cuvara/rpg-factory/actions/runs/51914295727/job/160508747944 |
| suite tests/delivery-generic.test.sh (ubuntu-24.04) | fail: `FAIL  delivery.md size cap 32911` | https://github.com/Cuvara/rpg-factory/actions/runs/51914295727/job/160506572336 |
| suite tests/parallel-policy.test.sh (ubuntu-24.04) | fail: `docs/plans portable paths (rc=1)` - machine-specific absolute paths in this report (first push) | https://github.com/Cuvara/rpg-factory/actions/runs/51914295727/job/160506572328 |
| 32 other jobs (plan, inline checks on ubuntu and windows, 29 suites incl. tests/pipeline.test.sh 2m7s) | pass | https://github.com/Cuvara/rpg-factory/actions/runs/51914295727 |

Final state: red - tests/delivery-generic.test.sh and tests/parallel-policy.test.sh (run 51914295727 at 0e83b8af)

## Blocker
- `skills/delivery/references/delivery.md` is 32911 bytes; `tests/delivery-generic.test.sh` caps it at 32768. The
  task gate-meta-baseline added 5 lines (+697 bytes on a file already at 32214, see backlog `lead-load-followups`).
  Fix in the task (owned path): trim or split delivery.md, then a new candidate needs QA and CI again.
- The parallel-policy failure came from absolute paths in this report; the report now uses placeholders and is
  pushed in the same blocker commit, so the next CI run should show only the delivery.md cap.
- Not merged; ci-ok is red.

## Follow-ups
- Backlog topics added in this commit for the four FAIL_AT_BASE checks: `registry-path-uitoolkit-hybrid-binding`, `orca-commands-prose-false-positive`, `fact-migrator-tests-count`, `skill-citations-drift-1226`; plus `gate-pr-base-ref`.
- The gate prints `gh pr create --base origin/main`; `gh` needs the branch name `main`, so the PR used `--base main`.

## Cost
- Sessions: task lead, verify session and two integrators (the first graded QA FAIL before the plan listed known_failing)
- Models: implementer codex; QA and integrator claude-opus-5-5
- Tokens: not recorded

VERDICT: BLOCKED
