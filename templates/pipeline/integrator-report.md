<PASS | BLOCKED>: <PR URL>, CI <green | red: failing check> | <failing suite or blocker>

# Run report - <plan id> / <repo> (integration)

Candidate SHA: <sha>   (`git rev-parse HEAD` in the QA tree: <sha> - equal | NOT_INDEPENDENT)
QA agent: <claude | codex>   Implementers: <task: agent, ...>
Tree: <worktree path | main checkout (no-worktree repo)>

## Acceptance criteria
| Task | Criterion | State | Evidence |
|---|---|---|---|
| <id> | <criterion from the plan> | PASS / FAIL / NOT_RUN | <test name, command output line, file:line> |

## Checks
Copy the `run-checks.py --repo <key> --paths ...` table (fast tier, plus extended or external when the plan names
them). Counts, never "tests pass". A Unity test run states when it held the `unity-test` resource.
| Tier | Check | State | Evidence |
|---|---|---|---|

## Regressions
- Suites outside the owned paths that ran, with counts: <...> | none run - <reason>

Failing at base: <check (FAIL_AT_BASE) - reason, ...> | none
Fixed: <listed known_failing check that now passes> | none

## Edge and failure cases
- <case> - <how it was exercised> - <result>

## NOT_RUN
- <check> - `<exact command>` - <reason (tool missing, resource held, external)>

## Findings
- <path:line> <severity> <problem> <expected fix> | none

## Gate
Command: `<pipeline> gate <plan>`   Result: <READY | NOT READY>
- Blockers: <blocker line from the gate output, ...> | none
- Commands the gate printed: <git push / gh pr create commands> | not printed - <reason>

## PR
- URL: <https://github.com/<owner>/<repo>/pull/<n> | not opened - <deliver value or reason>>
- Title: <PR title>
- Base: <base branch>   Head: <topic branch>

## CI
Command: `gh pr checks <pr> --watch`
| Check | State | Link |
|---|---|---|
| <check name> | pass / fail / cancelled / skipped | <url> |

Final state: <green | red - <failing check> | not run - <reason>>

## Cost
- Sessions: <n> (<task leads, verify sessions, integrator>)
- Models: <model per step, ...>
- Tokens: <input / output per session or total> | not recorded

VERDICT: <PASS | FAIL | NOT_RUN | BLOCKED>
