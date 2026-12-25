### Fixed

- **Pipeline status.** In a no-worktree repo, a delta re-QA of earlier tasks at a later HEAD no longer leaves every later
  task of the serial chain with zero own commits (shown `pending` with review and QA PASS, and `dispatch --phase
  integrate` refusing with "task(s) not integrated"). A task's own range now starts at the newest predecessor QA PASS
  (current verdict and per-candidate records) that is a strict ancestor of the task's earliest own evidence (its review
  and QA records and its lead report). When that earliest evidence is only a lead report, a predecessor PASS at the same
  sha also counts, so a lead report made before the task's first commit does not make the predecessor's fix commit the
  task's own. A task with no evidence of its own stays `pending`.
