### Added

- Add a project-local Unity C# compile fallback with manifest-aware package reference resolution and a registered
  extended client check.

### Fixed

- Resolve git package content-fingerprint caches through the selected project's locked-URL metadata, rejecting
  stale mappings, foreign projects and identity mismatches while retaining older commit-prefix caches.
- Detect test folders relative to the project/package root and document define/importer limitations of the fallback.
