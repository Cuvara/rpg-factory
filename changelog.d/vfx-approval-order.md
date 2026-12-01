### Added

- **VFX approval.** `approval.py repin FILE...` rewrites the upstream revisions of an artifact to the current blob of each upstream id, so downstream pins follow an approved upstream. Every edited text is computed before the first write, so a refusal on any FILE writes nothing; a document that pins an upstream named earlier in the same call is pinned to that upstream's edited blob. It indexes and rewrites `.md` documents with `---json` front matter only.

### Changed

- **VFX docs.** `production-loop.md` documents the top-down approval order (profile, directions, specs, assets; re-pin and a separate signed commit per level) and names the three owner gates `vfx-reference-approval`, `vfx-artifact-approval` and `vfx-visual-review`; the vfx domain architecture doc lists the same gates.

### Fixed

- **artifact-quality.** The lifecycle check grades transitions by the registry `artifact_lifecycles`: `review` to `approved` no longer FAILs as illegal.
- **artifact-quality.** The lifecycle check no longer WARNs `deprecated-state review -> proposed` for a kind whose registry lifecycle defines `review` (`artifact-lint.py` still does). The `proposed` requirements (acceptance criteria) still apply to a `review` artifact when the lifecycle defines no `review` requirements.
