PASS: <PR URL pending>, CI <pending>

# Run report - machine-sweep / plugin (integration)

Candidate SHA: 9c8c378ba1a45a2a9a922e58757b086deb0b8f70   (`git rev-parse HEAD` in the QA tree: 9c8c378ba1a45a2a9a922e58757b086deb0b8f70 - equal)
QA agent: claude   Implementers: sweep-verb: task lead and implementation sessions (see plan status)
Tree: C:/Workspaces/UnityIndie/wt/plugin-machine-sweep (branch feat/pipeline/machine-sweep)

## Acceptance criteria
| Task | Criterion | State | Evidence |
|---|---|---|---|
| sweep-verb | `sweep` without --apply changes nothing; reports SESSION, WORKER and FOLLOWER findings with evidence and commands, plus host memory and memory per plan; no git, no per-plan status or cleanup | PASS | tests/pipeline-sweep.test.sh cases report/json/no-git: "PASS  no git command in four sweeps (plain, --json, --apply, --remote)", "PASS  no per-plan status or cleanup call to orca"; scripts/lib/pipeline_sweep.py `sweep()` runs actions only through `apply()`. Live read-only run on this machine: host 31.8 GiB total / 13.8 GiB available, 27 live agent sessions, 2 SESSION + 2 FOLLOWER findings with actions, PLAN memory rows, nothing changed |
| sweep-verb | `sweep --apply` closes only terminals of integrated task leads (and, with --remote, run leads whose PRs are all merged), releases only settled workers, stops only stale `tail` followers by PID after an identity re-check; unmapped terminals and other processes are never touched | PASS | pipeline-sweep cases apply and apply-failed: "PASS  PID now shows another command: it was not stopped", "PASS  PID with another start time: it was not stopped", "PASS  PID gone before the stop: FAILED FOLLOWER line", "PASS  an unchanged identity in the re-check table: the PID is stopped"; `apply()` acts only on findings; `map_sessions` maps only agent processes (`is_agent`); worker findings come from `orca_sessions` (settled and not released only) |
| sweep-verb | Unreadable source is NOT_AVAILABLE, never a finding or crash; exit 0 with no actionable finding, 1 otherwise; --json follows rpg-factory.pipeline-sweep/1 | PASS | pipeline-sweep case sources-unavailable (NOT_AVAILABLE, exit 0, no finding, no crash), "PASS  plan file unreadable: NOT_AVAILABLE, no finding", "PASS  worker-list fails: exit 0"; `SCHEMA = "rpg-factory.pipeline-sweep/1"` |
| sweep-verb | tests/pipeline-sweep.test.sh and tests/commands.test.sh pass with counts; docs, delivery.md section 8, CLAUDE.md lesson and changelog.d fragment are in | PASS | pipeline-sweep: 163 passed, 0 failed (rerun alone, exit 0); commands: 216 run, 216 passed, 0 failed; diff main...HEAD contains docs/pipeline-cli.md "sweep" (+48 lines), delivery.md section 8 "Machine sweep", parallel-work.md, .claude/CLAUDE.md lesson, changelog.d/machine-sweep-sweep-verb.md |

## Checks
| Tier | Check | State | Evidence |
|---|---|---|---|
| integration | `tests/run-all.sh --workspace-only --base main` (-j 1, 2563 s) | FAIL_AT_BASE only | "run-all: 19 checks, 5 passed, 4 failed, 10 skipped (10 not affected by the change)"; exit 1; all 4 failures are plan known_failing (below) |
| integration | routing properties over real history | PASS | 608 s |
| integration | routing + history replay | PASS | 1090 s |
| integration | netcode headless tests | PASS | total=864 executed=864 passed=864 failed=0 |
| integration | claude plugin validate --strict (marketplace, plugin + skills) | PASS | 2 of 2 |
| extra | `python3 -B scripts/changelog.py check` | PASS | "changelog: 12 fragment(s), 0 problem(s)", exit 0 |
| suite | tests/pipeline-sweep.test.sh | PASS | 163 passed, 0 failed |
| suite | tests/commands.test.sh | PASS | 216 run, 216 passed, 0 failed |

## Regressions
- Suites outside the owned paths that ran, with counts: tier run above (5 passed, 4 failed at base, 10 not affected); commands.test.sh 216/216.

Failing at base: registry paths exist in workspace (FAIL_AT_BASE) - uitoolkit.runtime missing UIToolkit/Documentation~/HYBRID-DATA-BINDING.md; orca commands cited in parallel-work.md exist in orca --help (FAIL_AT_BASE) - "MISSING orca is", the wrapped prose `orca is NOT_AVAILABLE` at docs/pipeline-cli.md (main:928, same text); registry facts re-probed in the repos (FAIL_AT_BASE) - migrator-tests-count registry 15, repo 16 (facts 40 run, 39 passed, 1 failed); skill line citations point at their symbols (FAIL_AT_BASE) - 467 citations checked, 48 problems, 24 moved, all in skills this plan does not touch (dotnet-gameserver, go-backend, measure, netcode-client, server-realtime, server-services, ui-component-selection, ui-toolkit-screen, unity-client-tech); the count grew from the 44 noted at planning through product repo drift, none in delivery or factory-core files
Fixed: none

## Edge and failure cases
- First pipeline-sweep run concurrent with the tier run: 160 passed, 3 failed, all in case `workers`, because the fake `orca diagnostics memory` timed out after 60 s under machine load ("timed out after 60 seconds"). Rerun alone: 163 passed, 0 failed. Load-related timeout of the test's fake orca, not a product defect; on timeout the sweep degraded correctly to NOT_AVAILABLE with no finding and no crash.
- Live read-only `factory-pipeline.py sweep` on the real machine: exit 1, sources all OK, findings carry terminal, PID, idle time, integrated/report times and follower file ages; 8 exited terminals and 7 run leads reported as INFO only (no --remote).
- PID reuse / identity change / PID gone before stop: covered by apply-failed case, never stopped.

## NOT_RUN
- `tests/run-all.sh --release` and `tests/dogfood.sh --installed` - release-only by policy.
- `sweep --apply` against the real machine - not run on purpose (it would close other sessions' terminals; the suite covers it with fixtures).

## Findings
- none

## Gate
Command: `factory-pipeline.py gate docs/plans/machine-sweep/plan.json`   Result: READY (Gate: READY_FOR_PR, deliver: pr)
- Blockers: none
- Notes: sweep-verb review SAME_MODEL (codex unavailable fallback), one review nit (age_hours bound 5.9 to 5.5, harmless); subtasks cmd, core, fix1, fix2, tests SAME_MODEL single verify
- Commands the gate printed: `git push -u origin feat/pipeline/machine-sweep`, `gh pr create --base main --head feat/pipeline/machine-sweep --title 'feat(pipeline): machine-wide sweep of finished agent sessions and stale helper processes' --body-file <report>`, `gh pr checks <pr> --watch`

## PR
- URL: <pending>
- Title: feat(pipeline): machine-wide sweep of finished agent sessions and stale helper processes
- Base: main   Head: feat/pipeline/machine-sweep

## CI
Command: `gh pr checks <pr> --watch`
<pending>

## Cost
- Sessions: run lead, sweep-verb task lead with sub-sessions (cmd, core, tests, fix1, fix2) and one verify session, integrator
- Models: claude-opus-5-5 (run lead, task lead, integrator), claude-sonnet-5-5 (sweep-verb sub-sessions)
- Tokens (`factory-pipeline.py cost`): claude-opus-5-5 in=706 cached=34538682 write=1111831 out=168895 (5688838 weighted); claude-sonnet-5-5 in=122 cached=5153452 write=335722 out=72327 (1296755 weighted); total 6985593 weighted tokens, no price date

VERDICT: PASS
