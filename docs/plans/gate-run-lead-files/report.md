PASS: https://github.com/Cuvara/rpg-factory/pull/189, CI green (28 checks pass, ci-ok pass, run 51756312850 at d5174b54)

# Run report - gate-run-lead-files / plugin (integration)

Candidate SHA: cee175d5e8288ed34b51b8c30e8c3b7d46f046ea   (`git rev-parse HEAD` in the QA tree: cee175d5e8288ed34b51b8c30e8c3b7d46f046ea - equal)
QA agent: claude   Implementers: gate-run-lead-files: claude
Tree: integration checkout plugin-gate-run-lead-files (branch fix/pipeline/gate-run-lead-files)

## Acceptance criteria
| Task | Criterion | State | Evidence |
|---|---|---|---|
| gate-run-lead-files | A commit that changes only run lead files never makes a task review or QA STALE in gate or status; a NOTE names each kept verdict | PASS | scripts/factory-pipeline.py uncovered_changes / lead_files_note, used by gate (QA and review branches) and task_status; tests/pipeline.test.sh cases serial-run-lead and gate-runlead (1); task QA PASS@c896370355; `status` at cee175d5 shows no STALE after the plan.json commit |
| gate-run-lead-files | Any other owned-path change, or a git error, still makes the verdict STALE; regression cases cover both and status agrees with gate | PASS | _uncovered_changes returns (files, failed); uncovered_changes drops nothing when failed; cases serial-run-lead (2), run-lead-git-error (diff failure, non-ancestor SHA), gate-runlead (2) with status assertions |
| gate-run-lead-files | docs/pipeline-cli.md describes the rule; changelog.d fragment added; tests/pipeline.test.sh passes | PASS | docs/pipeline-cli.md gate and status sections; changelog.d/gate-run-lead-files.md; `python3 -B scripts/changelog.py check`: 11 fragment(s), 0 problem(s); tests/pipeline.test.sh in task QA PASS@c896370355 (cee175d5 changes only the plan file since) |

## Checks
| Tier | Check | State | Evidence |
|---|---|---|---|
| integration | `tests/run-all.sh --workspace-only --base main` | PASS (3 FAIL_AT_BASE) | exit 1: 19 checks, 5 passed, 3 failed, 11 skipped (not affected), 343 s, -j 1 |
| integration | registry paths exist in workspace | FAIL_AT_BASE | `uitoolkit.runtime: missing path UIToolkit/Documentation~/HYBRID-DATA-BINDING.md` (1 problem) |
| integration | registry facts re-probed in the repos | FAIL_AT_BASE | 40 run, 39 passed, 1 failed: `migrator-tests-count: registry says '15', repo says '16'` |
| integration | skill line citations point at their symbols (integration branches) | FAIL_AT_BASE | 467 citations checked, 44 problems, 24 moved (server, client, netcode, uitoolkit drift) |
| integration | orca commands cited in parallel-work.md exist in orca --help | PASS | |
| integration | routing properties over real history | PASS | |
| integration | routing + history replay | PASS | |
| integration | claude plugin validate --strict . (marketplace) | PASS | |
| integration | claude plugin validate --strict .claude-plugin/plugin.json | PASS | |
| extra | `python3 -B scripts/changelog.py check` | PASS | 11 fragment(s), 0 problem(s), exit 0 |

## Regressions
- none run beyond the tier command: task suites (tests/pipeline.test.sh) were graded by task QA PASS@c896370355.

Failing at base: registry paths exist in workspace, registry facts re-probed, skill line citations - all three read only registry/, registry.json and skills/ citation files, which are byte-identical between main and cee175d5 (`git diff --quiet main...HEAD -- registry/ registry.json <cited skill dirs>` exit 0; the only skills/ change is prose in skills/delivery/references/delivery.md with no path:line citation). They are workspace drift of the product repos, not caused by this change.
Fixed: none

## Edge and failure cases
- Plan edit after task verdicts - cee175d5 changes docs/plans/gate-run-lead-files/plan.json after task QA at c896370355 - `status` keeps review and QA PASS, no STALE.
- Git error fail safe - covered by tests/pipeline.test.sh case run-lead-git-error (mocked diff failure, non-ancestor SHA) - in task QA PASS.

## NOT_RUN
- none

## Findings
- skills/delivery/references/delivery.md:153 nit: the rule lists the plan file, report.md and backlog.md but not docs/plans/backlog.md, which run_lead_files and docs/pipeline-cli.md include; add it in a follow-up.
- Workspace drift (pre-existing, outside this plan): fix citations (`python3 -B scripts/checks/skill-citations.py --fix` plus manual drift fixes), refresh fact migrator-tests-count to 16, fix or remove registry path UIToolkit/Documentation~/HYBRID-DATA-BINDING.md. Accepted by the run lead as FAIL_AT_BASE (decision 2026-12-25, as in plan factory-fixes-1225b msg_c5ab134d1a19); tracked in docs/plans/backlog.md.

Integration QA: PASS (3 FAIL_AT_BASE). Run lead decision 2026-12-25: the three failing workspace checks (registry
paths, registry facts, skill citations) are pre-existing product-repo drift; their inputs are byte-identical between
main and cee175d5, so the run lead accepts them as FAIL_AT_BASE, as in plan factory-fixes-1225b. The run was not
repeated at cee175d5 (HEAD unchanged). Follow-ups: backlog topics workspace-drift-1225 and
delivery-run-lead-files-backlog.

## Gate
Command: `factory-pipeline.py gate docs/plans/gate-run-lead-files/plan.json`   Result: READY (Gate: READY_FOR_PR, exit 0)
- Blockers: none (NOTEs: SAME_MODEL review and verify, codex unavailable)
- Commands the gate printed: `git push -u origin fix/pipeline/gate-run-lead-files`; `gh pr create --base main --head fix/pipeline/gate-run-lead-files --title 'fix(pipeline): run lead files never make a task review or QA STALE' --body-file <final report.md>`; `gh pr checks <pr> --watch`

## PR
- URL: https://github.com/Cuvara/rpg-factory/pull/189
- Title: fix(pipeline): run lead files never make a task review or QA STALE
- Base: main   Head: fix/pipeline/gate-run-lead-files

## CI
Command: `gh pr checks <pr> --watch`
| Check | State | Link |
|---|---|---|
| ci-ok | pass | https://github.com/Cuvara/rpg-factory/actions/runs/51756312850/job/160003127891 |
| inline checks (ubuntu-24.04) | pass | https://github.com/Cuvara/rpg-factory/actions/runs/51756312850/job/160000875161 |
| inline checks (windows-2025) | pass | https://github.com/Cuvara/rpg-factory/actions/runs/51756312850/job/160000875222 |
| plan | pass | https://github.com/Cuvara/rpg-factory/actions/runs/51756312850/job/160000789764 |
| suite scripts/check-registry.sh (ubuntu-24.04) | pass | https://github.com/Cuvara/rpg-factory/actions/runs/51756312850/job/160000875765 |
| suite scripts/checks/english-only.py (ubuntu-24.04) | pass | https://github.com/Cuvara/rpg-factory/actions/runs/51756312850/job/160000875949 |
| suite scripts/checks/portable-paths.py (ubuntu-24.04) | pass | https://github.com/Cuvara/rpg-factory/actions/runs/51756312850/job/160000875868 |
| suite scripts/checks/skill-citations.py (ubuntu-24.04) | pass | https://github.com/Cuvara/rpg-factory/actions/runs/51756312850/job/160000875933 |
| suite scripts/checks/workspace-readers.sh (ubuntu-24.04) | pass | https://github.com/Cuvara/rpg-factory/actions/runs/51756312850/job/160000875862 |
| suite tests/affected.test.sh (ubuntu-24.04) | pass | https://github.com/Cuvara/rpg-factory/actions/runs/51756312850/job/160000875865 |
| suite tests/changelog.test.sh (ubuntu-24.04) | pass | https://github.com/Cuvara/rpg-factory/actions/runs/51756312850/job/160000875834 |
| suite tests/commands.test.sh (ubuntu-24.04) | pass | https://github.com/Cuvara/rpg-factory/actions/runs/51756312850/job/160000875796 |
| suite tests/delivery-generic.test.sh (ubuntu-24.04) | pass | https://github.com/Cuvara/rpg-factory/actions/runs/51756312850/job/160000875904 |
| suite tests/facts.test.sh (ubuntu-24.04) | pass | https://github.com/Cuvara/rpg-factory/actions/runs/51756312850/job/160000876049 |
| suite tests/file-guard.test.sh (ubuntu-24.04) | pass | https://github.com/Cuvara/rpg-factory/actions/runs/51756312850/job/160000875833 |
| suite tests/file-guard.test.sh (windows-2025) | pass | https://github.com/Cuvara/rpg-factory/actions/runs/51756312850/job/160000875825 |
| suite tests/git-guard.test.sh (ubuntu-24.04) | pass | https://github.com/Cuvara/rpg-factory/actions/runs/51756312850/job/160000875840 |
| suite tests/git-guard.test.sh (windows-2025) | pass | https://github.com/Cuvara/rpg-factory/actions/runs/51756312850/job/160000875875 |
| suite tests/new-skill.test.sh (ubuntu-24.04) | pass | https://github.com/Cuvara/rpg-factory/actions/runs/51756312850/job/160000875872 |
| suite tests/new-skill.test.sh (windows-2025) | pass | https://github.com/Cuvara/rpg-factory/actions/runs/51756312850/job/160000875932 |
| suite tests/orca-commands.test.sh (ubuntu-24.04) | pass | https://github.com/Cuvara/rpg-factory/actions/runs/51756312850/job/160000876063 |
| suite tests/parallel-policy.test.sh (ubuntu-24.04) | pass | https://github.com/Cuvara/rpg-factory/actions/runs/51756312850/job/160000875913 |
| suite tests/pipeline.test.sh (ubuntu-24.04) | pass | https://github.com/Cuvara/rpg-factory/actions/runs/51756312850/job/160000875902 |
| suite tests/portable-paths.test.sh (ubuntu-24.04) | pass | https://github.com/Cuvara/rpg-factory/actions/runs/51756312850/job/160000875923 |
| suite tests/routing-golden.test.sh (ubuntu-24.04) | pass | https://github.com/Cuvara/rpg-factory/actions/runs/51756312850/job/160000875885 |
| suite tests/routing-properties.test.py (ubuntu-24.04) | pass | https://github.com/Cuvara/rpg-factory/actions/runs/51756312850/job/160000875964 |
| suite tests/routing.test.sh (ubuntu-24.04) | pass | https://github.com/Cuvara/rpg-factory/actions/runs/51756312850/job/160000876043 |
| suite tests/skills-lint.sh (ubuntu-24.04) | pass | https://github.com/Cuvara/rpg-factory/actions/runs/51756312850/job/160000875752 |

Final state: green - 28 of 28 checks pass, ci-ok pass (run 51756312850, report commit d5174b54)

## Cost
- Sessions: task lead, verify sessions, 2 integrator sessions (first one stopped at BLOCKED on the drift)
- Models: claude-opus-5-5 for all steps (codex unavailable)
- Tokens: not recorded

VERDICT: PASS

🤖 Generated with [Claude Code](https://claude.com/claude-code)
