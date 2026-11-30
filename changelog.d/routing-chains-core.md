### Changed

- **Pipeline model policy.** `pipeline.models` (registry and `skills/delivery/pipeline-defaults.json`) replaces
  `profiles` with `routes`: each step (`lead`, `planner`, `explore`, `mechanical`, `impl`, `impl-risk`, `ui-draft`,
  `qa`, `qa-risk`, `fix-1`, `fix-1-risk`, `fix-2`, `fix-2-risk`, `review`, `ui-review`) names a `use` and a `chain` of
  `{agent, model, effort}` entries, the first the default and the rest fallbacks, taken from the dev-flow routing
  sample. `scope` is widened to every model and effort the default routes use, and `check()` rejects a chain entry
  outside the scope, an unknown or missing step, an empty chain and an agent not in `pipeline.agents`; a policy that
  still carries `profiles` fails. `resolve(policy, agent, role)` stays as a thin wrapper over the routes, so current
  callers keep working. The personal override file (`$RPG_FACTORY_MODEL_POLICY`, else `<state>/model-policy.json`)
  may carry `routes`, `lead` and `prices` instead of `profiles`.

### Added

- **Pipeline model policy.** `scripts/lib/model_policy.py` gains `resolve_step(policy, step, available_agents,
  avoid=None, prefer=None)`: the first chain entry whose agent is available and in scope, with `avoid` (the
  implementer's family, for review and QA) falling back to `SAME_MODEL (fallback: <agent> unavailable)` when only that
  family is left, `prefer` picking that agent's first entry, and a `why` that names every skipped entry. One role ->
  step table (`step_for`) maps implement grades, QA, review, fix rounds 1 and 2 (risk variants for heavy), subagents,
  lead and planner to their step. `pipeline.models` also gains `lead.handoff_at` (200000), `prices` (empty: the owner
  fills point-in-time USD prices in a personal file) and `token_weights` for a model without a price.
- **Personal routing file.** `$RPG_FACTORY_ROUTING`, else `<state>/routing.json`, in the dev-flow routing format
  (`backend`, `lead.handoffAt`, `prices`, `efforts`, `steps`; `$comment` keys ignored) is translated into the model
  policy before the override file: `steps` replace routes, `efforts` narrow the scope per model, `backend` orca or cli
  sets the runner orca or agent. An unknown key, a model outside the registry scope or a bad effort fails with the
  file and key named. Tests: `tests/model-policy.test.py`.
