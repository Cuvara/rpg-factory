"""The isolated backend: `stack.sh --scratch` in WSL, configured per scenario.

Isolation rules (each one a past or likely incident):
- Only the scratch compose project (`rpg-mmo-scratch`, containers `rpgs-*`, its own ports and
  image tags) is ever started, restarted or stopped. The default stack (`rpg-*`) a developer is
  playing on is never touched; a port held by anything that is not a `rpgs-*` container is a
  conflict the lab reports instead of fighting.
- A docker command that acts on one container (exec, stop, inspect, rm, restart, stats) addresses the
  container ID resolved from the compose project and service labels (`scratch_container_id`), never a
  name: exactly one container must match, else the command is refused.
- Scenario server settings travel through `STACK_SCRATCH_EXTRA_ENV` (an env file appended last to
  `.env.scratch`), never through exported variables: a Windows docker shim would drop them.
- An external stack never reads the stack host's shared `backend/deploy/.env` (secrets gate). stack.sh
  --scratch builds `.env.scratch` from the `.env` of its own directory, so the lab runs it in a lab-owned
  copy, `backend/.testlab-deploy` (_prepare_scratch_deploy), whose `.env` is the copy's `.env.example`:
  dev defaults plus the lab's generated secrets. The local stack (WSL) still runs in the server worktree,
  whose `.env.scratch` inherits that worktree's `.env`.
- A healthy stack whose settings are unchanged is reused; a settings change recreates only the
  services compose decides changed. Every restart is recorded in the run's stack.json.
"""

from __future__ import annotations

import hashlib
import json
import re
import shlex
import socket
import subprocess
import time
import uuid
from pathlib import Path

from . import remote, util
from .config import LabConfig

ALWAYS_ENV = {
    # /debug/entities: the authoritative positions every movement/crowding check compares with.
    "GAMESERVER_DEBUG_ENTITIES": "on",
    # Every local player and bot reaches the gateway from one docker-bridge address; the
    # production default (10/min per IP) refuses the 11th join in a minute. 0 disables it on the
    # scratch stack only (needs the compose passthrough on rpg-mmo-server's testlab branch).
    "GATEWAY_CONN_RATE_PER_MIN": "0",
}


# Where the game server writes its per-snapshot delivery trace (contract C1) inside the scratch
# container when a scenario sets `snapshot_trace: true`. /tmp is writable for the runtime user, but in the
# stock compose it is a 16 MiB tmpfs (`docker cp` cannot read it; `docker exec cat` can).
SNAPSHOT_TRACE_PATH = "/tmp/testlab-snapshot-trace.csv"

# The server writes three files for one trace path <p>: <p>, <p>.delivery.csv and <p>.kcp.csv.
TRACE_SUFFIXES = ("", ".delivery.csv", ".kcp.csv")

# A trace that does not fit the tmpfs goes to a host directory bind-mounted into the scratch game server
# (external stack only): the mount point inside the container, the trace path on it, the directory and
# the compose override file the lab writes in the remote deploy directory. The stock compose file is
# never edited.
TRACE_MOUNT = "/trace"
TRACE_BIND_PATH = f"{TRACE_MOUNT}/testlab-snapshot-trace.csv"
TRACE_HOST_DIR_NAME = ".testlab-trace"
TRACE_OVERRIDE_NAME = ".testlab-trace.override.yml"
TLS_OVERLAY_NAME = "docker-compose.tls.yml"  # stack.sh adds it to the scratch compose files when TLS_DIR is set

# Measured on S01 (3 rendered clients): 8.8 KB/s over the three files, about 2.95 KB/s per connected player.
TRACE_BYTES_PER_PLAYER_S = 3000
TRACE_SAFETY_FACTOR = 2
# Half of the 16 MiB tmpfs: /tmp holds other files too, and the estimate is a measurement of one scenario.
TRACE_TMPFS_BUDGET = 8 * 1024 * 1024
# Free space the bind directory must have when the caller gives no estimate.
TRACE_MIN_FREE_BYTES = 512 * 1024 * 1024
FINISH_GRACE_DEFAULT_S = 20     # runner.py: sc.get("finish_grace_s", 20)


class StackError(RuntimeError):
    pass


# The lab-owned copy of backend/deploy on the stack host: a sibling of deploy, so the build contexts `..` of stack.sh
# and its `../nakama`, `../smoketest` paths still resolve to backend/.
SCRATCH_DEPLOY_NAME = ".testlab-deploy"


def source_deploy_dir(cfg: LabConfig) -> str:
    """backend/deploy of the server checkout on the stack host, for reads that never touch its .env (the stack.sh
    probes, the scratch port echoes, the compose file). Nothing runs in it. Unquoted: `shlex.quote` it."""
    return f"{cfg.stack_remote_dir}/backend/deploy"


def remote_deploy_dir(cfg: LabConfig) -> str:
    """The lab-owned scratch copy of backend/deploy on the stack host (backend/.testlab-deploy), where stack.sh,
    docker compose, the extra env file and the trace files live (_prepare_scratch_deploy). Unquoted."""
    return f"{cfg.stack_remote_dir}/backend/{SCRATCH_DEPLOY_NAME}"


def _remote_file(cfg: LabConfig, name: str) -> str:
    """A file in the scratch deploy copy, quoted for a shell command."""
    return shlex.quote(f"{remote_deploy_dir(cfg)}/{name}")


def _source_file(cfg: LabConfig, name: str) -> str:
    """A file in the server checkout's backend/deploy (read-only use), quoted for a shell command."""
    return shlex.quote(f"{source_deploy_dir(cfg)}/{name}")


EXTRA_ENV_NAME = ".testlab-extra.env"
# The env files of the scratch copy the teardown removes: the copy's .env (from .env.example), the .env.scratch
# stack.sh generates from it and the scenario env file.
SCRATCH_ENV_FILES = (".env", ".env.scratch", EXTRA_ENV_NAME)
# Never copied from the source deploy directory: every env file but .env.example (.env holds the developer's or the
# CD's secrets, .env.scratch is built from it), the lab's own files of older versions, and the kubeconfig, local
# Agones secrets and tenant registry the deploy .gitignore lists. tls/certs (gitignored too, it holds the TLS private
# keys) is copied on purpose: a TLS scratch stack (TLS_DIR) mounts it, and the copy root is 0700. Unanchored tar
# patterns: a pattern matches the name at any depth, and tar never opens an excluded file.
SCRATCH_COPY_EXCLUDES = (".env", ".env.scratch", ".env.*", ".testlab-*", "kubeconfig.local*",
                         "./agones/secret-*.local.yaml", "./tenant/state")
# The Nakama plugin is left out of the tree and extracted alone with --keep-newer-files: a plugin the lab built in the
# copy (stack.sh up --build) survives a refresh while it is newer, and a newer plugin of the checkout replaces it.
SCRATCH_PLUGIN = "./modules/nakama.so"
# A non-comment line of the copied stack.sh that names the shared deploy/.env by path would read it from the copy.
SHARED_ENV_REF = r"deploy/\.env"
SHARED_ENV_RISK = ("the shared backend/deploy/.env of the stack host (the developer's or the CD's secrets) could be "
                   "read; the lab never reads it")

# Used only if the remote scratch block yields no literal port assignments.
SCRATCH_PORT_DEFAULTS = {
    "POSTGRES_PORT": 6432, "POSTGRES_GAME_PORT": 6433, "REDIS_PORT": 7379,
    "NAKAMA_GRPC_PORT": 8349, "NAKAMA_HTTP_PORT": 8350, "NAKAMA_CONSOLE_PORT": 8351,
    "NAKAMA_METRICS_PORT": 9500, "GATEWAY_CONTAINER_PORT": 9000, "GAMESERVER_CONTAINER_PORT": 9300,
    "GATEWAY_METRICS_PORT": 9502, "GAMESERVER_METRICS_PORT": 9501, "LOKI_PORT": 4100,
}


def _external_stack_ports(cfg: LabConfig) -> dict[str, int]:
    """Read only literal port echoes in the remote scratch block, then apply external overrides.

    Include Loki conservatively: its port is published only with the monitoring profile.
    Never source stack.sh (it writes .env.scratch), or read the remote .env.
    """
    block = r'/^if .*"\$SCRATCH" .*; then/,/^[[:space:]]*} >/p'
    echoes = r'^[[:space:]]*echo "[A-Z][A-Z0-9_]*_PORT=[0-9]+"[[:space:]]*$'
    res = remote.shell(cfg, f"sed -n {shlex.quote(block)} {_source_file(cfg, 'stack.sh')} | "
                       f"grep -E {shlex.quote(echoes)}", timeout=30)
    ports = {name: int(port) for name, port in
             re.findall(r'^\s*echo "([A-Z][A-Z0-9_]*_PORT)=([0-9]+)"\s*$', res.stdout, re.M)}
    if not ports:
        ports = dict(SCRATCH_PORT_DEFAULTS)
    # Keep existing explicit endpoint configuration working while following new scratch defaults.
    for name, value in (("GATEWAY_CONTAINER_PORT", cfg.gateway_port), ("NAKAMA_HTTP_PORT", cfg.nakama_port),
                        ("GAMESERVER_METRICS_PORT", cfg.status_port), ("GAMESERVER_CONTAINER_PORT", cfg.game_port),
                        ("GATEWAY_METRICS_PORT", cfg.gateway_metrics_port)):
        if value != SCRATCH_PORT_DEFAULTS[name]:
            ports[name] = value
    ports.update(cfg.stack_ports)
    return ports


def forward_ports(cfg: LabConfig) -> list[int]:
    """Local ports the SSH forwards carry in external mode: /status, the gateway metrics, and the services
    named in `stack_forward`."""
    ports = [cfg.status_port, cfg.gateway_metrics_port]
    if "gateway" in cfg.stack_forwards:
        ports.append(cfg.gateway_port)
    if "nakama" in cfg.stack_forwards:
        ports.append(cfg.nakama_port)
    return ports


def _probe(cfg: LabConfig, command: str, timeout: float):
    """remote.shell for a health probe: an unreachable host is a failed probe (exit 255), not an exception,
    so wait loops keep polling."""
    try:
        return remote.shell(cfg, command, timeout=timeout)
    except remote.RemoteError as exc:
        return subprocess.CompletedProcess([], 255, "", str(exc))


SCRATCH_PREFIX = "rpgs-"


def is_scratch_name(cfg: LabConfig, name: str) -> bool:
    """True only for a scratch-stack container name. The prefix itself must be a scratch prefix,
    so a misconfigured `container_prefix` ("rpg-", "") can never widen the filter to the
    developer's default stack (`rpg-*`)."""
    prefix = cfg.container_prefix or ""
    return prefix.startswith(SCRATCH_PREFIX) and name.startswith(prefix)


def assert_scratch_name(cfg: LabConfig, name: str) -> None:
    if not is_scratch_name(cfg, name):
        raise StackError(f"refusing to act on container '{name}': only {SCRATCH_PREFIX}* (the scratch stack) is ours")


COMPOSE_PROJECT_LABEL = "com.docker.compose.project"
COMPOSE_SERVICE_LABEL = "com.docker.compose.service"
# The compose services of the scratch stack (rpg-mmo-server backend/deploy/docker-compose.yml). Every docker command
# that acts on one container addresses the container ID these resolve to (scratch_container_id), never a container
# name: a name is looked up again by docker at each command, and a prefix says nothing about who owns the container.
GAMESERVER_SERVICE = "gameserver-dotnet"   # native.SERVICE
REDIS_SERVICE = "redis"
GATEWAY_SERVICE = "gateway"
_CONTAINER_ID = re.compile(r"[0-9a-f]{12,64}")


class ContainerLookupError(StackError):
    """`docker ps` itself could not run or failed: no container was resolved. A probe (redis_cli) treats it as a failed
    probe; every action stops on it like on any StackError."""


def scratch_container_id(cfg: LabConfig, service: str, *, action: str, missing_ok: bool = False,
                         shell=None) -> str | None:
    """The ID of the one container of compose service `service` in the scratch project (rpg-mmo-scratch).

    One read-only `docker ps` filtered on the compose project and service labels, in WSL or on the stack host
    (`shell(command, timeout)` replaces remote.shell for a caller with its own runner, e.g. netem). Exactly one ID ->
    it is returned; none -> StackError, or None with `missing_ok`; two or more -> StackError, always; a failed
    docker ps -> ContainerLookupError. `action` completes the refusal ("refusing to <action>"). Resolve right before
    the command that uses the ID and never keep it across a compose recreate or a restart."""
    from . import native
    where = f"service {service} in compose project {native.SCRATCH_PROJECT}"
    command = (f"docker ps --all --quiet --no-trunc --filter label={COMPOSE_PROJECT_LABEL}={native.SCRATCH_PROJECT} "
               f"--filter label={COMPOSE_SERVICE_LABEL}={service}")
    run = shell or (lambda text, timeout: remote.shell(cfg, text, timeout=timeout))
    try:
        res = run(command, 60)
    except (remote.RemoteError, OSError, subprocess.SubprocessError) as exc:
        raise ContainerLookupError(f"cannot list the containers of {where}; refusing to {action}: "
                                   f"{remote.redact(cfg, str(exc))}") from exc
    if res.returncode != 0:
        raise ContainerLookupError(f"cannot list the containers of {where} (exit {res.returncode}: "
                                   f"{remote.redact(cfg, (res.stderr or res.stdout or '').strip()[:200])}); "
                                   f"refusing to {action}")
    ids = (res.stdout or "").split()
    if any(not _CONTAINER_ID.fullmatch(cid) for cid in ids):
        raise StackError(f"unexpected docker ps output for {where} "
                         f"('{remote.redact(cfg, (res.stdout or '').strip()[:120])}'); refusing to {action}")
    if len(ids) > 1:
        raise StackError(f"{len(ids)} containers of {where}, expected one; refusing to {action}")
    if not ids:
        if missing_ok:
            return None
        raise StackError(f"no container of {where}; refusing to {action}")
    return ids[0]


def _port_open(port: int, host: str = "127.0.0.1") -> bool:
    with socket.socket(socket.AF_INET, socket.SOCK_STREAM) as s:
        s.settimeout(0.5)
        return s.connect_ex((host, port)) == 0


def scratch_containers(cfg: LabConfig) -> dict:
    """{name: status} of the scratch project's containers."""
    res = remote.shell(cfg, "docker ps -a --format '{{.Names}}\t{{.Status}}'", timeout=60)
    if res.returncode != 0:
        where = "on the stack host" if cfg.external else "inside WSL"
        detail = remote.redact(cfg, (res.stderr or res.stdout).strip()[:400])
        raise StackError(f"docker is not reachable {where}: " + detail)
    out = {}
    for line in res.stdout.splitlines():
        if "\t" in line:
            name, status = line.split("\t", 1)
            if is_scratch_name(cfg, name):
                out[name] = status
    return out


def _add_check(report: dict, check_id: str, ok: bool, host: str, detail: str) -> None:
    """One preflight row: `host` says where the check ran ("client" = this PC, "server" = the stack host)."""
    report["checks"].append({"id": check_id, "ok": bool(ok), "host": host, "detail": detail})


def preflight(cfg: LabConfig) -> dict:
    """Docker reachable; scratch ports either free or held by the scratch stack itself.

    `checks` lists every check with the host it ran on; the other keys are the same in both modes."""
    report = {"docker": False, "conflicts": [], "scratch_running": [], "host": remote.describe(cfg), "checks": []}
    containers = scratch_containers(cfg)
    report["docker"] = True
    _add_check(report, "docker", True, "server" if cfg.external else "client",
               "docker reachable" + (" on the stack host" if cfg.external else " inside WSL"))
    running = [n for n, s in containers.items() if s.startswith("Up")]
    report["scratch_running"] = running
    if cfg.external:
        _preflight_external(cfg, report, running)
        return report
    owned = bool(running)
    if cfg.native:
        from . import native
        report["native_server_pid"] = native.running(cfg)
        owned = owned or report["native_server_pid"] is not None
    for port, what in ((cfg.gateway_port, "gateway"), (cfg.nakama_port, "nakama"), (cfg.status_port, "gameserver status")):
        busy = _port_open(port) and not owned
        _add_check(report, f"port-{what.split()[0]}", not busy, "client",
                   f"{what} port {port} " + ("in use by something else" if busy else "free or held by the scratch stack"))
        if busy:
            report["conflicts"].append(f"port {port} ({what}) is in use and no {cfg.container_prefix}* container is running")
    if not (cfg.deploy_dir / "stack.sh").exists():
        raise StackError(f"stack.sh not found under {cfg.deploy_dir} (set server_repo)")
    stack_sh = (cfg.deploy_dir / "stack.sh").read_text(encoding="utf-8", errors="replace")
    if "STACK_SCRATCH_EXTRA_ENV" not in stack_sh:
        raise StackError(
            f"{cfg.deploy_dir / 'stack.sh'} predates STACK_SCRATCH_EXTRA_ENV (rpg-mmo-server branch "
            "feat/testlab/autonomous-playtest); scenario server settings could not be applied")
    for name in (cfg.gameserver_container, cfg.redis_container):
        assert_scratch_name(cfg, name)
    if b"\r\n" in (cfg.deploy_dir / "stack.sh").read_bytes():
        raise StackError(f"{cfg.deploy_dir / 'stack.sh'} has CRLF line endings; bash in WSL cannot run it")
    _add_check(report, "stack-sh", True, "client", "stack.sh present, has STACK_SCRATCH_EXTRA_ENV, LF line endings")
    return report


def _listening_ports(cfg: LabConfig) -> set[tuple[str, int]] | None:
    """(protocol, port) listeners on the stack host (`ss`), or None when `ss` is unavailable."""
    res = remote.shell(cfg, "ss -Hlntu", timeout=30)
    if res.returncode != 0:
        return None
    ports = set()
    for line in res.stdout.splitlines():
        fields = line.split()
        if len(fields) >= 5 and fields[0] in ("tcp", "udp") and fields[4].rsplit(":", 1)[-1].isdigit():
            ports.add((fields[0], int(fields[4].rsplit(":", 1)[-1])))
    return ports


def _scratch_published_ports(cfg: LabConfig) -> set[tuple[str, int]]:
    """(protocol, host port) published by scratch containers (`docker ps` port column)."""
    res = remote.shell(cfg, "docker ps --format '{{.Names}}\t{{.Ports}}'", timeout=60)
    ports = set()
    if res.returncode != 0:
        return ports
    for line in res.stdout.splitlines():
        name, _, published = line.partition("\t")
        if is_scratch_name(cfg, name):
            for first, last, protocol in re.findall(r":(\d+)(?:-(\d+))?->\d+(?:-\d+)?/(tcp|udp)\b", published):
                ports.update((protocol, port) for port in range(int(first), int(last or first) + 1))
    return ports


def _preflight_external(cfg: LabConfig, report: dict, running: list) -> None:
    """The checks of an external stack: the server checkout on the stack host, its ports, the local forward ports."""
    for name in (cfg.gameserver_container, cfg.redis_container):
        assert_scratch_name(cfg, name)
    stack_sh = _source_file(cfg, "stack.sh")
    probe = (f"test -f {stack_sh} && echo present; "
             f"grep -q STACK_SCRATCH_EXTRA_ENV {stack_sh} && echo extra-env; "
             f"grep -q $'\\r' {stack_sh} || echo lf")
    res = remote.shell(cfg, probe, timeout=60)
    marks = set(res.stdout.split())
    where = f"{source_deploy_dir(cfg)}/stack.sh"
    if "present" not in marks:
        raise StackError(f"stack.sh not found at {where} on the stack host (set stack_remote_dir)")
    if "extra-env" not in marks:
        raise StackError(f"{where} on the stack host predates STACK_SCRATCH_EXTRA_ENV (rpg-mmo-server branch "
                         "feat/testlab/autonomous-playtest); scenario server settings could not be applied")
    if "lf" not in marks:
        raise StackError(f"{where} on the stack host has CRLF line endings; bash cannot run it")
    _add_check(report, "stack-sh", True, "server", "stack.sh present, has STACK_SCRATCH_EXTRA_ENV, LF line endings")

    listening = _listening_ports(cfg)
    ours = _scratch_published_ports(cfg) if running else set()
    names = {"GATEWAY_CONTAINER_PORT": ("gateway", "gateway"), "NAKAMA_HTTP_PORT": ("nakama", "nakama"),
             "GAMESERVER_METRICS_PORT": ("gameserver", "gameserver status"),
             "GAMESERVER_CONTAINER_PORT": ("game", "game server")}
    for name, port in _external_stack_ports(cfg).items():
        protocol = "udp" if name == "GAMESERVER_CONTAINER_PORT" else "tcp"
        label = name.removesuffix("_PORT").lower().replace("_", "-")
        check_name, what = names.get(name, (label, label.replace("-", " ")))
        what += f" ({protocol.upper()})"
        endpoint = (protocol, port)
        check_id = f"port-{check_name}"
        if listening is None:
            _add_check(report, check_id, False, "server",
                       f"{what} port {port}: ss is not available, ownership not verified")
        elif endpoint in listening and endpoint not in ours:
            _add_check(report, check_id, False, "server",
                       f"{what} port {port} is held by something other than the scratch stack")
            report["conflicts"].append(f"port {port} ({what}) on the stack host is held by something other than a "
                                       f"{cfg.container_prefix}* container")
        else:
            _add_check(report, check_id, True, "server",
                       f"{what} port {port} " + ("held by the scratch stack" if endpoint in listening else "free"))

    for port in forward_ports(cfg):
        mine = remote.FORWARDS.held and port in remote.FORWARDS.ports
        busy = remote._port_open(port) and not mine
        _add_check(report, f"forward-{port}", not busy, "client",
                   f"local forward port {port} " + ("in use by something else" if busy else "free"))
        if busy:
            report["conflicts"].append(f"local port {port} is in use (a local scratch stack, a native server or another "
                                       "forward holds it): it cannot be forwarded from the stack host")


def lab_secrets(cfg: LabConfig) -> dict:
    """Secrets the LAB owns for its scratch stack, generated once and kept under runs_root.

    The lab never reads a backend/deploy/.env (secrets gate). A local scratch stack inherits the server
    worktree's .env and an external one the .env.example defaults of its scratch copy; these secrets, appended
    last through STACK_SCRATCH_EXTRA_ENV, win over both, so the lab can hand them to the headless load
    generator (-join direct) without ever opening that file.
    """
    import secrets as _secrets
    path = cfg.runs_root / "stack" / "secrets.json"
    data = util.read_json(path, default=None)
    if not data:
        data = {"JWT_SECRET": "testlab-" + _secrets.token_hex(24),
                "JOIN_TOKEN_SECRET": "testlab-join-" + _secrets.token_hex(24)}
        util.write_json(path, data)
    return data


def advertised_game_addr(cfg: LabConfig, map_id: str = "map_01") -> str:
    """The UDP address the game server advertises (servers:id hash), reachable from Windows."""
    for line_no, line in enumerate(redis_cli(cfg, f"hget servers:id:gs-dotnet-{map_id} addr")):
        if ":" in line:
            return line.strip()
    raise StackError(f"servers:id:gs-dotnet-{map_id} has no addr")


def trace_estimate_bytes(scenario: dict) -> int:
    """Upper estimate of the three trace files of one run: bytes per player-second x players x the seconds the
    server runs with them (start delay + duration + finish grace) x a safety factor of 2."""
    from . import scenarios
    defaults = scenarios.DEFAULTS
    clients = int(scenario.get("clients", defaults["clients"]))
    bots = int((scenario.get("bots") or {}).get("players", 0))
    seconds = (float(scenario.get("duration_s", defaults["duration_s"]))
               + float(scenario.get("start_delay_s", defaults["start_delay_s"]))
               + float(scenario.get("finish_grace_s", FINISH_GRACE_DEFAULT_S)))
    return int(TRACE_BYTES_PER_PLAYER_S * (clients + bots) * seconds * TRACE_SAFETY_FACTOR)


def trace_store(scenario: dict, cfg: LabConfig | None = None) -> str:
    """Where the scenario's trace is written: "tmpfs" (the container's /tmp), "bind" (a host directory mounted at
    /trace, external stack only) or "native" (a host file). A local docker run keeps the tmpfs and is refused
    when the estimate does not fit it: the writer would drop rows silently once the tmpfs is full."""
    if cfg is not None and cfg.native:
        return "native"
    estimate = trace_estimate_bytes(scenario)
    if estimate <= TRACE_TMPFS_BUDGET or cfg is None:
        return "tmpfs"
    if cfg.external:
        return "bind"
    raise StackError(
        f"the snapshot trace of this run is estimated at {estimate / 1048576:.1f} MiB, over the {TRACE_TMPFS_BUDGET // 1048576} MiB "
        "budget of the game server's 16 MiB tmpfs /tmp (the writer would drop every row after it is full). A trace "
        "this long needs an external stack (stack_mode external: a bind-mounted trace directory) or --server-mode "
        "native; or shorten --duration.")


def env_for(scenario: dict, cfg: LabConfig | None = None) -> dict:
    env = dict(ALWAYS_ENV)
    if cfg is not None:
        env.update(lab_secrets(cfg))
        if cfg.external:
            env["GAMESERVER_PUBLIC_ADDR"] = f"{cfg.stack_public_host}:{cfg.game_port}"
    if scenario.get("map"):
        env["GAMESERVER_MAP_ID"] = scenario["map"]
        # Pinned here because .env.scratch starts from an env file the lab does not control (the local
        # worktree's .env, or the external copy's .env.example), which may pin GAMESERVER_ID to map_01's id
        # whatever map the server actually runs.
        env["GAMESERVER_ID"] = f"gs-dotnet-{scenario['map']}"
    if scenario.get("seed") is not None:
        env["GAMESERVER_ENEMY_SEED"] = str(scenario["seed"])
    for k, v in (scenario.get("server_env") or {}).items():
        env[str(k)] = str(v)
    if scenario.get("snapshot_trace"):
        # The store is part of the env, so the env hash differs per store and a reuse never mixes them.
        env["GAMESERVER_SNAPSHOT_TRACE"] = TRACE_BIND_PATH if trace_store(scenario, cfg) == "bind" else SNAPSHOT_TRACE_PATH
    if cfg is not None and cfg.external:
        env.update(cfg.stack_ports)
    return env


def compose_forwards(cfg: LabConfig, var: str) -> bool:
    """The compose file passes `var` into the containers (the game server's environment is an
    explicit list, so a setting compose does not forward never reaches the server)."""
    if cfg.external:
        res = remote.shell(cfg, f"cat {_source_file(cfg, 'docker-compose.yml')}", timeout=30)
        if res.returncode != 0:
            return False
        text = res.stdout
    else:
        try:
            text = (cfg.deploy_dir / "docker-compose.yml").read_text(encoding="utf-8", errors="replace")
        except OSError:
            return False
    return re.search(rf"^\s*-?\s*{re.escape(var)}\s*[:=]", text, re.M) is not None


def _trace_host_path(cfg: LabConfig, container_path: str) -> str:
    """The file a bind-mounted trace path has on the stack host (<deploy dir>/.testlab-trace/<name>)."""
    return f"{remote_deploy_dir(cfg)}/{TRACE_HOST_DIR_NAME}/{container_path[len(TRACE_MOUNT) + 1:]}"


def _file_result(cfg: LabConfig, local: Path, error: str | None) -> dict:
    """One trace file's outcome. A failed or absent file leaves no partial copy behind."""
    if error is None and not local.exists():
        error = "the file was copied but is missing"
    if error is not None:
        local.unlink(missing_ok=True)
        return {"copied": False, "bytes": None, "error": remote.redact(cfg, error)}
    return {"copied": True, "bytes": local.stat().st_size, "error": None}


def _exec_error(cfg: LabConfig, cid: str, container_path: str, res) -> str:
    detail = (res.stderr or res.stdout).strip()[:200]
    return f"{container_path} is not in {cfg.gameserver_container} ({cid[:12]}) (exit {res.returncode}: {detail})"


def _fetch_file_local(cfg: LabConfig, cid: str, container_path: str, local: Path) -> dict:
    """`docker exec <ID> cat` into `local` (a WSL path of this PC) through the local WSL distro."""
    res = remote.shell(cfg, f"docker exec {cid} cat {shlex.quote(container_path)} "
                            f"> '{util.to_wsl_path(local)}'", timeout=300)
    return _file_result(cfg, local, None if res.returncode == 0 else _exec_error(cfg, cid, container_path, res))


def _fetch_file_exec_external(cfg: LabConfig, cid: str, container_path: str, local: Path) -> dict:
    """`docker exec <ID> cat` into a temporary file on the stack host (docker cp cannot read the container's tmpfs),
    scp it to `local`, remove the temporary file."""
    tmp_path = f"/tmp/testlab-trace-{uuid.uuid4().hex[:12]}.csv"
    tmp = shlex.quote(tmp_path)
    error = None
    try:
        res = remote.shell(cfg, f"docker exec {cid} cat {shlex.quote(container_path)} > {tmp}", timeout=300)
        if res.returncode != 0:
            error = _exec_error(cfg, cid, container_path, res)
        else:
            remote.copy_from(cfg, tmp_path, local, timeout=300)
    except remote.RemoteError as exc:
        error = str(exc)
    finally:
        try:
            remote.shell(cfg, f"rm -f {tmp}", timeout=30)
        except remote.RemoteError:
            pass
    return _file_result(cfg, local, error)


def _fetch_file_bind(cfg: LabConfig, cid: str | None, container_path: str, local: Path) -> dict:
    """scp straight from the bind-mounted host directory: no docker involved, no size limit (`cid` is unused)."""
    error = None
    try:
        remote.copy_from(cfg, _trace_host_path(cfg, container_path), local, timeout=1800)
    except remote.RemoteError as exc:
        error = f"{container_path} (bind-mounted {TRACE_HOST_DIR_NAME}): {exc}"
    return _file_result(cfg, local, error)


def fetch_snapshot_trace(cfg: LabConfig, dest: Path, container_path: str | None = None) -> dict:
    """Copy the server's snapshot trace, all three files, into the run dir (`dest`, `dest`.delivery.csv, `dest`.kcp.csv).

    `container_path` is the GAMESERVER_SNAPSHOT_TRACE the server ran with (None: the tmpfs default). A path under
    /trace was bind-mounted from the stack host and is read there; any other is read inside the container with
    `docker exec <ID> cat`, the ID resolved once for the three files (scratch_container_id: the scratch project's game
    server, never a name). Native: the host file. Never `docker cp`: it cannot read a tmpfs.
    A file that cannot be copied is listed in `missing` with its error and leaves no partial file; a missing main
    file makes `copied` false (the run is then INCONCLUSIVE). A missing sibling is judged by provenance, which
    knows from the writer counters whether that writer was on."""
    if cfg.native:
        from . import native
        return native.fetch_snapshot_trace(cfg, dest)
    dest.parent.mkdir(parents=True, exist_ok=True)
    path = container_path or SNAPSHOT_TRACE_PATH
    bind = path.startswith(TRACE_MOUNT + "/")
    if bind and not cfg.external:
        raise StackError(f"{path} is a bind-mounted trace path; only an external stack mounts {TRACE_MOUNT}")
    # The bind path reads a host directory and never touches the container.
    cid = None if bind else scratch_container_id(cfg, GAMESERVER_SERVICE, action="read the snapshot trace from it")
    fetch_one = _fetch_file_bind if bind else _fetch_file_exec_external if cfg.external else _fetch_file_local
    files = {}
    for suffix in TRACE_SUFFIXES:
        name = dest.name + suffix
        files[name] = fetch_one(cfg, cid, path + suffix, dest.with_name(name))
    main = files[dest.name]
    result = {"store": "bind" if bind else "tmpfs", "container_path": path, "copied": main["copied"],
              "path": str(dest) if main["copied"] else None, "bytes": main["bytes"],
              "error": None if main["copied"] else f"server/{dest.name}: {main['error']}",
              "files": files, "missing": [name for name, entry in files.items() if not entry["copied"]]}
    if cfg.external:
        result["host"] = "server"
    return result


# The server's trace writers (rpg-mmo-server backend/gameserver-dotnet/GameServer/Observability/CsvTraceWriter.cs)
# flush their ring every CsvTraceWriter.FlushIntervalMs = 250 ms (FlushLoop) and add to rows_written only after
# `_writer.Flush()` returned (FlushPending): rows_written counts rows already in the file.
TRACE_FLUSH_INTERVAL_S = 0.25
TRACE_QUIET_WAIT_S = 2 * TRACE_FLUSH_INTERVAL_S    # before the first quiet read: more than one flush cycle
TRACE_QUIET_POLL_S = 2 * TRACE_FLUSH_INTERVAL_S    # between two quiet reads: at least one whole flush cycle
TRACE_QUIET_MAX_POLLS = 8
TRACE_FETCH_MAX_COPIES = 3


def _stat_sizes(paths: dict, res) -> dict | None:
    """{name: bytes, None for an absent file} from `stat -c '%n %s' <paths>`; None when stat could not run.
    stat prints the files it found and exits 1 when one of them is absent."""
    by_path = {}
    for line in (res.stdout or "").splitlines():
        path, _, size = line.rpartition(" ")
        if size.isdigit():
            by_path[path] = int(size)
    if res.returncode not in (0, 1):
        return None
    if res.returncode == 1 and not by_path and "No such file" not in (res.stderr or ""):
        return None     # the command itself failed (e.g. the container is not running), not a missing file
    return {name: by_path.get(path) for name, path in paths.items()}


def trace_file_sizes(cfg: LabConfig, dest: Path, container_path: str | None = None) -> dict | None:
    """The size in place of each trace file, keyed like fetch_snapshot_trace's `files` (dest.name + suffix): bytes, or
    None for a file that does not exist. None when the sizes could not be read (never raises).

    tmpfs: `docker exec <ID> stat` in the scratch game server; bind store: `stat` of the host directory on the stack
    host; native: the host files."""
    names = {suffix: dest.name + suffix for suffix in TRACE_SUFFIXES}
    try:
        if cfg.native:
            from . import native
            sizes = native.trace_sizes(cfg)
            return {names[suffix]: sizes.get(suffix) for suffix in TRACE_SUFFIXES}
        path = container_path or SNAPSHOT_TRACE_PATH
        if path.startswith(TRACE_MOUNT + "/"):
            if not cfg.external:
                return None
            paths = {names[suffix]: _trace_host_path(cfg, path + suffix) for suffix in TRACE_SUFFIXES}
            prefix = "stat"
        else:
            paths = {names[suffix]: path + suffix for suffix in TRACE_SUFFIXES}
            cid = scratch_container_id(cfg, GAMESERVER_SERVICE, action="read the trace file sizes in it")
            prefix = f"docker exec {cid} stat"
        res = remote.shell(cfg, f"{prefix} -c '%n %s' " + " ".join(shlex.quote(p) for p in paths.values()), timeout=60)
    except (StackError, remote.RemoteError, OSError, subprocess.SubprocessError):
        return None
    return _stat_sizes(paths, res)


def _bytes_text(value) -> str:
    return "absent" if value is None else f"{value} B"


def fetch_snapshot_trace_consistent(cfg: LabConfig, dest: Path, container_path: str | None = None,
                                    read_counters=None, *, attempts: int = TRACE_FETCH_MAX_COPIES,
                                    max_polls: int = TRACE_QUIET_MAX_POLLS) -> dict:
    """The final trace fetch: `fetch_snapshot_trace` taken while the writers are quiet, checked after the copy.

    The runner calls it after the players have left. The server keeps its writers open (the tmpfs cannot be frozen:
    stopping the container loses it and `docker pause` blocks `docker exec`), so each attempt:
    1. Quiet phase: wait TRACE_QUIET_WAIT_S, then read the writer counters (`read_counters`, /status) and the file
       sizes in place (trace_file_sizes), sleep TRACE_QUIET_POLL_S (more than one flush interval), read both again;
       quiet when two consecutive reads are equal and known. At most `max_polls` comparisons.
    2. Copy the three files (fetch_snapshot_trace).
    3. Read counters and sizes again. The copy moved when the counters or the sizes differ from the quiet read, or a
       copied file's size differs from its size in place; a moved copy is repeated, each copy after a new quiet
       phase, up to `attempts` copies in total.
    The last attempt's result carries `quiet`, `quiet_polls`, `fetch_attempts`, `stable` (copied after a quiet phase,
    nothing moved, every size known and equal), `final_status` (the counters after the copy), `sizes_before` (the
    quiet read) / `sizes_after`, `rows_moved_during_copy` per writer (rows_written after the copy minus at the quiet
    read), `unstable_reasons` and `tail_check` (provenance.trace_tail_check against `final_status`). Provenance grades
    a copy that is not stable INCONCLUSIVE with the row delta.

    `read_counters` returns the writer counters dict (or None); an exception counts as None. A main file that could
    not be copied is not retried: the error is not a race."""
    from . import provenance

    def read():
        if read_counters is None:
            return None
        try:
            return read_counters()
        except Exception:  # an unreadable /status must not stop the fetch
            return None

    def sample() -> dict:
        return {"counters": read(), "sizes": trace_file_sizes(cfg, dest, container_path)}

    def known(state: dict) -> bool:
        return state["counters"] is not None and state["sizes"] is not None

    polls_max = max(1, max_polls)
    result: dict = {}
    for attempt in range(1, max(1, attempts) + 1):
        time.sleep(TRACE_QUIET_WAIT_S)
        quiet_read, quiet, polls = sample(), False, 0
        while polls < polls_max:
            time.sleep(TRACE_QUIET_POLL_S)
            polls += 1
            current = sample()
            if known(current) and current == quiet_read:
                quiet = True
                break
            quiet_read = current
        result = fetch_snapshot_trace(cfg, dest, container_path)
        after = sample()

        reasons, moved = [], False
        if not quiet:
            reasons.append(f"the writers did not go quiet within {polls} polls {TRACE_QUIET_POLL_S:g} s apart")
        if quiet_read["counters"] is None or after["counters"] is None:
            reasons.append("the writer counters could not be read")
        elif after["counters"] != quiet_read["counters"]:
            moved = True
            reasons.append("the writer counters moved across the copy")
        if quiet_read["sizes"] is None or after["sizes"] is None:
            reasons.append("the trace file sizes in place could not be read")
        else:
            changed = [name for name in after["sizes"] if after["sizes"][name] != quiet_read["sizes"].get(name)]
            if changed:
                moved = True
                reasons.append("file sizes in place changed across the copy: " + ", ".join(
                    f"{name} {_bytes_text(quiet_read['sizes'].get(name))} -> {_bytes_text(after['sizes'][name])}"
                    for name in changed))
            local = {name: entry.get("bytes") for name, entry in (result.get("files") or {}).items()}
            differ = [name for name in local if local[name] != after["sizes"].get(name)]
            if differ:
                moved = True
                reasons.append("a copy differs from the file in place: " + ", ".join(
                    f"{name} copied {_bytes_text(local[name])}, in place {_bytes_text(after['sizes'].get(name))}"
                    for name in differ))
        copied = bool(result.get("copied"))
        stable = copied and not reasons
        tail = provenance.trace_tail_check(dest, result, after["counters"]) if copied else {}
        result.pop("final_status", None)
        if after["counters"]:
            result["final_status"] = after["counters"]
        result.update({"tail_check": tail, "fetch_attempts": attempt, "stable": stable, "quiet": quiet,
                       "quiet_polls": polls, "sizes_before": quiet_read["sizes"], "sizes_after": after["sizes"],
                       "rows_moved_during_copy": provenance.rows_moved(quiet_read["counters"], after["counters"]),
                       "unstable_reasons": reasons})
        if not copied or stable or not moved:
            break   # a missing main file is not a race; nothing moved: another copy would read the same bytes
    return result


def _env_hash(env: dict) -> str:
    return hashlib.sha256(json.dumps(env, sort_keys=True).encode()).hexdigest()[:16]


def _shown_env(cfg: LabConfig, env: dict) -> dict:
    """The env as recorded in stack.json: secrets and the public address are masked."""
    shown = {}
    for key, value in env.items():
        if "SECRET" in key:
            shown[key] = "<lab secret>"
        elif cfg.external and key == "GAMESERVER_PUBLIC_ADDR":
            shown[key] = f"<stack public host>:{cfg.game_port}"
        else:
            shown[key] = value
    return shown


def ensure(cfg: LabConfig, env: dict, *, build: bool, log_path: Path, force_restart_gameserver: bool,
           trace_estimate: int | None = None) -> dict:
    """Bring the scratch stack to `env`. Returns a record of what was done (for stack.json).

    `trace_estimate` (trace_estimate_bytes of the scenario) sizes the free-space check of a bind-mounted trace."""
    if cfg.external:
        return ensure_external(cfg, env, build=build, log_path=log_path,
                               force_restart_gameserver=force_restart_gameserver, trace_estimate=trace_estimate)
    if cfg.native:
        return ensure_native(cfg, env, build=build, log_path=log_path, force_restart_gameserver=force_restart_gameserver)
    from . import native
    switched = native.stop(cfg)      # a native server of an earlier run would hold the status and game ports
    state_dir = cfg.runs_root / "stack"
    state_dir.mkdir(parents=True, exist_ok=True)
    env_file = state_dir / "extra.env"
    state_path = state_dir / "state.json"
    wanted = _env_hash(env)
    state = util.read_json(state_path, default={}) or {}
    shown = {k: ("<lab secret>" if "SECRET" in k else v) for k, v in env.items()}
    record = {"env": shown, "env_hash": wanted, "actions": [], "server_repo": str(cfg.server_repo),
              "server_runtime": "docker"}
    if switched:
        record["actions"].append(switched + " (switching to the container game server)")
        state = {}      # the backing services were started without a container game server: recreate the stack

    healthy = health(cfg)["ok"]
    same = state.get("env_hash") == wanted and state.get("server_repo") == str(cfg.server_repo)
    if healthy and same and not build:
        record["actions"].append("reused healthy scratch stack (settings unchanged)")
    else:
        with open(env_file, "w", encoding="utf-8", newline="\n") as fh:
            for k, v in sorted(env.items()):
                fh.write(f"{k}={v}\n")
        flags = "" if build else " --no-build"
        revision = ""
        if build and supports_git_revision(cfg):
            # Stamp the image with the source it is built from (org.opencontainers.image.revision),
            # so provenance can prove the running container is that commit.
            sha = server_head(cfg)
            if sha:
                revision = f"STACK_GIT_REVISION='{sha}' "
                record["stamped_revision"] = sha
        cmd = (f"cd '{util.to_wsl_path(cfg.deploy_dir)}' && "
               f"{revision}STACK_SCRATCH_EXTRA_ENV='{util.to_wsl_path(env_file)}' ./stack.sh --scratch up{flags}")
        started = util.mono()
        res = remote.shell(cfg, cmd, timeout=3600)
        log_path.parent.mkdir(parents=True, exist_ok=True)
        log_path.write_text(res.stdout + "\n--- stderr ---\n" + res.stderr, encoding="utf-8")
        record["actions"].append(f"stack.sh --scratch up{flags} exit={res.returncode} in {util.mono() - started:.1f}s"
                                 f" ({'settings changed' if not same else 'stack unhealthy' if not healthy else 'build requested'})")
        if res.returncode != 0:
            raise StackError(f"stack.sh --scratch up failed (exit {res.returncode}); log: {log_path}")
        util.write_json(state_path, {"env_hash": wanted, "server_repo": str(cfg.server_repo), "env": shown})
        force_restart_gameserver = False  # just (re)created

    if force_restart_gameserver:
        restart_gameserver(cfg)
        record["actions"].append(f"docker restart {cfg.gameserver_container} (fresh world for this scenario)")

    wait_ready(cfg, env.get("GAMESERVER_MAP_ID", "map_01"), timeout=120)
    record["health"] = health(cfg)
    return record


def _scratch_step(cfg: LabConfig, command: str, what: str, timeout: float = 60):
    """One command of the scratch copy setup on the stack host; a failure names the step and stops the run."""
    try:
        res = remote.shell(cfg, command, timeout=timeout)
    except remote.RemoteError as exc:
        raise StackError(f"scratch deploy copy: {what} could not run on the stack host: {exc}") from exc
    if res.returncode != 0:
        raise StackError(f"scratch deploy copy: {what} failed (exit {res.returncode}): "
                         + remote.redact(cfg, (res.stderr or res.stdout).strip()[:300]))
    return res


def _scratch_refusal(detail: str) -> StackError:
    return StackError(f"scratch deploy copy: {detail}; refusing to start the scratch stack: {SHARED_ENV_RISK}")


def _prepare_scratch_deploy(cfg: LabConfig, record: dict) -> None:
    """Refresh the lab-owned scratch copy of backend/deploy (remote_deploy_dir) from the server checkout, without
    its .env, and give it a `.env` made from its `.env.example` (mode 0600).

    stack.sh --scratch writes `.env.scratch` from the `.env` of the directory it runs in (`cat .env`); run in the
    checkout's deploy directory it would inherit the stack host's shared .env. The source .env is never read,
    copied or sourced: tar --exclude never opens an excluded file. Fails closed (StackError naming the shared .env
    risk, before any stack.sh runs) when the copy is a symlink or resolves to the source directory, when the copied
    .env.example is missing or not a regular file (stack.sh would make .env some other way), when a non-comment
    line of the copied stack.sh names deploy/.env, or when the copy's .env is not a regular file after the write.
    The lab's generated secrets still arrive through STACK_SCRATCH_EXTRA_ENV, appended last, so they win over the
    .env.example defaults."""
    src, dst = source_deploy_dir(cfg), remote_deploy_dir(cfg)
    qsrc, qdst = shlex.quote(src), shlex.quote(dst)
    # 1. The copy is a directory of its own: never a symlink (checked before mkdir, which would follow it) and never
    #    the source directory under another name.
    guard = _scratch_step(cfg, f"if [ -L {qdst} ]; then echo link; exit 0; fi; umask 077 && mkdir -p {qdst} && "
                               f'echo "src=$(realpath -e {qsrc})" && echo "dst=$(realpath -e {qdst})"',
                          "checking the copy directory", 30)
    lines = guard.stdout.splitlines()
    if "link" in lines:
        raise _scratch_refusal(f"{SCRATCH_DEPLOY_NAME} is a symlink")
    real = dict(line.split("=", 1) for line in lines if line.startswith(("src=", "dst=")))
    if not real.get("src") or not real.get("dst"):
        raise _scratch_refusal(f"cannot resolve the real paths of deploy and {SCRATCH_DEPLOY_NAME}")
    if real["src"] == real["dst"]:
        raise _scratch_refusal(f"{SCRATCH_DEPLOY_NAME} resolves to the server checkout's deploy directory")
    # 2. Refresh: the tree without the excluded files and the plugin, then the plugin alone unless the copy's is
    #    newer (SCRATCH_PLUGIN), then .env.example alone (the .env.* pattern excludes it). -p keeps the source modes
    #    (the containers read the bind-mounted files as other users); the copy root itself stays 0700
    #    (--no-overwrite-dir; the plugin archive has no directory member, and GNU tar refuses --no-overwrite-dir with
    #    --keep-newer-files). The refresh is additive: a file deleted in the checkout stays in the copy.
    excludes = " ".join(f"--exclude={shlex.quote(p)}" for p in (*SCRATCH_COPY_EXCLUDES, SCRATCH_PLUGIN))
    untar = f"tar -xpf - --no-overwrite-dir -C {qdst}"
    plugin = shlex.quote(SCRATCH_PLUGIN)
    refresh = (f"cd {qsrc} && tar -cf - {excludes} . | {untar} && "
               f"if [ -f {plugin} ]; then tar -cf - {plugin} | tar -xpf - --keep-newer-files -C {qdst}; fi && "
               f"tar -cf - ./.env.example | {untar}")
    _scratch_step(cfg, refresh, "refreshing it from the server checkout (without .env)", 600)
    # 3. What stack.sh will read in the copy.
    check = _scratch_step(cfg, f"cd {qdst} && if [ -f .env.example ] && [ ! -L .env.example ]; then echo example-ok; fi; "
                               f"if [ ! -f stack.sh ]; then echo no-stack-sh; "
                               f"elif grep -vE '^[[:space:]]*#' stack.sh | grep -qE {shlex.quote(SHARED_ENV_REF)}; "
                               "then echo stack-sh-shared-env; else echo stack-sh-clean; fi",
                          "checking the copied .env.example and stack.sh", 30)
    marks = set(check.stdout.split())
    if "example-ok" not in marks:
        raise _scratch_refusal("the copied .env.example is missing or not a regular file (stack.sh would make .env "
                               "some other way)")
    if "stack-sh-clean" not in marks:
        raise _scratch_refusal("the copied stack.sh " + ("is missing" if "no-stack-sh" in marks
                                                         else "names the shared deploy/.env by path"))
    # 4. The copy's .env: a fresh copy of its .env.example, owner-only. rm first: a symlink there is removed, never
    #    followed by the copy.
    write = _scratch_step(cfg, f"cd {qdst} && umask 077 && rm -f .env && cp .env.example .env && chmod 600 .env && "
                               "if [ -f .env ] && [ ! -L .env ]; then echo env-regular; fi",
                          "writing its .env from .env.example", 30)
    if "env-regular" not in write.stdout.split():
        raise _scratch_refusal("the copy's .env is not a regular file after the write")
    record["actions"].append(f"scratch deploy copy refreshed (no shared .env): backend/{SCRATCH_DEPLOY_NAME}, "
                             ".env from .env.example")


def ensure_external(cfg: LabConfig, env: dict, *, build: bool, log_path: Path, force_restart_gameserver: bool,
                    trace_estimate: int | None = None) -> dict:
    """ensure() for a stack on the stack host: the same reuse/up/restart logic, with the extra env file written
    to the remote deploy directory (mode 0600) and the SSH forwards opened before the readiness wait.

    A trace under /trace (trace_store "bind") also gets its host directory, the compose override and a fresh start
    of the game server with the mount (_apply_trace_bind); that start is the run's fresh start."""
    env = {**env, **cfg.stack_ports}
    state_path = cfg.runs_root / "stack" / "state-external.json"
    state_path.parent.mkdir(parents=True, exist_ok=True)
    wanted = _env_hash(env)
    host_fingerprint = hashlib.sha256(cfg.stack_ssh.encode()).hexdigest()[:16]
    state = util.read_json(state_path, default={}) or {}
    shown = _shown_env(cfg, env)
    record = {"env": shown, "env_hash": wanted, "actions": [], "server_repo": cfg.stack_remote_dir,
              "server_runtime": "docker", "stack_host": remote.describe(cfg), "stack_ports": dict(cfg.stack_ports)}
    # deploy_dir: a stack a lab without the scratch copy started from backend/deploy (its state has none) is not
    # reused; the up below runs in the copy and the teardown then finds the files it removes there.
    same = (state.get("env_hash") == wanted and state.get("server_repo") == cfg.stack_remote_dir
            and state.get("host_fingerprint") == host_fingerprint and state.get("deploy_dir") == remote_deploy_dir(cfg))
    healthy = same and not build and health(cfg)["ok"]
    if healthy:
        record["actions"].append("reused healthy scratch stack (settings unchanged)")
    else:
        _prepare_scratch_deploy(cfg, record)
        extra_env = f"{remote_deploy_dir(cfg)}/{EXTRA_ENV_NAME}"
        try:
            remote.write_text(cfg, extra_env, "".join(f"{k}={v}\n" for k, v in sorted(env.items())))
        except remote.RemoteError as exc:
            raise StackError(f"cannot write the scenario env file on the stack host: {exc}") from exc
        flags = "" if build else " --no-build"
        revision = ""
        if build and supports_git_revision(cfg):
            sha = server_head(cfg)
            if sha:
                revision = f"STACK_GIT_REVISION={shlex.quote(sha)} "
                record["stamped_revision"] = sha
        cmd = (f"cd {shlex.quote(remote_deploy_dir(cfg))} && "
               f"{revision}STACK_SCRATCH_EXTRA_ENV={shlex.quote(extra_env)} ./stack.sh --scratch up{flags}")
        started = util.mono()
        try:
            res = remote.shell(cfg, cmd, timeout=3600)
        except remote.RemoteError as exc:
            raise StackError(f"stack.sh --scratch up could not run on the stack host: {exc}") from exc
        log_path.parent.mkdir(parents=True, exist_ok=True)
        log_path.write_text(remote.redact(cfg, res.stdout + "\n--- stderr ---\n" + res.stderr), encoding="utf-8")
        why = "settings changed" if not same else "build requested" if build else "stack unhealthy"
        record["actions"].append(f"stack.sh --scratch up{flags} exit={res.returncode} in {util.mono() - started:.1f}s"
                                 f" ({why})")
        if res.returncode != 0:
            raise StackError(f"stack.sh --scratch up failed (exit {res.returncode}); "
                             f"log: {remote.redact(cfg, str(log_path))}")
        util.write_json(state_path, {"env_hash": wanted, "server_repo": cfg.stack_remote_dir, "env": shown,
                                     "host_fingerprint": host_fingerprint, "deploy_dir": remote_deploy_dir(cfg)})
        force_restart_gameserver = False  # just (re)created

    trace_path = env.get("GAMESERVER_SNAPSHOT_TRACE") or ""
    if trace_path.startswith(TRACE_MOUNT + "/"):
        # Every traced ensure, not only after an up: a later stack.sh up recreates the container without the mount.
        _apply_trace_bind(cfg, record, trace_estimate)
    elif force_restart_gameserver:
        restart_gameserver(cfg)
        record["actions"].append(f"docker restart {cfg.gameserver_container} (fresh world for this scenario)")
    if trace_path and not trace_path.startswith(TRACE_MOUNT + "/"):
        record["snapshot_trace_store"] = {"store": "tmpfs", "estimate_bytes": trace_estimate}

    # After the stack is up and before anything polls /status: the probes of the lab (and the players) reach the
    # stack host through these forwards. A second ensure in this process keeps the running ones.
    try:
        remote.FORWARDS.ensure(cfg, forward_ports(cfg))
    except remote.RemoteError as exc:
        raise StackError(str(exc)) from exc
    wait_ready(cfg, env.get("GAMESERVER_MAP_ID", "map_01"), timeout=120)
    record["health"] = health(cfg)
    return record


TRACE_OVERRIDE_BODY = """services:
  {service}:
    volumes:
      - ./{host_dir}:{mount}:rw
"""


def _trace_step(cfg: LabConfig, command: str, what: str, timeout: float = 60):
    """One command of the bind-store setup on the stack host; a failure names the step and stops the run."""
    try:
        res = remote.shell(cfg, command, timeout=timeout)
    except remote.RemoteError as exc:
        raise StackError(f"trace store: {what} could not run on the stack host: {exc}") from exc
    if res.returncode != 0:
        raise StackError(f"trace store: {what} failed (exit {res.returncode}): "
                         + remote.redact(cfg, (res.stderr or res.stdout).strip()[:300]))
    return res


def _apply_trace_bind(cfg: LabConfig, record: dict, estimate: int | None) -> None:
    """Give the scratch game server a bind-mounted trace directory and start it fresh with it.

    The stock compose file mounts only a 16 MiB tmpfs at /tmp, too small for a long traced run, and stack.sh has
    no hook for another compose file. The lab writes `.testlab-trace.override.yml` (one volume) next to it and
    recreates only the game server with both files, in the scratch project. The server writes its files with
    FileMode.Create and no O_APPEND, so they are removed only while it is stopped. The start is verified with
    `docker inspect`: a game server without the mount would write to a path that does not exist. Both docker commands
    address the container ID resolved from the compose labels right before them (the start makes a new container)."""
    from . import native
    deploy = remote_deploy_dir(cfg)
    host_dir = f"{deploy}/{TRACE_HOST_DIR_NAME}"
    qdir = shlex.quote(host_dir)
    # 0777: the container's runtime user (65532) is not the SSH user and must create the files. The stack host is
    # a dev machine and the directory holds only trace CSVs; the lab (SSH user) removes them with rm -f.
    _trace_step(cfg, f"mkdir -p {qdir} && chmod 0777 {qdir}", "creating the trace directory", 30)
    df = _trace_step(cfg, f"df -Pk {qdir}", "checking the free space", 30)
    rows = [line.split() for line in df.stdout.splitlines() if line.strip()]
    if len(rows) < 2 or len(rows[-1]) < 4 or not rows[-1][3].isdigit():
        raise StackError("trace store: cannot read the free space of the trace directory from `df -Pk`: "
                         + remote.redact(cfg, df.stdout.strip()[:200]))
    free = int(rows[-1][3]) * 1024
    needed = 2 * estimate if estimate else TRACE_MIN_FREE_BYTES
    if free < needed:
        raise StackError(f"trace store: the trace directory on the stack host has {free / 1048576:.0f} MiB free, "
                         f"{needed / 1048576:.0f} MiB needed (twice the {(estimate or 0) / 1048576:.1f} MiB estimate); "
                         "free disk space on the stack host or shorten --duration")
    override = f"{deploy}/{TRACE_OVERRIDE_NAME}"
    try:
        remote.write_text(cfg, override, TRACE_OVERRIDE_BODY.format(service=native.SERVICE, host_dir=TRACE_HOST_DIR_NAME,
                                                                    mount=TRACE_MOUNT))
    except remote.RemoteError as exc:
        raise StackError(f"trace store: cannot write the compose override on the stack host: {exc}") from exc
    cid = scratch_container_id(cfg, GAMESERVER_SERVICE, action="stop it")
    _trace_step(cfg, f"docker stop {cid}", f"stopping {cfg.gameserver_container}", 120)
    files = " ".join(shlex.quote(f"{host_dir}/{TRACE_BIND_PATH.rsplit('/', 1)[1]}{suffix}") for suffix in TRACE_SUFFIXES)
    _trace_step(cfg, f"rm -f {files}", "removing the trace files of earlier runs", 30)
    # stack.sh adds the TLS overlay (it mounts the pinned certificate into the game server) to the scratch compose
    # files when TLS_DIR is non-empty in the env file it sources; the recreated server needs it too.
    tls = _trace_step(cfg, f"cd {shlex.quote(deploy)} && (set -a; . ./.env.scratch; set +a; "
                           f'if [ -n "${{TLS_DIR:-}}" ]; then echo tls; fi)', "reading TLS_DIR of the scratch env file", 30)
    tls_files = f"-f {TLS_OVERLAY_NAME} " if tls.stdout.strip() == "tls" else ""
    up = (f"cd {shlex.quote(deploy)} && docker compose -p {native.SCRATCH_PROJECT} -f docker-compose.yml {tls_files}"
          f"-f {TRACE_OVERRIDE_NAME} --env-file .env.scratch --profile realtime up -d --no-deps --no-build {native.SERVICE}")
    _trace_step(cfg, up, f"starting {native.SERVICE} with the trace mount", 600)
    # Compose recreated the container: resolve its new ID before its mounts are read.
    cid = scratch_container_id(cfg, GAMESERVER_SERVICE, action="inspect it")
    inspect = _trace_step(cfg, "docker inspect --format '{{range .Mounts}}{{.Destination}}{{\"\\n\"}}{{end}}' " + cid,
                          "inspecting the mounts", 60)
    if TRACE_MOUNT not in inspect.stdout.split():
        raise StackError(f"trace store: {cfg.gameserver_container} started without a {TRACE_MOUNT} mount "
                         f"(mounts: {' '.join(inspect.stdout.split()) or 'none'})")
    record["actions"].append(f"trace store bind: {TRACE_HOST_DIR_NAME} mounted at {TRACE_MOUNT}, {cfg.gameserver_container} "
                             "stopped, trace files removed, started with the override"
                             f"{' and the TLS overlay' if tls_files else ''} (fresh world for this scenario)")
    record["snapshot_trace_store"] = {"store": "bind", "host_dir": f"<deploy dir>/{TRACE_HOST_DIR_NAME}",
                                      "estimate_bytes": estimate, "free_bytes": free}


def wait_port_free(port: int, timeout: float) -> None:
    """The status port is released: a container removed a moment ago still holds its published port in the
    Windows forwarder for a few seconds, and the server's metrics endpoint does not retry its bind."""
    deadline = util.mono() + timeout
    while _port_open(port, "localhost") or _port_open(port):
        if util.mono() > deadline:
            raise StackError(f"port {port} is still in use after {timeout:.0f}s (the status port the native game server needs)")
        time.sleep(0.5)


def check_scenario_supported(cfg: LabConfig, sc: dict) -> None:
    """A native server has no container network namespace: packet impairment (tc netem) cannot shape it.
    An external stack is out of reach too: netem shapes the container namespace inside local WSL."""
    if any(d.get("kind") == "netem" for d in sc.get("disruptions") or []):
        if cfg.external:
            raise StackError("netem shapes the game server container's network namespace inside local WSL; it cannot "
                             "shape a stack on an external host. Run packet-impairment scenarios with the local stack.")
        if cfg.native:
            raise StackError("netem shapes the game server container's network namespace; it cannot shape a native "
                             "Windows process. Run packet-impairment scenarios with --server-mode docker.")


def _nakama_get(cfg: LabConfig, scheme: str) -> int:
    """HTTP status of one /healthcheck request on the stack host (0 when it did not answer). https uses -k: the
    scratch stack's certificate is self-signed, and this probe only ever targets the scratch Nakama port."""
    insecure = "k" if scheme == "https" else ""
    res = _probe(cfg, f"curl -s{insecure} -o /dev/null -w '%{{http_code}}' "
                      f"{scheme}://127.0.0.1:{cfg.nakama_port}/healthcheck", 10)
    code = res.stdout.strip()
    return int(code) if res.returncode == 0 and code.isdigit() else 0


def _nakama_probe(cfg: LabConfig) -> tuple[int, str | None]:
    """(status, scheme) of Nakama's /healthcheck as seen on the stack host. Plaintext first; anything but 200 (a TLS
    Nakama answers a plaintext request with 400, or not at all) is asked again over https without certificate
    verification. The scheme is the one that answered, None when neither did."""
    code = _nakama_get(cfg, "http")
    if code == 200:
        return code, "http"
    tls = _nakama_get(cfg, "https")
    if tls:
        return tls, "https"
    return code, "http" if code else None


def _nakama_code(cfg: LabConfig) -> int:
    """HTTP status of Nakama's /healthcheck on the stack host, plaintext or TLS (0 when it did not answer)."""
    return _nakama_probe(cfg)[0]


def _gateway_open(cfg: LabConfig) -> bool:
    """The gateway port accepts a TCP connection on the stack host."""
    check = shlex.quote(f"</dev/tcp/127.0.0.1/{cfg.gateway_port}")
    return _probe(cfg, f"timeout 3 bash -c {check}", 10).returncode == 0


def health_backing(cfg: LabConfig) -> bool:
    """Nakama, the gateway port and Redis answer (the game server is not part of this)."""
    if cfg.external:
        return _nakama_code(cfg) == 200 and _gateway_open(cfg) and bool(redis_cli(cfg, "ping"))
    nakama_code, _ = util.http_get(f"http://127.0.0.1:{cfg.nakama_port}/healthcheck", timeout=2)
    return nakama_code == 200 and _port_open(cfg.gateway_port) and bool(redis_cli(cfg, "ping"))


def nakama_plugin_version(services: dict) -> str:
    """The Nakama version the running service will have: the tag of the resolved scratch compose image
    (stack.sh sources .env.scratch, so a NAKAMA_VERSION there decides it). The plugin ABI must match it."""
    image = (services.get("nakama") or {}).get("image") or ""
    tag = image.rsplit(":", 1)[1] if ":" in image.rsplit("/", 1)[-1] else ""
    if not tag:
        raise StackError(f"cannot read the Nakama version from the scratch compose image {image!r}: "
                         "the plugin would be built against a version that may not match the running Nakama")
    return tag


def build_backing_images(cfg: LabConfig, env: dict, log_path: Path) -> None:
    """Build what native mode needs (the Nakama plugin and the gateway image) without `stack.sh up`.

    stack.sh has no build-only subcommand and its `up` also starts the container game server, so the two
    builds of its do_up are repeated here (backend/deploy/stack.sh: the nakama-plugin.Dockerfile export and
    docker/Dockerfile.gateway). The game server image is not built: the game server is native."""
    from . import native
    deploy = f"cd '{util.to_wsl_path(cfg.deploy_dir)}' && "
    services = native.compose_config(cfg).get("services") or {}
    gateway_image = (services.get("gateway") or {}).get("image") or "rpg-mmo/gateway:dev"
    nakama_version = nakama_plugin_version(services)
    # A running nakama holds the plugin file open on Windows-backed mounts: stop it first (as stack.sh does).
    remote.shell(cfg, native.compose_cmd(cfg, "stop nakama") + " >/dev/null 2>&1 || true", timeout=300)
    steps = [
        ("nakama plugin", f"{deploy}mkdir -p modules && DOCKER_BUILDKIT=1 docker build -f nakama-plugin.Dockerfile "
                          f"--build-arg 'NAKAMA_VERSION={nakama_version}' --target export --output type=local,dest=modules .."),
        ("gateway image", f"{deploy}docker build -f docker/Dockerfile.gateway -t '{gateway_image}' .."),
    ]
    for name, cmd in steps:
        res = remote.shell(cfg, cmd, timeout=3600)
        with open(log_path, "a", encoding="utf-8") as fh:
            fh.write(f"\n--- build {name} ---\n" + res.stdout + "\n" + res.stderr)
        if res.returncode != 0:
            raise StackError(f"building the {name} failed (exit {res.returncode}); log: {log_path}")


def ensure_native(cfg: LabConfig, env: dict, *, build: bool, log_path: Path, force_restart_gameserver: bool) -> dict:
    """The scratch stack WITHOUT its game server, plus the game server as a native Windows process.

    stack.sh `up` always starts every service and waits for the container game server, so it is never run
    in this mode: `build` builds the plugin and gateway image directly, and the services are (re)started with
    the scratch compose project, minus `gameserver-dotnet`. A scratch game server container left by a docker-mode run is
    removed and its registry entry deleted, so the gateway can only hand out the native server."""
    from . import native
    state_dir = cfg.runs_root / "stack"
    state_dir.mkdir(parents=True, exist_ok=True)
    env_file = state_dir / "extra.env"
    state_path = state_dir / "state.json"
    wanted = _env_hash({**env, "__server_runtime": native.RUNTIME})
    state = util.read_json(state_path, default={}) or {}
    shown = {k: ("<lab secret>" if "SECRET" in k else v) for k, v in env.items()}
    record = {"env": shown, "env_hash": wanted, "actions": [], "server_repo": str(cfg.server_repo),
              "server_runtime": native.RUNTIME}
    log_path.parent.mkdir(parents=True, exist_ok=True)

    build_rec = native.build(cfg, log_path.with_name("native-build.log"))
    record["native_build"] = {k: build_rec[k] for k in ("kind", "dotnet_sdk", "dotnet_runtime", "source_sha",
                                                       "source_dirty", "exe_sha256", "dll_sha256", "build_seconds")}
    record["actions"].append(f"native game server built ({build_rec['kind']}, sdk {build_rec['dotnet_sdk']}, "
                             f"{build_rec['build_seconds']}s, exe {build_rec['exe_sha256'][:12]})")

    same = state.get("env_hash") == wanted and state.get("server_repo") == str(cfg.server_repo)
    if health_backing(cfg) and same and not build:
        record["actions"].append("reused healthy scratch backing services (settings unchanged)")
    else:
        with open(env_file, "w", encoding="utf-8", newline="\n") as fh:
            for k, v in sorted(env.items()):
                fh.write(f"{k}={v}\n")
        extra = f"STACK_SCRATCH_EXTRA_ENV='{util.to_wsl_path(env_file)}' "
        deploy = f"cd '{util.to_wsl_path(cfg.deploy_dir)}' && "
        started = util.mono()
        # `ps` writes .env.scratch (with the extra env) and starts nothing. `stack.sh up` is never used here:
        # it ends in `dc up -d` for the WHOLE project, which would start the container game server.
        res = remote.shell(cfg, f"{deploy}{extra}./stack.sh --scratch --no-build ps", timeout=300)
        log_path.write_text(res.stdout + "\n--- stderr ---\n" + res.stderr, encoding="utf-8")
        if res.returncode != 0:
            raise StackError(f"stack.sh --scratch failed (exit {res.returncode}); log: {log_path}")
        if build:
            build_backing_images(cfg, env, log_path)
            record["actions"].append(f"built the Nakama plugin and gateway image (no full-stack up) "
                                     f"in {util.mono() - started:.1f}s")
        services = [n for n in (native.compose_config(cfg).get("services") or {}) if n != native.SERVICE]
        res = remote.shell(cfg, native.compose_cmd(cfg, "up -d " + " ".join(services)), timeout=900)
        with open(log_path, "a", encoding="utf-8") as fh:
            fh.write("\n--- compose up (no game server) ---\n" + res.stdout + "\n" + res.stderr)
        if res.returncode != 0:
            raise StackError(f"compose up of the scratch backing services failed (exit {res.returncode}); log: {log_path}")
        record["actions"].append(f"compose up -d {' '.join(services)} (no {native.SERVICE}) exit={res.returncode} "
                                 f"in {util.mono() - started:.1f}s "
                                 f"({'build requested' if build else 'settings changed' if not same else 'stack unhealthy'})")
        util.write_json(state_path, {"env_hash": wanted, "server_repo": str(cfg.server_repo), "env": shown})
        force_restart_gameserver = True      # settings changed or the stack was recreated: a fresh server

    native_env = native.native_env(cfg, native.compose_config(cfg), env)
    record["native_env"] = native.redact(native_env)
    map_id = native_env.get("GAMESERVER_MAP_ID", "map_01")
    server_id = native_env.get("GAMESERVER_ID") or f"gs-dotnet-{map_id}"
    old = native.read_state(cfg)
    pid = native.running(cfg)
    if (pid is not None and not force_restart_gameserver and old.get("env") == record["native_env"]
            and (old.get("build") or {}).get("exe_sha256") == build_rec["exe_sha256"]):
        record["actions"].append(f"reused native game server pid {pid}")
    else:
        stopped = native.stop(cfg)
        if stopped:
            record["actions"].append(stopped)
        # No container game server may serve this stack, or hold the ports of the native one.
        cid = scratch_container_id(cfg, GAMESERVER_SERVICE, action="remove it", missing_ok=True)
        if cid:
            remote.shell(cfg, f"docker rm -f {cid}", timeout=120)
            record["actions"].append(f"removed scratch container {cfg.gameserver_container} ({cid[:12]})")
        wait_port_free(cfg.status_port, timeout=60)
        redis_cli(cfg, f"del servers:id:{server_id}")
        redis_cli(cfg, f"srem servers:map:{map_id} {server_id}")
        pid = native.start(cfg, native_env, build_rec)
        record["actions"].append(f"native game server started pid {pid} (fresh world for this scenario)")

    wait_ready(cfg, map_id, timeout=120)
    record["registry_addr"] = advertised_game_addr(cfg, map_id)
    record["health"] = health(cfg)
    record["native"] = native.provenance(cfg)
    return record


NAKAMA_MODULE = "modules/nakama.so"


def check_nakama_module(cfg: LabConfig, build: bool) -> None:
    """The Nakama Go plugin (backend/deploy/modules/nakama.so) is built only by `stack.sh up` with
    builds on. A worktree without it, run without --build-server, starts a Nakama with no
    gateway_token RPC and every join times out after join_timeout_s (T06 lost run
    20261022T174703Z-S09-ierj to this). Fail fast instead."""
    if build:
        return
    if cfg.external:
        # The scratch copy runs Nakama with its own modules/; a copy that has none yet gets the checkout's at the
        # refresh (_prepare_scratch_deploy).
        probe = f"test -f {_remote_file(cfg, NAKAMA_MODULE)} || test -f {_source_file(cfg, NAKAMA_MODULE)}"
        if remote.shell(cfg, probe, timeout=30).returncode != 0:
            raise StackError(f"{NAKAMA_MODULE} is missing on the stack host (neither {remote_deploy_dir(cfg)} nor "
                             f"{source_deploy_dir(cfg)} has it): that server checkout has never been built with the "
                             "stack, so Nakama would start without the gateway_token RPC and every join would time "
                             "out. Run once with --build-server.")
        return
    if not (cfg.deploy_dir / NAKAMA_MODULE).is_file():
        raise StackError(f"{cfg.deploy_dir / NAKAMA_MODULE} is missing: this server worktree has never been built "
                         "with the stack, so Nakama would start without the gateway_token RPC and every join would "
                         "time out. Run once with --build-server (it builds the plugin and the images).")


REVISION_LABEL = "org.opencontainers.image.revision"


def supports_git_revision(cfg: LabConfig) -> bool:
    """stack.sh stamps STACK_GIT_REVISION into the images (rpg-mmo-server 1dc89ed and later)."""
    if cfg.external:
        res = remote.shell(cfg, f"grep -q STACK_GIT_REVISION {_source_file(cfg, 'stack.sh')}", timeout=30)
        return res.returncode == 0
    try:
        return "STACK_GIT_REVISION" in (cfg.deploy_dir / "stack.sh").read_text(encoding="utf-8", errors="replace")
    except OSError:
        return False


def server_head(cfg: LabConfig) -> str | None:
    """The server checkout's HEAD (Windows git: the worktree is a Windows path), 40-hex or None."""
    if cfg.external:
        res = remote.shell(cfg, f"git -C {shlex.quote(cfg.stack_remote_dir)} rev-parse HEAD", timeout=30)
        out = res.stdout.strip() if res.returncode == 0 else ""
        return out if re.fullmatch(r"[0-9a-f]{40}", out) else None
    try:
        out = subprocess.run(["git", "-C", str(cfg.server_repo), "rev-parse", "HEAD"], capture_output=True,
                             text=True, timeout=30).stdout.strip()
    except (OSError, subprocess.SubprocessError):
        return None
    return out if re.fullmatch(r"[0-9a-f]{40}", out) else None


def image_revision(cfg: LabConfig) -> str | None:
    """The org.opencontainers.image.revision label of the image the scratch game server runs (None when unknown)."""
    try:
        cid = scratch_container_id(cfg, GAMESERVER_SERVICE, action="inspect its image label")
    except StackError:
        return None
    res = remote.shell(cfg, "docker inspect --format '{{ index .Config.Labels \"" + REVISION_LABEL + "\" }}' " + cid,
                       timeout=60)
    out = res.stdout.strip()
    return out if res.returncode == 0 and re.fullmatch(r"[0-9a-f]{7,40}", out) else None


def restart_gameserver(cfg: LabConfig) -> None:
    if cfg.native:
        from . import native
        native.restart(cfg)
        return
    cid = scratch_container_id(cfg, GAMESERVER_SERVICE, action="restart it")
    res = remote.shell(cfg, f"docker restart {cid}", timeout=120)
    if res.returncode != 0:
        raise StackError(f"docker restart {cfg.gameserver_container} failed: "
                         + remote.redact(cfg, res.stderr.strip()[:300]))


def health(cfg: LabConfig) -> dict:
    """Status endpoint, Nakama and the gateway port answer (on the stack host in external mode)."""
    if cfg.external:
        return _health_external(cfg)
    status = util.http_json(cfg.status_url, timeout=2)
    nakama_code, _ = util.http_get(f"http://127.0.0.1:{cfg.nakama_port}/healthcheck", timeout=2)
    ok = bool(status and status.get("ok")) and nakama_code == 200 and _port_open(cfg.gateway_port)
    return {"ok": ok, "status_ok": bool(status and status.get("ok")), "nakama": nakama_code,
            "gateway_port_open": _port_open(cfg.gateway_port)}


def _health_external(cfg: LabConfig) -> dict:
    """health() for an external stack: every probe runs on the stack host, so no forward is needed."""
    res = _probe(cfg, f"curl -fsS http://127.0.0.1:{cfg.status_port}/status", 10)
    try:
        status = json.loads(res.stdout) if res.returncode == 0 else None
    except ValueError:
        status = None
    status_ok = isinstance(status, dict) and bool(status.get("ok"))
    nakama_code, nakama_scheme = _nakama_probe(cfg)
    gateway_open = _gateway_open(cfg)
    out = {"ok": status_ok and nakama_code == 200 and gateway_open, "status_ok": status_ok, "nakama": nakama_code,
           "nakama_scheme": nakama_scheme, "gateway_port_open": gateway_open, "host": "server"}
    if res.returncode == 255:
        out["error"] = remote.redact(cfg, (res.stderr or "").strip()[:200])
    return out


def read_status(cfg: LabConfig) -> dict | None:
    """One /status read of the game server (on the stack host in external mode); None when it did not answer."""
    if cfg.external:
        res = _probe(cfg, f"curl -fsS http://127.0.0.1:{cfg.status_port}/status", 10)
        try:
            status = json.loads(res.stdout) if res.returncode == 0 else None
        except ValueError:
            status = None
    else:
        status = util.http_json(cfg.status_url, timeout=5)
    return status if isinstance(status, dict) else None


def wait_ready(cfg: LabConfig, map_id: str, timeout: float) -> None:
    """Healthy endpoints, a registered server for the map, and the initial spawn settled."""
    deadline = util.mono() + timeout
    while util.mono() < deadline:
        if health(cfg)["ok"] and redis_map_members(cfg, map_id):
            return
        if cfg.native:
            from . import native
            if native.running(cfg) is None:
                raise StackError("the native game server is not running (it exited): " + native.log_tail(cfg))
            failure = native.startup_failure(cfg)
            if failure:
                raise StackError("the native game server started without its status endpoint: " + failure)
        time.sleep(1)
    raise StackError(f"scratch stack not ready within {timeout:.0f}s: {health(cfg)}; "
                     f"servers:map:{map_id}={redis_map_members(cfg, map_id)}")


def redis_cli(cfg: LabConfig, args: str) -> list[str]:
    """One redis-cli command in the scratch project's Redis; [] when it did not answer (a probe). No Redis container,
    or a docker ps that failed, is a failed probe; two Redis containers in the scratch project are refused."""
    try:
        cid = scratch_container_id(cfg, REDIS_SERVICE, action="run redis-cli in it", missing_ok=True)
    except ContainerLookupError:
        return []
    if cid is None:
        return []
    res = _probe(cfg,
                 f"docker exec {cid} sh -c 'redis-cli ${{REDIS_PASSWORD:+-a \"$REDIS_PASSWORD\"}} "
                 f"--no-auth-warning {args}'", 30)
    if res.returncode != 0:
        return []
    return [l for l in res.stdout.splitlines() if l.strip()]


def redis_map_members(cfg: LabConfig, map_id: str) -> list[str]:
    return redis_cli(cfg, f"smembers servers:map:{map_id}")


def redis_session_keys(cfg: LabConfig) -> list[str]:
    return redis_cli(cfg, '--scan --pattern "session:*"')


_SESSION_KEY = re.compile(r"^session:[0-9A-Za-z-]+$")


def clear_session_keys(cfg: LabConfig) -> int:
    """Delete the `session:*` keys of the scratch Redis; returns how many were removed.

    Redis keeps its data (AOF + volume) between runs and a session lives SessionTTL (1 h) unless its gateway
    connection closes cleanly. A gateway stopped mid-run (a WSL restart, a `stack down`) leaves its sessions
    behind, and the S01 `redis` assertion (one session per user) would count them. A fresh world starts with
    none; the scratch stack is the lab's alone (`redis_cli` addresses the scratch project's Redis by its ID)."""
    keys = [k for k in redis_session_keys(cfg) if _SESSION_KEY.match(k)]
    for i in range(0, len(keys), 50):
        redis_cli(cfg, "del " + " ".join(keys[i:i + 50]))
    return len(keys)


class WslKeepAlive:
    """Holds one `wsl.exe` session open so the WSL distro is not terminated while a run is in progress.

    WSL terminates a distro that has no running `wsl.exe` session after a few seconds, whatever systemd
    services run in it. The scratch stack (dockerd and its containers) dies with it and the next harness call
    boots it again: the gateway stops mid-run ("shutting down gateway"), Redis reloads its AOF, and every
    harness call that touches WSL (`redis_cli`, `docker stats`) stalls for the boot. The stall delayed the run
    loop past the scenario end (metrics-end scraped after the clients quit: KCP `dead_link` closes counted
    inside the window) and left the dead gateway's sessions in Redis. Held from the first stack action until the
    stack is down; a failure to start it is recorded and the run goes on (the evidence says so)."""

    def __init__(self, distro: str):
        self.distro = distro
        self.proc = None
        self.error: str | None = None

    def start(self) -> "WslKeepAlive":
        import subprocess
        try:
            flags = getattr(subprocess, "CREATE_NO_WINDOW", 0)
            self.proc = subprocess.Popen(["wsl.exe", "-d", self.distro, "--exec", "sleep", "infinity"],
                                         stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL,
                                         stderr=subprocess.DEVNULL, creationflags=flags)
            time.sleep(1.0)
            if self.proc.poll() is not None:
                self.error = f"wsl.exe keep-alive exited at once (code {self.proc.returncode})"
                self.proc = None
        except OSError as exc:
            self.error = f"{type(exc).__name__}: {exc}"
            self.proc = None
        if self.error:
            util.eprint(f"testlab: WSL keep-alive not held ({self.error}); the distro may stop mid-run")
        return self

    @property
    def held(self) -> bool:
        return self.proc is not None and self.proc.poll() is None

    def stop(self) -> None:
        proc, self.proc = self.proc, None
        if proc is not None and proc.poll() is None:
            util.kill_tree(proc.pid)
            try:
                proc.wait(timeout=10)
            except Exception:
                pass


KEEPALIVE: WslKeepAlive | None = None      # the one held by this invocation (testlab.py), read by the runner


def server_stats(cfg: LabConfig) -> dict | None:
    """CPU% and memory of the game server: its container, or the native process."""
    if cfg.native:
        from . import native
        return native.process_stats(native.running(cfg))
    return docker_stats(cfg)


def docker_stats(cfg: LabConfig) -> dict | None:
    """CPU% and memory of the scratch game server container (None when it cannot be sampled: a probe never raises)."""
    try:
        cid = scratch_container_id(cfg, GAMESERVER_SERVICE, action="sample its stats", missing_ok=True)
    except StackError:
        return None
    if cid is None:
        return None
    res = remote.shell(cfg, f"docker stats --no-stream --format '{{{{.CPUPerc}}}}\t{{{{.MemUsage}}}}' {cid}", timeout=30)
    if res.returncode != 0 or "\t" not in res.stdout:
        return None
    cpu, mem = res.stdout.strip().split("\t", 1)
    return {"cpu_pct": _num(cpu.rstrip("%")), "mem": mem.strip(), "mem_bytes": _bytes(mem.split("/")[0])}


def _num(s: str):
    try:
        return float(s)
    except ValueError:
        return None


def _bytes(s: str):
    s = s.strip()
    units = {"B": 1, "KiB": 1024, "MiB": 1024 ** 2, "GiB": 1024 ** 3, "kB": 1000, "MB": 1000 ** 2, "GB": 1000 ** 3}
    for unit in sorted(units, key=len, reverse=True):
        if s.endswith(unit):
            v = _num(s[: -len(unit)])
            return None if v is None else int(v * units[unit])
    return None


def down(cfg: LabConfig) -> str:
    """Stop the scratch stack (`stack.sh --scratch down`: compose project rpg-mmo-scratch only)."""
    for name in (cfg.gameserver_container, cfg.redis_container):
        assert_scratch_name(cfg, name)
    if cfg.external:
        return _down_external(cfg)
    from . import native
    # The backing stack is brought down even when the native server cannot be stopped; the failure is raised after.
    note = stop_error = None
    try:
        note = native.stop(cfg)
    except Exception as exc:
        stop_error = f"{type(exc).__name__}: {exc}"
    res = remote.shell(cfg, f"cd '{util.to_wsl_path(cfg.deploy_dir)}' && ./stack.sh --scratch down", timeout=600)
    # The state file says which settings the running stack has; a stopped stack has none.
    state = cfg.runs_root / "stack" / "state.json"
    if res.returncode == 0 and state.exists():
        state.unlink()
    summary = f"stack.sh --scratch down exit={res.returncode}" + (f"; {note}" if note else "")
    if stop_error:
        raise StackError(f"{summary}; the native game server was NOT stopped: {stop_error}")
    return summary


def _remove_scratch_env_files(cfg: LabConfig) -> str:
    """Remove the env files of the scratch copy (.env, .env.scratch, the scenario env file), the trace override and
    the trace files (a bind-mounted trace is already fetched into a run). The copied code stays, so the next refresh
    is incremental. Returns the summary part: whether the env files are gone."""
    trace_files = shlex.quote(f"{remote_deploy_dir(cfg)}/{TRACE_HOST_DIR_NAME}/{TRACE_BIND_PATH.rsplit('/', 1)[1]}") + "*"
    env_files = [_remote_file(cfg, name) for name in SCRATCH_ENV_FILES]
    gone = " && ".join(f"[ ! -e {path} ]" for path in env_files)
    command = f"rm -f {' '.join(env_files)} {_remote_file(cfg, TRACE_OVERRIDE_NAME)} {trace_files} && {gone}"
    try:
        res = remote.shell(cfg, command, timeout=30)
    except remote.RemoteError as exc:
        return f"scratch env files NOT removed ({exc})"
    if res.returncode != 0:
        detail = remote.redact(cfg, (res.stderr or res.stdout).strip()[:200])
        return f"scratch env files NOT removed (exit {res.returncode}{': ' + detail if detail else ''})"
    return "scratch env files removed"


def _down_external(cfg: LabConfig) -> str:
    """Stop the forwards, run `stack.sh --scratch --wipe down` in the scratch copy on the stack host (compose `down
    -v` of the rpg-mmo-scratch project only: its containers and its volumes), then remove the copy's env files and
    the state. The removal runs even when the down failed or could not run; the summary says whether it worked."""
    remote.FORWARDS.stop()
    error = None
    try:
        res = remote.shell(cfg, f"cd {shlex.quote(remote_deploy_dir(cfg))} && ./stack.sh --scratch --wipe down",
                           timeout=600)
    except remote.RemoteError as exc:
        res, error = None, exc
    removed = _remove_scratch_env_files(cfg)
    if error is not None:
        raise StackError(f"stack.sh --scratch --wipe down could not run on the stack host: {error}; {removed}") from error
    state = cfg.runs_root / "stack" / "state-external.json"
    if res.returncode == 0 and state.exists():
        state.unlink()
    return f"stack.sh --scratch --wipe down exit={res.returncode}; {removed}"
