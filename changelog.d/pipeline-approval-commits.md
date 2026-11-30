### Fixed
- Treat signed, status-only gen-run approval commits with matching approval records as gate steps: they keep task reviews and task QA current and do not leave approval records outside task ownership. Integration QA still reruns at the approval HEAD to grade the signed approval.
