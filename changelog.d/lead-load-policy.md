### Changed

- **Delivery policy.** Each plan has its own run lead that keeps only decisions and state; task leads decide inside
  their owned paths, integrate their own branch after verify PASS and report in one line (`report --send`).
- **Integration.** One fresh integrator session runs integration QA, the gate, the run report, the PR and the CI watch,
  so the run lead no longer merges task branches or watches CI.
