"""Dispatch stack commands to local WSL or an external SSH host."""
from __future__ import annotations
import shlex
import socket
import subprocess
import time
from pathlib import Path
from . import util

RUNNER = None
POPEN = subprocess.Popen

class RemoteError(RuntimeError):
    """A remote command could not be executed safely."""

def _argv(cfg, command: str, copy: bool = False) -> list[str]:
    """Build an SSH or SCP argument vector."""
    args = ["scp" if copy else "ssh", "-o", "BatchMode=yes", "-o", "ConnectTimeout=15", "-o", "ServerAliveInterval=15"]
    if cfg.stack_ssh_key:
        args.extend(["-i", cfg.stack_ssh_key])
    args.append(cfg.stack_ssh)
    if not copy:
        args.extend(["bash", "-lc", command])
    return args

def redact(cfg, text: str) -> str:
    """Remove remote addresses and key paths from text."""
    result = str(text or "")
    for value, replacement in ((cfg.stack_ssh, "<stack host>"), (cfg.stack_public_host, "<stack host>"), (cfg.stack_ssh_key, "<key>")):
        if value:
            result = result.replace(value, replacement)
    return result

def shell(cfg, command: str, timeout: float = 600):
    """Run a command in WSL or on the configured external host."""
    if not cfg.external:
        return util.wsl(cfg.wsl_distro, command, timeout)
    argv = _argv(cfg, command)
    try:
        proc = RUNNER(argv, timeout, None) if RUNNER else subprocess.run(argv, capture_output=True, timeout=timeout)
    except (OSError, subprocess.SubprocessError) as exc:
        raise RemoteError(redact(cfg, exc)) from exc
    stdout = proc.stdout.decode("utf-8", "replace") if isinstance(proc.stdout, bytes) else (proc.stdout or "")
    stderr = proc.stderr.decode("utf-8", "replace") if isinstance(proc.stderr, bytes) else (proc.stderr or "")
    return subprocess.CompletedProcess(argv, proc.returncode, stdout.replace("\r", ""), stderr.replace("\r", ""))

def copy_from(cfg, remote_path: str, local_path: Path, timeout: float = 600):
    """Copy a remote file to the local run directory."""
    if not cfg.external:
        return shell(cfg, f"cat {shlex.quote(str(remote_path))}", timeout)
    argv = _argv(cfg, "", copy=True)
    argv.extend([f"{cfg.stack_ssh}:{remote_path}", str(local_path)])
    try:
        proc = RUNNER(argv, timeout, None) if RUNNER else subprocess.run(argv, capture_output=True, timeout=timeout)
    except (OSError, subprocess.SubprocessError) as exc:
        raise RemoteError(redact(cfg, exc)) from exc
    if proc.returncode:
        stderr = proc.stderr.decode("utf-8", "replace") if isinstance(proc.stderr, bytes) else proc.stderr
        raise RemoteError(redact(cfg, stderr))
    return proc

def write_text(cfg, remote_path: str, text: str, timeout: float = 60):
    """Write text to a remote file with mode 0600."""
    if not cfg.external:
        Path(remote_path).write_text(text, encoding="utf-8")
        return
    argv = _argv(cfg, f"umask 077 && cat > {shlex.quote(str(remote_path))}")
    try:
        proc = RUNNER(argv, timeout, text.encode()) if RUNNER else subprocess.run(argv, input=text.encode(), capture_output=True, timeout=timeout)
    except (OSError, subprocess.SubprocessError) as exc:
        raise RemoteError(redact(cfg, exc)) from exc
    if proc.returncode:
        stderr = proc.stderr.decode("utf-8", "replace") if isinstance(proc.stderr, bytes) else proc.stderr
        raise RemoteError(redact(cfg, stderr))

def _port_open(port: int) -> bool:
    with socket.socket() as sock:
        sock.settimeout(0.2)
        return sock.connect_ex(("127.0.0.1", port)) == 0

class Forwards:
    """Own and tear down one SSH process carrying local TCP forwards."""
    def __init__(self):
        self.proc = None
        self.ports = []
    @property
    def held(self) -> bool:
        return self.proc is not None and self.proc.poll() is None
    def start(self, cfg, ports: list[int]):
        """Start forwards after checking that each local port is available."""
        if not cfg.external or not ports:
            return self
        for port in ports:
            if _port_open(port):
                raise RemoteError(f"local forward port {port} is already in use")
        args = ["ssh", "-N", "-o", "BatchMode=yes", "-o", "ConnectTimeout=15", "-o", "ServerAliveInterval=15", "-o", "ExitOnForwardFailure=yes"]
        if cfg.stack_ssh_key:
            args.extend(["-i", cfg.stack_ssh_key])
        for port in ports:
            args.extend(["-L", f"127.0.0.1:{port}:127.0.0.1:{port}"])
        args.append(cfg.stack_ssh)
        self.proc = POPEN(args, stdout=subprocess.DEVNULL, stderr=subprocess.PIPE)
        self.ports = list(ports)
        deadline = time.monotonic() + 15
        while time.monotonic() < deadline:
            if self.proc.poll() is not None:
                stderr = self.proc.stderr.read() if self.proc.stderr else b""
                raise RemoteError(redact(cfg, f"SSH local forwards exited: {stderr}"))
            if all(_port_open(port) for port in ports):
                return self
            time.sleep(0.1)
        self.stop()
        raise RemoteError(redact(cfg, "SSH local forwards did not become ready"))
    def stop(self):
        """Stop only the SSH process owned by this instance."""
        proc, self.proc = self.proc, None
        if proc is not None and proc.poll() is None:
            util.kill_tree(proc.pid)

FORWARDS = Forwards()
def describe(cfg) -> dict:
    """Describe stack placement without exposing addresses."""
    return {"mode": cfg.stack_mode, "server_host": "server host (external, over SSH)" if cfg.external else "client host (WSL)", "client_host": "this PC"}
