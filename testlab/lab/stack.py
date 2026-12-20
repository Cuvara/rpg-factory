"""The isolated backend: `stack.sh --scratch` in WSL, configured per scenario.

Isolation rules (each one a past or likely incident):
- Only the scratch compose project (`rpg-mmo-scratch`, containers `rpgs-*`, its own ports and
  image tags) is ever started, restarted or stopped. The default stack (`rpg-*`) a developer is
  playing on is never touched; a port held by anything that is not a `rpgs-*` container is a
  conflict the lab reports instead of fighting.
- Scenario server settings travel through `STACK_SCRATCH_EXTRA_ENV` (an env file appended last to
  `.env.scratch`), never through exported variables: a Windows docker shim would drop them.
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
# container when a scenario sets `snapshot_trace: true`. /tmp is writable for the runtime user.
SNAPSHOT_TRACE_PATH = "/tmp/testlab-snapshot-trace.csv"


class StackError(RuntimeError):
    pass


def remote_deploy_dir(cfg: LabConfig) -> str:
    """backend/deploy of the server checkout on the stack host (unquoted: `shlex.quote` it into a command)."""
    return f"{cfg.stack_remote_dir}/backend/deploy"


def _remote_file(cfg: LabConfig, name: str) -> str:
    """A file in the remote deploy directory, quoted for a shell command."""
    return shlex.quote(f"{remote_deploy_dir(cfg)}/{name}")


EXTRA_ENV_NAME = ".testlab-extra.env"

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
    res = remote.shell(cfg, f"sed -n {shlex.quote(block)} {_remote_file(cfg, 'stack.sh')} | "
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
    stack_sh = _remote_file(cfg, "stack.sh")
    probe = (f"test -f {stack_sh} && echo present; "
             f"grep -q STACK_SCRATCH_EXTRA_ENV {stack_sh} && echo extra-env; "
             f"grep -q $'\\r' {stack_sh} || echo lf")
    res = remote.shell(cfg, probe, timeout=60)
    marks = set(res.stdout.split())
    where = f"{remote_deploy_dir(cfg)}/stack.sh"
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

    The scratch stack would otherwise inherit the developer's backend/deploy/.env, which the lab
    must not read (secrets gate). With its own JWT/join-token secrets the lab can hand them to the
    headless load generator (-join direct) without ever opening that file.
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


def env_for(scenario: dict, cfg: LabConfig | None = None) -> dict:
    env = dict(ALWAYS_ENV)
    if cfg is not None:
        env.update(lab_secrets(cfg))
        if cfg.external:
            env["GAMESERVER_PUBLIC_ADDR"] = f"{cfg.stack_public_host}:{cfg.game_port}"
    if scenario.get("map"):
        env["GAMESERVER_MAP_ID"] = scenario["map"]
        # Pinned here because .env.scratch inherits the developer's .env, which may pin
        # GAMESERVER_ID to map_01's id whatever map the server actually runs.
        env["GAMESERVER_ID"] = f"gs-dotnet-{scenario['map']}"
    if scenario.get("seed") is not None:
        env["GAMESERVER_ENEMY_SEED"] = str(scenario["seed"])
    for k, v in (scenario.get("server_env") or {}).items():
        env[str(k)] = str(v)
    if scenario.get("snapshot_trace"):
        env["GAMESERVER_SNAPSHOT_TRACE"] = SNAPSHOT_TRACE_PATH
    if cfg is not None and cfg.external:
        env.update(cfg.stack_ports)
    return env


def compose_forwards(cfg: LabConfig, var: str) -> bool:
    """The compose file passes `var` into the containers (the game server's environment is an
    explicit list, so a setting compose does not forward never reaches the server)."""
    if cfg.external:
        res = remote.shell(cfg, f"cat {_remote_file(cfg, 'docker-compose.yml')}", timeout=30)
        if res.returncode != 0:
            return False
        text = res.stdout
    else:
        try:
            text = (cfg.deploy_dir / "docker-compose.yml").read_text(encoding="utf-8", errors="replace")
        except OSError:
            return False
    return re.search(rf"^\s*-?\s*{re.escape(var)}\s*[:=]", text, re.M) is not None


def fetch_snapshot_trace(cfg: LabConfig, dest: Path) -> dict:
    """Copy the server's snapshot trace out of the scratch game server container (or, native, its file) into the run dir."""
    if cfg.native:
        from . import native
        return native.fetch_snapshot_trace(cfg, dest)
    assert_scratch_name(cfg, cfg.gameserver_container)
    dest.parent.mkdir(parents=True, exist_ok=True)
    if cfg.external:
        return _fetch_snapshot_trace_external(cfg, dest)
    res = remote.shell(cfg, f"docker cp {cfg.gameserver_container}:{SNAPSHOT_TRACE_PATH} "
                            f"'{util.to_wsl_path(dest)}'", timeout=300)
    ok = res.returncode == 0 and dest.exists()
    return {"container_path": SNAPSHOT_TRACE_PATH, "copied": ok, "path": str(dest) if ok else None,
            "bytes": dest.stat().st_size if ok else None,
            "error": None if ok else (res.stderr or res.stdout).strip()[:300]}


def _fetch_snapshot_trace_external(cfg: LabConfig, dest: Path) -> dict:
    """docker cp into a temporary file on the stack host, scp it to `dest`, remove the temporary file."""
    tmp_path = f"/tmp/testlab-trace-{uuid.uuid4().hex[:12]}.csv"
    tmp = shlex.quote(tmp_path)
    error = None
    try:
        res = remote.shell(cfg, f"docker cp {cfg.gameserver_container}:{SNAPSHOT_TRACE_PATH} {tmp}", timeout=300)
        if res.returncode != 0:
            error = (res.stderr or res.stdout).strip()[:300]
        else:
            remote.copy_from(cfg, tmp_path, dest, timeout=300)
    except remote.RemoteError as exc:
        error = str(exc)
        dest.unlink(missing_ok=True)
    finally:
        try:
            remote.shell(cfg, f"rm -f {tmp}", timeout=30)
        except remote.RemoteError:
            pass
    ok = error is None and dest.exists()
    if error is None and not ok:
        error = "the trace was copied but the file is missing"
    return {"container_path": SNAPSHOT_TRACE_PATH, "copied": ok, "path": str(dest) if ok else None,
            "bytes": dest.stat().st_size if ok else None, "host": "server",
            "error": None if ok else remote.redact(cfg, error)}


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


def ensure(cfg: LabConfig, env: dict, *, build: bool, log_path: Path, force_restart_gameserver: bool) -> dict:
    """Bring the scratch stack to `env`. Returns a record of what was done (for stack.json)."""
    if cfg.external:
        return ensure_external(cfg, env, build=build, log_path=log_path,
                               force_restart_gameserver=force_restart_gameserver)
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


def ensure_external(cfg: LabConfig, env: dict, *, build: bool, log_path: Path, force_restart_gameserver: bool) -> dict:
    """ensure() for a stack on the stack host: the same reuse/up/restart logic, with the extra env file written
    to the remote deploy directory (mode 0600) and the SSH forwards opened before the readiness wait."""
    env = {**env, **cfg.stack_ports}
    state_path = cfg.runs_root / "stack" / "state-external.json"
    state_path.parent.mkdir(parents=True, exist_ok=True)
    wanted = _env_hash(env)
    host_fingerprint = hashlib.sha256(cfg.stack_ssh.encode()).hexdigest()[:16]
    state = util.read_json(state_path, default={}) or {}
    shown = _shown_env(cfg, env)
    record = {"env": shown, "env_hash": wanted, "actions": [], "server_repo": cfg.stack_remote_dir,
              "server_runtime": "docker", "stack_host": remote.describe(cfg), "stack_ports": dict(cfg.stack_ports)}
    same = (state.get("env_hash") == wanted and state.get("server_repo") == cfg.stack_remote_dir
            and state.get("host_fingerprint") == host_fingerprint)
    healthy = same and not build and health(cfg)["ok"]
    if healthy:
        record["actions"].append("reused healthy scratch stack (settings unchanged)")
    else:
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
                                     "host_fingerprint": host_fingerprint})
        force_restart_gameserver = False  # just (re)created

    if force_restart_gameserver:
        restart_gameserver(cfg)
        record["actions"].append(f"docker restart {cfg.gameserver_container} (fresh world for this scenario)")

    # After the stack is up and before anything polls /status: the probes of the lab (and the players) reach the
    # stack host through these forwards. A second ensure in this process keeps the running ones.
    try:
        remote.FORWARDS.ensure(cfg, forward_ports(cfg))
    except remote.RemoteError as exc:
        raise StackError(str(exc)) from exc
    wait_ready(cfg, env.get("GAMESERVER_MAP_ID", "map_01"), timeout=120)
    record["health"] = health(cfg)
    return record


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


def _nakama_code(cfg: LabConfig) -> int:
    """HTTP status of Nakama's /healthcheck as seen on the stack host (0 when it did not answer)."""
    res = _probe(cfg, f"curl -s -o /dev/null -w '%{{http_code}}' http://127.0.0.1:{cfg.nakama_port}/healthcheck", 10)
    code = res.stdout.strip()
    return int(code) if res.returncode == 0 and code.isdigit() else 0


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
        assert_scratch_name(cfg, cfg.gameserver_container)
        if cfg.gameserver_container in scratch_containers(cfg):
            remote.shell(cfg, f"docker rm -f {cfg.gameserver_container}", timeout=120)
            record["actions"].append(f"removed scratch container {cfg.gameserver_container}")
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
        if remote.shell(cfg, f"test -f {_remote_file(cfg, NAKAMA_MODULE)}", timeout=30).returncode != 0:
            raise StackError(f"{remote_deploy_dir(cfg)}/{NAKAMA_MODULE} is missing on the stack host: that server "
                             "checkout has never been built with the stack, so Nakama would start without the "
                             "gateway_token RPC and every join would time out. Run once with --build-server.")
        return
    if not (cfg.deploy_dir / NAKAMA_MODULE).is_file():
        raise StackError(f"{cfg.deploy_dir / NAKAMA_MODULE} is missing: this server worktree has never been built "
                         "with the stack, so Nakama would start without the gateway_token RPC and every join would "
                         "time out. Run once with --build-server (it builds the plugin and the images).")


REVISION_LABEL = "org.opencontainers.image.revision"


def supports_git_revision(cfg: LabConfig) -> bool:
    """stack.sh stamps STACK_GIT_REVISION into the images (rpg-mmo-server 1dc89ed and later)."""
    if cfg.external:
        res = remote.shell(cfg, f"grep -q STACK_GIT_REVISION {_remote_file(cfg, 'stack.sh')}", timeout=30)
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
    """The org.opencontainers.image.revision label of the image the scratch game server runs."""
    assert_scratch_name(cfg, cfg.gameserver_container)
    res = remote.shell(cfg, "docker inspect --format '{{ index .Config.Labels \"" + REVISION_LABEL + "\" }}' "
                       + cfg.gameserver_container, timeout=60)
    out = res.stdout.strip()
    return out if res.returncode == 0 and re.fullmatch(r"[0-9a-f]{7,40}", out) else None


def restart_gameserver(cfg: LabConfig) -> None:
    if cfg.native:
        from . import native
        native.restart(cfg)
        return
    assert_scratch_name(cfg, cfg.gameserver_container)
    res = remote.shell(cfg, f"docker restart {cfg.gameserver_container}", timeout=120)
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
    nakama_code = _nakama_code(cfg)
    gateway_open = _gateway_open(cfg)
    out = {"ok": status_ok and nakama_code == 200 and gateway_open, "status_ok": status_ok, "nakama": nakama_code,
           "gateway_port_open": gateway_open, "host": "server"}
    if res.returncode == 255:
        out["error"] = remote.redact(cfg, (res.stderr or "").strip()[:200])
    return out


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
    assert_scratch_name(cfg, cfg.redis_container)
    res = _probe(cfg,
                 f"docker exec {cfg.redis_container} sh -c 'redis-cli ${{REDIS_PASSWORD:+-a \"$REDIS_PASSWORD\"}} "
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
    none; the scratch stack is the lab's alone (the name is checked in `redis_cli`)."""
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
    """CPU% and memory of the scratch game server container."""
    assert_scratch_name(cfg, cfg.gameserver_container)
    res = remote.shell(cfg,
                       f"docker stats --no-stream --format '{{{{.CPUPerc}}}}\t{{{{.MemUsage}}}}' {cfg.gameserver_container}",
                       timeout=30)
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


def _down_external(cfg: LabConfig) -> str:
    """Stop the forwards, run `stack.sh --scratch down` on the stack host, remove the env file and the state."""
    remote.FORWARDS.stop()
    try:
        res = remote.shell(cfg, f"cd {shlex.quote(remote_deploy_dir(cfg))} && ./stack.sh --scratch down", timeout=600)
    except remote.RemoteError as exc:
        raise StackError(f"stack.sh --scratch down could not run on the stack host: {exc}") from exc
    try:
        remote.shell(cfg, f"rm -f {_remote_file(cfg, EXTRA_ENV_NAME)}", timeout=30)
    except remote.RemoteError:
        pass  # the file only holds lab-owned scratch secrets; the down result is what matters
    state = cfg.runs_root / "stack" / "state-external.json"
    if res.returncode == 0 and state.exists():
        state.unlink()
    return f"stack.sh --scratch down exit={res.returncode}"
