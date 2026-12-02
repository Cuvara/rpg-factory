#!/usr/bin/env python3
"""Deterministic VFX production plan: eight production steps of one effect, and what is missing.

Usage: vfx_plan.py [--json] [--effect ID] [--root AUTHORING] [--project DIR] [--style FILE] [--spec ID|FILE]
                   [--asset ID|FILE] [--gen-run ID ...] [--captures DIR] [--lint FILE] [<request text...>]

The eight steps of an effect (rules and texts: data/plan.json):
  1 style     the project's vfx-style profile is present and approved (status approved or later and, when it carries
              binding_values, an approval record approvals/<id>/*.json for its current revision: the owner's
              vfx-artifact-approval record that approval.py approve-record --artifact writes for a profile)
  2 look-target approved reference frames for anticipation, contact, spread and decay (a ref.json with status
              approved counts only when an approval record approvals/<ref id>/*.json names its current bytes: status
              approved without a record, or with a record of another revision, is NEEDS_APPROVAL; so is a record that is
              not committed in the authoring repo or whose adding commit fails artifact-trace's signature rule, see
              reference_signature), together with
              approved gen-runs or procedural textures with provenance; one owner approval of the board and textures.
              The spec's '## Textures to make' table, when it has a Kind column, is resolved row by row through
              data/texture-sources.json (the texture source ladder, skills/vfx/references/production-loop.md section
              'Texture sources'): a row ends in one source (procedural or gen-run) and its exact texgen command,
              editor-procedural generator or asset-gen purpose, printed in evidence and in context.texture_rows
              {id, kind, class, source, generator, command, purpose, reason, gen_run, state, problems}. An unknown
              kind, a source the kind's class does not allow (a data kind made by a gen-run) or an unknown generator
              is FAIL; a shape gen-run without a recorded reason is FAIL once the spec is past draft (a warning in
              evidence while it is draft); only gen rows are NEEDS_APPROVAL (the owner approves the gen-run),
              procedural rows never are. A table without a Kind column keeps the old grading and is noted in evidence.
  3 compose   <Name>.vfxeffect.json composed from modules into <Name>.vfxrecipe.json, then built to <Name>.vfx
  4 capture   stats.json under --captures (default <project>/Captures), bound to the current recipe SHA-256
  5 critic    critique.json bound to this capture's stats_hash, graded by a different session, with no FAIL rows
  6 lint      vfx-lint.json bound to this recipe and capture, including performance and golden rows, with no FAIL
  7 review    a person's vfx-visual-review approval record for the current delivery artifact revision
  8 record    the effect's vfx-asset record (its asset_path or delivery path names the recipe's stem or the effect id)
              is approved or later and its hash matches the asset file when that file is in the project
Step states: DONE, IN_PROGRESS, TODO, NEEDS_APPROVAL, STALE, FAIL, BLOCKED, NOT_AVAILABLE (an input to grade the
step is missing). The effect id comes from --effect, else from the request text; authoring paths come from the
registry (modules, the assetgen-to-vfx contract) with data/plan.json defaults. --root defaults to the workspace
authoring repo (an explicit RPG_FACTORY_WORKSPACE is authoritative). --project (the Unity project or package that
holds the effect folder) has no default.
Output: Markdown, or with --json the rpg-factory.vfx-plan/1 object {schema, request, status: PLAN|NEEDS_CONTEXT|
NOT_VFX, effect, context, steps, current_step, missing, lead, next}. Never guesses an effect id, root, project or
profile: a required item that is absent or ambiguous is listed in `missing` (status NEEDS_CONTEXT).
Exit 0 = PLAN or NOT_VFX, 3 = NEEDS_CONTEXT, 2 = usage. Writes no files outside the temp dir (no state, no git
write; artifact-trace's approval() writes a temporary allowed-signers file there): the only git use is read-only
(rev-parse, log, verify-commit through scripts/checks/artifact-trace.py) to verify the approval record of an
approved reference; RPG_FACTORY_REGISTRY names another registry.json (as in scripts/lib/context.py).
"""
import hashlib
import importlib.util
import json
import os
import re
import sys

sys.dont_write_bytecode = True
HERE = os.path.dirname(os.path.abspath(__file__))
PLUGIN_ROOT = os.path.dirname(os.path.dirname(HERE))
sys.path.insert(0, os.path.join(PLUGIN_ROOT, "scripts", "lib"))
import workspace as wsl  # noqa: E402

SCHEMA = "rpg-factory.vfx-plan/1"
FRONT = re.compile(r"\A---json[ \t]*\r?\n(.*?)\r?\n---(?:[ \t]*\r?\n|\Z)", re.S)


class Usage(ValueError):
    pass


def rules():
    with open(os.path.join(HERE, "data", "plan.json"), encoding="utf-8") as f:
        return json.load(f)


def registry():
    try:
        with open(os.environ.get("RPG_FACTORY_REGISTRY") or os.path.join(PLUGIN_ROOT, "registry.json"),
                  encoding="utf-8") as f:
            return json.load(f)
    except (OSError, ValueError):
        return {}


def any_match(patterns, text):
    return any(re.search(p, text, re.I) for p in patterns)


def posix(p):
    return p.replace(os.sep, "/")


def rel(path, base):
    try:
        r = os.path.relpath(path, base)
    except ValueError:  # another drive
        return posix(path)
    return posix(path) if r.startswith("..") else posix(r)


def read_bytes(path):
    try:
        with open(path, "rb") as f:
            return f.read()
    except OSError:
        return None


def read_json(path):
    data = read_bytes(path)
    if data is None:
        return None
    try:
        obj = json.loads(data.decode("utf-8-sig"))
    except (UnicodeDecodeError, ValueError):
        return None
    return obj if isinstance(obj, dict) else None


def read_artifact(path):
    """The front-matter object of a ---json Markdown artifact or a JSON artifact, and the file's bytes."""
    data = read_bytes(path)
    if data is None:
        return None, None
    try:
        text = data.decode("utf-8-sig")
    except UnicodeDecodeError:
        return None, data
    try:
        if path.lower().endswith(".json"):
            obj = json.loads(text)
        else:
            m = FRONT.match(text)
            obj = json.loads(m.group(1)) if m else None
    except ValueError:
        return None, data
    return (obj if isinstance(obj, dict) else None), data


def git_blob(data):
    return hashlib.sha1(b"blob %d\x00" % len(data) + data).hexdigest()


def revs(data):
    """The blob ids an approval of these bytes may name: as they are, and with LF line endings (core.autocrlf)."""
    out = [git_blob(data)]
    lf = data.replace(b"\r\n", b"\n")
    if lf != data:
        out.append(git_blob(lf))
    return out


def kebab(name):
    s = re.sub(r"(?<=[a-z0-9])(?=[A-Z])", "-", name)
    s = re.sub(r"(?<=[A-Z])(?=[A-Z][a-z])", "-", s)
    return re.sub(r"[^a-z0-9]+", "-", s.lower()).strip("-")


def walk(top, skip):
    if not top or not os.path.isdir(top):
        return
    for d, dirs, files in os.walk(top):
        dirs[:] = sorted(x for x in dirs if x not in skip and not x.endswith("~"))
        for name in sorted(files):
            yield os.path.join(d, name)


# ---------------------------------------------------------------- context


def authoring_dirs(reg, r):
    """Authoring directories per artifact family: {key: (relative dir, source)} from the registry, else the data."""
    rk, d = r["registry"], r["defaults"]
    mods = {m.get("id"): m for m in reg.get("modules", []) if isinstance(m, dict)}

    def module(mid, default):
        paths = (mods.get(mid) or {}).get("paths") or []
        return (paths[0], "registry " + mid) if paths else (default, "data default")

    out = {"style": module(rk["style_module"], d["style_dir"]), "spec": module(rk["spec_module"], d["spec_dir"]),
           "asset": module(rk["asset_module"], d["asset_dir"]),
           "direction": module(rk["direction_module"], d["direction_dir"]),
           "references": (d["references_dir"], "data default")}
    contract = next((c for c in reg.get("contracts", []) if isinstance(c, dict) and c.get("id") == rk["gen_run_contract"]), None)
    src = (contract or {}).get("source") or {}
    out["gen_run"] = (src["path"], "registry contract " + rk["gen_run_contract"]) if src.get("path") else (d["gen_run_dir"], "data default")
    out["approvals"] = (d["approvals_dir"], "data default")
    return out


def workspace_root(reg):
    ws = reg.get("workspace") or {}
    markers = ws.get("root_markers") or []
    if not markers:
        return None
    env = os.environ.get(ws.get("root_env", ""), "")
    if env:  # an explicit workspace is authoritative: no fallback that could pick up a real workspace on the host
        env = wsl.native_abs(env)
        return os.path.abspath(env) if all(os.path.exists(os.path.join(env, m)) for m in markers) else None
    return wsl.find_workspace(os.getcwd(), reg, use_default=True)  # cwd search, then the registry default via the shared helper


def default_root(reg, r):
    repo = (reg.get("repos") or {}).get(r["registry"]["authoring_repo"]) or {}
    ws = workspace_root(reg)
    if not ws or not repo.get("path"):
        return None, ws
    p = os.path.join(ws, repo["path"])
    return (p if os.path.isdir(p) else None), ws


def effect_from_text(text, r):
    for pat in r["effect_id_patterns"]:
        m = re.search(pat, text)
        if m:
            return m.group("id")
    return None


# ---------------------------------------------------------------- approvals and lifecycle


def approval_state(root, adir, aid, data, gate=None, person=False):
    """('ok', record, gate) | ('stale', record, gate) | ('missing', None, None) for the artifact's current bytes."""
    d = os.path.join(root, adir, aid) if root else None
    if not d or not os.path.isdir(d):
        return "missing", None, None
    want = revs(data)
    stale = None
    for path in walk(d, ()):
        if not path.lower().endswith(".json"):
            continue
        rec = read_json(path)
        if not rec or rec.get("artifact") != aid:
            continue
        if gate and rec.get("gate") != gate:
            continue
        if person and (not isinstance(rec.get("by"), str) or not rec["by"].strip()
                       or rec.get("author_kind") == "agent"):
            continue
        if rec.get("rev") in want:
            return "ok", rel(path, root), rec.get("gate")
        stale = stale or (rel(path, root), rec.get("gate"))
    return ("stale", stale[0], stale[1]) if stale else ("missing", None, None)


def lifecycle_state(obj, data, root, adir, r, needs_record, evidence):
    """Step state of an artifact from its status and (when needs_record) its approval record."""
    status = obj.get("status")
    aid = obj.get("id")
    if status in r["blocked_states"]:
        evidence.append(f"{aid} is {status}")
        return "BLOCKED"
    if status in r["open_states"] or status not in r["approved_states"]:
        evidence.append(f"{aid} status {status}: not approved yet")
        return "NEEDS_APPROVAL" if status in ("proposed", "review", "reviewed") else "IN_PROGRESS"
    if not needs_record:
        evidence.append(f"{aid} status {status}")
        return "DONE"
    state, record, gate = approval_state(root, adir, aid, data)
    if state == "ok":
        evidence.append(f"{aid} status {status}, approval record {record} (gate {gate}) names its current revision; "
                        "artifact-trace verifies the signed commit")
        return "DONE"
    if state == "stale":
        evidence.append(f"{aid} status {status}, but approval record {record} names another revision")
        return "STALE"
    evidence.append(f"{aid} status {status}, but no approval record under {adir}{aid}/ for its current revision")
    return "NEEDS_APPROVAL"


def scan_kind(root, rdir, kind, skip):
    out = []
    for path in walk(os.path.join(root, rdir) if root else None, skip):
        if not path.lower().endswith((".md", ".json")):
            continue
        obj, data = read_artifact(path)
        if obj and obj.get("kind") == kind and obj.get("id"):
            out.append((path, obj, data))
    return out


def find_artifact(ref, root, rdir, kind, skip):
    """An artifact named by a path (absolute or relative to the cwd) or by its id under root/rdir."""
    if not ref:
        return None, None
    for cand in (ref, os.path.join(root, ref) if root else None):
        if cand and os.path.isfile(cand):
            obj, data = read_artifact(cand)
            if obj and obj.get("kind") == kind:
                return (cand, obj, data), None
            return None, f"{posix(ref)} is not a {kind} artifact"
    for item in scan_kind(root, rdir, kind, skip):
        if item[1].get("id") == ref:
            return item, None
    return None, f"no {kind} artifact {ref} under {rdir}"


def cited(obj):
    if not obj:
        return []
    ids = [x for x in obj.get("sources") or [] if isinstance(x, str)]
    ids += [x.get("id") for x in obj.get("upstream") or [] if isinstance(x, dict) and isinstance(x.get("id"), str)]
    return ids


# ---------------------------------------------------------------- the plan


def resolve_file(ref, *bases):
    if not isinstance(ref, str) or not ref:
        return None
    if os.path.isabs(ref):
        return ref if os.path.isfile(ref) else None
    return next((os.path.join(base, ref) for base in bases if base
                 and os.path.isfile(os.path.join(base, ref))), None)


def combined_state(states):
    return next((s for s in ("FAIL", "BLOCKED", "STALE", "IN_PROGRESS", "TODO", "NEEDS_APPROVAL", "DONE")
                 if s in states), "TODO")


REF_GATE = "vfx-reference-approval"
_TRACE = None


def artifact_trace():
    """scripts/checks/artifact-trace.py as a module (its file name has a hyphen); loaded once."""
    global _TRACE
    if _TRACE is None:
        spec = importlib.util.spec_from_file_location(
            "artifact_trace", os.path.join(PLUGIN_ROOT, "scripts", "checks", "artifact-trace.py"))
        module = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(module)
        _TRACE = module
    return _TRACE


def reference_signature(root, ref_path, rid, domain):
    """Is the approval record of an approved ref.json committed and signed? Applies artifact-trace's own rule
    (artifact_trace().approval): the record is in HEAD, added by exactly one commit, never modified, and that commit is
    signed by a trusted approver of registry domains.<domain> whose principal is the record's `by`.
    Returns ("verified", None), ("pending", reason) or ("unverified", reason). "pending" is every reason
    artifact-trace gives (it reports them as HUMAN_REQUIRED: a person must commit and sign the record, or fix the keys
    in the registry); "unverified" means git or artifact-trace cannot run here (no git binary, a root that is not the
    top of a git work tree), so nothing was checked."""
    try:
        trace = artifact_trace()
        top = trace.run(root, "rev-parse", "--show-toplevel")
    except Exception as exc:  # no git binary, a blocked subprocess, an unreadable plugin script
        return "unverified", f"git or artifact-trace cannot run ({type(exc).__name__}: {exc})"
    key = lambda p: os.path.normcase(os.path.realpath(p))  # noqa: E731
    if top.returncode or key(top.stdout.strip()) != key(root):
        return "unverified", f"{posix(root)} is not the top of a git work tree"
    try:
        reason = trace.approval(root, rel(ref_path, root), {"id": rid, "domain": domain}, REF_GATE, registry())
    except Exception as exc:
        return "unverified", f"artifact-trace cannot run ({type(exc).__name__}: {exc})"
    return ("verified", None) if reason is None else ("pending", reason)


def reference_board(root, effect, spec_item, dirs, r, skip, evidence):
    """Resolve the spec/direction's stored board, falling back to references collected for this effect."""
    adir = dirs["approvals"][0]
    top = os.path.join(root, dirs["references"][0])
    refs = {}
    for path in walk(top, skip):
        if os.path.basename(path) == "ref.json":
            obj = read_json(path)
            if obj and isinstance(obj.get("id"), str):
                refs[obj["id"]] = (path, obj)
    items = [spec_item] if spec_item else []
    cited_ids = set(cited(spec_item[1])) if spec_item else set()
    directions = scan_kind(root, dirs["direction"][0], r["kinds"]["direction"], skip)
    linked = [i for i in directions if i[1]["id"] in cited_ids]
    items += linked or [i for i in directions if kebab(i[1].get("title", "")) == effect
                        or kebab(os.path.basename(i[0]).split(".", 1)[0]) == effect]
    selected = set()
    for _, obj, data in items:
        text = data.decode("utf-8-sig", errors="replace")
        selected.update(aid for aid in refs if re.search(r"(?<![\w-])" + re.escape(aid) + r"(?![\w-])", text))
        selected.update(re.findall(r"vfx/references/([^/\s`\"<>]+)/", text))
        selected.update(aid for aid in (obj.get("spec") or {}).get("reference_ids", [])
                        if isinstance(aid, str) and re.fullmatch(r["effect_id"], aid))
    if not selected:
        selected = {aid for aid, (_, obj) in refs.items() if obj.get("effect") == effect}
    phases, states, entries = set(), [], []
    for aid in sorted(selected):
        pair = refs.get(aid)
        if not pair:
            evidence.append(f"reference {aid}: no ref.json under {dirs['references'][0]}")
            states.append("IN_PROGRESS")
            continue
        path, obj = pair
        valid_frames = []
        frames = obj.get("frames") if isinstance(obj.get("frames"), list) else []
        for frame in frames:
            if not isinstance(frame, dict):
                continue
            frame_path = resolve_file(frame.get("file"), os.path.dirname(path))
            body = read_bytes(frame_path) if frame_path else None
            if body is not None and hashlib.sha256(body).hexdigest() == frame.get("sha256"):
                valid_frames.append(frame["file"])
        state = "NEEDS_APPROVAL"
        if obj.get("status") == "approved":
            # Same lookup as the other approved artifacts (approval_state): approvals/<ref id>/*.json whose rev is the
            # git blob of this ref.json, gate vfx-reference-approval, by a person (approval.py approve-record
            # --reference). A status written by hand, or a record of another gate or an agent, is not an approval.
            found, record, _ = approval_state(root, adir, aid, read_bytes(path) or b"",
                                              gate=REF_GATE, person=True)
            if found == "ok":
                # The record is not an approval until it is committed and signed (artifact-trace walks front-matter
                # artifacts only, never a ref.json): apply its signature rule to the record here.
                sig, reason = reference_signature(root, path, aid, r["registry"]["domain"])
                if sig == "pending":
                    evidence.append(f"reference {aid}: approval present but not committed/signed ({record})"
                                    + ("" if reason == artifact_trace().PENDING else f": {reason}"))
                    state = "NEEDS_APPROVAL"
                elif sig == "unverified":
                    evidence.append(f"reference {aid}: approval record {record} not verified as committed and signed: "
                                    f"{reason}; artifact-trace verifies it in the authoring repo")
                    state = "DONE"
                else:
                    evidence.append(f"reference {aid}: approval record {record} is committed and signed (artifact-trace rule)")
                    state = "DONE"
            elif found == "stale":
                evidence.append(f"reference {aid}: status approved, but approval record {record} names another revision of its ref.json")
            else:
                evidence.append(f"reference {aid}: status approved, but no approval record under {adir}{aid}/ for its current ref.json")
        if obj.get("schema") != r["schemas"]["reference"] or not valid_frames or len(valid_frames) != len(frames):
            state = "IN_PROGRESS"
        else:
            phase = obj.get("phase")
            phases.update(p for p in ([phase] if isinstance(phase, str) else phase if isinstance(phase, list) else [])
                          if isinstance(p, str))
        entries.append({"id": aid, "path": rel(path, root), "status": obj.get("status"), "state": state})
        states.append(state)
        evidence.append(f"reference {aid}: {obj.get('status')}, {len(valid_frames)} stored frame(s), {state}")
    absent = [p for p in r["reference_phases"] if p not in phases]
    if absent:
        evidence.append("reference board missing phases: " + ", ".join(absent))
        states.append("IN_PROGRESS" if selected else "TODO")
    return entries, combined_state(states)


def procedural_state(tex, root, project, evidence):
    """The provenance shape accepted by the vfx-asset-textures check (read-only, no generator execution)."""
    label = str(tex.get("id") or tex.get("path") or "procedural texture")
    path = resolve_file(tex.get("path"), root, project)
    prov = resolve_file(tex.get("provenance"), root, project, os.path.dirname(path) if path else None)
    obj = read_json(prov) if prov else None
    digest = tex.get("sha256")
    if not obj or any(not isinstance(obj.get(k), str) or not obj[k].strip() for k in ("generator", "version")) \
            or not isinstance(obj.get("params"), dict) or not isinstance(digest, str) \
            or not re.fullmatch(r"[0-9a-f]{64}", digest):
        evidence.append(f"{label}: missing or invalid provenance (generator, version, params, sha256)")
        return "IN_PROGRESS"
    if not path:
        evidence.append(f"{label}: procedural texture file missing")
        return "IN_PROGRESS"
    if hashlib.sha256(read_bytes(path)).hexdigest() != digest or obj.get("sha256") != digest:
        evidence.append(f"{label}: texture and provenance SHA-256 do not match")
        return "FAIL"
    evidence.append(f"{label}: procedural texture and provenance bind SHA-256 {digest[:12]}")
    return "DONE"


# ---------------------------------------------------------------- texture source ladder


def load_texture_sources(r):
    """(routing config from data/plan.json, the kind table from its file or None when unreadable)."""
    cfg = r.get("texture_routing") or {}
    return cfg, read_json(os.path.join(HERE, "data", cfg.get("file", "texture-sources.json")))


def split_row(line):
    cells = re.split(r"(?<!\\)\|", line.strip())
    if cells and not cells[0].strip():
        cells = cells[1:]
    if cells and not cells[-1].strip():
        cells = cells[:-1]
    return [c.strip().replace("\\|", "|") for c in cells]


def texture_table(body, heading):
    """(lower-cased header cells, rows) of the first Markdown table under the heading, or (None, [])."""
    lines = body.splitlines()
    start = next((i + 1 for i, line in enumerate(lines)
                  if re.match(r"^#{1,6}\s+" + re.escape(heading), line, re.I)), None)
    if start is None:
        return None, []
    header, rows = None, []
    for line in lines[start:]:
        if re.match(r"^#{1,6}\s", line):
            break
        if not line.lstrip().startswith("|"):
            if header is not None:
                break
            continue
        cells = split_row(line)
        if header is None:
            header = [c.strip("`* ").lower() for c in cells]
        elif not (cells and all(re.fullmatch(r":?-+:?", c.replace(" ", "")) for c in cells if c)):
            rows.append(cells)
    return header, rows


def spec_body(data):
    """The Markdown after the ---json front matter of a spec file ('' for a JSON spec or unreadable bytes)."""
    try:
        text = data.decode("utf-8-sig")
    except (UnicodeDecodeError, AttributeError):
        return ""
    m = FRONT.match(text)
    return text[m.end():] if m else ""


def editor_command(cfg, kinds, kind):
    """The vfxcli command of an editor-procedural kind: the verb's own kind name (UnityVFX ProceduralVerb 'kind' argument)
    comes from the kind's editor_verb_kind in the table, passed as the verb's JSON arguments."""
    verb_kind = (kinds.get(kind) or {}).get("editor_verb_kind") or kind
    return cfg["editor_command"].format(kind=kind, args=json.dumps({"kind": verb_kind}))


def route_textures(spec_item, spec_obj, r, evidence):
    """Resolve the spec's 'Textures to make' rows through the kind table. Returns (rows, states): one dict per row
    (keys in the module docstring) and the step states its FAIL and NEEDS_APPROVAL rows contribute. A table without
    a Kind column is only noted in evidence and keeps the old grading."""
    cfg, table = load_texture_sources(r)
    if not spec_item or not spec_item[2] or not cfg:
        return [], []
    header, raw = texture_table(spec_body(spec_item[2]), cfg["heading"])
    if header is None:
        return [], []
    cols = {name: next((i for i, h in enumerate(header) if h in aliases), None) for name, aliases in cfg["columns"].items()}
    if cols["kind"] is None:
        evidence.append(f"texture table has no Kind column: see {cfg['ladder_ref']}")
        return [], []
    if not table or not isinstance(table.get("kinds"), dict):
        evidence.append(f"{cfg['file']} is unreadable: texture rows not resolved")
        return [], []
    kinds, classes = table["kinds"], table.get("classes") or {}
    past_draft = (spec_obj or {}).get("status") != cfg["draft_status"]
    rows, states = [], []

    def cell(cells, name):
        i = cols.get(name)
        v = cells[i].strip().strip("`").strip() if i is not None and i < len(cells) else ""
        return "" if v.lower() in cfg["empty_cells"] else v

    for n, cells in enumerate(raw, 1):
        row = {"id": cell(cells, "id") or f"row-{n}", "kind": cell(cells, "kind"), "class": None, "source": None,
               "generator": None, "command": None, "purpose": None, "reason": cell(cells, "reason") or None,
               "gen_run": next(iter(re.findall(r"AGEN-[A-Za-z0-9][A-Za-z0-9-]*", " ".join(cells))), None),
               "state": None, "problems": []}
        rows.append(row)

        def fail(msg):
            row["problems"].append(msg)
            row["state"] = "FAIL"
            states.append("FAIL")

        def settle(msg):
            """A problem that fails once the spec is past draft and is a warning while it is draft."""
            if past_draft:
                fail(msg)
            else:
                row["problems"].append("warning: " + msg)
            return past_draft

        kdef = kinds.get(row["kind"])
        if not kdef:
            fail(f"unknown kind {row['kind']!r}: the kinds are listed in {cfg['file']}")
            continue
        cdef = classes.get(kdef["class"]) or {}
        row["class"] = kdef["class"]
        allowed = kdef.get("sources") or cdef.get("sources") or []
        want = cell(cells, "source").lower()
        source = allowed[0] if not want and allowed else None
        if want:
            hits = [k for k, pat in cfg["source_patterns"].items() if re.search(pat, want)]
            source = want if want in cfg["source_patterns"] else (hits[0] if len(hits) == 1 else None)
        if not source:
            fail(f"source {want!r} is neither procedural nor gen-run")
            continue
        row["source"] = source
        if source not in allowed:
            fail(f"source {source} is not allowed for {row['kind']} (class {row['class']}: allowed {', '.join(allowed)})"
                 + ("; a data map is never made by a gen-run" if source == "gen-run" and row["class"] == "data" else ""))
            continue
        gen = cell(cells, "generator")
        if source == "procedural":
            texspec = re.search(r"[\w./~-]+\.texspec\.json", gen)
            editor = re.search(r"editor-procedural:([a-z][a-z0-9-]*)", gen)
            if gen and texspec:
                row["generator"] = texspec.group(0)
                row["command"] = cfg["texgen_command"].format(texspec=texspec.group(0))
            elif gen and editor:
                if editor.group(1) not in kinds:
                    fail(f"generator editor-procedural:{editor.group(1)} names no known kind")
                    continue
                if not kinds[editor.group(1)].get("editor_verb_kind"):
                    fail(f"generator editor-procedural:{editor.group(1)}: the procedural verb has no generator for kind "
                         f"{editor.group(1)} (kinds with one: "
                         + ", ".join(k for k, v in kinds.items() if v.get("editor_verb_kind")) + ")")
                    continue
                row["generator"] = "editor-procedural:" + editor.group(1)
                row["command"] = editor_command(cfg, kinds, editor.group(1))
            elif gen:
                fail(f"unknown generator {gen!r}: name a texgen texspec path (<name>.texspec.json) or editor-procedural:<kind>")
                continue
            elif "texgen" in kdef:
                row["generator"] = "texgen"
                row["command"] = cfg["texgen_command"].format(texspec=cfg["texspec_placeholder"])
            elif "editor" in kdef:
                row["generator"] = kdef["editor"]
                row["command"] = editor_command(cfg, kinds, kdef["editor"].split(":", 1)[1])
            else:
                settle(f"procedural {row['kind']} names no generator and the kind has no default"
                       + (f" (candidate: {kdef['procedural_candidate']})" if kdef.get("procedural_candidate") else "")
                       + ": name a texspec path or editor-procedural:<kind>")
                continue
            row["state"] = "TODO"
        else:
            if re.search(r"\.texspec\.json|editor-procedural:", gen):
                fail(f"gen-run row names the procedural generator {gen!r}: a gen-run names an asset-gen purpose")
                continue
            row["purpose"] = gen or kdef.get("purpose") or cfg["default_purpose"]
            row["generator"] = "asset-gen:" + row["purpose"]
            if cdef.get("gen_run") == "reason" and (not row["reason"] or re.match(r"tbd\b", row["reason"], re.I)):
                if settle(f"{row['kind']} is a shape kind: a gen-run needs a recorded reason that names the procedural "
                          "candidate and the critic or side-by-side row it failed"):
                    continue
            row["state"] = "NEEDS_APPROVAL"
    return rows, states


def describe_row(row):
    head = f"texture {row['id']}: kind {row['kind'] or '-'} ({row['class'] or '-'}), source {row['source'] or '-'}"
    if row["command"]:
        head += f", make with: {row['command']}"
    elif row["purpose"]:
        head += f", asset-gen purpose {row['purpose']}"
    elif row["generator"]:
        head += f", generator {row['generator']}"
    return head + f" [{row['state'] or 'unresolved'}]" + "".join("; " + p for p in row["problems"])


def grade_critic(path, ref, stats_hash, r, evidence):
    obj = read_json(path) if path else None
    if not obj or obj.get("schema") != r["schemas"]["critique"]:
        evidence.append("no independent critique (" + r["schemas"]["critique"] + ") for the capture")
        return "IN_PROGRESS", None
    grader, builder = obj.get("grader_session"), obj.get("builder_session")
    evidence.append(f"critic grader_session={grader!r}, builder_session={builder!r}")
    for key in ("grader_model", "independence"):
        if key in obj:
            evidence.append(f"{key}={obj[key]}")
    # Same identity rule as the vfx-critique check (scripts/checks/domains/vfx.py _critique_rows): both sessions are
    # non-empty strings, compared without surrounding whitespace, so a padded builder session is still the builder.
    if not all(isinstance(s, str) and s.strip() for s in (grader, builder)):
        evidence.append("both critic session identities are required (grader_session and builder_session must be "
                        "non-empty strings)")
        return "IN_PROGRESS", obj
    if grader.strip() == builder.strip():
        evidence.append(f"grader_session equals builder_session ({grader.strip()!r} after stripping whitespace): "
                        "the builder cannot be the independent critic")
        return "FAIL", obj
    if obj.get("stats_hash") != stats_hash:
        evidence.append(f"critique stats_hash {obj.get('stats_hash')} is not current capture {stats_hash}")
        return "STALE", obj
    if ref and ref.get("sha256") != hashlib.sha256(read_bytes(path)).hexdigest():
        evidence.append("cited critique SHA-256 does not match the critique file")
        return "STALE", obj
    rows = obj.get("rows") if isinstance(obj.get("rows"), list) else []
    fails = [str(row.get("id")) for row in rows if isinstance(row, dict) and row.get("grade") == "FAIL"]
    if fails:
        evidence.append("critique FAIL rows: " + ", ".join(fails))
        return "FAIL", obj
    schema = read_json(os.path.join(PLUGIN_ROOT, "docs", "schemas", "vfx-critique.schema.json")) or {}
    required = schema.get("$defs", {}).get("required_rows", {}).get("const", {})
    by_id = {row.get("id"): row for row in rows if isinstance(row, dict) and isinstance(row.get("id"), str)}
    incomplete = [aid for aid, tier in required.items() if aid not in by_id or by_id[aid].get("tier") != tier]
    for row in rows:
        if not isinstance(row, dict):
            incomplete.append("invalid row")
            continue
        ev = row.get("evidence")
        ev_ok = isinstance(ev, dict) and (isinstance(ev.get("frame"), str) and ev["frame"].strip()
                                        or isinstance(ev.get("number"), (int, float))
                                        and not isinstance(ev["number"], bool))
        na = row.get("grade") == "N/A" and isinstance(row.get("note"), str) and row["note"].strip()
        if row.get("grade") not in ("PASS", "WARN", "N/A") or (row.get("tier") in ("A", "B") and not (na or ev_ok)):
            incomplete.append(str(row.get("id")))
    if not rows or not obj.get("references") or incomplete:
        evidence.append("critique incomplete rows/references: " + ", ".join(incomplete))
        return "IN_PROGRESS", obj
    # The production critic records who graded and how independent it was; a legacy record without them stays open.
    model, independence = obj.get("grader_model"), obj.get("independence")
    absent = [] if isinstance(model, str) and model.strip() else ["grader_model (a non-empty model identifier)"]
    allowed = (schema.get("properties", {}).get("independence") or {}).get("enum") or []
    if not allowed or independence not in allowed:
        absent.append("independence (" + " or ".join(allowed) + f", got {independence!r})")
    if absent:
        evidence.append("critique missing critic metadata: " + "; ".join(absent) + ": record it and grade again")
        return "IN_PROGRESS", obj
    evidence.append(f"independent critique binds current stats_hash {stats_hash[:12]}, {len(rows)} rows, no FAIL")
    return "DONE", obj


def build(request, effect=None, root=None, project=None, style=None, spec=None, asset=None, gen_runs=(),
          captures=None, lint=None):
    r = rules()
    reg = registry()
    words = re.sub(r"https?://\S+", " ", request or "")
    dirs = authoring_dirs(reg, r)
    skip = set(r["skip_dirs"])
    vfx_domain = (reg.get("domains") or {}).get(r["registry"]["domain"]) or {}
    lead_skill = vfx_domain.get("lead") or "vfx"
    plan = {"schema": SCHEMA, "request": request, "status": "PLAN", "effect": None,
            "context": {"root": None, "root_source": None, "project": None, "paths": {k: v[0] for k, v in dirs.items()},
                        "path_sources": {k: v[1] for k, v in dirs.items()}, "style": None, "spec": None, "asset": None,
                        "recipe": None, "built_asset": None, "capture": None, "lint": None, "gen_runs": [], "texture_rows": [],
                        "effect_file": None, "references": [], "critique": None},
            "steps": [], "current_step": None, "missing": [],
            "lead": {"skill": lead_skill, "route": ["--domain", r["registry"]["domain"]]}, "next": []}
    if not effect and not any_match(r["vfx_signals"], words):
        plan["status"] = "NOT_VFX"
        plan["lead"] = None
        plan["next"] = ["not a VFX request: use rpg-factory:factory-core directly"]
        return plan
    ctx = plan["context"]
    missing = plan["missing"]

    effect = effect or effect_from_text(words, r)
    if effect and not re.fullmatch(r["effect_id"], effect):
        raise Usage(f"effect id {effect!r} is not a kebab-case recipe id")
    plan["effect"] = effect
    if not effect:
        missing.append({"item": "effect-id", "why": "the plan grades one effect, named by its recipe id",
                        "how": "pass --effect <kebab-case id> (the id of <Name>.vfxrecipe.json)"})

    if root:
        ctx["root_source"] = "arg"
        if not os.path.isdir(root):
            missing.append({"item": "authoring-root", "why": f"{posix(root)} is not a directory",
                            "how": "pass --root <the authoring repo that holds vfx/ and assetgen/>"})
            root = None
    else:
        root, ws = default_root(reg, r)
        ctx["root_source"] = "workspace" if root else None
        if not root:
            missing.append({"item": "authoring-root",
                            "why": "no --root and no authoring repo in the workspace"
                                   + (f" ({posix(ws)})" if ws else " (no workspace found)"),
                            "how": "pass --root <the authoring repo that holds vfx/ and assetgen/>"})
    ctx["root"] = posix(os.path.abspath(root)) if root else None

    if project and not os.path.isdir(project):
        missing.append({"item": "project", "why": f"{posix(project)} is not a directory",
                        "how": "pass --project <the Unity project or com.cuvara.vfx package that holds the effect folder>"})
        project = None
    elif not project:
        missing.append({"item": "project", "why": "the recipe, the built .vfx and the captures live in a Unity project or package",
                        "how": "pass --project <the Unity project or com.cuvara.vfx package that holds the effect folder>"})
    ctx["project"] = posix(os.path.abspath(project)) if project else None
    adir = dirs["approvals"][0]
    steps = {s["id"]: {"n": i, "id": s["id"], "title": s["title"], "state": None, "evidence": [],
                       "lead": (reg.get("domains") or {}).get(s["lead_domain"], {}).get("lead") or s["lead_skill"],
                       "action": s["action"]} for i, s in enumerate(r["steps"], 1)}

    # 1 style profile
    st = steps["style"]
    style_obj = None
    if style:
        item, err = find_artifact(style, root, dirs["style"][0], r["kinds"]["style"], skip)
        if err:
            missing.append({"item": "style-profile", "why": err, "how": "pass --style <the project's vfx-style artifact>"})
            st["state"] = "NOT_AVAILABLE"
            st["evidence"].append(err)
    elif root:
        found = scan_kind(root, dirs["style"][0], r["kinds"]["style"], skip)
        if len(found) > 1:
            names = ", ".join(f"{o['id']} ({rel(p, root)})" for p, o, _ in found)
            missing.append({"item": "style-profile", "why": f"several vfx-style profiles: {names}",
                            "how": "pass --style <the profile of this project and binding>"})
            st["state"] = "NOT_AVAILABLE"
            st["evidence"].append(f"several vfx-style profiles under {dirs['style'][0]}")
            item = None
        else:
            item = found[0] if found else None
    else:
        item = None
        st["state"] = "NOT_AVAILABLE"
        st["evidence"].append("no authoring root")
    if item:
        path, style_obj, data = item
        ctx["style"] = {"id": style_obj["id"], "path": rel(path, root) if root else posix(path),
                        "status": style_obj.get("status"),
                        "assetgen_style": (style_obj.get("spec") or {}).get("assetgen_style")}
        st["state"] = lifecycle_state(style_obj, data, root, adir, r, style_obj.get("binding_values") is True, st["evidence"])
    elif st["state"] is None:
        st["state"] = "TODO"
        st["evidence"].append(f"no vfx-style artifact under {dirs['style'][0]}")

    # 3 composition, recipe and built asset (found first: other steps are matched by its file stem)
    sr = steps["compose"]
    recipe = recipe_data = None
    stem = None
    if project and effect:
        found = []
        for path in walk(project, skip):
            if path.endswith(r["recipe_suffix"]):
                obj = read_json(path)
                if obj and obj.get("id") == effect:
                    found.append((path, obj))
        if len(found) > 1:
            names = ", ".join(rel(p, project) for p, _ in found)
            missing.append({"item": "recipe", "why": f"several recipes with id {effect}: {names}",
                            "how": "keep one recipe per effect id, or pass --project <the folder of one of them>"})
            sr["state"] = "NOT_AVAILABLE"
            sr["evidence"].append(f"several recipes with id {effect}")
        elif found:
            path, obj = found[0]
            recipe, recipe_data = path, read_bytes(path)
            stem = os.path.basename(path)[: -len(r["recipe_suffix"])]
            sha = hashlib.sha256(recipe_data).hexdigest()
            built = os.path.join(os.path.dirname(path), stem + r["asset_suffix"])
            ctx["recipe"] = {"path": rel(path, project), "sha256": sha, "schema": obj.get("schema"),
                             "vfx_graph": obj.get("vfx_graph")}
            if obj.get("schema") != r["schemas"]["recipe"]:
                sr["state"] = "FAIL"
                sr["evidence"].append(f"{rel(path, project)} schema {obj.get('schema')!r}, expected {r['schemas']['recipe']}")
            elif os.path.isfile(built):
                ctx["built_asset"] = {"path": rel(built, project), "meta": os.path.isfile(built + ".meta")}
                sr["state"] = "DONE"
                sr["evidence"].append(f"recipe {rel(path, project)} (sha256 {sha[:12]}), built {rel(built, project)}"
                                      + ("" if os.path.isfile(built + ".meta") else " (no .meta: not imported by Unity yet)"))
            else:
                sr["state"] = "IN_PROGRESS"
                sr["evidence"].append(f"recipe {rel(path, project)} present, {stem}{r['asset_suffix']} not built")
            effect_path = os.path.join(os.path.dirname(path), stem + r["effect_suffix"])
            effect_obj = read_json(effect_path)
            if effect_obj:
                ctx["effect_file"] = {"path": rel(effect_path, project), "schema": effect_obj.get("schema")}
                sr["evidence"].append(f"composition source {rel(effect_path, project)}")
                if effect_obj.get("schema") != r["schemas"]["effect"]:
                    sr["state"] = "FAIL"
                    sr["evidence"].append(f"composition schema must be {r['schemas']['effect']}")
            elif sr["state"] != "FAIL":
                sr["state"] = "IN_PROGRESS"
                sr["evidence"].append("recipe without an effect file: compose from the module library with "
                                      "Tools~/vfxcli.py compose; raw ops only inside a new module with tests")
        else:
            sr["state"] = "TODO"
            sr["evidence"].append(f"no *{r['recipe_suffix']} with id {effect} under the project")
            for path in walk(project, skip):
                if not path.endswith(r["effect_suffix"]):
                    continue
                obj = read_json(path)
                if obj and (obj.get("id") == effect or kebab(obj.get("name", "")) == effect):
                    stem = os.path.basename(path)[:-len(r["effect_suffix"])]
                    ctx["effect_file"] = {"path": rel(path, project), "schema": obj.get("schema")}
                    sr["state"] = "IN_PROGRESS" if obj.get("schema") == r["schemas"]["effect"] else "FAIL"
                    sr["evidence"].append(f"composition source {rel(path, project)} exists: compose and build it")
                    break
    else:
        sr["state"] = "NOT_AVAILABLE"
        sr["evidence"].append("no project" if not project else "no effect id")

    names = {n for n in (effect, kebab(stem) if stem else None) if n}

    # 8 vfx-asset record (matched by the asset path's stem)
    sa = steps["record"]
    asset_item = None
    if asset:
        asset_item, err = find_artifact(asset, root, dirs["asset"][0], r["kinds"]["asset"], skip)
        if err:
            missing.append({"item": "vfx-asset", "why": err, "how": "pass --asset <the effect's vfx-asset id or file>"})
            sa["state"] = "NOT_AVAILABLE"
            sa["evidence"].append(err)
    elif root and names:
        found = []
        for item in scan_kind(root, dirs["asset"][0], r["kinds"]["asset"], skip):
            obj = item[1]
            paths = [(obj.get("spec") or {}).get("asset_path"), (obj.get("delivery") or {}).get("path")]
            stems = {kebab(os.path.basename(p).split(".", 1)[0]) for p in paths if isinstance(p, str) and p}
            if stems & names or (stem and stems & {stem.lower()}):
                found.append(item)
        if len(found) > 1:
            ids = ", ".join(o["id"] for _, o, _ in found)
            missing.append({"item": "vfx-asset", "why": f"several vfx-asset records name this effect: {ids}",
                            "how": "pass --asset <the effect's vfx-asset id>"})
            sa["state"] = "NOT_AVAILABLE"
            sa["evidence"].append("several vfx-asset records")
        else:
            asset_item = found[0] if found else None
    asset_obj = asset_item[1] if asset_item else None

    # vfx-spec: --spec, else cited by the record, else the spec whose title names the effect
    spec_obj = None
    if spec:
        item, err = find_artifact(spec, root, dirs["spec"][0], r["kinds"]["spec"], skip)
        if err:
            missing.append({"item": "vfx-spec", "why": err, "how": "pass --spec <the effect's vfx-spec id or file>"})
        spec_obj = item[1] if item else None
        spec_item = item
    elif root:
        specs = scan_kind(root, dirs["spec"][0], r["kinds"]["spec"], skip)
        ids = set(cited(asset_obj))
        found = [i for i in specs if i[1]["id"] in ids] or [
            i for i in specs if names & {kebab(str(i[1].get("title") or "")), kebab(os.path.basename(i[0]).split(".", 1)[0])}]
        if len(found) > 1:
            missing.append({"item": "vfx-spec", "why": "several vfx-specs match this effect: "
                                                       + ", ".join(o["id"] for _, o, _ in found),
                            "how": "pass --spec <the effect's vfx-spec id>"})
        spec_item = found[0] if len(found) == 1 else None
        spec_obj = spec_item[1] if spec_item else None
    else:
        spec_item = None
    if spec_obj:
        ctx["spec"] = {"id": spec_obj["id"], "path": rel(spec_item[0], root) if root else posix(spec_item[0]),
                       "status": spec_obj.get("status")}

    # 2 reference board and texture sources, shown to the owner together
    sg = steps["look-target"]
    textures = [t for obj in (spec_obj, asset_obj) if obj
                for t in ((obj.get("spec") or {}).get("textures") or []) if isinstance(t, dict)]
    run_ids = list(dict.fromkeys([g if g.startswith("AGEN-") else "AGEN-" + g for g in gen_runs]
                                 + [x for x in cited(spec_obj) + cited(asset_obj) if x.startswith("AGEN-")]
                                 + [t["gen_run_id"] for t in textures if isinstance(t.get("gen_run_id"), str)]))
    profile_style = (ctx["style"] or {}).get("assetgen_style")
    if not root:
        sg["state"] = "NOT_AVAILABLE"
        sg["evidence"].append("no authoring root")
    else:
        ctx["references"], board_state = reference_board(root, effect, spec_item, dirs, r, skip, sg["evidence"])
        states = [board_state]
        procedural = [t for t in textures if t.get("source") == "procedural"]
        states += [procedural_state(t, root, project, sg["evidence"]) for t in procedural]
        routed, route_states = route_textures(spec_item, spec_obj, r, sg["evidence"])
        ctx["texture_rows"] = routed
        states += route_states
        sg["evidence"] += [describe_row(row) for row in routed]
        if not run_ids and not procedural:
            states.append("TODO")
            sg["evidence"].append(r["texture_routing"]["no_sources_text"])
        for aid in run_ids:
            path = os.path.join(root, dirs["gen_run"][0], aid[len("AGEN-"):], "run.md")
            obj, data = read_artifact(path)
            entry = {"id": aid, "path": rel(path, root), "status": None, "style": None, "state": None}
            ev = []
            if not obj or obj.get("kind") != r["kinds"]["gen_run"] or obj.get("id") != aid:
                entry["state"] = "TODO"
                ev.append(f"{aid} is cited but {rel(path, root)} is not its gen-run")
            else:
                spec_g = obj.get("spec") or {}
                entry["status"] = obj.get("status")
                entry["style"] = (spec_g.get("style") or {}).get("id")
                entry["state"] = lifecycle_state(obj, data, root, adir, r, True, ev)
                if spec_g.get("handoff_domain") not in (None, r["registry"]["domain"]):
                    ev.append(f"{aid} hands off to {spec_g.get('handoff_domain')}, not {r['registry']['domain']}")
                    entry["state"] = "FAIL"
                if profile_style and entry["style"] and entry["style"] != profile_style:
                    ev.append(f"{aid} style {entry['style']} is not the profile's assetgen_style {profile_style}")
                    entry["state"] = "FAIL"
            ctx["gen_runs"].append(entry)
            sg["evidence"] += ev
            states.append(entry["state"])
        # A gen row is covered only by an approved gen-run it cites (AGEN id in the row); every other gen row waits for
        # the owner's approval of its gen-run. A procedural row never needs approval: it is DONE once its texture and
        # provenance (same texture id in spec.textures) bind, else TODO until made.
        done_runs = {e["id"] for e in ctx["gen_runs"] if e["state"] == "DONE"}
        made = {t.get("id"): procedural_state(t, root, project, []) for t in procedural if t.get("id")}
        for row in routed:
            if row["state"] == "NEEDS_APPROVAL":
                if row["gen_run"] in done_runs:
                    row["state"] = "DONE"
                else:
                    states.append("NEEDS_APPROVAL")
            elif row["state"] == "TODO" and made.get(row["id"]) == "DONE":
                row["state"] = "DONE"
            elif row["state"] in ("TODO", None):
                # None: a draft spec's procedural row that names no generator (settle() only warns); it is unresolved.
                states.append("TODO")
        sg["state"] = combined_state(states)

    # 4 capture (lint and the independent critic are separate steps)
    sc = steps["capture"]
    capture_path = None
    cap_dir = captures or (os.path.join(project, r["defaults"]["captures_dir"]) if project else None)
    if captures and not os.path.isdir(captures):
        missing.append({"item": "captures", "why": f"{posix(captures)} is not a directory",
                        "how": "pass --captures <the folder capture wrote stats.json under>"})
        cap_dir = None
    if not recipe:
        sc["state"] = "NOT_AVAILABLE" if sr["state"] == "NOT_AVAILABLE" else "TODO"
        sc["evidence"].append("no recipe: nothing to capture yet")
    else:
        sha = ctx["recipe"]["sha256"]
        current, stale = [], []
        for path in walk(cap_dir, skip):
            if os.path.basename(path) != r["capture_file"]:
                continue
            obj = read_json(path)
            if not obj or obj.get("schema") not in r["schemas"]["capture"]:
                continue
            eff = obj.get("effect") or ""
            eff_stem = os.path.basename(eff).split(".", 1)[0] if isinstance(eff, str) else ""
            if obj.get("recipe_sha256") == sha:
                current.append((path, obj))
            elif eff_stem and (eff_stem == stem or kebab(eff_stem) in names):
                stale.append((path, obj))
        want = (style_obj.get("spec") or {}).get("capture") if style_obj else None
        want = want if isinstance(want, dict) else None
        cond = lambda o: {k: o.get(k) for k in ("camera", "lighting", "seed")}
        if want:
            current.sort(key=lambda x: cond(x[1]) != {k: want.get(k) for k in ("camera", "lighting", "seed")})
        if not current:
            if stale:
                sc["state"] = "STALE"
                sc["evidence"].append(f"{len(stale)} capture(s) of this effect name another recipe_sha256 "
                                      f"(first: {rel(stale[0][0], cap_dir)}); capture the current recipe again")
            else:
                sc["state"] = "TODO"
                sc["evidence"].append(f"no {r['capture_file']} with recipe_sha256 {sha[:12]} under "
                                      + (posix(cap_dir) if cap_dir else "the captures folder"))
        else:
            path, obj = current[0]
            capture_path = path
            ctx["capture"] = {"path": rel(path, cap_dir), "conditions": cond(obj),
                              "alive_peak": (obj.get("alive") or {}).get("peak"),
                              "schema": obj.get("schema"), "sha256": hashlib.sha256(read_bytes(path)).hexdigest(),
                              "quality_tiers": obj.get("quality_tiers")}
            sc["state"] = "DONE"
            sc["evidence"].append(f"capture {rel(path, cap_dir)} ({obj.get('schema')}) binds the recipe; conditions {cond(obj)}")
            if isinstance(obj.get("quality_tiers"), dict):
                sc["evidence"].append("capture quality tiers: " + ", ".join(sorted(obj["quality_tiers"])))
            if want and cond(obj) != {k: want.get(k) for k in ("camera", "lighting", "seed")}:
                sc["state"] = "FAIL"
                sc["evidence"].append(f"viewing conditions differ from the profile's {want}")

    # 5 independent critic: the builder can never mark its own capture DONE
    sk = steps["critic"]
    critique_path = None
    critique_ref = next(((obj.get("spec") or {}).get("critique") for obj in (spec_obj, asset_obj)
                         if obj and isinstance((obj.get("spec") or {}).get("critique"), dict)), None)
    if not capture_path:
        sk["state"] = "NOT_AVAILABLE" if sc["state"] == "NOT_AVAILABLE" else "TODO"
        sk["evidence"].append("no current capture for an independent critic")
    else:
        cap_parent = os.path.dirname(capture_path)
        critique_path = (resolve_file(critique_ref.get("path"), root, project, cap_parent) if critique_ref
                         else resolve_file(r["critique_file"], cap_parent))
        sk["state"], obj = grade_critic(critique_path, critique_ref, ctx["capture"]["sha256"], r, sk["evidence"])
        if obj:
            ctx["critique"] = {"path": posix(critique_path), "stats_hash": obj.get("stats_hash"),
                               "grader_session": obj.get("grader_session"), "builder_session": obj.get("builder_session")}
            ctx["critique"].update({k: obj[k] for k in ("grader_model", "independence") if k in obj})

    # 6 lint: recipe and capture binding, performance per tier and the golden anchor
    sl = steps["lint"]
    lint_path = lint or (next((os.path.join(os.path.dirname(capture_path), n) for n in r["lint_files"]
                              if os.path.isfile(os.path.join(os.path.dirname(capture_path), n))), None)
                        if capture_path else None)
    res = read_json(lint_path) if lint_path else None
    if lint and res is None:
        missing.append({"item": "lint", "why": f"{posix(lint)} is not a JSON lint result",
                        "how": "pass --lint <the JSON vfx_style.py lint printed>"})
    if not capture_path:
        sl["state"] = "NOT_AVAILABLE" if sc["state"] == "NOT_AVAILABLE" else "TODO"
        sl["evidence"].append("no current capture to lint")
    elif not res or res.get("schema") != r["schemas"]["lint"]:
        sl["state"] = "IN_PROGRESS"
        sl["evidence"].append("no lint result (" + r["schemas"]["lint"] + ") next to the capture")
    else:
        rows = res["rows"] if isinstance(res.get("rows"), list) else []
        fails = [str(x.get("id")) for x in rows if isinstance(x, dict) and x.get("state") == "FAIL"]
        bound = lint_recipe_sha(res)
        inputs = res.get("inputs") if isinstance(res.get("inputs"), dict) else {}
        stats_ref = inputs.get("stats")
        # Only a digest recorded when lint ran binds it to a capture: a path-only (legacy) input is never hashed
        # here, since the file at that path may have been overwritten after the lint ran.
        stats_sha = stats_ref.get("sha256") if isinstance(stats_ref, dict) else None
        stats_sha = stats_sha if isinstance(stats_sha, str) and re.fullmatch(r"[0-9a-f]{64}", stats_sha) else None
        absent = [aid for aid in r["required_lint_rows"] if not any(
            isinstance(row, dict) and row.get("id") == aid and row.get("state") in ("PASS", "WARN") for row in rows)]
        ctx["lint"] = {"path": posix(lint_path) if lint else rel(lint_path, cap_dir), "rows": len(rows),
                       "fail": len(fails), "recipe_sha256": bound, "stats_hash": stats_sha}
        if fails:
            sl["state"] = "FAIL"
            sl["evidence"].append(f"lint: {len(fails)} FAIL row(s): {', '.join(fails)}")
        elif not bound:
            sl["state"] = "IN_PROGRESS"
            sl["evidence"].append("lint result names no recipe SHA-256 (inputs.recipe.sha256): lint again")
        elif bound != ctx["recipe"]["sha256"]:
            sl["state"] = "STALE"
            sl["evidence"].append(f"lint result is bound to recipe sha256 {bound[:12]}, not the current recipe: lint again")
        elif stats_sha and stats_sha != ctx["capture"]["sha256"]:
            sl["state"] = "STALE"
            sl["evidence"].append("lint result is bound to another capture: lint again")
        elif not stats_sha or absent:
            sl["state"] = "IN_PROGRESS"
            if not stats_sha:
                sl["evidence"].append("lint result records no capture digest (inputs.stats.sha256) from when it ran: "
                                      "a path-only stats input is not bound to the current capture; lint again")
            sl["evidence"].append("lint missing current capture binding or completed rows: " + ", ".join(absent))
        else:
            sl["state"] = "DONE"
            sl["evidence"].append(f"lint bound to recipe sha256 {bound[:12]} and current capture: {len(rows)} rows, no FAIL")

    # 7 owner Play-mode review: only the human gate for this exact artifact revision counts
    sh = steps["review"]
    if not root:
        sh["state"] = "NOT_AVAILABLE"
        sh["evidence"].append("no authoring root")
    elif not asset_item:
        sh["state"] = "NEEDS_APPROVAL"
        sh["evidence"].append("no vfx-asset revision with a person's vfx-visual-review approval")
    else:
        _, obj, data = asset_item
        state, record, _ = approval_state(root, adir, obj["id"], data, gate=r["review_gate"], person=True)
        sh["state"] = "DONE" if state == "ok" else "NEEDS_APPROVAL"
        sh["evidence"].append(f"{obj['id']} vfx-visual-review: {state}, record {record}; "
                              "artifact-trace verifies the person's SSH-signed commit")

    # 8 vfx-asset record state
    if sa["state"] is None:
        if not root:
            sa["state"] = "NOT_AVAILABLE"
            sa["evidence"].append("no authoring root")
        elif not asset_obj:
            sa["state"] = "TODO"
            sa["evidence"].append(f"no vfx-asset record under {dirs['asset'][0]} names this effect")
        else:
            path, obj, data = asset_item
            aspec = obj.get("spec") or {}
            ctx["asset"] = {"id": obj["id"], "path": rel(path, root), "status": obj.get("status"),
                            "asset_path": aspec.get("asset_path")}
            sa["state"] = lifecycle_state(obj, data, root, adir, r, obj.get("binding_values") is True, sa["evidence"])
            target = asset_file(project, aspec.get("asset_path"))
            if target:
                body = read_bytes(target)
                hashes = {hashlib.sha1(body).hexdigest(), hashlib.sha256(body).hexdigest(), git_blob(body)}
                if str(aspec.get("hash", "")).lower() not in hashes:
                    sa["evidence"].append(f"hash {str(aspec.get('hash'))[:12]} does not match {rel(target, project)}")
                    if sa["state"] in ("DONE", "NEEDS_APPROVAL"):
                        sa["state"] = "STALE"
                else:
                    sa["evidence"].append(f"hash matches {rel(target, project)}")
            elif aspec.get("asset_path"):
                sa["evidence"].append(f"{aspec.get('asset_path')} is not in the project: hash not verified")
            absent = []
            if not spec_obj or spec_obj["id"] not in cited(obj):
                absent.append("vfx-spec source")
            if any(aid not in cited(obj) for aid in run_ids):
                absent.append("gen-run sources")
            for key in ("critique", "lint"):
                if not isinstance(aspec.get(key), dict):
                    absent.append(key)
            if absent:
                sa["evidence"].append("delivery record missing citations: " + ", ".join(absent))
                if sa["state"] == "DONE":
                    sa["state"] = "IN_PROGRESS"
            else:
                sa["evidence"].append("delivery cites spec, gen-runs, critique and lint")
            if sa["state"] == "STALE" and sh["state"] == "DONE":
                sh["state"] = "NEEDS_APPROVAL"
                sh["evidence"].append("delivery hash changed: refresh the record and repeat the person's Play-mode review")

    plan["steps"] = [steps[s["id"]] for s in r["steps"]]
    cur = next((s for s in plan["steps"] if s["state"] != "DONE"), None)
    plan["current_step"] = cur["id"] if cur else None
    if missing:
        plan["status"] = "NEEDS_CONTEXT"
        plan["next"] = ["ask the user for exactly: " + "; ".join(f"{m['item']} ({m['how']})" for m in missing),
                        "stop: do not author, build, capture or route until they answer"]
        return plan
    route = " ".join(plan["lead"]["route"])
    plan["next"] = [f"invoke rpg-factory:factory-core and Route with: factory-context.sh {route}",
                    f"then invoke the lead rpg-factory:{lead_skill}"]
    if cur:
        plan["next"].append(f"step {cur['n']} {cur['id']} ({cur['state']}): {cur['action']}"
                            + (f" (lead rpg-factory:{cur['lead']})" if cur["lead"] != lead_skill else ""))
        if cur["state"] == "NEEDS_APPROVAL":
            plan["next"].append("only a person decides approval: after the owner's explicit yes in chat, the run lead "
                                "runs approve-record and makes the SSH-signed commit with the owner's key; "
                                "no agent approves on its own")
    else:
        plan["next"].append("all eight steps are DONE: run artifact-trace (signed approvals) and hand the effect to "
                            "Engineering through vfx-spec-to-impl")
    plan["next"].append("report only what has evidence (PASS, FAIL, BLOCKED, NOT_AVAILABLE, HUMAN_REQUIRED, SKIPPED, NOT_RUN, STALE)")
    return plan


def lint_recipe_sha(res):
    """The recipe SHA-256 a vfx_style.py lint result is bound to (its inputs.recipe.sha256, the only place lint
    writes it), else None."""
    inputs = res.get("inputs") if isinstance(res.get("inputs"), dict) else {}
    recipe = inputs.get("recipe") if isinstance(inputs.get("recipe"), dict) else {}
    sha = recipe.get("sha256")
    return sha.lower() if isinstance(sha, str) and re.fullmatch(r"[0-9A-Fa-f]{64}", sha) else None


def asset_file(project, asset_path):
    """The file a vfx-asset asset_path names inside the project: <project>/<path>, or for Packages/<name>/<rest> the
    package itself when the project is that package (package.json name)."""
    if not project or not isinstance(asset_path, str) or not asset_path:
        return None
    p = asset_path.replace("\\", "/")
    cands = [os.path.join(project, p)]
    m = re.match(r"^Packages/([^/]+)/(.+)$", p)
    if m:
        pkg = read_json(os.path.join(project, "package.json")) or {}
        if pkg.get("name") == m.group(1):
            cands.append(os.path.join(project, m.group(2)))
    return next((c for c in cands if os.path.isfile(c)), None)


def markdown(plan):
    out = ["## rpg-factory VFX plan", "", f"Request: {plan['request'] or '-'}", "",
           f"**Status: {plan['status']}**" + (f" - effect `{plan['effect']}`" if plan["effect"] else "")]
    if plan["status"] == "NOT_VFX":
        out += ["", "Not a VFX request: use rpg-factory:factory-core directly."]
        return "\n".join(out)
    c = plan["context"]
    out += ["", "### Context", f"- authoring root: {c['root'] or 'none'}", f"- project: {c['project'] or 'none'}",
            f"- style profile: {c['style']['id'] + ' (' + c['style']['path'] + ')' if c['style'] else 'none'}",
            f"- vfx-spec: {c['spec']['id'] if c['spec'] else 'none'}",
            f"- recipe: {c['recipe']['path'] if c['recipe'] else 'none'}",
            f"- vfx-asset: {c['asset']['id'] if c['asset'] else 'none'}"]
    out += ["", "### Steps"]
    for s in plan["steps"]:
        out.append(f"{s['n']}. **{s['title']}** - {s['state']} (lead `rpg-factory:{s['lead']}`)")
        out += [f"   - {e}" for e in s["evidence"]]
    if plan["missing"]:
        out += ["", "### Missing (ask the user, then stop)"]
        out += [f"- **{m['item']}**: {m['why']} - {m['how']}" for m in plan["missing"]]
    if plan["lead"]:
        out += ["", f"Lead: `rpg-factory:{plan['lead']['skill']}` - route `{' '.join(plan['lead']['route'])}`"]
    out += ["", "### Next steps"]
    out += [f"{i}. {n}" for i, n in enumerate(plan["next"], 1)]
    return "\n".join(out)


def parse(argv):
    a = {"json": False, "effect": None, "root": None, "project": None, "style": None, "spec": None, "asset": None,
         "gen_runs": [], "captures": None, "lint": None}
    flags = {"--effect": "effect", "--root": "root", "--project": "project", "--style": "style", "--spec": "spec",
             "--asset": "asset", "--captures": "captures", "--lint": "lint"}
    words, i = [], 0
    while i < len(argv):
        x = argv[i]
        if x == "--json":
            a["json"] = True
        elif x in flags or x == "--gen-run":
            if i + 1 >= len(argv) or argv[i + 1].startswith("--"):
                raise Usage(f"{x} needs a value")
            if x == "--gen-run":
                a["gen_runs"].append(argv[i + 1])
            else:
                a[flags[x]] = wsl.native_abs(argv[i + 1]) if flags[x] not in ("effect", "spec", "asset") else argv[i + 1]
            i += 1
        elif x.startswith("--"):
            raise Usage(f"unknown option {x}")
        else:
            words.append(x)
        i += 1
    a["request"] = " ".join(words).strip()
    if not a["request"] and not a["effect"]:
        raise Usage("give the request text or --effect ID")
    return a


def main(argv):
    if argv and argv[0] in ("-h", "--help"):
        print(__doc__)
        return 0
    try:
        a = parse(argv)
        plan = build(a["request"], a["effect"], a["root"], a["project"], a["style"], a["spec"], a["asset"],
                     a["gen_runs"], a["captures"], a["lint"])
    except Usage as e:
        print(f"vfx_plan: {e}\n{__doc__}", file=sys.stderr)
        return 2
    print(json.dumps(plan, indent=1) if a["json"] else markdown(plan))
    return 3 if plan["status"] == "NEEDS_CONTEXT" else 0


if __name__ == "__main__":
    for _stream in (sys.stdout, sys.stderr):  # Windows pipes default to cp1252: output is UTF-8 everywhere
        if hasattr(_stream, "reconfigure"):
            _stream.reconfigure(encoding="utf-8", errors="replace")
    sys.exit(main(sys.argv[1:]))
