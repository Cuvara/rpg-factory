### Added

- **VFX approval.** `approval.py repin FILE...` rewrites the upstream revisions of an artifact to the current blob of each upstream id, so downstream pins follow an approved upstream.

### Changed

- **VFX docs.** `production-loop.md` documents the top-down approval order (profile, directions, specs, assets; re-pin and a separate signed commit per level) and names the three owner gates `vfx-reference-approval`, `vfx-artifact-approval` and `vfx-visual-review`; the vfx domain architecture doc lists the same gates.

### Fixed

- **artifact-quality.** The lifecycle check grades transitions by the registry `artifact_lifecycles`: `review` to `approved` no longer FAILs as illegal.
