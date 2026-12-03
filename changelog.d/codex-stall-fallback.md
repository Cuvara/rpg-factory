### Fixed

- **Waiter.** `scripts/orca-wait.sh` reports a worker whose terminal changes only in an elapsed-time counter (Codex
  `Working (28m 38s • esc to interrupt)`, Claude `(5m 3s · ...)`) as frozen: timer and spinner are normalised before
  hashing the tail. It recognises Codex quota and usage-limit wording (curly apostrophe included) at once. The default
  frozen threshold is 10 minutes.

### Changed

- **Codex fallback policy.** A Codex worker with a quota, usage-limit, 401 or 429 line, or frozen for 10 minutes, is
  down at once: the task lead releases it, marks Codex down, redispatches the same step on Claude and records
  SAME_MODEL. The task lead keeps the waiter's worker poll on while Codex workers run (never `--stall-poll-ms 0`).
