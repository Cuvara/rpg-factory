### Added

- **Pipeline.** `factory-pipeline.py dispatch <plan> --phase integrate` starts one integrator session for a repo once all its tasks are integrated (refused with exit 2, one line per missing task, before that). The session runs the integration QA, `gate`, commits `docs/plans/<plan>/report.md` under the integrate lock from the new `templates/pipeline/integrator-report.md`, pushes the topic and opens the PR with `deliver: pr`, watches CI, and records its report; on any failure it stops and reports BLOCKED. It runs on the new model step `integrate` (registry route, `pipeline-defaults.json`, same chain as `lead`), and `status` names it as the next step instead of the integration QA dispatch.
- **Pipeline.** `report` accepts `--task integration:<repo>` and `--task run-lead`, plus `--state PASS|FAIL|NOT_RUN|BLOCKED|INTEGRATED`, `--send` and `--to`. `--send` records first, then sends one status line of at most 200 characters (`<plan>/<task> <STATE> @<sha10>: <summary> (details: status)`) to the run lead's Orca Run, whose address `dispatch --report-to` stores in `report-to.json`; without Orca or an address it prints the command and exits 0, a failed send exits 1. `status` shows integration reports and the run lead report (text and `--json`).
- **Pipeline.** The task lead spec now uses `report ... --send` instead of a raw `orca orchestration send --body <report>`, tells the lead to run `integrate` after its verify PASS, and states the decision boundary (decide inside the owned paths; ask only for scope or plan changes, shared exclusive resources, human gates or a BLOCKED third FAIL).

### Fixed

- **Pipeline.** Integrator dispatch avoids a shared implementer family and records reports with an absolute path for child placement; plan validation reserves task IDs that would collide with run-lead or integration reports, including repos without tasks.
- **Pipeline.** `integrate` prints `integrate: merge failed: <git error> (<topic> unchanged)` and exits 5 when a merge fails without a conflict (for example a rejecting hook), instead of an empty CONFLICT with exit 3.
- **Pipeline.** An error while removing the integrate lock directory is now a warning and no longer turns a successful merge into exit 1.
- **Pipeline.** The integrate lock is keyed by the resolved integration checkout path, so two repo keys that alias one checkout share one lock.
