### Fixed

- **Pipeline gate.** A repo whose work is already merged into `origin/<base>` now counts as done in `gate`, with a
  NOTE `<repo>: <topic> already merged into origin/<base> (<sha10>): done`, instead of blocking with
  `integration branch <topic> does not exist`, `<topic> is not checked out in any worktree` or STALE fast checks after
  a post-merge cleanup removed its integration worktree. It needs a current review PASS on every task of the repo
  whose sha is on `origin/<base>`, and a local topic (when present) merged too. An existing `origin/<topic>` must also
  be in `origin/<base>`, so a fresh or unmerged topic, or a pushed topic with a commit the base lacks, keeps its
  blockers. The gate reads the existing remote-tracking ref and does not fetch.
