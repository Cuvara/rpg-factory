### Added

- **Testlab external stack mode.** `--stack-mode external` (with `--stack-ssh`, `--stack-ssh-key`, `--stack-remote-dir`,
  `--stack-public-host`, `--stack-forward`, or `TESTLAB_STACK_*` environment variables) runs the scratch stack on a remote
  Linux host over SSH while the rendered players stay on this PC. Server stats, Redis keys, trace copy, restart and health
  probes run on the stack host; the default `local` mode is unchanged. The run record carries `stack_host` and a per-evidence
  `attribution` (client or server host); run records, reports and error messages redact the host, address and key path.
  Player logs (`players/*/player.log`) contain the dialled external gateway address unless
  `--stack-forward gateway,nakama` is used. Limitations: no native
  server, no netem (S18), and the S09 server-SHA check still reads the local `--server-repo`. See `testlab/README.md`
  "External stack".
- **Testlab preflight rows for an external stack.** P6 reads the remote scratch game server and gateway (running, not
  restarting, not unhealthy, up for 600 s or more, host `server`), and every preflight row now states its host. P3 accepts
  `--client-host-unmanaged REASON` (external only): when the client host has no Orca inventory the row is recorded
  NOT_APPLICABLE with the reason, never PASS. Both rows are documented in `testlab/docs/THRESHOLDS.md`.

### Fixed

- SSH forwards write diagnostics to a lab-owned file instead of an undrained pipe, so refused connections during a
  server restart cannot stall the forwards. Diagnostics are redacted after SSH exits; each start removes previous
  forward diagnostic files and retains the newest.
- External preflight distinguishes TCP and UDP listeners and scratch publications on the same port number.
- External stack reuse state includes a hashed SSH destination so settings from another host cannot be reused.
- A Windows path passed as the remote directory now explains how to disable Git Bash/MSYS path conversion.
- External preflight discovers every scratch port over SSH, checks TCP/UDP ownership per server row, and supports validated external-only `--stack-port NAME=PORT` / `stack_ports` overrides for undialled services, recorded numerically and included in the env hash.
