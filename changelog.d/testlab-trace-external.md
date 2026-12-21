### Fixed

- **Testlab external snapshot traces.** Fetch all three trace files from tmpfs with `docker exec ... cat`, and fail clearly when the main file is missing instead of relying on `docker cp` (#178).
- **Testlab consistent final trace fetch.** The final snapshot trace fetch waits for quiet writers: the writer counters and the trace file sizes in place must be unchanged across at least one 250 ms flush interval (at most 8 polls) before the copy, and are read again after it. A copy during which they moved is repeated after a new quiet phase (3 copies at most); a last copy that is still not stable grades the run INCONCLUSIVE and names the rows each writer added across it (`rows_moved_during_copy`). Each file is still checked against the counters (`tail_check`: complete rows, complete last line), and rows missing at the end are counted in provenance (`rows_missing_tail`) and grade the run INCONCLUSIVE.
- **Testlab docker targets.** Every docker command that acts on one container (exec, stop, inspect, rm, restart, stats, in `stack.py`, `runner.py`, `provenance.py` and `netem.py`) addresses the container ID resolved from the compose project and service labels (`rpg-mmo-scratch` and `gameserver-dotnet`, `redis` or `gateway`), never a name. Exactly one container must match: none or two refuse the action, so a same-prefix container outside the scratch project is never touched.

### Changed

- **Testlab external stack.** Select a bind-mounted trace store for estimates above the 8 MiB budget of the 16 MiB tmpfs so traced S09 runs retain their rows, and record writer drop counters in provenance, read from a final `/status` after the fetch (#179). The bind-store recreate keeps the TLS overlay when the stack sets `TLS_DIR`.
