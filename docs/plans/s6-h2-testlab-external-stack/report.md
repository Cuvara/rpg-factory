PASS: https://github.com/Cuvara/rpg-factory/pull/174, CI green (ci-ok pass, 104 of 104 checks pass at 50d9cd86)

# Run report - s6-h2-testlab-external-stack / factory (integration)

Candidate SHA: ff5add2624cfad2f5687c5ca3137aae0759f1306   (`git rev-parse HEAD` in the QA tree: ff5add2624cfad2f5687c5ca3137aae0759f1306 - equal)
QA agent: claude (claude-opus-5-5)   Implementers: testlab-external-stack: codex gpt-6.1-sol (remote-core, fix-1, ports-all), claude-sonnet-5-5 (remote-core-2, wiring, docs, ports-all-2, redact-results)
Tree: integration checkout of the factory repo (`int-testlab-external-stack`), branch feat/testlab/external-stack

`git diff 66895281 ff5add26` is empty: the integration HEAD tree equals the verified task head 66895281.

## Acceptance criteria
| Task | Criterion | State | Evidence |
|---|---|---|---|
| testlab-external-stack | local mode unchanged (existing tests pass) | PASS | test_lab 307, test_netem 63, test_native 46, test_failsum 20, test_m4_harness 33, test_framegc 7 tests, all OK; no existing test file changed in the diff; `LocalModeUnchangedTests` in test_external.py; `testlab.py list` exit 0 |
| testlab-external-stack | external mode covers redis keys, stats, trace copy, restart, health | PASS | test_external.py `RemoteOperationTests` (health, redis keys, docker stats, restart, image revision, nakama module), `SnapshotTraceTests` (trace copy through a remote temp file), `EnsureExternalTests`, `DownExternalTests`; live S01 redis.json present |
| testlab-external-stack | preflight states host per check | PASS | `test_every_check_is_a_row_naming_the_host_it_ran_on`, `test_p6_reads_the_remote_stack_and_every_row_names_its_host`, `test_external_mode_passes_the_stack_reader_and_the_attestation_and_prints_the_host_per_row` |
| testlab-external-stack | no hosts/IPs/keys in files | PASS (committed files) | diff scan of added lines: IPv4 only 127.0.0.1, 0.0.0.0, 203.0.113.7/8/10 (RFC 5737 TEST-NET-3), 10.0.0.5 (test data, test_external.py:269); mail-like values only `*.invalid` and `user@host`; key paths only test fixtures `keys/stack-test.key`, `keys/env.key`. Live run dir: results.json, report.md clean; run.json only 127.0.0.1. Gap: finding below |
| testlab-external-stack | CHANGELOG entry | PASS | changelog.d/testlab-external-stack.md (`### Added`, `### Fixed`) |

## Checks
| Tier | Check | State | Evidence |
|---|---|---|---|
| integration | `tests/run-all.sh --workspace-only --base origin/main` | NOT_RUN | "19 checks, 0 passed, 0 failed, 19 skipped (19 not affected by the change)", exit 6 |
| integration | `tests/run-all.sh --workspace-only` (graded run) | 21/24 PASS, 3 FAIL_AT_BASE | "run-all: 24 checks, 21 passed, 3 failed, 0 skipped", exit 1, wall 10:08:58Z-10:26:14Z; record run-all/results/827c359b56196e32/20261220T100858Z-89484.json. The 3 failures are workspace drift, accepted by the run lead (msg_a87531508a82) |
| extra | testlab unit tests pass | PASS | 7 files, 653 tests, 0 failures (counts above plus test_external 177) |
| extra | new fake-SSH tests for each remote operation | PASS | testlab/tests/test_external.py: 177 tests OK in 2.98 s (FakeRemote / FakeProc doubles) |
| extra | live S01 with stack on the VM | PASS (lead evidence, verified from the run dir) | run 20261220T092436Z-S01-4cgc at factory head 66895281 (tree-identical to candidate): results.json outcome PASS, 13 PASS + 2 INFO; run.json stack_host.mode external. Not re-run here (VM, human-gated local stack) |
| extra | CI green on the PR | PASS | PR #174 run 50614979294: 104 checks pass, 0 fail, ci-ok pass |

## Regressions
- Suites outside the owned paths that ran: the 24 workspace checks above; 21 PASS (incl. netcode headless tests 720/720, registry paths, orca commands).

Failing at base: registry facts re-probed (migrator-tests-count: registry 15, rpg-mmo-server 16); skill line citations (9 problems, 12 moved vs server@origin/develop: EcsWorld.cs, gateway server.go, registry.go, storage/interfaces.go); wire-parity (local Netcode checkout 406a1b60 Wire.cs sha256 5d67a41f81db differs from server sha256 9a3383b780d9; protocol version 3 matches). The diff touches no file under registry/, skills/ or scripts/, so each check gives the same result at origin/main. Run lead accepted them as FAIL_AT_BASE (msg_a87531508a82).
Fixed: none

## Edge and failure cases
- Unreachable host, ssh that cannot start, ssh dying mid trace copy, missing stack script, docker unreachable - unit tests in test_external.py - PASS, messages redacted.
- Port conflicts (TCP vs UDP, scratch ownership, --stack-port override) - PreflightTests - PASS.
- Reuse state from another host - `test_external_state_is_bound_to_a_hashed_ssh_destination` - PASS.

## NOT_RUN
- Live S01 re-run - `testlab.py run S01 --stack-mode external ...` - needs the VM and the human-gated stack; lead evidence used at the tree-identical commit.
- CI - `gh pr checks <pr> --watch` - after the PR opens.

## Findings
- testlab/lab/remote.py:83 medium - `raise RemoteError(...) from exc` chains `TimeoutExpired`, whose message holds the ssh argv; runner.py:403 writes `traceback.format_exc()` to harness-error.txt, so a remote timeout puts the ssh destination and key path in a local run file. Fix: `from None` or redact the traceback, plus a test. Non-blocking (run dir is local, never committed); backlog.
- Follow-ups (workspace drift): refresh registry fact migrator-tests-count; `scripts/checks/skill-citations.py --fix` against server develop; sync the local Netcode checkout.

## Follow-ups (backlog)
- testlab remote timeout leaks the ssh destination and key path into a local harness-error.txt (testlab/lab/remote.py:83, runner.py:403).
- Refresh registry fact `migrator-tests-count` (registry 15, rpg-mmo-server 16).
- Rewrite skill line citations that drifted against server develop (`python3 -B scripts/checks/skill-citations.py --fix`).
- Local Netcode checkout 406a1b60 Wire.cs differs from the server file (workspace state; sync the checkout).
- Live S01 did not exercise the remote P6 preflight (S01 is not a clean-host scenario); unit-tested only.
- External mode limitations (documented): no native server, no netem (S18), S09 server-SHA check reads the local `--server-repo`, player logs hold the game server address.

## Gate
Command: `factory-pipeline.py gate s6-h2-testlab-external-stack.plan.json`   Result: READY (Gate: READY_FOR_PR, exit 0)
- Blockers: none. Notes: subtasks docs, ports-all-2, redact-results, remote-core-2, wiring SAME_MODEL (single verify; codex unavailable).
- Commands the gate printed: `git push -u origin feat/testlab/external-stack`; `gh pr create --base origin/main --head feat/testlab/external-stack ...` (run with `--base main`); `gh pr checks <pr> --watch`.

## PR
- URL: https://github.com/Cuvara/rpg-factory/pull/174
- Title: rpg-factory testlab: external stack mode (players local, server stack on a remote host over SSH)
- Base: main   Head: feat/testlab/external-stack

## CI
Command: `gh pr checks <pr> --watch`
| Check | State | Link |
|---|---|---|
| ci-ok | pass | https://github.com/Cuvara/rpg-factory/actions/runs/50614979294/job/156181032427 |
| suite tests/parallel-policy.test.sh (ubuntu-24.04) | pass | https://github.com/Cuvara/rpg-factory/actions/runs/50614979294/job/156179671730 |
| other 102 checks (plan, inline checks ubuntu/windows, every affected suite incl. all testlab suites) | pass | https://github.com/Cuvara/rpg-factory/actions/runs/50614979294 |

First run 50613432125 (head 9b5e197a) was red: tests/parallel-policy.test.sh failed "docs/plans portable paths" because this report carried the integration checkout's absolute path; fixed in 50d9cd86 (path removed), rerun green.

Final state: green (at 50d9cd86)

## Cost
- Sessions: task lead 1, implementer sub-sessions 8 (remote-core, remote-core-2, wiring, docs, fix-1, ports-all, ports-all-2, redact-results), verify sessions 2 (7575ca2d, 66895281), integrator 1
- Models: implement codex gpt-6.1-sol / claude-sonnet-5-5; lead claude-opus-5-5 medium; review claude-opus-5-5 high (SAME_MODEL fallback, codex unavailable); QA claude-sonnet-5-5 / claude-opus-5-5 high; integrator claude-opus-5-5
- Tokens: not recorded

VERDICT: PASS

🤖 Generated with [Claude Code](https://claude.com/claude-code)
