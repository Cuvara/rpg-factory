# G5 Unity churn family (cells CAL, U0-U3)

The testlab side (prerequisite R1) of the G5 rendered-client churn pre-registration
(rpg-mmo-server `backend/docs/measurements/2026-12-21-g5-unity-churn-prereg.md`, sections 3-5 and 9).
That record is authoritative for the cell parameters; this file fixes how the testlab implements them.
The judge (R3, `loadtest/cmd/churnjudge`) and the client events `rejoin_state` / `pre_drop_state` (R2)
are not part of the testlab.

## Cells

| Scenario id | Cell | Mechanism | Clients | Cycle | Offsets | Drops per client | Offline | Duration |
|---|---|---|---|---|---|---|---|---|
| `G5CAL` | cal | `firewall_cut` | 1 (client 0) | 75 s | 0 | 3 | 12 s | 300 s |
| `G5U0` | u0 | `none` (control) | 3 | 75 s | 0 / 25 / 50 s | 10 (scheduled, not injected) | - | 900 s |
| `G5U1` | u1 | `firewall_cut` | 3 | 75 s | 0 / 25 / 50 s | 10 | 12 s | 900 s |
| `G5U2` | u2 | `leave_relaunch` | 3 | 90 s | 0 / 30 / 60 s | 10 | relaunch after 6 s | 1000 s |
| `G5U3` | u3 | `firewall_cut` | 3 | 90 s | 0 / 30 / 60 s | 5 | 25 s | 600 s |

Suite `g5-churn` runs them in the window order: `G5CAL`, `G5U0`, `G5U1`, `G5U2`, `G5U3`.
Every cell: map `map_01`, enemy AI with chase and attack on (no S17 override), server hold 30 s
(the default), `player_copies: true`, `repeat_cycle_s` unset (the expansion writes every drop).

## Scenario block `churn`

```json
"churn": {"cell": "u1", "mechanism": "firewall_cut", "clients": [0, 1, 2], "cycle_s": 75,
          "offsets_s": [0, 25, 50], "drops_per_client": 10, "connected_s": 15,
          "offline_s": 12, "engaged_s": 10, "relaunch_after_s": 6}
```

`lab/churn.py` expands it when the scenario loads (`scenarios.load` calls `churn.expand(sc)` before
`validate`; the expansion is idempotent, marked by `sc["_churn_expanded"]`):

- Drop *k* (1-based) of the client at position *j* in `clients`:
  `at_s = offsets_s[j] + (k - 1) * cycle_s + connected_s`.
  `end_s = at_s + offline_s` (`firewall_cut`), `at_s + relaunch_after_s` (`leave_relaunch`, the planned
  relaunch), `at_s` (`none`).
- Context: odd *k* `engaged`, even *k* `idle`. An engaged drop adds the action
  `{"kind": "cast_nearest_enemy", "t0": at_s - engaged_s, "t1": at_s, "interval_s": 1}` to that client's
  plan; an idle drop adds nothing. The control cell `none` gets the same casts, so U0 differs from U1
  only in the cut.
- `leave_relaunch` adds the one-shot action `{"kind": "quit", "t0": at_s}` (the client ends itself
  through `NetworkClient.Disconnect()`).
- Disruptions appended to `sc["disruptions"]`:
  `{"kind": "firewall_cut", "at_s", "client", "drop", "offline_s", "context"}` and
  `{"kind": "leave_relaunch", "at_s", "client", "drop", "relaunch_after_s", "context"}`. `none` adds no
  disruption.
- `sc["churn_schedule"]`: every drop of every mechanism, `{"client", "drop", "at_s", "end_s",
  "mechanism", "context"}`, sorted by `at_s`.
- Validation (`ScenarioError`): unknown mechanism; a client index outside `clients`; `offsets_s` length
  differs from `clients`; positive `cycle_s`, `connected_s`, `offline_s` (cut), `relaunch_after_s`
  (leave) and `engaged_s <= connected_s`; two clients' drop windows `[at_s, end_s]` overlap (cuts are
  staggered); a cut whose `end_s + 30 s hold + 10 s` is after `duration_s`; a leave whose
  `end_s + 40 s` is after `duration_s`.

## Player copies

With `player_copies: true` the harness copies the player build directory (`player_exe.parent`) to
`<runs_root>/players/p<i+1>/` for each client *i* (`churn.player_copies(exe, root, n)`), reusing a copy
whose hashes already match. It compares the sha256 of the `.exe` and of
`<stem>_Data/Managed/NDC.TestLab.dll` of every copy with the build's, and refuses the run
(`churn.ChurnError`) on any difference. Client *i* is launched from copy *i*, so one program path
names exactly one player. The result goes to `run.json` `player_copies`
(`[{"client", "exe", "exe_sha256", "testlab_sha256", "copied": bool}]`). A copy is deleted only when
its own hashes differ, and only under `<runs_root>/players/`.

`clients.register_active` records the exe per PID (`"exes": {"<pid>": "<exe>"}` beside the existing
`"exe"`), so `clean_orphans` only ends a PID whose image is that PID's own copy.

## Firewall cut (`lab/firewall.py`)

- Rule names: `g5unity-<cell_id>-p<i+1>-out` and `-in`, where `<cell_id>` is `<cell>-<UTC stamp>` in
  lower case (`u1-20261222t143015z`), validated against `^[a-z0-9-]+$`. The record cell id of the
  pre-registration is `g5u-<cell_id>`; both are in `run.json` `churn`.
- Cut: two `New-NetFirewallRule -DisplayName <name> -Program <copy exe> -Direction Outbound|Inbound
  -Action Block -Profile Any` (all protocols and ports), outbound first, in one PowerShell call; each
  prints `created=<name>` once it exists and `$ErrorActionPreference = 'Stop'` ends the call at the first
  failure, so the printed names are the rules that exist. The block is in place when that call returns:
  the cut record's `st` and each rule's creation time are taken then. If the second rule fails, the
  first is removed (rolled back) and the cut is recorded as failed; the record's `created` still names
  the rolled-back rule.
- Restore after `offline_s`: `Remove-NetFirewallRule -DisplayName <exact name>` for each rule, never a
  wildcard. A listing (`Get-NetFirewallRule`) may filter by prefix; removal always names one rule.
- Preflight (before any player starts): the harness runs elevated (the owner opens the elevated shell:
  human gate), the Windows Firewall service runs with every profile enabled (a block rule in a disabled
  profile does nothing) and no rule whose display name starts with `g5unity-` exists. Otherwise the run
  refuses.
  A cut cell on a host without the Windows firewall refuses too (outside `--dry-run`).
- Watchdog: a detached process (`python -m lab.firewall watchdog ...`) started after the preflight,
  which at `deadline_epoch` (`launch_epoch + 1.25 x (join_timeout_s + start_delay_s + duration_s +
  finish_grace_s) + 120 s`; the 1.25 margin covers this host's wall clock running up to 17 % fast against the
  monotonic clock the run is timed on; the inputs are in `run.json` `churn.watchdog.formula`)
  lists the rules with prefix `g5unity-<cell_id>` and removes each by exact name, also after a harness
  crash. It logs to `firewall/watchdog.ndjson`. It created no rule itself, so it tries the listing 3
  times, 2 s apart; a listing that keeps failing ends it `ok: false` ("rules unknown", exit 1).
  After a clean end of cell (every sweep removal ok, `remaining` empty) the runner stops it through the
  process handle it started (its recorded PID, never a process name), so it does not wake after the run
  and append to the finished run's evidence; otherwise it stays armed as the safety net. The outcome is
  in `run.json` `churn.watchdog_stop` and a `watchdog` line with `phase: stopped` in `rules.ndjson`.
- End of cell (the runner's `finally`): remove every remaining `g5unity-<cell_id>` rule by exact name,
  then list every `g5unity-` rule into `firewall/after.json` (`{"remaining": [...]}`, zero expected).
- Log `firewall/rules.ndjson`, one line per action: `{"event": "preflight"|"create"|"remove"|"list"|
  "watchdog", "name", "direction", "client", "program", "utc", "epoch", "ok", "error", "elapsed_s"}`.
  `program` is scrubbed of the user name (`C:\Users\<user>\...`); `elapsed_s` is set on `remove`.
- Backends: `PowerShellBackend` runs `powershell -NoProfile -NonInteractive -Command`;
  `DryRunBackend` keeps the rule table in memory and appends every script to `firewall/commands.ps1`.

Never used, by the pre-registration section 5: a kill or a process lookup by image name, a cut by
local UDP port, adapter, `netsh interface` or route changes, process suspension.

## Leave and relaunch

At a `leave_relaunch` drop the client quits by its own plan action. The runner waits for that
process to exit and relaunches the same device at `at_s + relaunch_after_s` from the same copy, with a
new plan file `client-<i>/plan-<launch>.json` that drops every action whose `t0` is at or before the
relaunch scenario time (a one-shot `quit` with a past `t0` would otherwise fire at once: the client
fires one-shots at the first frame with `t >= t0`). A process that has not exited 20 s after `at_s` is
recorded (`exited: false`), not killed, and not relaunched.

## Driver and evidence

`churn.ChurnDriver(schedule, *, cut, restore, relaunch, exited, clock)` owns the timing: the runner calls
`driver.tick(now_st)` from its loop; the callbacks do the work. A cut record's `st` is `clock()` (scenario
time) when the `cut` callback returned, `tick_st` the tick that started it. The same driver runs in
`--dry-run` with a virtual clock and fake callbacks. Records appended to `disruptions.ndjson`:

| kind | fields |
|---|---|
| `firewall_cut` | `client`, `drop`, `at_s`, `st`, `tick_st`, `mono`, `ok`, `rules`, `created`, `rolled_back`, `error`, `context` |
| `firewall_restore` | `client`, `drop`, `st`, `mono`, `ok`, `elapsed_s`, `error` |
| `leave_relaunch` | `client`, `drop`, `at_s`, `exit_st`, `exited`, `relaunch_st`, `relaunched`, `pid`, `context` |

## Checks (`lab/analyze.py`)

| check | grades |
|---|---|
| `churn_schedule` | every drop of `churn_schedule` has its record; the cut or leave happened within 1.0 s of `at_s` (validity 1; a cut on its `st`, when the block was in place); a cut was restored; a leave was relaunched and the relaunched process reached `in_world` (validity 4) |
| `firewall_clean` | every created rule was removed (`ok`), `firewall/after.json` `remaining` is empty, each rule's `elapsed_s` is at most `offline_s + 2.0` (the n-th create of a name pairs with the n-th cut whose `created` names it, so a rolled-back cut keeps its place); a missing log is FAIL for a cut cell |
| `cut_silence` | the dropped client received zero snapshots between `at_s + 1.0` and `at_s + offline_s` (validity 2) |
| `churn_observers` | outside its own drop windows (`[at_s, first snapshot after the rejoin]`) no client has a `session_closed` or `reconnect_attempt` event and no snapshot gap above `max_gap_ms` (250) (validity 6, and the control rule: an unplanned reconnect is FAIL) |

## Dry run

`testlab.py run <id> --dry-run` and `testlab.py suite g5-churn --dry-run` start no stack, no player
and no firewall command. Each cell writes `<runs_root>/dry-runs/<run_id>/`: `scenario.json`, the
per-client plans, `schedule.json`, `firewall/commands.ps1` and `firewall/rules.ndjson` from the
`DryRunBackend`, `disruptions.ndjson` from the driver on a virtual clock, and `dry-run.json`
(`{"cell", "scenario", "run_id", "mechanism", "drops", "cuts", "relaunches", "rules_created",
"rules_removed", "remaining", "ok", "problems", "churn", "dir"}`). A relaunch writes
`client-<i>/plan-<launch>.json`. The run prints one line per cell and each problem. Exit 0 only when every cell is `ok`
(every drop driven and on its schedule, every rule removed, none remaining, no end-of-cell sweep needed); else 1.
A scenario without a `churn` block runs through the same path and reports `cell: null`.

## Loopback hops

The Windows firewall does not filter loopback. When `gateway_host` or `nakama_host` is a loopback address
(SSH-forwarded hops in external stack mode), a cut leaves that hop open and silences only the KCP path to the game
server. `run.json` `churn.loopback` records the two flags and a note. It is evidence only, never a refusal.
