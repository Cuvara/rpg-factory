### Changed

- **Pipeline.** A task marked tier XS may sit inside a multi-task plan, so a small prose follow-up found mid-run no
  longer needs a full task with its own task lead. `validate` accepts a task tier XS in a plan of any size when every
  owned path is prose and within `pipeline.tiers.XS` (no contract or generated path), and still refuses a non-prose or
  oversized one; a plan tier XS is still a one-task plan. The run lead edits and commits the task on the `topic`
  branch, dispatches the cross-model review, then runs the task tier command as lead QA (note
  `tier XS: lead ran task suites`), exactly as in the one-task form; `dispatch`, `status` and `gate` treat it the same
  way, and no dependent stacks on it. That lead QA replaces the integration QA only in a one-task plan; a multi-task
  plan still runs its integration QA (`skills/delivery/references/delivery.md` section 10 step 1 and the QA tiers
  table, `docs/pipeline-cli.md`).
