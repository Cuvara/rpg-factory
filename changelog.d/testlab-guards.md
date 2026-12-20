### Changed

- testlab preflight P3: an `abandoned` or `failed` worker whose terminal is `retained` and whose liveness is `unverifiable` is now SETTLED when its `agentTerminalHandle` is absent from a complete live terminal inventory (`orca terminal list --json`, read in the same preflight) and no process of its worktree is live in `orca ps`. The row records the handle, inventory size and timestamp. An unavailable or incomplete inventory, a missing or malformed handle, a handle still listed or a live worktree process keeps the worker ACTIVE-UNVERIFIED (fail closed).

### Added

- testlab `--client-host-no-anydesk REASON` (`run`, `suite`, `sweep`, `preflight-soak`): on a client host without AnyDesk, P1 and P2 are NOT_APPLICABLE with `attested: true` and the reason, and the blind-log part of G5 does not fire (sample gaps still do). The lab refuses to start when an AnyDesk process, service or install path exists or the check cannot run.
