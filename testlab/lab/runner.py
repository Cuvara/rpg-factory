"""One scenario run, end to end: preflight, isolated stack, players, shared start, server probe,
disruptions, bots, collection, analysis, report, cleanup. Every run gets a fresh directory named
by its run id, so no artifact of an earlier run can be read as this run's evidence.
"""

from __future__ import annotations

import hashlib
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

from . import analyze, clients, hostguard, native, netem, provenance, rawprobe, remote, report, scenarios, soakinputs, stack, util
from .config import LabConfig
from .probe import ServerProbe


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

        control_path = run_dir / "control.json"
        clients.write_control(control_path, 0, [])
        for i in range(int(sc["clients"])):
            p = clients.Player(i, run_dir, run_id, device=f"testlab-{run_id}-{i}")
            plan = scenarios.client_plan(sc, i, run_id)
            p.dir.mkdir(parents=True, exist_ok=True)
            util.write_json(p.dir / "plan.json", plan)
            clients.launch(cfg, sc, p, p.dir / "plan.json", control_path)
            players.append(p)
            log(f"client {i}: launched pid {p.pid} device {p.device}")
            time.sleep(float(sc.get("launch_stagger_s", 1.0)))
        clients.register_active(cfg, run_id, [p.pid for p in players], cfg.player_exe)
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
        disruptions = sorted(sc["disruptions"], key=lambda d: d["at_s"])
        pending_relaunch: list[tuple[float, clients.Player]] = []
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
            for item in list(pending_relaunch):
                if util.mono() >= item[0]:
                    pending_relaunch.remove(item)
                    p = item[1]
                    clients.launch(cfg, sc, p, p.dir / "plan.json", control_path)
                    clients.register_active(cfg, run_id, [q.pid for q in players], cfg.player_exe)
                    log(f"client {p.index}: relaunched pid {p.pid} (same device {p.device})")
                    mark("relaunch", client=p.index, pid=p.pid)
            if util.mono() >= end_at and all((p.proc and p.proc.poll() is not None) for p in players)                     and not pending_relaunch and not any(t.is_alive() for t in raw_threads):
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
