#!/usr/bin/env python3
"""VFX style profile: print the resolved profile, or lint one effect against it.

Usage: vfx_style.py show --style <profile>
       vfx_style.py lint --style <profile> --recipe <file> [--inspect <file>] [--stats <file>] [--spec <file>]
                         [--golden <dir>]

<profile> is a vfx-style artifact (docs/schemas/kinds/vfx-style.schema.json): a .md file with a ---json front
matter, a .json artifact (its spec is the profile) or a .json spec body. show prints rpg-factory.vfx-style/1
{schema, source, artifact, profile}: the profile with its defaults filled in (timing.sum_tolerance_seconds 0.01,
textures.linear_textures [], textures.channel_packing {}, each palette element's ramp_order "over-life"), including
the optional timing.loop bands (onset, period, fade-out seconds and the fade-out to build-up ratio, graded by the
timing-loop row) and each element's ramp_order (over-life: the ramp is birth to death; luminance: the ramp lists the
colours by strictly ascending Rec. 709 luma, and a ramp that is not ascending is a profile error, exit 3).
lint reads the com.cuvara.vfx recipe
(<Name>.vfxrecipe.json, cuvara.vfx-recipe/1) and optionally the inspect result (cuvara.vfx-inspect/1), the capture
statistics (stats.json, cuvara.vfx-capture/1, or the final capture verb result), the effect's vfx-spec artifact
and the golden anchors (--golden: a folder of <anchor id>/histogram.json, rpg-factory.vfx-luma-histogram/1, or
one anchor folder; without it the profile golden.dir, relative to the profile file), and prints rpg-factory.vfx-lint/1
{schema, effect, style, inputs, element, tier, status, counts, rows}.
inputs is {recipe: {path, sha256}, inspect, stats: {path, sha256} or null, spec, golden}: the paths as given (null
when absent), the recipe's SHA-256 (of the file bytes, as in the recipe-hash rule) and the SHA-256 of the stats.json
bytes this run read (null without --stats). The two digests are the one place that binds a lint result to its recipe
and its capture: scripts/vfx/vfx_plan.py and the vfx-asset-style-lint check read them, and a stats.json overwritten at
the same path after the lint no longer matches. rows holds one row {id, state: PASS|FAIL|WARN|NOT_AVAILABLE,
evidence: [text]} per rule (scripts/vfx/vfx_lint_rules.py):
recipe-schema, vfx-graph-version, timing-sum, timing-ratios, timing-loop, hdr-intensity, palette, texture-size,
texture-flipbook-grid, texture-color-space, output-type, blend-mode, shader, budget-capacity, budget-systems,
budget-texture-memory, budget-alive, capture-conditions, recipe-hash, spec-match, and the capture v2 rows
layer-count, value-structure, white-reserved, palette-values, brightness-area, budget-gpu-ms, budget-overdraw,
tier-parity, golden-histogram. A rule is NOT_AVAILABLE when its optional input (an input file, a capture v2
field or the profile field it grades against) is absent, or when the recipe is of the other timing kind: timing-ratios
grades a one-shot recipe only and timing-loop a loop recipe (phases exactly onset, sustain, fade-out) only. The
effect names its element and tier in recipe meta.tags (element:<name>, tier:primary|secondary|ambient). Present capture-v2 measurements are validated before
grading: non-negative GPU/overdraw costs and draw counts, and fractions/luminances in [0, 1]. An invalid
measurement FAILs its row with the field and range, even when the profile sets no threshold for it.
Exit 0 = no FAIL, 1 = a FAIL, 3 = the style or recipe (or another named input) missing, unreadable or not of its
format, 2 = usage. Reads only the files it is given; writes nothing; no network; needs no Unity.
"""
import copy
import hashlib
import json
import os
import re
import sys

sys.dont_write_bytecode = True  # like vfx_plan.py: a run without -B writes no __pycache__ next to the scripts
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import vfx_lint_rules as rules  # noqa: E402

LINT_SCHEMA = "rpg-factory.vfx-lint/1"
SHOW_SCHEMA = "rpg-factory.vfx-style/1"
INSPECT_SCHEMA = "cuvara.vfx-inspect/1"
CAPTURE_SCHEMA = "cuvara.vfx-capture/1"
FRONT_RE = re.compile(r"\A---json\s*\n(.*?)\n---\s*(\n|\Z)", re.S)
PROFILE_REQUIRED = ("purpose", "assetgen_style", "vfx_graph", "palette", "hdr_intensity", "timing", "textures",
                    "outputs", "budgets", "capture")
OBJECT_FIELDS = {"palette": ("hue_tolerance_degrees", "elements"), "hdr_intensity": rules.TIERS,
                 "timing": rules.PHASES, "textures": ("max_size", "flipbook_grids", "color_space"),
                 "outputs": ("types", "blend_modes", "shaders"), "capture": ("camera", "lighting", "seed")}
BUDGET_FIELDS = ("max_alive_particles", "max_systems", "max_texture_memory_bytes")
COMMANDS = {"show": ("--style",), "lint": ("--style", "--recipe", "--inspect", "--stats", "--spec", "--golden")}
REQUIRED = {"show": ("--style",), "lint": ("--style", "--recipe")}


class InputError(Exception):
    """A named input is missing, unreadable or not of its format (exit 3)."""


def read_bytes(path, what):
    try:
        with open(path, "rb") as f:
            return f.read()
    except OSError as e:
        raise InputError("%s %s: cannot read (%s)" % (what, path, e.strerror or e))


def parse_doc(path, data, what):
    """A JSON object from a .json file or the ---json front matter of an artifact."""
    try:
        text = data.decode("utf-8-sig")
        m = FRONT_RE.match(text)
        obj = json.loads(m.group(1) if m else text)
    except (UnicodeDecodeError, ValueError) as e:
        raise InputError("%s %s: not JSON or a ---json artifact (%s)" % (what, path, e))
    if not isinstance(obj, dict):
        raise InputError("%s %s: not a JSON object" % (what, path))
    return obj


def artifact_body(obj, kind, path, what):
    """(spec body, artifact summary or None); an artifact of another kind is an InputError."""
    if isinstance(obj.get("spec"), dict) and "kind" in obj:
        if obj.get("kind") != kind:
            raise InputError("%s %s: artifact kind is %r, expected %s" % (what, path, obj.get("kind"), kind))
        info = {k: obj.get(k) for k in ("id", "kind", "status", "title")}
        if kind == "vfx-style":
            info["binding_values"] = obj.get("binding_values")
        return obj["spec"], info
    return obj, None


def is_number(v):
    return isinstance(v, (int, float)) and not isinstance(v, bool)


def band_problems(name, band, upper):
    """The shape problems of a {min, max} band: an object, numbers >= 0 (and <= upper when given), min <= max."""
    if not isinstance(band, dict):
        return ["%s (not an object with min and max)" % name]
    bad = [f for f in ("min", "max") if not is_number(band.get(f)) or band[f] < 0
           or (upper is not None and band[f] > upper)]
    if bad:
        limits = "a number >= 0" if upper is None else "a number in 0..%s" % upper
        return ["%s.%s (%s)" % (name, f, limits) for f in bad]
    if band["min"] > band["max"]:
        return ["%s (min %s > max %s)" % (name, band["min"], band["max"])]
    return []


def number_problem(name, value, low, high=None):
    """A problem text when value is not a number in low..high (high None: no upper limit), else None."""
    if not is_number(value) or value < low or (high is not None and value > high):
        return "%s (a number >= %s)" % (name, low) if high is None else "%s (a number in %s..%s)" % (name, low, high)
    return None


LOOP_BANDS = ("onset_seconds", "period_seconds", "fade_out_seconds")


def loop_problems(loop):
    """The shape problems of timing.loop: phases, three seconds bands (min <= max, period min > 0), the ratio."""
    if not isinstance(loop, dict):
        return ["timing.loop (not an object)"]
    out = []
    if loop.get("phases") != list(rules.LOOP_PHASES):
        out.append("timing.loop.phases (exactly %s)" % ", ".join(rules.LOOP_PHASES))
    for name in LOOP_BANDS:
        if name not in loop:
            out.append("timing.loop.%s" % name)
            continue
        out += band_problems("timing.loop.%s" % name, loop[name], None)
    period = loop.get("period_seconds")
    if isinstance(period, dict) and is_number(period.get("min")) and period["min"] <= 0:
        out.append("timing.loop.period_seconds.min (a number > 0)")
    p = number_problem("timing.loop.max_fade_out_to_build_up_ratio", loop.get("max_fade_out_to_build_up_ratio"), 0)
    return out + ([p] if p else [])


def ramp_order_problems(name, el):
    """The problems of an element's ramp_order: an unknown value, or a luminance ramp not strictly ascending in luma."""
    order = el.get("ramp_order", "over-life")
    if order not in ("over-life", "luminance"):
        return ["palette.elements.%s.ramp_order (over-life or luminance, got %r)" % (name, order)]
    if order != "luminance":
        return []
    lumas = [(c, el["colors"][c], rules.luma(rules.hex_rgb(el["colors"][c]))) for c in el["ramp"]]
    if all(a[2] < b[2] for a, b in zip(lumas, lumas[1:])):
        return []
    return ["palette.elements.%s.ramp (ramp_order luminance needs strictly ascending Rec. 709 luma Y', got %s)"
            % (name, ", ".join("%s %s Y'=%.3f" % x for x in lumas))]


def capture_v2_problems(body):
    """The shape problems of the optional profile fields the capture v2 rows read (vfx_lint_rules.py docstring)."""
    out = []
    for key, upper in (("layer_count", None), ("brightness_area", None)):
        if key not in body:
            continue
        if not isinstance(body[key], dict):
            out.append("%s (an object per tier: %s)" % (key, ", ".join(rules.TIERS)))
            continue
        for tier in rules.TIERS:
            band = body[key].get(tier)
            if key == "layer_count":
                out += band_problems("%s.%s" % (key, tier), band, upper) if tier in body[key] else ["%s.%s" % (key, tier)]
            else:
                out += [p for p in [number_problem("%s.%s.max" % (key, tier), band.get("max") if isinstance(band, dict) else None, 0)] if p]
    if "value_structure" in body:
        vs = body["value_structure"]
        p = number_problem("value_structure.min_core_to_fringe_ratio", vs.get("min_core_to_fringe_ratio") if isinstance(vs, dict) else None, 1)
        out += [p] if p else []
    if "white_reserved" in body:
        wr = body["white_reserved"] if isinstance(body["white_reserved"], dict) else {}
        p = number_problem("white_reserved.max_near_white_fraction", wr.get("max_near_white_fraction"), 0, 1)
        out += [p] if p else []
        if "max_outside_core_fraction" in wr:
            p = number_problem("white_reserved.max_outside_core_fraction", wr["max_outside_core_fraction"], 0, 1)
            out += [p] if p else []
    if "value_bands" in body:
        bands = body["value_bands"]
        if not isinstance(bands, list) or not bands:
            out.append("value_bands (a list of {name, min, max} bands)")
        else:
            for i, b in enumerate(bands):
                if not isinstance(b, dict) or not isinstance(b.get("name"), str) or not b["name"]:
                    out.append("value_bands.%d.name" % i)
                else:
                    out += band_problems("value_bands.%s" % b["name"], b, 1)
    if "perf_budgets" in body:
        pb = body["perf_budgets"]
        if not isinstance(pb, dict) or not pb:
            out.append("perf_budgets (one platform at least)")
        else:
            for platform, cells in pb.items():
                if not isinstance(cells, dict) or not cells or not set(cells) <= set(rules.QUALITY_TIERS):
                    out.append("perf_budgets.%s (an object keyed by quality tier: %s)" % (platform, ", ".join(rules.QUALITY_TIERS)))
                    continue
                for tier, cell in cells.items():
                    keys = [k for k in ("max_gpu_ms_p95", "max_overdraw_p99") if isinstance(cell, dict) and k in cell]
                    if not keys:
                        out.append("perf_budgets.%s.%s (max_gpu_ms_p95 or max_overdraw_p99)" % (platform, tier))
                    out += [p for p in (number_problem("perf_budgets.%s.%s.%s" % (platform, tier, k), cell[k], 0) for k in keys) if p]
    if "golden" in body:
        g = body["golden"] if isinstance(body["golden"], dict) else {}
        p = number_problem("golden.max_histogram_distance", g.get("max_histogram_distance"), 0, 1)
        out += [p] if p else []
        if "dir" in g and (not isinstance(g["dir"], str) or not g["dir"]):
            out.append("golden.dir (a directory path, relative to the profile file)")
    return out


def golden_dir(opts, profile):
    """(dir, source) of the golden anchors: --golden, else the profile golden.dir relative to the profile file's
    folder, else (None, None). A --golden that is not a directory is an InputError."""
    if "--golden" in opts:
        if not os.path.isdir(opts["--golden"]):
            raise InputError("golden %s: not a directory" % opts["--golden"])
        return opts["--golden"], "--golden"
    rel = (profile.get("golden") or {}).get("dir")
    if not rel:
        return None, None
    return os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(opts["--style"])), rel)), "profile golden.dir"


def load_golden(opts, profile):
    """The golden context of the golden-histogram rule: None, or {dir, source, anchors: [(id, anchor, error)]}.
    A dir holding histogram.json is one anchor; otherwise every <dir>/<id>/histogram.json is one, sorted by id."""
    path, source = golden_dir(opts, profile)
    if path is None:
        return None
    shown = opts.get("--golden") or profile["golden"]["dir"]
    if not os.path.isdir(path):
        return {"dir": shown, "source": source, "anchors": [], "error": "%s %s is not a directory" % (source, shown)}
    if os.path.isfile(os.path.join(path, rules.GOLDEN_FILE)):
        found = [(os.path.basename(os.path.normpath(path)), os.path.join(path, rules.GOLDEN_FILE))]
    else:
        found = [(name, os.path.join(path, name, rules.GOLDEN_FILE)) for name in sorted(os.listdir(path))
                 if os.path.isfile(os.path.join(path, name, rules.GOLDEN_FILE))]
    anchors = []
    for name, file in found:
        try:
            anchors.append((name, parse_doc(file, read_bytes(file, "golden anchor"), "golden anchor"), None))
        except InputError as e:
            anchors.append((name, None, str(e)))
    return {"dir": shown, "source": source, "anchors": anchors}


def resolve_profile(path):
    obj = parse_doc(path, read_bytes(path, "style"), "style")
    body, info = artifact_body(obj, "vfx-style", path, "style")
    missing = [k for k in PROFILE_REQUIRED if k not in body]
    for key, fields in OBJECT_FIELDS.items():
        if key in body:
            if not isinstance(body[key], dict):
                missing.append("%s (not an object)" % key)
            else:
                missing += ["%s.%s" % (key, f) for f in fields if f not in body[key]]
    for key, names, upper in (("hdr_intensity", rules.TIERS, None), ("timing", rules.PHASES, 1)):
        if isinstance(body.get(key), dict):
            missing += [problem for name in names if name in body[key]
                        for problem in band_problems("%s.%s" % (key, name), body[key][name], upper)]
    if isinstance(body.get("timing"), dict) and "loop" in body["timing"]:
        missing += loop_problems(body["timing"]["loop"])
    if "vfx_graph" in body and rules.major_minor(body["vfx_graph"]) is None:
        missing.append("vfx_graph (%r is not a major.minor version)" % (body["vfx_graph"],))
    if isinstance(body.get("palette"), dict) and isinstance(body["palette"].get("elements"), dict):
        for name, el in body["palette"]["elements"].items():
            if not isinstance(el, dict) or not isinstance(el.get("colors"), dict) or \
                    not all(isinstance(v, str) and re.match(r"^#[0-9A-Fa-f]{6}$", v) for v in el["colors"].values()):
                missing.append("palette.elements.%s.colors (#RRGGBB values)" % name)
                continue
            ramp = el.get("ramp")
            if not isinstance(ramp, list) or not all(isinstance(c, str) for c in ramp):
                missing.append("palette.elements.%s.ramp (a list of colour names)" % name)
                continue
            unknown = [c for c in ramp if c not in el["colors"]]
            if unknown:
                missing.append("palette.elements.%s.ramp (names not in its colors: %s)" % (name, ", ".join(unknown)))
                continue
            missing += ramp_order_problems(name, el)
    budgets = body.get("budgets")
    if "budgets" in body and (not isinstance(budgets, dict) or not budgets):
        missing.append("budgets (one platform at least)")
    elif isinstance(budgets, dict):
        for platform, b in budgets.items():
            missing += ["budgets.%s.%s" % (platform, f) for f in BUDGET_FIELDS if not isinstance(b, dict) or f not in b]
    missing += capture_v2_problems(body)
    if missing:
        raise InputError("style %s: not a vfx-style profile, missing or malformed: %s" % (path, ", ".join(missing)))
    profile = copy.deepcopy(body)
    profile["timing"].setdefault("sum_tolerance_seconds", rules.DEFAULT_SUM_TOLERANCE)
    profile["textures"].setdefault("linear_textures", [])
    profile["textures"].setdefault("channel_packing", {})
    for el in profile["palette"]["elements"].values():
        el.setdefault("ramp_order", "over-life")
    return profile, info


def check_schema(obj, path, what, schema=None):
    if schema is not None and obj.get("schema") != schema:
        raise InputError("%s %s: schema is %r, expected %s" % (what, path, obj.get("schema"), schema))
    return obj


def load_input(path, what, schema=None):
    return check_schema(parse_doc(path, read_bytes(path, what), what), path, what, schema)


def parse(argv):
    if not argv or argv[0] not in COMMANDS:
        raise ValueError("first argument must be a command: %s" % ", ".join(COMMANDS))
    cmd, opts, i = argv[0], {}, 1
    while i < len(argv):
        x = argv[i]
        if x not in COMMANDS[cmd]:
            raise ValueError("%s: unknown argument %r" % (cmd, x))
        if i + 1 >= len(argv) or argv[i + 1].startswith("--"):
            raise ValueError("%s needs a value" % x)
        if x in opts:
            raise ValueError("%s given twice" % x)
        opts[x] = argv[i + 1]
        i += 2
    absent = [x for x in REQUIRED[cmd] if x not in opts]
    if absent:
        raise ValueError("%s needs %s" % (cmd, ", ".join(absent)))
    return cmd, opts


def lint(opts):
    profile, info = resolve_profile(opts["--style"])
    recipe_bytes = read_bytes(opts["--recipe"], "recipe")
    recipe = parse_doc(opts["--recipe"], recipe_bytes, "recipe")
    inspect = load_input(opts["--inspect"], "inspect", INSPECT_SCHEMA) if "--inspect" in opts else None
    stats, stats_ref = None, None
    if "--stats" in opts:
        stats_bytes = read_bytes(opts["--stats"], "stats")
        stats = check_schema(parse_doc(opts["--stats"], stats_bytes, "stats"), opts["--stats"], "stats", CAPTURE_SCHEMA)
        stats_ref = {"path": opts["--stats"], "sha256": hashlib.sha256(stats_bytes).hexdigest()}
    spec = None
    if "--spec" in opts:
        spec, _ = artifact_body(load_input(opts["--spec"], "spec"), "vfx-spec", opts["--spec"], "spec")
    ctx = {"profile": profile, "recipe": recipe, "recipe_bytes": recipe_bytes, "inspect": inspect, "stats": stats,
           "spec": spec, "golden": load_golden(opts, profile), "capture_v2_errors": rules.capture_v2_errors(stats)}
    rows = rules.run(ctx)
    counts = {s: sum(1 for r in rows if r["state"] == s) for s in ("PASS", "FAIL", "WARN", "NOT_AVAILABLE")}
    status = "FAIL" if counts["FAIL"] else "WARN" if counts["WARN"] else "PASS"
    return {
        "schema": LINT_SCHEMA,
        "effect": recipe.get("id"),
        "style": {"path": opts["--style"], "artifact": info},
        "inputs": {"recipe": {"path": opts["--recipe"], "sha256": rules.recipe_sha256(recipe_bytes)},
                   "inspect": opts.get("--inspect"), "stats": stats_ref, "spec": opts.get("--spec"),
                   "golden": opts.get("--golden")},
        "element": rules.tag_value(recipe, "element"),
        "tier": rules.effect_tier(ctx),
        "status": status,
        "counts": counts,
        "rows": rows,
    }


def main(argv):
    if argv and argv[0] in ("-h", "--help"):
        print(__doc__)
        return 0
    try:
        cmd, opts = parse(argv)
    except ValueError as e:
        print("vfx_style: %s\n%s" % (e, __doc__), file=sys.stderr)
        return 2
    try:
        if cmd == "show":
            profile, info = resolve_profile(opts["--style"])
            print(json.dumps({"schema": SHOW_SCHEMA, "source": opts["--style"], "artifact": info, "profile": profile}, indent=1))
            return 0
        result = lint(opts)
    except InputError as e:
        print("vfx_style: %s" % e, file=sys.stderr)
        return 3
    print(json.dumps(result, indent=1))
    return 1 if result["status"] == "FAIL" else 0


if __name__ == "__main__":
    for _stream in (sys.stdout, sys.stderr):  # Windows pipes default to cp1252: output is UTF-8 everywhere
        if hasattr(_stream, "reconfigure"):
            _stream.reconfigure(encoding="utf-8", errors="replace")
    sys.exit(main(sys.argv[1:]))
