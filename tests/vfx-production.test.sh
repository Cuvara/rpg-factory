#!/usr/bin/env bash
# VFX production helpers: the vfx-style profile schema and the capture mirror, scripts/vfx/vfx_style.py show and
# lint (every rule PASS, FAIL and NOT_AVAILABLE, exit codes 0, 1, 2, 3; fixtures and their table in
# tests/fixtures/vfx/lint/CASES.md), the VFX Graph text adapter scripts/adapters/vfx/vfxgraph.py, and that the
# scripts need no network and no Unity (no socket, no subprocess). Also approve-record for a vfx-asset
# (scripts/assetgen/approval.py): its record passes artifact-trace and completes vfx_plan.py step 7; those runs use git
# on a copy under $TMP, outside the no-subprocess sandbox.
set -uo pipefail
. "$(dirname "${BASH_SOURCE[0]}")/../scripts/lib/compat.sh"
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && { pwd -W 2>/dev/null || pwd; })"
TMP="$(mktemp_win)" || exit 1; [ -d "$TMP" ] || exit 1; trap 'rm -rf "$TMP"' EXIT
export TMPDIR="$TMP" RPG_FACTORY_STATE_DIR="$TMP/state" CLAUDE_PLUGIN_ROOT="$ROOT"
pass=0; fail=0
ok() { pass=$((pass + 1)); echo "PASS  $1"; }
no() { fail=$((fail + 1)); echo "FAIL  $1"; }

STYLE="$ROOT/scripts/vfx/vfx_style.py"
ADAPTER="$ROOT/scripts/adapters/vfx/vfxgraph.py"
FX="$ROOT/tests/fixtures/vfx"; L="$FX/lint"; PROFILE="$FX/style/profile.json"; PROFILE_MD="$FX/style/profile.md"
LOOP_PROFILE="$FX/style/loop-profile.json"; LUMA_PROFILE="$FX/style/luminance-profile.json"
V2_RULES="layer-count,value-structure,white-reserved,palette-values,brightness-area,budget-gpu-ms,budget-overdraw,tier-parity,golden-histogram"
RULES="recipe-schema,vfx-graph-version,timing-sum,timing-ratios,timing-loop,hdr-intensity,palette,texture-size,texture-flipbook-grid,texture-color-space,output-type,blend-mode,shader,budget-capacity,budget-systems,budget-texture-memory,budget-alive,capture-conditions,recipe-hash,spec-match,$V2_RULES"
NRULES=29
# the one-shot good recipe: every rule PASS except timing-loop (a loop recipe's row; NOT_AVAILABLE on a one-shot recipe)
ONESHOT_PASS="${RULES/timing-loop,/}"

# Every Python run of the scripts goes through a sitecustomize that makes any socket or subprocess use fail:
# a script that reaches the network or launches Unity (or any other program) errors instead of passing.
NONET="$TMP/nonet"; mkdir -p "$NONET"
cat > "$NONET/sitecustomize.py" <<'PY'
import socket, subprocess
def _blocked(*a, **k):
    raise RuntimeError("vfx-production suite: network and subprocess use are blocked")
socket.socket.connect = _blocked
socket.socket.connect_ex = _blocked
socket.create_connection = _blocked
socket.getaddrinfo = _blocked
subprocess.Popen.__init__ = _blocked
PY
export PYTHONPATH="$NONET"
py() { python3 -B "$@"; }

# Snapshot of everything the scripts could write into: the fixtures, the scripts' own folders and the state dir.
snapshot() {
  python3 -B - "$ROOT" "$RPG_FACTORY_STATE_DIR" <<'PY'
import hashlib, os, sys
root, state = sys.argv[1], sys.argv[2]
for top in (os.path.join(root, "tests", "fixtures", "vfx"), os.path.join(root, "scripts", "vfx"),
            os.path.join(root, "scripts", "adapters", "vfx"), os.path.join(root, "scripts", "lib"), state):
    for d, dirs, files in os.walk(top):
        dirs.sort()
        for n in sorted(files) + [x + "/" for x in dirs]:
            p = os.path.join(d, n.rstrip("/"))
            h = hashlib.sha256(open(p, "rb").read()).hexdigest() if os.path.isfile(p) else "dir"
            print(os.path.relpath(p, root).replace(os.sep, "/"), h)
PY
}
snapshot > "$TMP/before.txt"

# -- sandbox: the blocker is active
# (output captured first: under pipefail the probe's own non-zero exit would fail a `| grep -q` pipeline)
probe_net=$(py -c 'import socket; socket.create_connection(("127.0.0.1", 9))' 2>&1)
probe_sub=$(py -c 'import subprocess; subprocess.run(["git", "--version"])' 2>&1)
if [[ "$probe_net" == *"network and subprocess use are blocked"* && "$probe_sub" == *"network and subprocess use are blocked"* ]]; then
  ok "sandbox: socket and subprocess use fail in every script run"
else no "sandbox: the sitecustomize blocker is not active (PYTHONPATH=$NONET)"; fi
bad_imports=$(grep -nE '^\s*(import|from)\s+(socket|subprocess|urllib|http|requests|ssl|ftplib|asyncio)\b' \
  "$STYLE" "$ROOT/scripts/vfx/vfx_lint_rules.py" "$ADAPTER")
[ -z "$bad_imports" ] && ok "no network or subprocess module imported by vfx_style, vfx_lint_rules, vfxgraph" \
  || no "network or subprocess import: $bad_imports"

# -- schemas: the fixture profile validates against the vfx-style schema, the stats against the capture mirror
py - "$ROOT" <<'PY' > "$TMP/schema.txt" 2>&1
import importlib.util, json, re, sys
root = sys.argv[1]
spec = importlib.util.spec_from_file_location("artifact_lint", root + "/scripts/checks/artifact-lint.py")
al = importlib.util.module_from_spec(spec); spec.loader.exec_module(al)
try:
    import jsonschema
except ImportError:
    jsonschema = None
def load(p):
    t = open(p, encoding="utf-8").read()
    m = re.match(r"\A---json\s*\n(.*?)\n---", t, re.S)
    return json.loads(m.group(1) if m else t)
def errors(obj, schema_path):
    schema = json.load(open(schema_path, encoding="utf-8"))
    errs = al.schema_errors(obj, schema, schema)
    if jsonschema is not None:
        # The schemas carry a non-URL "$id" (for example "rpg-factory.vfx-critique/1"): the old RefResolver API
        # (Ubuntu system jsonschema) joins it into the base URI and fails on "#/$defs/..." refs. Validate a shallow
        # copy without "$id"; al.schema_errors above keeps the original.
        plain = {k: v for k, v in schema.items() if k != "$id"}
        errs += ["jsonschema: " + e.message for e in jsonschema.Draft202012Validator(plain).iter_errors(obj)]
    return errs
style = root + "/docs/schemas/kinds/vfx-style.schema.json"
capture = root + "/docs/schemas/vfx-capture.schema.json"
fx = root + "/tests/fixtures/vfx"
profile = load(fx + "/style/profile.json")
cases = [
    ("profile.json validates against vfx-style.schema.json", errors(profile, style) == []),
    ("profile.md spec validates against vfx-style.schema.json", errors(load(fx + "/style/profile.md")["spec"], style) == []),
    ("plan fixture vfx-style artifacts validate against vfx-style.schema.json",
     all(errors(load(fx + "/plan/%s/authoring/vfx/style/vfx-style.md" % c)["spec"], style) == [] for c in ("done", "style-only"))),
]
# Optional production rules preserve the existing profiles above and legacy critique records.
critique = root + "/docs/schemas/vfx-critique.schema.json"
cases.extend([
    ("legacy good critique validates without model or independence metadata",
     errors(load(fx + "/critique/good.critique.json"), critique) == []),
    ("critique accepts an E budget row and SAME_MODEL fresh-context metadata",
     errors(load(fx + "/critique/same-model-budget.critique.json"), critique) == []),
    ("critique rejects an unknown independence value",
     errors(load(fx + "/critique/bad-independence.critique.json"), critique) != []),
    ("style accepts structured saturation, colour shares, HDR order and timing relation",
     errors(load(fx + "/style/structured-profile.json"), style) == []),
    ("style rejects a string instead of a numeric 60 percent share",
     errors(load(fx + "/style/bad-colour-budget.json"), style) != []),
    ("style rejects reversed declared HDR band order",
     errors(load(fx + "/style/reversed-hdr-order.json"), style) != []),
    ("style template spec validates with the structured fields",
     errors(load(root + "/templates/vfx/vfx-style.md")["spec"], style) == []),
])
broken = load(fx + "/critique/same-model-budget.critique.json")
broken["independence"] = "CROSS_MODEL"
cases.append(("critique accepts CROSS_MODEL metadata", errors(broken, critique) == []))
broken["rows"][-1]["tier"] = "D"
cases.append(("critique retains D for legacy budget rows", errors(broken, critique) == []))
broken["grader_model"] = 42
cases.append(("critique rejects a non-string grader_model", errors(broken, critique) != []))
broken = load(fx + "/style/structured-profile.json")
broken["palette"]["elements"]["fire"]["color_budget"]["dominant"]["share"] = 70
cases.append(("style rejects numeric colour shares that break 60/30/10 and sum 100", errors(broken, style) != []))
broken = load(fx + "/style/structured-profile.json")
broken["palette"]["elements"]["fire"]["saturation_order"] = ["edge", "body", "core"]
cases.append(("style rejects reversed spatial saturation order", errors(broken, style) != []))
broken = load(fx + "/style/structured-profile.json")
broken["timing"]["max_dissipation_to_build_up_ratio"] = 1.1
cases.append(("style rejects a dissipation to build-up limit greater than one", errors(broken, style) != []))
broken = json.loads(json.dumps(profile)); del broken["budgets"]
cases.append(("vfx-style schema rejects a profile without budgets", errors(broken, style) != []))
broken = json.loads(json.dumps(profile)); broken["bogus"] = 1
cases.append(("vfx-style schema rejects an unknown top-level field", errors(broken, style) != []))
broken = json.loads(json.dumps(profile)); broken["palette"]["elements"]["fire"]["colors"]["ember_core"] = "orange"
cases.append(("vfx-style schema rejects a palette colour that is not #RRGGBB", errors(broken, style) != []))
broken = json.loads(json.dumps(profile)); broken["perf_budgets"]["windows"]["Ultra"] = {"max_gpu_ms_p95": 1}
cases.append(("vfx-style schema rejects a perf_budgets quality tier that is not High, Medium or Low", errors(broken, style) != []))
broken = json.loads(json.dumps(profile)); del broken["layer_count"]["ambient"]
cases.append(("vfx-style schema rejects a layer_count without every importance tier", errors(broken, style) != []))
broken = json.loads(json.dumps(profile)); broken["value_bands"][0]["max"] = 1.5
cases.append(("vfx-style schema rejects a value band above luminance 1", errors(broken, style) != []))
lite = json.loads(json.dumps(profile))
for k in ("layer_count", "value_structure", "white_reserved", "value_bands", "brightness_area", "perf_budgets", "golden"):
    del lite[k]
cases.append(("vfx-style schema accepts a profile without the optional capture v2 fields", errors(lite, style) == []))
broken = json.loads(json.dumps(profile)); broken["capture"]["camera"] = "client"
cases.append(("vfx-style schema accepts capture.camera client", errors(broken, style) == []))
broken = json.loads(json.dumps(profile)); broken["capture"]["camera"] = "top"
cases.append(("vfx-style schema rejects an unknown capture.camera", errors(broken, style) != []))
# Loop timing and the gradient ramp order (task loop-lint): style timing.loop and element ramp_order, spec loop, asset texture use/gradient
loop_profile = load(fx + "/style/loop-profile.json")
cases.append(("loop-profile.json (timing.loop with the rev 3 bands) validates against vfx-style.schema.json", errors(loop_profile, style) == []))
cases.append(("luminance-profile.json (an element with ramp_order luminance) validates against vfx-style.schema.json",
              errors(load(fx + "/style/luminance-profile.json"), style) == []))
cases.append(("bad-profile-ramp-order.style.json passes the vfx-style schema (only vfx_style.py grades the luma order)",
              errors(load(fx + "/lint/bad-profile-ramp-order.style.json"), style) == []))
broken = json.loads(json.dumps(loop_profile)); broken["timing"]["loop"]["phases"] = ["sustain", "onset", "fade-out"]
cases.append(("vfx-style schema rejects timing.loop phases in another order", errors(broken, style) != []))
broken = json.loads(json.dumps(loop_profile)); del broken["timing"]["loop"]["period_seconds"]
cases.append(("vfx-style schema rejects a timing.loop without period_seconds", errors(broken, style) != []))
broken = json.loads(json.dumps(loop_profile)); broken["timing"]["loop"]["bogus"] = 1
cases.append(("vfx-style schema rejects an unknown timing.loop field", errors(broken, style) != []))
broken = json.loads(json.dumps(loop_profile)); broken["palette"]["elements"]["fire"]["ramp_order"] = "random"
cases.append(("vfx-style schema rejects a ramp_order that is not over-life or luminance", errors(broken, style) != []))
spec_schema = root + "/docs/schemas/kinds/vfx-spec.schema.json"
loop_spec = load(fx + "/lint/good.vfx-spec.md")["spec"]
loop_spec["loop"] = {"onset_seconds": 0.4, "period_seconds": 2.0, "fade_out_seconds": 1.0, "steady_brightness": 0.6}
cases.append(("vfx-spec schema accepts a loop {onset_seconds, period_seconds, fade_out_seconds, steady_brightness}", errors(loop_spec, spec_schema) == []))
broken = json.loads(json.dumps(loop_spec)); del broken["loop"]["steady_brightness"]
cases.append(("vfx-spec schema rejects a loop without steady_brightness", errors(broken, spec_schema) != []))
broken = json.loads(json.dumps(loop_spec)); broken["loop"]["period_seconds"] = 0
cases.append(("vfx-spec schema rejects a loop period of 0 s", errors(broken, spec_schema) != []))
broken = json.loads(json.dumps(loop_spec)); broken["loop"]["steady_brightness"] = 1.5
cases.append(("vfx-spec schema rejects a steady_brightness above 1", errors(broken, spec_schema) != []))
asset = json.load(open(root + "/docs/schemas/kinds/vfx-asset.schema.json", encoding="utf-8"))
def texture_errors(entry):
    return al.schema_errors([entry], asset["properties"]["textures"], asset)
sha = "a" * 64
gen_tex = {"gen_run_id": "AGEN-heal-ring-001", "output_hash": sha, "transform": "luminance_to_alpha", "game_texture_hash": sha}
proc_tex = {"source": "procedural", "path": "Textures/ember-noise.png", "sha256": sha, "provenance": "Textures/ember-noise.json"}
gradient = {"element": "fire", "ramp_order": "luminance"}
cases.append(("vfx-asset schema accepts a gen-run texture without use (colour, as before)", texture_errors(gen_tex) == []))
cases.append(("vfx-asset schema accepts a gen-run texture with use luminance and a gradient", texture_errors(dict(gen_tex, use="luminance", gradient=gradient)) == []))
cases.append(("vfx-asset schema accepts a procedural texture with use luminance and a gradient", texture_errors(dict(proc_tex, use="luminance", gradient=gradient)) == []))
cases.append(("vfx-asset schema rejects a texture use that is not color or luminance", texture_errors(dict(gen_tex, use="alpha")) != []))
cases.append(("vfx-asset schema rejects a gradient without ramp_order", texture_errors(dict(gen_tex, use="luminance", gradient={"element": "fire"})) != []))
cases.append(("vfx-asset schema rejects a gradient with an unknown ramp_order", texture_errors(dict(proc_tex, use="luminance", gradient=dict(gradient, ramp_order="random"))) != []))
import glob, os
stats = sorted(glob.glob(fx + "/lint/*.stats.json")) + [fx + "/vfxgraph/Captures/Sparks/stats.json",
         fx + "/plan/done/project/Captures/FireBolt/seed-1234-gameplay-dusk/stats.json"]
bad = [p for p in stats if errors(load(p), capture)]
cases.append(("every fixture stats.json (%d, capture v1 and v2) validates against the vfx-capture mirror" % len(stats), not bad and len(stats) == 17))
v2 = load(fx + "/lint/good.stats.json")
range_cases = load(fx + "/lint/invalid/capture-ranges.json")
for patch in range_cases:
    broken = json.loads(json.dumps(v2)); parent = broken
    for key in patch["path"][:-1]: parent = parent[key]
    parent[patch["path"][-1]] = patch["value"]
    cases.append(("vfx-capture schema rejects " + patch["label"], errors(broken, capture) != []))
cases.append(("good.stats.json carries the capture v2 fields (luminance, colors, gpu_platform, quality_tiers High, Medium, Low)",
              all(k in v2 for k in ("luminance", "colors", "gpu_platform")) and sorted(v2["quality_tiers"]) == ["High", "Low", "Medium"]))
broken = json.loads(json.dumps(v2)); broken["quality_tiers"]["Ultra"] = broken["quality_tiers"]["High"]
cases.append(("vfx-capture mirror rejects a quality tier that is not High, Medium or Low", errors(broken, capture) != []))
broken = json.loads(json.dumps(v2)); del broken["luminance"]["core"]
cases.append(("vfx-capture mirror rejects a luminance without core", errors(broken, capture) != []))
broken = json.loads(json.dumps(v2)); broken["colors"][0]["srgb"] = "orange"
cases.append(("vfx-capture mirror rejects a sampled colour that is not #RRGGBB", errors(broken, capture) != []))
broken = json.loads(json.dumps(v2)); del broken["quality_tiers"]["Low"]["overdraw"]
cases.append(("vfx-capture mirror accepts a quality pass without overdraw (left out, not a placeholder)", errors(broken, capture) == []))
broken = json.loads(json.dumps(v2)); broken["quality_tiers"]["Low"] = {"layers": broken["quality_tiers"]["Low"]["layers"]}
cases.append(("vfx-capture mirror accepts a quality pass with only layers", errors(broken, capture) == []))
broken = json.loads(json.dumps(v2)); del broken["quality_tiers"]["Low"]["overdraw"]["p99"]
cases.append(("vfx-capture mirror rejects an overdraw without p99", errors(broken, capture) != []))
broken = json.loads(json.dumps(v2)); del broken["luminance"]["fringe"]
cases.append(("vfx-capture mirror accepts a luminance without fringe (left out when every lit pixel is core)", errors(broken, capture) == []))
broken = json.loads(json.dumps(v2)); del broken["luminance"]["near_white_threshold"]
cases.append(("vfx-capture mirror rejects a luminance without near_white_threshold", errors(broken, capture) != []))
broken = json.loads(json.dumps(v2))
for pas in broken["quality_tiers"].values(): del pas["overdraw"]
cases.append(("vfx-capture mirror accepts good.stats.json with overdraw left out of every quality tier (the lint case of the budget-overdraw NOT_AVAILABLE row)", errors(broken, capture) == []))
broken = json.loads(json.dumps(v2)); broken["camera"] = "client"
cases.append(("vfx-capture mirror accepts camera client", errors(broken, capture) == []))
broken = json.loads(json.dumps(v2)); broken["camera"] = "top"
cases.append(("vfx-capture mirror rejects camera top", errors(broken, capture) != []))
play = load(fx + "/lint/good-v2-play.stats.json")
cases.append(("vfx-capture mirror accepts hit, stage, sequences with contact, play and bounds_coverage (good-v2-play.stats.json)",
              errors(play, capture) == [] and play["camera"] == "client"
              and all(k in play for k in ("hit", "stage", "sequences", "play", "bounds_coverage"))
              and all("overdraw" not in p for p in play["quality_tiers"].values())
              and all("contact" in s for s in play["sequences"])
              and all(k in play["play"] for k in ("scrambled_blocks_max", "scrambled_block_share_max", "tear"))))
broken = json.loads(json.dumps(play)); broken["play"]["scrambled_block_share_max"] = 1.5
cases.append(("vfx-capture mirror rejects play.scrambled_block_share_max above 1", errors(broken, capture) != []))
broken = json.loads(json.dumps(play)); broken["play"]["scrambled_blocks_max"] = -1
cases.append(("vfx-capture mirror rejects a negative play.scrambled_blocks_max", errors(broken, capture) != []))
broken = json.loads(json.dumps(play)); broken["sequences"][0]["name"] = "fps120"
cases.append(("vfx-capture mirror rejects a sequence name other than fps30, fps60 or play", errors(broken, capture) != []))
broken = json.loads(json.dumps(play)); del broken["sequences"][0]["contact"]["dropped"]
cases.append(("vfx-capture mirror rejects a contact without dropped", errors(broken, capture) != []))
broken = json.loads(json.dumps(play)); broken["hit"]["source"] = "guess"
cases.append(("vfx-capture mirror rejects a hit source other than input, phases or default", errors(broken, capture) != []))
broken = json.loads(json.dumps(play)); broken["stage"]["file"] = "empty.png"
cases.append(("vfx-capture mirror rejects a stage file other than stage.png", errors(broken, capture) != []))
anchors = sorted(glob.glob(fx + "/golden/*/histogram.json"))
cases.append(("golden anchor fixtures: rpg-factory.vfx-luma-histogram/1 (the authoring vfx/golden format) with method.bins.count = len(aggregate.bins)",
              len(anchors) == 2 and all(load(p)["schema"] == "rpg-factory.vfx-luma-histogram/1"
                                        and load(p)["method"]["bins"]["count"] == len(load(p)["aggregate"]["bins"]) for p in anchors)))
broken = load(stats[0]); broken["schema"] = "cuvara.vfx-capture/2"
cases.append(("vfx-capture mirror rejects another schema id", errors(broken, capture) != []))
chars = load(fx + "/lint/good-characters.stats.json")
cases.append(("vfx-capture mirror accepts the optional characters and binders (good-characters.stats.json)",
              errors(chars, capture) == [] and chars["characters"]["target_count"] == len(chars["characters"]["targets"])
              and len(chars["binders"]) == 1))
broken = json.loads(json.dumps(chars)); del broken["characters"]["caster"]
cases.append(("vfx-capture mirror rejects characters without a caster", errors(broken, capture) != []))
broken = json.loads(json.dumps(chars)); broken["characters"]["target_count"] = 9
cases.append(("vfx-capture mirror rejects more than 8 targets", errors(broken, capture) != []))
broken = json.loads(json.dumps(chars)); broken["binders"][0]["hop_count"] = 9
cases.append(("vfx-capture mirror rejects a binder hop_count above 8", errors(broken, capture) != []))
broken = json.loads(json.dumps(chars)); broken["binders"][0]["source"] = [0, 1]
cases.append(("vfx-capture mirror rejects a binder source that is not a vector3", errors(broken, capture) != []))
broken = json.loads(json.dumps(chars)); broken["binders"] = []
cases.append(("vfx-capture mirror accepts no binders", errors(broken, capture) == []))
for label, good in cases:
    print(("PASS " if good else "FAIL ") + label)
if bad: print("  not valid:", bad, [errors(load(p), capture)[:3] for p in bad])
print("validator: artifact-lint schema_errors" + (" + jsonschema Draft 2020-12" if jsonschema else " (jsonschema not installed)"))
PY
while IFS= read -r line; do
  case "$line" in "PASS "*) ok "${line#PASS }" ;; "FAIL "*) no "${line#FAIL }" ;; *) echo "      $line" ;; esac
done < "$TMP/schema.txt"
grep -qE '^(PASS|FAIL) ' "$TMP/schema.txt" || no "schema checks did not run: $(head -c 300 "$TMP/schema.txt")"

# -- templates/vfx/vfx-asset.md: a fresh template does not FAIL vfx-asset-style-lint, a placeholder style record does
# (the quality plugin runs git hash-object on the profile: this block runs without the sandbox blocker)
env -u PYTHONPATH python3 -B - "$ROOT" > "$TMP/template.txt" 2>&1 <<'PY'
import importlib.util, json, pathlib, re, sys
root = pathlib.Path(sys.argv[1]); sys.path.insert(0, str(root / "scripts/checks"))
from domains._api import Context
ps = importlib.util.spec_from_file_location("vfx_quality_template", root / "scripts/checks/domains/vfx.py")
plugin = importlib.util.module_from_spec(ps); ps.loader.exec_module(plugin)
registry = json.loads((root / "registry.json").read_text(encoding="utf-8"))
auth = root / "tests/fixtures/vfx/plan/done/authoring"
front = re.compile(r"\A---json\s*\n(.*?)\n---", re.S)
style_rel = "vfx/style/vfx-style.md"
style = json.loads(front.match((auth / style_rel).read_text(encoding="utf-8")).group(1))
template = json.loads(front.match((root / "templates/vfx/vfx-asset.md").read_text(encoding="utf-8")).group(1))
def grade(asset, arts=None):
    arts = arts if arts is not None else {style["id"]: (style_rel, style)}
    ctx = Context(str(auth), registry, "", dict(arts), lambda _: None, {})
    return {r.check: r.state for r in plugin.check(asset, ctx)}.get("vfx-asset-style-lint")
fresh = grade(template)
print(("PASS " if fresh != "FAIL" else "FAIL ") + "a fresh vfx-asset template does not FAIL vfx-asset-style-lint (state %s)" % fresh)
print(("PASS " if "style" not in template["spec"] and "lint" not in template["spec"] else "FAIL ")
      + "the vfx-asset template carries no placeholder spec.style or spec.lint")
placeholder = json.loads(json.dumps(template))
placeholder["spec"]["style"] = {"profile_id": style["id"], "blob_revision": "0" * 40}
placeholder["spec"]["lint"] = {"state": "PASS", "report_hash": "0" * 64}
state = grade(placeholder)
print(("PASS " if state == "FAIL" else "FAIL ") + "a placeholder blob revision still FAILs vfx-asset-style-lint (state %s)" % state)
named = {"VFX-spec-template": ("vfx/specs/t.md", {"id": "VFX-spec-template", "kind": "vfx-spec", "domain": "vfx",
         "spec": {"style": style["id"]}})}
named_asset = json.loads(json.dumps(template)); named_asset["sources"] = ["VFX-spec-template"]
state = grade(named_asset, dict({style["id"]: (style_rel, style)}, **named))
print(("PASS " if state == "WARN" else "FAIL ") + "a draft template whose spec names a profile is a WARN (state %s)" % state)
# vfx-asset-textures and vfx_plan agree on editor-procedural:<kind>: only a kind with editor_verb_kind is accepted
table = json.loads((root / "scripts/vfx/data/texture-sources.json").read_text(encoding="utf-8"))
verb_kinds = [k for k, v in table["kinds"].items() if v.get("editor_verb_kind")]
no_verb = [k for k, v in table["kinds"].items() if not v.get("editor_verb_kind")]
ok_verbs = all(plugin._generator_error("editor-procedural:" + k, None, k, table) is None for k in verb_kinds)
bad_verbs = all("has no generator for kind " + k in (plugin._generator_error("editor-procedural:" + k, None, k, table) or "")
                for k in no_verb)
print(("PASS " if verb_kinds and ok_verbs and "noise" in no_verb and "ring" in no_verb and bad_verbs else "FAIL ")
      + "vfx-asset-textures accepts editor-procedural:<kind> only for the kinds with editor_verb_kind (%s) and refuses the others (%s), as vfx_plan does"
      % (",".join(verb_kinds), ",".join(no_verb)))
PY
while IFS= read -r line; do
  case "$line" in "PASS "*) ok "${line#PASS }" ;; "FAIL "*) no "${line#FAIL }" ;; *) echo "      $line" ;; esac
done < "$TMP/template.txt"
grep -qE '^(PASS|FAIL) ' "$TMP/template.txt" || no "template checks did not run: $(head -c 400 "$TMP/template.txt")"

# -- vfx_style.py show
run() { rm -f "$TMP/o.json" "$TMP/err"; py "$@" > "$TMP/o.json" 2>"$TMP/err"; }
q() { jq -r "$1" "$TMP/o.json"; }
run "$STYLE" show --style "$PROFILE"; rc=$?
[ $rc -eq 0 ] && [ "$(q '.schema')" = rpg-factory.vfx-style/1 ] && [ "$(q '.artifact')" = null ] \
  && [ "$(q '.profile.assetgen_style + " " + .profile.vfx_graph')" = "realistic-pbr 17.6" ] \
  && [ "$(q '.profile.timing.sum_tolerance_seconds')" = 0.05 ] \
  && ok "show: profile.json resolves (rpg-factory.vfx-style/1, no artifact, its own sum tolerance kept)" \
  || no "show profile.json: rc=$rc $(head -c 300 "$TMP/o.json") $(head -c 200 "$TMP/err")"
q '.profile' > "$TMP/profile-json.txt"
run "$STYLE" show --style "$PROFILE_MD"; rc=$?
[ $rc -eq 0 ] && [ "$(q '.artifact.id + " " + .artifact.kind + " " + .artifact.status')" = "VFX-style-001 vfx-style approved" ] \
  && [ "$(q '.artifact.binding_values')" = true ] && ok "show: profile.md artifact summary (id, kind, status, binding_values)" \
  || no "show profile.md: rc=$rc $(q .artifact) $(head -c 200 "$TMP/err")"
q '.profile' > "$TMP/profile-md.txt"
cmp -s "$TMP/profile-json.txt" "$TMP/profile-md.txt" && ok "show: profile.md resolves to the same profile as profile.json" \
  || no "show: profile.md and profile.json differ: $(diff "$TMP/profile-json.txt" "$TMP/profile-md.txt" | head -5)"
jq 'del(.timing.sum_tolerance_seconds, .textures.linear_textures, .textures.channel_packing)' "$PROFILE" > "$TMP/defaults.json"
run "$STYLE" show --style "$TMP/defaults.json"; rc=$?
[ $rc -eq 0 ] && [ "$(q '.profile.timing.sum_tolerance_seconds')" = 0.01 ] \
  && [ "$(q '.profile.textures.linear_textures | tojson')" = '[]' ] && [ "$(q '.profile.textures.channel_packing | tojson')" = '{}' ] \
  && ok "show: defaults filled in (sum_tolerance_seconds 0.01, linear_textures [], channel_packing {})" \
  || no "show defaults: rc=$rc $(q '.profile.timing') $(head -c 200 "$TMP/err")"
cmp -s "$PROFILE" "$FX/style/profile.json" && [ "$(jq -r '.timing.sum_tolerance_seconds' "$PROFILE")" = 0.05 ] \
  && ok "show: the profile file is left unchanged" || no "show changed the profile"
jq 'del(.budgets)' "$PROFILE" > "$TMP/nobudget.json"
run "$STYLE" show --style "$TMP/nobudget.json"; rc=$?
[ $rc -eq 3 ] && grep -q 'missing or malformed: budgets' "$TMP/err" && ok "show: a profile without budgets exits 3 and names budgets" \
  || no "show without budgets: rc=$rc $(head -c 200 "$TMP/err")"

# -- vfx_style.py lint: the good effect, every rule PASS
lint() { run "$STYLE" lint --style "$PROFILE" "$@"; }
ids_in() { q "[.rows[] | select(.state == \"$1\") | .id] | join(\",\")"; }
lint --recipe "$L/good.vfxrecipe.json" --inspect "$L/good.inspect.json" --stats "$L/good.stats.json" --spec "$L/good.vfx-spec.md"; rc=$?
[ $rc -eq 0 ] && [ "$(q .schema)" = rpg-factory.vfx-lint/1 ] && [ "$(q .status)" = PASS ] \
  && ok "lint good, all inputs: exit 0, rpg-factory.vfx-lint/1, status PASS" || no "lint good: rc=$rc status=$(q .status) $(head -c 200 "$TMP/err")"
STATS_SHA="$(python3 -B -c 'import hashlib,sys; print(hashlib.sha256(open(sys.argv[1],"rb").read()).hexdigest())' "$L/good.stats.json")"
[ "$(q '.inputs.stats | keys | join(",")')" = "path,sha256" ] && [ "$(q .inputs.stats.path)" = "$L/good.stats.json" ] \
  && [ "$(q .inputs.stats.sha256)" = "$STATS_SHA" ] \
  && ok "lint: inputs.stats records {path, sha256}, the digest of the stats.json bytes it read" \
  || no "lint inputs.stats digest: $(q .inputs.stats) want $STATS_SHA"
[ "$(q 'keys_unsorted | join(",")')" = "schema,effect,style,inputs,element,tier,status,counts,rows" ] \
  && ok "lint JSON has the rpg-factory.vfx-lint/1 keys in order" || no "lint keys: $(q 'keys_unsorted')"
[ "$(q '[.rows[].id] | join(",")')" = "$RULES" ] && ok "lint: one row per rule, the $NRULES rule ids in order" \
  || no "lint rule ids: $(q '[.rows[].id] | join(",")')"
[ "$(ids_in PASS)" = "$ONESHOT_PASS" ] && [ "$(ids_in NOT_AVAILABLE)" = timing-loop ] \
  && [ "$(q '.counts | tojson')" = "{\"PASS\":$((NRULES - 1)),\"FAIL\":0,\"WARN\":0,\"NOT_AVAILABLE\":1}" ] \
  && ok "lint good: PASS case of every rule of a one-shot effect ($((NRULES - 1)) PASS, timing-loop NOT_AVAILABLE), capture v2 rows included" || no "lint good: not PASS: $(q '[.rows[] | select(.state != "PASS") | .id]') counts $(q .counts)"
[ "$(q '[.rows[] | select((.evidence | type) == "array" and (.evidence | length) > 0 and all(.evidence[]; type == "string"))] | length')" = "$NRULES" ] \
  && ok "lint: every row carries a list of evidence strings" || no "lint evidence shape"
[ "$(q '.effect + " " + .element + " " + .tier')" = "fire-burst fire primary" ] && ok "lint: effect, element and tier from recipe meta.tags" \
  || no "lint effect/element/tier: $(q '[.effect,.element,.tier]')"

# NOT_AVAILABLE when an optional input is absent; the recipe fallback rules say so
lint --recipe "$L/good.vfxrecipe.json"; rc=$?
NA="timing-loop,texture-size,texture-color-space,shader,budget-texture-memory,budget-alive,capture-conditions,recipe-hash,spec-match,$V2_RULES"
[ $rc -eq 0 ] && [ "$(ids_in NOT_AVAILABLE)" = "$NA" ] && [ "$(q '.counts.PASS')" = 11 ] && [ "$(q '.status')" = PASS ] \
  && ok "lint recipe only: 11 PASS, NOT_AVAILABLE for the 18 rules whose input is absent or that grade a loop (timing-loop)" \
  || no "lint recipe only: rc=$rc NA=$(ids_in NOT_AVAILABLE) counts=$(q .counts)"
[ "$(q '[.rows[] | select(.id == ("hdr-intensity","output-type","blend-mode","budget-capacity","budget-systems")) | select(.state == "PASS" and any(.evidence[]; test("recipe")))] | length')" = 5 ] \
  && ok "lint recipe only: hdr-intensity, output-type, blend-mode, budget-capacity, budget-systems fall back to the recipe" \
  || no "lint fallback evidence: $(q '[.rows[] | select(.id == ("hdr-intensity","output-type","blend-mode","budget-capacity","budget-systems")) | [.id,.state,.evidence[0]]]')"
lint --recipe "$L/good.vfxrecipe.json" --inspect "$L/good.inspect.json"; rc=$?
[ $rc -eq 0 ] && [ "$(ids_in NOT_AVAILABLE)" = "timing-loop,budget-alive,capture-conditions,spec-match,$V2_RULES" ] \
  && ok "lint without --stats and --spec: budget-alive, capture-conditions, spec-match and the capture v2 rows NOT_AVAILABLE" \
  || no "lint recipe+inspect: rc=$rc NA=$(ids_in NOT_AVAILABLE)"
[ "$(q '.inputs.stats')" = null ] && ok "lint without --stats: inputs.stats is null (no capture digest)" \
  || no "lint without --stats: inputs.stats=$(q .inputs.stats)"
lint --recipe "$L/good.vfxrecipe.json" --stats "$L/good.stats.json"; rc=$?
[ $rc -eq 0 ] && [ "$(q '[.rows[] | select(.id == ("budget-alive","capture-conditions","recipe-hash")) | .state] | join(",")')" = "PASS,PASS,PASS" ] \
  && ok "lint with --stats alone: budget-alive, capture-conditions, recipe-hash graded from the capture" \
  || no "lint recipe+stats: rc=$rc $(q '[.rows[] | select(.state != "PASS") | [.id,.state]]')"
run "$STYLE" lint --style "$PROFILE_MD" --recipe "$L/good.vfxrecipe.json" --inspect "$L/good.inspect.json" --stats "$L/good.stats.json"; rc=$?
[ $rc -eq 0 ] && [ "$(q '.counts.PASS')" = 27 ] && [ "$(ids_in NOT_AVAILABLE)" = timing-loop,spec-match ] && [ "$(q '.style.artifact.id')" = VFX-style-001 ] \
  && ok "lint with the artifact profile (profile.md): 27 PASS, timing-loop and spec-match NOT_AVAILABLE, style artifact named" \
  || no "lint profile.md: rc=$rc counts=$(q .counts) artifact=$(q .style.artifact.id)"

# WARN: a recipe without vfx_graph warns, status WARN, exit 0
jq -c 'del(.vfx_graph)' "$L/good.vfxrecipe.json" > "$TMP/nograph.vfxrecipe.json"
lint --recipe "$TMP/nograph.vfxrecipe.json"; rc=$?
[ $rc -eq 0 ] && [ "$(q .status)" = WARN ] && [ "$(ids_in WARN)" = vfx-graph-version ] && [ "$(q '.counts.WARN')" = 1 ] \
  && ok "lint: a recipe without vfx_graph is WARN on vfx-graph-version, status WARN, exit 0" \
  || no "lint WARN: rc=$rc status=$(q .status) WARN=$(ids_in WARN)"

# FAIL case of every rule: each bad fixture breaks exactly the named rule (CASES.md "Bad cases")
G_R="$L/good.vfxrecipe.json"; G_I="$L/good.inspect.json"
BAD=(
  "bad-recipe-schema.vfxrecipe.json recipe recipe-schema"
  "bad-vfx-graph-version.vfxrecipe.json recipe vfx-graph-version"
  "bad-vfx-graph-version-unparsable.vfxrecipe.json recipe vfx-graph-version"
  "bad-timing-sum.vfxrecipe.json recipe timing-sum"
  "bad-timing-ratios.vfxrecipe.json recipe timing-ratios"
  "bad-timing-loop.vfxrecipe.json loop timing-loop"
  "bad-hdr-intensity.vfxrecipe.json recipe hdr-intensity"
  "bad-palette.vfxrecipe.json recipe palette"
  "bad-texture-flipbook-grid.vfxrecipe.json recipe texture-flipbook-grid"
  "bad-blend-mode.vfxrecipe.json recipe blend-mode"
  "bad-output-type.vfxrecipe.json recipe output-type"
  "bad-budget-capacity.vfxrecipe.json recipe budget-capacity"
  "bad-hdr-intensity.inspect.json inspect hdr-intensity"
  "bad-texture-size.inspect.json inspect texture-size"
  "bad-texture-color-space.inspect.json inspect texture-color-space"
  "bad-output-type.inspect.json inspect output-type"
  "bad-blend-mode.inspect.json inspect blend-mode"
  "bad-shader.inspect.json inspect shader"
  "bad-budget-capacity.inspect.json inspect budget-capacity"
  "bad-budget-systems.inspect.json inspect budget-systems"
  "bad-budget-texture-memory.inspect.json inspect budget-texture-memory"
  "bad-budget-alive.stats.json stats budget-alive"
  "bad-capture-conditions.stats.json stats capture-conditions"
  "bad-recipe-hash.stats.json stats recipe-hash"
  "bad-spec-match.vfx-spec.md spec spec-match"
  "bad-layer-count.stats.json stats layer-count"
  "bad-value-structure.stats.json stats value-structure"
  "bad-white-reserved.stats.json stats white-reserved"
  "bad-palette-values.stats.json stats palette-values"
  "bad-brightness-area.stats.json stats brightness-area"
  "bad-budget-gpu-ms.stats.json stats budget-gpu-ms"
  "bad-budget-overdraw.stats.json stats budget-overdraw"
  "bad-tier-parity.stats.json stats tier-parity"
  "bad-golden-histogram.stats.json stats golden-histogram"
)
failed_rules=","
for c in "${BAD[@]}"; do
  read -r file mode rule <<< "$c"
  case "$mode" in
    recipe)  lint --recipe "$L/$file" ;;
    inspect) lint --recipe "$G_R" --inspect "$L/$file" ;;
    stats)   lint --recipe "$G_R" --inspect "$G_I" --stats "$L/$file" ;;
    spec)    lint --recipe "$G_R" --spec "$L/$file" ;;
    loop)    run "$STYLE" lint --style "$LOOP_PROFILE" --recipe "$L/$file" ;;
  esac; rc=$?
  if [ $rc -eq 1 ] && [ "$(q .status)" = FAIL ] && [ "$(ids_in FAIL)" = "$rule" ] && [ "$(q '.counts.FAIL')" = 1 ]; then
    ok "lint FAIL $rule: $file (exit 1, only $rule FAILs)"; failed_rules="$failed_rules$rule,"
  else no "lint FAIL $rule: $file rc=$rc FAIL=$(ids_in FAIL) WARN=$(ids_in WARN) $(head -c 200 "$TMP/err")"; fi
done
missing_fail=""
for r in ${RULES//,/ }; do case "$failed_rules" in *",$r,"*) ;; *) missing_fail="$missing_fail $r" ;; esac; done
[ -z "$missing_fail" ] && ok "every one of the $NRULES lint rules has a PASS case and a FAIL case" || no "rules without a FAIL case:$missing_fail"
lint --recipe "$L/bad-vfx-graph-version-unparsable.vfxrecipe.json"
q '[.rows[] | select(.id == "vfx-graph-version") | .evidence[0]] | .[0]' | grep -q "'latest' is not a major.minor version" \
  && ok "lint: an unparsable recipe vfx_graph is a FAIL that says so (never PASS by None == None)" \
  || no "lint unparsable vfx_graph evidence: $(q '[.rows[] | select(.id == "vfx-graph-version")]')"

# Edge: an output event context (VFXOutputEvent) renders nothing and is not graded as an output
lint --recipe "$L/edge-output-event.vfxrecipe.json"; rc=$?
[ $rc -eq 0 ] && [ "$(q .status)" = PASS ] \
  && [ "$(q '[.rows[] | select(.id == ("output-type","blend-mode")) | .state + ":" + (.evidence[1:] | join(";"))] | join(",")')" = "PASS:output: VFXPlanarPrimitiveOutput,PASS:output: Additive" ] \
  && ok "lint: a VFXOutputEvent context is not an output (output-type and blend-mode grade only the render output)" \
  || no "lint output event: rc=$rc status=$(q .status) $(q '[.rows[] | select(.id == ("output-type","blend-mode"))]')"

# -- capture v2 rows: NOT_AVAILABLE without their input, evidence, and the cases the bad fixtures do not cover
row_of() { q "[.rows[] | select(.id == \"$1\")][0]"; }
state_of() { q "[.rows[] | select(.id == \"$1\") | .state][0]"; }
ev_of() { q "[.rows[] | select(.id == \"$1\") | .evidence[]] | join(\" ; \")"; }

# -- loop timing: a loop recipe is graded by timing-loop against the profile's timing.loop, never by timing-ratios
run "$STYLE" lint --style "$LOOP_PROFILE" --recipe "$L/good-loop.vfxrecipe.json"; rc=$?
[ $rc -eq 0 ] && [ "$(state_of timing-loop)" = PASS ] && [ "$(state_of timing-ratios)" = NOT_AVAILABLE ] && [ "$(state_of timing-sum)" = PASS ] \
  && [ "$(q .status)" = PASS ] && [ "$(q '.counts.FAIL')" = 0 ] \
  && ev_of timing-loop | grep -q 'onset 0.4 s, band 0.2..0.6 s ; sustain (one period) 2 s, band 1.5..4 s ; fade-out 1 s, band 0.3..1.2 s ; fade-out 1 s <= 1 x build-up (onset + period = 2.4 s) = 2.4 s' \
  && ev_of timing-ratios | grep -q 'graded by timing-loop' \
  && ok "lint good loop: timing-loop PASS with the phase seconds and bands, timing-ratios not graded (NOT_AVAILABLE), status PASS" \
  || no "lint good loop: rc=$rc loop=$(state_of timing-loop) ratios=$(state_of timing-ratios) $(ev_of timing-loop)"
run "$STYLE" lint --style "$LOOP_PROFILE" --recipe "$L/bad-timing-loop.vfxrecipe.json"; rc=$?
[ $rc -eq 1 ] && [ "$(state_of timing-loop)" = FAIL ] && [ "$(state_of timing-ratios)" = NOT_AVAILABLE ] \
  && ev_of timing-loop | grep -q 'fade-out 2.5 s, band 0.3..1.2 s: outside the band' && ev_of timing-loop | grep -q 'fade-out 2.5 s > 1 x build-up' \
  && ok "lint bad loop: timing-loop FAIL names the fade-out band and the build-up ratio, timing-ratios not graded" \
  || no "lint bad loop: rc=$rc loop=$(state_of timing-loop) $(ev_of timing-loop)"
jq '.timing.loop.max_fade_out_to_build_up_ratio = 0.3' "$LOOP_PROFILE" > "$TMP/loop-ratio.json"
run "$STYLE" lint --style "$TMP/loop-ratio.json" --recipe "$L/good-loop.vfxrecipe.json"; rc=$?
[ $rc -eq 1 ] && [ "$(ids_in FAIL)" = timing-loop ] && ev_of timing-loop | grep -q 'fade-out 1 s > 0.3 x build-up (onset + period = 2.4 s) = 0.72 s' \
  && ok "lint loop: a fade-out inside its band but above ratio x (onset + period) FAILs timing-loop" || no "lint loop ratio: rc=$rc $(ev_of timing-loop)"
run "$STYLE" lint --style "$PROFILE" --recipe "$L/good-loop.vfxrecipe.json"; rc=$?
[ $rc -eq 1 ] && [ "$(ids_in FAIL)" = timing-loop ] && ev_of timing-loop | grep -q 'the profile has no timing.loop' \
  && ok "lint loop recipe against a profile without timing.loop: timing-loop FAIL naming the missing field" || no "lint loop without profile loop: rc=$rc $(ev_of timing-loop)"
lint --recipe "$G_R"; rc=$?
[ $rc -eq 0 ] && [ "$(state_of timing-ratios)" = PASS ] && [ "$(state_of timing-loop)" = NOT_AVAILABLE ] && ev_of timing-loop | grep -q 'graded by timing-ratios' \
  && ok "lint one-shot recipe: timing-ratios graded as before, timing-loop NOT_AVAILABLE" || no "lint one-shot vs loop: rc=$rc ratios=$(state_of timing-ratios) loop=$(state_of timing-loop)"
run "$STYLE" lint --style "$LOOP_PROFILE" --recipe "$G_R"; rc=$?
[ $rc -eq 0 ] && [ "$(state_of timing-ratios)" = PASS ] && [ "$(state_of timing-loop)" = NOT_AVAILABLE ] \
  && ok "lint one-shot recipe against a profile with timing.loop: the one-shot shares still grade it" || no "lint one-shot with loop profile: rc=$rc"
for bad in '.timing.loop.phases = ["onset", "sustain"]' '.timing.loop.period_seconds.min = 0' '.timing.loop.fade_out_seconds = {"min": 1.2, "max": 0.3}' 'del(.timing.loop.max_fade_out_to_build_up_ratio)'; do
  jq "$bad" "$LOOP_PROFILE" > "$TMP/bad-loop-profile.json"
  run "$STYLE" show --style "$TMP/bad-loop-profile.json"; rc=$?
  [ $rc -eq 3 ] && grep -q 'missing or malformed: timing.loop' "$TMP/err" \
    && ok "show: a malformed timing.loop ($bad) exits 3 and names timing.loop" || no "show bad timing.loop ($bad): rc=$rc $(head -c 200 "$TMP/err")"
done
run "$STYLE" show --style "$LOOP_PROFILE"; rc=$?
[ $rc -eq 0 ] && [ "$(q '.profile.timing.loop.period_seconds | .min == 1.5 and .max == 4')" = true ] && [ "$(q '.profile.palette.elements.fire.ramp_order')" = over-life ] \
  && ok "show: timing.loop is printed and a palette element without ramp_order resolves to over-life" || no "show loop profile: rc=$rc $(q .profile.timing.loop)"

# -- gradient ramp order: a luminance ramp lists its colours by strictly ascending Rec. 709 luma
run "$STYLE" show --style "$LUMA_PROFILE"; rc=$?
[ $rc -eq 0 ] && [ "$(q '.profile.palette.elements["fire-ramp"].ramp_order')" = luminance ] \
  && run "$STYLE" lint --style "$LUMA_PROFILE" --recipe "$G_R" && [ "$(q .status)" = PASS ] \
  && ok "luminance ramp in luma order (ember, edge, body, core): the profile resolves, show prints ramp_order luminance, lint PASS" \
  || no "luminance ramp in order: rc=$rc $(head -c 300 "$TMP/err")"
# Invalid present measurements FAIL before arithmetic or profile thresholds; omitted measurements stay unavailable.
py - "$ROOT" "$TMP" <<'PY' > "$TMP/capture-ranges.txt" 2>&1
import copy, importlib.util, json, pathlib, sys
root, temp = map(pathlib.Path, sys.argv[1:])
module = importlib.util.spec_from_file_location("vfx_style_ranges", root / "scripts/vfx/vfx_style.py")
style = importlib.util.module_from_spec(module); module.loader.exec_module(style)
fixtures = root / "tests/fixtures/vfx"
baseline = json.loads((fixtures / "lint/good.stats.json").read_text(encoding="utf-8"))
patches = json.loads((fixtures / "lint/invalid/capture-ranges.json").read_text(encoding="utf-8"))
opts = {"--style": str(fixtures / "style/profile.json"), "--recipe": str(fixtures / "lint/good.vfxrecipe.json"),
        "--inspect": str(fixtures / "lint/good.inspect.json"), "--stats": str(temp / "ranges.stats.json")}
def update(doc, path, value):
    parent = doc
    for key in path[:-1]: parent = parent[key]
    parent[path[-1]] = value
def lint(doc, options=None):
    pathlib.Path(opts["--stats"]).write_text(json.dumps(doc), encoding="utf-8")
    return style.lint(options or opts)
def expect(label, condition, detail=None):
    print(("PASS " if condition else "FAIL ") + label + (" " + repr(detail) if not condition else ""))
for patch in patches:
    doc = copy.deepcopy(baseline); update(doc, patch["path"], patch["value"])
    result = lint(doc); failed = [r for r in result["rows"] if r["state"] == "FAIL"]
    expect("lint rejects " + patch["label"], result["status"] == "FAIL"
           and [r["id"] for r in failed] == [patch["row"]]
           and "invalid capture field" in " ".join(failed[0]["evidence"])
           and patch["requirement"] in " ".join(failed[0]["evidence"]), failed)
    # Range validity must not depend on the artistic thresholds being configured.
    lite = copy.deepcopy(json.loads((fixtures / "style/profile.json").read_text(encoding="utf-8")))
    for key in ("layer_count", "value_structure", "white_reserved", "value_bands", "brightness_area", "perf_budgets", "golden"):
        lite.pop(key, None)
    lite_path = temp / "ranges-lite-profile.json"; lite_path.write_text(json.dumps(lite), encoding="utf-8")
    result = lint(doc, dict(opts, **{"--style": str(lite_path)}))
    expect("lint rejects invalid input without a profile threshold: " + patch["label"],
           any(r["id"] == patch["row"] and r["state"] == "FAIL" for r in result["rows"]), result["rows"])
for path, rid in ((["quality_tiers", "High", "gpu_ms", "p95"], "budget-gpu-ms"),
                  (["quality_tiers", "High", "overdraw", "p99"], "budget-overdraw"),
                  (["luminance", "core"], "value-structure"), (["luminance", "lit_fraction"], "brightness-area")):
    for value in (float("nan"), float("inf"), -float("inf")):
        doc = copy.deepcopy(baseline); update(doc, path, value)
        result = lint(doc)
        expect("lint rejects non-finite " + ".".join(path) + " = " + str(value),
               any(r["id"] == rid and r["state"] == "FAIL" and "invalid capture field" in " ".join(r["evidence"])
                   for r in result["rows"]), result["rows"])
# All fraction endpoints and zero costs are valid inputs, irrespective of their artistic grade.
for patch in patches:
    if patch["row"] == "golden-histogram": continue
    for value in ((0, 1) if "[0, 1]" in patch["requirement"] else (0,)):
        doc = copy.deepcopy(baseline); update(doc, patch["path"], value)
        expect("capture range accepts boundary " + patch["label"] + " -> " + str(value),
               not style.rules.capture_v2_errors(doc))
for key, rid in (("core", "value-structure"), ("near_white_fraction", "white-reserved"),
                 ("lit_fraction", "brightness-area"), ("histogram", "golden-histogram")):
    doc = copy.deepcopy(baseline); del doc["luminance"][key]
    result = lint(doc)
    expect("absent luminance." + key + " remains NOT_AVAILABLE",
           next(r["state"] for r in result["rows"] if r["id"] == rid) == "NOT_AVAILABLE", result["rows"])
for field, rid in (("gpu_ms", "budget-gpu-ms"), ("overdraw", "budget-overdraw")):
    doc = copy.deepcopy(baseline)
    for pas in doc["quality_tiers"].values(): del pas[field]
    result = lint(doc)
    expect("absent " + field + " measurements remain NOT_AVAILABLE",
           next(r["state"] for r in result["rows"] if r["id"] == rid) == "NOT_AVAILABLE", result["rows"])
PY
range_rc=$?
[ "$range_rc" -eq 0 ] || no "capture range checks exited $range_rc: $(tail -c 400 "$TMP/capture-ranges.txt")"
while IFS= read -r line; do
  case "$line" in "PASS "*) ok "${line#PASS }" ;; "FAIL "*) no "${line#FAIL }" ;; *) echo "      $line" ;; esac
done < "$TMP/capture-ranges.txt"
grep -qE '^(PASS|FAIL) ' "$TMP/capture-ranges.txt" || no "capture range checks did not run: $(head -c 300 "$TMP/capture-ranges.txt")"
# a capture v1 stats.json (good.stats.json without the v2 fields): every capture v2 row NOT_AVAILABLE, the rest PASS
jq 'del(.luminance, .colors, .gpu_platform, .quality_tiers)' "$L/good.stats.json" > "$TMP/v1.stats.json"
lint --recipe "$G_R" --inspect "$G_I" --stats "$TMP/v1.stats.json" --spec "$L/good.vfx-spec.md"; rc=$?
[ $rc -eq 0 ] && [ "$(ids_in NOT_AVAILABLE)" = "timing-loop,$V2_RULES" ] && [ "$(q '.counts.PASS')" = 19 ] && [ "$(q .status)" = PASS ] \
  && ok "lint capture v1 stats: the 9 capture v2 rows NOT_AVAILABLE (never PASS), the 19 others PASS" \
  || no "lint v1 stats: rc=$rc NA=$(ids_in NOT_AVAILABLE) counts=$(q .counts)"
# a profile without the capture v2 fields: every capture v2 row NOT_AVAILABLE and says the profile sets no field
jq 'del(.layer_count, .value_structure, .white_reserved, .value_bands, .brightness_area, .perf_budgets, .golden)' "$PROFILE" > "$TMP/v1-profile.json"
run "$STYLE" lint --style "$TMP/v1-profile.json" --recipe "$G_R" --inspect "$G_I" --stats "$L/good.stats.json" --spec "$L/good.vfx-spec.md"; rc=$?
[ $rc -eq 0 ] && [ "$(ids_in NOT_AVAILABLE)" = "timing-loop,${V2_RULES/,tier-parity/}" ] && [ "$(state_of tier-parity)" = PASS ] \
  && [ "$(q '[.rows[] | select(.state == "NOT_AVAILABLE") | select(.evidence[0] | test("^the profile (sets no|perf_budgets set no max_(gpu_ms_p95|overdraw_p99)$)"))] | length')" = 8 ] \
  && ok "lint profile without capture v2 fields: the 8 rows graded against a profile field NOT_AVAILABLE, tier-parity (no profile field) graded" \
  || no "lint v1 profile: rc=$rc NA=$(ids_in NOT_AVAILABLE) parity=$(state_of tier-parity)"
# one capture v2 field missing makes only its rows NOT_AVAILABLE
jq 'del(.luminance)' "$L/good.stats.json" > "$TMP/nolum.stats.json"
lint --recipe "$G_R" --inspect "$G_I" --stats "$TMP/nolum.stats.json"; rc=$?
[ $rc -eq 0 ] && [ "$(ids_in NOT_AVAILABLE)" = "timing-loop,spec-match,value-structure,white-reserved,brightness-area,golden-histogram" ] \
  && ok "lint stats without luminance: value-structure, white-reserved, brightness-area, golden-histogram NOT_AVAILABLE" \
  || no "lint no luminance: rc=$rc NA=$(ids_in NOT_AVAILABLE)"
jq 'del(.colors, .quality_tiers)' "$L/good.stats.json" > "$TMP/notiers.stats.json"
lint --recipe "$G_R" --inspect "$G_I" --stats "$TMP/notiers.stats.json"; rc=$?
[ $rc -eq 0 ] && [ "$(ids_in NOT_AVAILABLE)" = "timing-loop,spec-match,layer-count,palette-values,budget-gpu-ms,budget-overdraw,tier-parity" ] \
  && ok "lint stats without colors and quality_tiers: layer-count, palette-values, budget rows, tier-parity NOT_AVAILABLE" \
  || no "lint no tiers: rc=$rc NA=$(ids_in NOT_AVAILABLE)"
jq '.quality_tiers |= {High}' "$L/good.stats.json" > "$TMP/high.stats.json"
lint --recipe "$G_R" --inspect "$G_I" --stats "$TMP/high.stats.json"; rc=$?
[ "$(state_of tier-parity)" = NOT_AVAILABLE ] && [ "$(state_of layer-count)" = PASS ] \
  && [ "$(state_of budget-gpu-ms)" = WARN ] && ev_of budget-gpu-ms | grep -q 'windows Medium: quality tier Medium not captured' \
  && ok "lint one quality pass: tier-parity NOT_AVAILABLE, a budgeted tier not captured is a WARN that names it" \
  || no "lint one pass: parity=$(state_of tier-parity) gpu=$(state_of budget-gpu-ms) $(ev_of budget-gpu-ms)"
# GPU time is graded only on the platform it was measured on
lint --recipe "$G_R" --inspect "$G_I" --stats "$L/good.stats.json"
ev_of budget-gpu-ms | grep -q 'not graded (GPU time measured on windows): android' \
  && ok "lint budget-gpu-ms: graded on the capture's gpu_platform only, the other platforms named as not graded" \
  || no "lint gpu platform evidence: $(ev_of budget-gpu-ms)"
jq 'del(.gpu_platform)' "$L/good.stats.json" > "$TMP/nogpu.stats.json"
lint --recipe "$G_R" --inspect "$G_I" --stats "$TMP/nogpu.stats.json"
[ "$(state_of budget-gpu-ms)" = NOT_AVAILABLE ] && [ "$(state_of budget-overdraw)" = PASS ] \
  && ok "lint stats without gpu_platform: budget-gpu-ms NOT_AVAILABLE, budget-overdraw still graded" \
  || no "lint no gpu_platform: gpu=$(state_of budget-gpu-ms) overdraw=$(state_of budget-overdraw)"
# a measure the capture could not take is left out (never a placeholder): overdraw absent from every tier, fringe absent
jq '.quality_tiers |= map_values(del(.overdraw))' "$L/good.stats.json" > "$TMP/no-overdraw.stats.json"
lint --recipe "$G_R" --inspect "$G_I" --stats "$TMP/no-overdraw.stats.json"; rc=$?
[ $rc -eq 0 ] && [ "$(state_of budget-overdraw)" = NOT_AVAILABLE ] && ev_of budget-overdraw | grep -q 'overdraw.p99' \
  && [ "$(state_of budget-gpu-ms)" = PASS ] && [ "$(q '.counts.FAIL')" = 0 ] \
  && ok "lint stats without overdraw in every tier: budget-overdraw NOT_AVAILABLE naming the missing overdraw.p99, budget-gpu-ms still graded, no FAIL" \
  || no "lint no overdraw: rc=$rc overdraw=$(state_of budget-overdraw) gpu=$(state_of budget-gpu-ms) $(ev_of budget-overdraw)"
# overdraw left out of one budgeted tier only (Low): WARN naming that tier, measured tiers still graded, no FAIL
jq 'del(.quality_tiers.Low.overdraw)' "$L/good.stats.json" > "$TMP/low-no-overdraw.stats.json"
lint --recipe "$G_R" --inspect "$G_I" --stats "$TMP/low-no-overdraw.stats.json"; rc=$?
[ $rc -eq 0 ] && [ "$(state_of budget-overdraw)" = WARN ] && ev_of budget-overdraw | grep -q 'windows Low: quality tier Low has no overdraw.p99' \
  && ev_of budget-overdraw | grep -q 'windows High: overdraw p99' && [ "$(q '.counts.FAIL')" = 0 ] \
  && ok "lint overdraw left out of the Low tier only: budget-overdraw WARN naming windows Low, the other tiers graded, no FAIL" \
  || no "lint partial overdraw: rc=$rc overdraw=$(state_of budget-overdraw) $(ev_of budget-overdraw)"
# a profile with capture.camera client (the schema allows it): capture-conditions PASS on a client capture, FAIL on another camera
jq '.capture.camera = "client"' "$PROFILE" > "$TMP/client-profile.json"
jq '.camera = "client"' "$L/good.stats.json" > "$TMP/client.stats.json"
run "$STYLE" lint --style "$TMP/client-profile.json" --recipe "$G_R" --inspect "$G_I" --stats "$TMP/client.stats.json"; rc=$?
[ $rc -eq 0 ] && [ "$(state_of capture-conditions)" = PASS ] && ev_of capture-conditions | grep -q 'camera client' \
  && ok "lint profile camera client against stats camera client: capture-conditions PASS" \
  || no "lint client camera: rc=$rc cc=$(state_of capture-conditions) $(ev_of capture-conditions)"
run "$STYLE" lint --style "$TMP/client-profile.json" --recipe "$G_R" --inspect "$G_I" --stats "$L/good.stats.json"
[ "$(state_of capture-conditions)" = FAIL ] && ev_of capture-conditions | grep -q 'camera gameplay, profile client' \
  && ok "lint profile camera client against stats camera gameplay: capture-conditions FAIL naming both" \
  || no "lint client camera mismatch: cc=$(state_of capture-conditions) $(ev_of capture-conditions)"
jq 'del(.luminance.fringe)' "$L/good.stats.json" > "$TMP/nofringe.stats.json"
lint --recipe "$G_R" --inspect "$G_I" --stats "$TMP/nofringe.stats.json"; rc=$?
[ $rc -eq 0 ] && [ "$(state_of value-structure)" = NOT_AVAILABLE ] && [ "$(state_of white-reserved)" = PASS ] && [ "$(q '.counts.FAIL')" = 0 ] \
  && ok "lint luminance without fringe: value-structure NOT_AVAILABLE, white-reserved still graded, no FAIL" \
  || no "lint no fringe: rc=$rc vs=$(state_of value-structure) wr=$(state_of white-reserved) $(ev_of value-structure)"
# the capture v2 play fixture (overdraw left out of every tier, hit/sequences/play): the lint still reads it, the budget rows grade as above
# (its camera is client, which the gameplay profile's capture-conditions row does not accept: not asserted here)
lint --recipe "$G_R" --inspect "$G_I" --stats "$L/good-v2-play.stats.json"
[ "$(state_of budget-overdraw)" = NOT_AVAILABLE ] && ev_of budget-overdraw | grep -q 'has no overdraw.p99' && [ "$(state_of budget-gpu-ms)" = PASS ] \
  && [ "$(state_of layer-count)" = PASS ] \
  && ok "lint good-v2-play.stats.json (sequences, play): budget-overdraw NOT_AVAILABLE, budget-gpu-ms and layer-count graded, hit/stage/sequences/play not graded" \
  || no "lint v2 play fixture: overdraw=$(state_of budget-overdraw) gpu=$(state_of budget-gpu-ms) layers=$(state_of layer-count) $(ev_of budget-overdraw)"
jq '.gpu_platform = "linux"' "$L/good.stats.json" > "$TMP/linux.stats.json"
lint --recipe "$G_R" --inspect "$G_I" --stats "$TMP/linux.stats.json"; rc=$?
[ $rc -eq 0 ] && [ "$(state_of budget-gpu-ms)" = WARN ] && ev_of budget-gpu-ms | grep -q 'no GPU time for platform linux' \
  && ok "lint budget-gpu-ms: GPU time measured on a platform the profile does not budget is a WARN" \
  || no "lint gpu linux: rc=$rc $(state_of budget-gpu-ms) $(ev_of budget-gpu-ms)"
# white-reserved: the cap on the near-white share, not only white outside the core
jq '.luminance.near_white_fraction = 0.05' "$L/good.stats.json" > "$TMP/white.stats.json"
lint --recipe "$G_R" --inspect "$G_I" --stats "$TMP/white.stats.json"; rc=$?
[ $rc -eq 1 ] && [ "$(ids_in FAIL)" = white-reserved ] && ev_of white-reserved | grep -q 'profile cap 0.02: above the cap' \
  && ok "lint white-reserved: a near-white share above the profile cap FAILs" || no "lint white cap: rc=$rc FAIL=$(ids_in FAIL) $(ev_of white-reserved)"
# palette-values grades greys: the bad fixture's extra colour is an achromatic near-white
lint --recipe "$G_R" --inspect "$G_I" --stats "$L/bad-palette-values.stats.json"
ev_of palette-values | grep -q '#F4F4F4 grey share 0.02: luma 0.9569 outside every value band' \
  && ok "lint palette-values: an achromatic (grey) colour is graded against the value bands" || no "lint grey: $(ev_of palette-values)"
# tier-parity: a lower tier that adds a layer FAILs (the bad fixture swaps a role)
jq '.quality_tiers.Low.layers += [{"name": "flash", "role": "flash"}]' "$L/good.stats.json" > "$TMP/adds.stats.json"
lint --recipe "$G_R" --inspect "$G_I" --stats "$TMP/adds.stats.json"; rc=$?
[ $rc -eq 1 ] && [ "$(ids_in FAIL)" = tier-parity ] && ev_of tier-parity | grep -q 'Low adds layer flash (flash) that Medium does not have' \
  && ok "lint tier-parity: a lower tier that adds a layer FAILs" || no "lint parity adds: rc=$rc FAIL=$(ids_in FAIL) $(ev_of tier-parity)"
lint --recipe "$G_R" --inspect "$G_I" --stats "$L/bad-tier-parity.stats.json"
ev_of tier-parity | grep -q 'Low swaps layer glow from role glow to flash' \
  && ok "lint tier-parity: a lower tier that swaps a layer role FAILs and names it" || no "lint parity swap: $(ev_of tier-parity)"
# golden-histogram: anchors from the profile golden.dir or --golden, nearest anchor, documented metric
lint --recipe "$G_R" --inspect "$G_I" --stats "$L/good.stats.json"
ev_of golden-histogram | grep -q 'from ../golden (profile golden.dir), 8 bins, metric total variation ; ember-burst: distance 0.02 ; frost-nova: distance 0.36 ; nearest ember-burst at 0.02' \
  && [ "$(q .inputs.golden)" = null ] \
  && ok "lint golden-histogram: profile golden.dir anchors, total variation distance, nearest anchor graded" \
  || no "lint golden evidence: $(ev_of golden-histogram)"
lint --recipe "$G_R" --inspect "$G_I" --stats "$L/good.stats.json" --golden "$FX/golden/frost-nova"; rc=$?
[ $rc -eq 1 ] && [ "$(ids_in FAIL)" = golden-histogram ] && [ "$(q .inputs.golden)" = "$FX/golden/frost-nova" ] \
  && ev_of golden-histogram | grep -q 'nearest frost-nova at 0.36, profile max 0.25' \
  && ok "lint --golden <one anchor dir>: overrides the profile dir, recorded in inputs.golden, FAILs when that anchor is far" \
  || no "lint --golden one anchor: rc=$rc FAIL=$(ids_in FAIL) $(ev_of golden-histogram)"
cp "$PROFILE" "$TMP/moved-profile.json"
run "$STYLE" lint --style "$TMP/moved-profile.json" --recipe "$G_R" --stats "$L/good.stats.json"; rc=$?
[ $rc -eq 0 ] && [ "$(state_of golden-histogram)" = NOT_AVAILABLE ] && ev_of golden-histogram | grep -q 'profile golden.dir ../golden is not a directory' \
  && ok "lint: a profile golden.dir that does not exist leaves golden-histogram NOT_AVAILABLE" \
  || no "lint golden dir missing: rc=$rc $(state_of golden-histogram) $(ev_of golden-histogram)"
run "$STYLE" lint --style "$TMP/moved-profile.json" --recipe "$G_R" --stats "$L/good.stats.json" --golden "$FX/golden"; rc=$?
[ $rc -eq 0 ] && [ "$(state_of golden-histogram)" = PASS ] \
  && ok "lint --golden <anchors dir>: every <anchor>/histogram.json read, nearest within the profile max" \
  || no "lint --golden dir: rc=$rc $(row_of golden-histogram)"
mkdir -p "$TMP/golden16/wide"
jq '.method.bins.count = 16 | .aggregate.bins = [range(16) | 1]' "$FX/golden/ember-burst/histogram.json" > "$TMP/golden16/wide/histogram.json"
run "$STYLE" lint --style "$PROFILE" --recipe "$G_R" --stats "$L/good.stats.json" --golden "$TMP/golden16"; rc=$?
[ $rc -eq 1 ] && [ "$(ids_in FAIL)" = golden-histogram ] && ev_of golden-histogram | grep -q "wide: 16 bins, not comparable ; no anchor has the capture's 8 bins" \
  && ok "lint golden-histogram: anchors with other bins are not compared; none comparable FAILs" \
  || no "lint golden bins: rc=$rc $(ev_of golden-histogram)"
mkdir -p "$TMP/golden-bad/broken"
printf '{"schema": "rpg-factory.vfx-luma-histogram/1", "method": {"bins": {"count": 4}}, "aggregate": {"bins": [1, 1, 1, 1, 1, 1, 1, 1]}}\n' > "$TMP/golden-bad/broken/histogram.json"
run "$STYLE" lint --style "$PROFILE" --recipe "$G_R" --stats "$L/good.stats.json" --golden "$TMP/golden-bad"; rc=$?
[ $rc -eq 1 ] && [ "$(ids_in FAIL)" = golden-histogram ] && ev_of golden-histogram | grep -q 'broken: histogram.json method.bins.count 4 is not the 8 aggregate bins' \
  && ok "lint golden-histogram: an anchor whose method.bins.count is not its bin count FAILs" || no "lint golden bad anchor: rc=$rc $(ev_of golden-histogram)"
# layer-count and brightness-area grade against the effect's importance tier
jq '(.meta.tags) |= map(if startswith("tier:") then "tier:ambient" else . end)' "$G_R" > "$TMP/ambient.vfxrecipe.json"
lint --recipe "$TMP/ambient.vfxrecipe.json" --stats "$L/good.stats.json"
[ "$(state_of layer-count)" = FAIL ] && [ "$(state_of brightness-area)" = FAIL ] \
  && ev_of layer-count | grep -q 'tier ambient band 1..3' && ev_of brightness-area | grep -q 'tier ambient cap 0.02' \
  && ok "lint layer-count and brightness-area: the same capture FAILs as an ambient effect (tier bands from the recipe tier tag)" \
  || no "lint ambient tier: $(state_of layer-count) $(state_of brightness-area) $(ev_of layer-count)"

# -- exit 3: a required input missing, unreadable or not of its format
exit3() {  # exit3 <label> <grep pattern for stderr> -- <vfx_style args...>
  local label=$1 pat=$2; shift 3
  run "$STYLE" "$@"; local rc=$?
  if [ $rc -eq 3 ] && [ ! -s "$TMP/o.json" ] && grep -qE "$pat" "$TMP/err"; then ok "exit 3: $label"
  else no "exit 3: $label rc=$rc err=$(head -c 200 "$TMP/err")"; fi
}
exit3 "recipe file missing" 'recipe .*cannot read' -- lint --style "$PROFILE" --recipe "$TMP/missing.json"
exit3 "style file missing" 'style .*cannot read' -- lint --style "$TMP/missing.json" --recipe "$G_R"
exit3 "style is not a profile (a recipe)" 'not a vfx-style profile' -- lint --style "$G_R" --recipe "$G_R"
exit3 "--stats with another schema id (an inspect file)" 'stats .*schema is' -- lint --style "$PROFILE" --recipe "$G_R" --stats "$G_I"
exit3 "--inspect with another schema id (a stats file)" 'inspect .*schema is' -- lint --style "$PROFILE" --recipe "$G_R" --inspect "$L/good.stats.json"
exit3 "--spec of another kind (a vfx-style artifact)" 'spec .*kind is' -- lint --style "$PROFILE" --recipe "$G_R" --spec "$PROFILE_MD"
exit3 "--style of another kind (a vfx-spec artifact)" 'style .*kind is' -- lint --style "$L/good.vfx-spec.md" --recipe "$G_R"
printf 'not json {' > "$TMP/garbage.vfxrecipe.json"
exit3 "recipe is not JSON" 'recipe .*not JSON' -- lint --style "$PROFILE" --recipe "$TMP/garbage.vfxrecipe.json"
exit3 "show: style file missing" 'style .*cannot read' -- show --style "$TMP/missing.json"
exit3 "--golden that is not a directory" 'golden .*not a directory' -- lint --style "$PROFILE" --recipe "$G_R" --golden "$TMP/no-golden"
jq '.layer_count.primary.min = 9' "$PROFILE" > "$TMP/bad-layers.json"
exit3 "style with a malformed capture v2 field (layer_count.primary min above max)" \
  'missing or malformed: layer_count.primary \(min 9 > max 6\)' -- lint --style "$TMP/bad-layers.json" --recipe "$G_R"
jq '.perf_budgets.windows.Ultra = {"max_gpu_ms_p95": 1}' "$PROFILE" > "$TMP/bad-perf.json"
exit3 "show: style with a perf_budgets quality tier that is not High, Medium or Low" \
  'perf_budgets.windows \(an object keyed by quality tier: High, Medium, Low\)' -- show --style "$TMP/bad-perf.json"
exit3 "style with an unparsable vfx_graph" "missing or malformed: vfx_graph \('latest' is not a major.minor version\)" \
  -- lint --style "$L/bad-profile-vfx-graph.style.json" --recipe "$G_R"
exit3 "style whose palette ramp names a colour not in its element's colors" \
  'missing or malformed: palette.elements.fire.ramp \(names not in its colors: ember_glow\)' \
  -- lint --style "$L/bad-profile-ramp.style.json" --recipe "$G_R"
exit3 "show: style whose palette ramp names an unknown colour" 'palette.elements.fire.ramp' -- show --style "$L/bad-profile-ramp.style.json"
exit3 "luminance ramp out of luma order" \
  "palette.elements.fire-ramp.ramp \(ramp_order luminance needs strictly ascending Rec. 709 luma Y', got ember #4A1A0F Y'=0.139, body #EE9A45 Y'=0.650, edge #B5441F Y'=0.350, core #F6E6C8 Y'=0.907\)" \
  -- lint --style "$L/bad-profile-ramp-order.style.json" --recipe "$G_R"
exit3 "show: luminance ramp out of luma order" 'ramp_order luminance needs strictly ascending' -- show --style "$L/bad-profile-ramp-order.style.json"
jq '.palette.elements["fire-ramp"].ramp = ["ember", "ember", "body", "core"]' "$LUMA_PROFILE" > "$TMP/ramp-equal.json"
exit3 "luminance ramp with an equal luma (a colour listed twice)" 'ramp_order luminance needs strictly ascending' -- show --style "$TMP/ramp-equal.json"
jq '.palette.elements["fire-ramp"].ramp_order = "over-life"' "$L/bad-profile-ramp-order.style.json" > "$TMP/ramp-overlife.json"
run "$STYLE" show --style "$TMP/ramp-overlife.json"; rc=$?
[ $rc -eq 0 ] && ok "the same colours out of luma order are valid as an over-life ramp (the luma order binds only ramp_order luminance)" || no "over-life ramp: rc=$rc $(head -c 200 "$TMP/err")"
jq '.palette.elements["fire-ramp"].ramp_order = "random"' "$LUMA_PROFILE" > "$TMP/ramp-unknown.json"
exit3 "an element with an unknown ramp_order" 'palette.elements.fire-ramp.ramp_order \(over-life or luminance' -- show --style "$TMP/ramp-unknown.json"
exit3 "style with a malformed band (hdr_intensity.primary min above max)" \
  'missing or malformed: hdr_intensity.primary \(min 4.0 > max 1.0\)' \
  -- lint --style "$L/bad-profile-band.style.json" --recipe "$G_R"

# -- exit 2: usage
exit2() {  # exit2 <label> -- <vfx_style args...>
  local label=$1; shift 2
  run "$STYLE" "$@"; local rc=$?
  if [ $rc -eq 2 ] && [ ! -s "$TMP/o.json" ] && grep -q 'Usage:' "$TMP/err"; then ok "exit 2: $label"
  else no "exit 2: $label rc=$rc err=$(head -c 200 "$TMP/err")"; fi
}
exit2 "no command" --
exit2 "unknown command" -- grade --style "$PROFILE"
exit2 "unknown option" -- lint --style "$PROFILE" --recipe "$G_R" --budget x
exit2 "option without a value" -- lint --style "$PROFILE" --recipe
exit2 "option followed by another option" -- lint --style --recipe "$G_R"
exit2 "option given twice" -- lint --style "$PROFILE" --recipe "$G_R" --recipe "$G_R"
exit2 "lint without --recipe" -- lint --style "$PROFILE"
exit2 "show without --style" -- show
exit2 "show with a lint option" -- show --style "$PROFILE" --recipe "$G_R"
run "$STYLE" --help; rc=$?
[ $rc -eq 0 ] && grep -q 'Usage:' "$TMP/o.json" && ok "--help prints the usage, exit 0" || no "--help: rc=$rc"

# -- the VFX Graph text adapter
GX="$FX/vfxgraph"; GSTATS="$GX/Captures/Sparks/stats.json"
adapt() { rm -f "$TMP/o.json" "$TMP/err"; py "$ADAPTER" "$@" > "$TMP/o.json" 2>"$TMP/err"; }
adapt "$GX" Assets/VFX/Sparks/Sparks.vfx --stats "$GSTATS"; rc=$?
[ "$(q .guid)" = 9e1d2c3b4a5f60718293a4b5c6d7e8f9 ] && [ "$(q .resource)" = Sparks ] && [ "$(q .relative_path)" = Assets/VFX/Sparks/Sparks.vfx ] \
  && ok "adapter: asset GUID from the .meta, resource name and project-relative path" || no "adapter guid: rc=$rc $(head -c 300 "$TMP/o.json") $(head -c 200 "$TMP/err")"
[ "$(q '[.systems[].capacity] | join(",")')" = 64,128 ] && [ "$(q '[.systems[].data_type] | join(",")')" = Particle,ParticleStrip ] \
  && [ "$(q '.fields.max_particles + " " + (.fields.particle_systems | tostring)')" = "192 2" ] \
  && ok "adapter: system capacities 64 and 128 (a particle and a strip system), total 192" || no "adapter capacities: $(q .systems) $(q .fields)"
[ "$(q '.references | [.textures[0], .shaders[0], .subgraphs[0], .builtin[0]] | join(",")')" = "8aafaa78fe944854997fef757ff4ba72,5c6d7e8f9a0b1c2d3e4f5a6b7c8d9e0f,3b1f0c6e2a9d4e7f8a5b6c7d8e9f0a1b,0000000000000000e000000000000000" ] \
  && [ "$(q '[.. | strings | select(. == "7d4c867f6b72b714dbb5fd1780afe208")] | length')" = 0 ] \
  && ok "adapter: referenced GUIDs grouped (texture, Shader Graph, subgraph, built-in), script GUIDs left out" || no "adapter references: $(q .references)"
[ "$(q '.stats.schema + " " + (.stats.alive_peak | tostring) + " " + .stats.camera + " " + .stats.lighting + " " + (.stats.seed | tostring)')" = "cuvara.vfx-capture/1 150 gameplay dusk 1234" ] \
  && [ "$(q '.recipe.sha256')" = "$(q '.stats.recipe_sha256')" ] && [ "$(q '.comparisons | join(",")')" = "stats.effect,stats.systems.capacity,stats.recipe_sha256" ] \
  && ok "adapter: stats read and bound to the asset (effect, capacities, recipe SHA-256)" || no "adapter stats: $(q .stats) $(q .comparisons)"
[ $rc -eq 1 ] && [ "$(q .state)" = HUMAN_REQUIRED ] && q '.reasons[0]' | grep -q 'spec budget missing' \
  && ok "adapter: without a budget the asset is HUMAN_REQUIRED (exit 1)" || no "adapter no budget: rc=$rc state=$(q .state)"
printf '{"max_particles":256,"max_systems":2,"max_alive":200}\n' > "$TMP/budget.json"
adapt "$GX" Assets/VFX/Sparks/Sparks.vfx --stats "$GSTATS" --budget-json "$TMP/budget.json"; rc=$?
[ $rc -eq 0 ] && [ "$(q .state)" = PASS ] && [ "$(q '.comparisons | join(",")')" = "stats.effect,stats.systems.capacity,stats.recipe_sha256,max_particles,max_systems,max_alive" ] \
  && ok "adapter: inside the budget is PASS (exit 0) with every comparison" || no "adapter budget PASS: rc=$rc state=$(q .state) $(q .reasons)"
printf '{"max_particles":256,"max_systems":2,"max_alive":100}\n' > "$TMP/budget-alive.json"
adapt "$GX" Assets/VFX/Sparks/Sparks.vfx --stats "$GSTATS" --budget-json "$TMP/budget-alive.json"; rc=$?
[ $rc -eq 1 ] && [ "$(q .state)" = FAIL ] && q '.reasons | join(" ")' | grep -q 'alive.peak exceeds' \
  && ok "adapter: alive.peak above max_alive is FAIL" || no "adapter alive FAIL: rc=$rc $(q .reasons)"
printf '{"max_particles":100,"max_systems":1}\n' > "$TMP/budget-small.json"
adapt "$GX" Assets/VFX/Sparks/Sparks.vfx --budget-json "$TMP/budget-small.json"; rc=$?
[ $rc -eq 1 ] && [ "$(q .state)" = FAIL ] && [ "$(q '.reasons | length')" = 2 ] \
  && ok "adapter: capacity and system count above the budget are FAIL" || no "adapter capacity FAIL: rc=$rc $(q .reasons)"
jq '.recipe_sha256 = "0000000000000000000000000000000000000000000000000000000000000000"' "$GSTATS" > "$TMP/stats-other.json"
adapt "$GX" Assets/VFX/Sparks/Sparks.vfx --stats "$TMP/stats-other.json" --budget-json "$TMP/budget.json"; rc=$?
[ $rc -eq 1 ] && [ "$(q .state)" = FAIL ] && q '.reasons | join(" ")' | grep -q 'recipe_sha256' \
  && ok "adapter: stats of another recipe are FAIL (recapture)" || no "adapter recipe hash: rc=$rc $(q .reasons)"
jq '.systems[1].capacity = 256' "$GSTATS" > "$TMP/stats-caps.json"
adapt "$GX" Assets/VFX/Sparks/Sparks.vfx --stats "$TMP/stats-caps.json" --budget-json "$TMP/budget.json"; rc=$?
[ $rc -eq 1 ] && [ "$(q .state)" = FAIL ] && q '.reasons | join(" ")' | grep -q 'capacities' \
  && ok "adapter: stats whose capacities differ from the asset are FAIL" || no "adapter capacities mismatch: rc=$rc $(q .reasons)"
printf '{"max_particles":256,"max_systems":2}\n' > "$TMP/budget-asset.json"
adapt "$GX" --guid 9e1d2c3b4a5f60718293a4b5c6d7e8f9 --budget-json "$TMP/budget-asset.json"; rc=$?
[ $rc -eq 0 ] && [ "$(q .relative_path)" = Assets/VFX/Sparks/Sparks.vfx ] && ok "adapter: --guid finds the asset through its .meta" \
  || no "adapter --guid: rc=$rc $(q .relative_path) $(q .reasons)"
adapt "$TMP/no-project" Assets/VFX/x.vfx; rc=$?
[ $rc -eq 1 ] && [ "$(q .state)" = NOT_AVAILABLE ] && ok "adapter: a missing project is NOT_AVAILABLE" || no "adapter no project: rc=$rc $(q .state)"
adapt "$FX" particle-system.prefab; rc=$?
[ $rc -eq 1 ] && [ "$(q .state)" = NOT_AVAILABLE ] && q '.reasons[0]' | grep -q 'unity.py' \
  && ok "adapter: a Shuriken prefab is NOT_AVAILABLE and points to unity.py" || no "adapter prefab: rc=$rc $(q .reasons)"

# -- skills: graded self-critique (plain greps: no network, no Unity)
VG="$ROOT/skills/vfx-graph"; VS="$ROOT/skills/vfx"; CRIT="$VG/references/critique.md"; TECH="$VS/references/techniques.md"; TP="$ROOT/THIRD-PARTY.md"
PL="$VS/references/production-loop.md"
[ -f "$CRIT" ] && [ -f "$TECH" ] && ok "skills: vfx-graph critique.md and vfx techniques.md exist" || no "skills: critique.md or techniques.md missing"
[ ! -e "$VG/references/vfxgraph-review.md" ] && ! grep -q 'vfxgraph-review' "$VG/SKILL.md" \
  && ok "skills: vfxgraph-review.md is gone (folded into critique.md) and SKILL.md no longer names it" || no "skills: vfxgraph-review.md still present or named"
if [ -f "$CRIT" ]; then
  grep -qE '^#+ .*\bA\b' "$CRIT" && grep -qE '^#+ .*\bB\b' "$CRIT" && grep -qE '^#+ .*\bD\b' "$CRIT" \
    && grep -q 'PASS' "$CRIT" && grep -q 'WARN' "$CRIT" && grep -q 'FAIL' "$CRIT" \
    && ok "skills: critique.md has sections A, B and D and the grades PASS, WARN, FAIL" || no "skills: critique.md lacks section A, B or D or a grade word"
  grep -q 'scenario-labs' "$CRIT" && grep -q 'MIT' "$CRIT" && grep -q 'THIRD-PARTY' "$CRIT" && grep -q '17\.6' "$CRIT" \
    && ok "skills: critique.md names scenario-labs, MIT, THIRD-PARTY.md and the 17.6 version note" || no "skills: critique.md lacks source, MIT, THIRD-PARTY.md or version note"
else no "skills: critique.md sections (file missing)"; no "skills: critique.md source (file missing)"; fi
if [ -f "$TECH" ]; then
  grep -qiE 'source' "$TECH" && grep -qE 'vuthelong|scenario-labs' "$TECH" && grep -q 'THIRD-PARTY' "$TECH" \
    && ok "skills: techniques.md names its sources and THIRD-PARTY.md" || no "skills: techniques.md names no source or THIRD-PARTY.md"
else no "skills: techniques.md sources (file missing)"; fi
[ -f "$TP" ] && grep -q 'scenario-labs/skills' "$TP" && grep -q 'vuthelong/unity-csharp-skills' "$TP" && grep -q 'LucaBiada/vfxagent' "$TP" && grep -q 'MIT' "$TP" \
  && ok "skills: THIRD-PARTY.md names scenario-labs/skills, vuthelong/unity-csharp-skills and LucaBiada/vfxagent with MIT" || no "skills: THIRD-PARTY.md lacks a source or MIT"
grep -q 'critique.md' "$VG/SKILL.md" && grep -qi 'reference frame' "$VG/SKILL.md" && grep -q 'PASS, WARN or FAIL' "$VG/SKILL.md" && grep -q 'never a pass' "$VG/SKILL.md" \
  && ok "skills: vfx-graph SKILL.md idiom 7 requires the graded critique against reference frames" || no "skills: vfx-graph SKILL.md lacks the graded critique requirement"
grep -q 'critique.md' "$PL" && grep -qi 'reference frame' "$PL" && grep -q 'never a' "$PL" && grep -q 'FAIL, ungraded' "$PL" \
  && grep -q 'critique.md' "$VS/SKILL.md" && grep -q 'techniques.md' "$VS/SKILL.md" \
  && ok "skills: vfx production-loop.md and SKILL.md require the graded critique against reference frames before the owner review" || no "skills: vfx loop lacks the graded critique requirement"

# -- approve-record for a vfx-asset (scripts/assetgen/approval.py): after the owner's explicit yes the run lead records
# vfx-visual-review for the asset's current revision. These runs need git (and ssh-keygen for the signed commit), so they
# run outside the no-subprocess sandbox (PYTHONPATH unset), on a git copy of the done plan fixture under $TMP.
APPROVAL="$ROOT/scripts/assetgen/approval.py"; VPLAN="$ROOT/scripts/vfx/vfx_plan.py"; TRACE="$ROOT/scripts/checks/artifact-trace.py"
host() { env -u PYTHONPATH python3 -B "$@"; }
AW="$TMP/approve"; AA="$AW/done/authoring"; ASSET="$AA/vfx/assets/fire-bolt.md"; AREG="$AW/registry.json"
mkdir -p "$AW"; cp -R "$FX/plan/done" "$AW/done"
rm -f "$AA/approvals/VFX-asset-001/visual-review.json"
# the four fixture references of fire-bolt are draft without records from the first commit on: artifact-trace refuses
# every later record when any commit deleted a file under approvals/ (approval is not immutable)
for ph in anticipation contact spread decay; do
  rm -rf "$AA/approvals/fire-bolt-$ph-fixture"
  sed -i 's/"status": "approved"/"status": "draft"/' "$AA/vfx/references/fire-bolt-$ph-fixture/ref.json"
done
# the delivery record before the review: status reviewed, binding_values true (artifact-trace then requires the gate)
host - "$ASSET" <<'PY'
import json, re, sys
p = sys.argv[1]; text = open(p, encoding="utf-8").read()
obj = json.loads(re.match(r"---json\n(.*?)\n---\n", text, re.S).group(1))
obj["status"] = "reviewed"; obj["binding_values"] = True
open(p, "w", encoding="utf-8", newline="\n").write("---json\n" + json.dumps(obj, indent=2) + "\n---\n")
PY
agit() { git -C "$AA" -c commit.gpgsign=false -c core.autocrlf=false "$@"; }
agit init -q && agit config user.name "Fixture Person" && agit config user.email fixture@example.invalid \
  && agit add -A && agit commit -qm "fixture authoring repo" || no "approve-record: git fixture repo"
KEYOK=0
if command -v ssh-keygen >/dev/null && ssh-keygen -q -t ed25519 -N '' -f "$AW/approver" -C fixture-approver >/dev/null 2>&1; then KEYOK=1
  jq --arg key "$(cat "$AW/approver.pub")" '.domains.vfx.approvers = [{"principal": "fixture-approver", "ssh_public_key": $key}]' \
    "$ROOT/registry.json" > "$AREG"
else jq --arg key "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIFixtureKeyOnlyForTheRefusalCasesxxxxxxxxxxxx fixture" \
    '.domains.vfx.approvers = [{"principal": "fixture-approver", "ssh_public_key": $key}]' "$ROOT/registry.json" > "$AREG"; fi
jq '.domains.vfx.approvers[0].revoked = true' "$AREG" > "$AW/revoked.json"
jq '.domains.vfx.human_gates = []' "$AREG" > "$AW/nogate.json"
arec() { rm -f "$TMP/o.json" "$TMP/err"; host "$APPROVAL" approve-record "$@" > "$TMP/o.json" 2>"$TMP/err"; }
untouched() { [ -z "$(agit status --porcelain)" ]; }
vplan_review() { host "$VPLAN" --json --effect fire-bolt --root "$AA" --project "$AW/done/project" 2>/dev/null \
  | jq -r '[.steps[] | select(.id == "review") | .state][0]'; }
[ "$(vplan_review)" = NEEDS_APPROVAL ] && ok "approve-record: without a record the plan's review step is NEEDS_APPROVAL" \
  || no "approve-record: review step before the record is $(vplan_review)"
# refusals write nothing: no --by (exit 2), an agent name, the asset's agent author, an unregistered or revoked
# approver, an unregistered gate (exit 1)
arec --artifact "$ASSET" --registry "$AREG"; rc1=$?
arec --artifact "$ASSET" --by claude-opus --registry "$AREG"; rc2=$?
arec --artifact "$ASSET" --by author --registry "$AREG"; rc3=$?; grep -q 'agent author' "$TMP/err"; e3=$?
arec --artifact "$ASSET" --by Dana --registry "$AREG"; rc4=$?; grep -q "not a registered approver of domain vfx" "$TMP/err"; e4=$?
arec --artifact "$ASSET" --by fixture-approver --registry "$AW/revoked.json"; rc5=$?; grep -q "not a registered approver" "$TMP/err"; e5=$?
arec --artifact "$ASSET" --by fixture-approver --registry "$AW/nogate.json"; rc6=$?; grep -q "gate vfx-visual-review is not registered" "$TMP/err"; e6=$?
[ "$rc1 $rc2 $rc3 $e3 $rc4 $e4 $rc5 $e5 $rc6 $e6" = "2 1 1 0 1 0 1 0 1 0" ] && untouched \
  && ok "approve-record refuses no --by (exit 2), an agent name, the asset's agent author, an unregistered or revoked approver and an unregistered gate (exit 1); nothing written" \
  || no "approve-record refusals: $rc1 $rc2 $rc3/$e3 $rc4/$e4 $rc5/$e5 $rc6/$e6 $(head -c 300 "$TMP/err"; agit status --porcelain)"
# a wrong kind is refused: a document of a non-vfx kind and the gen-run's run.md
sed 's/"kind": "vfx-spec"/"kind": "gdd"/' "$AA/vfx/specs/fire-bolt.md" > "$TMP/gdd.md"
arec --artifact "$TMP/gdd.md" --by fixture-approver --registry "$AREG"; rc1=$?; grep -q "is a gdd 'VFX-spec-001', not a vfx-asset, vfx-style, vfx-direction or vfx-spec" "$TMP/err"; e1=$?
arec --artifact "$AA/assetgen/runs/fire-bolt-glow-001/run.md" --by fixture-approver --registry "$AREG"; rc2=$?; grep -q "is a gen-run .*, not a vfx-asset, vfx-style, vfx-direction or vfx-spec" "$TMP/err"; e2=$?
[ "$rc1 $e1 $rc2 $e2" = "1 0 1 0" ] && untouched \
  && ok "approve-record --artifact refuses a gdd and a gen-run (exit 1, not one of the four vfx kinds); nothing written" \
  || no "approve-record wrong kind: $rc1/$e1 $rc2/$e2 $(head -c 300 "$TMP/err"; agit status --porcelain)"
# the record: status approved, approvals/VFX-asset-001/vfx-visual-review-<rev>.json with rev = git blob of the asset
arec --artifact "$ASSET" --by fixture-approver --note "approved in Play mode" --registry "$AREG" --json; rc=$?
AREV=$(agit hash-object vfx/assets/fire-bolt.md); AREC="$AA/approvals/VFX-asset-001/vfx-visual-review-$AREV.json"
[ $rc -eq 0 ] && [ -f "$AREC" ] && [ "$(q .rev)" = "$AREV" ] && [ "$(q .changed)" = true ] \
  && [ "$(jq -c '[.artifact, .gate, .scope, .rev, .by, .note]' "$AREC")" = "[\"VFX-asset-001\",\"vfx-visual-review\",\"vfx\",\"$AREV\",\"fixture-approver\",\"approved in Play mode\"]" ] \
  && jq -e '.date | test("^[0-9]{4}-[0-9]{2}-[0-9]{2}$")' "$AREC" >/dev/null && grep -q '"status": "approved"' "$ASSET" \
  && [ "$(ls "$AA/approvals/VFX-asset-001")" = "vfx-visual-review-$AREV.json" ] \
  && ok "approve-record --artifact: vfx-asset status approved, record {artifact, gate vfx-visual-review, scope vfx, rev = git blob of the asset, date, by, note} at the artifact-trace path" \
  || no "approve-record write rc=$rc $(head -c 300 "$TMP/err"; head -c 300 "$TMP/o.json"; ls "$AA/approvals/VFX-asset-001" 2>&1)"
[ "$(vplan_review)" = DONE ] && ok "approve-record: the written record completes the plan's review step (step 7 DONE)" \
  || no "approve-record: review step after the record is $(vplan_review)"
arec --artifact "$ASSET" --by fixture-approver --note "approved in Play mode" --registry "$AREG"; rc1=$?
grep -q "^kept vfx/assets/fire-bolt.md: status approved" "$TMP/o.json"; e1=$?
arec --artifact "$ASSET" --by fixture-approver --note "another note" --registry "$AREG"; rc2=$?; grep -q "is never overwritten" "$TMP/err"; e2=$?
[ "$rc1 $e1 $rc2 $e2" = "0 0 1 0" ] && [ "$(jq -r .note "$AREC")" = "approved in Play mode" ] \
  && ok "approve-record: the same record again is a no-op (asset kept), another note for that revision is refused" \
  || no "approve-record immutability: $rc1/$e1 $rc2/$e2 $(head -c 300 "$TMP/err")"
trace_line() { host "$TRACE" "$AA" --registry "$AREG" 2>&1 | grep ' VFX-asset-001 ' | head -1; }
got=$(trace_line)
[ "$got" = "HUMAN_REQUIRED VFX-asset-001 approval present but not committed/signed" ] \
  && ok "artifact-trace: the uncommitted record is HUMAN_REQUIRED (present but not committed/signed)" || no "artifact-trace before commit: $got"
if [ $KEYOK -eq 1 ] && agit add vfx/assets/fire-bolt.md approvals/VFX-asset-001 \
   && agit -c gpg.format=ssh -c user.signingkey="$AW/approver" commit -S -qm "Approve VFX-asset-001 vfx-visual-review" >/dev/null 2>&1; then
  got=$(trace_line)
  [ "$got" = "PASS VFX-asset-001 trace and approvals verified" ] \
    && ok "artifact-trace: the record committed with the approver's SSH signature passes (trace and approvals verified)" \
    || no "artifact-trace after the signed commit: $got"
  [ "$(vplan_review)" = DONE ] && ok "approve-record: the committed record keeps step 7 DONE" || no "review step after commit: $(vplan_review)"
else echo "SKIP  artifact-trace with a signed approval commit: ssh-keygen or git SSH signing unavailable"; fi

# -- approve-record --reference: the person's approval of a reference board. The four fixture refs of fire-bolt were set to
# draft without records before the fixture commit (the plan's look-target step counts them again only with a person's record).
HR="$AA/vfx/references"; HREFS=(--reference "$HR/fire-bolt-anticipation-fixture/ref.json" --reference "$HR/fire-bolt-contact-fixture/ref.json" \
  --reference "$HR/fire-bolt-spread-fixture/ref.json" --reference "$HR/fire-bolt-decay-fixture/ref.json")
# the registry with the fixture approver's key: a reference record counts only when it is committed and signed by that key
# (artifact-trace's rule, applied by vfx_plan)
vplan_look() { RPG_FACTORY_REGISTRY="$AREG" host "$VPLAN" --json --effect fire-bolt --root "$AA" --project "$AW/done/project" 2>/dev/null \
  | jq -r '[.steps[] | select(.id == "look-target") | .state][0]'; }
vplan_look_evidence() { RPG_FACTORY_REGISTRY="$AREG" host "$VPLAN" --json --effect fire-bolt --root "$AA" --project "$AW/done/project" 2>/dev/null \
  | jq -r '[.steps[] | select(.id == "look-target") | .evidence[]] | join("\n")'; }
[ "$(vplan_look)" = NEEDS_APPROVAL ] && ok "approve-record --reference: four draft refs leave look-target NEEDS_APPROVAL" \
  || no "approve-record --reference: look-target before is $(vplan_look)"
jq '.human_gates |= map(select(.id != "vfx-reference-approval"))' "$AREG" > "$AW/noreforgate.json"
arec "${HREFS[@]}" --registry "$AREG"; rc1=$?
arec "${HREFS[@]}" --by claude-opus --registry "$AREG"; rc2=$?
arec "${HREFS[@]}" --by Dana --registry "$AREG"; rc3=$?; grep -q "not a registered approver of domain vfx" "$TMP/err"; e3=$?
arec "${HREFS[@]}" --by fixture-approver --registry "$AW/revoked.json"; rc4=$?; grep -q "not a registered approver" "$TMP/err"; e4=$?
arec "${HREFS[@]}" --by fixture-approver --registry "$AW/noreforgate.json"; rc5=$?; grep -q "gate vfx-reference-approval is not registered" "$TMP/err"; e5=$?
arec --artifact "$ASSET" "${HREFS[@]}" --by fixture-approver --registry "$AREG"; rc6=$?
arec --reference "$ASSET" --by fixture-approver --registry "$AREG"; rc7=$?; grep -q "is not a reference" "$TMP/err"; e7=$?
arec --reference "$HR/fire-bolt-contact-fixture/ref.json" --reference "$ASSET" --by fixture-approver --registry "$AREG"; rc8=$?
arec --reference "$AA/vfx/references/nope/ref.json" --by fixture-approver --registry "$AREG"; rc9=$?; grep -q "is not a file" "$TMP/err"; e9=$?
[ "$rc1 $rc2 $rc3 $e3 $rc4 $e4 $rc5 $e5 $rc6 $rc7 $e7 $rc8 $rc9 $e9" = "2 1 1 0 1 0 1 0 2 1 0 1 1 0" ] && untouched \
  && ok "approve-record --reference refuses no --by (2), an agent name, an unregistered or revoked approver, an unregistered gate, both --artifact and --reference (2), a non-ref file and a batch with one bad file (1); nothing written" \
  || no "approve-record --reference refusals: $rc1 $rc2 $rc3/$e3 $rc4/$e4 $rc5/$e5 $rc6 $rc7/$e7 $rc8 $rc9/$e9 $(head -c 300 "$TMP/err"; agit status --porcelain)"
arec "${HREFS[@]}" --by fixture-approver --note "board approved" --registry "$AREG" --json; rc=$?
CREV=$(agit hash-object vfx/references/fire-bolt-contact-fixture/ref.json); CREC="$AA/approvals/fire-bolt-contact-fixture/vfx-reference-approval-$CREV.json"
[ $rc -eq 0 ] && [ -f "$CREC" ] && [ "$(jq length "$TMP/o.json")" = 4 ] && [ "$(jq -r '[.[].changed] | all' "$TMP/o.json")" = true ] \
  && [ "$(jq -c '[.artifact, .gate, .scope, .rev, .by, .note]' "$CREC")" = "[\"fire-bolt-contact-fixture\",\"vfx-reference-approval\",\"vfx\",\"$CREV\",\"fixture-approver\",\"board approved\"]" ] \
  && jq -e '.date | test("^[0-9]{4}-[0-9]{2}-[0-9]{2}$")' "$CREC" >/dev/null \
  && [ "$(jq -r .status "$HR/fire-bolt-contact-fixture/ref.json")" = approved ] \
  && [ "$(agit diff --numstat -- vfx/references | awk '{a+=$1; d+=$2} END {print a "/" d}')" = "4/4" ] \
  && [ "$(ls "$AA/approvals/fire-bolt-decay-fixture")" = "vfx-reference-approval-$(agit hash-object vfx/references/fire-bolt-decay-fixture/ref.json).json" ] \
  && ok "approve-record --reference: four refs set to approved (only the status line changes), one record each {artifact = ref id, gate vfx-reference-approval, scope vfx, rev = git blob of the ref.json, date, by, note}" \
  || no "approve-record --reference write rc=$rc $(head -c 300 "$TMP/err"; head -c 300 "$TMP/o.json"; agit diff --numstat)"
# the records are on disk but not committed: vfx_plan applies artifact-trace's rule (committed and signed), so the board stays NEEDS_APPROVAL
[ "$(vplan_look)" = NEEDS_APPROVAL ] && vplan_look_evidence | grep -qF "approval present but not committed/signed" \
  && ok "approve-record --reference: the written, uncommitted records leave look-target NEEDS_APPROVAL (approval present but not committed/signed)" \
  || no "approve-record --reference: look-target after the write is $(vplan_look) $(vplan_look_evidence | head -c 300)"
arec "${HREFS[@]}" --by fixture-approver --note "board approved" --registry "$AREG"; rc1=$?
[ "$(grep -c '^kept ' "$TMP/o.json")" = 4 ]; e1=$?
arec "${HREFS[@]}" --by fixture-approver --note "another note" --registry "$AREG"; rc2=$?; grep -q "is never overwritten" "$TMP/err"; e2=$?
[ "$rc1 $e1 $rc2 $e2" = "0 0 1 0" ] && [ "$(jq -r .note "$CREC")" = "board approved" ] \
  && ok "approve-record --reference: the same records again are a no-op (four refs kept), another note is refused" \
  || no "approve-record --reference immutability: $rc1/$e1 $rc2/$e2 $(head -c 300 "$TMP/err")"
# only a person's record of this gate for the current bytes counts, and only when it is committed and signed: an unsigned
# commit of the records leaves the board NEEDS_APPROVAL (signature untrusted or invalid); a commit signed with the
# registry approver's key (the fixture key, as above) makes it DONE
if [ $KEYOK -eq 1 ]; then
  agit add -A && agit -c gpg.format=ssh -c user.signingkey="$AW/approver" commit -S -qm "fire-bolt approved references, signed" >/dev/null 2>&1 \
    || { KEYOK=0; no "approve-record --reference: signed git commit of the records"; }
fi
if [ $KEYOK -eq 0 ]; then
  agit add -A && agit commit -qm "fire-bolt approved references" >/dev/null 2>&1 || no "approve-record --reference: git commit of the records"
  [ "$(vplan_look)" = NEEDS_APPROVAL ] \
    && ok "vfx_plan look-target: the records in an unsigned commit leave look-target NEEDS_APPROVAL" \
    || no "look-target after the unsigned commit is $(vplan_look)"
  echo "SKIP  vfx_plan look-target DONE with a signed record commit: ssh-keygen or git SSH signing unavailable"
fi
DREC=$(ls "$AA"/approvals/fire-bolt-decay-fixture/*.json)
jq '.gate = "vfx-visual-review"' "$DREC" > "$TMP/d.json" && cp "$TMP/d.json" "$DREC"; s1=$(vplan_look)
agit checkout -q -- . && jq '.by = " "' "$DREC" > "$TMP/d.json" && cp "$TMP/d.json" "$DREC"; s2=$(vplan_look)
agit checkout -q -- . && jq '.author_kind = "agent"' "$DREC" > "$TMP/d.json" && cp "$TMP/d.json" "$DREC"; s3=$(vplan_look)
agit checkout -q -- .; s4=$(vplan_look)
if [ $KEYOK -eq 1 ]; then
  [ "$s1 $s2 $s3 $s4" = "NEEDS_APPROVAL NEEDS_APPROVAL NEEDS_APPROVAL DONE" ] \
    && ok "vfx_plan look-target: a record of another gate, without a person's name or by an agent does not count; the real, committed and signed one does" \
    || no "look-target record gate/person: $s1 $s2 $s3 $s4"
else
  [ "$s1 $s2 $s3 $s4" = "NEEDS_APPROVAL NEEDS_APPROVAL NEEDS_APPROVAL NEEDS_APPROVAL" ] \
    && ok "vfx_plan look-target: a record of another gate, without a person's name or by an agent does not count (no signing here: the real one stays NEEDS_APPROVAL too)" \
    || no "look-target record gate/person (unsigned): $s1 $s2 $s3 $s4"
fi
# an approved ref.json edited after its record is refused until it goes back to draft
printf '\n' >> "$HR/fire-bolt-decay-fixture/ref.json"
arec --reference "$HR/fire-bolt-decay-fixture/ref.json" --by fixture-approver --registry "$AREG"; rc=$?; grep -q "names another revision" "$TMP/err"; e=$?
[ "$rc $e" = "1 0" ] && [ "$(vplan_look)" = NEEDS_APPROVAL ] \
  && ok "approve-record --reference: an approved ref.json edited after its record is refused (names another revision); look-target is NEEDS_APPROVAL" \
  || no "approve-record --reference stale: $rc/$e $(head -c 300 "$TMP/err") $(vplan_look)"
agit checkout -q -- .

# -- approve-record --reference does not depend on the indentation of the status line: a ref.json written with 4 spaces
# and one written with tabs are set to approved, only that line changes
for ind in "--indent 4" "--tab"; do
  nm="fire-bolt-indent-$([ "$ind" = "--tab" ] && echo tab || echo four)-fixture"
  mkdir -p "$HR/$nm"; jq $ind --arg id "$nm" '.id = $id | .status = "draft"' "$HR/fire-bolt-contact-fixture/ref.json" > "$HR/$nm/ref.json"
  cp "$HR/$nm/ref.json" "$TMP/ind-draft.json"
  arec --reference "$HR/$nm/ref.json" --by fixture-approver --registry "$AREG" --json; rc=$?
  IREV=$(agit hash-object "vfx/references/$nm/ref.json")
  [ $rc -eq 0 ] && [ "$(jq -r .status "$HR/$nm/ref.json")" = approved ] && [ -f "$AA/approvals/$nm/vfx-reference-approval-$IREV.json" ] \
    && [ "$(jq -r '.[0].rev' "$TMP/o.json")" = "$IREV" ] \
    && [ "$(diff "$TMP/ind-draft.json" "$HR/$nm/ref.json" | grep -c '^[<>]')" = 2 ] \
    && ok "approve-record --reference ($ind): the status line is set whatever its indentation; only that line changes" \
    || no "approve-record --reference ($ind) rc=$rc $(head -c 300 "$TMP/err")"
  rm -rf "$HR/$nm" "$AA/approvals/$nm"
done
untouched || no "approve-record --reference indentation cases left files behind: $(agit status --porcelain)"

# -- approve-record --artifact for a vfx-style profile, a vfx-direction and a vfx-spec (gate vfx-artifact-approval): the owner
# approved them in words, the run lead records it. A copy of the done plan whose profile, spec and a new direction are in review.
AX="$AW/artifact/authoring"; XP="$AW/artifact/project"; mkdir -p "$AW/artifact"; cp -R "$FX/plan/done/." "$AW/artifact/"
rm -rf "$AX/approvals/VFX-style-001"
mkdir -p "$AX/vfx/directions"
cp "$FX/approve/style-review.md" "$AX/vfx/style/vfx-style.md"; cp "$FX/approve/spec-review.md" "$AX/vfx/specs/fire-bolt.md"
cp "$FX/approve/direction-review.md" "$AX/vfx/directions/fire-bolt-direction.md"
xgit() { git -C "$AX" -c commit.gpgsign=false -c core.autocrlf=false "$@"; }
untouchedx() { [ -z "$(xgit status --porcelain)" ]; }
xgit init -q && xgit config user.name "Fixture Person" && xgit config user.email fixture@example.invalid \
  && xgit add -A && xgit commit -qm "fixture authoring repo with documents in review" || no "approve-record --artifact: git fixture repo"
XSTY="$AX/vfx/style/vfx-style.md"; XDIR="$AX/vfx/directions/fire-bolt-direction.md"; XSPEC="$AX/vfx/specs/fire-bolt.md"
vplan_style() { host "$VPLAN" --json --effect fire-bolt --root "$AX" --project "$XP" 2>/dev/null \
  | jq -r '[.steps[] | select(.id == "style") | .state][0]'; }
[ "$(vplan_style)" = NEEDS_APPROVAL ] && ok "approve-record --artifact: a profile in review is NEEDS_APPROVAL in the plan's style step" \
  || no "approve-record --artifact: style step before is $(vplan_style)"
jq '.human_gates |= map(select(.id != "vfx-artifact-approval"))' "$AREG" > "$AW/noartgate.json"
sed 's/"status": "review"/"status": "draft"/' "$XSTY" > "$TMP/draft-style.md"
bad=""
for f in "$XSTY" "$XDIR" "$XSPEC"; do
  arec --artifact "$f" --registry "$AREG"; r1=$?
  arec --artifact "$f" --by claude-opus --registry "$AREG"; r2=$?
  arec --artifact "$f" --by Dana --registry "$AREG"; r3=$?; grep -q "not a registered approver of domain vfx" "$TMP/err"; e3=$?
  arec --artifact "$f" --by fixture-approver --registry "$AW/revoked.json"; r4=$?; grep -q "not a registered approver" "$TMP/err"; e4=$?
  arec --artifact "$f" --by fixture-approver --registry "$AW/nogate.json"; r5=$?; grep -q "gate vfx-artifact-approval is not registered for domain vfx" "$TMP/err"; e5=$?
  arec --artifact "$f" --by fixture-approver --registry "$AW/noartgate.json"; r6=$?; grep -q "gate vfx-artifact-approval is not registered (registry human_gates)" "$TMP/err"; e6=$?
  got="$r1 $r2 $r3 $e3 $r4 $e4 $r5 $e5 $r6 $e6"; [ "$got" = "2 1 1 0 1 0 1 0 1 0" ] || bad="$bad $(basename "$f"): $got"
done
arec --artifact "$TMP/draft-style.md" --by fixture-approver --registry "$AREG"; r7=$?; grep -q "is draft: only a vfx-style whose lifecycle reaches approved" "$TMP/err"; e7=$?
[ -z "$bad" ] && [ "$r7 $e7" = "1 0" ] && untouchedx \
  && ok "approve-record --artifact on a vfx-style, vfx-direction and vfx-spec refuses no --by (2), an agent name, an unregistered or revoked approver, an unregistered gate (domain and registry) and a draft (1); nothing written" \
  || no "approve-record --artifact refusals:$bad / draft $r7/$e7 $(head -c 300 "$TMP/err"; xgit status --porcelain)"
xcase() { # kind file artifact-id repo-relative-path
  arec --artifact "$2" --by fixture-approver --note "approved in chat" --registry "$AREG" --json; rc=$?
  xrev=$(xgit hash-object "$4"); xrec="$AX/approvals/$3/vfx-artifact-approval-$xrev.json"
  [ $rc -eq 0 ] && [ -f "$xrec" ] && [ "$(q .rev)" = "$xrev" ] && [ "$(q .changed)" = true ] \
    && [ "$(jq -c '[.artifact, .gate, .scope, .rev, .by, .note]' "$xrec")" = "[\"$3\",\"vfx-artifact-approval\",\"vfx\",\"$xrev\",\"fixture-approver\",\"approved in chat\"]" ] \
    && jq -e '.date | test("^[0-9]{4}-[0-9]{2}-[0-9]{2}$")' "$xrec" >/dev/null && grep -q '"status": "approved"' "$2" \
    && [ "$(xgit diff --numstat -- "$4" | awk '{print $1 "/" $2}')" = "1/1" ] \
    && [ "$(ls "$AX/approvals/$3")" = "vfx-artifact-approval-$xrev.json" ] \
    && ok "approve-record --artifact: $1 status approved (one line changes), record {artifact $3, gate vfx-artifact-approval, scope vfx, rev = git blob, date, by, note}" \
    || no "approve-record --artifact $1 rc=$rc $(head -c 300 "$TMP/err"; head -c 300 "$TMP/o.json"; ls "$AX/approvals/$3" 2>&1)"
}
xcase vfx-style "$XSTY" VFX-style-001 vfx/style/vfx-style.md
xcase vfx-direction "$XDIR" VFX-direction-001 vfx/directions/fire-bolt-direction.md
xcase vfx-spec "$XSPEC" VFX-spec-001 vfx/specs/fire-bolt.md
[ "$(vplan_style)" = DONE ] && ok "vfx_plan: the approved profile with its vfx-artifact-approval record makes the style step DONE" \
  || no "vfx_plan style step after the record is $(vplan_style)"
SREC=$(ls "$AX"/approvals/VFX-style-001/*.json); cp "$SREC" "$TMP/style-record.json"; rm -f "$SREC"
[ "$(vplan_style)" = NEEDS_APPROVAL ] && ok "vfx_plan: the approved profile without its record is not DONE (NEEDS_APPROVAL)" \
  || no "vfx_plan style step without the record is $(vplan_style)"
cp "$TMP/style-record.json" "$SREC"
arec --artifact "$XSTY" --by fixture-approver --note "approved in chat" --registry "$AREG"; rc1=$?
grep -q "^kept vfx/style/vfx-style.md: status approved" "$TMP/o.json"; e1=$?
arec --artifact "$XSTY" --by fixture-approver --note "another note" --registry "$AREG"; rc2=$?; grep -q "is never overwritten" "$TMP/err"; e2=$?
[ "$rc1 $e1 $rc2 $e2" = "0 0 1 0" ] && [ "$(vplan_style)" = DONE ] \
  && ok "approve-record --artifact: the same profile record again is a no-op (kept), another note for that revision is refused" \
  || no "approve-record --artifact immutability: $rc1/$e1 $rc2/$e2 $(head -c 300 "$TMP/err")"
# artifact-trace accepts the record exactly as it accepts vfx-visual-review: pending until the signed commit, then verified
xtrace() { host "$TRACE" "$AX" --registry "$AREG" 2>&1 | grep " $1 " | head -1; }
got=$(xtrace VFX-style-001)
[ "$got" = "HUMAN_REQUIRED VFX-style-001 approval present but not committed/signed" ] \
  && ok "artifact-trace: the uncommitted vfx-artifact-approval record of a profile is HUMAN_REQUIRED (present but not committed/signed)" \
  || no "artifact-trace before the commit: $got"
if [ $KEYOK -eq 1 ] && xgit add vfx/style/vfx-style.md approvals/VFX-style-001 \
   && xgit -c gpg.format=ssh -c user.signingkey="$AW/approver" commit -S -qm "Approve VFX-style-001 vfx-artifact-approval" >/dev/null 2>&1; then
  got=$(xtrace VFX-style-001)
  [ "$got" = "PASS VFX-style-001 trace and approvals verified" ] \
    && ok "artifact-trace: the vfx-artifact-approval record committed with the approver's SSH signature passes (trace and approvals verified)" \
    || no "artifact-trace after the signed commit: $got"
  [ "$(vplan_style)" = DONE ] && ok "vfx_plan: the committed profile record keeps the style step DONE" || no "style step after commit: $(vplan_style)"
else echo "SKIP  artifact-trace with a signed vfx-artifact-approval commit: ssh-keygen or git SSH signing unavailable"; fi
# an approved document edited after its record is refused (the record names another revision)
cp "$XSPEC" "$TMP/spec-approved.md"; printf '\n' >> "$XSPEC"
arec --artifact "$XSPEC" --by fixture-approver --registry "$AREG"; rc=$?; grep -q "names another revision" "$TMP/err"; e=$?
cp "$TMP/spec-approved.md" "$XSPEC"
[ "$rc $e" = "1 0" ] && ok "approve-record --artifact: an approved vfx-spec edited after its record is refused (names another revision)" \
  || no "approve-record --artifact stale: $rc/$e $(head -c 300 "$TMP/err")"

# -- the status edit is re-parsed: a front matter whose top-level status shares a line with other keys (flow style) and
# whose nested status sits on its own line is never reported approved while the top-level status is not
FLOW="$AX/vfx/directions/fire-bolt-flow.md"; cp "$FX/approve/flow-direction-review.md" "$FLOW"
fm() { sed -e '1d' -e '$d' "$1"; }
fm "$FLOW" | jq -S -c '.status = "approved"' > "$TMP/flow-expected.json"
arec --artifact "$FLOW" --by fixture-approver --note "flow style" --registry "$AREG" --json; rc=$?
FREV=$(xgit hash-object vfx/directions/fire-bolt-flow.md); FREC="$AX/approvals/VFX-direction-002/vfx-artifact-approval-$FREV.json"
[ $rc -eq 0 ] && [ -f "$FREC" ] && [ "$(jq -r .rev "$FREC")" = "$FREV" ] \
  && [ "$(fm "$FLOW" | jq -r .status)" = approved ] && [ "$(fm "$FLOW" | jq -r .spec.status)" = nested-keep ] \
  && [ "$(fm "$FLOW" | jq -S -c .)" = "$(cat "$TMP/flow-expected.json")" ] \
  && ok "approve-record --artifact: a flow-style front matter ends with the top-level status approved, the nested status unchanged, every other value equal; the record names those bytes" \
  || no "approve-record --artifact flow-style rc=$rc $(head -c 300 "$TMP/err"; fm "$FLOW" | head -c 300)"
FRD="$AX/vfx/references/fire-bolt-flow-status-fixture"; mkdir -p "$FRD"; cp "$FX/approve/flow-ref.json" "$FRD/ref.json"
arec --reference "$FRD/ref.json" --by fixture-approver --registry "$AREG"; rc=$?; grep -q "is not the top-level status" "$TMP/err"; e=$?
[ "$rc $e" = "1 0" ] && cmp -s "$FX/approve/flow-ref.json" "$FRD/ref.json" && [ ! -e "$AX/approvals/fire-bolt-flow-status-fixture" ] \
  && ok "approve-record --reference: a ref.json whose status rewrite is ambiguous (nested status line, top-level status shares a line) is refused; file unchanged, no record written" \
  || no "approve-record --reference flow-style: $rc/$e $(head -c 300 "$TMP/err"; ls "$AX/approvals/fire-bolt-flow-status-fixture" 2>&1)"
rm -rf "$FRD"

# -- approval.py repin: upstream pins are exact blob ids that include the status line, so approving an upstream changes its
# blob and the document pinned to it is stale until repin rewrites the rev (and only the rev) to the current blob.
RP="$AW/repin"; mkdir -p "$RP/vfx/style" "$RP/vfx/directions"; RF="$FX/approve/repin"
cp "$RF/style.md" "$RP/vfx/style/vfx-style.md"; cp "$RF/direction.md" "$RP/vfx/directions/direction.md"
rgit() { git -C "$RP" -c commit.gpgsign=false -c core.autocrlf=false "$@"; }
rgit init -q && rgit config user.name "Fixture Person" && rgit config user.email fixture@example.invalid \
  && rgit add -A && rgit commit -qm "fixture repin repo" || no "repin: git fixture repo"
fmj() { awk 'NR > 1 && /^---/ { exit } NR > 1' "$1"; }  # the front JSON only (fm also keeps a document body)
rpn() { host "$APPROVAL" repin "$@" > "$TMP/o.txt" 2>"$TMP/err"; }
OLDREV=0000000000000000000000000000000000000001; RDIR="$RP/vfx/directions/direction.md"
# the profile goes review -> approved: its blob changes; the direction still pins the old one
sed 's/"status": "review"/"status": "approved"/' "$RF/style.md" > "$RP/vfx/style/vfx-style.md"
SBLOB=$(rgit hash-object vfx/style/vfx-style.md)
rpn --authoring "$RP" "$RDIR"; rc=$?
sed "s/$OLDREV/$SBLOB/" "$RF/direction.md" > "$TMP/direction-expected.md"
[ $rc -eq 0 ] && cmp -s "$RDIR" "$TMP/direction-expected.md" \
  && grep -q "^vfx/directions/direction.md: VFX-style-001 00000000 -> ${SBLOB:0:8}\$" "$TMP/o.txt" \
  && [ "$(rgit diff --numstat -- vfx/directions/direction.md | awk '{print $1 "/" $2}')" = "1/1" ] \
  && ok "repin: the direction's upstream rev becomes the profile's current blob; only that line changes, one line printed" \
  || no "repin rewrite rc=$rc $(head -c 300 "$TMP/err" "$TMP/o.txt"; rgit diff --stat)"
cp "$RDIR" "$TMP/direction-repinned.md"
rpn --authoring "$RP" "$RDIR"; rc=$?
[ $rc -eq 0 ] && [ "$(cat "$TMP/o.txt")" = unchanged ] && cmp -s "$RDIR" "$TMP/direction-repinned.md" \
  && ok "repin: a second run prints unchanged and leaves the file byte for byte as it was" \
  || no "repin idempotency rc=$rc $(head -c 300 "$TMP/err" "$TMP/o.txt")"
[ "$(fmj "$RDIR" | jq -r .status)" = review ] && [ ! -e "$RP/approvals" ] \
  && ok "repin: the direction's status is untouched and no approval record is written" \
  || no "repin touched a status or wrote a record: $(ls "$RP/approvals" 2>&1)"
# the authoring root defaults to the file's git work tree
sed "s/$SBLOB/$OLDREV/" "$RDIR" > "$TMP/direction-stale.md"; cp "$TMP/direction-stale.md" "$RDIR"
rpn "$RDIR"; rc=$?
[ $rc -eq 0 ] && cmp -s "$RDIR" "$TMP/direction-repinned.md" \
  && ok "repin: without --authoring the root is the file's git work tree" \
  || no "repin default root rc=$rc $(head -c 300 "$TMP/err" "$TMP/o.txt")"
# CRLF line endings stay: only the rev characters change (bytes built with python3: MSYS sed text mode strips CR)
py - "$RF/direction.md" "$RDIR" "$TMP/direction-crlf-expected.md" "$OLDREV" "$SBLOB" <<'PY2'
import sys
src, dst, exp, old, new = sys.argv[1:6]
raw = open(src, "rb").read().replace(b"\r\n", b"\n").replace(b"\n", b"\r\n")
open(dst, "wb").write(raw)
open(exp, "wb").write(raw.replace(old.encode(), new.encode()))
PY2
rpn --authoring "$RP" "$RDIR"; rc=$?
NCR=$(tr -cd '\r' < "$RDIR" | wc -c); NLF=$(tr -cd '\n' < "$RDIR" | wc -c)
[ $rc -eq 0 ] && cmp -s "$RDIR" "$TMP/direction-crlf-expected.md" && [ "$NCR" -gt 0 ] && [ "$NCR" = "$NLF" ] \
  && ok "repin: a CRLF document keeps its line endings; only the rev changes ($NCR CR in $NLF lines)" \
  || no "repin CRLF rc=$rc CR=$NCR LF=$NLF $(head -c 300 "$TMP/err" "$TMP/o.txt")"
cp "$TMP/direction-repinned.md" "$RDIR"
# refusals write nothing: an unknown upstream id (the known pin of the same file stays stale too), no front JSON, a duplicate id
cp "$RF/direction-unknown.md" "$RP/vfx/directions/direction-unknown.md"; cp "$RF/no-front.md" "$RP/vfx/directions/no-front.md"
rpn --authoring "$RP" "$RP/vfx/directions/direction-unknown.md"; rc1=$?; grep -q "upstream id VFX-ghost-999 resolves to no document" "$TMP/err"; e1=$?
cmp -s "$RF/direction-unknown.md" "$RP/vfx/directions/direction-unknown.md"; c1=$?
rpn --authoring "$RP" "$RP/vfx/directions/no-front.md"; rc2=$?; grep -q "no ---json front matter" "$TMP/err"; e2=$?
cp "$RP/vfx/style/vfx-style.md" "$RP/vfx/style/vfx-style-copy.md"
rpn --authoring "$RP" "$RDIR"; rc3=$?; grep -q "upstream id VFX-style-001 resolves to more than one document" "$TMP/err"; e3=$?
cmp -s "$TMP/direction-repinned.md" "$RDIR"; c3=$?
rm -f "$RP/vfx/style/vfx-style-copy.md" "$RP/vfx/directions/direction-unknown.md" "$RP/vfx/directions/no-front.md"
[ "$rc1 $e1 $c1 $rc2 $e2 $rc3 $e3 $c3" = "1 0 0 1 0 1 0 0" ] \
  && ok "repin: an unknown upstream id, a file without front JSON and a duplicate id exit 1 with a clear message; nothing is written" \
  || no "repin refusals: $rc1 $e1 $c1 $rc2 $e2 $rc3 $e3 $c3 $(head -c 300 "$TMP/err")"
# a refusal on the second FILE writes nothing, not even the first FILE's edit (every text is computed before the first write)
cp "$TMP/direction-stale.md" "$RDIR"; cp "$RF/direction-unknown.md" "$RP/vfx/directions/direction-unknown.md"
rpn --authoring "$RP" "$RDIR" "$RP/vfx/directions/direction-unknown.md"; rc=$?; grep -q "upstream id VFX-ghost-999 resolves to no document" "$TMP/err"; e=$?
cmp -s "$TMP/direction-stale.md" "$RDIR"; c=$?; cmp -s "$RF/direction-unknown.md" "$RP/vfx/directions/direction-unknown.md"; c2=$?
[ "$rc $e $c $c2" = "1 0 0 0" ] \
  && ok "repin: when the second FILE is refused the first stays unchanged (nothing is written)" \
  || no "repin partial write: $rc $e $c $c2 $(head -c 300 "$TMP/err")"
rm -f "$RP/vfx/directions/direction-unknown.md"; cp "$TMP/direction-repinned.md" "$RDIR"
rpn; rc=$?
[ $rc -eq 2 ] && ok "repin: no FILE is a usage error (exit 2)" || no "repin without FILE: exit $rc"

# chaining: the second FILE pins the first, whose status was edited and whose own rev moves in the same call; the second
# FILE is pinned to the first's edited blob (the bytes repin writes), not to the blob on disk before the call
SPD="$RP/vfx/specs"; SPF="$SPD/spec.md"; mkdir -p "$SPD"; cp "$RF/spec.md" "$SPF"
sed 's/"status": "review"/"status": "approved"/' "$TMP/direction-stale.md" > "$RDIR"
PREBLOB=$(rgit hash-object vfx/directions/direction.md)
rpn --authoring "$RP" "$RDIR" "$SPF"; rc=$?
DBLOB=$(rgit hash-object vfx/directions/direction.md)
sed "s/0000000000000000000000000000000000000003/$DBLOB/" "$RF/spec.md" > "$TMP/spec-expected.md"
[ $rc -eq 0 ] && [ "$DBLOB" != "$PREBLOB" ] && [ "$(fm "$RDIR" | jq -r '.upstream[0].rev')" = "$SBLOB" ] \
  && [ "$(fm "$RDIR" | jq -r .status)" = approved ] && cmp -s "$SPF" "$TMP/spec-expected.md" \
  && [ "$(wc -l < "$TMP/o.txt" | tr -d ' ')" = 2 ] && grep -q "^vfx/specs/spec.md: VFX-direction-001 00000000 -> ${DBLOB:0:8}\$" "$TMP/o.txt" \
  && ok "repin: a FILE that pins an earlier FILE of the same call is pinned to that FILE's edited blob" \
  || no "repin chaining rc=$rc pre=$PREBLOB post=$DBLOB $(head -c 300 "$TMP/err" "$TMP/o.txt")"
rm -rf "$SPD"; cp "$TMP/direction-repinned.md" "$RDIR"

# -- nothing was written: fixtures, scripts and the state dir are byte for byte as before
snapshot > "$TMP/after.txt"
if cmp -s "$TMP/before.txt" "$TMP/after.txt"; then ok "no script wrote a file: fixtures, scripts and state dir unchanged ($(wc -l < "$TMP/after.txt") entries)"
else no "files changed: $(diff "$TMP/before.txt" "$TMP/after.txt" | head -5)"; fi
[ ! -e "$RPG_FACTORY_STATE_DIR" ] && ok "no Factory state written (RPG_FACTORY_STATE_DIR absent)" || no "state written: $(ls -R "$RPG_FACTORY_STATE_DIR" | head -5)"

echo "vfx-production: $pass passed, $fail failed"
[ $fail -eq 0 ]
