### Changed

- **Pipeline dispatch.** Every session `planner` and `dispatch` start (planner, task lead, implement, review, verify,
  task QA and integration QA) resolves through the step routes (`model_policy.resolve_step`) over the agents
  available now, replacing the profiles and `review_pairing` as the model source. Implement runs the grade's step
  (`mechanical`, `impl`, `impl-risk`) and prefers the planned implementer; review and verify run `review` and prefer
  an explicit reviewer; QA runs `qa` (`qa-risk` for heavy work, and for integration QA when a task of the repo is
  heavy). Review and QA avoid the implementer's family; when only that family is up the route is the same-model
  fallback `SAME_MODEL (fallback: <agent> unavailable)` and the reviewer record keeps it as before, so `verdict` and
  the gate handle SAME_MODEL unchanged. Each dispatch prints
  `model: <task> <role> -> <agent> <model> <effort> (step <step>: <why>)` with the skipped entries in the why;
  `status`, `validate` and `subplan validate` print the step routes too (`--json` model entries carry `step` and
  `why` and no longer the `role` key).
  `--agent`, `--model` and `--effort` stay explicit overrides inside the scope (an unavailable `--agent` is still
  dispatched, with a stderr warning). Docs: `docs/pipeline-cli.md`
  "Model routing".

### Added

- **Pipeline dispatch.** `dispatch --step <step>` sets the session's step (implement `mechanical`, `impl`,
  `impl-risk` or `ui-draft`, review and verify `review` or `ui-review`, qa `qa` or `qa-risk`; a step that does not fit
  the phase is exit 2), and the optional plan task field `step` (`ui-draft`: implement on `ui-draft`, review on
  `ui-review`; `ui-review`: review only) is its default.
- **Fix rounds.** `dispatch --phase implement` after one FAIL candidate of the task (a subtask: its own plus the
  task's) runs step `fix-1`, after two `fix-2` (heavy: `fix-1-risk`, `fix-2-risk`), and after a third FAIL with no later
  PASS refuses with exit 1 `BLOCKED: task <id> has <n> FAIL verdicts (two fix rounds spent): report to the run lead`,
  dispatching and recording nothing (a later PASS keeps it at `fix-2`). `--fix-round N` (0-2) overrides the count.
  `status` shows the same BLOCKED note with no next command, for a task and for a subtask with verdict records.
  Docs: `docs/pipeline-cli.md` "Fix rounds".
- **Routing verb.** `factory-pipeline.py routing check [--file F]` validates the registry routes plus the personal
  routing and override files, or one dev-flow routing file over the registry (exit 0 `routing: OK`, exit 1 with one
  `routing: ERROR` line per problem); `routing show [--plan P] [--file F]` prints each agent's availability and each
  step's resolved entry with the skipped entries. Docs: `docs/pipeline-cli.md` "routing".
