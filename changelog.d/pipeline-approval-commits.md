### Fixed
- Treat signed, status-only gen-run approval commits with matching approval records as gate steps: they keep task reviews and task QA current and do not leave approval records outside task ownership. Integration QA still reruns at the approval HEAD to grade the signed approval.

### Added
- Record durable subtask reports with `report --subtask` and recover a replacement task lead with `dispatch --phase lead --resume`: its spec includes the branch tip, previous lead report, latest five subtask reports, implementer records and uncommitted paths, with explicit preservation rules and carried-over verdicts and fix round.

### Changed
- Explain stale reviews of shared paths with the later dependent tasks whose commits touched each file and commands for a delta review at the integration HEAD; an integration-HEAD verdict clears the stale state.
