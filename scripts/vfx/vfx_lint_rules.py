"""Lint rules of vfx_style.py: one function per rule, each returns one row {id, state, evidence}.

A rule reads the context built by vfx_style.py: the resolved style profile (vfx-style spec body), the recipe
(cuvara.vfx-recipe/1) and its bytes, and the optional inspect result (cuvara.vfx-inspect/1), capture statistics
(cuvara.vfx-capture/1) and vfx-spec body. A rule whose only input is absent is NOT_AVAILABLE. Where the recipe holds
the same fact, a rule falls back to it when the inspect result is absent and says so in its evidence (the inspect
result is authoritative: it also sees prefab overrides and VFX Graph defaults).

Conventions (com.cuvara.vfx Documentation~/AUTHORING.md, CAPTURE.md and Schemas~):
- the effect names its element and tier in recipe meta.tags as element:<name> and tier:<name>;
- recipe colour values are linear RGB, as VFX Graph stores them; for the hue test a colour is divided by its
  largest channel when that is above 1 (HDR) and encoded to sRGB, the space of the profile's #RRGGBB palette;
  a colour with an sRGB saturation below ACHROMATIC (white, grey, black) has no hue and is not graded;
- HDR intensity is log2 of the largest of r, g, b (the inspect hdr_colors intensity, Unity's HDR picker);
- the recipe hash is the SHA-256 of the recipe file bytes (inspect recipe.sha256, capture recipe_sha256).

Capture v2 statistics (cuvara.vfx-capture/1 stats.json; mirror docs/schemas/vfx-capture.schema.json). capture-v2 in
UnityVFX (5acbf99) emits exactly these names. Every capture v2 field (a top-level object) is optional: a measure the
capture could not take is left out, never written as a placeholder, and its row is NOT_AVAILABLE (WARN when only some
budgeted tiers lack it; per-tier overdraw is left out for six-way lit outputs, which URP cannot debug-render). Inside
a present object the mirror keeps its required lists (docs/schemas/vfx-capture.schema.json): luminance requires core,
lit_fraction, mean_lit, near_white_threshold, near_white_fraction, near_white_outside_core_fraction and histogram;
colour entries require srgb; hit, stage and each sequence require their listed fields. Only luminance.fringe and the per-tier
measures inside a quality pass (layers, gpu_ms, overdraw, draw_calls, ...) are optional subfields:
  luminance                                 measured over the High still frames against stage.png (a lit pixel has
                                            |dY'| >= 4/255; core = the lit pixels at or above the 80th percentile of
                                            their frame), in luma Y' = 0.2126 R' + 0.7152 G' + 0.0722 B' of the 8-bit
                                            sRGB-encoded channel values / 255, not linearized, alpha ignored: the
                                            measure of the golden histograms (authoring vfx/golden/luma_histogram.py),
                                            so the capture and the anchors compare
    .core                                   mean luminance of the effect's core region (0..1)
    .fringe                                 mean luminance of the lit pixels below the core (0..1); left out when
                                            every lit pixel is core
    .lit_fraction                           share of the frame's pixels the effect lights (0..1)
    .mean_lit                               mean luminance of those lit pixels (0..1)
    .near_white_threshold                   luminance at and above which a pixel counts as near-white (0.95; evidence)
    .near_white_fraction                    share of the lit pixels that are near-white (0..1)
    .near_white_outside_core_fraction       share of the lit pixels that are near-white and outside the core (0..1)
    .histogram                              luma histogram: 32 normalized equal-width bins over 0..1 (like the golden
                                            histograms), all High still frames; any bin count is normalized before use
  colors                                    dominant colours sampled from the frames: [{srgb: "#RRGGBB", share}]
  gpu_platform                              profile platform id the GPU timings were measured on (windows, android)
  quality_tiers.<High|Medium|Low>           one capture pass per quality tier (QUALITY_TIERS):
    .layers                                 render layers of the pass: [{name, role}]
    .gpu_ms.p50, .gpu_ms.p95                GPU milliseconds per frame (FrameTimingManager; the whole editor frame)
    .overdraw.p50, .overdraw.p99            overdraw per pixel per frame (URP overdraw debug pass); optional per tier
    .draw_calls                             draw calls of the effect
No lint row grades the fields below; the mirror names them as capture evidence for the critic and the owner's review:
  camera                                    may be client (the IndieRPGMMOAdventure gameplay camera)
  hit {time, source}                        the hit time the sequences use and where it came from
  stage {file, sha256}                      stage.png, the empty stage that is the baseline of every lit mask
  sequences[].frames[].lit_fraction, .strong_fraction
                                            lit and strong pixel shares of each sequence frame (strong: |dY'| >= 64/255)
  sequences[].contact                       the first frame with t >= hit.time and the frame after it;
                                            dropped = strong_fraction < 0.5 * next_strong_fraction and
                                            next_strong_fraction > 0.001, on the strong mask |dY'| >= 64/255
  play.camera_max_offset_m, .camera_residual_m, .impulses_fired, .distortion_tear_px_max
  play.scrambled_blocks_max, .scrambled_block_share_max
                                            stage blocks that moved without new light; share over the textured blocks
  play.tear                                 true when scrambled_block_share_max > 0.25
  bounds_coverage                           configured Manual bounds and lit_inside_fraction
  quality_tiers.<tier>.baseline_gpu_ms, .quality_scale, .spawn_rate_scale, .alive_peak, .timed_frames
Profile fields of these rows (all optional; docs/schemas/kinds/vfx-style.schema.json): layer_count.<tier> {min,
max}, value_structure.min_core_to_fringe_ratio, white_reserved {max_near_white_fraction,
max_outside_core_fraction}, value_bands [{name, min, max}], brightness_area.<tier>.max,
perf_budgets.<platform>.<quality tier> {max_gpu_ms_p95, max_overdraw_p99}, golden {max_histogram_distance, dir}.
The timing rows split by the kind of the recipe: a one-shot recipe is graded by timing-ratios (shares of anticipation,
impact, dissipation), a loop recipe (meta.phases exactly onset, sustain, fade-out) by timing-loop against the profile's
timing.loop (seconds bands of the onset, the period = the sustain seconds and the fade-out, and the largest fade-out to
onset + period ratio). The row of the other kind is NOT_AVAILABLE with the reason; timing-sum grades both.
<tier> is an importance tier (TIERS), <quality tier> a quality tier (QUALITY_TIERS).
Golden anchor: a folder <golden dir>/<anchor id>/ of an approved effect (authoring vfx/golden/, its anchor.json
rpg-factory.vfx-golden-anchor/1 names the capture) whose histogram.json (rpg-factory.vfx-luma-histogram/1) holds
method.bins.count and aggregate.bins, the normalized luma histogram of all its capture frames; the rule reads only
histogram.json.
"""
import colorsys
import fnmatch
import hashlib
import math
import numbers
import re

RECIPE_SCHEMA = "cuvara.vfx-recipe/1"
RECIPE_ID_RE = re.compile(r"^[a-z0-9][a-z0-9-]*$")
PHASES = ("anticipation", "impact", "dissipation")
LOOP_PHASES = ("onset", "sustain", "fade-out")  # a recipe or spec with exactly these phases, in this order, is a loop
TIERS = ("primary", "secondary", "ambient")
QUALITY_TIERS = ("High", "Medium", "Low")  # highest first; the tier names of com.cuvara.vfx effect files and VfxQuality
GOLDEN_SCHEMA = "rpg-factory.vfx-luma-histogram/1"
GOLDEN_FILE = "histogram.json"
ACHROMATIC = 0.1
DEFAULT_SUM_TOLERANCE = 0.01


def recipe_sha256(data):
    """The recipe hash: SHA-256 of the recipe file bytes (the recipe-hash rule and lint inputs.recipe.sha256)."""
    return hashlib.sha256(data).hexdigest()


def row(rule_id, state, evidence):
    return {"id": rule_id, "state": state, "evidence": evidence if isinstance(evidence, list) else [evidence]}


def is_num(v):
    return isinstance(v, numbers.Real) and not isinstance(v, bool) and math.isfinite(v)


def capture_v2_errors(stats):
    """Invalid *present* capture-v2 fields, keyed by their lint row. Missing fields remain unavailable.

    Validate before profile thresholds or arithmetic: a negative cost cannot pass a positive budget, and
    fractions/luminances outside [0, 1] are invalid measurements, not merely unusual artistic choices.
    The same ranges are declared in docs/schemas/vfx-capture.schema.json.
    """
    errors = {}
    if stats is None:
        return errors

    def invalid(ids, path, value, requirement):
        for rid in ids:
            errors.setdefault(rid, []).append("invalid capture field %s: must be %s; got %r" % (path, requirement, value))

    def number(ids, obj, key, path, upper=None, integer=False):
        if key not in obj:
            return
        value = obj[key]
        if not is_num(value) or value < 0 or (upper is not None and value > upper) or (integer and not isinstance(value, numbers.Integral)):
            requirement = "a finite number in [0, 1]" if upper == 1 else "a finite number >= 0"
            invalid(ids, path, value, "an integer >= 0" if integer else requirement)

    lum_rows = ("value-structure", "white-reserved", "brightness-area", "golden-histogram")
    if "luminance" in stats:
        lum = stats["luminance"]
        if not isinstance(lum, dict):
            invalid(lum_rows, "luminance", lum, "an object")
        else:
            for rid, keys in (("value-structure", ("core", "fringe")),
                              ("white-reserved", ("near_white_threshold", "near_white_fraction", "near_white_outside_core_fraction")),
                              ("brightness-area", ("mean_lit", "lit_fraction"))):
                for key in keys:
                    number((rid,), lum, key, "luminance." + key, upper=1)
            if "histogram" in lum and normalized(lum["histogram"]) is None:
                invalid(("golden-histogram",), "luminance.histogram", lum["histogram"],
                        "a list of at least two finite non-negative counts with a finite positive sum")
    if "colors" in stats:
        colors = stats["colors"]
        if not isinstance(colors, list):
            invalid(("palette-values",), "colors", colors, "an array")
        else:
            for i, color in enumerate(colors):
                if not isinstance(color, dict):
                    invalid(("palette-values",), "colors[%d]" % i, color, "an object")
                else:
                    number(("palette-values",), color, "share", "colors[%d].share" % i, upper=1)
    tier_rows = ("layer-count", "budget-gpu-ms", "budget-overdraw", "tier-parity")
    if "quality_tiers" in stats:
        tiers = stats["quality_tiers"]
        if not isinstance(tiers, dict):
            invalid(tier_rows, "quality_tiers", tiers, "an object")
        else:
            for tier, pas in tiers.items():
                path = "quality_tiers." + tier
                if tier not in QUALITY_TIERS:
                    invalid(("tier-parity",), path, pas, "a High, Medium or Low quality pass")
                elif not isinstance(pas, dict):
                    invalid(tier_rows, path, pas, "an object")
                else:
                    number(("tier-parity",), pas, "draw_calls", path + ".draw_calls", integer=True)
                    for field, rid, percentiles in (("gpu_ms", "budget-gpu-ms", ("p50", "p95")),
                                                    ("overdraw", "budget-overdraw", ("p50", "p99"))):
                        if field not in pas:
                            continue
                        metric = pas[field]
                        if not isinstance(metric, dict):
                            invalid((rid,), path + "." + field, metric, "an object")
                        else:
                            for pct in percentiles:
                                number((rid,), metric, pct, path + "." + field + "." + pct)
    return errors


def num_vec(v, sizes=(3, 4)):
    return isinstance(v, list) and len(v) in sizes and all(is_num(x) for x in v[:3])


def fmt(x):
    return ("%.4f" % x).rstrip("0").rstrip(".") if is_num(x) else str(x)


def major_minor(version):
    m = re.match(r"^\s*(\d+)\.(\d+)", str(version or ""))
    return "%s.%s" % (m.group(1), m.group(2)) if m else None


def meta(recipe):
    m = recipe.get("meta")
    return m if isinstance(m, dict) else {}


def tag_value(recipe, key):
    """The value of the first <key>:<value> tag of the recipe meta.tags, else None."""
    for tag in meta(recipe).get("tags") or []:
        if isinstance(tag, str) and tag.startswith(key + ":") and tag[len(key) + 1:]:
            return tag[len(key) + 1:]
    return None


def ops(recipe):
    return [op for op in recipe.get("ops") or [] if isinstance(op, dict)]


def colorish(name):
    n = str(name or "").lower()
    return "color" in n or "colour" in n


# ---- colour ------------------------------------------------------------------------------------------------

def hex_rgb(h):
    return tuple(int(h[i:i + 2], 16) / 255.0 for i in (1, 3, 5))


def srgb_encode(c):
    c = min(max(c, 0.0), 1.0)
    return 12.92 * c if c <= 0.0031308 else 1.055 * c ** (1 / 2.4) - 0.055


def linear_to_display(rgb):
    """Linear (possibly HDR) RGB to the LDR sRGB colour the HDR picker shows: divided by the peak above 1."""
    r, g, b = (max(float(x), 0.0) for x in rgb[:3])
    peak = max(r, g, b)
    if peak > 1:
        r, g, b = r / peak, g / peak, b / peak
    return srgb_encode(r), srgb_encode(g), srgb_encode(b)


def hue_sat(srgb):
    h, s, _v = colorsys.rgb_to_hsv(*srgb)
    return h * 360.0, s


def hue_distance(a, b):
    d = abs(a - b) % 360.0
    return min(d, 360.0 - d)


def peak(rgb):
    return max(float(x) for x in rgb[:3])


def walk_colors(value, path, out, force=False):
    """Collect (path, rgb) colour values: gradients (color_keys), and 3-4 number vectors under a colour name."""
    if isinstance(value, dict):
        keys = value.get("color_keys")
        if isinstance(keys, list):
            for j, key in enumerate(keys):
                if isinstance(key, dict) and num_vec(key.get("color")):
                    out.append(("%s.color_keys.%d" % (path, j), key["color"]))
            return
        for k, sub in value.items():
            walk_colors(sub, "%s.%s" % (path, k), out, force=colorish(k))
    elif force and num_vec(value):
        out.append((path, value))


def recipe_colors(recipe):
    out = []
    for op in ops(recipe):
        kind = op.get("op")
        if kind == "add_parameter":
            ptype = str(op.get("type", "")).replace(" ", "").lower()
            force = ptype in ("color", "gradient") or (ptype in ("vector3", "vector4") and colorish(op.get("name")))
            walk_colors(op.get("value"), str(op.get("id")), out, force=force)
        elif kind in ("add_context", "add_block", "add_operator", "use_subgraph"):
            walk_colors(op.get("slots"), str(op.get("id")), out)
        elif kind == "set_slot":
            walk_colors(op.get("value"), str(op.get("slot")), out, force=colorish(op.get("slot")))
        elif kind == "set_output":
            walk_colors(op.get("gradient"), "%s.gradient" % op.get("node"), out)
    return out


# ---- recipe facts used when the inspect result is absent ------------------------------------------------------

def is_render_output(ctx_type):
    """True for a context type that renders particles (VFX*Output); an output event (VFXOutputEvent) sends events
    to scripts and renders nothing, so it is not graded as an output."""
    t = str(ctx_type or "")
    return "Output" in t and "OutputEvent" not in t


def recipe_outputs(recipe):
    """[{id, type, blend_mode}] of the output contexts the recipe adds, blend mode after later ops (None if unset)."""
    outs = {}
    for op in ops(recipe):
        kind = op.get("op")
        if kind == "add_context" and is_render_output(op.get("type")):
            settings = op.get("settings") if isinstance(op.get("settings"), dict) else {}
            outs[op.get("id")] = {"id": op.get("id"), "type": op.get("type"), "blend_mode": settings.get("blendMode")}
        elif kind == "set_output" and op.get("node") in outs and op.get("blend_mode"):
            outs[op["node"]]["blend_mode"] = op["blend_mode"]
        elif kind == "set_setting" and op.get("node") in outs and op.get("name") == "blendMode":
            outs[op["node"]]["blend_mode"] = op.get("value")
    return list(outs.values())


def recipe_systems(recipe):
    """{context id: capacity or None} of the Initialize contexts (one per particle system)."""
    caps = {}
    for op in ops(recipe):
        kind = op.get("op")
        if kind == "add_context" and "Initialize" in str(op.get("type", "")):
            settings = op.get("settings") if isinstance(op.get("settings"), dict) else {}
            caps[op.get("id")] = settings.get("capacity")
        elif kind == "set_setting" and op.get("node") in caps and op.get("name") == "capacity":
            caps[op["node"]] = op.get("value")
    return caps


def recipe_flipbooks(recipe):
    """(path, value) of every flipBookSize slot value the recipe sets."""
    found = []

    def walk(value, path):
        if isinstance(value, dict):
            for k, sub in value.items():
                if str(k).lower() == "flipbooksize":
                    found.append(("%s.%s" % (path, k), sub))
                else:
                    walk(sub, "%s.%s" % (path, k))

    for op in ops(recipe):
        kind = op.get("op")
        if kind in ("add_context", "add_block", "add_operator"):
            walk(op.get("slots"), str(op.get("id")))
        elif kind == "set_slot" and str(op.get("slot", "")).split(".")[-1].lower() == "flipbooksize":
            found.append((str(op.get("slot")), op.get("value")))
    return found


def particle_systems(inspect):
    return [s for s in inspect.get("systems") or [] if isinstance(s, dict) and s.get("capacity") is not None]


# ---- rules -------------------------------------------------------------------------------------------------

def rule_recipe_schema(ctx):
    recipe, ev, bad = ctx["recipe"], [], False
    if recipe.get("schema") == RECIPE_SCHEMA:
        ev.append("schema %s" % RECIPE_SCHEMA)
    else:
        bad = True
        ev.append("schema is %r, expected %s" % (recipe.get("schema"), RECIPE_SCHEMA))
    rid = recipe.get("id")
    if isinstance(rid, str) and RECIPE_ID_RE.match(rid):
        ev.append("id %s" % rid)
    else:
        bad = True
        ev.append("id %r is not kebab-case (^[a-z0-9][a-z0-9-]*$)" % (rid,))
    if not isinstance(recipe.get("ops"), list):
        bad = True
        ev.append("ops is not a list")
    return row("recipe-schema", "FAIL" if bad else "PASS", ev)


def rule_vfx_graph(ctx):
    want = ctx["profile"]["vfx_graph"]
    have = recipe_ver = ctx["recipe"].get("vfx_graph")
    if major_minor(want) is None:  # resolve_profile rejects it; a rule never grades against an unparsable target
        return row("vfx-graph-version", "FAIL", ["profile vfx_graph %r is not a major.minor version" % (want,)])
    if have is None:
        state, ev = "WARN", ["recipe has no vfx_graph; profile targets %s" % want]
    elif major_minor(have) is None:
        return row("vfx-graph-version", "FAIL", ["recipe vfx_graph %r is not a major.minor version; profile targets %s"
                                                 % (recipe_ver, want)])
    elif major_minor(have) == major_minor(want):
        state, ev = "PASS", ["recipe vfx_graph %s matches profile %s" % (recipe_ver, want)]
    else:
        return row("vfx-graph-version", "FAIL", ["recipe vfx_graph %s, profile targets %s" % (recipe_ver, want)])
    for name, doc in (("inspect", ctx["inspect"]), ("capture", ctx["stats"])):
        if doc is None:
            continue
        ver = doc.get("vfx_graph")
        if ver is None:
            ev.append("%s has no vfx_graph" % name)
        elif major_minor(ver) == major_minor(want):
            ev.append("%s vfx_graph %s matches" % (name, ver))
        else:
            state = "WARN"
            ev.append("%s ran on vfx_graph %s, profile targets %s (re-run on the target version)" % (name, ver, want))
    return row("vfx-graph-version", state, ev)


def phase_seconds(recipe):
    """(duration, {phase name: seconds summed}, errors)."""
    m, errs = meta(recipe), []
    duration = m.get("duration_seconds")
    if not is_num(duration) or duration <= 0:
        errs.append("recipe meta.duration_seconds is missing or not positive")
        duration = None
    phases = m.get("phases")
    if not isinstance(phases, list) or not phases:
        errs.append("recipe meta.phases is missing or empty")
        return duration, {}, errs
    sums = {}
    for p in phases:
        if not isinstance(p, dict) or not isinstance(p.get("name"), str) or not is_num(p.get("seconds")):
            errs.append("phase %r needs a name and seconds" % (p,))
            continue
        sums[p["name"]] = sums.get(p["name"], 0.0) + float(p["seconds"])
    return duration, sums, errs


def sum_tolerance(profile):
    tol = profile["timing"].get("sum_tolerance_seconds")
    return float(tol) if is_num(tol) else DEFAULT_SUM_TOLERANCE


def rule_timing_sum(ctx):
    duration, sums, errs = phase_seconds(ctx["recipe"])
    if errs:
        return row("timing-sum", "FAIL", errs)
    total, tol = sum(sums.values()), sum_tolerance(ctx["profile"])
    ok = abs(total - duration) <= tol + 1e-9
    return row("timing-sum", "PASS" if ok else "FAIL",
               "phase seconds sum to %s, meta.duration_seconds %s (tolerance %s s)" % (fmt(total), fmt(duration), fmt(tol)))


def is_loop_recipe(recipe):
    """True when meta.phases name exactly onset, sustain, fade-out in this order: a looping effect."""
    phases = meta(recipe).get("phases")
    return isinstance(phases, list) and [p.get("name") if isinstance(p, dict) else None for p in phases] == list(LOOP_PHASES)


def rule_timing_ratios(ctx):
    if is_loop_recipe(ctx["recipe"]):
        return row("timing-ratios", "NOT_AVAILABLE", "loop recipe (phases %s): graded by timing-loop, not by the one-shot shares" % ", ".join(LOOP_PHASES))
    duration, sums, errs = phase_seconds(ctx["recipe"])
    if errs:
        return row("timing-ratios", "FAIL", errs)
    bands, ev, state = ctx["profile"]["timing"], [], "PASS"
    for name in PHASES:
        band, share = bands[name], sums.get(name, 0.0) / duration
        inside = band["min"] - 1e-9 <= share <= band["max"] + 1e-9
        ev.append("%s %s of %s s = %s, band %s..%s%s" % (name, fmt(sums.get(name, 0.0)), fmt(duration), fmt(share),
                                                       fmt(band["min"]), fmt(band["max"]),
                                                       "" if name in sums else " (phase absent)"))
        if not inside:
            state = "FAIL"
    extra = sorted(set(sums) - set(PHASES))
    if extra:
        ev.append("phases not in the profile, not graded: %s" % ", ".join(extra))
        state = "WARN" if state == "PASS" else state
    return row("timing-ratios", state, ev)


def rule_timing_loop(ctx):
    """A loop recipe against timing.loop: onset, period (the sustain seconds) and fade-out each inside their seconds band,
    and fade-out <= max_fade_out_to_build_up_ratio x (onset + period)."""
    if not is_loop_recipe(ctx["recipe"]):
        return row("timing-loop", "NOT_AVAILABLE", "one-shot recipe (phases are not exactly %s): graded by timing-ratios" % ", ".join(LOOP_PHASES))
    loop = ctx["profile"]["timing"].get("loop")
    if loop is None:
        return row("timing-loop", "FAIL", "loop recipe (phases %s) but the profile has no timing.loop: add the loop bands "
                                          "(onset_seconds, period_seconds, fade_out_seconds, max_fade_out_to_build_up_ratio)" % ", ".join(LOOP_PHASES))
    duration, sums, errs = phase_seconds(ctx["recipe"])
    if errs:
        return row("timing-loop", "FAIL", errs)
    onset, period, fade = sums["onset"], sums["sustain"], sums["fade-out"]
    ev, state = [], "PASS"
    for label, seconds, key in (("onset", onset, "onset_seconds"), ("sustain (one period)", period, "period_seconds"),
                                ("fade-out", fade, "fade_out_seconds")):
        band = loop[key]
        inside = in_band(seconds, band)
        ev.append("%s %s s, band %s..%s s%s" % (label, fmt(seconds), fmt(band["min"]), fmt(band["max"]), "" if inside else ": outside the band"))
        if not inside:
            state = "FAIL"
    build_up, ratio = onset + period, loop["max_fade_out_to_build_up_ratio"]
    ok = fade <= ratio * build_up + 1e-9
    ev.append("fade-out %s s %s %s x build-up (onset + period = %s s) = %s s" % (
        fmt(fade), "<=" if ok else ">", fmt(ratio), fmt(build_up), fmt(ratio * build_up)))
    if not ok:
        state = "FAIL"
    return row("timing-loop", state, ev)


def effect_tier(ctx):
    tier = tag_value(ctx["recipe"], "tier")
    if tier is None and ctx["spec"] is not None and isinstance(ctx["spec"].get("tier"), str):
        tier = ctx["spec"]["tier"]
    return tier


def rule_hdr(ctx):
    tier = effect_tier(ctx)
    if tier is None:
        return row("hdr-intensity", "FAIL", "the effect names no tier (recipe meta.tags tier:<%s>)" % "|".join(TIERS))
    if tier not in ctx["profile"]["hdr_intensity"]:
        return row("hdr-intensity", "FAIL", "tier %r is not one of %s" % (tier, ", ".join(TIERS)))
    band = ctx["profile"]["hdr_intensity"][tier]
    if ctx["inspect"] is not None:
        values = [(h.get("path"), h.get("intensity")) for h in ctx["inspect"].get("hdr_colors") or [] if isinstance(h, dict)]
        source = "inspect hdr_colors"
    else:
        values = [(p, round(math.log2(peak(c)), 4)) for p, c in recipe_colors(ctx["recipe"]) if peak(c) > 1]
        source = "recipe colour values (no inspect)"
    ev, state = ["tier %s band %s..%s, from %s" % (tier, fmt(band["min"]), fmt(band["max"]), source)], "PASS"
    if not values:
        ok = band["min"] <= 0
        ev.append("no HDR colour value (intensity 0)%s" % ("" if ok else ": tier %s needs at least %s" % (tier, fmt(band["min"]))))
        return row("hdr-intensity", "PASS" if ok else "FAIL", ev)
    for path, intensity in values:
        if not is_num(intensity):
            state = "FAIL"
            ev.append("%s: intensity %r is not a number" % (path, intensity))
        elif not band["min"] - 1e-9 <= intensity <= band["max"] + 1e-9:
            state = "FAIL"
            ev.append("%s: intensity %s outside %s..%s" % (path, fmt(intensity), fmt(band["min"]), fmt(band["max"])))
        else:
            ev.append("%s: intensity %s" % (path, fmt(intensity)))
    return row("hdr-intensity", state, ev)


def rule_palette(ctx):
    pal = ctx["profile"]["palette"]
    element = tag_value(ctx["recipe"], "element")
    if element is None:
        return row("palette", "FAIL", "the effect names no element (recipe meta.tags element:<name>)")
    if element not in pal["elements"]:
        return row("palette", "FAIL", "element %r is not in the profile (%s)" % (element, ", ".join(sorted(pal["elements"]))))
    tol = float(pal["hue_tolerance_degrees"])
    refs = []
    for name, hx in pal["elements"][element]["colors"].items():
        h, s = hue_sat(hex_rgb(hx))
        if s >= ACHROMATIC:
            refs.append((name, h))
    colors = recipe_colors(ctx["recipe"])
    ev, state = ["element %s, hue tolerance %s deg" % (element, fmt(tol))], "PASS"
    if not colors:
        ev.append("the recipe sets no colour value")
        return row("palette", "WARN", ev)
    for path, rgb in colors:
        h, s = hue_sat(linear_to_display(rgb))
        if s < ACHROMATIC:
            ev.append("%s: achromatic (saturation %s), not graded" % (path, fmt(s)))
            continue
        if not refs:
            state = "FAIL"
            ev.append("%s: hue %s deg, element %s has no chromatic colour" % (path, fmt(h), element))
            continue
        name, dist = min(((n, hue_distance(h, rh)) for n, rh in refs), key=lambda x: x[1])
        if dist > tol + 1e-9:
            state = "FAIL"
            ev.append("%s: hue %s deg is %s deg from the nearest palette colour %s" % (path, fmt(h), fmt(dist), name))
        else:
            ev.append("%s: hue %s deg, %s deg from %s" % (path, fmt(h), fmt(dist), name))
    return row("palette", state, ev)


def textures(ctx):
    return [t for t in ctx["inspect"].get("textures") or [] if isinstance(t, dict)]


def rule_texture_size(ctx):
    if ctx["inspect"] is None:
        return row("texture-size", "NOT_AVAILABLE", "needs --inspect (inspect textures)")
    limit, ev, state = ctx["profile"]["textures"]["max_size"], [], "PASS"
    for t in textures(ctx):
        w, h = t.get("width"), t.get("height")
        ok = is_num(w) and is_num(h) and max(w, h) <= limit
        state = state if ok else "FAIL"
        ev.append("%s: %sx%s%s" % (t.get("path"), w, h, "" if ok else ", above max_size %s" % limit))
    return row("texture-size", state, ev or "the effect references no texture")


def rule_flipbook_grid(ctx):
    allowed, ev, state = ctx["profile"]["textures"]["flipbook_grids"], [], "PASS"
    for path, value in recipe_flipbooks(ctx["recipe"]):
        if not (isinstance(value, list) and len(value) == 2 and all(is_num(x) and float(x).is_integer() and x >= 1 for x in value)):
            state = "FAIL"
            ev.append("%s: %r is not a <columns, rows> pair of whole numbers" % (path, value))
            continue
        grid = "%dx%d" % (int(value[0]), int(value[1]))
        ok = grid in allowed
        state = state if ok else "FAIL"
        ev.append("%s: %s%s" % (path, grid, "" if ok else ", not one of %s" % ", ".join(allowed)))
    return row("texture-flipbook-grid", state, ev or "the recipe sets no flipBookSize")


def rule_color_space(ctx):
    if ctx["inspect"] is None:
        return row("texture-color-space", "NOT_AVAILABLE", "needs --inspect (inspect textures srgb)")
    conv = ctx["profile"]["textures"]
    linear_globs = conv.get("linear_textures") or []
    ev, state = [], "PASS"
    for t in textures(ctx):
        path = str(t.get("path"))
        data = any(fnmatch.fnmatchcase(path, g) or fnmatch.fnmatchcase(path.rsplit("/", 1)[-1], g) for g in linear_globs)
        want_srgb = False if data else conv["color_space"] == "srgb"
        ok = t.get("srgb") is want_srgb
        state = state if ok else "FAIL"
        ev.append("%s: srgb %s, expected %s%s" % (path, t.get("srgb"), want_srgb, " (linear_textures)" if data else ""))
    return row("texture-color-space", state, ev or "the effect references no texture")


def effect_outputs(ctx):
    if ctx["inspect"] is not None:
        return [o for o in ctx["inspect"].get("outputs") or [] if isinstance(o, dict)], "inspect outputs"
    return recipe_outputs(ctx["recipe"]), "recipe output contexts (no inspect)"


def rule_output_type(ctx):
    allowed = ctx["profile"]["outputs"]["types"]
    outs, source = effect_outputs(ctx)
    ev, state = ["from %s" % source], "PASS"
    if not outs:
        return row("output-type", "WARN", ev + ["the effect has no output context"])
    for o in outs:
        ok = o.get("type") in allowed
        state = state if ok else "FAIL"
        ev.append("%s: %s%s" % (o.get("id"), o.get("type"), "" if ok else ", not one of %s" % ", ".join(allowed)))
    return row("output-type", state, ev)


def rule_blend_mode(ctx):
    allowed = ctx["profile"]["outputs"]["blend_modes"]
    outs, source = effect_outputs(ctx)
    ev, state = ["from %s" % source], "PASS"
    if not outs:
        return row("blend-mode", "WARN", ev + ["the effect has no output context"])
    for o in outs:
        mode = o.get("blend_mode")
        if mode is None:
            if ctx["inspect"] is None:
                state = "WARN" if state == "PASS" else state
                ev.append("%s: blend mode not set in the recipe (VFX Graph default; --inspect shows the effective one)" % o.get("id"))
            else:
                ev.append("%s: no blend mode (%s), not graded" % (o.get("id"), o.get("type")))
            continue
        ok = mode in allowed
        state = "FAIL" if not ok else state
        ev.append("%s: %s%s" % (o.get("id"), mode, "" if ok else ", not one of %s" % ", ".join(allowed)))
    return row("blend-mode", state, ev)


def rule_shader(ctx):
    if ctx["inspect"] is None:
        return row("shader", "NOT_AVAILABLE", "needs --inspect (inspect outputs shader and shader_graph)")
    globs = ctx["profile"]["outputs"]["shaders"]
    ev, state = [], "PASS"
    for o in effect_outputs(ctx)[0]:
        names = []
        for key, field in (("shader", "name"), ("shader_graph", "path")):
            v = o.get(key)
            if isinstance(v, dict) and v.get(field):
                names.append(str(v[field]))
        if not names:
            state = "WARN" if state == "PASS" else state
            ev.append("%s: no shader found (graph not compiled?)" % o.get("id"))
            continue
        ok = any(fnmatch.fnmatchcase(n, g) for n in names for g in globs)
        state = state if ok else "FAIL"
        ev.append("%s: %s%s" % (o.get("id"), " | ".join(names), "" if ok else ", matches none of %s" % ", ".join(globs)))
    return row("shader", state, ev or "the effect has no output context")


def per_platform(ctx, rule_id, key, label, value, source):
    """One row comparing value with budgets.<platform>.<key> of every platform of the profile."""
    ev, state = ["%s %s from %s" % (label, value, source)], "PASS"
    for platform, budget in sorted(ctx["profile"]["budgets"].items()):
        limit = budget[key]
        ok = value <= limit
        state = state if ok else "FAIL"
        ev.append("%s: %s %s %s" % (platform, value, "<=" if ok else ">", limit))
    return row(rule_id, state, ev)


def rule_budget_capacity(ctx):
    if ctx["inspect"] is not None:
        systems = particle_systems(ctx["inspect"])
        total = ctx["inspect"].get("totals", {}).get("capacity")
        if not is_num(total):
            total = sum(s["capacity"] for s in systems)
        source = "inspect totals.capacity"
    elif ctx["stats"] is not None:
        total, source = sum(s.get("capacity", 0) for s in ctx["stats"].get("systems") or []), "capture systems"
    else:
        caps = recipe_systems(ctx["recipe"])
        unset = [k for k, v in caps.items() if not is_num(v)]
        if unset:
            return row("budget-capacity", "WARN", "recipe Initialize contexts without a capacity setting: %s (--inspect reads the built one)" % ", ".join(map(str, unset)))
        total, source = sum(caps.values()), "recipe Initialize capacity settings (no inspect)"
    return per_platform(ctx, "budget-capacity", "max_alive_particles", "capacity", total, source)


def rule_budget_systems(ctx):
    if ctx["inspect"] is not None:
        count, source = len(particle_systems(ctx["inspect"])), "inspect systems with a capacity"
    elif ctx["stats"] is not None:
        count, source = len(ctx["stats"].get("systems") or []), "capture systems"
    else:
        count, source = len(recipe_systems(ctx["recipe"])), "recipe Initialize contexts (no inspect)"
    return per_platform(ctx, "budget-systems", "max_systems", "particle systems", count, source)


def rule_budget_texture_memory(ctx):
    if ctx["inspect"] is None:
        return row("budget-texture-memory", "NOT_AVAILABLE", "needs --inspect (inspect totals.texture_bytes)")
    total = ctx["inspect"].get("totals", {}).get("texture_bytes")
    if not is_num(total):
        total = sum(t.get("estimated_bytes") or 0 for t in textures(ctx))
    return per_platform(ctx, "budget-texture-memory", "max_texture_memory_bytes", "texture bytes", total, "inspect totals.texture_bytes")


def rule_budget_alive(ctx):
    if ctx["stats"] is None:
        return row("budget-alive", "NOT_AVAILABLE", "needs --stats (capture alive.peak)")
    return per_platform(ctx, "budget-alive", "max_alive_particles", "alive peak", ctx["stats"]["alive"]["peak"], "capture alive.peak")


def rule_capture_conditions(ctx):
    if ctx["stats"] is None:
        return row("capture-conditions", "NOT_AVAILABLE", "needs --stats (capture camera, lighting, seed)")
    want, ev, state = ctx["profile"]["capture"], [], "PASS"
    for key in ("camera", "lighting", "seed"):
        have = ctx["stats"].get(key)
        ok = have == want[key] and type(have) is type(want[key])
        state = state if ok else "FAIL"
        ev.append("%s %s%s" % (key, have, "" if ok else ", profile %s" % want[key]))
    return row("capture-conditions", state, ev)


def rule_recipe_hash(ctx):
    sources = []
    if ctx["stats"] is not None:
        sources.append(("capture recipe_sha256", ctx["stats"].get("recipe_sha256")))
    if ctx["inspect"] is not None:
        rec = ctx["inspect"].get("recipe")
        sources.append(("inspect recipe.sha256", rec.get("sha256") if isinstance(rec, dict) else None))
    if not sources:
        return row("recipe-hash", "NOT_AVAILABLE", "needs --stats or --inspect (recipe_sha256)")
    digest = recipe_sha256(ctx["recipe_bytes"])
    ev, state = ["recipe file sha256 %s" % digest], "PASS"
    for name, have in sources:
        ok = have == digest
        state = state if ok else "FAIL"
        ev.append("%s %s%s" % (name, have, "" if ok else ": differs, the evidence is of another recipe (rebuild and recapture)"))
    return row("recipe-hash", state, ev)


def rule_spec_match(ctx):
    spec = ctx["spec"]
    if spec is None:
        return row("spec-match", "NOT_AVAILABLE", "needs --spec (vfx-spec duration_seconds and phases)")
    m, tol, ev, state = meta(ctx["recipe"]), sum_tolerance(ctx["profile"]), [], "PASS"
    sd, rd = spec.get("duration_seconds"), m.get("duration_seconds")
    ok = is_num(sd) and is_num(rd) and abs(sd - rd) <= tol + 1e-9
    state = state if ok else "FAIL"
    ev.append("duration: recipe %s, spec %s" % (fmt(rd), fmt(sd)))
    sp = [(p.get("name"), p.get("duration_seconds")) for p in spec.get("phases") or [] if isinstance(p, dict)]
    rp = [(p.get("name"), p.get("seconds")) for p in m.get("phases") or [] if isinstance(p, dict)]
    same = len(sp) == len(rp) and all(a[0] == b[0] and is_num(a[1]) and is_num(b[1]) and abs(a[1] - b[1]) <= tol + 1e-9
                                      for a, b in zip(sp, rp))
    state = state if same else "FAIL"
    ev.append("phases: recipe %s, spec %s" % (", ".join("%s %s" % (n, fmt(s)) for n, s in rp) or "none",
                                              ", ".join("%s %s" % (n, fmt(s)) for n, s in sp) or "none"))
    return row("spec-match", state, ev)


# ---- capture v2 rows (field names: the module docstring) ------------------------------------------------------

def luma(srgb):
    """Luma Y' of an sRGB-encoded colour (channels 0..1, not linearized), Rec.709 coefficients: the measure of the
    capture luminance fields and the golden histograms."""
    r, g, b = srgb
    return 0.2126 * r + 0.7152 * g + 0.0722 * b


def in_band(value, band):
    return band["min"] - 1e-9 <= value <= band["max"] + 1e-9


def stats_luminance(ctx, keys):
    """(the capture luminance object, None) when it holds every key as a number, else (None, why)."""
    if ctx["stats"] is None:
        return None, "needs --stats (capture v2 luminance.%s)" % ", luminance.".join(keys)
    lum = ctx["stats"].get("luminance")
    if not isinstance(lum, dict):
        return None, "the capture has no luminance (capture v2)"
    absent = [k for k in keys if not is_num(lum.get(k))]
    if absent:
        return None, "the capture luminance has no %s" % ", ".join(absent)
    return lum, None


def quality_passes(ctx):
    """{quality tier: pass object} of the capture v2 quality_tiers, in QUALITY_TIERS order, or (None, why)."""
    if ctx["stats"] is None:
        return None, "needs --stats (capture v2 quality_tiers)"
    tiers = ctx["stats"].get("quality_tiers")
    if not isinstance(tiers, dict):
        return None, "the capture has no quality_tiers (capture v2: one pass per quality tier)"
    passes = {q: tiers[q] for q in QUALITY_TIERS if isinstance(tiers.get(q), dict)}
    if not passes:
        return None, "the capture quality_tiers name none of %s" % ", ".join(QUALITY_TIERS)
    return passes, None


def pass_layers(tier, pas):
    """([(name, role)], problems) of one quality pass; a name appears once per pass."""
    layers, problems, seen = [], [], set()
    for layer in pas.get("layers") or []:
        if not isinstance(layer, dict) or not isinstance(layer.get("name"), str) or not isinstance(layer.get("role"), str):
            problems.append("%s: layer %r needs a name and a role" % (tier, layer))
            continue
        if layer["name"] in seen:
            problems.append("%s: layer %s appears twice" % (tier, layer["name"]))
        seen.add(layer["name"])
        layers.append((layer["name"], layer["role"]))
    return layers, problems


def tier_of_effect(ctx, rule_id):
    """(importance tier, None) or (None, FAIL row) when the effect names no tier of TIERS."""
    tier = effect_tier(ctx)
    if tier is None:
        return None, row(rule_id, "FAIL", "the effect names no tier (recipe meta.tags tier:<%s>)" % "|".join(TIERS))
    if tier not in TIERS:
        return None, row(rule_id, "FAIL", "tier %r is not one of %s" % (tier, ", ".join(TIERS)))
    return tier, None


def rule_layer_count(ctx):
    bands = ctx["profile"].get("layer_count")
    if bands is None:
        return row("layer-count", "NOT_AVAILABLE", "the profile sets no layer_count")
    passes, why = quality_passes(ctx)
    if passes is None:
        return row("layer-count", "NOT_AVAILABLE", why)
    top = next((q for q in QUALITY_TIERS if q in passes and isinstance(passes[q].get("layers"), list)), None)
    if top is None:
        return row("layer-count", "NOT_AVAILABLE", "no capture quality pass lists its layers")
    tier, bad = tier_of_effect(ctx, "layer-count")
    if bad:
        return bad
    band = bands[tier]
    layers, problems = pass_layers(top, passes[top])
    if problems:
        return row("layer-count", "FAIL", problems)
    ok = in_band(len(layers), band)
    return row("layer-count", "PASS" if ok else "FAIL",
               ["tier %s band %s..%s render layers" % (tier, fmt(band["min"]), fmt(band["max"])),
                "quality tier %s (the highest captured): %d layer(s)%s: %s" % (
                    top, len(layers), "" if ok else ", outside the band",
                    ", ".join("%s (%s)" % nr for nr in layers) or "none")])


def rule_value_structure(ctx):
    prof = ctx["profile"].get("value_structure")
    if prof is None:
        return row("value-structure", "NOT_AVAILABLE", "the profile sets no value_structure")
    lum, why = stats_luminance(ctx, ("core", "fringe"))
    if lum is None:
        return row("value-structure", "NOT_AVAILABLE", why)
    want, core, fringe = prof["min_core_to_fringe_ratio"], lum["core"], lum["fringe"]
    ok = core > fringe and core + 1e-9 >= want * fringe
    ratio = "infinite" if fringe <= 0 and core > 0 else fmt(core / fringe) if fringe > 0 else "undefined"
    return row("value-structure", "PASS" if ok else "FAIL",
               "core luminance %s, fringe %s: ratio %s, profile minimum %s%s" % (
                   fmt(core), fmt(fringe), ratio, fmt(want), "" if ok else " (the core does not read brighter than its fringe)"))


def rule_white_reserved(ctx):
    prof = ctx["profile"].get("white_reserved")
    if prof is None:
        return row("white-reserved", "NOT_AVAILABLE", "the profile sets no white_reserved")
    lum, why = stats_luminance(ctx, ("near_white_fraction", "near_white_outside_core_fraction"))
    if lum is None:
        return row("white-reserved", "NOT_AVAILABLE", why)
    cap, out_cap = prof["max_near_white_fraction"], prof.get("max_outside_core_fraction", 0)
    frac, outside = lum["near_white_fraction"], lum["near_white_outside_core_fraction"]
    ev, state = [], "PASS"
    if is_num(lum.get("near_white_threshold")):
        ev.append("near-white at luma %s and above (capture)" % fmt(lum["near_white_threshold"]))
    ok = frac <= cap + 1e-9
    state = state if ok else "FAIL"
    ev.append("near-white share of the lit pixels %s, profile cap %s%s" % (fmt(frac), fmt(cap), "" if ok else ": above the cap"))
    ok = outside <= out_cap + 1e-9
    state = state if ok else "FAIL"
    ev.append("near-white outside the core %s, profile cap %s%s" % (fmt(outside), fmt(out_cap),
                                                                  "" if ok else ": white is reserved for the core"))
    return row("white-reserved", state, ev)


def rule_palette_values(ctx):
    bands = ctx["profile"].get("value_bands")
    if bands is None:
        return row("palette-values", "NOT_AVAILABLE", "the profile sets no value_bands")
    if ctx["stats"] is None:
        return row("palette-values", "NOT_AVAILABLE", "needs --stats (capture v2 colors)")
    colors = ctx["stats"].get("colors")
    if not isinstance(colors, list) or not colors:
        return row("palette-values", "NOT_AVAILABLE", "the capture samples no colors (capture v2)")
    ev = ["value bands (luma): %s" % ", ".join("%s %s..%s" % (b["name"], fmt(b["min"]), fmt(b["max"])) for b in bands)]
    state = "PASS"
    for c in colors:
        hx = c.get("srgb") if isinstance(c, dict) else None
        if not (isinstance(hx, str) and re.match(r"^#[0-9A-Fa-f]{6}$", hx)):
            state = "FAIL"
            ev.append("colour %r has no #RRGGBB srgb" % (c,))
            continue
        srgb = hex_rgb(hx)
        value = luma(srgb)
        grey = " grey" if hue_sat(srgb)[1] < ACHROMATIC else ""
        band = next((b["name"] for b in bands if in_band(value, b)), None)
        share = " share %s" % fmt(c["share"]) if is_num(c.get("share")) else ""
        if band is None:
            state = "FAIL"
            ev.append("%s%s%s: luma %s outside every value band" % (hx, grey, share, fmt(value)))
        else:
            ev.append("%s%s%s: luma %s in %s" % (hx, grey, share, fmt(value), band))
    return row("palette-values", state, ev)


def rule_brightness_area(ctx):
    caps = ctx["profile"].get("brightness_area")
    if caps is None:
        return row("brightness-area", "NOT_AVAILABLE", "the profile sets no brightness_area")
    lum, why = stats_luminance(ctx, ("mean_lit", "lit_fraction"))
    if lum is None:
        return row("brightness-area", "NOT_AVAILABLE", why)
    tier, bad = tier_of_effect(ctx, "brightness-area")
    if bad:
        return bad
    value, cap = lum["mean_lit"] * lum["lit_fraction"], caps[tier]["max"]
    ok = value <= cap + 1e-9
    return row("brightness-area", "PASS" if ok else "FAIL",
               "mean lit luminance %s x lit area %s = %s, tier %s cap %s%s" % (
                   fmt(lum["mean_lit"]), fmt(lum["lit_fraction"]), fmt(value), tier, fmt(cap),
                   "" if ok else ": too bright for its tier"))


def perf_cells(ctx, key):
    """[(platform, quality tier, limit)] of the profile perf_budgets cells that set key."""
    budgets = ctx["profile"].get("perf_budgets") or {}
    return [(p, q, budgets[p][q][key]) for p in sorted(budgets) for q in QUALITY_TIERS
            if isinstance(budgets[p].get(q), dict) and key in budgets[p][q]]


def pass_value(passes, tier, field, pct):
    """(number, None) or (None, why) for passes[tier][field][pct]."""
    if tier not in passes:
        return None, "quality tier %s not captured" % tier
    v = passes[tier].get(field)
    v = v.get(pct) if isinstance(v, dict) else None
    if not is_num(v):
        return None, "quality tier %s has no %s.%s" % (tier, field, pct)
    return v, None


def rule_budget_gpu(ctx):
    cells = perf_cells(ctx, "max_gpu_ms_p95")
    if not cells:
        return row("budget-gpu-ms", "NOT_AVAILABLE", "the profile perf_budgets set no max_gpu_ms_p95")
    passes, why = quality_passes(ctx)
    if passes is None:
        return row("budget-gpu-ms", "NOT_AVAILABLE", why)
    platform = ctx["stats"].get("gpu_platform")
    if not isinstance(platform, str) or not platform:
        return row("budget-gpu-ms", "NOT_AVAILABLE", "the capture names no gpu_platform (where the GPU time was measured)")
    ev, state = ["GPU time p95 measured on %s" % platform], "PASS"
    mine = [c for c in cells if c[0] == platform]
    if not mine:
        return row("budget-gpu-ms", "WARN", ev + ["the profile perf_budgets set no GPU time for platform %s" % platform])
    measured = 0
    for _p, tier, limit in mine:
        v, why = pass_value(passes, tier, "gpu_ms", "p95")
        if v is None:
            state = "WARN" if state == "PASS" else state
            ev.append("%s %s: %s" % (platform, tier, why))
            continue
        measured += 1
        ok = v <= limit + 1e-9
        state = state if ok else "FAIL"
        ev.append("%s %s: %s ms %s %s ms" % (platform, tier, fmt(v), "<=" if ok else ">", fmt(limit)))
    others = sorted({p for p, _q, _l in cells if p != platform})
    if others:
        ev.append("not graded (GPU time measured on %s): %s" % (platform, ", ".join(others)))
    return row("budget-gpu-ms", state if measured else "NOT_AVAILABLE", ev)


def rule_budget_overdraw(ctx):
    cells = perf_cells(ctx, "max_overdraw_p99")
    if not cells:
        return row("budget-overdraw", "NOT_AVAILABLE", "the profile perf_budgets set no max_overdraw_p99")
    passes, why = quality_passes(ctx)
    if passes is None:
        return row("budget-overdraw", "NOT_AVAILABLE", why)
    ev, state, measured = [], "PASS", 0
    for platform, tier, limit in cells:
        v, why = pass_value(passes, tier, "overdraw", "p99")
        if v is None:
            state = "WARN" if state == "PASS" else state
            ev.append("%s %s: %s" % (platform, tier, why))
            continue
        measured += 1
        ok = v <= limit + 1e-9
        state = state if ok else "FAIL"
        ev.append("%s %s: overdraw p99 %s %s %s" % (platform, tier, fmt(v), "<=" if ok else ">", fmt(limit)))
    return row("budget-overdraw", state if measured else "NOT_AVAILABLE", ev)


def rule_tier_parity(ctx):
    passes, why = quality_passes(ctx)
    if passes is None:
        return row("tier-parity", "NOT_AVAILABLE", why)
    captured = [q for q in QUALITY_TIERS if q in passes and isinstance(passes[q].get("layers"), list)]
    if len(captured) < 2:
        return row("tier-parity", "NOT_AVAILABLE", "needs two quality passes with layers or more (captured: %s)"
                   % (", ".join(captured) or "none"))
    ev, state, layers = [], "PASS", {}
    for q in captured:
        layers[q], problems = pass_layers(q, passes[q])
        if problems:
            state = "FAIL"
            ev += problems
    for higher, lower in zip(captured, captured[1:]):
        roles = dict(layers[higher])
        names = [n for n, _r in layers[lower]]
        for name, role in layers[lower]:
            if name not in roles:
                state = "FAIL"
                ev.append("%s adds layer %s (%s) that %s does not have" % (lower, name, role, higher))
            elif role != roles[name]:
                state = "FAIL"
                ev.append("%s swaps layer %s from role %s to %s" % (lower, name, roles[name], role))
        dropped = [n for n, _r in layers[higher] if n not in names]
        ev.append("%s -> %s: %s" % (higher, lower, "drops " + ", ".join(dropped) if dropped else "keeps every layer"))
    return row("tier-parity", state, ev)


def normalized(hist):
    """The histogram as shares that sum to 1, or None when it is not a list of two or more numbers >= 0 with a
    positive sum."""
    if not isinstance(hist, list) or len(hist) < 2 or not all(is_num(x) and x >= 0 for x in hist):
        return None
    total = float(sum(hist))
    return [x / total for x in hist] if math.isfinite(total) and total > 0 else None


def histogram_distance(p, q):
    """Luma histogram distance: the total variation distance 0.5 * sum(|p[i] - q[i]|) of two normalized histograms
    with the same equal-width bins over luma Y' 0..1. 0 is identical, 1 is disjoint; a distance d means a share d of
    the pixels would have to move to another bin. It is the distance of the golden histograms (histogram.json
    method.distance) and of UnityVFX Tools~/luma.py compare; luma.py compares two captures of one effect frame by
    frame at equal sample times, this rule compares the capture-level histogram (all frames summed) with each
    golden anchor's aggregate histogram and grades the nearest anchor."""
    return 0.5 * sum(abs(a - b) for a, b in zip(p, q))


def anchor_histogram(name, doc):
    """(normalized aggregate.bins, None) of a golden histogram.json, or (None, why)."""
    if doc.get("schema") != GOLDEN_SCHEMA:
        return None, "%s: histogram.json schema is %r, expected %s" % (name, doc.get("schema"), GOLDEN_SCHEMA)
    bins = doc.get("aggregate").get("bins") if isinstance(doc.get("aggregate"), dict) else None
    hist = normalized(bins)
    if hist is None:
        return None, "%s: histogram.json aggregate.bins is not a list of 2 or more shares >= 0 with a positive sum" % name
    method = doc.get("method") if isinstance(doc.get("method"), dict) else {}
    declared = method.get("bins") if isinstance(method.get("bins"), dict) else {}
    if "count" in declared and declared["count"] != len(bins):
        return None, "%s: histogram.json method.bins.count %r is not the %d aggregate bins" % (name, declared["count"], len(bins))
    return hist, None


def rule_golden_histogram(ctx):
    prof = ctx["profile"].get("golden")
    if prof is None:
        return row("golden-histogram", "NOT_AVAILABLE", "the profile sets no golden")
    golden = ctx.get("golden")
    if golden is None:
        return row("golden-histogram", "NOT_AVAILABLE", "needs --golden <dir> or the profile golden.dir")
    if golden.get("error"):
        return row("golden-histogram", "NOT_AVAILABLE", golden["error"])
    if ctx["stats"] is None:
        return row("golden-histogram", "NOT_AVAILABLE", "needs --stats (capture v2 luminance.histogram)")
    lum = ctx["stats"].get("luminance")
    hist = lum.get("histogram") if isinstance(lum, dict) else None
    if hist is None:
        return row("golden-histogram", "NOT_AVAILABLE", "the capture has no luminance.histogram (capture v2)")
    mine = normalized(hist)
    if mine is None:
        return row("golden-histogram", "FAIL", "the capture luminance.histogram is not a list of 2 or more counts >= 0 with a positive sum")
    if not golden["anchors"]:
        return row("golden-histogram", "NOT_AVAILABLE", "no golden anchor (<anchor>/%s) under %s" % (GOLDEN_FILE, golden["dir"]))
    limit = prof["max_histogram_distance"]
    ev, state, best = ["golden anchors from %s (%s), %d bins, metric total variation" % (golden["dir"], golden["source"], len(mine))], "PASS", None
    for name, doc, error in golden["anchors"]:
        theirs, why = (None, "%s: %s" % (name, error)) if error else anchor_histogram(name, doc)
        if theirs is None:
            state = "FAIL"
            ev.append(why)
            continue
        if len(theirs) != len(mine):
            ev.append("%s: %d bins, not comparable" % (name, len(theirs)))
            continue
        d = histogram_distance(mine, theirs)
        ev.append("%s: distance %s" % (name, fmt(d)))
        if best is None or d < best[0]:
            best = (d, name)
    if best is None:
        return row("golden-histogram", "FAIL", ev + ["no anchor has the capture's %d bins" % len(mine)])
    ok = best[0] <= limit + 1e-9
    state = state if ok else "FAIL"
    ev.append("nearest %s at %s, profile max %s%s" % (best[1], fmt(best[0]), fmt(limit), "" if ok else ": the look drifted from every approved effect"))
    return row("golden-histogram", state, ev)


RULES = [
    ("recipe-schema", rule_recipe_schema),
    ("vfx-graph-version", rule_vfx_graph),
    ("timing-sum", rule_timing_sum),
    ("timing-ratios", rule_timing_ratios),
    ("timing-loop", rule_timing_loop),
    ("hdr-intensity", rule_hdr),
    ("palette", rule_palette),
    ("texture-size", rule_texture_size),
    ("texture-flipbook-grid", rule_flipbook_grid),
    ("texture-color-space", rule_color_space),
    ("output-type", rule_output_type),
    ("blend-mode", rule_blend_mode),
    ("shader", rule_shader),
    ("budget-capacity", rule_budget_capacity),
    ("budget-systems", rule_budget_systems),
    ("budget-texture-memory", rule_budget_texture_memory),
    ("budget-alive", rule_budget_alive),
    ("capture-conditions", rule_capture_conditions),
    ("recipe-hash", rule_recipe_hash),
    ("spec-match", rule_spec_match),
    ("layer-count", rule_layer_count),
    ("value-structure", rule_value_structure),
    ("white-reserved", rule_white_reserved),
    ("palette-values", rule_palette_values),
    ("brightness-area", rule_brightness_area),
    ("budget-gpu-ms", rule_budget_gpu),
    ("budget-overdraw", rule_budget_overdraw),
    ("tier-parity", rule_tier_parity),
    ("golden-histogram", rule_golden_histogram),
]


def run(ctx):
    """One row per rule, in RULES order; a rule that trips on a malformed input is a FAIL that says so."""
    rows = []
    invalid = ctx.get("capture_v2_errors")
    if invalid is None:
        invalid = capture_v2_errors(ctx.get("stats"))
    for rule_id, fn in RULES:
        if rule_id in invalid:
            rows.append(row(rule_id, "FAIL", invalid[rule_id]))
            continue
        try:
            rows.append(fn(ctx))
        except (KeyError, TypeError, ValueError, AttributeError, ZeroDivisionError) as e:
            rows.append(row(rule_id, "FAIL", "could not grade: malformed input (%s: %s)" % (type(e).__name__, e)))
    return rows
