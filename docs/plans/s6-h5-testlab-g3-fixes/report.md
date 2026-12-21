PASS: PR pending, CI pending

# Run report - s6-h5-testlab-g3-fixes / factory (integration)

Candidate SHA: 93b5ca7e4ab471960e12269c8bc6ee0d5b66c422   (`git rev-parse HEAD` in the QA tree: 93b5ca7e4ab471960e12269c8bc6ee0d5b66c422 - equal)
QA agent: claude   Implementers: combat-grade, trace-external (task leads per plan)
Tree: integration checkout int-testlab-g3-attempt3 (branch fix/testlab/g3-attempt3)

## Acceptance criteria
| Task | Criterion | State | Evidence |
|---|---|---|---|
| combat-grade | S04 combat graded from a server-side signal; /debug/entities kept as INFO | PASS | `testlab/lab/analyze.py:1692` check_combat_effect grades entity_killed delta minus attack_kills delta; `test_the_debug_entities_reading_never_decides` (test_lab.py:2295) |
| combat-grade | replay test where enemies die between samples passes | PASS | `test_replay_enemies_dying_between_samples_pass_on_the_server_counter` (test_lab.py:2181) on fixture `testlab/tests/fixtures/s04-xivm-combat/`; test_lab.py Ran 357, OK |
| combat-grade | docs and changelog.d fragment | PASS | `testlab/docs/THRESHOLDS.md` S04/S15 rows name the new counting; `changelog.d/testlab-combat-grade.md` |
| trace-external | external-stack trace fetch reads tmpfs files; missing file fails clearly | PASS | `testlab/lab/stack.py:455` fetch_snapshot_trace uses `docker exec cat`; `test_a_missing_main_file_fails_clearly_and_siblings_are_still_fetched` (test_external.py:1263) |
| trace-external | a traced 1 h S09 cannot lose rows to the 16 MiB tmpfs; dropped-rows counter in provenance | PASS | `testlab/lab/stack.py:338` trace_store selects a bind store over the 8 MiB budget; `test_an_s01_sized_run_keeps_the_tmpfs_and_a_one_hour_s09_gets_the_bind_mount` (test_external.py:1370); `testlab/lab/provenance.py:184` trace_record rows_dropped; `test_dropped_rows_make_the_provenance_check_inconclusive` (test_lab.py:5696) |
| trace-external | unit tests, docs and changelog.d fragment | PASS | test_external.py Ran 208, OK; `testlab/README.md` trace store section; `changelog.d/testlab-trace-external.md` |

## Checks
| Tier | Check | State | Evidence |
|---|---|---|---|
| integration | `tests/run-all.sh --workspace-only --base origin/main` | NOT_RUN | exit 6: 19 checks, 0 passed, 0 failed, 19 skipped (not affected by the change) |
| integration | `tests/run-all.sh --workspace-only` (graded run) | 21 PASS / 3 FAIL_AT_BASE | 24 checks, 21 passed, 3 failed, 0 skipped; all 3 failures reproduce on an origin/main export (see below) |
| extra | `python3 -B testlab/tests/test_lab.py` | PASS | Ran 357 tests, OK |
| extra | `python3 -B testlab/tests/test_external.py` | PASS | Ran 208 tests, OK |
| extra | `python3 -B testlab/tests/test_native.py` | PASS | Ran 46 tests, OK |

## Regressions
- Workspace suites that ran (none in the owned paths): 21 passed, including routing + history replay, factory-status on the real workspace, netcode headless tests (720/720 passed), plugin validate --strict.

Failing at base: all three reproduce unchanged on an `origin/main` export with the same workspace, and the change touches only `testlab/` and `changelog.d/`:
- registry facts re-probed in the repos (FAIL_AT_BASE) - `migrator-tests-count: registry says '15', repo says '16'` (server repo drift)
- skill line citations point at their symbols (FAIL_AT_BASE) - 9 problems, 12 moved in skills/dotnet-gameserver and skills/go-backend against server@origin/develop (upstream refactor drift)
- wire-parity (FAIL_AT_BASE) - Netcode Wire.cs differs from the server Wire.cs (sha256 9a3383b780d9 vs 5d67a41f81db); protocol version 3 matches
Fixed: none

## Edge and failure cases
- Enemies dying between /debug/entities samples - fixture replay of run S04-xivm - PASS on the server counter
- Missing or empty metrics scrape, missing attack_kills, bots alive before the window, event stream absent or not redis, publish failures with a low value - unit tests in test_lab.py - INCONCLUSIVE as specified
- Missing main trace file, missing sibling, partial local file, bind store with a missing file, bind path on a local stack - unit tests in test_external.py - clear failure or listed in `missing`
- Local run over the tmpfs budget - refused with numbers (`test_a_local_run_over_the_tmpfs_budget_is_refused_with_the_numbers`)
- Bind-store recreate with and without TLS_DIR - TLS overlay kept (`test_a_non_empty_tls_dir_adds_the_tls_overlay_between_the_base_file_and_the_override`)

## NOT_RUN
- Live S04/S09 runs on a real external stack - not in the plan's QA commands (Docker Desktop must not be started by this session)
- CI on the PR - pending until the PR is opened

## Findings
- none

## Gate
Command: `factory-pipeline.py gate s6-h5-testlab-g3-fixes.plan.json`   Result: READY (Gate: READY_FOR_PR)
- Blockers: none
- Notes: trace-external subtasks fix1, prov, provtests, stack: SAME_MODEL (single verify)
- Commands the gate printed: `git push -u origin fix/testlab/g3-attempt3`; `gh pr create --base main --head fix/testlab/g3-attempt3 --title '...' --body-file <report.md>`; `gh pr checks <pr> --watch`

## PR
- URL: pending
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
