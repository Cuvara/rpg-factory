PENDING: PR not opened yet

# Run report - s6-h3-testlab-guards / factory (integration)

Candidate SHA: bb5db8c6cf4bd55a0c1c7280e0bb4b6f58aa1c15   (`git rev-parse HEAD` in the QA tree: bb5db8c6cf4bd55a0c1c7280e0bb4b6f58aa1c15 - equal)
QA agent: claude   Implementers: testlab-guards: codex gpt-6.1-sol medium (implement), claude-opus-5-5 (task lead, review), claude-sonnet-5-5 (task QA)
Tree: integration checkout of the factory repo (`int-testlab-guards`), branch fix/testlab/guards-r1

`git diff 68b87e19 bb5db8c6` is empty: the integration HEAD tree equals the verified task head 68b87e19 (review PASS, QA PASS).

## Acceptance criteria
| Task | Criterion | State | Evidence |
|---|---|---|---|
| testlab-guards | stale retained workers with no live terminal do not block P3; anything unproven still fails closed (tests) | PASS | `RetainedWorkerAndAnyDeskTests`: test_retained_absent_terminal_settles_abandoned_and_failed_with_evidence, test_retained_present_terminal_blocks_even_when_exited, test_retained_incomplete_and_malformed_inventories_fail_closed, test_retained_malformed_handle_and_workspace_fail_closed, test_retained_live_ps_blocks_and_dispatch_exception_still_works, test_other_worker_rules_unchanged, test_terminal_inventory_read_once_only_with_worker_inventory - all ok; code `testlab/lab/hostguard.py` `terminal_inventory`, `_live_supervised_workers` retained branch |
| testlab-guards | G5 attested NOT_APPLICABLE only when AnyDesk is absent (tests) | PASS | test_anydesk_attestation_requires_verified_absence, test_anydesk_presence_process_service_paths_and_errors, test_no_anydesk_suppresses_only_log_blindness, test_anydesk_queries_fail_closed_on_errors, test_runner_checks_absence_before_starting_an_ordinary_scenario, test_no_anydesk_analysis_and_cli_forward_reason - all ok; `anydesk_presence` fails closed on query errors and non-Windows |
| testlab-guards | docs and changelog fragment updated | PASS | `testlab/README.md` (flag table, P1/P2/G5 bullet, P3 retained paragraph, P1/P2/P3/G5 table rows), `testlab/docs/THRESHOLDS.md` (G5 no-AnyDesk row), `changelog.d/testlab-guards.md`; `python3 -B scripts/changelog.py check`: "3 fragment(s), 0 problem(s)" |

## Checks
| Tier | Check | State | Evidence |
|---|---|---|---|
| integration | `tests/run-all.sh --workspace-only --base origin/main` | NOT_RUN | "19 checks, 0 passed, 0 failed, 19 skipped (19 not affected by the change)", exit 6; record run-all/results/029aa277cb265457/20261220T202222Z-252558.json |
| integration | `tests/run-all.sh --workspace-only` (graded run) | 21/24 PASS, 3 FAIL_AT_BASE | "run-all: 24 checks, 21 passed, 3 failed, 0 skipped", exit 1, wall 967 s; record run-all/results/029aa277cb265457/20261220T202423Z-252821.json. Run lead accepted the 3 failures as FAIL_AT_BASE (msg_dd94c41a775f) |
| extra | testlab unit tests pass | PASS | `python3 -B -m unittest discover -s tests -p 'test_*.py'` in testlab/: "Ran 666 tests in 53.124s", OK |
| extra | new unit tests for P3 stale retained rows and G5 no-AnyDesk | PASS | `RetainedWorkerAndAnyDeskTests` (13 tests): "Ran 13 tests in 0.153s", OK |
| extra | live preflight-only P3 PASS on the owner PC | NOT_RUN | busy PC: see NOT_RUN below; the inventory evidence passed |
| extra | CI green on the PR | NOT_RUN at QA time | runs after the PR opens (integrator step 4) |

## Regressions
- Suites outside the owned paths that ran: the 24 workspace checks above; 21 PASS (incl. netcode headless tests 720/720, factory-status on the real workspace, plugin validate --strict). Full testlab unit suite 666/666 (all 9 test files).

Failing at base: registry facts re-probed (migrator-tests-count: registry 15, rpg-mmo-server 16); skill line citations (9 drifts plus moved citations vs server@origin/develop: EcsWorld.cs, gateway server.go, registry.go, storage/interfaces.go); wire-parity (local Netcode checkout 406a1b60 Wire.cs sha256 5d67a41f81db differs from server dc79eee8 sha256 9a3383b780d9; protocol version 3 matches). The diff touches only `testlab/` and `changelog.d/`, no file under registry/, skills/ or scripts/, so each check gives the same result at origin/main; the same 3 failed in plan s6-h2. Run lead accepted them as FAIL_AT_BASE (msg_dd94c41a775f).
Fixed: none

## Edge and failure cases
- Live P3 against the real Orca state (`preflight-soak --sample-s 10 --allow-dispatch ctx_c6ba506a5f39 --allow-agent <integration checkout>`): terminal inventory complete (14 terminals, error none); "retained-unverifiable SETTLED by terminal inventory: 19"; 0 ACTIVE-UNVERIFIED rows; own worktree and dispatch matched the allow list. P3 still FAILs on a genuinely live foreign agent (hosting-platform feat-logs-tenant-logs-v0-logs-api, working, live terminal) - correct behaviour.
- Incomplete inventory (truncated, totalCount mismatch, omitted hosts, duplicate or empty handle, `ok: false`) - unit tests - ACTIVE-UNVERIFIED (fail closed).
- Handle still listed with any verdict, live worktree process in `orca ps`, `orca ps` unavailable - unit tests - blocks.
- AnyDesk process, service or install path present, failed service query, non-Windows - unit tests - P1/P2 FAIL, runner refuses to start.
- G5 with `--client-host-no-anydesk`: blind-log part recorded under `not_applicable`, sample gaps still fire - unit test.

## NOT_RUN
- live preflight-only P3 PASS - `python3 -B testlab/testlab.py preflight-soak --sample-s 10 --allow-dispatch ctx_c6ba506a5f39 --allow-agent <integration checkout> --json` - a live foreign agent works on this PC (and P7 needs an announced window); to be proven on the next idle-PC soak preflight (run lead, msg_dd94c41a775f).

## Findings
- none

## Follow-ups (backlog)
- Live P3 PASS on an idle owner PC: prove at the next soak preflight (19 retained rows settled by inventory here; only a live foreign agent blocked).
- Workspace drift (same as s6-h2): refresh registry fact `migrator-tests-count` (registry 15, rpg-mmo-server 16); `python3 -B scripts/checks/skill-citations.py --fix` against server develop; sync the local Netcode checkout Wire.cs.

## Gate
Command: `factory-pipeline.py gate s6-h3-testlab-guards.plan.json`   Result: READY (Gate: READY_FOR_PR, exit 0)
- Blockers: none. Note: subtask docs SAME_MODEL (single verify).
- Commands the gate printed: `git push -u origin fix/testlab/guards-r1`; `gh pr create --base origin/main --head fix/testlab/guards-r1 ...` (run with `--base main`); `gh pr checks <pr> --watch`.

## PR
- URL: PENDING
- Title: rpg-factory testlab: P3 stale retained workers and G5 no-AnyDesk attestation (R1 follow-ups)
- Base: main   Head: fix/testlab/guards-r1

## CI
Command: `gh pr checks <pr> --watch`

PENDING

## Cost
- Sessions: task lead 1, implementer sub-sessions (codex gpt-6.1-sol), verify session 1 (68b87e19), integrator 1 (claude-opus-5-5)
- Models: implement codex gpt-6.1-sol medium; lead claude-opus-5-5 medium; review claude-opus-5-5 high; task QA claude-sonnet-5-5 high; integration QA claude-opus-5-5
- Tokens: not recorded

VERDICT: PASS
