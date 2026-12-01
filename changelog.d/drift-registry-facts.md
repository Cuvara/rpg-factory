### Fixed

- **Registry.** Eight client facts were stale after the client moved to Unity 6000.6.7f1: `unity-editor-version`,
  `entities-version`, `burst-version`, `collections-version`, `unity-physics-version`, `vcontainer-version`,
  `unitask-version` and `perf-testing-version` now hold the values their probes print against the client's `develop`,
  and the Entities and Collections notes no longer name the old 1.x and 2.x version lines.
