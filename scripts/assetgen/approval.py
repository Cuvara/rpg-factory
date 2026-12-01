"""Approval record of a gen-run for a person (assetgen.py approve-record), the owner's vfx-visual-review of a vfx-asset
revision and the owner's vfx-artifact-approval of a vfx-style profile, vfx-direction or vfx-spec revision (this file's
CLI: approval.py approve-record --artifact), the person's approval of reference boards
(approval.py approve-record --reference), the re-pin of upstream revs after an upstream's approval (approval.py repin)
and the status rule of a re-run manifest.

approve_record(run_dir, by, note=None, today=None) -> {"run_md", "approval", "rev", "status", "record"}
  For a person only: refuses an empty `by`, an agent or model name (stylelock.is_agent_name) and a name the run
  itself records as an agent (authors of kind agent, provenance.generated_by, spec.prompt_author, the reviewers).
  Sets the run.md front-matter status to approved (the JSON front matter is rewritten in the manifest's format,
  indent 2, ASCII, in the file's own line endings, LF or CRLF; the body is kept and only its "- Status:" line follows
  the new status), then writes <authoring>/approvals/AGEN-<run id>/assetgen-approval-<rev>.json with rev = the git
  blob id of the updated run.md (what `git hash-object` prints for it, line-ending filters applied), in the shape
  scripts/checks/artifact-trace.py approval() reads. A record is immutable: when the record of that rev exists, the
  same record is a no-op and another one (by, date or note) is refused before run.md is touched. Record fields:
  {artifact, gate, scope, rev, date, by, note}. It never commits and never signs: the record binds only once run.md and
  the record are committed together in one SSH-signed commit with the person's key (the run lead makes it after the
  person's explicit yes in chat; until then the checks say "approval present but not committed/signed"). A run
  whose status is not proposed, review, reviewed or approved is refused.
approve_vfx_artifact(artifact, by, note=None, today=None, authoring=None, registry=None) -> {"artifact", "approval",
  "rev", "status", "record", "changed", "warnings", "authoring"} (approve_vfx_asset is the older name of the same function)
  The owner's approval of one revision of a vfx-asset (gate vfx-visual-review), a vfx-style profile, a vfx-direction or
  a vfx-spec (gate vfx-artifact-approval; authoring vfx/style/, vfx/directions/, vfx/specs/): `approval.py
  approve-record --artifact FILE`, the kind is read from the document. Refuses what
  approve_record refuses for a person (an empty `by`, an agent or model name, an author the asset records as an
  agent), a document of none of the four kinds (kind and VFX- id), a `by` that is not a registered, unrevoked approver
  principal with a key in registry domains.<domain>.approvers (artifact-trace verifies the signed commit against those
  keys only; `registry` defaults to the plugin's registry.json), a gate that the domain or the registry's human_gates
  does not register, a status from which the registry's lifecycle of that kind cannot reach approved (a draft: it goes
  to review first), and, for a profile, direction or spec, an approved document whose record names another revision.
  Sets the front-matter status to approved (an approved document keeps its bytes; for a profile, direction or spec
  only the status value changes, every other byte stays), then writes
  <authoring>/approvals/<id>/<gate>-<rev>.json with rev = the git blob id of the document (as approve_record) and the
  fields {artifact, gate, scope = the document's domain, rev, date, by, note}: the path and content
  scripts/checks/artifact-trace.py approval() and scripts/vfx/vfx_plan.py (step 1 for a profile, step 7 for an asset)
  read. <authoring> is the document's git work tree (or `authoring`). Same immutability and commit rule as approve_record;
  the approval commit carries no Co-Authored-By trailer naming an agent (artifact-trace rejects it). A record that
  artifact-trace will not verify because binding_values is not true is written with a warning.
approve_vfx_reference(references, by, note=None, today=None, authoring=None, registry=None) -> one result dict per
  reference {"reference", "approval", "rev", "status", "record", "changed", "authoring"} (one dict for one str path)
  The person's approval of reference boards (`approval.py approve-record --reference FILE`, FILE is
  <authoring>/vfx/references/<ref-id>/ref.json; several --reference values in one call). Same person checks as
  approve_vfx_asset (an empty `by`, an agent or model name, a `by` that is not a registered, unrevoked approver principal
  of domain vfx), a file that is not a ref.json (schema rpg-factory.vfx-reference/1 and an id), a gate that registry
  human_gates does not list (vfx-reference-approval), and a reference that is approved while the record names another
  revision of it (an edited board goes back to draft first). Sets the top-level "status" line of ref.json to approved
  (every other byte stays), then writes <authoring>/approvals/<ref id>/vfx-reference-approval-<rev>.json with
  rev = the git blob id of the updated ref.json and the fields {artifact = the ref id, gate, scope vfx, rev, date, by,
  note}: the record scripts/vfx/vfx_plan.py look-target reads. All references are validated first: one refusal writes
  nothing. Same immutability and commit rule as approve_vfx_asset.
repin(files, authoring=None) -> [{"file", "upstream", "old", "new"}, ...] (one per changed pin; `approval.py repin`)
  Upstream pins are exact git blob ids that include the status line, so approving an upstream changes its blob and
  leaves every document pinned to it stale. The approval order is therefore top-down, each step its own commit:
  approve the profile, re-pin the directions and approve them, re-pin the specs and approve them, re-pin the assets;
  never move draft -> approved in one commit. repin rewrites, in the front JSON of each FILE, the rev of every
  upstream entry to the current blob id of the document that carries the entry's id (found by indexing the front-matter
  ids of the authoring root, skipping .git and approvals/; the blob id as approve-record computes it). Only the old rev
  strings inside the upstream entries change (every other byte, line ending and key order stays); it never touches a
  status and never writes an approval record. An upstream id that resolves to no document or to more than one, and a
  FILE without front JSON, are refused before any file is written, and so is an edit that cannot be made exactly (every
  edited text is computed before the first write). Only `.md` documents with ---json front matter are indexed and
  rewritten; a `.artifact.json` or `.asset.json` upstream resolves to no document. Files are processed in the order
  given: name an upstream document before the documents that pin it, or run repin once per level. A second run
  changes nothing.
keep_status(old_front, new_front) -> the status a re-run manifest writes: approved stays approved while nothing the
  approval binds changed (bound_changes is empty); any other earlier status stays while the outputs are the same;
  else (and without an earlier run.md) proposed.
bound_changes(old_front, new_front) -> the names of the bound run.md fields that differ (outputs, prompt,
  requirements, qa, the reviews, generation, style_lock), [] when none did.
"""
import datetime
import hashlib
import json
import os
import re
import subprocess

import layers
import runfiles
import stylelock

GATE = "assetgen-approval"  # registry domains.assetgen.human_gates
APPROVABLE = ("proposed", "review", "reviewed", "approved")
VFX_GATE = "vfx-visual-review"  # registry domains.vfx.human_gates
VFX_KIND = "vfx-asset"
ART_GATE = "vfx-artifact-approval"  # registry human_gates and domains.vfx.human_gates: profile, direction and spec
# the kinds approve-record --artifact accepts and the gate each one records
ARTIFACT_GATES = {VFX_KIND: VFX_GATE, "vfx-style": ART_GATE, "vfx-direction": ART_GATE, "vfx-spec": ART_GATE}
VFX_ID = re.compile(r"\AVFX-[A-Za-z0-9][A-Za-z0-9._-]*\Z")
REF_GATE = "vfx-reference-approval"  # registry human_gates
REF_SCHEMA = "rpg-factory.vfx-reference/1"
REF_ID = re.compile(r"\A[a-z0-9]+(?:-[a-z0-9]+)*\Z")
# a "status" line at any indentation; the top-level key is the least indented one (the frames' keys sit deeper)
REF_STATUS = re.compile(r'^([ \t]*"status"[ \t]*:[ \t]*)"[^"\r\n]*"', re.M)
VFX_APPROVABLE = ("review", "reviewed", "approved")  # without a registry lifecycle: the states that reach approved
PLUGIN_ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
FRONT = re.compile(r"\A---json[ \t]*\r?\n(.*?)\r?\n---(?:[ \t]*\r?\n|\Z)", re.S)
STATUS_LINE = re.compile(r"^- Status: \S+", re.M)
RUN_ID = re.compile(r"\A[a-z0-9][a-z0-9-]*-[0-9]{3}\Z")
# run.md spec fields an approval binds: a change in any of them makes the approved run another run
BOUND = (("outputs", "outputs"), ("prompt_sha256", "prompt"), ("qa", "qa"), ("prompt_review", "prompt review"),
         ("image_review", "image review"), ("claude_image_review", "Claude image review"), ("generation", "generation"),
         ("style_lock", "style lock"))


class ApprovalError(layers.SpecError):
    pass


def git_blob(data):
    """The git blob id of these bytes (sha1 of "blob <size>\\0" + data), as `git hash-object` prints it."""
    return hashlib.sha1(b"blob %d\x00" % len(data) + data).hexdigest()


def blob_rev(repo, rel, data):
    """The blob id git gives these bytes at repo/rel (`git hash-object --path`, so the repo's line-ending filters
    apply: a CRLF run.md under core.autocrlf is committed as LF); git_blob(data) outside a git work tree."""
    try:
        r = subprocess.run(["git", "-C", repo, "hash-object", "--stdin", "--path=" + rel], input=data,
                           stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, timeout=30)
        out = r.stdout.decode("ascii", "replace").strip()
        if r.returncode == 0 and re.fullmatch(r"[0-9a-f]{40}|[0-9a-f]{64}", out):
            return out
    except (OSError, subprocess.SubprocessError):
        pass
    return git_blob(data)


def split_front(text):
    """(front dict, body text) of a ---json front-matter document (LF or CRLF line endings); raises ApprovalError."""
    m = FRONT.match(text)
    if not m:
        raise ApprovalError("run.md has no ---json front matter")
    try:
        front = json.loads(m.group(1))
    except ValueError as exc:
        raise ApprovalError("run.md front matter is not JSON (%s)" % exc)
    if not isinstance(front, dict):
        raise ApprovalError("run.md front matter is not an object")
    return front, text[m.end():]


def front_text(front, body, newline="\n"):
    """run.md text: the front matter in the manifest's format with `newline` line endings (those of the file it
    rewrites), then the body (kept as it is) with its status line updated."""
    body = STATUS_LINE.sub(lambda _: "- Status: %s" % front.get("status"), body, count=1)
    head = "---json\n%s\n---\n" % json.dumps(front, indent=2, ensure_ascii=True)
    return head.replace("\n", newline) + body


def set_front_status(text):
    """`text` with only the front matter's top-level "status" value set to approved (every other byte stays; any
    indentation, the least indented status line is the top-level one), or None when the front matter has no such
    line (a minified one): the caller then rewrites the front matter."""
    m = FRONT.match(text)
    if not m:
        return None
    found = list(REF_STATUS.finditer(m.group(1)))
    if not found:
        return None
    top = min(found, key=lambda x: (len(x.group(1)) - len(x.group(1).lstrip(" \t")), x.start()))
    start = m.start(1)
    edited = text[:start + top.start()] + top.group(1) + '"approved"' + text[start + top.end():]
    # the edit is trusted only when the re-parsed result is the old front matter with the top-level status approved
    # and nothing else changed (a flow-style top-level status shares a line with another key, so the least indented
    # status line on its own line can be a nested one)
    try:
        old = json.loads(m.group(1))
        new_match = FRONT.match(edited)
        new = json.loads(new_match.group(1)) if new_match else None
    except ValueError:
        return None
    if not isinstance(old, dict) or new != dict(old, status="approved"):
        return None
    return edited


def run_agents(front):
    """Names the run records as agents or models (never a person who approves it)."""
    spec = front.get("spec") if isinstance(front.get("spec"), dict) else {}
    names = [a.get("id") for a in front.get("authors") or [] if isinstance(a, dict) and a.get("kind") == "agent"]
    names.append((front.get("provenance") or {}).get("generated_by") if isinstance(front.get("provenance"), dict) else None)
    names.append(spec.get("prompt_author"))
    for key in ("prompt_review", "image_review", "claude_image_review"):
        rv = spec.get(key)
        names.append(rv.get("by") if isinstance(rv, dict) else None)
    return {n.strip().lower() for n in names if isinstance(n, str) and n.strip()}


def approve_record(run_dir, by, note=None, today=None):
    by = by.strip() if isinstance(by, str) else ""
    if not by:
        raise ApprovalError("approve-record needs --by NAME: the person who approves the run")
    if stylelock.is_agent_name(by):
        raise ApprovalError("%r is an agent or model name; only a person approves a gen-run" % by)
    full = os.path.abspath(os.path.normpath(run_dir))
    run_id, runs = os.path.basename(full), os.path.dirname(full)
    if not RUN_ID.match(run_id) or os.path.basename(runs) != "runs" or os.path.basename(os.path.dirname(runs)) != "assetgen":
        raise ApprovalError("run %s must be <authoring>/assetgen/runs/<slug>-NNN" % run_dir.replace(os.sep, "/"))
    authoring = os.path.dirname(os.path.dirname(runs))
    path = os.path.join(full, "run.md")
    try:
        with open(path, encoding="utf-8", newline="") as f:
            text = f.read()
    except OSError as exc:
        raise ApprovalError("cannot read %s (run assetgen.py manifest first): %s" % (path.replace(os.sep, "/"), exc))
    front, body = split_front(text)
    aid = "AGEN-" + run_id
    if front.get("kind") != "gen-run" or front.get("id") != aid:
        raise ApprovalError("run.md is not the gen-run %s (kind %r, id %r)" % (aid, front.get("kind"), front.get("id")))
    if by.lower() in run_agents(front):
        raise ApprovalError("%r is recorded in this run as an agent or reviewer; only a person approves a gen-run" % by)
    if front.get("status") not in APPROVABLE:
        raise ApprovalError("run %s is %s: only a proposed, review, reviewed or approved run can be approved"
                            % (aid, front.get("status")))
    if today is None:
        today = datetime.date.today().isoformat()
    try:
        datetime.date.fromisoformat(today)
    except (TypeError, ValueError):
        raise ApprovalError("date %r is not YYYY-MM-DD" % (today,))
    front["status"] = "approved"
    newline = "\r\n" if text.split("\n", 1)[0].endswith("\r") else "\n"
    data = front_text(front, body, newline).encode("utf-8")
    rev = blob_rev(authoring, "assetgen/runs/%s/run.md" % run_id, data)
    record = {"artifact": aid, "gate": GATE, "scope": front.get("domain") or "assetgen", "rev": rev, "date": today,
              "by": by, "note": note.strip() if isinstance(note, str) and note.strip() else None}
    target = os.path.join(authoring, "approvals", aid, "%s-%s.json" % (GATE, rev))
    write_record(target, record, "run.md")
    if data != text.encode("utf-8"):
        with open(path, "wb") as f:
            f.write(data)
    return {"run_md": path, "approval": target, "rev": rev, "status": "approved", "record": record}


def write_record(target, record, what, dry=False):
    """Writes the approval record once. A record is immutable: the same record again is a no-op, another one (by, date
    or note) for this revision of `what` is refused before the artifact is touched."""
    content = json.dumps(record, indent=2, ensure_ascii=True) + "\n"
    if os.path.lexists(target):
        try:
            with open(target, encoding="utf-8", newline="") as f:
                existing = f.read()
        except (OSError, UnicodeDecodeError) as exc:
            raise ApprovalError("cannot read the existing approval record %s: %s" % (target.replace(os.sep, "/"), exc))
        if existing != content:
            raise ApprovalError("approval record %s already exists for this revision of %s with other content "
                                "(by, date or note): an approval record is never overwritten; a changed %s gets "
                                "a new revision and a new record" % (target.replace(os.sep, "/"), what, what))
        return
    if dry:
        return
    os.makedirs(os.path.dirname(target), exist_ok=True)
    with open(target, "x", encoding="utf-8", newline="\n") as f:
        f.write(content)


def load_registry(registry=None):
    path = registry or os.path.join(PLUGIN_ROOT, "registry.json")
    try:
        with open(path, encoding="utf-8") as f:
            reg = json.load(f)
    except (OSError, ValueError) as exc:
        raise ApprovalError("cannot read the registry %s: %s" % (str(path).replace(os.sep, "/"), exc))
    if not isinstance(reg, dict):
        raise ApprovalError("registry %s is not a JSON object" % str(path).replace(os.sep, "/"))
    return reg


def approver_principals(reg, domain):
    """The principals registry domains.<domain>.approvers trusts: a key, not revoked, not listed in revoked_keys
    (the cheap part of artifact-trace's filter; it also drops revoked fingerprints when it verifies the commit)."""
    dom = (reg.get("domains") or {}).get(domain) or {}
    revoked = set(dom.get("revoked_keys") or [])
    out = []
    for person in dom.get("approvers") or []:
        if not isinstance(person, dict) or person.get("revoked") is True:
            continue
        key, principal = person.get("ssh_public_key"), person.get("principal")
        if not isinstance(key, str) or not key.strip() or not isinstance(principal, str) or not principal.strip():
            continue
        if any(part in revoked for part in key.split()[1:]):
            continue
        out.append(principal)
    return out


def git_toplevel(path):
    try:
        r = subprocess.run(["git", "-C", path, "rev-parse", "--show-toplevel"], stdout=subprocess.PIPE,
                           stderr=subprocess.DEVNULL, timeout=30)
    except (OSError, subprocess.SubprocessError):
        return None
    out = r.stdout.decode("utf-8", "replace").strip()
    return os.path.abspath(out) if r.returncode == 0 and out else None


def approve_vfx_artifact(artifact, by, note=None, today=None, authoring=None, registry=None):
    by = by.strip() if isinstance(by, str) else ""
    if not by:
        raise ApprovalError("approve-record needs --by NAME: the person who approved the artifact")
    if stylelock.is_agent_name(by):
        raise ApprovalError("%r is an agent or model name; only a person approves a VFX artifact" % by)
    path = os.path.abspath(os.path.normpath(artifact))
    shown = artifact.replace(os.sep, "/")
    if not os.path.isfile(path):
        raise ApprovalError("%s is not a file: --artifact names a vfx-asset, vfx-style, vfx-direction or vfx-spec "
                            "document (<authoring>/vfx/assets|style|directions|specs/*.md)" % shown)
    try:
        with open(path, encoding="utf-8", newline="") as f:
            text = f.read()
    except (OSError, UnicodeDecodeError) as exc:
        raise ApprovalError("cannot read %s: %s" % (shown, exc))
    try:
        front, body = split_front(text)
    except ApprovalError as exc:
        raise ApprovalError("%s: %s" % (shown, str(exc).replace("run.md ", "the document ")))
    kind, aid = front.get("kind"), front.get("id")
    gate = ARTIFACT_GATES.get(kind) if isinstance(kind, str) else None
    if gate is None:
        raise ApprovalError("%s is %s %r, not a vfx-asset, vfx-style, vfx-direction or vfx-spec: approve-record "
                            "--artifact records only the owner's %s of a vfx-asset revision and the %s of a vfx-style "
                            "profile, vfx-direction or vfx-spec (a gen-run: assetgen.py approve-record --run)"
                            % (shown, "a " + kind if isinstance(kind, str) else "kind", aid, VFX_GATE, ART_GATE))
    if not (isinstance(aid, str) and VFX_ID.match(aid)):
        raise ApprovalError("%s: %s id %r is not a VFX-<name> id" % (shown, kind, aid))
    domain = front.get("domain") or "vfx"
    authors = {a.get("id").strip().lower() for a in front.get("authors") or []
               if isinstance(a, dict) and a.get("kind") == "agent" and isinstance(a.get("id"), str)}
    if by.lower() in authors:
        raise ApprovalError("%r is recorded in %s as an agent author; only a person records %s" % (by, aid, gate))
    reg = load_registry(registry)
    dom = (reg.get("domains") or {}).get(domain)
    if not isinstance(dom, dict):
        raise ApprovalError("domain %r of %s is not registered" % (domain, aid))
    if gate not in (dom.get("human_gates") or []):
        raise ApprovalError("gate %s is not registered for domain %s (registry domains.%s.human_gates)"
                            % (gate, domain, domain))
    if gate not in {g.get("id") for g in reg.get("human_gates") or [] if isinstance(g, dict)}:
        raise ApprovalError("gate %s is not registered (registry human_gates)" % gate)
    principals = approver_principals(reg, domain)
    if by not in principals:
        raise ApprovalError("%r is not a registered approver of domain %s (registry domains.%s.approvers: %s): "
                            "artifact-trace verifies the signed approval commit against those keys only"
                            % (by, domain, domain, ", ".join(principals) or "none with a key"))
    status = front.get("status")
    life = (reg.get("artifact_lifecycles") or {}).get(kind) or {}
    reach = (life.get("transitions") or {}).get(status) if isinstance(life.get("transitions"), dict) else None
    if not (status == "approved" or (isinstance(reach, list) and "approved" in reach)
            or (reach is None and status in VFX_APPROVABLE)):
        raise ApprovalError("%s is %s: only a %s whose lifecycle reaches approved (review, reviewed) or an "
                            "approved one can record %s" % (aid, status, kind, gate))
    if today is None:
        today = datetime.date.today().isoformat()
    try:
        datetime.date.fromisoformat(today)
    except (TypeError, ValueError):
        raise ApprovalError("date %r is not YYYY-MM-DD" % (today,))
    root = os.path.abspath(authoring) if authoring else git_toplevel(os.path.dirname(path))
    if not root:
        raise ApprovalError("%s is not in a git work tree: pass --authoring <authoring repo>" % shown)
    # resolved on both sides: git prints the real path of the work tree (a /tmp symlink, a Windows short name)
    relpath = os.path.relpath(os.path.realpath(path), os.path.realpath(root))
    if relpath == os.pardir or relpath.startswith(os.pardir + os.sep) or os.path.isabs(relpath):
        raise ApprovalError("%s is outside the authoring repo %s" % (shown, root.replace(os.sep, "/")))
    if status == "approved":
        data = text.encode("utf-8")
    else:
        front["status"] = "approved"
        newline = "\r\n" if text.split("\n", 1)[0].endswith("\r") else "\n"
        edited = set_front_status(text) if kind != VFX_KIND else None
        data = (edited if edited is not None else front_text(front, body, newline)).encode("utf-8")
    rev = blob_rev(root, relpath.replace(os.sep, "/"), data)
    record = {"artifact": aid, "gate": gate, "scope": domain, "rev": rev, "date": today, "by": by,
              "note": note.strip() if isinstance(note, str) and note.strip() else None}
    folder = os.path.join(root, "approvals", aid)
    target = os.path.join(folder, "%s-%s.json" % (gate, rev))
    if kind != VFX_KIND and status == "approved" and not os.path.lexists(target) and os.path.isdir(folder):
        other = sorted(n for n in os.listdir(folder) if n.startswith(gate + "-") and n.endswith(".json"))
        if other:
            raise ApprovalError("%s is approved, but its record %s names another revision: an edited %s goes back to "
                                "draft and is shown to the person again" % (aid, other[0], kind))
    write_record(target, record, "the " + kind)
    changed = data != text.encode("utf-8")
    if changed:
        with open(path, "wb") as f:
            f.write(data)
    warnings = []
    if front.get("binding_values") is not True:
        warnings.append("binding_values is not true: artifact-trace does not require this approval for %s; set "
                        "binding_values: true before the review so the signed record is verified" % aid)
    return {"artifact": path, "approval": target, "rev": rev, "status": "approved", "record": record,
            "changed": changed, "warnings": warnings, "authoring": root}


approve_vfx_asset = approve_vfx_artifact  # the name before vfx-style, vfx-direction and vfx-spec joined it


def check_approver(by, reg, domain, what):
    """The checks every person approval shares: a named person, not an agent, a registered unrevoked approver."""
    if not by:
        raise ApprovalError("approve-record needs --by NAME: the person who approved %s" % what)
    if stylelock.is_agent_name(by):
        raise ApprovalError("%r is an agent or model name; only a person approves %s" % (by, what))
    if not isinstance((reg.get("domains") or {}).get(domain), dict):
        raise ApprovalError("domain %r is not registered" % domain)
    principals = approver_principals(reg, domain)
    if by not in principals:
        raise ApprovalError("%r is not a registered approver of domain %s (registry domains.%s.approvers: %s): "
                            "artifact-trace verifies the signed approval commit against those keys only"
                            % (by, domain, domain, ", ".join(principals) or "none with a key"))


def prepare_vfx_reference(reference, by, reg, note=None, today=None, authoring=None):
    """Validates one ref.json and returns what approve_vfx_reference writes; touches no file."""
    path = os.path.abspath(os.path.normpath(reference))
    shown = reference.replace(os.sep, "/")
    if not os.path.isfile(path):
        raise ApprovalError("%s is not a file: --reference names a ref.json (<authoring>/vfx/references/<ref-id>/ref.json)"
                            % shown)
    try:
        with open(path, encoding="utf-8", newline="") as f:
            text = f.read()
        obj = json.loads(text)
    except (OSError, UnicodeDecodeError, ValueError) as exc:
        raise ApprovalError("%s is not a reference: --reference records only a ref.json, and this is not readable "
                            "JSON (%s)" % (shown, exc))
    rid = obj.get("id") if isinstance(obj, dict) else None
    if not (isinstance(obj, dict) and obj.get("schema") == REF_SCHEMA and isinstance(rid, str) and REF_ID.match(rid)):
        raise ApprovalError("%s is not a reference: --reference records only a ref.json (schema %s with an id)"
                            % (shown, REF_SCHEMA))
    if os.path.basename(os.path.dirname(path)) != rid:
        raise ApprovalError("%s: the folder name must equal the reference id %s" % (shown, rid))
    if obj.get("status") not in ("draft", "approved"):
        raise ApprovalError("%s: reference status %r is not draft or approved" % (shown, obj.get("status")))
    check_approver(by, reg, "vfx", "a reference board")
    if REF_GATE not in {g.get("id") for g in reg.get("human_gates") or [] if isinstance(g, dict)}:
        raise ApprovalError("gate %s is not registered (registry human_gates)" % REF_GATE)
    if today is None:
        today = datetime.date.today().isoformat()
    try:
        datetime.date.fromisoformat(today)
    except (TypeError, ValueError):
        raise ApprovalError("date %r is not YYYY-MM-DD" % (today,))
    root = os.path.abspath(authoring) if authoring else git_toplevel(os.path.dirname(path))
    if not root:
        raise ApprovalError("%s is not in a git work tree: pass --authoring <authoring repo>" % shown)
    relpath = os.path.relpath(os.path.realpath(path), os.path.realpath(root))
    if relpath == os.pardir or relpath.startswith(os.pardir + os.sep) or os.path.isabs(relpath):
        raise ApprovalError("%s is outside the authoring repo %s" % (shown, root.replace(os.sep, "/")))
    if obj["status"] == "approved":
        data = text.encode("utf-8")
    else:
        found = list(REF_STATUS.finditer(text))
        if not found:
            raise ApprovalError('%s: no top-level "status" line to set' % shown)
        top = min(found, key=lambda m: (len(m.group(1)) - len(m.group(1).lstrip(" \t")), m.start()))
        edited = text[:top.start()] + top.group(1) + '"approved"' + text[top.end():]
        try:
            ok = json.loads(edited) == dict(obj, status="approved")
        except ValueError:
            ok = False
        if not ok:
            raise ApprovalError('%s: the "status" line found is not the top-level status (a nested status line, or the '
                                'top-level one shares a line with another key): put the top-level "status" on its own '
                                "line, least indented" % shown)
        data = edited.encode("utf-8")
    rev = blob_rev(root, relpath.replace(os.sep, "/"), data)
    record = {"artifact": rid, "gate": REF_GATE, "scope": "vfx", "rev": rev, "date": today, "by": by,
              "note": note.strip() if isinstance(note, str) and note.strip() else None}
    folder = os.path.join(root, "approvals", rid)
    target = os.path.join(folder, "%s-%s.json" % (REF_GATE, rev))
    if obj["status"] == "approved" and not os.path.lexists(target) and os.path.isdir(folder):
        other = sorted(n for n in os.listdir(folder) if n.startswith(REF_GATE + "-") and n.endswith(".json"))
        if other:
            raise ApprovalError("%s is approved, but its record %s names another revision: an edited reference goes "
                                "back to draft and is shown to the person again" % (shown, other[0]))
    write_record(target, record, "the reference", dry=True)
    return {"reference": path, "approval": target, "rev": rev, "status": "approved", "record": record,
            "changed": data != text.encode("utf-8"), "authoring": root, "data": data}


def approve_vfx_reference(references, by, note=None, today=None, authoring=None, registry=None):
    """Approves one ref.json (a str) or several (a list): all are validated before the first file is written."""
    single = isinstance(references, str)
    refs = [references] if single else list(references)
    by = by.strip() if isinstance(by, str) else ""
    reg = load_registry(registry)
    plans = [prepare_vfx_reference(r, by, reg, note, today, authoring) for r in refs]
    seen = {}
    for pl in plans:
        if seen.setdefault(pl["record"]["artifact"], pl["reference"]) != pl["reference"]:
            raise ApprovalError("reference id %s is named by two files" % pl["record"]["artifact"])
    for pl in plans:
        write_record(pl["approval"], pl["record"], "the reference")
        if pl["changed"]:
            with open(pl["reference"], "wb") as f:
                f.write(pl["data"])
    for pl in plans:
        del pl["data"]
    return plans[0] if single else plans


def read_front_doc(path, shown):
    """(text, front dict) of an authoring document read without newline translation; ApprovalError when it has no
    ---json front matter that parses to an object."""
    try:
        with open(path, encoding="utf-8", newline="") as f:
            text = f.read()
    except (OSError, UnicodeDecodeError) as exc:
        raise ApprovalError("cannot read %s: %s" % (shown, exc))
    try:
        front, _ = split_front(text)
    except ApprovalError as exc:
        raise ApprovalError("%s: %s" % (shown, str(exc).replace("run.md ", "the document ")))
    return text, front


def index_front_ids(root):
    """{front-matter id: [document paths]} of the .md files under root (.git and approvals/ skipped; a file with no
    JSON front matter or no string id is not indexed)."""
    found = {}
    for base, dirs, names in os.walk(root):
        dirs[:] = sorted(d for d in dirs if d not in (".git", "approvals"))
        for name in sorted(names):
            if not name.endswith(".md"):
                continue
            path = os.path.join(base, name)
            try:
                with open(path, encoding="utf-8", newline="") as f:
                    front, _ = split_front(f.read())
            except (OSError, UnicodeDecodeError, ApprovalError):
                continue
            if isinstance(front.get("id"), str):
                found.setdefault(front["id"], []).append(path)
    return found


def upstream_entries(front, shown):
    """The upstream entries of a front matter as (id, rev) pairs; ApprovalError for an entry that is not {id, rev}."""
    up = front.get("upstream")
    if up is None:
        return []
    if not isinstance(up, list):
        raise ApprovalError("%s: upstream is not a list" % shown)
    out = []
    for entry in up:
        if not (isinstance(entry, dict) and isinstance(entry.get("id"), str) and isinstance(entry.get("rev"), str)):
            raise ApprovalError("%s: an upstream entry is not an object with a string id and a string rev" % shown)
        out.append((entry["id"], entry["rev"]))
    return out


REV_VALUE = re.compile(r'("rev"[ \t\r\n]*:[ \t\r\n]*)("(?:[^"\\]|\\.)*")')


def repin_text(text, front, revs, shown):
    """`text` with the rev of each upstream entry (in order) replaced by the matching string of `revs`; every other byte
    stays. ApprovalError when the upstream array cannot be located or the result does not re-parse as the old front
    matter with only those revs changed."""
    m = FRONT.match(text)
    ftext, start = m.group(1), m.start(1)
    dec = json.JSONDecoder()
    span = None
    for k in re.finditer(r'"upstream"[ \t\r\n]*:[ \t\r\n]*', ftext):
        try:
            val, end = dec.raw_decode(ftext, k.end())
        except ValueError:
            continue
        if val == front.get("upstream"):
            span = (k.end(), end)
            break
    if span is None:
        raise ApprovalError("%s: cannot locate the upstream array in the front matter" % shown)
    arr = ftext[span[0]:span[1]]
    hits = list(REV_VALUE.finditer(arr))
    if len(hits) != len(revs) or any(json.loads(h.group(2)) != old for h, old in zip(hits, [r[0] for r in revs])):
        raise ApprovalError("%s: the rev strings of the upstream entries do not line up with its entries" % shown)
    for h, (_, new) in reversed(list(zip(hits, revs))):
        arr = arr[:h.start(2)] + json.dumps(new) + arr[h.end(2):]
    edited_front = ftext[:span[0]] + arr + ftext[span[1]:]
    expected = dict(front, upstream=[dict(e, rev=new) for e, (_, new) in zip(front["upstream"], revs)])
    try:
        ok = json.loads(edited_front) == expected
    except ValueError:
        ok = False
    if not ok:
        raise ApprovalError("%s: the rev edit is ambiguous (the front matter did not re-parse as the old one with only "
                            "the upstream revs changed)" % shown)
    return text[:start] + edited_front + text[start + len(ftext):]


def repin(files, authoring=None):
    """Re-pins the upstream revs of each authoring document in `files` (see the module docstring). Returns one dict per
    changed pin; writes only the files whose revs moved."""
    if not files:
        raise ApprovalError("repin needs at least one FILE")
    paths = [os.path.abspath(os.path.normpath(f)) for f in files]
    root = os.path.abspath(authoring) if authoring else git_toplevel(os.path.dirname(paths[0]))
    if not root:
        raise ApprovalError("%s is not in a git work tree: pass --authoring <authoring repo>"
                            % files[0].replace(os.sep, "/"))
    if not os.path.isdir(root):
        raise ApprovalError("authoring root %s is not a directory" % root.replace(os.sep, "/"))
    real_root = os.path.realpath(root)
    index = index_front_ids(root)

    def rel(p):
        return os.path.relpath(os.path.realpath(p), real_root).replace(os.sep, "/")

    def resolve(uid, shown):
        docs = index.get(uid) or []
        if not docs:
            raise ApprovalError("%s: upstream id %s resolves to no document under %s" % (shown, uid, root.replace(os.sep, "/")))
        if len(docs) > 1:
            raise ApprovalError("%s: upstream id %s resolves to more than one document: %s"
                                % (shown, uid, ", ".join(rel(d) for d in docs)))
        return docs[0]

    for path in paths:  # refuse everything unresolvable before the first write
        _, front = read_front_doc(path, rel(path))
        for uid, _ in upstream_entries(front, rel(path)):
            resolve(uid, rel(path))
    # compute every edited text first (resolution, front JSON and repin_text checks for every FILE) and write only after
    # the last FILE passed: a refusal on any FILE writes nothing. `pending` holds the edited bytes of the FILEs done so
    # far, so a document that pins an upstream named earlier in FILE... is pinned to that upstream's edited blob.
    changes, pending = [], {}
    for path in paths:
        shown = rel(path)
        text, front = read_front_doc(path, shown)
        pins = upstream_entries(front, shown)
        revs, moved = [], []
        for uid, old in pins:
            target = resolve(uid, shown)
            data = pending.get(os.path.realpath(target))
            if data is None:
                with open(target, "rb") as f:
                    data = f.read()
            new = blob_rev(root, rel(target), data)
            revs.append((old, new))
            if new != old:
                moved.append({"file": shown, "upstream": uid, "old": old, "new": new})
        if not moved:
            continue
        pending[os.path.realpath(path)] = repin_text(text, front, revs, shown).encode("utf-8")
        changes.extend(moved)
    for path in paths:
        data = pending.pop(os.path.realpath(path), None)
        if data is not None:
            with open(path, "wb") as f:
                f.write(data)
    return changes


def bound_changes(old_front, new_front):
    old = (old_front or {}).get("spec") if isinstance((old_front or {}).get("spec"), dict) else {}
    new = (new_front or {}).get("spec") if isinstance((new_front or {}).get("spec"), dict) else {}
    out = [label for key, label in BOUND if old.get(key) != new.get(key)]
    if runfiles.requirements_sha256(old) != runfiles.requirements_sha256(new):
        out.insert(2, "requirements (purpose, style, template or params)")
    return out


def keep_status(old_front, new_front):
    status = (old_front or {}).get("status")
    if not status:
        return "proposed"
    if status == "approved":
        return status if not bound_changes(old_front, new_front) else "proposed"
    old = old_front.get("spec") if isinstance(old_front.get("spec"), dict) else {}
    new = (new_front or {}).get("spec") if isinstance((new_front or {}).get("spec"), dict) else {}
    return status if old.get("outputs") == new.get("outputs") else "proposed"


USAGE = """approval.py approve-record (--artifact FILE | --reference FILE [--reference FILE ...]) --by NAME [--note TEXT]
                              [--authoring DIR] [--registry FILE] [--json]

--artifact records the owner's approval of one revision of a vfx-asset (gate vfx-visual-review) or of a vfx-style
profile, vfx-direction or vfx-spec (gate vfx-artifact-approval; approve_vfx_artifact). --reference records
the person's approval of reference boards: each FILE is a vfx/references/<ref-id>/ref.json, set to approved with a
vfx-reference-approval record (approve_vfx_reference; one refusal writes nothing). The run lead runs it only after
that person's explicit yes in chat for this revision, then commits the files and their records together in one
SSH-signed commit with that person's key. A gen-run is approved with assetgen.py approve-record --run. Exit 0 written
(or the same record again), 1 refused (nothing written), 2 usage.

approval.py repin [--authoring DIR] FILE...

Re-pins the upstream entries of authoring documents: sets the rev of each upstream entry in the front JSON of every FILE
to the current git blob id of the document with that id (only those rev strings change; no status, no record).
Upstream pins are exact blob ids that include the status line, so approving an upstream changes its blob. Approve
top-down, each step its own commit: approve the profile, re-pin the directions, approve them, re-pin the specs,
approve them, re-pin the assets. Name an upstream document before the documents that pin it, or run one level at a
time. Only .md documents with ---json front matter are indexed and rewritten (not .artifact.json or .asset.json
files). Prints one line per changed pin (file, upstream id, old -> new) or "unchanged". Exit 0 done (or unchanged),
1 refused (an upstream id with no document or more than one, a FILE without front JSON, an ambiguous rev edit;
nothing written), 2 usage."""


def main(argv=None):
    import argparse
    import sys
    p = argparse.ArgumentParser(prog="approval.py", usage=USAGE, allow_abbrev=False)
    sub = p.add_subparsers(dest="cmd", required=True)
    r = sub.add_parser("repin", allow_abbrev=False, usage=USAGE)
    r.add_argument("files", nargs="+", metavar="FILE", help="an authoring document whose upstream revs are re-pinned")
    r.add_argument("--authoring", metavar="DIR", help="the authoring repo (default: the first FILE's git work tree)")
    c = sub.add_parser("approve-record", allow_abbrev=False, usage=USAGE)
    c.add_argument("--artifact", metavar="FILE", help="a vfx-asset, vfx-style, vfx-direction or vfx-spec document")
    c.add_argument("--reference", action="append", metavar="FILE", help="a vfx/references/<ref-id>/ref.json (repeatable)")
    c.add_argument("--by", metavar="NAME", help="the person who approved this revision (a registered approver)")
    c.add_argument("--note")
    c.add_argument("--authoring", metavar="DIR", help="the authoring repo (default: the file's git work tree)")
    c.add_argument("--registry", metavar="FILE", help="registry.json (default: the plugin's)")
    c.add_argument("--json", action="store_true")
    a = p.parse_args(argv)
    if a.cmd == "repin":
        return main_repin(a)
    if bool(a.artifact) == bool(a.reference):
        print("approval.py approve-record: needs exactly one of --artifact FILE or --reference FILE", file=sys.stderr)
        return 2
    if not a.by or not a.by.strip():
        print("approval.py approve-record: needs --by NAME: the person who approved it (the run lead runs it "
              "only after that person's explicit yes in chat)", file=sys.stderr)
        return 2
    if a.reference:
        return main_reference(a)
    try:
        res = approve_vfx_artifact(a.artifact, a.by, a.note, authoring=a.authoring, registry=a.registry)
    except ApprovalError as exc:
        print("approval.py approve-record: %s" % exc, file=sys.stderr)
        return 1
    root = os.path.realpath(res.pop("authoring"))
    art = os.path.relpath(os.path.realpath(res["artifact"]), root).replace(os.sep, "/")
    rec = os.path.relpath(os.path.realpath(res["approval"]), root).replace(os.sep, "/")
    res = dict(res, artifact=res["artifact"].replace(os.sep, "/"), approval=res["approval"].replace(os.sep, "/"))
    if a.json:
        print(json.dumps(res, indent=1, sort_keys=True))
        return 0
    by, rev = res["record"]["by"], res["rev"]
    print("\n".join(["%s %s: status approved" % ("wrote" if res["changed"] else "kept", art),
                     "wrote %s: %s by %s, rev %s" % (rec, res["record"]["gate"], by, rev)]
                    + ["warning: %s" % w for w in res["warnings"]]
                    + ["next: the run lead commits %s and %s together in one SSH-signed commit (git commit -S) with "
                       "%s's key, whose signer principal is %s, and no Co-Authored-By trailer naming an agent; until "
                       "then the checks report the approval as present but not committed/signed" % (art, rec, by, by),
                       "do not edit the document or the record before that commit: the record binds the blob %s" % rev]))
    return 0


def main_repin(a):
    import sys
    try:
        changes = repin(a.files, a.authoring)
    except ApprovalError as exc:
        print("approval.py repin: %s" % exc, file=sys.stderr)
        return 1
    if not changes:
        print("unchanged")
        return 0
    for c in changes:
        print("%s: %s %s -> %s" % (c["file"], c["upstream"], c["old"][:8], c["new"][:8]))
    return 0


def main_reference(a):
    import sys
    try:
        res = approve_vfx_reference(a.reference, a.by, a.note, authoring=a.authoring, registry=a.registry)
    except ApprovalError as exc:
        print("approval.py approve-record: %s" % exc, file=sys.stderr)
        return 1
    shown = []
    for r in res:
        root = os.path.realpath(r.pop("authoring"))
        ref = os.path.relpath(os.path.realpath(r["reference"]), root).replace(os.sep, "/")
        rec = os.path.relpath(os.path.realpath(r["approval"]), root).replace(os.sep, "/")
        r.update(reference=r["reference"].replace(os.sep, "/"), approval=r["approval"].replace(os.sep, "/"))
        shown.append((ref, rec, r))
    if a.json:
        print(json.dumps([r for _, _, r in shown], indent=1, sort_keys=True))
        return 0
    lines = []
    for ref, rec, r in shown:
        lines.append("%s %s: status approved" % ("wrote" if r["changed"] else "kept", ref))
        lines.append("wrote %s: %s by %s, rev %s" % (rec, REF_GATE, r["record"]["by"], r["rev"]))
    paths = " ".join(x for ref, rec, _ in shown for x in (ref, rec))
    by = shown[0][2]["record"]["by"]
    lines.append("next: the run lead commits %s together in one SSH-signed commit (git commit -S) with %s's key, whose "
                 "signer principal is %s, and no Co-Authored-By trailer naming an agent; do not edit a reference or a "
                 "record before that commit: each record binds the blob of its ref.json" % (paths, by, by))
    print("\n".join(lines))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
