"""Read-only pipeline board helpers.

The pipeline script supplies its existing helpers, so status and cleanup have one
implementation and the board never starts a subprocess per task.
"""
import datetime
import contextlib
import copy
import io
import json
import os
import shlex
import sys

import fstate
import orca_cmd

PLAN_PATH_FILE = "plan-path"
PHASES = ("pending", "implementing", "candidate", "reviewed", "integrated", "qa")


def dispatch_run_lead(a, reg, plan, pipe, h):
    """Print a fresh run-lead handoff into the existing integration checkout."""
    if a.task or a.subplan or a.subtask or a.sha or a.paths or a.placement:
        h.die("--phase run-lead takes no --task/--subplan/--subtask/--sha/--paths/--placement")
    keys = sorted({t["repo"] for t in plan.get("tasks", [])})
    if not keys:
        h.die("run-lead phase: plan has no tasks", 1)
    infos = [h.repo_info(plan, reg, key) for key in keys]
    info = next((i for i in infos if i["worktrees"]), infos[0])
    home = h.worktree_for(info["path"], plan["topic"])[0] if info["worktrees"] else info["path"]
    if not home or not os.path.isdir(home):
        base = info.get("base_sha") or info.get("base") or "main"
        sibling = os.path.join(os.path.dirname(info["path"].rstrip("/\\")), plan["topic"].replace("/", "-"))
        exists = h.git(info["path"], "rev-parse", "--verify", "--quiet", f"refs/heads/{plan['topic']}")[0]
        argv = ["git", "-C", info["path"], "worktree", "add"]
        argv += [sibling, plan["topic"]] if exists else ["--no-track", "-b", plan["topic"], sibling, base]
        h.die(f"run-lead phase: no worktree of {info['path']} has the integration branch {plan['topic']} checked out. "
              f"Create it: {orca_cmd.quote(argv)}", 1)
    r = h.dispatch_route(a, pipe, plan, "lead", "run-lead", "lead", prefer=pipe.get("lead_agent"), explicit=False)
    model = h.session_model(a, r)
    pf = os.path.abspath(plan["_path"])
    prefix = h.pipeline_argv(reg)
    report = prefix + ["report", pf, "--task", "run-lead", "--sha", "<HEAD>", "--body-file", "<file>", "--send"]
    if a.report_to is not None:
        report += ["--to", str(a.report_to).strip().removeprefix("run:").strip()]
    prompt = (f"Run lead for plan {plan['id']} ({plan.get('title', '')}), branch {plan['topic']}, integration checkout {home}.\n"
              "You are the one run lead of this plan; read skills/delivery/references/delivery.md (the run lead's sections) "
              "and docs/pipeline-cli.md.\n"
              f"Poll `{orca_cmd.quote(prefix + ['status', pf, '--brief'])}` and `{orca_cmd.quote(prefix + ['board'])}`.\n"
              "Wait with `scripts/orca-wait.sh --run <your run> --brief`.\n"
              f"Plan file: {pf}.\nReport to the owner run with `{orca_cmd.quote(report)}`.\n")
    if a.resume:
        rec = h.plan_report_summary(plan, "run-lead", state=True)
        prompt += "Last run-lead report:\n" + (json.dumps(rec, indent=2) if rec else "no run-lead report recorded") + "\n"
    prompt = h.with_session_lines(a, prompt, reg)
    place = {"worktree": f"path:{home}", "new": False, "reason": "the integration checkout"}
    if a.runner == "orca":
        # orca_prompt uses the task key for immutable spec files; no plan task is selected here.
        a.task = "run-lead"
        h.emit_lead_handoff(reg, r["agent"], h.orca_prompt(a, prompt, plan), place, plan["topic"], model)
    else:
        h.emit(a, reg, r, prompt, place, f"run-lead {plan['id']}", plan)
    if a.report_to is not None:
        record_owner_run(plan, a.report_to, h)
    return 0


def record_plan_path(plan, h):
    """Record the absolute plan path, without making dispatch fail on a state-dir error."""
    try:
        path = os.path.abspath(plan.get("_path") if isinstance(plan, dict) else str(plan))
        plan_id = plan.get("id") if isinstance(plan, dict) else None
        if not plan_id:
            return
        fstate.write_text(os.path.join(h.verdict_dir(plan), PLAN_PATH_FILE), path + "\n")
    except (OSError, TypeError, ValueError) as exc:
        print(f"factory-pipeline: warning: cannot record plan path: {exc}", file=sys.stderr)


def record_owner_run(plan, value, h):
    """Merge the owner run address into report-to.json, preserving task/run-lead keys."""
    value = str(value or "").strip()
    if value.startswith("run:"):
        value = value[4:].strip()
    if not value:
        raise ValueError("--report-to needs a non-empty Orca run id")
    path = os.path.join(h.verdict_dir(plan), "report-to.json")
    rec = fstate.read_json(path, {})
    if not isinstance(rec, dict):
        rec = {}
    rec["owner"] = value
    fstate.write_json(path, rec, indent=2)


def next_action(out):
    """Return (owner, shortened action), for a status result or one task row.

    Pending lead dispatches, integrator/integration-QA dispatches, integrate,
    integration merges (--no-ff), worker release and process stops belong to the
    run lead. Other task dispatches and dependency merges belong to the task
    lead. Gate belongs to the integrator; BLOCKED waits belong to the owner.
    Unknown commands belong to the run lead. The first task command wins, then
    the first plan command, then a waiting row.
    """
    rows = out.get("tasks", [out])
    row = next((r for r in rows if r.get("next")), None)
    command = row["next"] if row else ((out.get("next") or [None])[0] if "tasks" in out else None)
    if not command:
        if any("BLOCKED" in str(n) for r in rows for n in r.get("notes", [])):
            return "owner", "wait"
        if any(r.get("notes") for r in rows):
            return "task lead", "wait"
        return "-", "none"
    try:
        lexer = shlex.shlex(command, posix=True, punctuation_chars="&")
        lexer.whitespace_split = True
        lexer.commenters = ""
        tokens = list(lexer)
    except ValueError:
        tokens = command.split()
    segments = [[]]
    for token in tokens:
        if token == "&&":
            segments.append([])
        else:
            segments[-1].append(token)
    pipeline = [(segment, i) for segment in segments for i, arg in enumerate(segment)
                if arg.replace("\\", "/").rsplit("/", 1)[-1] == "factory-pipeline.py"]
    if pipeline:
        argv, script = pipeline[-1]
        # --registry may occur before the verb when using the generic defaults.
        i = script + 1
        while i < len(argv) and argv[i].startswith("--registry"):
            i += 1 if "=" in argv[i] else 2
        verb = argv[i] if i < len(argv) else "none"
    else:
        argv = segments[-1]
        program = argv[0].replace("\\", "/").rsplit("/", 1)[-1] if argv else "none"
        if program in ("git", "git.exe"):
            i = 1
            while i < len(argv) and argv[i].startswith("-"):
                i += 2 if argv[i] in ("-C", "-c", "--git-dir", "--work-tree") else 1
            verb = argv[i] if i < len(argv) else "git"
        elif program in ("kill", "taskkill", "Stop-Process"):
            verb = program
        else:
            verb = argv[1] if len(argv) > 1 else program
    def option(flag):
        return argv[argv.index(flag) + 1] if flag in argv and argv.index(flag) + 1 < len(argv) else None
    task, phase = option("--task"), option("--phase")
    if not pipeline and verb == "merge":
        return ("run lead" if "--no-ff" in argv else "task lead"), "merge " + argv[-1]
    # Orca worker-release has two command words before the verb.
    if not pipeline and "worker-release" in argv:
        verb = "worker-release"
    owner = {"dispatch": "task lead", "gate": "integrator", "integrate": "run lead",
             "validate": "run lead", "verdict": "task lead", "report": "task lead", "sync": "task lead",
             "cleanup": "run lead", "branch": "run lead", "worker-release": "run lead",
             "kill": "run lead", "taskkill": "run lead", "Stop-Process": "run lead"}.get(verb, "run lead")
    if phase == "integrate" or (task or "").startswith("integration:") or (phase == "lead" and row and row.get("phase") == "pending"):
        owner = "run lead"
    if task == "run-lead" or phase == "run-lead":
        owner = "run lead"
    if verb == "verdict" and phase == "qa" and (option("--note") or "").startswith("tier XS"):
        owner = "run lead"
    if (task or "").startswith("integration:") and verb in ("verdict", "report"):
        owner = "integrator"
    action = verb
    if task:
        action += f" --task {task}"
    if phase:
        action += f" --phase {phase}"
    return owner, action


def _age(iso):
    if not iso:
        return "-", None
    try:
        dt = datetime.datetime.fromisoformat(str(iso).replace("Z", "+00:00"))
        seconds = max(0, int((datetime.datetime.now(datetime.timezone.utc) - dt).total_seconds()))
    except (TypeError, ValueError):
        return "-", None
    for unit, size in (("d", 86400), ("h", 3600), ("m", 60), ("s", 1)):
        if seconds >= size:
            return f"{seconds // size}{unit}", seconds
    return "0s", seconds


def _records(plan, module):
    root = module.verdict_dir(plan)
    records = []
    try:
        names = os.listdir(root)
    except OSError:
        names = []
    for name in names:
        if not name.endswith(("__lead-report.json", "__report.json")):
            continue
        rec = fstate.read_json(os.path.join(root, name))
        if isinstance(rec, dict) and rec.get("at"):
            records.append(rec)
    return records


def _run_lead(plan, h):
    address = h.report_addresses(plan).get("run_lead")
    if address:
        return address
    rec = fstate.read_json(os.path.join(h.verdict_dir(plan), "run-lead__lead-report.json"), {})
    if isinstance(rec, dict):
        for key in ("run_lead", "orca_run", "run", "run_id", "sender", "from"):
            value = rec.get(key)
            if isinstance(value, str) and value.strip():
                value = value.strip()
                if key not in ("sender", "from") or value.startswith("run:"):
                    return value.removeprefix("run:").strip() or "-"
    return "-"


def _integration(out):
    reports = out.get("integration_reports") or {}
    if not reports:
        return None, "-"
    rec = max(reports.values(), key=lambda r: str(r.get("at") or ""))
    summary = next(iter(str(rec.get("summary") or "").splitlines()), "")[:80]
    line = f"integration {rec.get('state', 'NOT_RUN')} {summary}".strip()
    return rec, line


def _has_run(plan, h):
    """A clean plan is done only after it has a saved report or verdict."""
    try:
        with os.scandir(h.verdict_dir(plan)) as entries:
            return any(entry.is_file() and entry.name.endswith(("__lead-report.json", "__review.json", "__qa.json"))
                       for entry in entries)
    except OSError:
        return False


def board(reg, h, all_plans=False):
    """Scan recorded plans and return JSON-ready rows plus hidden/missing counts."""
    base = os.path.join(fstate.persistent(), "pipeline")
    rows, hidden, skipped = [], 0, 0
    try:
        dirs = sorted(os.listdir(base))
    except OSError:
        dirs = []
    for dirname in dirs:
        if dirname == "_planner":
            continue
        marker = os.path.join(base, dirname, PLAN_PATH_FILE)
        try:
            with open(marker, encoding="utf-8") as fh:
                plan_path = fh.readline().strip()
        except (OSError, UnicodeError):
            continue
        if not plan_path or not os.path.exists(plan_path):
            skipped += 1
            continue
        plan = {}
        errors = io.StringIO()
        try:
            local_reg = copy.deepcopy(reg)  # read_plan may apply a plan's no-worktree markers
            with contextlib.redirect_stderr(errors):
                plan = h.read_plan(plan_path, local_reg)
                plan["_path"] = plan_path
                validation = h.validate(plan, local_reg)
                if validation["errors"]:
                    raise ValueError(validation["errors"][0])
                cleanup = h.cleanup(plan, local_reg, None, after_merge=True)
                if not all_plans and cleanup.get("state") == "CLEAN" and _has_run(plan, h):
                    hidden += 1
                    continue
                out = h.status(plan, local_reg)
                for key in ("_workers", "_slots", "_left"):
                    out.pop(key, None)
        except (Exception, SystemExit) as exc:  # one invalid plan must not break the board
            error = errors.getvalue().strip() or str(exc)
            rows.append({"plan": plan.get("id") or dirname, "path": plan_path, "topic": plan.get("topic"),
                         "run_lead": None, "phases": {}, "next": {"owner": "-", "action": "none", "command": None},
                         "blockers": 0, "integration": None, "newest_report_at": None, "age_seconds": None,
                         "cleanup": None, "valid": False, "error": error.splitlines()[0]})
            continue
        phases = {p: sum(1 for row in out.get("tasks", []) if row.get("phase") == p) for p in PHASES}
        owner, action = next_action(out)
        command = next((r["next"] for r in out.get("tasks", []) if r.get("next")), None) or next(iter(out.get("next") or []), None)
        rec, integration = _integration(out)
        report_records = _records(plan, h)
        newest = max((r.get("at") for r in report_records if r.get("at")), default=None)
        age, age_seconds = _age(newest)
        rows.append({"plan": out.get("plan") or dirname, "path": plan_path, "topic": out.get("topic"),
                     "run_lead": _run_lead(plan, h), "phases": phases,
                     "next": {"owner": owner, "action": action, "command": command}, "blockers": sum(
                         1 for row in out.get("tasks", []) for note in row.get("notes", [])
                         if str(note).startswith("gate blocker:") or " FAIL" in str(note) or "BLOCKED" in str(note)),
                     "integration": rec, "newest_report_at": newest,
                     "age_seconds": age_seconds, "cleanup": cleanup.get("state"), "valid": out.get("valid", True),
                     "error": None})
    return rows, hidden, skipped


def print_board(reg, h, as_json=False, all_plans=False):
    rows, hidden, skipped = board(reg, h, all_plans)
    if skipped:
        print(f"skipped {skipped} plan path(s) no longer on disk", file=sys.stderr)
    if as_json:
        print(json.dumps({"schema": "rpg-factory.pipeline-board/1", "plans": rows, "hidden": hidden,
                          "skipped_paths": skipped}, indent=2))
        return 0
    suffix = f" ({hidden} done hidden; --all shows them)" if hidden else ""
    print(f"Board: {len(rows)} plan(s){suffix}")
    for row in rows:
        if not row.get("valid", True):
            print(f"{row['plan']}  INVALID  {row.get('error', 'invalid plan')}")
            continue
        counts = " ".join(f"{p} {row['phases'][p]}" for p in PHASES if row['phases'][p]) or "none"
        rec = row["integration"]
        integration = ("integration " + str(rec.get("state") or "NOT_RUN") + " " +
                       next(iter(str(rec.get("summary") or "").splitlines()), ""))[:80] if rec else "-"
        print(f"{row['plan']}  run {row['run_lead']}  {counts}  next: {row['next']['owner']}: {row['next']['action']}  "
              f"blockers {row['blockers']}  {integration}  age {_age(row['newest_report_at'])[0]}")
    return 0
