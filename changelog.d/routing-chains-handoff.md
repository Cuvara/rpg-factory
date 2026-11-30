### Added

- **Pipeline.** `factory-pipeline.py context [--cwd D] [--transcript F]` prints the context size of a session's last
  turn against `pipeline.models.lead.handoff_at` (`context: N tokens / handoff_at M`, `HANDOFF` at or over it,
  `UNKNOWN` with the reason without a usable transcript), read from the newest Claude Code transcript of the directory
  (`CLAUDE_CONFIG_DIR`, else the home `.claude`) or the newest Codex rollout whose recorded cwd matches (`CODEX_HOME`,
  else the home `.codex`); `status` and `orca-wait` end with the same `Context:` line for the run lead's checkout, and
  the task lead prompt hands off to a fresh lead session once it says HANDOFF, so a long lead no longer runs into its
  context limit unnoticed.
- **Pipeline.** `factory-pipeline.py cost <plan> [--json]` sums token usage per task and model over the transcripts of
  the plan's checkouts (the run lead's checkout and every task, child and integration worktree), in USD where
  `pipeline.models.prices` has the model and as weighted tokens by `token_weights` otherwise, labelled as such. Both
  verbs are read-only and never print message text (`scripts/lib/context_usage.py`; tests in `tests/pipeline.test.sh`
  case `context-cost` on synthetic transcripts under `tests/fixtures/context-usage/`).
