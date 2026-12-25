### Added

- **Pipeline `sweep` verb.** `factory-pipeline.py sweep [--json] [--apply] [--remote] [--idle-minutes N]
  [--stale-hours H]` finds, machine-wide and without git or a per-plan `status` or `cleanup`, what is no longer in use:
  idle task-lead sessions of integrated tasks, run-lead sessions of plans whose PRs are all merged (with `--remote`),
  settled Orca workers that are not released, and stale `tail -f` followers, plus host memory and the memory and session
  count per plan. Each finding carries its evidence; an unreadable source is `NOT_AVAILABLE`, never a finding. Without
  `--apply` it changes nothing; `--apply` closes, releases or stops (by PID, after re-checking the process identity)
  only the proven findings. `--json` prints `rpg-factory.pipeline-sweep/1`. Also `/rpg-factory:pipeline sweep`, docs
  (`docs/pipeline-cli.md` "sweep", `delivery.md` section 8, `parallel-work.md`) and an operating lesson.
