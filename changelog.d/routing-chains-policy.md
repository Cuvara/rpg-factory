### Changed

- **Delivery policy.** `skills/delivery/references/delivery.md` section 10 states step routing: the "Which model"
  table maps each role to a step, the agent comes from that step's chain (preferring the agent `agent_routing` names),
  and review and QA avoid the implementer's family. "Model choice" covers the routes and their scope, the personal
  override and the dev-flow routing file, fix rounds (`fix-1`, then `fix-2`, then BLOCKED for the run lead), the lead
  context handoff at `handoff_at` and cost; the detail lives in `docs/pipeline-cli.md`. Profiles are no longer named
  as the model source there, in `skills/factory-core/references/parallel-work.md` or in `scripts/README.md`.
