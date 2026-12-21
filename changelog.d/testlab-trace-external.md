### Fixed

- **Testlab external snapshot traces.** Fetch all three trace files from tmpfs with `docker exec ... cat`, and fail clearly when the main file is missing instead of relying on `docker cp` (#178).

### Changed

- **Testlab external stack.** Select a bind-mounted trace store for estimates above the 8 MiB budget of the 16 MiB tmpfs so traced S09 runs retain their rows, and record writer drop counters in provenance (#179).
