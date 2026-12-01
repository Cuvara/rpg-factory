### Fixed

- **Release notes.** The short release body's pointer line from `scripts/release-check.py --notes` no longer says a
  section of 120001-125000 characters is over GitHub's 125000-character release body limit: such a section is over
  the 120000-character budget only, and the pointer now says so. A section over 125000 characters keeps the old
  wording. `tests/release-check.test.sh` covers that range and the case of a section with no `### ` heading whose
  summary alone exceeds the budget (the summary is cut and the body stays within it).
