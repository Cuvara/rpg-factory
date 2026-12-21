"""Run provenance: what exactly was tested, recorded when the run happens and verified whenever the
run is analysed.

A run record (run.json `provenance`) names every input that decides what the evidence means:
- the factory, server and client commits, the server image the scratch container ran, the
  Netcode commit embedded in the player (from the build's VERIFY-PROVENANCE.txt) and the player's
  executable and managed-assembly hashes;
- the scenario id, version and the hash of the scenario file as run;
- host load at start and end, and the start and end instants;
- a manifest of the evidence files (relative path -> sha256) taken when the run ended.

`verify()` re-reads the run directory and returns every problem it finds: a missing field, a run id
that does not match its directory, a scenario or evidence file that changed after the run, a client
summary written by another run. Any problem makes the `provenance` assertion INCONCLUSIVE, so a
stale, copied or incomplete run can never grade PASS.
"""

from __future__ import annotations

import hashlib
import re
import subprocess
from pathlib import Path

from . import remote, scenarios, util

SCHEMA = "rpg.testlab.provenance.v1"

# Evidence the checks read: every file under client-*/, server/ and bots/, and these root files.
# Outputs of an analysis (results.json, report.md, delivery.*) and files the orchestrator keeps
# writing after the manifest (orchestrator.log, run.json, control.json, logs) are not evidence.
MANIFEST_DIRS = ("server", "bots", "host")
MANIFEST_FILES = ("scenario.json", "redis.json", "disruptions.ndjson", "rawprobe.ndjson",
                  "netem.ndjson")
MANIFEST_EXCLUDE = re.compile(r"(^|/)(results\.json|report\.md|delivery\.(json|md)|.*\.tmp)$")

# Files every complete run must have recorded (expected_inventory adds the conditional ones).
SERVER_INVENTORY = ("server/entities.ndjson", "server/status.ndjson", "server/container.ndjson",
                    "server/metrics-start.txt", "server/metrics-end.txt")
CLIENT_INVENTORY = ("plan.json", "status.json", "summary.json", "events.ndjson", "snapshots.ndjson",
                    "samples.ndjson", "frames.csv")


def expected_inventory(scenario: dict) -> list[str]:
    """The evidence files a finished run of `scenario` must have, as relative posix paths: the
    scenario as run, redis, the server probe, each client's recorder outputs, and the files only some
    scenarios produce (disruptions.ndjson with disruptions, bots/loadtest.json with bots,
    server/snapshot-trace.csv with snapshot_trace, client-N/trace.ndjson for a client with
    predictor_trace)."""
    inv = ["scenario.json", "redis.json", *SERVER_INVENTORY]
    for i in range(int(scenario.get("clients", 0))):
        inv += [f"client-{i}/{n}" for n in CLIENT_INVENTORY]
    if scenario.get("disruptions"):
        inv.append("disruptions.ndjson")
    if any(str(d.get("kind", "")).startswith("raw_") for d in scenario.get("disruptions") or []):
        inv.append("rawprobe.ndjson")
    if any(d.get("kind") == "netem" for d in scenario.get("disruptions") or []):
        inv.append("netem.ndjson")
    if scenario.get("requires_clean_host"):
        inv += ["host/guard.ndjson", "host/preflight.json"]
    if int((scenario.get("bots") or {}).get("players", 0) or 0) > 0:
        inv.append("bots/loadtest.json")
    if scenario.get("snapshot_trace"):
        inv.append("server/snapshot-trace.csv")
    # The predictor call trace is required only from the clients whose plan turns it on; any other
    # client's trace.ndjson (none is written with the flag off) is still hashed with the client dir.
    if scenario.get("client_defaults") is not None and scenario.get("per_client") is not None:
        inv += [f"client-{i}/trace.ndjson" for i in scenarios.traced_clients(scenario)]
    return inv


def sha256_file(path: Path, chunk: int = 1 << 20) -> str | None:
    try:
        h = hashlib.sha256()
        with open(path, "rb") as fh:
            for block in iter(lambda: fh.read(chunk), b""):
                h.update(block)
        return h.hexdigest()
    except OSError:
        return None


def managed_dir(exe: Path) -> Path:
    return exe.parent / (exe.stem + "_Data") / "Managed"


def managed_sha256(exe: Path) -> str | None:
    """One hash over every managed assembly of the player (name + content, sorted): the code that
    ran. The Unity exe itself is a launcher stub identical across builds of one Unity version."""
    d = managed_dir(exe)
    if not d.is_dir():
        return None
    h = hashlib.sha256()
    for p in sorted(d.glob("*.dll")):
        h.update(p.name.encode())
        h.update((sha256_file(p) or "").encode())
    return h.hexdigest()


def read_verify_provenance(build_root: Path) -> dict | None:
    """VERIFY-PROVENANCE.txt written by the verification build script: `netcode <sha> client <sha>`."""
    path = build_root / "VERIFY-PROVENANCE.txt"
    try:
        text = path.read_text(encoding="utf-8", errors="replace")
    except OSError:
        return None
    out = {"path": str(path)}
    for key in ("netcode", "client"):
        m = re.search(rf"\b{key}\s+([0-9a-f]{{7,40}})\b", text)
        if m:
            out[key] = m.group(1)
    return out


def netcode_record(build: dict | None, verify: dict | None) -> dict:
    """Which Netcode the player compiled. A build that embeds com.cuvara.netcode under Packages/ (an
    unreleased commit) must name that commit; a build without an embedded copy used the manifest
    pin. The commit comes from VERIFY-PROVENANCE.txt (verification builds) or from the `netcode`
    block build-client writes into testlab-build.json (embedded git HEAD or packages-lock hash)."""
    embedded = [p for p in ((build or {}).get("embedded_packages") or []) if p.get("name") == "com.cuvara.netcode"]
    written = (build or {}).get("netcode") or {}
    sha, source = (verify or {}).get("netcode"), (verify or {}).get("path") if (verify or {}).get("netcode") else None
    if not sha and written.get("sha"):
        sha, source = written["sha"], f"testlab-build.json netcode ({written.get('source')})"
    rec = {"embedded": bool(embedded), "sha": sha,
           "version": embedded[0].get("version") if embedded else written.get("version"),
           "cs_sha256": embedded[0].get("cs_sha256") if embedded else None,
           "dirty": written.get("dirty"), "source": source}
    if build is None:
        rec["embedded"] = None  # unknown: no testlab-build.json
    return rec


def player_record(exe: Path) -> dict:
    build_root = exe.parent.parent
    build = util.read_json(build_root / "testlab-build.json", default=None)
    verify = read_verify_provenance(build_root)
    return {
        "exe": str(exe),
        "exe_sha256": sha256_file(exe) if exe.exists() else None,
        "managed_sha256": managed_sha256(exe),
        "built_from_client": (build or {}).get("client_head"),
        "built_dirty": (build or {}).get("client_dirty"),
        "verify_provenance": verify,
        "netcode": netcode_record(build, verify),
    }


# The server's snapshot-trace writers: (name, /status counter prefix, evidence file name under server/).
# The main writer is on whenever the scenario asks for a trace; the two siblings are on when the
# server reports a written count >= 0 (-1 = writer off, e.g. an older server).
TRACE_WRITERS = (
    ("snapshot_trace", "snapshot_trace_rows", "snapshot-trace.csv"),
    ("snapshot_delivery", "snapshot_delivery_rows", "snapshot-trace.csv.delivery.csv"),
    ("kcp_sample", "kcp_sample_rows", "snapshot-trace.csv.kcp.csv"),
)
TRACE_COUNTER_SOURCE = "server/status.ndjson last sample"
TRACE_COUNTER_SOURCE_FINAL = "final /status read after the fetch"


def _int_counter(status: dict, prefix: str, suffix: str):
    value = status.get(f"{prefix}_{suffix}")
    return value if isinstance(value, int) and not isinstance(value, bool) else None


def trace_counters(status: dict | None) -> dict | None:
    """The six writer counters of a /status document (only the keys it carries), None when it has none.
    The runner reads /status around the trace fetch (stack.fetch_snapshot_trace_consistent) and hands this to it."""
    if not isinstance(status, dict):
        return None
    counters = {key: status[key] for _, prefix, _ in TRACE_WRITERS for key in (f"{prefix}_written", f"{prefix}_dropped")
                if key in status}
    return counters or None


def rows_moved(before: dict | None, after: dict | None) -> dict:
    """Per writer: rows_written in `after` minus rows_written in `before` (two trace_counters reads), None when either
    count is unknown. The final trace fetch records it across its last copy (`rows_moved_during_copy`)."""
    out = {}
    for name, prefix, _ in TRACE_WRITERS:
        b = (before or {}).get(f"{prefix}_written") if isinstance(before, dict) else None
        a = (after or {}).get(f"{prefix}_written") if isinstance(after, dict) else None
        ints = all(isinstance(v, int) and not isinstance(v, bool) for v in (a, b))
        out[name] = a - b if ints else None
    return out


def _last_status(run_dir: Path) -> dict:
    """The last parsable /status sample the probe recorded ({} when there is none)."""
    for row in util.iter_ndjson_reversed(Path(run_dir) / "server" / "status.ndjson"):
        if isinstance(row, dict):
            return row
    return {}


def _count_rows(path: Path) -> tuple[int, bool]:
    """(complete data rows, the last line is complete) of a CSV with one header line, read in chunks."""
    newlines, last = 0, b"\n"
    with open(path, "rb") as fh:
        while True:
            chunk = fh.read(1 << 20)
            if not chunk:
                break
            newlines += chunk.count(b"\n")
            last = chunk[-1:]
    return max(0, newlines - 1), last == b"\n"


def trace_tail_check(dest: Path, fetch: dict, counters: dict | None) -> dict:
    """Per writer: do the copied trace files hold every row the writer reported written?

    `dest` is the main file's local path (the siblings sit next to it under fetch["files"] names), `counters` the
    writer counters read AFTER the copy (None: unknown). The server bumps `rows_written` only after the rows were
    flushed to the file, so a consistent copy has at least that many complete data rows and ends on a newline.
    Each entry: file, rows_in_file, complete_last_line, rows_written (None when unknown), consistent. A writer that
    reports -1 (off) and a file that was not copied have no entry. A partial last line stays in the local copy."""
    check = {}
    files = (fetch or {}).get("files") or {}
    for name, prefix, fname in TRACE_WRITERS:
        suffix = fname[len(TRACE_WRITERS[0][2]):]
        entry = next((f for f in files if f.endswith(suffix) and (suffix or not f.endswith((".delivery.csv", ".kcp.csv")))), None)
        if entry is None or not (files[entry] or {}).get("copied"):
            continue
        written = counters.get(f"{prefix}_written") if isinstance(counters, dict) else None
        written = written if isinstance(written, int) and not isinstance(written, bool) else None
        if written is not None and written < 0 and name != TRACE_WRITERS[0][0]:
            continue  # writer off: no file expected
        try:
            rows, complete = _count_rows(Path(dest).with_name(entry))
        except OSError:
            continue
        check[name] = {"file": entry, "rows_in_file": rows, "complete_last_line": complete, "rows_written": written,
                       "consistent": complete and (written is None or written < 0 or rows >= written)}
    return check


# What the quiet-phase final fetch records next to the tail check (stack.fetch_snapshot_trace_consistent).
QUIET_FETCH_KEYS = ("quiet", "quiet_polls", "sizes_before", "sizes_after", "rows_moved_during_copy", "unstable_reasons")


def trace_record(run_dir: Path, fetch: dict | None) -> dict | None:
    """The run record's `snapshot_trace` block: how the trace files were fetched and what the writers
    reported (rows written and dropped per writer; None = not reported). None when the run did not fetch a trace.
    A dropped count above 0 means the trace has holes.

    The counters come from the final /status read the runner made right after the fetch (fetch["final_status"]),
    which also counts rows dropped after the probe's last sample (finish grace). Without a usable final read
    (a failed read, a server without the counters) the last sample of server/status.ndjson stands in; `source`
    says which one was used. `tail_check` (see trace_tail_check), `fetch_attempts`, `stable` and `rows_missing_tail`
    (rows the writer had written that the copied file does not hold) say whether the copy lost rows at its end.
    The quiet-phase fetch (stack.fetch_snapshot_trace_consistent) adds `quiet`, `quiet_polls`, `sizes_before`,
    `sizes_after`, `rows_moved_during_copy` and `unstable_reasons`; a record from before it has none of them."""
    if fetch is None:
        return None
    final = fetch.get("final_status")
    final = final if isinstance(final, dict) else {}
    # The main writer is on whenever the scenario traces, so its counters decide whether the final read is usable.
    main_prefix = TRACE_WRITERS[0][1]
    use_final = all(_int_counter(final, main_prefix, s) is not None for s in ("written", "dropped"))
    status, source = (final, TRACE_COUNTER_SOURCE_FINAL) if use_final else (_last_status(run_dir), TRACE_COUNTER_SOURCE)
    tail = fetch.get("tail_check")
    block = {
        "store": fetch.get("store"),
        "container_path": fetch.get("container_path"),
        "files": fetch.get("files"),
        "missing": fetch.get("missing"),
        "rows_written": {name: _int_counter(status, prefix, "written") for name, prefix, _ in TRACE_WRITERS},
        "rows_dropped": {name: _int_counter(status, prefix, "dropped") for name, prefix, _ in TRACE_WRITERS},
        "source": source,
    }
    if isinstance(tail, dict):
        block["tail_check"] = tail
        block["fetch_attempts"] = fetch.get("fetch_attempts")
        block["stable"] = fetch.get("stable")
        block["rows_missing_tail"] = {name: _rows_missing(tail.get(name)) for name, _, _ in TRACE_WRITERS}
        for key in QUIET_FETCH_KEYS:
            if key in fetch:
                block[key] = fetch[key]
    return block


def _rows_missing(entry) -> int | None:
    """Rows the writer had written that the copied file lacks (None: no tail check for this writer)."""
    if not isinstance(entry, dict) or entry.get("rows_written") is None or entry.get("rows_in_file") is None:
        return None
    return max(0, entry["rows_written"] - entry["rows_in_file"])


def trace_problems(block: dict | None, recorded: dict) -> list[str]:
    """Why a scenario's snapshot trace cannot be trusted: no block, a writer that dropped rows or did
    not report its counters, a copy that ends short of the rows a writer had written (or on a partial row),
    a sibling file of a running writer that is not in the manifest, or a last copy that is not a consistent cut
    (`stable` false in a quiet-phase fetch record: the problem names the rows each writer added across the copy).
    A record from before the quiet-phase fetch (no `rows_moved_during_copy`) is judged as before."""
    if not block:
        return ["provenance.snapshot_trace missing (the trace fetch and the writers' dropped-rows counters are "
                "not recorded)"]
    problems = []
    written, dropped = block.get("rows_written") or {}, block.get("rows_dropped") or {}
    files = block.get("files") or {}
    # A block without `tail_check` (a run record from before the consistent fetch) adds nothing here.
    tail = block.get("tail_check") if isinstance(block.get("tail_check"), dict) else {}
    for name, _, fname in TRACE_WRITERS:
        w, d = written.get(name), dropped.get(name)
        is_main = name == TRACE_WRITERS[0][0]
        if not is_main and w is not None and w < 0:
            continue  # writer off: nothing to be dropped, no sibling file expected
        if w is None or d is None:
            problems.append(f"provenance.snapshot_trace: the {name} writer's rows_written/rows_dropped counters are "
                            f"unknown (not in the last /status sample): holes in the trace cannot be ruled out")
        elif d > 0:
            problems.append(f"provenance.snapshot_trace: the {name} writer dropped {d} of {w + d} rows: the trace "
                            f"has holes")
        entry = tail.get(name)
        if isinstance(entry, dict) and not entry.get("consistent", True):
            n, tw = entry.get("rows_in_file"), entry.get("rows_written")
            if isinstance(n, int) and isinstance(tw, int) and n < tw:
                problems.append(f"provenance.snapshot_trace: the {name} file holds {n} complete rows but the writer had "
                                f"written {tw} when the copy ended ({tw - n} rows missing at the end)")
            if entry.get("complete_last_line") is False:
                problems.append(f"provenance.snapshot_trace: the {name} file ends with a partial row (the copy raced a "
                                f"flush)")
        if not is_main and f"server/{fname}" not in recorded:
            err = (files.get(fname) or {}).get("error")
            problems.append(f"evidence file server/{fname} is not in the manifest although the {name} writer was on"
                            + (f" ({err})" if err else ""))
    moved = block.get("rows_moved_during_copy")
    main_missing = TRACE_WRITERS[0][2] in (block.get("missing") or [])
    if block.get("stable") is False and isinstance(moved, dict) and not main_missing:
        details = [f"{name}: {moved[name]:+d} rows across the copy" for name, _, _ in TRACE_WRITERS
                   if isinstance(moved.get(name), int) and not isinstance(moved.get(name), bool) and moved[name] != 0]
        details += [str(reason) for reason in block.get("unstable_reasons") or []]
        problems.append("provenance.snapshot_trace: the writers were still writing, or could not be shown to have "
                        "stopped, when the last copy ended (" + ("; ".join(details) or "no detail recorded")
                        + "): the trace is not a consistent cut")
    return problems


def docker_image_id(cfg) -> str | None:
    """Image id the scratch game server container runs (`docker inspect` of the container ID resolved from the compose
    project and service labels); None when it cannot be read."""
    from . import stack
    try:
        cid = stack.scratch_container_id(cfg, stack.GAMESERVER_SERVICE, action="inspect its image")
    except stack.StackError:
        return None
    res = remote.shell(cfg, f"docker inspect --format '{{{{.Image}}}}' {cid}", timeout=60)
    out = res.stdout.strip()
    return out if res.returncode == 0 and out.startswith("sha256:") else None


def git(repo: Path, *args) -> str | None:
    try:
        return subprocess.run(["git", "-C", str(repo), *args], capture_output=True, text=True,
                              timeout=30).stdout.strip() or None
    except (OSError, subprocess.SubprocessError):
        return None


def evidence_files(run_dir: Path) -> list[Path]:
    """Every evidence file now in the run directory (the set the manifest records)."""
    run_dir = Path(run_dir)
    paths = [run_dir / f for f in MANIFEST_FILES]
    paths += sorted(p for p in run_dir.glob("client-*/**/*") if p.is_file())
    for d in MANIFEST_DIRS:
        paths += sorted(p for p in (run_dir / d).glob("**/*") if p.is_file())
    return [p for p in paths if p.is_file() and not MANIFEST_EXCLUDE.search(p.relative_to(run_dir).as_posix())]


def manifest(run_dir: Path) -> dict:
    """{relative posix path: sha256} of the evidence files in a run directory."""
    return {p.relative_to(run_dir).as_posix(): sha256_file(p) for p in evidence_files(run_dir)}


# Fields a complete record must carry: (dotted path, why it matters).
REQUIRED = (
    ("run_id", "binds the record to its run directory"),
    ("factory.sha", "the harness and checks that produced the evidence"),
    ("server.sha", "the server source"),
    ("server.image_id", "the image the scratch container actually ran"),
    ("client.sha", "the client commit the player was built from"),
    ("player.exe_sha256", "the player executable"),
    ("player.managed_sha256", "the player's managed code"),
    ("scenario.id", "what was run"),
    ("scenario.version", "which version of it"),
    ("scenario.sha256", "the scenario file as run"),
    ("host_quiet.load_start", "host load when the run started"),
    ("host_quiet.load_end", "host load when the run ended"),
    ("started_utc", "start instant"),
    ("ended_utc", "end instant"),
    ("manifest", "evidence files and their hashes"),
)


def _get(d: dict, dotted: str):
    cur = d
    for part in dotted.split("."):
        if not isinstance(cur, dict):
            return None
        cur = cur.get(part)
    return cur


def verify(run_dir: Path, meta: dict, scenario: dict, clients: list[dict]) -> list[str]:
    """Every reason the run directory does not match its provenance record; [] when it does."""
    prov = (meta or {}).get("provenance")
    if not prov:
        return ["run.json has no provenance record (run predates provenance, or the harness failed before writing it)"]
    problems = []
    for path, why in REQUIRED:
        if _get(prov, path) in (None, "", {}):
            problems.append(f"provenance.{path} missing ({why})")
    nc = prov.get("netcode") or (prov.get("player") or {}).get("netcode") or {}
    if nc.get("embedded") is None:
        problems.append("provenance.netcode: unknown whether the player embedded Netcode (no testlab-build.json)")
    elif nc.get("embedded") and not nc.get("sha"):
        problems.append("provenance.netcode.sha missing: the player embeds com.cuvara.netcode but its build has no "
                        "VERIFY-PROVENANCE.txt naming the commit")
    srv = prov.get("server") or {}
    if srv.get("runtime") == "windows-native":
        nat = srv.get("native") or {}
        for field in ("exe_sha256", "kind", "dotnet_sdk", "source_sha"):
            if not nat.get(field):
                problems.append(f"provenance.server.native.{field} missing (a native server run records the binary it ran)")
        if nat.get("source_sha") and srv.get("sha") and nat["source_sha"] != srv["sha"]:
            problems.append(f"native server binary was built from {nat['source_sha'][:12]} but the recorded server "
                            f"sha is {srv['sha'][:12]}: the server checkout moved during the run")
        if srv.get("image_id") != f"native:{nat.get('exe_sha256')}":
            problems.append("provenance.server.image_id is not the hash of the native binary that ran")
    elif srv.get("label_supported"):
        rev, sha = srv.get("image_revision"), srv.get("sha")
        if not rev:
            problems.append("server image has no revision label although stack.sh supports STACK_GIT_REVISION "
                            "(image built without it: rebuild with --build-server)")
        elif not sha or not sha.startswith(rev) and not rev.startswith(sha):
            problems.append(f"server image revision {rev[:12]} != recorded server sha {str(sha)[:12]}: the container "
                            "does not run the recorded source (rebuild with --build-server)")
    name = Path(run_dir).name
    for label, rid in (("provenance.run_id", prov.get("run_id")), ("run.json run_id", meta.get("run_id"))):
        if rid and rid != name:
            problems.append(f"{label} '{rid}' does not match the run directory '{name}'")
    ps = prov.get("scenario") or {}
    if scenario.get("id") != ps.get("id") or scenario.get("version") != ps.get("version"):
        problems.append(f"scenario.json is {scenario.get('id')} v{scenario.get('version')}, the record says "
                        f"{ps.get('id')} v{ps.get('version')}")
    if ps.get("sha256") and sha256_file(Path(run_dir) / "scenario.json") != ps["sha256"]:
        problems.append("scenario.json changed after the run (hash mismatch)")
    for c in clients:
        s = c.get("summary") or {}
        if s.get("run_id") and s["run_id"] != prov.get("run_id"):
            problems.append(f"client-{c['index']}/summary.json belongs to run {s['run_id']}")
    recorded = prov.get("manifest") or {}
    if scenario.get("snapshot_trace"):
        problems += trace_problems(prov.get("snapshot_trace"), recorded)
    if recorded:
        # Every file the scenario must produce is in the record (a truncated manifest proves nothing
        # about what it left out), and no evidence file appeared after the run.
        for rel in expected_inventory(scenario):
            if rel not in recorded:
                problems.append(f"evidence file {rel} is not in the manifest (omitted, or never written)")
        for p in evidence_files(Path(run_dir)):
            rel = p.relative_to(run_dir).as_posix()
            if rel not in recorded:
                problems.append(f"evidence file {rel} is not in the manifest (added after the run)")
        for rel, digest in sorted(recorded.items()):
            now = sha256_file(Path(run_dir) / rel)
            if now is None:
                problems.append(f"evidence file {rel} is missing")
            elif now != digest:
                problems.append(f"evidence file {rel} changed after the run (hash mismatch)")
            if len(problems) > 40:
                problems.append("... (more)")
                break
    return problems
