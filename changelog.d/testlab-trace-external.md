### Fixed

- **Testlab external snapshot traces.** Fetch all three trace files from tmpfs with `docker exec ... cat`, and fail clearly when the main file is missing instead of relying on `docker cp` (#178).
- **Testlab consistent final trace fetch.** The final snapshot trace fetch no longer copies live writers blindly: the writer counters are read after the copy, the copy is repeated until they stand still (3 attempts), and each file is checked against them (`tail_check`: complete rows, complete last line). Rows missing at the end are counted in provenance (`rows_missing_tail`) and grade the run INCONCLUSIVE.
- **Testlab compose project label check.** Before `docker stop`, the post-start mount `docker inspect` and the tmpfs `docker exec cat`, the lab verifies the game-server container's `com.docker.compose.project` label is `rpg-mmo-scratch` and refuses otherwise, so a same-prefix container outside the scratch project is never touched.

### Changed

- **Testlab external stack.** Select a bind-mounted trace store for estimates above the 8 MiB budget of the 16 MiB tmpfs so traced S09 runs retain their rows, and record writer drop counters in provenance, read from a final `/status` after the fetch (#179). The bind-store recreate keeps the TLS overlay when the stack sets `TLS_DIR`.
