PASS: PR pending, CI pending

# Run report - s6-h5-testlab-g3-fixes / factory (integration)

Candidate SHA: b9f077e6a692338878c953b7e1081f4775293702   (`git rev-parse HEAD` in the QA tree: b9f077e6a692338878c953b7e1081f4775293702 - equal)
QA agent: claude   Implementers: combat-grade, trace-external (task leads per plan)
Tree: integration checkout int-testlab-g3-attempt3 (branch fix/testlab/g3-attempt3)

## Acceptance criteria
| Task | Criterion | State | Evidence |
|---|---|---|---|
| combat-grade | S04 combat graded from a server-side signal; /debug/entities kept as INFO | PASS | `testlab/lab/analyze.py:1739` check_combat_effect grades /metrics entity_killed delta minus /status attack_kills delta; `test_the_debug_entities_reading_never_decides` (testlab/tests/test_lab.py:2548) |
| combat-grade | replay test where enemies die between samples passes | PASS | `test_replay_enemies_dying_between_samples_pass_on_the_server_counter` (testlab/tests/test_lab.py:2306) on fixture `testlab/tests/fixtures/s04-xivm-combat/`; test_lab.py Ran 385, OK |
| combat-grade | docs and changelog.d fragment | PASS | `testlab/docs/THRESHOLDS.md` S04 combat row names the new counting (rpg-factory#177); `changelog.d/testlab-combat-grade.md` |
| trace-external | external-stack trace fetch reads tmpfs files; missing file fails clearly | PASS | `testlab/lab/stack.py:509` fetch_snapshot_trace reads via `docker exec <ID> cat`; `test_a_missing_main_file_fails_clearly_and_siblings_are_still_fetched` (testlab/tests/test_external.py:1534) |
| trace-external | a traced 1 h S09 cannot lose rows to the 16 MiB tmpfs; dropped-rows counter in provenance | PASS | `testlab/lab/stack.py:393` trace_store selects a bind store over the 8 MiB budget (`TRACE_TMPFS_BUDGET`, stack.py:64); `test_an_s01_sized_run_keeps_the_tmpfs_and_a_one_hour_s09_gets_the_bind_mount` (test_external.py:1923); `testlab/lab/provenance.py:268` rows_dropped; `test_dropped_rows_make_the_provenance_check_inconclusive` (test_lab.py:6136) |
| trace-external | unit tests, docs and changelog.d fragment | PASS | test_external.py Ran 242, OK; `testlab/README.md` "Snapshot trace store (external stack)"; `changelog.d/testlab-trace-external.md` |

## Checks
| Tier | Check | State | Evidence |
|---|---|---|---|
| integration | `tests/run-all.sh --workspace-only --base origin/main` | NOT_RUN | exit 6: 19 checks, 0 passed, 0 failed, 19 skipped (not affected by the change) |
| integration | `tests/run-all.sh --workspace-only` (graded run) | 21 PASS / 3 FAIL_AT_BASE | exit 1: 24 checks, 21 passed, 3 failed, 0 skipped; all 3 failures reproduce on an origin/main export (below) |
| extra | `python -B testlab/tests/test_lab.py` | PASS | Ran 385 tests, OK |
| extra | `python -B testlab/tests/test_external.py` | PASS | Ran 242 tests, OK |
| extra | `python -B testlab/tests/test_native.py` | PASS | Ran 49 tests, OK |
| extra | `python -B testlab/tests/test_netem.py` | PASS | Ran 64 tests, OK |

## Regressions
- Workspace suites that ran (none in the owned paths): 21 passed, including routing + history replay, factory-status on the real workspace, netcode headless tests (720/720 passed), plugin validate --strict (marketplace and plugin).

Failing at base (each reproduced by running the same check from a `git archive origin/main` export against the same workspace; the change touches only `testlab/`, `changelog.d/` and `docs/plans/`):
- registry facts re-probed in the repos (FAIL_AT_BASE) - `migrator-tests-count: registry says '15', repo says '16'` (server repo drift)
- skill line citations point at their symbols (FAIL_AT_BASE) - 9 problems, 12 moved in skills/dotnet-gameserver, go-backend, server-services against server@origin/develop (upstream refactor drift); same counts at base
- wire-parity (FAIL_AT_BASE) - Netcode Wire.cs differs from server Wire.cs (sha256 9a3383b780d9 vs 5d67a41f81db); protocol version 3 matches; exit 1 at base
Fixed: none

## Edge and failure cases
- Enemies dying between /debug/entities samples - fixture replay of run S04-xivm - PASS on the server counter
- Missing metrics scrape, missing /status baseline before clients_launching, sole or stale end row, bots alive, event stream not redis, publish failures with a low value - unit tests in test_lab.py - INCONCLUSIVE as specified
- Missing main trace file, missing sibling, unstable copy (recopy then INCONCLUSIVE), container addressed by compose-label ID (none or two matches refuse) - unit tests in test_external.py - clear failure or INCONCLUSIVE
- One-hour S09 trace estimate over the tmpfs budget - bind store selected; local run over budget refused with numbers

## NOT_RUN
- Live S04/S09 runs on a real external stack - not in the plan's QA commands (local-stack / load-run human gates)
- CI on the PR - pending until the PR is opened (step 4)

## Findings
- none

## Gate
Command: `factory-pipeline.py gate s6-h5-testlab-g3-fixes.plan.json`   Result: READY (Gate: READY_FOR_PR, exit 0)
- Blockers: none
- Notes: trace-external subtasks fix1, fix2, fix3, prov, provtests, stack: SAME_MODEL (single verify)
- Commands the gate printed: `git push -u origin fix/testlab/g3-attempt3`; `gh pr create --base origin/main --head fix/testlab/g3-attempt3 --title '...' --body-file <report.md>` (run with `--base main`); `gh pr checks <pr> --watch`
- First CI run (run 50835768182) failed suite tests/parallel-policy.test.sh case portable-plans: this report named the integration checkout by its absolute path; the report now names it by directory name only

## PR
- URL: https://github.com/Cuvara/rpg-factory/pull/180
- Title: rpg-factory testlab: S04 combat grading and external-stack snapshot trace (rpg-factory #177, #178, #179)
- Base: main   Head: fix/testlab/g3-attempt3

## CI
Command: `gh pr checks <pr> --watch`
| Check | State | Link |
|---|---|---|
| pending | pending | - |

Final state: pending

## Cost
- Sessions: task leads and verify sessions for combat-grade and trace-external, plus this integrator
- Models: claude-opus-5-5 (integrator)
- Tokens: not recorded

VERDICT: PASS
