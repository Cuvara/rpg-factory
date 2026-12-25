"""One scenario run, end to end: preflight, isolated stack, players, shared start, server probe,
disruptions, bots, collection, analysis, report, cleanup. Every run gets a fresh directory named
by its run id, so no artifact of an earlier run can be read as this run's evidence.
"""

from __future__ import annotations

import hashlib
import ipaddress
import json
import platform
import re
import shlex
import subprocess
import threading
import time
import traceback
from datetime import datetime, timezone
from pathlib import Path

from . import analyze, churn, clients, firewall, hostguard, native, netem, provenance, rawprobe, remote, report, scenarios, soakinputs, stack, util
from .config import LabConfig
from .probe import ServerProbe

# Disruption kinds the churn driver owns (lab/churn.py ChurnDriver, testlab/docs/G5-CHURN.md "Driver and evidence");
# _disrupt never handles them, so a drop has exactly one record of each kind.
CHURN_KINDS = ("firewall_cut", "leave_relaunch")
# The watchdog removes the cell's rules this long after the scenario should have ended (G5-CHURN.md "Firewall cut").
WATCHDOG_TAIL_S = 120.0
# The watchdog's deadline is a wall-clock epoch, but the run is timed on the monotonic clock, and this host's wall
# clock runs up to 17 % fast against it (lab/util.py `mono`, rpg-mmo-server#153). The planned run length is scaled by
# this factor (above 1.17) so the watchdog cannot fire inside the last cut of a U1 or U3 cell.
WATCHDOG_CLOCK_MARGIN = 1.25
# The runner loop's period; the dry run steps its virtual clock by the same amount.
LOOP_S = 0.2


def _git(repo: Path, *args) -> str | None:
    try:
        return subprocess.run(["git", "-C", str(repo), *args], capture_output=True, text=True, timeout=30).stdout.strip() or None
    except (OSError, subprocess.SubprocessError):
        return None


def _host_load() -> dict | None:
    """Host CPU load and free memory when the run starts (Windows), so environment noise is on record."""
    if not util.IS_WINDOWS:
        return None
    cmd = ["powershell", "-NoProfile", "-Command",
           "$c=(Get-CimInstance Win32_Processor | Measure-Object -Property LoadPercentage -Average).Average;"
           "$m=(Get-CimInstance Win32_OperatingSystem).FreePhysicalMemory; Write-Output \"$c $m\""]
    try:
        out = subprocess.run(cmd, capture_output=True, text=True, timeout=30).stdout.split()
        return {"cpu_load_pct": float(out[0]), "free_mem_mb": round(float(out[1]) / 1024)}
    except (OSError, subprocess.SubprocessError, ValueError, IndexError):
        return None


def _server_repo(cfg: LabConfig) -> dict:
    """The server checkout the run is graded against. Local: `server_repo` on this PC. External: the checkout on the
    stack host (the one whose stack.sh runs the scratch stack), read over SSH; this PC's `server_repo` is not what runs."""
    if not cfg.external:
        return {"path": str(cfg.server_repo), "head": _git(cfg.server_repo, "rev-parse", "HEAD"),
                "branch": _git(cfg.server_repo, "rev-parse", "--abbrev-ref", "HEAD"),
                "dirty": bool(_git(cfg.server_repo, "status", "--porcelain"))}
    base = f"git -C {shlex.quote(cfg.stack_remote_dir)}"
    head = branch = dirty = None
    try:
        head = stack.server_head(cfg)
        res = remote.shell(cfg, f"{base} rev-parse --abbrev-ref HEAD", timeout=30)
        branch = res.stdout.strip() or None if res.returncode == 0 else None
        # The lab-owned scratch copy of backend/deploy (stack.remote_deploy_dir) is not a change of the checkout.
        res = remote.shell(cfg, f"{base} status --porcelain -- . "
                                + shlex.quote(f":(exclude)backend/{stack.SCRATCH_DEPLOY_NAME}"), timeout=60)
        dirty = res.returncode == 0 and bool(res.stdout.strip())
    except remote.RemoteError:
        pass       # the record says "unknown" (None) rather than failing the run before it starts
    return {"path": cfg.stack_remote_dir, "host": "server", "head": head, "branch": branch, "dirty": bool(dirty)}


def attribution(cfg: LabConfig) -> dict:
    """Which host each kind of evidence of a run comes from. "client" is the PC that runs the players (and, in
    local mode, the WSL stack on it); "server" is the stack host of an external stack. The host guard, the host
    load and the players' own files are always the client host."""
    server = "server" if cfg.external else "client"
    return {"mode": "external" if cfg.external else "local",
            "host_guard": "client", "host_load": "client", "players": "client",
            "host_preflight": {"P1-P5, P7": "client", "P6": server},
            "server_stats": server, "server_status": server, "server_metrics": server,
            "redis": server, "snapshot_trace": server, "stack_containers": server}


def stack_uptime(cfg: LabConfig) -> list[dict] | None:
    """Per-container state of the scratch game server and gateway on the stack host, for P6 of an external stack
    (`hostguard.evaluate_stack_uptime`). Each container is the one its compose service resolves to in the scratch
    project (stack.scratch_container_id); both IDs are read with one `docker inspect --format '{{json .}}'` (one JSON object per
    container; a Go template field such as `.State.Health` fails with "map has no entry for key" on Docker 29 for a
    container without a healthcheck, so the fields are read in Python), whose `Name` names the record, and the uptime is computed with the stack host's own clock. A service without a container is a record with
    `found` false (named after the configured container name). None when the host or the containers cannot be read."""
    targets = [(cfg.gameserver_container, stack.GAMESERVER_SERVICE),
               (f"{cfg.container_prefix}gateway", stack.GATEWAY_SERVICE)]
    try:
        ids = [stack.scratch_container_id(cfg, service, action="read its state", missing_ok=True) for _, service in targets]
    except stack.StackError:
        return None
    found = {}
    present = [cid for cid in ids if cid]
    if present:
        command = f"date -u +%s; docker inspect --format '{{{{json .}}}}' {' '.join(present)} 2>/dev/null; true"
        try:
            res = remote.shell(cfg, command, timeout=60)
        except remote.RemoteError:
            return None
        if res.returncode != 0:
            return None
        lines = res.stdout.splitlines()
        try:
            now = float(lines[0])
        except (IndexError, ValueError):
            return None
        for line in lines[1:]:
            try:
                obj = json.loads(line)
            except ValueError:
                continue
            if not isinstance(obj, dict) or not isinstance(obj.get("State"), dict) or not isinstance(obj.get("Id"), str) \
                    or not obj["Id"]:
                continue
            state = obj["State"]
            health = state.get("Health")
            started = _parse_docker_time(str(state.get("StartedAt") or ""))
            restarts = obj.get("RestartCount")
            found[obj["Id"]] = {"name": str(obj.get("Name") or "").lstrip("/"), "found": True, "status": state.get("Status"),
                                "health": (health.get("Status") if isinstance(health, dict) else None) or "none",
                                "restart_count": restarts if isinstance(restarts, int) and not isinstance(restarts, bool) else None,
                                "uptime_s": None if started is None else max(0.0, now - started)}
    return [found.get(cid) or {"name": name, "found": False, "status": None, "health": None,
                               "restart_count": None, "uptime_s": None} for (name, _), cid in zip(targets, ids)]


def _parse_docker_time(text: str) -> float | None:
    """Epoch seconds of a docker timestamp (RFC 3339 UTC with nanoseconds), None when unreadable or unset."""
    match = re.match(r"^(\d{4}-\d\d-\d\dT\d\d:\d\d:\d\d)(\.\d+)?Z$", text.strip())
    if not match or text.startswith("0001-"):
        return None
    return datetime.strptime(match.group(1), "%Y-%m-%dT%H:%M:%S").replace(tzinfo=timezone.utc).timestamp()


def _player_fingerprint(cfg: LabConfig) -> dict:
    exe = cfg.player_exe
    managed = exe.parent / (exe.stem + "_Data") / "Managed"
    testlab = managed / "NDC.TestLab.dll"
    di = managed / "NDC.Scripts.DI.dll"
    info = {"exe": str(exe), "exists": exe.exists(), "testlab_assembly": testlab.exists()}
    for name, p in (("testlab_dll", testlab), ("di_dll", di)):
        if p.exists():
            info[name] = {"sha256": hashlib.sha256(p.read_bytes()).hexdigest()[:16], "mtime": p.stat().st_mtime}
    build_info = exe.parent.parent / "testlab-build.json"
    info["build"] = util.read_json(build_info, default=None)
    return info


PROBE_FIRST_STATUS_WAIT_S = 10.0


def _wait_first_status(probe, timeout_s: float | None = None, poll_s: float = 0.1) -> bool:
    """Waits (bounded, PROBE_FIRST_STATUS_WAIT_S by default) until the probe has recorded at least one /status row.
    Its row carries `_mono` taken before the count rises, so after True that row is at or before the next mark.
    False on a timeout (not fatal)."""
    deadline = time.monotonic() + (PROBE_FIRST_STATUS_WAIT_S if timeout_s is None else timeout_s)
    while probe.counts.get("status", 0) < 1:
        if time.monotonic() >= deadline:
            return False
        time.sleep(poll_s)
    return True


def run(cfg: LabConfig, scenario_name: str, *, overrides: dict | None = None, build_server: bool = False,
        keep_clients: bool = False, run_id: str | None = None, quiet: bool = False,
        require_clean_host: bool = False, allow_agents=(), allow_dispatches=(), expect_player_sha: str | None = None,
        expect_server_sha: str | None = None, client_host_unmanaged: str | None = None,
        client_host_no_anydesk: str | None = None) -> dict:
    if client_host_no_anydesk is not None:
        if not str(client_host_no_anydesk).strip():
            raise ValueError("--client-host-no-anydesk needs a reason")
        client_host_no_anydesk = str(client_host_no_anydesk).strip()
    sc = scenarios.load(scenario_name, overrides)
    # H6: a soak-class run never starts on a default player or server checkout; raises before a run directory exists.
    soak_inputs = soakinputs.check(cfg, sc, expect_player_sha=expect_player_sha, expect_server_sha=expect_server_sha)
    run_id = run_id or util.new_run_id(sc["id"])
    run_dir = cfg.runs_root / "runs" / run_id
    run_dir.mkdir(parents=True, exist_ok=False)
    log_lines: list[str] = []

    def log(msg: str) -> None:
        line = f"[{time.strftime('%H:%M:%S')}] {msg}"
        log_lines.append(line)
        if not quiet:
            print(line, flush=True)
        (run_dir / "orchestrator.log").write_text("\n".join(log_lines) + "\n", encoding="utf-8")

    meta = {
        "schema": "rpg.testlab.run.v1",
        "run_id": run_id,
        "scenario": {"id": sc["id"], "version": sc["version"], "path": sc["_path"]},
        "host": {"platform": platform.platform(), "python": platform.python_version(), "node": platform.node()},
        "repos": {
            "factory": {"path": str(Path(__file__).resolve().parents[2]), "head": _git(Path(__file__).resolve().parents[2], "rev-parse", "HEAD"),
                        "dirty": bool(_git(Path(__file__).resolve().parents[2], "status", "--porcelain"))},
            "server": _server_repo(cfg),
            "client": {"path": str(cfg.client_project), "head": _git(cfg.client_project, "rev-parse", "HEAD"),
                       "branch": _git(cfg.client_project, "rev-parse", "--abbrev-ref", "HEAD"),
                       "dirty": bool(_git(cfg.client_project, "status", "--porcelain"))},
        },
        "player": _player_fingerprint(cfg),
        "soak_inputs": soak_inputs,
        "host_load_at_start": _host_load(),
        # Where the stack ran (no address) and which host each kind of evidence comes from (external stack: the
        # server stats, /status, /metrics, Redis and the snapshot trace come from the stack host).
        "stack_host": remote.describe(cfg),
        "attribution": attribution(cfg),
        # What the player under test was BUILT from (testlab-build.json written by build-client);
        # repos.client above is only the configured project checkout, which may have moved on.
        "config": cfg.as_dict(),
        "started_utc": util.utc_stamp(),
        "clients": {},
        "timeline": [],
        "harness_error": None,
    }
    util.write_json(run_dir / "scenario.json", sc)
    players: list[clients.Player] = []
    probe: ServerProbe | None = None
    guard: hostguard.HostGuard | None = None
    procs_sampler: hostguard.ProcSampler | None = None
    bots_proc = None
    harness_error = None
    interrupted = False
    server_image = None
    server_label = None
    native_log_offset = native.log_offset(cfg) if cfg.native else 0
    raw_threads: list[threading.Thread] = []   # raw-client steps (lab/rawprobe.py) running beside the players
    raw_stop = threading.Event()
    fw: firewall.Firewall | None = None        # G5 churn cut cells: this cell's firewall rules (lab/firewall.py)
    driver: churn.ChurnDriver | None = None    # G5 churn cells: drives every drop of sc["churn_schedule"]
    copies: list[dict] = []                    # player_copies: one program per client (lab/churn.py)

    def mark(event: str, **kw) -> None:
        meta["timeline"].append({"event": event, "mono": util.mono(), **kw})

    try:
        log(f"run {run_id}: scenario {sc['id']} v{sc['version']} - {sc['title']}")
        if not meta["player"]["testlab_assembly"]:
            raise RuntimeError(f"{cfg.player_exe} has no NDC.TestLab.dll: build with testlab.py build-client "
                               "(PlayerBuilder -extraDefines CUVARA_TESTLAB)")
        # A soak that needs a clean host refuses to start on a failed host preflight (P1-P6, lab/hostguard.py);
        # P7, the announced window, is the Lead's runbook step.
        required = bool(sc.get("requires_clean_host") or require_clean_host)
        meta["host_guard"] = {"required": required}
        if client_host_no_anydesk is not None:
            meta["host_guard"]["no_anydesk"] = {"reason": client_host_no_anydesk, "attested": True}
            if not required:
                absence = {**hostguard.anydesk_presence(), "reason": client_host_no_anydesk, "attested": True}
                meta["host_guard"]["anydesk_absence"] = absence
                if absence.get("absent") is not True or any(absence.get(k) for k in ("processes", "services", "paths", "errors")):
                    raise RuntimeError(f"--client-host-no-anydesk refused: AnyDesk found: {absence}")
        if required:
            log("host preflight: sampling the client host (P1-P6)" if not cfg.external else
                "host preflight: sampling the client host (P1-P5) and reading the stack host (P6)")
            external_args = {}
            if client_host_no_anydesk is not None:
                external_args["client_host_no_anydesk"] = client_host_no_anydesk
            if cfg.external or client_host_unmanaged is not None:
                external_args.update({"stack_mode": "external" if cfg.external else "local",
                                 "stack_uptime": (lambda: stack_uptime(cfg)) if cfg.external else None,
                                 "client_host_unmanaged": client_host_unmanaged})
            pf = hostguard.preflight(window_min=float(sc["duration_s"]) / 60.0 + 30.0, allow_agents=allow_agents,
                                     allow_dispatches=allow_dispatches,
                                     include_p7=False, **external_args)
            util.write_json(run_dir / "host" / "preflight.json", pf)
            p3 = next((row for row in pf.get("rows", []) if row.get("id") == "P3"), {})
            meta["host_guard"]["preflight"] = {"ok": pf["ok"], "failed": pf["failed"],
                                                "allow_list": (p3.get("measured") or {}).get("allow_list")}
            if "anydesk_absence" in pf:
                meta["host_guard"]["anydesk_absence"] = pf["anydesk_absence"]
            if pf.get("not_applicable"):
                # Rows that did not apply are never PASS: the ids and the operator's reason stay in the record.
                meta["host_guard"]["preflight"]["not_applicable"] = pf["not_applicable"]
                meta["host_guard"]["preflight"]["attestations"] = [
                    {"id": row["id"], "reason": row.get("reason"), "attested": bool(row.get("attested"))}
                    for row in pf["rows"] if row.get("status") == hostguard.NOT_APPLICABLE]
            for row in pf["rows"]:
                log("host preflight " + hostguard.format_row(row))
            hostguard.enforce(pf)
        for note in clients.clean_orphans(cfg):
            log(note)
        if sc.get("churn") or any(d.get("kind") in CHURN_KINDS for d in sc["disruptions"]):
            # G5 churn family (testlab/docs/G5-CHURN.md): the firewall preflight refuses before the stack or any player
            # starts; the copies are built and verified before the first launch.
            if not sc.get("churn_schedule"):
                raise RuntimeError("a firewall_cut or leave_relaunch disruption needs a churn block (lab/churn.py)")
            meta["churn"] = churn_meta(cfg, sc)
            log(f"churn: cell {meta['churn']['cell']} ({meta['churn']['mechanism']}), record id "
                f"{meta['churn']['cell_record_id']}, {len(sc['churn_schedule'])} drops")
            if meta["churn"]["loopback"]["note"]:
                log("churn: " + meta["churn"]["loopback"]["note"])
            if is_cut_cell(sc):
                fw_dir = run_dir / "firewall"
                backend = _firewall_backend(fw_dir)
                fw = firewall.Firewall(meta["churn"]["firewall_cell_id"], fw_dir, backend)
                pf = fw.preflight()
                if not util.IS_WINDOWS and not getattr(backend, "dry_run", False):
                    pf = {**pf, "ok": False, "error": "; ".join(filter(None, [
                        pf.get("error"), "a cut cell needs the Windows firewall; this host is not Windows"]))}
                meta["churn"]["firewall_preflight"] = pf
                log(f"churn: firewall preflight {'ok' if pf['ok'] else 'REFUSED'}: {pf.get('error') or 'elevated, no g5unity- rule'}")
                if not pf["ok"]:
                    raise RuntimeError(f"firewall preflight refused the cut cell: {pf.get('error')}")
        if sc.get("player_copies"):
            copies = churn.player_copies(cfg.player_exe, cfg.runs_root, int(sc["clients"]))
            meta["player_copies"] = copies
            log(f"player copies: {len(copies)} verified ({sum(c['copied'] for c in copies)} copied) under "
                f"{cfg.runs_root / 'players'}")
        pre = stack.preflight(cfg)
        meta["preflight"] = pre
        for check in pre.get("checks") or []:
            log(f"stack preflight {check['id']} {'ok' if check.get('ok') else 'FAIL'} [{check.get('host', 'client')}]: "
                f"{check.get('detail')}")
        if pre["conflicts"]:
            raise RuntimeError("port conflict: " + "; ".join(pre["conflicts"]))

        guard = (hostguard.HostGuard(run_dir / "host", no_anydesk=client_host_no_anydesk)
                 if client_host_no_anydesk is not None else hostguard.HostGuard(run_dir / "host"))
        try:
            guard.start()
            meta["host_guard"].update(interval_s=guard.interval_s, baseline_pids=guard.baseline_pids,
                                      paths=guard.paths.as_dict())
            mark("guard_started")
        except Exception as exc:     # a run that does not need a clean host still runs, with the gap on record
            meta["host_guard"]["error"] = f"host guard did not start: {type(exc).__name__}: {exc}"
            log("host guard: " + meta["host_guard"]["error"])
            if required:
                raise RuntimeError(meta["host_guard"]["error"])
        # F29: S09-class runs (clean host required) also record the top processes once a second. Evidence
        # only (host_procs, INFO); `proc_sampler: false` in a scenario turns it off.
        if required and sc.get("proc_sampler", True) and guard is not None:
            procs_sampler = hostguard.ProcSampler(run_dir / "host")
            try:
                procs_sampler.start()
                meta["host_guard"]["proc_sampler"] = {"interval_s": procs_sampler.interval_s, "top_n": procs_sampler.top_n}
            except Exception as exc:     # evidence only: a run goes on without it, with the gap on record
                meta["host_guard"]["proc_sampler"] = {"error": f"{type(exc).__name__}: {exc}"}
                log(f"host process sampler: {exc}")
                procs_sampler = None
        stack.check_nakama_module(cfg, build_server)
        env = stack.env_for(sc, cfg)
        stack.check_scenario_supported(cfg, sc)
        if (sc.get("snapshot_trace") and not cfg.native
                and not stack.compose_forwards(cfg, "GAMESERVER_SNAPSHOT_TRACE")):
            raise stack.StackError(f"{cfg.deploy_dir / 'docker-compose.yml'} does not forward GAMESERVER_SNAPSHOT_TRACE "
                                   "to the game server; the snapshot trace (snapshot_trace: true) cannot be recorded")
        log(f"stack: ensuring scratch stack ({len(env)} settings, build={build_server})")
        # A trace must start with this run: a reused server would hold earlier runs' rows.
        meta["stack"] = stack.ensure(cfg, env, build=build_server, log_path=run_dir / "stack-up.log",
                                     force_restart_gameserver=bool(sc["fresh_server"] or sc.get("snapshot_trace")),
                                     trace_estimate=stack.trace_estimate_bytes(sc) if sc.get("snapshot_trace") else None)
        for action in meta["stack"]["actions"]:
            log("stack: " + action)
        if cfg.external:
            # No WSL distro carries this stack: there is no keep-alive to hold.
            meta["wsl_keepalive"] = {"held": False, "error": None, "not_applicable": "external stack"}
        else:
            keep = stack.KEEPALIVE
            meta["wsl_keepalive"] = {"held": bool(keep and keep.held), "error": keep.error if keep else "not started"}
            if not meta["wsl_keepalive"]["held"]:
                log("stack: WSL keep-alive is NOT held; the distro (and the scratch stack) can stop mid-run")
        # A fresh world has no sessions: the scratch Redis outlives runs, and the sessions of a gateway that was
        # stopped under a client stay for SessionTTL (1 h). Without this the S01 `redis` count includes them.
        meta["stale_session_keys_cleared"] = stack.clear_session_keys(cfg)
        if meta["stale_session_keys_cleared"]:
            log(f"stack: removed {meta['stale_session_keys_cleared']} stale session key(s) of earlier runs from the scratch Redis")
        if cfg.native:
            # The "image" of a native server is its binary: the hash of the exe that ran, and the commit it was
            # built from (stamped by lab/native.py from the checkout, the analogue of the image revision label).
            nat = native.provenance(cfg)
            meta["server_runtime"] = nat
            server_image = f"native:{nat['exe_sha256']}" if nat.get("exe_sha256") else None
            server_label = {"supported": True, "revision": nat.get("source_sha")}
            log(f"server runtime: {native.RUNTIME}, {nat.get('kind')} build, exe {str(nat.get('exe_sha256'))[:12]}, "
                f"pid {nat.get('pid')}")
        else:
            server_image = provenance.docker_image_id(cfg)
            server_label = {"supported": stack.supports_git_revision(cfg), "revision": stack.image_revision(cfg)}
        mark("stack_ready")

        if any(d.get("kind") == "netem" for d in sc["disruptions"]):
            # tc/nsenter/sudo reachable and the namespace the container's own, before a player starts.
            try:
                meta["netem_preflight"] = netem.Shaper(cfg).preflight()
            except netem.NetemError as exc:
                raise RuntimeError(f"netem preflight: {exc}")
            log(f"netem: preflight ok {meta['netem_preflight']}")

        probe = ServerProbe(cfg, run_dir / "server", entity_hz=float(sc["server_sample_hz"]))
        probe.scrape_metrics("start")
        mark("metrics_start")
        probe.start()
        # The combat check's attack_kills baseline is the last /status row sampled before this mark, so the probe must
        # have recorded one before the first client launches (bounded wait; a timeout makes the check INCONCLUSIVE).
        if not _wait_first_status(probe):
            log(f"probe: no /status row recorded within {PROBE_FIRST_STATUS_WAIT_S:.0f}s; the combat check cannot find "
                "a baseline before the first client launch and will be INCONCLUSIVE")
        mark("clients_launching")
        if fw is not None:
            # Removes every rule of this cell at the deadline, also when this process dies.
            inputs = watchdog_deadline(sc, time.time())
            wd = fw.start_watchdog(inputs["deadline_epoch"])
            meta["churn"]["watchdog"] = {**wd, "formula": inputs}
            if not (wd["started"] or wd["dry_run"]):
                raise RuntimeError(f"firewall watchdog: {wd['error']}")
            log(f"churn: firewall watchdog pid {wd['pid']} fires at {wd['deadline_utc']}")

        control_path = run_dir / "control.json"
        clients.write_control(control_path, 0, [])
        for i in range(int(sc["clients"])):
            p = clients.Player(i, run_dir, run_id, device=f"testlab-{run_id}-{i}",
                               exe=Path(copies[i]["exe"]) if copies else None)
            plan = scenarios.client_plan(sc, i, run_id)
            p.dir.mkdir(parents=True, exist_ok=True)
            util.write_json(p.dir / "plan.json", plan)
            clients.launch(cfg, sc, p, p.dir / "plan.json", control_path)
            players.append(p)
            log(f"client {i}: launched pid {p.pid} device {p.device}" + (f" from copy {p.exe}" if p.exe else ""))
            time.sleep(float(sc.get("launch_stagger_s", 1.0)))
        _register(cfg, run_id, players)
        mark("clients_launched")

        t0 = util.mono()
        clients.wait_phase(players, {"in_world"}, float(sc["join_timeout_s"]), label="all clients in world")
        user_ids = [p.status().get("user_id") for p in players]
        for p, uid in zip(players, user_ids):
            meta["clients"][str(p.index)] = {"device": p.device, "first_user_id": uid}
        log(f"all {len(players)} clients in world after {util.mono() - t0:.1f}s: {user_ids}")
        mark("all_in_world", seconds=util.mono() - t0)

        start_ms = util.unix_ms() + int(float(sc["start_delay_s"]) * 1000)
        probe.start_mono = util.mono() + (start_ms - util.unix_ms()) / 1000.0
        clients.write_control(control_path, start_ms, user_ids)
        log(f"scenario clock starts in {sc['start_delay_s']}s; duration {sc['duration_s']}s")
        start_wall = start_ms / 1000.0
        window = [start_wall - hostguard.WINDOW_PRE_S, start_wall + float(sc["duration_s"]) + float(sc.get("finish_grace_s", 20))]
        meta["host_guard"].update(start_wall_epoch=start_wall, window_epoch=window,
                                  window_utc=[hostguard.iso_utc(window[0]), hostguard.iso_utc(window[1])])
        mark("start_scheduled", start_mono=probe.start_mono, start_wall_utc=hostguard.iso_utc(start_wall))

        if sc.get("bots") and int(sc["bots"].get("players", 0)) > 0:
            bots_proc = _start_bots(cfg, sc, run_dir, log)

        redis_taken = False
        end_scraped = False
        # The churn driver owns firewall_cut and leave_relaunch; every other kind goes through _disrupt.
        disruptions = sorted((d for d in sc["disruptions"] if d.get("kind") not in CHURN_KINDS), key=lambda d: d["at_s"])
        pending_relaunch: list[tuple[float, clients.Player]] = []
        if sc.get("churn_schedule"):
            start_mono = probe.start_mono

            def relaunch(d, _players=players):
                p = _players[int(d["client"])]
                now_st = util.mono() - start_mono
                plan = util.read_json(p.dir / "plan.json", default=None)
                if not isinstance(plan, dict):
                    return {"ok": False, "error": f"{p.dir / 'plan.json'} is not readable"}
                path = p.dir / f"plan-{p.launches + 1}.json"
                util.write_json(path, churn.relaunch_plan(plan, now_st))
                clients.launch(cfg, sc, p, path, control_path)
                _register(cfg, run_id, _players)
                return {"ok": True, "pid": p.pid, "mono": util.mono(), "plan": path.name}

            def exited(d, _players=players):
                p = _players[int(d["client"])]
                return p.proc is not None and p.proc.poll() is not None

            cut, restore = fw_callbacks(fw, lambda i: str(players[i].exe or cfg.player_exe), util.mono)
            # A cut's st is taken when fw.cut returns (the block is in place), not at the tick that started it.
            driver = churn.ChurnDriver(sc["churn_schedule"], cut=cut, restore=restore, relaunch=relaunch, exited=exited,
                                       clock=lambda: util.mono() - start_mono)
        end_at = probe.start_mono + float(sc["duration_s"])
        while util.mono() < end_at + float(sc.get("finish_grace_s", 20)):
            now_st = util.mono() - probe.start_mono
            if not redis_taken and now_st >= float(sc.get("redis_at_s", min(5.0, float(sc["duration_s"]) / 2))):
                redis_taken = True
                _take_redis(cfg, sc, run_dir)
                log(f"redis: {util.read_json(run_dir / 'redis.json')}")
            if not end_scraped and now_st >= float(sc["duration_s"]) - 1.0:
                # Counters for the scenario window: scraped while every client is still in the
                # world. Clients quitting afterwards close their sessions, which is teardown,
                # not a failure of the run (that delta is in metrics-after.txt).
                end_scraped = True
                probe.scrape_metrics("end")
                mark("metrics_end")
            while disruptions and now_st >= float(disruptions[0]["at_s"]):
                d = disruptions.pop(0)
                _disrupt(cfg, sc, d, players, pending_relaunch, probe, log, run_dir, raw_threads, raw_stop)
                mark("disruption", **d)
            if driver is not None:
                for rec in driver.tick(now_st):
                    _append_disruption(run_dir, rec)
                    mark("churn", kind=rec["kind"], client=rec["client"], drop=rec["drop"], st=now_st)
                    log("churn: " + _describe_churn_record(rec))
            for item in list(pending_relaunch):
                if util.mono() >= item[0]:
                    pending_relaunch.remove(item)
                    p = item[1]
                    clients.launch(cfg, sc, p, p.dir / "plan.json", control_path)
                    _register(cfg, run_id, players)
                    log(f"client {p.index}: relaunched pid {p.pid} (same device {p.device})")
                    mark("relaunch", client=p.index, pid=p.pid)
            if util.mono() >= end_at and all((p.proc and p.proc.poll() is not None) for p in players) \
                    and not pending_relaunch and not any(t.is_alive() for t in raw_threads) \
                    and (driver is None or driver.done()):
                break
            time.sleep(0.2)

        codes = clients.wait_exit(players, timeout=5)
        log(f"client exit codes: {codes}")
        if not redis_taken:
            _take_redis(cfg, sc, run_dir)
            mark("redis_late")
    except KeyboardInterrupt:
        # Ctrl-C: the cleanup below still stops the players; the run is recorded as interrupted
        # and the interrupt is raised again once the record is written.
        interrupted = True
        harness_error = "KeyboardInterrupt: run interrupted (Ctrl-C)"
        log("HARNESS ERROR: " + harness_error)
        (run_dir / "harness-error.txt").write_text(traceback.format_exc(), encoding="utf-8")
    except Exception as exc:
        harness_error = f"{type(exc).__name__}: {exc}"
        log("HARNESS ERROR: " + harness_error)
        (run_dir / "harness-error.txt").write_text(traceback.format_exc(), encoding="utf-8")
    finally:
        if fw is not None:
            # First, whatever happened (a harness error or Ctrl-C too): no rule of this cell outlives it.
            meta["churn"]["firewall_end"] = firewall_end(fw, log)
            if meta["churn"].get("watchdog"):
                meta["churn"]["watchdog_stop"] = stop_watchdog_if_clean(fw, meta["churn"]["firewall_end"], log)
        if driver is not None:
            meta["churn"]["undriven"] = [{"client": d["client"], "drop": d["drop"], "mechanism": d["mechanism"]}
                                         for d in driver.pending()]
        # Raw-client steps end with the scenario; one still running (or a harness error) is told to stop.
        for t in raw_threads:
            t.join(timeout=0 if harness_error else 60)
        raw_stop.set()
        for t in raw_threads:
            t.join(timeout=10)
        if any(d.get("kind") == "netem" for d in sc["disruptions"]):
            # Whatever happened, the scratch game server leaves this run unshaped, and says so.
            meta["netem_final_cleanup"] = netem.final_cleanup(cfg, run_dir, log)
        if bots_proc is not None:
            try:
                bots_proc.wait(timeout=40)  # loadtest writes its JSON when its window closes
            except subprocess.TimeoutExpired:
                pass
        if bots_proc is not None and bots_proc.poll() is None:
            util.kill_tree(bots_proc.pid)
            log("bots: killed loadtest (still running at end)")
        if probe is not None:
            if not (probe.out / "metrics-end.txt").exists():
                # The loop ended (clients gone) before its end scrape: the counters include teardown, not the window.
                probe.scrape_metrics("end")
                mark("metrics_end_late")
            probe.scrape_metrics("after")
            probe.stop()
            meta["probe_counts"] = probe.counts
        if players and not keep_clients:
            control = run_dir / "control.json"
            if control.exists():
                c = util.read_json(control, default={}) or {}
                clients.write_control(control, c.get("start_at_unix_ms", 0), c.get("client_user_ids", []), abort=True)
            time.sleep(1.0 if harness_error else 0)
            for note in clients.stop(players):
                log(note)
        if not keep_clients:
            clients.unregister_active(cfg, run_id)
        if guard is not None:
            # The window ends at scenario end + finish_grace_s, but the loop above stops as soon as the players
            # exit. Keep the guard sampling until a sample past the window end exists (G5 grades the edge).
            end_epoch = (meta["host_guard"].get("window_epoch") or [None, None])[1]
            if end_epoch is not None and not harness_error:
                wait_s = end_epoch - time.time()
                if wait_s > 0:
                    log(f"host guard: sampling {wait_s:.0f} s more, to the window end")
                if not guard.hold_until(end_epoch):
                    log("host guard: no sample at the window end (G5 will report the gap)")
            # After the players are gone and before the evidence manifest hashes host/.
            meta["host_guard"]["summary"] = guard.stop()
            if procs_sampler is not None:
                meta["host_guard"].setdefault("proc_sampler", {})["summary"] = procs_sampler.stop()
        for p in players:
            meta["clients"].setdefault(str(p.index), {})["history"] = p.history
        if cfg.native:
            try:
                meta["native_server_log"] = native.copy_log(cfg, native_log_offset, run_dir / "server" / "gameserver.log")
            except Exception as exc:  # the record must still be written
                meta["native_server_log"] = {"copied": False, "error": f"{type(exc).__name__}: {exc}"}
        if sc.get("snapshot_trace") and meta.get("stack"):
            # One consistent fetch, after the players have left: the writers flush every 250 ms, so the copy waits for
            # a quiet phase (counters and file sizes unchanged across a flush interval), the counters and sizes are read
            # again AFTER the copy, a copy that moved is repeated (bounded), and provenance grades a copy that never
            # stood still INCONCLUSIVE with the row delta. A failed read leaves the last probe sample.
            def read_counters():
                return provenance.trace_counters(stack.read_status(cfg))
            try:
                meta["snapshot_trace"] = stack.fetch_snapshot_trace_consistent(
                    cfg, run_dir / "server" / "snapshot-trace.csv", env.get("GAMESERVER_SNAPSHOT_TRACE"), read_counters)
                log(f"snapshot trace: {meta['snapshot_trace']}")
            except Exception as exc:  # the record must still be written
                meta["snapshot_trace"] = {"copied": False, "error": f"{type(exc).__name__}: {exc}"}
        meta["harness_error"] = harness_error
        meta["ended_utc"] = util.utc_stamp()
        try:
            meta["provenance"] = _provenance(cfg, meta, run_dir, server_image, server_label)
        except Exception as exc:  # an incomplete record grades INCONCLUSIVE; never lose run.json
            meta["provenance"] = {"run_id": run_id, "error": f"{type(exc).__name__}: {exc}"}
        util.write_json(run_dir / "run.json", meta)

    ev = analyze.load_evidence(run_dir)
    # An external stack's configured host is also redacted from everything the analysis writes (remote.redact).
    results = analyze.evaluate(ev, redact=(lambda text: remote.redact(cfg, text)) if cfg.external else None)
    outcome = analyze.overall(results, harness_error)
    result = report.write(run_dir, ev, results, outcome, harness_error)
    log(f"RESULT {outcome}: {sum(r['status'] == 'PASS' for r in results)} pass, "
        f"{sum(r['status'] == 'FAIL' for r in results)} fail, "
        f"{sum(r['status'] == 'INCONCLUSIVE' for r in results)} inconclusive, "
        f"{sum(r['status'] == 'INFO' for r in results)} info -> {run_dir / 'report.md'}")
    if interrupted:
        raise KeyboardInterrupt
    return result


def _provenance(cfg: LabConfig, meta: dict, run_dir: Path, server_image: str | None,
                server_label: dict | None = None) -> dict:
    """The run record's provenance block (lab/provenance.py); verified by every analysis."""
    repos = meta.get("repos") or {}
    player = provenance.player_record(cfg.player_exe)
    return {
        "schema": provenance.SCHEMA,
        "run_id": meta["run_id"],
        "factory": {"sha": (repos.get("factory") or {}).get("head"), "dirty": (repos.get("factory") or {}).get("dirty")},
        "server": {"sha": (repos.get("server") or {}).get("head"), "dirty": (repos.get("server") or {}).get("dirty"),
                   "runtime": (meta.get("server_runtime") or {}).get("runtime", "docker"),
                   "native": meta.get("server_runtime"),
                   "image_id": server_image, "container": cfg.gameserver_container,
                   # org.opencontainers.image.revision of that image; label_supported false when the
                   # server's stack.sh predates STACK_GIT_REVISION (recorded as 'label unsupported').
                   "image_revision": (server_label or {}).get("revision"),
                   "label_supported": (server_label or {}).get("supported")},
        # The commit the player was BUILT from (testlab-build.json), not the configured checkout.
        "client": {"sha": player.get("built_from_client"), "dirty": player.get("built_dirty"),
                   "configured_head": (repos.get("client") or {}).get("head")},
        "netcode": player.pop("netcode"),
        "player": player,
        "scenario": {**(meta.get("scenario") or {}),
                     "sha256": provenance.sha256_file(run_dir / "scenario.json")},
        "host_quiet": {"load_start": meta.get("host_load_at_start"), "load_end": _host_load(),
                       "note": "host-wide stalls are graded per run by the host_quiet assertion"},
        "started_utc": meta.get("started_utc"),
        "ended_utc": meta.get("ended_utc"),
        "manifest": provenance.manifest(run_dir),
        # The fetched files, the store, and the server writers' rows written/dropped counters (a dropped row is a hole).
        "snapshot_trace": provenance.trace_record(run_dir, meta.get("snapshot_trace")),
    }


# --------------------------------------------------------------------------- G5 churn family

def _firewall_backend(log_dir: Path):
    """The backend a real cut cell uses (elevated PowerShell, a human gate). Tests replace this function."""
    return firewall.PowerShellBackend()


def is_cut_cell(sc: dict) -> bool:
    return any(d.get("kind") == "firewall_cut" for d in sc.get("disruptions") or [])


def _is_loopback(host) -> bool:
    text = str(host or "").strip().strip("[]")
    if text.lower() == "localhost":
        return True
    try:
        return ipaddress.ip_address(text).is_loopback
    except ValueError:
        return False


def churn_meta(cfg: LabConfig, sc: dict, stamp: str | None = None) -> dict:
    """run.json `churn`: the cell, its ids and the schedule. `cell_id` is `<cell>-<UTC stamp>` in lower case (the
    firewall rule names use it); the pre-registration's record cell id is `g5u-<cell_id>`. `loopback` is evidence only:
    the Windows firewall does not filter loopback traffic, so with a loopback gateway or Nakama host (SSH-forwarded
    hops) a cut leaves those hops open and silences only the KCP path to the game server."""
    ch = sc["churn"]
    cell_id = firewall.check_cell_id(f"{ch['cell']}-{stamp or util.utc_stamp()}".lower())
    gw, nk = _is_loopback(cfg.gateway_host), _is_loopback(cfg.nakama_host)
    hops = [name for name, on in (("gateway", gw), ("nakama", nk)) if on]
    note = None
    if hops and ch.get("mechanism") == "firewall_cut":
        note = (f"{' and '.join(hops)} host is loopback: the Windows firewall does not filter loopback, so a cut leaves "
                f"the {' and '.join(hops)} hop open and silences only the KCP path (evidence only, not a refusal)")
    return {"cell": ch["cell"], "mechanism": ch.get("mechanism"), "cell_id": cell_id,
            "cell_record_id": f"g5u-{cell_id}",
            "firewall_cell_id": cell_id if is_cut_cell(sc) else None,
            "schedule": list(sc.get("churn_schedule") or []),
            "loopback": {"gateway_host": gw, "nakama_host": nk, "note": note}}


def fw_callbacks(fw, program_of, mono):
    """The driver's `cut` and `restore` for firewall `fw`; `program_of(client)` is that client's program (its copy).
    Without a firewall (no cut cell) both fail, so a stray cut is a failed record, never a silent one."""

    def cut(d):
        if fw is None:
            return {"ok": False, "error": "no firewall for this cell"}
        i = int(d["client"])
        rec = fw.cut(i, program_of(i))
        return {"ok": rec["ok"], "rules": rec["rules"], "error": rec["error"], "mono": mono(),
                "rolled_back": rec.get("rolled_back", False), "created": rec.get("created", rec["rules"])}

    def restore(d):
        if fw is None:
            return {"ok": False, "error": "no firewall for this cell"}
        rec = fw.restore(int(d["client"]))
        out = {"ok": rec["ok"], "rules": rec["rules"], "error": rec["error"], "mono": mono()}
        if rec.get("elapsed_s") is not None:
            out["elapsed_s"] = rec["elapsed_s"]   # the rules' own monotonic life, not the driver's tick distance
        return out

    return cut, restore


def firewall_end(fw, log=None) -> dict:
    """End of a cut cell: remove every remaining rule of the cell by exact name, then list every g5unity- rule into
    firewall/after.json (`{"remaining": [...]}`, zero expected; `remaining` null and `error` when the listing failed).
    Never raises: the run record must still be written."""
    out = {"swept": [], "sweep_failed": [], "remaining": None, "error": None}
    try:
        for r in fw.sweep():
            (out["swept"] if r["ok"] else out["sweep_failed"]).append(r["name"])
    except Exception as exc:  # noqa: BLE001 - the listing below still records what is left
        out["error"] = f"sweep: {type(exc).__name__}: {exc}"
    try:
        out["remaining"] = fw.remaining()
    except Exception as exc:  # noqa: BLE001
        out["error"] = "; ".join(filter(None, [out["error"], f"listing: {type(exc).__name__}: {exc}"]))
    after = {"remaining": out["remaining"]}
    if out["error"]:
        after["error"] = firewall.scrub_program(out["error"])
    try:
        util.write_json(fw.log_dir / "after.json", after)
    except OSError as exc:
        out["error"] = "; ".join(filter(None, [out["error"], f"after.json: {exc}"]))
    if log is not None:
        log(f"churn: firewall end: swept {len(out['swept'])}, failed {len(out['sweep_failed'])}, remaining "
            f"{'unknown' if out['remaining'] is None else len(out['remaining'])}" + (f" ({out['error']})" if out["error"] else ""))
    return out


def is_clean_end(end: dict) -> bool:
    """A firewall_end record whose sweep removed everything it tried and whose listing shows no g5unity- rule."""
    return end.get("error") is None and not end.get("sweep_failed") and end.get("remaining") == []


def stop_watchdog_if_clean(fw, end: dict, log=None) -> dict:
    """After a clean end-of-cell sweep, stop the cell's watchdog through its own process handle (its recorded PID,
    never a process name), so it does not wake after the run and append to a finished run's evidence. Otherwise
    the watchdog keeps running: it is the safety net for the rules left. Never raises. Recorded in run.json
    churn.watchdog_stop."""
    if not is_clean_end(end):
        rec = {"stopped": False, "kept": True, "pid": None, "error": None,
               "reason": "the end-of-cell sweep was not clean: the watchdog stays armed"}
    else:
        try:
            rec = {**fw.stop_watchdog(), "kept": False, "reason": "clean end-of-cell sweep"}
        except Exception as exc:  # noqa: BLE001 - the run record must still be written
            rec = {"stopped": False, "kept": True, "pid": None, "error": f"{type(exc).__name__}: {exc}",
                   "reason": "stopping the watchdog failed"}
    if log is not None:
        state = "stopped" if rec["stopped"] else "kept" if rec["kept"] else "not stopped"
        log(f"churn: firewall watchdog {state} (pid {rec.get('pid')}): "
            f"{rec['reason']}" + (f" ({rec['error']})" if rec.get("error") else ""))
    return rec


def watchdog_deadline(sc: dict, launch_epoch: float) -> dict:
    """The firewall watchdog's deadline and its inputs: launch_epoch + WATCHDOG_CLOCK_MARGIN x (join_timeout_s +
    start_delay_s + duration_s + finish_grace_s) + WATCHDOG_TAIL_S. Recorded in run.json churn.watchdog.formula."""
    planned = (float(sc["join_timeout_s"]) + float(sc["start_delay_s"]) + float(sc["duration_s"])
               + float(sc.get("finish_grace_s", 20)))
    deadline = launch_epoch + WATCHDOG_CLOCK_MARGIN * planned + WATCHDOG_TAIL_S
    return {"launch_epoch": launch_epoch, "join_timeout_s": float(sc["join_timeout_s"]),
            "start_delay_s": float(sc["start_delay_s"]), "duration_s": float(sc["duration_s"]),
            "finish_grace_s": float(sc.get("finish_grace_s", 20)), "planned_s": planned,
            "clock_margin": WATCHDOG_CLOCK_MARGIN, "tail_s": WATCHDOG_TAIL_S, "deadline_epoch": deadline,
            "rule": "launch_epoch + clock_margin x (join_timeout_s + start_delay_s + duration_s + finish_grace_s) + tail_s"}


def _register(cfg: LabConfig, run_id: str, players) -> None:
    clients.register_active(cfg, run_id, [p.pid for p in players], cfg.player_exe,
                            exes={p.pid: p.exe for p in players if p.exe is not None and p.pid is not None})


def _append_disruption(run_dir: Path, record: dict) -> None:
    with open(run_dir / "disruptions.ndjson", "a", encoding="utf-8", newline="\n") as fh:
        fh.write(json.dumps(record) + "\n")


def _describe_churn_record(rec: dict) -> str:
    head = f"{rec['kind']} client {rec['client']} drop {rec['drop']}"
    if rec["kind"] == "leave_relaunch":
        return (f"{head}: exited {rec.get('exited')}, relaunched {rec.get('relaunched')} pid {rec.get('pid')}"
                + (f" ({rec['error']})" if rec.get("error") else ""))
    return f"{head} at st {rec.get('st')}: ok {rec.get('ok')}" + (f" ({rec['error']})" if rec.get("error") else "")


def _check_dry_drops(schedule, records, relaunches) -> list[str]:
    """Problems of a dry run's drops: a cut needs one ok cut and one ok restore, a leave one exited and relaunched
    record, a control drop none; a relaunch plan must hold no step or action at or before its relaunch time."""
    problems = []
    by = {}
    for r in records:
        by.setdefault((r["kind"], r["client"], r["drop"]), []).append(r)
    for d in schedule:
        key = (d["client"], d["drop"])
        name = f"client {d['client']} drop {d['drop']}"
        if d["mechanism"] == "firewall_cut":
            for kind in ("firewall_cut", "firewall_restore"):
                got = by.get((kind, *key), [])
                if len(got) != 1 or not got[0].get("ok"):
                    problems.append(f"{name}: {len(got)} {kind} record(s), ok {[g.get('ok') for g in got]}")
        elif d["mechanism"] == "leave_relaunch":
            got = by.get(("leave_relaunch", *key), [])
            if len(got) != 1 or not (got[0].get("exited") and got[0].get("relaunched")):
                problems.append(f"{name}: {len(got)} leave_relaunch record(s), not exited and relaunched once")
        elif any(k[1:] == key for k in by):
            problems.append(f"{name}: a control drop was injected")
    for r in relaunches:
        past = [x for x in (*r["plan"].get("steps", []), *r["plan"].get("actions", [])) if float(x["t0"]) <= r["st"]]
        if past:
            problems.append(f"client {r['client']} {r['file']}: {len(past)} step(s)/action(s) at or before st {r['st']}")
    return problems


def dry_run(cfg: LabConfig, scenario_name: str, *, overrides: dict | None = None, run_id: str | None = None,
            backend=None) -> dict:
    """`--dry-run` of one cell (testlab/docs/G5-CHURN.md "Dry run"): no stack, no player, no firewall command. The
    scenario's plans, schedule and the DryRunBackend's firewall logs go to `<runs_root>/dry-runs/<run_id>/`, the
    ChurnDriver runs on a virtual clock stepped like the runner loop, and `dry-run.json` says whether every drop was
    driven and every rule removed (`ok`)."""
    sc = scenarios.load(scenario_name, overrides)
    run_id = run_id or util.new_run_id(sc["id"])
    out = cfg.runs_root / "dry-runs" / run_id
    out.mkdir(parents=True, exist_ok=False)
    util.write_json(out / "scenario.json", sc)
    n = int(sc["clients"])
    plans = []
    for i in range(n):
        plan = scenarios.client_plan(sc, i, run_id)
        util.write_json(out / f"client-{i}" / "plan.json", plan)
        plans.append(plan)
    schedule = list(sc.get("churn_schedule") or [])
    util.write_json(out / "schedule.json", schedule)
    meta = churn_meta(cfg, sc) if sc.get("churn") else None
    problems = []
    if not schedule and any(d.get("kind") in CHURN_KINDS for d in sc["disruptions"]):
        problems.append("a firewall_cut or leave_relaunch disruption without a churn schedule")
    vt = [0.0]
    base = time.time()
    fw = None
    if meta is not None and is_cut_cell(sc):
        fw_dir = out / "firewall"
        fw = firewall.Firewall(meta["firewall_cell_id"], fw_dir, backend or firewall.DryRunBackend(fw_dir),
                               clock=lambda: base + vt[0], mono=lambda: vt[0])
        pf = fw.preflight()
        if pf["ok"]:
            inputs = watchdog_deadline(sc, base)
            meta["watchdog"] = {**fw.start_watchdog(inputs["deadline_epoch"]), "formula": inputs}
        else:
            problems.append(f"firewall preflight refused: {pf['error']}")

    def program_of(i):
        if sc.get("player_copies"):
            return str(cfg.runs_root / "players" / f"p{i + 1}" / cfg.player_exe.name)
        return str(cfg.player_exe)

    launches = [1] * n
    relaunches = []

    def relaunch(d):
        i = int(d["client"])
        launches[i] += 1
        name = f"plan-{launches[i]}.json"
        plan = churn.relaunch_plan(plans[i], vt[0])
        util.write_json(out / f"client-{i}" / name, plan)
        relaunches.append({"client": i, "file": name, "st": vt[0], "plan": plan})
        return {"ok": True, "pid": None, "mono": vt[0], "plan": name}

    cut, restore = fw_callbacks(fw, program_of, lambda: vt[0])
    # The virtual client quits by its plan at at_s: the driver sees it exited at its first tick from at_s.
    driver = churn.ChurnDriver(schedule, cut=cut, restore=restore, relaunch=relaunch, exited=lambda d: True,
                               clock=lambda: vt[0])
    records = []
    if not problems:
        end = float(sc["duration_s"]) + float(sc.get("finish_grace_s", 20))
        k = 0
        while True:
            vt[0] = round(k * LOOP_S, 6)
            if vt[0] > end or (driver.done() and vt[0] > float(sc["duration_s"])):
                break
            for rec in driver.tick(vt[0]):
                _append_disruption(out, rec)
                records.append(rec)
            k += 1
    if not (out / "disruptions.ndjson").exists():
        (out / "disruptions.ndjson").write_text("", encoding="utf-8")
    end_rec = firewall_end(fw) if fw is not None else None
    if end_rec is not None and meta is not None and "watchdog" in meta:
        meta["watchdog_stop"] = stop_watchdog_if_clean(fw, end_rec)
    remaining = [] if end_rec is None else end_rec["remaining"]
    rules = util.read_ndjson(out / "firewall" / firewall.RULES_LOG) if fw is not None else []
    created = sum(1 for r in rules if r.get("event") == "create" and r.get("ok"))
    removed = sum(1 for r in rules if r.get("event") == "remove" and r.get("ok"))
    if not driver.done():
        problems.append(f"{len(driver.pending())} drop(s) not driven")
    problems += _check_dry_drops(schedule, records, relaunches)
    if created != removed:
        problems.append(f"{created} rule(s) created, {removed} removed")
    if remaining is None or remaining:
        problems.append(f"remaining rules: {remaining if remaining is not None else 'unknown (listing failed)'}")
    if end_rec is not None and end_rec["swept"]:
        problems.append(f"the end-of-cell sweep had to remove {end_rec['swept']}")
    doc = {"cell": (sc.get("churn") or {}).get("cell"), "scenario": sc["id"], "run_id": run_id,
           "mechanism": (sc.get("churn") or {}).get("mechanism"),
           "drops": len(schedule),
           "cuts": sum(1 for r in records if r["kind"] == "firewall_cut" and r.get("ok")),
           "relaunches": sum(1 for r in records if r["kind"] == "leave_relaunch" and r.get("relaunched")),
           "rules_created": created, "rules_removed": removed, "remaining": remaining,
           "ok": not problems, "problems": problems, "churn": meta, "dir": str(out)}
    util.write_json(out / "dry-run.json", doc)
    return doc


def _take_redis(cfg, sc, run_dir):
    util.write_json(run_dir / "redis.json", {
        "session_keys": len(stack.redis_session_keys(cfg)),
        "map_members": stack.redis_map_members(cfg, sc["map"]),
        "taken_mono": util.mono(),
    })


def _disrupt(cfg, sc, d, players, pending, probe, log, run_dir=None, raw_threads=None, raw_stop=None):
    """Apply one disruption and append what happened to disruptions.ndjson (the evidence the
    checks read: a debug_kill that did not answer 200 makes its dependent assertions INCONCLUSIVE)."""
    kind = d["kind"]
    if kind in CHURN_KINDS:
        return   # the churn driver records these (one record per drop); a bare record here would be a duplicate
    record = {"kind": kind, "at_s": d.get("at_s"), "client": d.get("client"), "mono": util.mono(),
              "st": probe.scenario_time(util.mono()) if probe is not None else None}
    if kind == "kill_client":
        p = players[int(d["client"])]
        if p.proc and p.proc.poll() is None:
            util.kill_tree(p.proc.pid)
            p.history.append({"event": "killed", "pid": p.proc.pid, "mono": util.mono()})
            log(f"disruption: killed client {p.index} pid {p.proc.pid}")
        if d.get("relaunch_after_s") is not None:
            pending.append((util.mono() + float(d["relaunch_after_s"]), p))
    elif kind == "restart_gameserver":
        log("disruption: restarting scratch game server")
        stack.restart_gameserver(cfg)
    elif kind == "netem":
        raw_threads.append(netem.start(cfg, sc, d, run_dir, probe, log, raw_stop))
        log("disruption: started packet-impairment step netem")
    elif kind in rawprobe.STEPS:
        # Runs on its own thread (a truncated-frame case alone waits ~40 s); it writes rawprobe.ndjson.
        raw_threads.append(rawprobe.start(kind, cfg, sc, d, run_dir, probe, log, raw_stop))
        log(f"disruption: started raw-client step {kind}")
    elif kind == "debug_kill":
        record.update(debug_kill(cfg, players[int(d["client"])]))
        log(f"disruption: debug_kill client {d['client']} -> HTTP {record.get('http_status')} {record.get('response')}")
    if run_dir is not None:
        with open(run_dir / "disruptions.ndjson", "a", encoding="utf-8", newline="\n") as fh:
            fh.write(json.dumps(record) + "\n")


def debug_kill(cfg: LabConfig, player) -> dict:
    """POST /debug/kill (rpg-mmo-server hook S1, needs GAMESERVER_DEBUG_ENTITIES=on) for a player's
    user id. Returns the HTTP status, the server's answer (outcome, tick, hp_before) and ok =
    HTTP 200 with outcome killed. Anything else is recorded, never retried."""
    uid = (player.status() or {}).get("user_id")
    if not uid:
        return {"user_id": None, "http_status": None, "response": None, "ok": False, "error": "client user id unknown"}
    status, body = util.http_post_json(cfg.debug_kill_url, {"id": uid}, timeout=5)
    ok = status == 200 and (body or {}).get("outcome") == "killed"
    return {"user_id": uid, "http_status": status, "response": body, "ok": ok,
            "server_tick": (body or {}).get("tick")}


def _start_bots(cfg: LabConfig, sc: dict, run_dir: Path, log):
    b = sc["bots"]
    exe = cfg.loadtest_exe
    if not exe.exists():
        raise RuntimeError(f"loadtest binary missing: {exe} (testlab.py build-loadtest)")
    secrets = stack.lab_secrets(cfg)
    addr = stack.advertised_game_addr(cfg, sc["map"])
    out = run_dir / "bots"
    out.mkdir(exist_ok=True)
    args = [str(exe), "-join", "direct", "-gameserver-addr", addr,
            "-server-id", f"gs-dotnet-{sc['map']}", "-players", str(b["players"]),
            # -ramp is players started per second; -duration is the measured window AFTER the
            # ramp and the 5 s warmup, so it is shortened to end inside the scenario.
            "-ramp", str(float(b.get("ramp_per_s", 20))),
            # Measured window ends ~4 s AFTER the scenario window, so every bot is still connected
            # when the end-of-scenario metrics are scraped (bots leaving inside the window would be
            # counted as closed sessions).
            "-duration", str(max(5, int(sc["duration_s"]) - int(b["players"] / max(1.0, float(b.get("ramp_per_s", 20)))) - 5 + 4)) + "s",
            "-movement", b.get("movement", "cluster"), "-gameserver-metrics", cfg.metrics_url,
            "-gateway-metrics", "", "-label", sc["id"], "-json", str(out / "loadtest.json"),
            "-join-token-secret", secrets["JOIN_TOKEN_SECRET"], "-jwt-secret", secrets["JWT_SECRET"],
            "-map-id", sc["map"]]
    log(f"bots: loadtest {b['players']} players movement={b.get('movement', 'cluster')} -> {addr}")
    fh = open(out / "loadtest.log", "w", encoding="utf-8")
    return subprocess.Popen(args, stdout=fh, stderr=subprocess.STDOUT)
