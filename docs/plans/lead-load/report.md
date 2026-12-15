PASS: PR and CI pending (filled after CI settles)

# Run report - lead-load / plugin (integration)

Candidate SHA: 5101d710e9ee14ecda03fe69862fa5c65467ef65   (`git rev-parse HEAD` in the QA tree: 5101d710e9ee14ecda03fe69862fa5c65467ef65 - equal)
QA agent: claude   Implementers: see docs/plans/lead-load.json
Tree: C:/Workspaces/UnityIndie/rpg-factory-lead-load (integration checkout, branch feat/core/lead-load)

## Acceptance criteria
| Task | Criterion | State | Evidence |
|---|---|---|---|
| integrate-verb | merge --no-ff under atomic mkdir lock, recorded | PASS (tree) | scripts/lib/pipeline_integrate.py os.mkdir lock, git merge --no-ff; behaviour covered by tests/pipeline.test.sh (task QA) |
| integrate-verb | precondition failures listed, exit 1, nothing merged | PASS (tree) | pipeline_integrate.py return 1 paths |
| integrate-verb | conflict aborts, topic unchanged, exit 3 | PASS (tree) | pipeline_integrate.py return 3 paths |
| integrate-verb | protected topic exit 2; busy --no-wait exit 4; stale lock taken over | PASS (tree) | pipeline_integrate.py return 2 / return 4 / stale retire |
| integrate-verb | tests/affected.py selects pipeline suites for pipeline_integrate.py | PASS (tree) | tests/affected.py |
| lead-policy | five policy markers in delivery.md, pinned by tests | PASS (tree) | delivery.md markers; tests/parallel-policy.test.sh |
| lead-policy | run lead no longer merges, runs integration QA, PR or CI watch | PASS (tree) | delivery.md section 1 run lead duties |
| lead-policy | delivery.md only copy (parallel-policy, skills-lint) | NOT_RUN here | not reached by --workspace-only; task QA and CI |
| integrator-phase | dispatch --phase integrate, model step integrate | PASS | tests/model-policy.test.py: 232 run, 232 passed, 0 failed |
| integrator-phase | report --send one line <= 200 chars | NOT_RUN here | pipeline suite; task QA and CI |
| integrator-phase | lead spec uses report --send and integrate | NOT_RUN here | pipeline suite; task QA and CI |
| integrator-phase | build-registry --check passes | PASS | "OK registry.json == build of 15 fragment(s) under registry/" |
| board | board / status --brief / dispatch --phase run-lead | NOT_RUN here | pipeline suite; task QA and CI |
| board | orca-wait.sh --brief one line per message | PASS | tests/orca-wait.test.sh: 82 checks, 82 passed, 0 failed |
| qa-env | routing-properties on Windows over server history incl. 8928e5c6 | PASS | tests/routing-properties.test.py exit 0: "7 repos, 0 violation(s)"; server 120 commits, 8928e5c6 is no. 7 of `git log --no-merges -120` |
| qa-env | orca-commands SKIP, not crash, on orca --help timeout | PASS | tests/orca-commands.test.sh: 11 checks, 11 passed, 0 failed (includes the timeout-branch case) |
| qa-env | skill-citations.py --strict exits 0 | PASS | exit 0, "467 line citation(s) checked ..., 0 problem(s)" |

## Checks
| Tier | Check | State | Evidence |
|---|---|---|---|
| integration | tests/run-all.sh --workspace-only --base main | 23/24 PASS, wire-parity FAIL (workspace state, accepted by the run lead) | "run-all: 24 checks, 23 passed, 1 failed, 0 skipped (0 not affected by the change)"; wall 1245s -j 1 |
| extra | tests/model-policy.test.py | PASS | 232 run, 232 passed, 0 failed |
| extra | tests/orca-wait.test.sh | PASS | 82 checks, 82 passed, 0 failed |
| extra | tests/routing-properties.test.py | PASS | 7 repos, 0 violation(s); 104 s |
| extra | scripts/checks/skill-citations.py --strict | PASS | exit 0, 0 problem(s) |
| extra | scripts/build-registry.py --check | PASS | OK |
| rerun | tests/orca-commands.test.sh (tier reused a recorded result for inputs 827165f51d9f) | PASS | 11 checks, 11 passed, 0 failed, 0 SKIP |

wire-parity detail: Netcode Wire.cs (local checkout 406a1b60, sha256 5d67a41f81db) differs from server Wire.cs (49b8da08, sha256 9a3383b780d9); protocol version 3 matches everywhere. Run lead decision 2: the local Netcode checkout is 11 commits behind origin/develop, where Wire.cs equals the server file; accepted as workspace state, not a branch failure. Netcode checkout not touched.

## Regressions
- None. The previous run's failures (orca-commands, routing-properties, skill citations) now pass.

Failing at base: wire-parity (workspace state, outside the branch)
Fixed: orca-commands, routing-properties, skill line citations (task qa-env)

## Edge and failure cases
- orca --help timeout - tests/orca-commands.test.sh synthetic timeout case - PASS (SKIP reported, no crash)
- Large commit file list on Windows - routing-properties over server commit 8928e5c6 - PASS (temp-file input)

## NOT_RUN
- pipeline, parallel-policy, skills-lint suites - not reached by `tests/run-all.sh --workspace-only --base main`; covered by task QA and CI.

## Findings
- none

Test slot: run-all-slots directory empty after the run (no slot held).

## Gate
Command: `factory-pipeline.py gate docs/plans/lead-load.json`   Result: READY (Gate: READY_FOR_PR, deliver: pr)
- Blockers: none (notes: six subtasks SAME_MODEL single verify)
- Commands the gate printed: `git push -u origin feat/core/lead-load`; `gh pr create --base main --head feat/core/lead-load --title '...' --body-file <report>`; `gh pr checks <pr> --watch`

## PR
- URL: pending
- Title: Unload the run lead: task-lead integration through a locked integrate verb, a short-lived integrator session for integration QA/gate/PR/CI, one-line report messages, one run lead per plan with a read-only board
- Base: main   Head: feat/core/lead-load

## CI
Command: `gh pr checks <pr> --watch`

Final state: pending

## Cost
- Sessions: 1 integrator (this rerun; the first integrator run was BLOCKED at 7b314cfb)
- Models: integrator claude-opus-5-5
- Tokens: not recorded

VERDICT: PASS
