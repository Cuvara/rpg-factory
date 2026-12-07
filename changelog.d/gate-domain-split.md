### Fixed

- **Pipeline gate.** The gate no longer reports `run-checks --status failed: --paths belong to more than one domain`
  for a repo whose tasks own paths of several routing domains (for example authoring `vfx/` and `assetgen/runs/`).
  It groups the task paths by the domain of their lead skills, calls `run-checks.py --status` once per domain with
  only that domain's paths, and merges the rows; a failure names the domain. A repo with one domain still makes one call.
