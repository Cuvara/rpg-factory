"""G5 churn firewall cut: per-client Windows Defender Firewall block rules (testlab/docs/G5-CHURN.md
"Firewall cut", pre-registration section 5).

One cut is two rules scoped to one player copy's program path, `g5unity-<cell_id>-p<i+1>-out` and `-in`
(`New-NetFirewallRule -Direction Outbound|Inbound -Action Block -Profile Any`, all protocols and ports),
created by one PowerShell call so the block is in place when that call returns.
Removal always names one rule by its exact `-DisplayName`: a name is validated against `^[a-z0-9-]+$`
before it reaches PowerShell, so no wildcard character can ever be part of a removal. Listing filters by
an ordinal `StartsWith` prefix, never by a wildcard either.

Nothing here names a process: no kill, no lookup by image name, no port, adapter or route change.

Every action is one line in `<log_dir>/rules.ndjson` (the watchdog writes `<log_dir>/watchdog.ndjson`),
with the program path scrubbed of the user name. `DryRunBackend` keeps the rule table in memory and
appends every script to `<log_dir>/commands.ps1`; `PowerShellBackend` runs the scripts for real (elevated,
a human gate).

Watchdog: `python -m lab.firewall watchdog --cell-id <id> --deadline-epoch <epoch> --log-dir <dir>`,
started detached after the preflight; at the deadline it removes every `g5unity-<cell_id>-` rule by exact
name, also after a harness crash. After a clean end-of-cell sweep the harness stops it through the process
handle it started (its own PID, never a process name).
"""

from __future__ import annotations

import argparse
import datetime as dt
import json
import math
import os
import re
import subprocess
import sys
import threading
import time
from pathlib import Path
from typing import Callable

PREFIX = "g5unity-"
NAME_RE = re.compile(r"^[a-z0-9-]+$")
DIRECTIONS = (("out", "Outbound"), ("in", "Inbound"))
LOG_FIELDS = ("event", "name", "direction", "client", "program", "utc", "epoch", "ok", "error", "elapsed_s")
RULES_LOG = "rules.ndjson"
WATCHDOG_LOG = "watchdog.ndjson"
COMMANDS_LOG = "commands.ps1"
PS_TIMEOUT_S = 60.0
CREATED_TAG = "created="
WATCHDOG_LIST_TRIES = 3
WATCHDOG_LIST_RETRY_S = 2.0
WATCHDOG_STOP_WAIT_S = 5.0
TESTLAB_ROOT = Path(__file__).resolve().parents[1]

# PowerShell treats the four Unicode single quotes like the ASCII one, inside single-quoted strings too.
_PS_QUOTES = "'\u2018\u2019\u201a\u201b"
_Q = r"'((?:[^'\u2018-\u201b]|['\u2018-\u201b]{2})*)'"
_USER_DIR = re.compile(r"(?i)((?:^|[\\/])users[\\/])([^\\/]+)")


class FirewallError(Exception):
    """A name, cell id or program path that must never reach PowerShell, or a listing that failed."""


# ---- names, quoting, scrubbing


def check_cell_id(cell_id) -> str:
    if not isinstance(cell_id, str) or not NAME_RE.fullmatch(cell_id):
        raise FirewallError(f"cell id {cell_id!r} does not match ^[a-z0-9-]+$")
    return cell_id


def check_rule_name(name) -> str:
    """A rule name this module may create or remove: `^[a-z0-9-]+$` (so no wildcard) and the g5unity- prefix."""
    if not isinstance(name, str) or not NAME_RE.fullmatch(name) or not name.startswith(PREFIX):
        raise FirewallError(f"rule name {name!r} is not a g5unity- name matching ^[a-z0-9-]+$")
    return name


def rule_names(cell_id: str, client_index: int) -> tuple[str, str]:
    """(out_name, in_name) of client `client_index` (0-based) in cell `cell_id`."""
    check_cell_id(cell_id)
    if isinstance(client_index, bool) or not isinstance(client_index, int) or client_index < 0:
        raise FirewallError(f"client index {client_index!r} is not a non-negative int")
    base = f"{PREFIX}{cell_id}-p{client_index + 1}"
    return check_rule_name(f"{base}-out"), check_rule_name(f"{base}-in")


def ps_quote(text: str) -> str:
    """`text` as a PowerShell single-quoted literal (every single-quote character doubled)."""
    return "'" + "".join(c * 2 if c in _PS_QUOTES else c for c in text) + "'"


def ps_unquote(literal: str) -> str:
    """Inverse of ps_quote for the body between the outer quotes."""
    return re.sub(r"(['\u2018-\u201b])\1", r"\1", literal)


def check_program(program) -> str:
    text = str(program) if isinstance(program, (str, os.PathLike)) else None
    if not text or any(ord(c) < 32 for c in text) or '"' in text:
        raise FirewallError(f"program path {program!r} is empty or holds a control character or a double quote")
    return text


def scrub_program(path) -> str:
    """`path` (or any text) with the user name of every `...\\Users\\<name>\\` segment replaced by `<user>`."""
    return _USER_DIR.sub(lambda m: m.group(1) + "<user>", str(path))


# ---- the scripts this module emits (DryRunBackend parses exactly these)

_STOP = "$ErrorActionPreference = 'Stop'; "


def _create_stmt(name: str, program: str, direction: str) -> str:
    check_rule_name(name)
    if direction not in ("Outbound", "Inbound"):
        raise FirewallError(f"direction {direction!r}")
    return (f"New-NetFirewallRule -DisplayName {ps_quote(name)} -Program {ps_quote(check_program(program))} "
            f"-Direction {direction} -Action Block -Profile Any | Out-Null; {ps_quote(CREATED_TAG + name)}")


def create_script(name: str, program: str, direction: str) -> str:
    """One rule; prints `created=<name>` once it exists."""
    return _STOP + _create_stmt(name, program, direction)


def cut_script(names, program: str) -> str:
    """Both rules of one cut in one PowerShell call: outbound first, then inbound. Each prints `created=<name>`
    once it exists; with `$ErrorActionPreference = 'Stop'` the first failure ends the script with a non-zero exit,
    so the printed names are exactly the rules that exist."""
    if len(names) != len(DIRECTIONS):
        raise FirewallError(f"a cut needs {len(DIRECTIONS)} rule names, got {names!r}")
    return _STOP + "; ".join(_create_stmt(n, program, d) for n, (_, d) in zip(names, DIRECTIONS))


def created_names(out: str) -> list[str]:
    """The `created=<name>` lines of a create or cut script's output, in order."""
    seen = []
    for line in (out or "").splitlines():
        line = line.strip()
        if line.startswith(CREATED_TAG):
            name = line[len(CREATED_TAG):]
            if NAME_RE.fullmatch(name) and name not in seen:
                seen.append(name)
    return seen


def remove_script(name: str) -> str:
    return f"{_STOP}Remove-NetFirewallRule -DisplayName {ps_quote(check_rule_name(name))}"


def list_script(prefix: str) -> str:
    if not isinstance(prefix, str) or not prefix.startswith(PREFIX) or not NAME_RE.fullmatch(prefix):
        raise FirewallError(f"list prefix {prefix!r} is not a g5unity- prefix matching ^[a-z0-9-]+$")
    return (f"{_STOP}Get-NetFirewallRule | Where-Object {{ ([string]$_.DisplayName).StartsWith({ps_quote(prefix)}, "
            f"[System.StringComparison]::Ordinal) }} | ForEach-Object {{ $_.DisplayName }}")


ELEVATED_SCRIPT = ("([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent())"
                   ".IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)")
PROBE_SCRIPT = (f"{_STOP}Get-Command New-NetFirewallRule | Out-Null; "
                "'service=' + (Get-Service -Name MpsSvc).Status; "
                "'disabled=' + ((Get-NetFirewallProfile | Where-Object { [string]$_.Enabled -eq 'False' } | "
                "ForEach-Object { $_.Name }) -join ',')")


# ---- backends


class PowerShellBackend:
    """Runs a script with `powershell -NoProfile -NonInteractive -Command`. The scripts hold no double quote
    (program paths cannot), so the Windows command-line quoting of the one argument is lossless."""

    dry_run = False

    def __init__(self, *, exe: str = "powershell", timeout_s: float = PS_TIMEOUT_S, runner=subprocess.run):
        self.exe = exe
        self.timeout_s = timeout_s
        self._runner = runner

    def argv(self, script: str) -> list[str]:
        if '"' in script:
            raise FirewallError("a firewall script must not hold a double quote")
        return [self.exe, "-NoProfile", "-NonInteractive", "-Command", script]

    def run(self, script: str) -> tuple[int, str, str]:
        argv = self.argv(script)
        try:
            p = self._runner(argv, capture_output=True, text=True, encoding="utf-8", errors="replace",
                             timeout=self.timeout_s, stdin=subprocess.DEVNULL)
        except FileNotFoundError as e:
            return 127, "", f"{self.exe} not found: {e}"
        except subprocess.TimeoutExpired:
            return 124, "", f"{self.exe} timed out after {self.timeout_s} s"
        except OSError as e:
            return 126, "", f"{self.exe} failed to start: {e}"
        return p.returncode, p.stdout or "", p.stderr or ""


class DryRunBackend:
    """In-memory rule table that understands the scripts this module emits; every script is appended
    (user name scrubbed) to `<log_dir>/commands.ps1`. `fail_create` / `fail_remove` name rules whose
    create / remove fails; `fail_list` makes listings fail."""

    dry_run = True

    def __init__(self, log_dir, *, elevated: bool = True, service: str = "Running", disabled_profiles=(),
                 rules=None, fail_create=(), fail_remove=(), fail_list: bool = False):
        self.log_dir = Path(log_dir)
        self.elevated = elevated
        self.service = service
        self.disabled_profiles = list(disabled_profiles)
        self.rules: dict[str, dict] = {}
        for name in (rules or ()):
            self.rules[name] = dict(rules[name]) if isinstance(rules, dict) else {"direction": None, "program": None}
        self.fail_create = set(fail_create)
        self.fail_remove = set(fail_remove)
        self.fail_list = fail_list
        self.scripts: list[str] = []
        self._lock = threading.Lock()

    def _log(self, script: str) -> None:
        self.log_dir.mkdir(parents=True, exist_ok=True)
        with open(self.log_dir / COMMANDS_LOG, "a", encoding="utf-8", newline="\n") as fh:
            fh.write(scrub_program(script) + "\n")

    def run(self, script: str) -> tuple[int, str, str]:
        with self._lock:
            self.scripts.append(script)
            self._log(script)
            return self._run(script)

    def _run(self, script: str) -> tuple[int, str, str]:
        if script == ELEVATED_SCRIPT:
            return 0, ("True" if self.elevated else "False") + "\n", ""
        if script == PROBE_SCRIPT:
            return 0, f"service={self.service}\ndisabled={','.join(self.disabled_profiles)}\n", ""
        if script.startswith(_STOP + "New-NetFirewallRule "):
            stmts, pos = [], len(_STOP)
            while pos < len(script):
                m = _CREATE_STMT.match(script, pos)
                if not m or ps_unquote(m.group(4)) != CREATED_TAG + ps_unquote(m.group(1)):
                    return 1, "", "dry-run: unrecognised script"
                stmts.append((ps_unquote(m.group(1)), ps_unquote(m.group(2)), m.group(3)))
                pos = m.end()
                if pos < len(script):
                    if not script.startswith("; ", pos):
                        return 1, "", "dry-run: unrecognised script"
                    pos += 2
            out = ""
            for name, program, direction in stmts:
                if name in self.fail_create:
                    return 1, out, f"dry-run: New-NetFirewallRule failed for {name}"
                self.rules[name] = {"direction": direction, "program": program}
                out += CREATED_TAG + name + "\n"
            return 0, out, ""
        m = re.fullmatch(re.escape(_STOP) + rf"Remove-NetFirewallRule -DisplayName {_Q}", script)
        if m:
            name = ps_unquote(m.group(1))
            if not NAME_RE.fullmatch(name):
                return 1, "", f"dry-run: refused removal by a non-exact name {name!r}"
            if name in self.fail_remove:
                return 1, "", f"dry-run: Remove-NetFirewallRule failed for {name}"
            if name not in self.rules:
                return 1, "", f"No MSFT_NetFirewallRule objects found with property 'DisplayName' equal to '{name}'."
            del self.rules[name]
            return 0, "", ""
        m = re.fullmatch(re.escape(_STOP) + r"Get-NetFirewallRule \| Where-Object \{ \(\[string\]\$_\.DisplayName\)"
                         rf"\.StartsWith\({_Q}, \[System\.StringComparison\]::Ordinal\) \}} \| "
                         r"ForEach-Object \{ \$_\.DisplayName \}", script)
        if m:
            if self.fail_list:
                return 1, "", "dry-run: Get-NetFirewallRule failed"
            prefix = ps_unquote(m.group(1))
            return 0, "".join(n + "\n" for n in sorted(self.rules) if n.startswith(prefix)), ""
        return 1, "", "dry-run: unrecognised script"


_CREATE_STMT = re.compile(rf"New-NetFirewallRule -DisplayName {_Q} -Program {_Q} "
                          rf"-Direction (Outbound|Inbound) -Action Block -Profile Any \| Out-Null; {_Q}")


# ---- the firewall of one cell


def _utc(epoch: float) -> str:
    return dt.datetime.fromtimestamp(epoch, dt.timezone.utc).isoformat(timespec="milliseconds").replace("+00:00", "Z")


def _err(rc: int, out: str, err: str) -> str:
    text = (err or "").strip() or (out or "").strip() or f"exit {rc}"
    return scrub_program(text)[:500]


class Firewall:
    """Rules of one cell. `clock` gives the epoch of every log line; `mono` (monotonic) measures `elapsed_s`,
    because this host's wall clock runs 10-17% fast (testlab/lab/util.py `mono`)."""

    def __init__(self, cell_id: str, log_dir, backend, *, clock: Callable[[], float] = time.time,
                 mono: Callable[[], float] = time.monotonic, log_name: str = RULES_LOG):
        self.cell_id = check_cell_id(cell_id)
        self.prefix = f"{PREFIX}{cell_id}-"
        self.log_dir = Path(log_dir)
        self.backend = backend
        self.clock = clock
        self.mono = mono
        self.log_path = self.log_dir / log_name
        self._lock = threading.Lock()
        # client index -> {"program": str, "rules": {name: created mono}}
        self._active: dict[int, dict] = {}
        # rule name -> created mono, for every rule this instance created and has not removed
        self._created: dict[str, float] = {}
        # the watchdog process this instance started (start_watchdog), stopped by stop_watchdog
        self._watchdog = None

    # ---- log

    def log(self, event: str, **fields) -> dict:
        epoch = self.clock()
        row = {k: None for k in LOG_FIELDS}
        row.update({"event": event, "utc": _utc(epoch), "epoch": epoch})
        row.update(fields)
        if row.get("program") is not None:
            row["program"] = scrub_program(row["program"])
        if isinstance(row.get("error"), str):
            row["error"] = scrub_program(row["error"])
        with self._lock:
            self.log_dir.mkdir(parents=True, exist_ok=True)
            with open(self.log_path, "a", encoding="utf-8", newline="\n") as fh:
                fh.write(json.dumps(row, sort_keys=False) + "\n")
        return row

    # ---- host state

    def is_elevated(self) -> bool:
        rc, out, _ = self.backend.run(ELEVATED_SCRIPT)
        return rc == 0 and out.strip() == "True"

    def probe(self) -> dict:
        """Firewall service state and disabled profiles; `available` when the service runs."""
        rc, out, err = self.backend.run(PROBE_SCRIPT)
        info = {"available": False, "service": None, "disabled_profiles": [], "error": None}
        if rc != 0:
            info["error"] = _err(rc, out, err)
            return info
        for line in out.splitlines():
            key, _, value = line.strip().partition("=")
            if key == "service":
                info["service"] = value
            elif key == "disabled":
                info["disabled_profiles"] = [p for p in value.split(",") if p]
        info["available"] = info["service"] == "Running"
        if not info["available"]:
            info["error"] = f"Windows Firewall service MpsSvc is {info['service']!r}, not Running"
        return info

    def preflight(self) -> dict:
        """ok only when elevated, the Windows Firewall runs with every profile enabled and no g5unity- rule exists.
        A block rule in a disabled profile does nothing: the cell would run and end INVALID on cut_silence."""
        elevated = self.is_elevated()
        fw = self.probe()
        errors = []
        if not elevated:
            errors.append("not elevated: the owner opens the elevated shell (human gate)")
        if not fw["available"]:
            errors.append(fw["error"] or "Windows Firewall not available")
        if fw["disabled_profiles"]:
            errors.append(f"firewall profile(s) disabled: {', '.join(fw['disabled_profiles'])}; a block rule does "
                          "nothing there (the owner enables every profile)")
        try:
            existing = self._list(PREFIX)
        except FirewallError as e:
            existing = None
            errors.append(str(e))
        if existing:
            errors.append(f"{len(existing)} g5unity- rule(s) already exist: {', '.join(existing)}")
        ok = not errors
        rec = {"ok": ok, "elevated": elevated, "available": fw["available"], "service": fw["service"],
               "disabled_profiles": fw["disabled_profiles"], "existing": existing,
               "error": "; ".join(errors) or None}
        self.log("preflight", ok=ok, error=rec["error"], names=existing, elevated=elevated,
                 available=fw["available"], disabled_profiles=fw["disabled_profiles"])
        return rec

    # ---- rules

    def _list(self, prefix: str) -> list[str]:
        rc, out, err = self.backend.run(list_script(prefix))
        if rc != 0:
            raise FirewallError(f"listing {prefix} rules failed: {_err(rc, out, err)}")
        seen: list[str] = []
        for line in out.splitlines():
            name = line.strip()
            if name and name.startswith(prefix) and name not in seen:
                seen.append(name)
        return sorted(seen)

    def remaining(self, prefix: str | None = None) -> list[str]:
        """Every rule whose display name starts with `prefix` (default: every g5unity- rule). Raises
        FirewallError when the listing fails (an empty answer must mean zero rules)."""
        prefix = PREFIX if prefix is None else prefix
        try:
            names = self._list(prefix)
        except FirewallError as e:
            self.log("list", ok=False, error=str(e), names=None, prefix=prefix)
            raise
        self.log("list", ok=True, names=names, prefix=prefix)
        return names

    def _remove(self, name: str, *, client=None, program=None) -> dict:
        check_rule_name(name)
        rc, out, err = self.backend.run(remove_script(name))
        ok = rc == 0
        created = self._created.get(name)
        elapsed = round(self.mono() - created, 3) if created is not None else None
        error = None if ok else _err(rc, out, err)
        if ok:
            self._created.pop(name, None)
        direction = "out" if name.endswith("-out") else "in" if name.endswith("-in") else None
        self.log("remove", name=name, direction=direction, client=client, program=program, ok=ok, error=error,
                 elapsed_s=elapsed)
        return {"name": name, "ok": ok, "error": error, "elapsed_s": elapsed}

    def cut(self, client_index: int, program) -> dict:
        """Block client `client_index`'s program in both directions, both rules in one PowerShell call. If the
        second rule fails the first is removed again (rolled back) and the cut is recorded as failed. `created`
        names every rule the call created (also the rolled-back ones); `done_epoch` is when the call returned."""
        names = rule_names(self.cell_id, client_index)
        program = check_program(program)
        rec = {"client": client_index, "ok": False, "rules": [], "error": None, "rolled_back": False,
               "epoch": self.clock()}
        rec["utc"] = _utc(rec["epoch"])
        if client_index in self._active:
            rec["error"] = f"client {client_index} is already cut"
            return rec
        rc, out, err = self.backend.run(cut_script(names, program))
        # On success the block is in place from here: both rules exist once this one call has returned.
        done = self.mono()
        printed = created_names(out)
        made = [n for n in names if n in printed]
        if rc == 0 and len(made) < len(names):
            rc, err = 1, f"the cut script exited 0 but reported only {made}"
        error = None if rc == 0 else _err(rc, out, err)
        for name, (short, _) in zip(names, DIRECTIONS):
            if name in made:
                self._created[name] = done
                self.log("create", name=name, direction=short, client=client_index, program=program, ok=True)
            elif error is not None:
                self.log("create", name=name, direction=short, client=client_index, program=program, ok=False,
                         error=error)
                rec["error"] = f"{name}: {error}"
                break
        rec["created"] = list(made)
        rec["done_epoch"] = self.clock()
        if rc == 0:
            self._active[client_index] = {"program": program, "rules": list(made)}
            rec.update(ok=True, rules=made)
            return rec
        if rec["error"] is None:
            rec["error"] = error
        kept = []
        for name in made:
            r = self._remove(name, client=client_index, program=program)
            if not r["ok"]:
                kept.append(name)
                rec["error"] += f"; rollback of {name} failed: {r['error']}"
        rec["rolled_back"] = bool(made) and not kept
        rec["rules"] = kept
        if kept:
            # The sweep at the end of the cell (and the watchdog) still removes it.
            self._active[client_index] = {"program": program, "rules": kept}
        return rec

    def restore(self, client_index: int) -> dict:
        """Remove client `client_index`'s rules, each by its exact name. `elapsed_s` is the longest rule life."""
        rec = {"client": client_index, "ok": False, "rules": [], "elapsed_s": None, "error": None,
               "epoch": self.clock()}
        rec["utc"] = _utc(rec["epoch"])
        active = self._active.get(client_index)
        if active is None:
            rec["error"] = f"client {client_index} is not cut"
            return rec
        errors, kept, elapsed = [], [], []
        for name in active["rules"]:
            r = self._remove(name, client=client_index, program=active["program"])
            if r["ok"]:
                rec["rules"].append(name)
            else:
                kept.append(name)
                errors.append(f"{name}: {r['error']}")
            if r["elapsed_s"] is not None:
                elapsed.append(r["elapsed_s"])
        rec["elapsed_s"] = max(elapsed) if elapsed else None
        if kept:
            active["rules"] = kept
            rec["error"] = "; ".join(errors)
        else:
            del self._active[client_index]
            rec["ok"] = True
        return rec

    def sweep(self, names=None) -> list[dict]:
        """Remove every `g5unity-<cell_id>-` rule, one exact name at a time. When the listing fails, the
        rules this instance created are removed instead. `names` (already listed) skips the listing."""
        if names is None:
            try:
                names = self.remaining(self.prefix)
            except FirewallError:
                names = sorted(self._created)
        records = []
        for name in names:
            client = next((c for c, a in self._active.items() if name in a["rules"]), None)
            program = self._active[client]["program"] if client is not None else None
            records.append(self._remove(name, client=client, program=program))
        for client in list(self._active):
            left = [n for n in self._active[client]["rules"] if n in self._created]
            if left:
                self._active[client]["rules"] = left
            else:
                del self._active[client]
        return records

    # ---- watchdog

    def watchdog_argv(self, deadline_epoch: float, *, python: str | None = None) -> list[str]:
        return [python or sys.executable, "-B", "-m", "lab.firewall", "watchdog", "--cell-id", self.cell_id,
                "--deadline-epoch", repr(float(deadline_epoch)), "--log-dir", str(self.log_dir)]

    def start_watchdog(self, deadline_epoch: float, *, popen=None) -> dict:
        """Start the detached watchdog process (DryRunBackend: only record it)."""
        deadline_epoch = _check_deadline(deadline_epoch)
        argv = self.watchdog_argv(deadline_epoch)
        rec = {"deadline_epoch": deadline_epoch, "deadline_utc": _utc(deadline_epoch),
               "argv": [scrub_program(a) for a in argv], "pid": None, "started": False,
               "dry_run": bool(getattr(self.backend, "dry_run", False)), "error": None}
        if not rec["dry_run"]:
            popen = popen or subprocess.Popen
            try:
                if os.name == "nt":
                    flags = subprocess.DETACHED_PROCESS | subprocess.CREATE_NEW_PROCESS_GROUP  # type: ignore[attr-defined]
                    proc = popen(argv, cwd=str(TESTLAB_ROOT), stdin=subprocess.DEVNULL,
                                 stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL,
                                 creationflags=flags, close_fds=True)
                else:
                    proc = popen(argv, cwd=str(TESTLAB_ROOT), stdin=subprocess.DEVNULL,
                                 stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL,
                                 start_new_session=True, close_fds=True)
                self._watchdog = proc
                rec.update(pid=proc.pid, started=True)
            except OSError as e:
                rec["error"] = f"watchdog did not start: {e}"
        self.log("watchdog", ok=rec["dry_run"] or rec["started"], error=rec["error"], phase="start",
                 deadline_epoch=deadline_epoch, pid=rec["pid"], dry_run=rec["dry_run"])
        return rec

    def stop_watchdog(self, *, wait_s: float = WATCHDOG_STOP_WAIT_S) -> dict:
        """Stop the watchdog this instance started, through its own process handle (the recorded PID, never a
        process name). Call it only after a clean end-of-cell sweep: otherwise the watchdog is the safety net.
        `stopped` is true when the process is gone; one that already exited counts as stopped."""
        proc = self._watchdog
        rec = {"pid": None if proc is None else proc.pid, "stopped": False, "already_exited": False, "error": None,
               "dry_run": bool(getattr(self.backend, "dry_run", False))}
        if proc is None:
            rec["error"] = None if rec["dry_run"] else "no watchdog process was started by this harness"
        else:
            try:
                if proc.poll() is not None:
                    rec["already_exited"] = True
                else:
                    proc.terminate()
                    proc.wait(timeout=wait_s)
                rec["stopped"] = True
                self._watchdog = None
            except subprocess.TimeoutExpired:
                rec["error"] = f"watchdog pid {proc.pid} still runs {wait_s} s after terminate"
            except OSError as e:
                rec["error"] = f"watchdog pid {proc.pid} could not be stopped: {e}"
        self.log("watchdog", ok=rec["stopped"] or (proc is None and rec["dry_run"]), error=rec["error"],
                 phase="stopped", pid=rec["pid"], dry_run=rec["dry_run"])
        return rec


def _check_deadline(deadline_epoch) -> float:
    try:
        value = float(deadline_epoch)
    except (TypeError, ValueError):
        raise FirewallError(f"deadline {deadline_epoch!r} is not a number") from None
    if not math.isfinite(value) or value <= 0:
        raise FirewallError(f"deadline {deadline_epoch!r} is not a finite epoch")
    return value


def watchdog(cell_id: str, deadline_epoch: float, log_dir, backend, *, clock: Callable[[], float] = time.time,
             mono: Callable[[], float] = time.monotonic, sleep: Callable[[float], None] = time.sleep,
             poll_s: float = 5.0, list_tries: int = WATCHDOG_LIST_TRIES,
             list_retry_s: float = WATCHDOG_LIST_RETRY_S) -> dict:
    """Wait until `deadline_epoch`, then list every `g5unity-<cell_id>-` rule and remove each by exact name. Logs
    to `<log_dir>/watchdog.ndjson`. The listing is tried `list_tries` times, `list_retry_s` apart: this process
    created no rule, so a listing that keeps failing leaves the rules unknown and the result is `ok: false`."""
    deadline_epoch = _check_deadline(deadline_epoch)
    fw = Firewall(cell_id, log_dir, backend, clock=clock, mono=mono, log_name=WATCHDOG_LOG)
    fw.log("watchdog", ok=True, phase="armed", deadline_epoch=deadline_epoch, pid=os.getpid())
    while True:
        now = clock()
        if now >= deadline_epoch:
            break
        sleep(max(0.0, min(poll_s, deadline_epoch - now)))
    fired = clock()
    names, list_error = None, None
    for attempt in range(max(1, int(list_tries))):
        if attempt:
            sleep(list_retry_s)
        try:
            names = fw.remaining(fw.prefix)
            break
        except FirewallError as e:
            list_error = str(e)
    records = [] if names is None else fw.sweep(names)
    failed = [r["name"] for r in records if not r["ok"]]
    errors = []
    if names is None:
        errors.append(f"listing failed {max(1, int(list_tries))} time(s), rules unknown: {list_error}")
    if failed:
        errors.append(f"removal failed: {', '.join(failed)}")
    result = {"cell_id": cell_id, "deadline_epoch": deadline_epoch, "fired_epoch": fired,
              "listed": names is not None, "removed": [r["name"] for r in records if r["ok"]], "failed": failed,
              "ok": not errors, "error": "; ".join(errors) or None}
    fw.log("watchdog", ok=result["ok"], phase="fired", error=result["error"], deadline_epoch=deadline_epoch,
           names=result["removed"])
    return result


def main(argv: list[str] | None = None) -> int:
    ap = argparse.ArgumentParser(prog="python -m lab.firewall", description=__doc__.splitlines()[0])
    sub = ap.add_subparsers(dest="command", required=True)
    wd = sub.add_parser("watchdog", help="remove the cell's g5unity- rules at the deadline")
    wd.add_argument("--cell-id", required=True)
    wd.add_argument("--deadline-epoch", required=True, type=float)
    wd.add_argument("--log-dir", required=True)
    wd.add_argument("--poll-s", type=float, default=5.0)
    wd.add_argument("--dry-run", action="store_true", help="use an empty in-memory rule table")
    args = ap.parse_args(argv)
    log_dir = Path(args.log_dir)
    backend = DryRunBackend(log_dir) if args.dry_run else PowerShellBackend()
    try:
        result = watchdog(args.cell_id, args.deadline_epoch, log_dir, backend, poll_s=args.poll_s)
    except FirewallError as e:
        print(f"lab.firewall watchdog: {e}", file=sys.stderr)
        return 2
    return 0 if result["ok"] else 1


if __name__ == "__main__":
    sys.exit(main())
