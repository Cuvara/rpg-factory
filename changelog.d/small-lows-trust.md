### Added

- **Pipeline.** `factory-pipeline.py agents` reports whether Codex trusted the plugin's Codex hooks
  (`hooks/codex-hooks.json`) for each plan checkout that has them: one warning line
  `codex hooks: RECORDED|UNTRUSTED|UNKNOWN in <checkout>: <note>` after the availability table, and with `--json` the
  same rows in `codex.codex_hooks_trust` (under the codex entry, so every top-level value stays an agent). A Codex
  session in a checkout whose hooks it has not trusted stops at "Hooks need review"; the UNTRUSTED note names the
  events and the one-time trust step (or `agents --down codex` and dispatch on Claude). The check reads the
  `[hooks.state.'<key>']` tables of the Codex config only: it never writes the config, never prints a hash and never
  changes Codex availability; an unreadable config or hooks file reports UNKNOWN with the reason
  (`docs/codex.md` "Hooks trust prompt").

### Fixed

- **Pipeline.** `status` flags a test slot as `LEFT BY VERIFY` through a released Orca worker only when that worker is
  a verify dispatch (Orca task title `verify <plan>/<task>[/<subtask>]` from one read-only `task-list` per Run); an
  implement or fix worker released in the same checkout, or one whose title is unknown, no longer flags the slot.
- **Pipeline.** A plain `tier` whose `--base` has no merge-base with `HEAD` says so in the output
  (`changed lines: <n> (HEAD (merge-base <base> HEAD failed))`) instead of falling back to `HEAD` silently, and a
  `--base` starting with `-` reaches git after `--end-of-options`, never as an option.
- **Pipeline.** The `nudge` usage text says what the code does: `lastError` counts as no turn start only for a worker
  with no dispatch input record. The `tier_of` docstring names both callers that measure changed lines.
