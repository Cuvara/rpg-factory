### Added

- **Pipeline plan.** A plan-level `worktree_waivers` field (`[{repo, path, owner, date, reason}]`, at most one per repo)
  records the owner's decision that a no-worktree repo, such as the Unity client, uses one linked worktree. `validate`
  rejects an unknown repo, a repo that takes worktrees, a missing or empty field, a bad date and a duplicate repo. `gate`
  then prints `NOTE <repo>: worktree <path> waived by <owner> on <date>: <reason>` for that worktree instead of the
  `no-worktree repo has pipeline worktrees` blocker; any other pipeline worktree of the repo still blocks.
