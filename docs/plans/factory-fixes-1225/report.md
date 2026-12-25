PENDING: https://github.com/Cuvara/rpg-factory/pull/186, CI rerun after the portable-path fix of this report

# Run report - factory-fixes-1225 / plugin (integration)

Candidate SHA: 0539932c414ec9425a444e45ee535b6e535cb8bd   (`git rev-parse HEAD` in the QA tree: 0539932c414ec9425a444e45ee535b6e535cb8bd - equal)
QA agent: claude (claude-opus-5-5)   Implementers: report-path: claude-sonnet-5-5, kill-pattern-advisory: claude-sonnet-5-5, testlab-external-scratch: claude-sonnet-5-5
Tree: integration checkout fix-pipeline-factory-fixes-1225 (branch fix/pipeline/factory-fixes-1225)

## Acceptance criteria
| Task | Criterion | State | Evidence |
|---|---|---|---|
| report-path | gate accepts a Unity package repo report under Documentation~/plans | PASS | tests/pipeline.test.sh case "gate-merge: a Unity package repo: Documentation~/plans/<id>/report.md and its backlog are not stray"; integrator dispatch cases for Documentation~/plans; `delivery pipeline` PASS [302s]; scripts/factory-pipeline.py `is_unity_package`, `run_report_path`, `run_lead_files` |
| report-path | non-Unity repos unchanged | PASS | cases "a repo without a package.json 'unity' field: ... report.md is stray" and "a package.json without a 'unity' field is not a Unity package"; existing docs/plans integrator cases still PASS |
| kill-pattern-advisory | each pattern form gets the advisory | PASS | tests/git-guard.test.sh `kill_reason_has` for taskkill /IM, //IM, -IM, pkill, pkill -f, killall, Stop-Process -Name, Get-Process pipe (git-guard unit tests PASS [72s]); tests/installed-safety.sh 6 high cases PASS |
| kill-pattern-advisory | PID kills stay silent | PASS | git-guard `check allow` taskkill //PID, //F //PID, kill -9 1234; installed-safety allow taskkill //PID 1234, kill 1234 |
| testlab-external-scratch | external mode never reads the shared .env | PASS | testlab/tests/test_external.py test_ensure_never_reads_the_shared_env_and_runs_stack_sh_in_the_copy, test_the_refresh_excludes_every_env_file_but_env_example_and_keeps_a_built_plugin, test_a_stack_sh_that_names_the_shared_env_is_refused |
| testlab-external-scratch | readiness passes against a TLS scratch Nakama | PASS | test_a_tls_nakama_passes_readiness_over_https_without_verification, test_a_plaintext_nakama_answers_over_http_and_https_is_not_asked, test_a_failing_tls_nakama_reports_its_https_status |
| testlab-external-scratch | teardown leaves no scratch env file | PASS | test_down_wipes_the_scratch_volumes_and_removes_every_scratch_env_file_of_the_copy, test_a_failed_down_keeps_the_state_reports_the_exit_code_and_still_removes_the_env_files |

## Checks
| Tier | Check | State | Evidence |
|---|---|---|---|
| integration | `tests/run-all.sh --workspace-only --base origin/main -j 1` | PASS | 19 checks, 4 passed, 0 failed, 15 skipped (not affected); exit 0 (not 6). registry paths, routing properties, routing + history replay, netcode headless tests total=720 passed=720 failed=0 |
| extra | `tests/run-all.sh --affected --base origin/main --within tests/pipeline.test.sh,tests/git-guard.test.sh -j 1` | PASS | 795 checks, 627 passed, 0 failed, 168 skipped (167 not affected); exit 0 |
| extra | `tests/installed-safety.sh` | PASS | 110 run, 110 passed, 0 failed |
| extra | `python -m pytest testlab/tests/test_external.py` | PASS | 263 passed, 31 subtests passed |

## Regressions
- Suites outside the owned paths that ran, with counts: netcode headless tests 720/720 (workspace tier), routing replay PASS, registry paths PASS.

Failing at base: none
Fixed: none

## Edge and failure cases
- package.json without a 'unity' field - pipeline.test.sh gate-merge case - report stays stray (PASS)
- no package.json at all - pipeline.test.sh gate-merge case - report stays stray (PASS)
- copy dir is a symlink / same dir / stack.sh names deploy/.env - test_external.py refusal cases - StackError, no stack.sh run (PASS)
- failed down - test_external.py - env files still removed, exit code reported (PASS)

## NOT_RUN
- Live external stack run - no external stack host in QA; unit tests with a fake remote only (lead-reported limitation).

## Findings
- scripts/lib/rpgf_guard/process.py nit (pre-existing): `kill -9 <pid>; ps -p <pid> >/dev/null` flagged as kill-by-pattern; backlog topic process-guard-pid-liveness.
- tests/installed-safety.sh nit: asserts level only (installed copy 1.11.0 predates the text change); text covered by git-guard `kill_reason_has`.

Test slots: both run-all runs (PID 162747, 164927) exited on their own; no slot under locks/run-all-slots names this checkout.

## Gate
Command: `factory-pipeline.py gate factory-fixes-1225.plan.json`   Result: READY (Gate: READY_FOR_PR, deliver: pr, exit 0)
- Blockers: none (NOTEs only: SAME_MODEL review and QA per task, codex unavailable)
- Commands the gate printed: `git push -u origin fix/pipeline/factory-fixes-1225`, `gh pr create --base origin/main --head fix/pipeline/factory-fixes-1225 --title 'rpg-factory: per-repo run report path, kill-by-pattern advisory, testlab external scratch isolation + https readiness'`, `gh pr checks <pr> --watch`

## PR
- URL: https://github.com/Cuvara/rpg-factory/pull/186
- Title: rpg-factory: per-repo run report path, kill-by-pattern advisory, testlab external scratch isolation + https readiness
- Base: main   Head: fix/pipeline/factory-fixes-1225

## CI
Command: `gh pr checks <pr> --watch`
Final state: pending rerun
- First CI run (run 51694695363) failed suite tests/parallel-policy.test.sh case portable-plans: this report named the integration checkout and the plan file by absolute paths; the report now names them by file and directory name only. The m17 IsADirectoryError traceback in that log is printed by a passing case and is not the failure.

## Follow-ups
Added to `docs/plans/backlog.md` (Open): process-guard-pid-liveness, git-safety-kill-by-pattern, report-path-followups,
testlab-external-scratch-followups, integrator-report-portable-paths.

## Cost
- Sessions: 3 task leads, their implementer and verify sessions, 1 integrator
- Models: lead claude-opus-5-5 medium; implement claude-sonnet-5-5 high; review claude-opus-5-5 high; QA claude-sonnet-5-5 high (codex unavailable: SAME_MODEL); integrator claude-opus-5-5
- Tokens: not recorded

VERDICT: PASS
