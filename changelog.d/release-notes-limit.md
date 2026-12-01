### Fixed

- **Release notes.** `scripts/release-check.py --notes` no longer prints a release body GitHub rejects: releasing
  1.10.0, the 135379-character `## [1.10.0]` section failed `gh release create` with HTTP 422 (maximum 125000). A
  section over `NOTES_BUDGET` (120000, below `GITHUB_BODY_LIMIT` 125000) now prints a short body: the summary
  paragraph and a pointer to the section of `CHANGELOG.md` at the tag (a github.com blob link when origin is GitHub)
  and to the attached full-notes file. The new `--notes-file PATH` writes the full section to the caller's path for
  `gh release create vX.Y.Z --verify-tag -F notes.md PATH`, and a stderr line says which form was printed. A section
  that fits prints unchanged; exit codes and check lines are unchanged. `docs/releasing.md` step 7 has the long case.
