### Fixed

- **Pipeline status.** In a no-worktree repo, a delta re-QA of earlier tasks at a later HEAD no longer leaves every later
  task of the serial chain with zero own commits (shown `pending` with review and QA PASS, and `dispatch --phase
  integrate` refusing with "task(s) not integrated"). A task's own range now starts at the newest predecessor QA PASS
  (current verdict and per-candidate records) that is a strict ancestor of the task's earliest own evidence (its review
  and QA records and its lead report). A task with no evidence of its own stays `pending`.
