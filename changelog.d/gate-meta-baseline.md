### Added

- **Pipeline baseline.** Record existing dirty files in a no-worktree repo before its first task verdict or report; the gate accepts them only while unchanged.

### Fixed

- **Pipeline gate.** Credit a Unity folder `.meta` file when its folder contains an owned change.
