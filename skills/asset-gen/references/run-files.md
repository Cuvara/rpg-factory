# Asset-gen run files

Detail for `skills/asset-gen/SKILL.md`: who writes each file of a run directory, and the `finalize` options that
change outputs. `assetgen.py` is `python3 ${CLAUDE_PLUGIN_ROOT}/scripts/assetgen/assetgen.py` (its docstring documents
every verb); `<run>` is the run directory and `<A>` the authoring repo root.

## Generated & protected paths

- `<run>/spec.json`, `workflow.json`, `workflow.ui.json`, `references/anchor-*.png`, `outputs-raw/` (`pixelgrid/`), `outputs-rejected/`, `sheets/`, `raw/`, `previews/`, `defringe.json`, `pixelgrid.json`, `sheet.json`, `discards.json`, `finalize.json`, `qa.json`, `review/*.png` (tile and composite previews), `run.md`: `assetgen.py`.
- `<run>/review-prompt.json`, `review-image.json`: the reviewer's (`-o` of the printed command); `review-image-claude.json`, `fetch.json`: yours.
- `<run>/outputs/*.png`: comfy-mcp `fetch_outputs`, then only `finalize` or `discard` (filter to `previews/`, slice, fit, defringe, pixel-grid, embed); the SHA-256 after it is the record.
- `approvals/AGEN-<run_id>/`: `approve-record` after a person's explicit yes in chat (quoted); the run lead then makes the SSH-signed commit with the person's key.
- `assetgen/styles/<style-id>/anchors/`: `promote-anchor` writes `proposed`; only a person sets `active`,
  `approved_by`, `approved_on`. `rejections/`: `reject`, on a person's word.

## Finalize options

- **Discard:** `assetgen.py discard --run <run> --output N|name --reason TEXT` moves one output to `outputs-rejected/` (never overwrites or deletes), appends `discards.json` and names the stale records (`qa.json`, image reviews: re-run them); it refuses an approved `run.md`, a blank reason and the last output. After a QA FAIL, `finalize --discard-qa-fail` discards the outputs with an output-specific FAIL row and grades the rest again (all failing: nothing discarded). `manifest` records `spec.trace.discarded` and a `- Discarded:` body line, `gen-run-outputs` checks them. `budget` counts `outputs/*.png` only, so a discard frees a slot: never discard to make room.
- **Pixel grid** (pixel-art style or purpose): `finalize --pixel-grid [--max-colors N]` (2..256, default 16; a structured style palette wins) detects the grid, downsamples to one pixel per cell, binarizes alpha and limits colours; originals in `outputs-raw/pixelgrid/`, record `pixelgrid.json`, QA row `png-pixel-grid` (no grid found: WARN, output untouched); 8-bit PNGs only (others skipped untouched with the reason); `png-size` grades a gridded output at its recorded source size.
- **Sheet:** `finalize --rows R --cols C` (or `slice --run <run> --rows R --cols C`) slices every output as one sheet at content gutters into `outputs/<stem>-r<R>c<C>.png`; the sheet moves to `sheets/`, `sheet.json` records hashes and boxes. All-or-nothing (a wrong cell count is a FAIL row and writes nothing); a sliced sheet counts as one generation for `budget`; `manifest` adds a `- Sheet:` body line.
