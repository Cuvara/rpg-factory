### Fixed

- testlab preflight P3: read `orca orchestration worker-list` with `--full`. Orca 1.4.315 prints a concise view by default that has no `runId`, `workerState` or `projection`, so P3 failed closed on any run with workers.
