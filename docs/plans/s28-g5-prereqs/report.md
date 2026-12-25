PASS: PR pending, CI pending

# Run report - s28-g5-prereqs / plugin (integration)

Candidate SHA: 9ec89409947039a324f920a87bbd4b0444b10b50   (`git rev-parse HEAD` in the QA tree: 9ec89409947039a324f920a87bbd4b0444b10b50 - equal)
QA agent: claude   Implementers: r1-testlab-churn: see task records
Tree: ${RPG_FACTORY_WORKSPACE}/feat-measure-s28-g5-prereqs (integration checkout, branch feat/measure/s28-g5-prereqs)

## Acceptance criteria
| Task | Criterion | State | Evidence |
|---|---|---|---|
| r1-testlab-churn | churn family runs U0-U3 cells in dry-run | PASS | `python -B testlab/testlab.py --runs-root <temp> run <cell> --dry-run`, exit 0 for each: G5CAL 3 drops / 3 cuts; G5U0 30 drops / 0 cuts; G5U1 30 drops / 30 cuts; G5U2 30 drops / 30 relaunches; G5U3 15 drops / 15 cuts. Expected from testlab/docs/G5-CHURN.md "Cells" (3 clients x 10, 3 x 10, 3 x 5, 1 x 3): all equal |
| r1-testlab-churn | firewall cut uses explicit per-client rules, removed after | PASS | G5U1 dry run `firewall/rules.ndjson`: 20 create + 20 remove per client, each pair names only that client's copy (`players/p1`, `p2`, `p3`), rule names `g5unity-u1-<run>-p<n>-out/-in`, `New-NetFirewallRule -Program <copy> ... -Profile Any`; removals 12.0 s after creation (offline_s 12); `after.json` remaining `[]`. Rules created/removed: U1 60/60, U3 30/30, CAL 6/6, U0 and U2 0/0. No profile or global firewall change in `commands.ps1` (only a read-only preflight probe). |

## Checks
| Tier | Check | State | Evidence |
|---|---|---|---|
| integration | `tests/run-all.sh --workspace-only --base origin/main` | 4 PASS / 3 FAIL_AT_BASE | exit 1: 19 checks, 4 passed, 3 failed, 12 skipped (not affected by the change); wall 1200 s, -j 1; result record run-all/results/7535b2f494e94325/20261225T151716Z-1207955.json |
| extra | `python -B testlab/tests/test_churn.py` | PASS | Ran 31 tests, OK |
| extra | `python -B testlab/tests/test_churn_checks.py` | PASS | Ran 62 tests, OK |
| extra | `python -B testlab/tests/test_churn_runner.py` | PASS | Ran 22 tests, OK |
| extra | `python -B testlab/tests/test_firewall.py` | PASS | Ran 52 tests, OK |

Passed in the tier run: routing properties over real history (262 s), routing + history replay (507 s), claude plugin validate --strict . (marketplace), claude plugin validate --strict .claude-plugin/plugin.json.

## Regressions
- Workspace suites that ran: 4 passed (listed above), 3 FAIL_AT_BASE. No suite outside the owned paths regressed.

Failing at base (each reproduced by running the same check from a `git archive origin/main` export (03cea5b8) against the same workspace, with identical output; the change touches no `registry/` file and adds no line citation):
- registry paths exist in workspace (FAIL_AT_BASE) - `uitoolkit.runtime: missing path UIToolkit/Documentation~/HYBRID-DATA-BINDING.md`, 1 problem at base and at HEAD
- registry facts re-probed in the repos (FAIL_AT_BASE) - `migrator-tests-count: registry says '15', repo says '16'`; 40 run, 39 passed, 1 failed at base and at HEAD
- skill line citations point at their symbols (FAIL_AT_BASE) - 467 citations checked, 44 problems, 24 moved at base and at HEAD (upstream drift in server, client and UIToolkit)
Fixed: none

## Edge and failure cases
- Control cell U0 (mechanism none) - dry run - schedules 30 drops, injects no cut, creates no rule.
- Leave/relaunch cell U2 - dry run - 30 relaunches, no firewall rule.
- Failed create, failed rollback, failed listing, sweep of leftovers, watchdog after its deadline, watchdog stop by handle - unit tests in test_firewall.py (52 tests) - OK.
- Dry run writes only under the given `--runs-root` (a temp dir); `git status --short` in the checkout stays empty after all runs.

## NOT_RUN
- `tests/run-all.sh --affected --base origin/main --within <testlab suites> -j 1` - not run as the spec orders (full runs belong to integration QA); the four churn and firewall test files ran directly instead (above).
- Live cut cells (G5CAL, G5U1, G5U3) - need the owner's elevated shell and a stack (human gates load-run, multi-client); out of scope for this QA.

## Findings
- none (the three failures are pre-existing workspace drift, backlog material for a registry/citation refresh)

## Gate
Command: `factory-pipeline.py gate s28-g5-prereqs.plan.json`   Result: READY (Gate: READY_FOR_PR, exit 0)
- Blockers: none (a first run was NOT_READY on a stale untracked server report in the server integration tree; the run lead moved it out, the rerun was READY)
- Notes: every task SAME_MODEL (fallback: codex unavailable), single verify per subtask
- Commands the gate printed: `git push -u origin feat/measure/s28-g5-prereqs` and `gh pr create --head feat/measure/s28-g5-prereqs --title 'G5 Unity churn prerequisites R1-R4'` for the plugin and for rpg-mmo-server (the server leg has its own integrator)

## PR
- URL: pending
- Title: G5 Unity churn prerequisites R1-R4
- Base: main   Head: feat/measure/s28-g5-prereqs

## CI
Command: `gh pr checks <pr> --watch`
Final state: pending

## Cost
- Sessions: task lead, implementer and verify sessions for r1-testlab-churn, plus this integrator (plugin leg)
- Models: claude-opus-5-5 throughout (codex unavailable)
- Tokens: not recorded

VERDICT: PASS
