"""Machine-wide sweep of finished Factory sessions, unreleased workers and stale `tail` followers.

`factory-pipeline.py sweep` passes its helpers (process_table, orca_sessions, orca_runs, safe_name, _canon), so the
sweep shares one implementation of the process table and the worker check. Each source is read once: `orca terminal
list`, `orca diagnostics memory`, the process table and the Factory state dir. No git command, no plan validation, no
per-plan status or cleanup. A source that cannot be read is NOT_AVAILABLE, never an error and never a finding.
Without --apply nothing is written, closed, released or stopped.
"""
import datetime
import json
import os
import re
import shlex
import shutil
import signal
import subprocess
import time

import fstate
import orca_cmd

SCHEMA = "rpg-factory.pipeline-sweep/1"
PLANNER_DIR = "_planner"
ACTION_CLASSES = ("SESSION", "WORKER", "FOLLOWER")
DISPATCH_RE = re.compile(r"orca\s+orchestration\s+brief\s+--dispatch[\s=]+[\"'`]?([\w.:-]+)")
RUN_LEAD_SPEC = re.compile(r"^run-lead-run-lead-[0-9a-f]{16}$", re.I)
LEAD_SPEC = re.compile(r"^(.+)-lead-[0-9a-f]{16}$", re.I)
PR_URL = re.compile(r"https://github\.com/[\w.-]+/[\w.-]+/pull/\d+")
READY_SUMMARY = re.compile(r"^(?:PASS|READY_FOR_PR)\b")
AGENTS = ("claude", "codex")
AGENT_PACKAGES = ("@anthropic-ai/claude-code", "@openai/codex")  # a node-run agent CLI names its npm package path
WORKERS_GROUP = "workers"  # memory summary: mapped Orca worker sessions (their plan is not known from the process)
TAIL_ARG_SHORT = "cns"  # short options of tail that take a value
TAIL_ARG_LONG = ("--bytes", "--lines", "--sleep-interval", "--pid", "--max-unchanged-stats")


def _exe_run(name, argv, timeout=60):
    """(CompletedProcess or None, reason). Never raises."""
    exe = shutil.which(name)
    if not exe:
        return None, f"{name} is not on PATH"
    try:
        return subprocess.run([exe] + argv, capture_output=True, text=True, timeout=timeout, encoding="utf-8",
                              errors="replace", stdin=subprocess.DEVNULL), None
    except (OSError, subprocess.SubprocessError) as e:
        return None, f"{name} {' '.join(argv[:2])} failed: {e}"


def _orca_json(argv):
    """(result dict, None) or (None, reason) for one read-only orca --json call."""
    r, why = _exe_run("orca", argv)
    if r is None:
        return None, why
    try:
        doc = json.loads(r.stdout or "")
    except ValueError:
        doc = None
    if r.returncode != 0 or not isinstance(doc, dict) or doc.get("ok") is False or not isinstance(doc.get("result"), dict):
        detail = " ".join(((r.stderr or "") + " " + (r.stdout or "")).split())[:200]
        return None, f"orca {' '.join(argv[:2])} exited {r.returncode}" + (f": {detail}" if detail else "")
    return doc["result"], None


def _gib(n):
    return f"{n / 1024 ** 3:.1f} GiB" if isinstance(n, (int, float)) else "?"


def _age_text(seconds):
    if seconds is None:
        return "unknown"
    seconds = max(0, int(seconds))
    for unit, size in (("d", 86400), ("h", 3600), ("m", 60)):
        if seconds >= size:
            return f"{seconds / size:.1f}{unit}"
    return f"{seconds}s"


def parse_started(value):
    """Epoch seconds of a process start: ISO 'YYYY-MM-DDTHH:MM:SS' (local time, Windows) or ps lstart
    'Wed Dec 25 21:00:00 2026'; None when it cannot be parsed (unknown age = never stale)."""
    text = " ".join(str(value or "").split())
    if not text:
        return None
    try:
        dt = datetime.datetime.fromisoformat(text.replace("Z", "+00:00"))
        return dt.timestamp()
    except ValueError:
        pass
    try:
        return datetime.datetime.strptime(text, "%a %b %d %H:%M:%S %Y").timestamp()
    except ValueError:
        return None


def native_path(p):
    """A followed file as this OS can stat it: on Windows an MSYS (/c/x) or WSL (/mnt/c/x) path becomes C:/x."""
    p = str(p)
    if os.name == "nt":
        m = re.match(r"^(?:/mnt)?/([A-Za-z])(/.*)?$", p.replace("\\", "/"))
        if m:
            return f"{m.group(1).upper()}:{m.group(2) or '/'}"
    return p


def _split(command):
    try:
        if "\\" in command or os.name == "nt":
            return [t[1:-1] if len(t) > 1 and t[0] == t[-1] and t[0] in "\"'" else t
                    for t in shlex.split(command, posix=False)]
        return shlex.split(command)
    except ValueError:
        return command.split()


def tail_follow(row):
    """The followed file arguments of a `tail` process with -f, -F, --follow or --follow=*; None when the process is no
    following tail (no follow flag or not tail)."""
    argv = _split(str(row.get("command") or ""))
    base = lambda s: str(s or "").replace("\\", "/").rsplit("/", 1)[-1].lower()
    # argv starts after the tail executable (an unquoted Windows path with spaces splits into several tokens)
    start = next((k for k, tok in enumerate(argv) if base(tok) in ("tail", "tail.exe")), None)
    if start is None or (start and base(row.get("name")) not in ("tail", "tail.exe")):
        return None
    follow, files, i, opts = False, [], start + 1, True
    while i < len(argv):
        tok = argv[i]
        if opts and tok == "--":
            opts = False
        elif opts and tok.startswith("--"):
            name = tok.split("=", 1)[0]
            follow |= name == "--follow"
            if name in TAIL_ARG_LONG and "=" not in tok:
                i += 1
        elif opts and len(tok) > 1 and tok[0] in "-+" and (tok[1:].isdigit() or tok[0] == "-"):
            if not tok[1:].isdigit():
                for j, c in enumerate(tok[1:], 1):
                    if c in "fF":
                        follow = True
                    elif c in TAIL_ARG_SHORT:
                        if j == len(tok) - 1:
                            i += 1  # the value is the next token
                        break
        else:
            files.append(tok)
        i += 1
    return files if follow else None


def _file_state(path, cutoff):
    """('missing'|'old'|'fresh'|'unknown', mtime). A relative path or '-' is unknown: tail's cwd is not known."""
    p = native_path(path)
    if p == "-" or not os.path.isabs(p):
        return "unknown", None
    try:
        mtime = os.stat(p).st_mtime
    except FileNotFoundError:
        return "missing", None
    except OSError:
        return "unknown", None
    return ("old" if mtime < cutoff else "fresh"), mtime


def followers(table, stale_hours, now):
    """FOLLOWER findings of the process table."""
    out, cutoff = [], now - stale_hours * 3600
    for row in table or []:
        files = tail_follow(row)
        if not files:
            continue
        started = parse_started(row.get("started"))
        if started is None or started >= cutoff:
            continue
        states = [(f,) + _file_state(f, cutoff) for f in files]
        if any(s not in ("missing", "old") for _, s, _ in states):
            continue
        pid = row.get("pid")
        out.append({"class": "FOLLOWER", "plan": None, "task": None, "pid": pid, "identity": {
            k: row.get(k) for k in ("pid", "name", "command", "started")},
            "evidence": {"pid": pid, "ppid": row.get("ppid"), "name": row.get("name"), "command": row.get("command"),
                         "started": row.get("started"), "age_hours": round((now - started) / 3600, 1),
                         "files": [{"path": f, "state": s, "modified_hours_ago": None if m is None else
                                    round((now - m) / 3600, 1)} for f, s, m in states]},
            "action": f"stop PID {pid}"})
    return out


def _state_plans(root):
    """{casefolded plan dir: real name} of the state dir, or (None, reason)."""
    try:
        names = [n for n in os.listdir(os.path.join(root, "pipeline")) if n != PLANNER_DIR]
    except OSError as e:
        return None, f"cannot list {os.path.join(root, 'pipeline')}: {e.strerror or e}"
    return {n.casefold(): n for n in names}, None


def _root_pattern(root, h):
    """A regex for the state dir's `pipeline/<plan>/specs/<file>.md` in Windows, MSYS and WSL spellings."""
    canon = h._canon(root)
    spellings = {canon}
    m = re.match(r"^([a-z]):(/.*)?$", canon)
    if m:
        rest = m.group(2) or ""
        spellings |= {f"/{m.group(1)}{rest}", f"/mnt/{m.group(1)}{rest}"}
    alts = "|".join(re.escape(s) for s in sorted(spellings, key=len, reverse=True))
    return re.compile(rf"(?:{alts})/pipeline/([\w.-]+)/specs/([\w.-]+)\.md", re.I)


def _stem(token):
    """Lower-case basename of an executable or script token without .exe, .cmd, .bat, .ps1, .js or .mjs."""
    b = str(token or "").strip("\"'").replace("\\", "/").rsplit("/", 1)[-1].lower()
    return re.sub(r"\.(exe|cmd|bat|ps1|js|mjs|cjs)$", "", b)


def is_agent(row):
    """True for a Claude or Codex agent process: its name or argv[0] is claude or codex (claude.exe runs as
    `claude "--dangerously-skip-permissions" ... "--" "<prompt>"`), or node running a claude/codex CLI script. A shell,
    cat or any other process that merely names a spec path is no agent."""
    argv = _split(str(row.get("command") or ""))
    first = _stem(argv[0]) if argv else ""
    if _stem(row.get("name")) in AGENTS or first in AGENTS:
        return True
    if "node" not in (_stem(row.get("name")), first):
        return False
    script = next((tok for tok in argv[1:] if not tok.startswith("-")), "")
    norm = script.strip("\"'").replace("\\", "/").lower()
    return _stem(script) in AGENTS or any(pkg in norm for pkg in AGENT_PACKAGES)


def classify(command, pattern, plans):
    """(role, plan, task, ref) of one command line: run-lead, lead (task lead), worker; None for anything else."""
    text = str(command or "").replace("\\", "/")
    for m in pattern.finditer(text):
        plan = (plans or {}).get(m.group(1).casefold(), m.group(1))
        name = m.group(2)
        if RUN_LEAD_SPEC.match(name):
            return "run-lead", plan, "run-lead", m.group(0)
        lead = LEAD_SPEC.match(name)
        if lead:
            return "lead", plan, lead.group(1), m.group(0)
    d = DISPATCH_RE.search(str(command or ""))
    return ("worker", None, None, d.group(1)) if d else None


def map_sessions(terms, sessions, table, pattern, plans):
    """{terminal handle: (role, plan, task, ref, pid)} of the live terminals whose process tree holds an agent process
    (is_agent) whose command line names a Factory spec or an Orca dispatch: the shallowest such process below the
    session root wins. A non-agent process that names a spec (a `cat` of it, a shell) never maps a terminal."""
    children, by_pid = {}, {}
    for row in table:
        by_pid[row.get("pid")] = row
        children.setdefault(row.get("ppid"), []).append(row)
    out = {}
    for t in terms:
        s = sessions.get(t.get("ptyId"))
        if not s or s.get("pid") is None:
            continue
        level, seen = [by_pid[s["pid"]]] if s["pid"] in by_pid else children.get(s["pid"], []), set()
        while level and t["handle"] not in out:
            nxt = []
            for row in level:
                if row.get("pid") in seen:
                    continue
                seen.add(row.get("pid"))
                hit = classify(row.get("command"), pattern, plans) if is_agent(row) else None
                if hit:
                    out[t["handle"]] = hit + (row.get("pid"),)
                    break
                nxt += children.get(row.get("pid"), [])
            level = nxt
    return out


def _read_at(path):
    """(exists, at text) of a state record; `at` falls back to the file's mtime."""
    rec = fstate.read_json(path)
    if rec is None and not os.path.isfile(path):
        return False, None
    at = rec.get("at") if isinstance(rec, dict) else None
    if not at:
        try:
            at = datetime.datetime.fromtimestamp(os.path.getmtime(path), datetime.timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ")
        except OSError:
            at = None
    return True, at


def _at_age(at, now):
    try:
        return now - datetime.datetime.fromisoformat(str(at).replace("Z", "+00:00")).timestamp()
    except (TypeError, ValueError):
        return None


def _plan_tasks(root, plan, cache):
    """(tasks, None) of the plan file that `plan-path` names, read with json.load only (no validation, no git), or
    (None, reason) when it cannot be read. One read per plan (cache)."""
    if plan not in cache:
        try:
            with open(os.path.join(root, "pipeline", plan, "plan-path"), encoding="utf-8") as fh:
                with open(fh.readline().strip(), encoding="utf-8") as pf:
                    doc = json.load(pf)
            raw = doc.get("tasks", [])
            cache[plan] = ([t for t in raw if isinstance(t, dict)] if isinstance(raw, list) else [], None)
        except (OSError, ValueError, AttributeError, UnicodeError) as e:
            cache[plan] = (None, f"plan file cannot be read ({e})")
    return cache[plan]


def _ready_pr(rec):
    """(PR URL, None) of an integration report that says the integration is ready, else (None, reason). Ready: the
    record's `state` is PASS, or (no state) its summary starts with PASS or READY_FOR_PR. The URL is the first
    https://github.com/<o>/<r>/pull/<n> of the summary only; a BLOCKED report never counts, even with a PR URL."""
    if not isinstance(rec, dict):
        return None, "no integration report"
    summary = str(rec.get("summary") or "").strip()
    state = str(rec.get("state") or "").strip()
    if not (state == "PASS" if state else READY_SUMMARY.match(summary)):
        return None, "integration report is not ready (" + (f"state {state}" if state else
                                                            f"summary {(summary.split() or ['empty'])[0][:40]}") + ")"
    m = PR_URL.search(summary)
    return (m.group(0), None) if m else (None, "integration report names no PR URL")


def _pr_urls(plan_dir, repos, h):
    """[(repo, url or None, reason)] for every repo of the plan: integration_<repo>__lead-report.json must exist, be
    ready and name a PR in its summary."""
    out = []
    for repo in repos:
        rec = fstate.read_json(os.path.join(plan_dir, f"{h.safe_name(f'integration:{repo}')}__lead-report.json"))
        url, why = _ready_pr(rec)
        out.append((repo, url, why))
    return out


def _pr_state(url, cache):
    if url not in cache:
        r, why = _exe_run("gh", ["pr", "view", url, "--json", "state"])
        state = None
        if r is not None and r.returncode == 0:
            try:
                state = json.loads(r.stdout or "").get("state")
            except (ValueError, AttributeError):
                state = None
        cache[url] = (state, None) if state else (None, why or f"gh pr view {url} exited "
                                                  f"{r.returncode}: {' '.join((r.stderr or '').split())[:120]}")
    return cache[url]


def sweep(h, idle_minutes=10.0, stale_hours=2.0, remote=False, now=None):
    """The sweep result dict (no action run)."""
    now = time.time() if now is None else now
    root = fstate.persistent()
    sources, info, findings = {}, [], []
    tres, why = _orca_json(["terminal", "list", "--limit", "10000", "--json"])
    terms = [t for t in (tres or {}).get("terminals") or [] if isinstance(t, dict) and t.get("handle")]
    sources["terminals"] = {"state": "OK"} if tres is not None else {"state": "NOT_AVAILABLE", "reason": why}
    mres, why = _orca_json(["diagnostics", "memory", "--json"])
    sessions = {}
    for wt in (mres or {}).get("worktrees") or []:
        for s in (wt.get("sessions") or []) if isinstance(wt, dict) else []:
            if isinstance(s, dict) and s.get("sessionId"):
                sessions[s["sessionId"]] = s
    sources["memory"] = {"state": "OK"} if mres is not None else {"state": "NOT_AVAILABLE", "reason": why}
    host_doc = (mres or {}).get("host") if isinstance((mres or {}).get("host"), dict) else None
    host = ({"total": host_doc.get("totalMemory"), "available": host_doc.get("availableMemory")} if host_doc
            else {"state": "NOT_AVAILABLE", "reason": sources["memory"].get("reason") or "no host in orca diagnostics memory"})
    table = h.process_table()
    sources["processes"] = {"state": "OK"} if table is not None else {"state": "NOT_AVAILABLE",
                                                                      "reason": "the process table cannot be read"}
    plans, why = _state_plans(root)
    sources["state"] = {"state": "OK"} if plans is not None else {"state": "NOT_AVAILABLE", "reason": why}
    live = [t for t in terms if t.get("verdict") == "live"]
    exited = [t for t in terms if t.get("verdict") == "exited"]
    if exited:
        info.append({"kind": "exited", "count": len(exited), "text": f"{len(exited)} terminal(s) Orca reports as exited: "
                     + "; ".join(orca_cmd.quote(["orca", "terminal", "close", "--terminal", t["handle"]]) for t in exited)})
    mapped = {}
    if table is None or mres is None:
        if live:
            info.append({"kind": "mapping", "text": "session mapping NOT_AVAILABLE: "
                         + ("the process table" if table is None else "orca diagnostics memory") + " cannot be read"})
    else:
        mapped = map_sessions(live, sessions, table, _root_pattern(root, h), plans)
    gh_cache, plan_cache, busy_guard = {}, {}, idle_minutes * 60
    for t in live:
        hit = mapped.get(t["handle"])
        if not hit or hit[0] == "worker":
            continue
        role, plan, task, ref, pid = hit
        pdir = os.path.join(root, "pipeline", plan)
        last = t.get("lastOutputAt")
        idle = (now - last / 1000.0) if isinstance(last, (int, float)) else None
        close = orca_cmd.quote(["orca", "terminal", "close", "--terminal", t["handle"]])
        ev = {"terminal": t["handle"], "title": t.get("title"), "pid": pid, "spec": ref,
              "idle_minutes": None if idle is None else round(idle / 60, 1)}
        if role == "lead":
            done = [_read_at(os.path.join(pdir, f"{h.safe_name(task)}__{k}.json")) for k in ("integrated", "lead-report")]
            if not (done[0][0] and done[1][0]):
                continue
            ev.update(integrated_at=done[0][1], lead_report_at=done[1][1])
        else:
            exists, at = _read_at(os.path.join(pdir, "run-lead__lead-report.json"))
            if not remote:
                info.append({"kind": "run-lead", "plan": plan, "terminal": t["handle"], "text": (
                    f"run lead {plan}: terminal {t['handle']}, last run-lead report "
                    + (f"{_age_text(_at_age(at, now))} ago" if exists else "none") + " (--remote checks its PRs)")})
                continue
            tasks, why = _plan_tasks(root, plan, plan_cache)
            repos = sorted({str(x["repo"]) for x in tasks or [] if x.get("repo")})
            prs = _pr_urls(pdir, repos, h) if repos else []
            missing = [f"repo {r}: {w}" for r, u, w in prs if u is None]
            if tasks is None or not repos or missing:
                info.append({"kind": "run-lead", "plan": plan, "terminal": t["handle"], "text": f"run lead {plan}: not done: "
                             + (why if tasks is None else "the plan has no task repo" if not repos else "; ".join(missing))})
                continue
            states = [(repo, url) + _pr_state(url, gh_cache) for repo, url, _ in prs]
            failed = [s for s in states if s[2] is None]
            if failed:
                info.append({"kind": "run-lead", "plan": plan, "terminal": t["handle"], "state": "NOT_AVAILABLE",
                             "text": f"run lead {plan}: PR state NOT_AVAILABLE: {failed[0][3]}"})
                continue
            if any(s[2] != "MERGED" for s in states):
                info.append({"kind": "run-lead", "plan": plan, "terminal": t["handle"], "text": f"run lead {plan}: not done: "
                             + ", ".join(f"{u} {s}" for _, u, s, _ in states if s != "MERGED")})
                continue
            ev.update(run_lead_report_at=at, prs=[{"repo": r, "url": u, "state": s} for r, u, s, _ in states])
        if idle is None or idle < busy_guard:
            info.append({"kind": "busy", "plan": plan, "terminal": t["handle"], "text": (
                f"skipped {plan}/{task}: terminal {t['handle']} output "
                + ("time unknown" if idle is None else f"{_age_text(idle)} ago") + f" (idle guard {idle_minutes:g} min)")})
            continue
        findings.append({"class": "SESSION", "plan": plan, "task": task, "terminal": t["handle"], "evidence": ev,
                         "action": close})
    mapped_plans = sorted({hit[1] for hit in mapped.values() if hit[0] != "worker" and hit[1]})
    for plan in mapped_plans:
        tasks, why = _plan_tasks(root, plan, plan_cache)
        if tasks is None:
            info.append({"kind": "worker", "plan": plan, "state": "NOT_AVAILABLE",
                         "text": f"workers of {plan} NOT_AVAILABLE: {why}"})
            continue
        runs = h.orca_runs({"tasks": tasks})
        for s in h.orca_sessions(runs) if runs else []:
            if s["state"] == "NOT_AVAILABLE":
                info.append({"kind": "worker", "plan": plan, "state": "NOT_AVAILABLE",
                             "text": f"workers of {plan} run {s['run']} NOT_AVAILABLE: {s['reason']}"})
            task = next((t.get("id") for t in tasks if h.run_id(t.get("orca_run")) == s["run"]), None)
            for u in s.get("unreleased", []):
                findings.append({"class": "WORKER", "plan": plan, "task": task, "dispatch": u["dispatch"], "evidence": {
                    "run": s["run"], "dispatch": u["dispatch"], "worker": u["worker"], "terminal": u["terminal"],
                    "note": u["note"]}, "action": u["command"]})
    findings += followers(table, stale_hours, now)
    groups = {}
    for t in live:
        s = sessions.get(t.get("ptyId"))
        if not s:
            continue
        hit = mapped.get(t["handle"])
        key = (hit[1] or WORKERS_GROUP) if hit else "other"  # `other`: unmapped sessions only
        g = groups.setdefault(key, {"sessions": 0, "memory": 0})
        g["sessions"] += 1
        g["memory"] += s.get("memory") or 0
    plan_rows = sorted(({"plan": k, **v} for k, v in groups.items()), key=lambda r: (-r["memory"], r["plan"]))
    return {"schema": SCHEMA, "host": host, "live_sessions": sum(g["sessions"] for g in groups.values()),
            "sources": sources, "plans": plan_rows, "info": info, "findings": findings,
            "options": {"idle_minutes": idle_minutes, "stale_hours": stale_hours, "remote": remote}}


def _recheck_table(h):
    """The process table re-read before a stop; RPG_FACTORY_SWEEP_RECHECK_TABLE (tests) names a fixture for it."""
    seam = os.environ.get("RPG_FACTORY_SWEEP_RECHECK_TABLE")
    if not seam:
        return h.process_table()
    old = os.environ.get("RPG_FACTORY_PROCESS_TABLE")
    os.environ["RPG_FACTORY_PROCESS_TABLE"] = seam
    try:
        return h.process_table()
    finally:
        if old is None:
            os.environ.pop("RPG_FACTORY_PROCESS_TABLE", None)
        else:
            os.environ["RPG_FACTORY_PROCESS_TABLE"] = old


def _stop_pid(pid):
    """Stop exactly one PID; RPG_FACTORY_SWEEP_STOP_LOG (tests) records it instead. (ok, reason)."""
    log = os.environ.get("RPG_FACTORY_SWEEP_STOP_LOG")
    if log:
        with open(log, "a", encoding="utf-8") as fh:
            fh.write(f"{pid}\n")
        return True, None
    if os.name == "nt":
        r, why = _exe_run("taskkill", ["/PID", str(pid), "/F"], timeout=30)
        if r is None or r.returncode != 0:
            return False, why or f"taskkill exited {r.returncode}: {' '.join((r.stderr or r.stdout or '').split())[:160]}"
        return True, None
    try:
        os.kill(int(pid), signal.SIGTERM)
        return True, None
    except (OSError, ValueError, TypeError) as e:
        return False, str(e)


def _run_action(argv):
    r, why = _exe_run("orca", argv)
    if r is None:
        return False, why
    if r.returncode != 0:
        return False, f"exited {r.returncode}: {' '.join(((r.stderr or '') + ' ' + (r.stdout or '')).split())[:160]}"
    return True, None


def apply(result, h):
    """Run each SESSION, WORKER and FOLLOWER action; set finding['result']."""
    recheck = None
    for f in result["findings"]:
        if f["class"] == "SESSION":
            ok, why = _run_action(["terminal", "close", "--terminal", f["terminal"]])
        elif f["class"] == "WORKER":
            ok, why = _run_action(["orchestration", "worker-release", "--dispatch", f["dispatch"]])
        elif f["class"] == "FOLLOWER":
            if recheck is None:
                recheck = _recheck_table(h) or []
            now = next((r for r in recheck if r.get("pid") == f["pid"]), None)
            same = now is not None and all(now.get(k) == v for k, v in f["identity"].items())
            ok, why = _stop_pid(f["pid"]) if same else (False, "identity changed: pid, name, command or start time "
                                                         "differs from the sweep (process gone or PID reused)")
        else:
            continue
        f["result"] = {"state": "DONE" if ok else "FAILED", "reason": why}


def _label(f):
    return f"PID {f['pid']}" if f["class"] == "FOLLOWER" else f"{f.get('plan') or '-'}/{f.get('task') or '-'}"


def _evidence_text(f):
    ev = f["evidence"]
    if f["class"] == "FOLLOWER":
        files = ", ".join(f"{x['path']} {x['state']}" + (f" {x['modified_hours_ago']}h" if x["modified_hours_ago"] is not None
                                                         else "") for x in ev["files"])
        return f"{ev['name']} started {ev['age_hours']}h ago, follows {files}: {ev['command']}"
    if f["class"] == "WORKER":
        return f"run {ev['run']} dispatch {ev['dispatch']} settled ({ev['worker']}), terminal {ev['terminal']} not released"
    text = f"terminal {ev['terminal']} ({ev.get('title') or ''}) pid {ev['pid']}, idle {ev['idle_minutes']} min"
    if "integrated_at" in ev:
        return text + f", integrated {ev['integrated_at']}, lead report {ev['lead_report_at']}"
    return text + ", every PR merged: " + ", ".join(p["url"] for p in ev.get("prs", []))


def run(h, as_json=False, do_apply=False, remote=False, idle_minutes=10.0, stale_hours=2.0):
    """Print the sweep and return the exit code: 0 when no SESSION, WORKER or FOLLOWER finding is left, 1 otherwise."""
    result = sweep(h, idle_minutes, stale_hours, remote)
    if do_apply:
        apply(result, h)
    left = [f for f in result["findings"] if f["class"] in ACTION_CLASSES
            and (not do_apply or f.get("result", {}).get("state") != "DONE")]
    if as_json:
        print(json.dumps(result, indent=2))
        return 1 if left else 0
    host = result["host"]
    print("Sweep: host memory " + (f"{_gib(host['total'])} total, {_gib(host['available'])} available"
                                   if "total" in host else f"NOT_AVAILABLE ({host['reason']})")
          + f"; {result['live_sessions']} live agent session(s)")
    print("Sources: " + ", ".join(f"{k} {v['state']}" + (f" ({v['reason']})" if v.get("reason") else "")
                                  for k, v in result["sources"].items()))
    for f in result["findings"]:
        print(f"{f['class']}  {_label(f)}: {_evidence_text(f)}")
        print(f"  action: {f['action']}")
    for f in result["findings"] if do_apply else []:
        r = f["result"]
        print(f"{r['state']} {f['class']} {_label(f)}: {f['action']}" + (f": {r['reason']}" if r["reason"] else ""))
    for i in result["info"]:
        print(f"INFO  {i['text']}")
    for p in result["plans"]:
        print(f"PLAN  {p['plan']}: {p['sessions']} session(s), {_gib(p['memory'])}")
    if not result["findings"]:
        print("No SESSION, WORKER or FOLLOWER finding.")
    elif not do_apply:
        print("Nothing was changed; `sweep --apply` runs the actions.")
    return 1 if left else 0
