### Fixed

- **Pipeline gate.** A commit that changes only run lead files (the plan file, its `report.md` and the `backlog.md`
  beside it, `docs/plans/backlog.md`) no longer makes a task review or task QA STALE in `gate` or `status`, as it
  already did not for the integration QA. A NOTE names each kept verdict. A change to any other owned path, or a git
  error, still keeps the verdict STALE. `gate` and `status` share one helper.
