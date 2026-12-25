### Fixed

- pipeline: the run report path is per repo kind. A Unity package repo (root `package.json` with a `unity` field) keeps
  its run report and backlog under `Documentation~/plans/` (Unity ignores folders ending in `~`, so no `.meta` files are
  created); every other repo keeps `docs/plans/`. One helper (`run_report_path`) feeds the integrate spec (report draft,
  `git add` and commit, PR body, report record) and `run_lead_files()`, so the gate no longer reports
  `Documentation~/plans/<id>/report.md` as a stray change in a Unity package repo.
