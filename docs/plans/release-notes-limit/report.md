# Run report: release-notes-limit

Tier S plan, one task, on branch `release-notes-limit` (base `main` `5a9e1eb`, the merge of the 1.10.0 release PR
#166). Owner request (2026-12-01): releasing 1.10.0, `scripts/release-check.py --verify-tag --notes` produced a
135379-character body and `gh release create` failed with HTTP 422 (maximum 125000); the run lead attached the full
notes by hand. This plan makes that the supported path.

## Summary

- `scripts/release-check.py --notes`: a section over `NOTES_BUDGET` (120000, below `GITHUB_BODY_LIMIT` 125000)
  prints a short body: the summary paragraph, then a pointer to the `[X.Y.Z]` section of `CHANGELOG.md` at the tag (a
  `github.com/<owner>/<repo>/blob/vX.Y.Z/CHANGELOG.md` link derived from an https or ssh origin, else the section
  named without a link) and to the attached full-notes file. A section that fits prints unchanged.
- `--notes-file PATH` writes the full section for `gh release create vX.Y.Z --verify-tag -F notes.md PATH`; a stderr
  line names the form printed. Exit codes and check lines are unchanged.
- `docs/releasing.md` step 7 has the long-case command; six new cases in `tests/release-check.test.sh`.

Mode: implement. Codex was down (owner): Claude Sonnet 5.5 implemented, Claude Opus 5.5 led and verified, so the
review is SAME_MODEL (fallback: codex unavailable), owner-approved.

## Sessions and verdicts

| Task | Implementer | Verify (review + QA) | Candidate | Tier run |
|---|---|---|---|---|
| notes-limit | claude-sonnet-5-5 high (2 subtasks: impl 4b68f1e, tests 2a43222) | claude-opus-5-5 high: review PASS, QA PASS | 2a43222 | `--affected --base main --within tests/release-check.test.sh -j 1`: 721 checks, 475 passed, 0 failed, 246 skipped |
| integration | - | run lead | b6c0baf | `--workspace-only --base main`: exit 6 (NOT_RUN, no check reached); `--workspace-only`: 24 checks, 19 passed, 5 failed, all 5 FAIL_AT_BASE |

Task lead: Orca Run `run_2fe0276bbaa6` (3 workers, all released); run lead Run `run_1a838f83079f`.

## Limitations

- Integration QA: five live-workspace checks fail at the base `5a9e1eb` the same way (same command on the main
  checkout: 24 checks, 19 passed, the same 5 failed), recorded as plan `known_failing`: the UnityVFX checkout is
  missing from the workspace (registry paths, three UnityVFX routing scenarios, factory-context), the client's
  Unity and package versions moved past the registry facts, and a unity-dots skill citation drifted upstream. None is
  touched by this plan.
- Open follow-ups (minor review notes): `docs/plans/backlog.md` "release-notes-limit-followups".

## Cost

| Session | Model | Weighted tokens |
|---|---|---|
| run lead | claude-opus-5-5 | 274896 |
| notes-limit (lead, verify) | claude-opus-5-5 | 909299 |
| notes-limit (implement) | claude-sonnet-5-5 | 492020 |
| total | | 1676214 (no price date; `cost` weights: in=1 cached=0.1 write=1.25 out=5) |
