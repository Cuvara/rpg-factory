### Fixed

- **Pipeline cleanup.** `cleanup --after-merge` now compares the plan's task and topic branches with `origin/<base>`
  (the repo's base, `main` when unset) instead of a fixed `origin/main` that fell back to the local `main`, so a
  develop-based repo is no longer compared with the wrong branch. It first runs one `git fetch --quiet origin <base>`
  per repo, so a stale remote-tracking ref no longer reports merged branches as unmerged; a failed fetch is a KEPT
  note and the last fetched ref is used. The local base is the fallback only when `origin/<base>` does not exist, with
  a KEPT note. `board` still runs no network command. Messages say `not in origin/<base>` instead of `not in main`.
