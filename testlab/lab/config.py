"""Lab configuration: where the repos, the player and the run artifacts are, and which ports the
isolated (scratch) stack uses.

Defaults come from the workspace layout; every value can be overridden by an optional JSON file
(`--config`, default `<runs_root>/testlab.config.json` when present) and then by CLI flags. Nothing
here is a secret. An external scratch stack runs in a lab-owned copy of backend/deploy whose `.env` is the
dev defaults of `.env.example` (never the stack host's shared `.env`); a local one inherits the server
worktree's `.env`. Both get the lab's own generated JWT/join-token secrets (stack.lab_secrets).
"""

from __future__ import annotations

import os
import re
from dataclasses import dataclass, field, fields
from pathlib import Path

from . import util


def _default_workspace() -> Path:
    env = os.environ.get("RPG_FACTORY_WORKSPACE")
    if env:
        return Path(util.to_windows_path(env)) if util.IS_WINDOWS else Path(env)
    # testlab/lab/config.py -> <factory>/testlab/lab ; the factory checkout lives in the workspace.
    here = Path(__file__).resolve()
    for parent in here.parents:
        if (parent / "rpg-mmo-server").is_dir() and (parent / "IndieRPGMMOAdventure").is_dir():
            return parent
    return Path("C:/Workspaces/UnityIndie")


SERVER_MODES = ("docker", "native")
STACK_MODES = ("local", "external")
# TCP services of the external stack that can be forwarded to 127.0.0.1 (game KCP/UDP cannot: SSH has no UDP).
FORWARD_SERVICES = ("gateway", "nakama")
# Only services the external lab never dials may move independently of its endpoints.
STACK_PORT_NAMES = ("REDIS_PORT", "POSTGRES_PORT", "POSTGRES_GAME_PORT", "NAKAMA_GRPC_PORT",
                    "NAKAMA_CONSOLE_PORT", "NAKAMA_METRICS_PORT", "LOKI_PORT")


def validate_stack_ports(ports: object) -> dict[str, int]:
    if not isinstance(ports, dict):
        raise ValueError("stack_ports must be an object mapping allowed port names to integers")
    for name, port in ports.items():
        if name not in STACK_PORT_NAMES:
            raise ValueError("stack_ports / --stack-port allows only " + ", ".join(STACK_PORT_NAMES))
        if type(port) is not int or not 1024 <= port <= 65535:
            raise ValueError(f"stack_ports / --stack-port {name} must be an integer from 1024 to 65535")
    return dict(ports)


def parse_stack_port(value: str) -> tuple[str, int]:
    name, sep, port = value.partition("=")
    if not sep or re.fullmatch(r"[+-]?[0-9]+", port) is None:
        raise ValueError("--stack-port requires NAME=PORT with an integer port from 1024 to 65535")
    ports = validate_stack_ports({name: int(port)})
    return next(iter(ports.items()))


@dataclass
class LabConfig:
    workspace: Path = field(default_factory=_default_workspace)
    # The server checkout whose backend/deploy/stack.sh runs the scratch stack. A worktree is fine.
    server_repo: Path | None = None
    # The Unity client project (for builds) and the player under test.
    client_project: Path | None = None
    player_exe: Path | None = None
    unity_exe: Path = Path("C:/Program Files/Unity/Hub/Editor/6000.3.9f1/Editor/Unity.exe")
    runs_root: Path | None = None
    wsl_distro: str = "Ubuntu"
    stack_mode: str = "local"
    stack_ssh: str | None = None
    stack_ssh_key: str | None = None
    stack_remote_dir: str | None = None
    stack_public_host: str | None = None
    stack_forward: str = ""
    stack_ports: dict[str, int] = field(default_factory=dict)
    game_port: int = 9300

    # Scratch stack (stack.sh --scratch). Ports are fixed by stack.sh; listed so the lab never
    # guesses them and so a conflict check can name what it found.
    gateway_host: str = "127.0.0.1"
    gateway_port: int = 9000
    nakama_host: str = "127.0.0.1"
    nakama_port: int = 8350
    nakama_key: str = "defaultkey"
    status_port: int = 9501
    gateway_metrics_port: int = 9502
    redis_container: str = "rpgs-redis"
    gameserver_container: str = "rpgs-gameserver"
    container_prefix: str = "rpgs-"

    # Where the game server runs. "docker": the scratch compose service (default, unchanged). "native": a
    # child process of the lab built with the Windows dotnet (lab/native.py), so its Stopwatch is the Windows
    # QPC the players use; Redis, Postgres, Nakama and the gateway stay in the scratch stack.
    server_mode: str = "docker"
    # "auto" (AOT when the platform linker exists, else ReadyToRun JIT), "aot" or "r2r" (lab/native.py).
    native_build: str = "auto"
    # Host ports the scratch compose publishes for the services a native server dials (stack.sh --scratch).
    redis_port: int = 7379
    postgres_game_port: int = 6433

    window_width: int = 800
    window_height: int = 600
    loadtest_exe: Path | None = None

    def __post_init__(self) -> None:
        if not hasattr(self, "explicit"):
            # H6: config keys the caller named (command line or config file) rather than took from the defaults.
            self.explicit: set = set()
        if self.server_mode not in SERVER_MODES:
            raise ValueError(f"server_mode '{self.server_mode}' unknown (want {' or '.join(SERVER_MODES)})")
        if self.stack_mode not in STACK_MODES:
            raise ValueError(f"stack_mode '{self.stack_mode}' unknown (want {' or '.join(STACK_MODES)})")
        self.stack_ports = validate_stack_ports(self.stack_ports)
        if (self.stack_ports or "stack_ports" in self.explicit) and self.stack_mode != "external":
            raise ValueError("stack_ports / --stack-port requires --stack-mode external")
        if self.stack_mode == "external":
            self._resolve_external()
        if self.native_build not in ("auto", "aot", "r2r"):
            raise ValueError(f"native_build '{self.native_build}' unknown (want auto, aot or r2r)")
        self.workspace = Path(self.workspace)
        if self.server_repo is None:
            self.server_repo = self.workspace / "rpg-mmo-server"
        if self.client_project is None:
            self.client_project = self.workspace / "IndieRPGMMOAdventure"
        if self.runs_root is None:
            self.runs_root = self.workspace / ".testlab-runs"
        if self.player_exe is None:
            self.player_exe = self.runs_root / "builds" / "testlab" / "StandaloneWindows64" / "IndieRPGMMOAdventure.exe"
        if self.loadtest_exe is None:
            self.loadtest_exe = self.runs_root / "bin" / ("loadtest.exe" if util.IS_WINDOWS else "loadtest")
        for f in ("server_repo", "client_project", "player_exe", "runs_root", "unity_exe", "loadtest_exe"):
            setattr(self, f, Path(getattr(self, f)))
        # A build directory is accepted for --player: the exe inside it, or inside its
        # StandaloneWindows64 folder (what build-client --out writes).
        if self.player_exe.is_dir():
            for cand in (self.player_exe / "IndieRPGMMOAdventure.exe",
                         self.player_exe / "StandaloneWindows64" / "IndieRPGMMOAdventure.exe"):
                if cand.is_file():
                    self.player_exe = cand
                    break

    def _resolve_external(self) -> None:
        """Fill the external-stack settings from the environment, validate them, derive the player hosts.

        Messages name the flag or variable, never a value."""
        for name, var in (("stack_ssh", "TESTLAB_STACK_SSH"), ("stack_ssh_key", "TESTLAB_STACK_SSH_KEY"),
                          ("stack_remote_dir", "TESTLAB_STACK_REMOTE_DIR"),
                          ("stack_public_host", "TESTLAB_STACK_PUBLIC_HOST")):
            if name not in self.explicit and getattr(self, name) is None and os.environ.get(var):
                setattr(self, name, os.environ[var])
        if not self.stack_ssh:
            raise ValueError("stack_ssh is required for an external stack (set --stack-ssh or TESTLAB_STACK_SSH)")
        if not self.stack_remote_dir:
            raise ValueError("stack_remote_dir is required for an external stack "
                             "(set --stack-remote-dir or TESTLAB_STACK_REMOTE_DIR)")
        if not self.stack_remote_dir.startswith("/"):
            hint = ""
            if re.match(r"^[A-Za-z]:[\\/]", self.stack_remote_dir):
                hint = ("; Git Bash/MSYS may have converted the remote path to a Windows path: "
                        "set MSYS_NO_PATHCONV=1 for --stack-remote-dir, or "
                        "MSYS2_ENV_CONV_EXCL=TESTLAB_STACK_REMOTE_DIR for the environment variable")
            raise ValueError("stack_remote_dir must be an absolute POSIX path (starting with /)" + hint)
        if self.server_mode == "native":
            raise ValueError("server_mode native cannot be used with an external stack "
                             "(a native game server is a local Windows process)")
        # apply() re-runs this: a host derived from an earlier stack_ssh follows a later stack_ssh.
        derived = getattr(self, "_derived_public_host", None)
        if not self.stack_public_host or self.stack_public_host == derived:
            self.stack_public_host = self._derived_public_host = self.stack_ssh.rsplit("@", 1)[-1]
        if not set(self.stack_forwards) <= set(FORWARD_SERVICES):
            raise ValueError(f"stack_forward must list only {' and '.join(FORWARD_SERVICES)}")
        if "gateway_host" not in self.explicit:
            self.gateway_host = "127.0.0.1" if "gateway" in self.stack_forwards else self.stack_public_host
        if "nakama_host" not in self.explicit:
            self.nakama_host = "127.0.0.1" if "nakama" in self.stack_forwards else self.stack_public_host

    @property
    def deploy_dir(self) -> Path:
        return self.server_repo / "backend" / "deploy"

    @property
    def native(self) -> bool:
        return self.server_mode == "native"

    @property
    def external(self) -> bool:
        """True when the scratch stack runs on a remote host reached over SSH."""
        return self.stack_mode == "external"

    @property
    def stack_forwards(self) -> list[str]:
        """The TCP services the players reach through SSH local forwards (subset of FORWARD_SERVICES)."""
        return [part.strip() for part in self.stack_forward.split(",") if part.strip()]

    @property
    def status_host(self) -> str:
        """Host name of the server's HTTP endpoint. A Windows server binds it with HttpListener, which
        without an URL ACL (admin) listens on the `localhost` prefix only and answers 400 to a Host header
        of 127.0.0.1; the container's Linux listener accepts both."""
        return "localhost" if self.native else "127.0.0.1"

    @property
    def status_url(self) -> str:
        return f"http://{self.status_host}:{self.status_port}/status"

    @property
    def metrics_url(self) -> str:
        return f"http://{self.status_host}:{self.status_port}/metrics"

    @property
    def debug_kill_url(self) -> str:
        return f"http://{self.status_host}:{self.status_port}/debug/kill"

    @property
    def debug_entities_url(self) -> str:
        return f"http://{self.status_host}:{self.status_port}/debug/entities"

    def apply(self, overrides: dict) -> "LabConfig":
        names = {f.name for f in fields(self)}
        for key, value in (overrides or {}).items():
            if key not in names:
                raise ValueError(f"unknown config key '{key}' (known: {', '.join(sorted(names))})")
            setattr(self, key, value)
            self.explicit.add(key)
        self.__post_init__()
        return self

    def as_dict(self) -> dict:
        out = {f.name: str(getattr(self, f.name)) if isinstance(getattr(self, f.name), Path) else getattr(self, f.name)
               for f in fields(self)}
        if self.external:
            public = self.stack_public_host
            for key in ("stack_ssh", "stack_ssh_key", "stack_public_host"):
                out[key] = "<set>" if out.get(key) else None
            for key in ("gateway_host", "nakama_host"):
                if out.get(key) == public:
                    out[key] = "<set>"
        else:
            out.pop("stack_ports")
        return out


def load(config_path: Path | None = None, overrides: dict | None = None) -> LabConfig:
    cfg = LabConfig()
    path = config_path or (cfg.runs_root / "testlab.config.json")
    data = util.read_json(path, default=None) if path and Path(path).exists() else None
    if data:
        cfg.apply(data)
    if overrides:
        cfg.apply({k: v for k, v in overrides.items() if v is not None})
    return cfg
