### Added

- Add a project-local Unity C# compile fallback with manifest-aware package reference resolution and a registered
  extended client check.

### Fixed

- Resolve git package content-fingerprint caches through the selected project's locked-URL metadata, rejecting
  stale mappings, foreign projects and identity mismatches while retaining older commit-prefix caches.
- Resolve Unity 6 builtin and registry packages through the same validated project-local mapping, including builtin
  plugins extracted to PackageCache and suffixless engine modules. Index one current root per package, reject
  mismatched mappings without falling back to older Editor/cache copies, and keep removed packages unauthorized.
- Detect test folders relative to the project/package root and document define/importer limitations of the fallback.
- Use validated project-local Bee reference entries for PluginImporter DLL selection, including Editor BCL targeting
  packs, while ignoring all other response arguments and excluding unselected native/platform variants. Reject stale
  removed-package references, foreign metadata/references and ambiguous selections; defer irrelevant duplicate DLLs
  until reference selection so imported managed variants can be resolved safely.
