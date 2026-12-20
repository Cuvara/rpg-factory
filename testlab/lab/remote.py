"""Where the scratch stack runs: local WSL (default) or an external Linux host reached over SSH.

`shell` is the single dispatcher every stack command goes through. In local mode it is exactly
`util.wsl(cfg.wsl_distro, command, timeout)`. In external mode it runs the same command with `bash -c` on the
remote host. The players always run on this PC; only the server stack moves.

No address, destination or key path leaves this module unredacted: errors and anything built from remote
output pass through `redact`. Tests replace `RUNNER` and `POPEN`; no test runs a real ssh or scp.
"""

from __future__ import annotations

import re
import shlex
import socket
import subprocess
import tempfile
import time
from pathlib import Path

from . import util

SSH_OPTIONS = ["-o", "BatchMode=yes", "-o", "ConnectTimeout=15", "-o", "ServerAliveInterval=15"]
FORWARD_READY_TIMEOUT_S = 15.0


class RemoteError(RuntimeError):
    """A remote command or forward could not be run. The message is already redacted."""


def _run(argv: list[str], timeout: float, input_bytes: bytes | None):
    """Default RUNNER: run `argv`, return a CompletedProcess with bytes output."""
    if input_bytes is None:
        return subprocess.run(argv, stdin=subprocess.DEVNULL, capture_output=True, timeout=timeout)
    return subprocess.run(argv, input=input_bytes, capture_output=True, timeout=timeout)


# Replaceable in tests: RUNNER(argv, timeout, input_bytes) -> CompletedProcess; POPEN(argv, **kw) -> Popen-like.
RUNNER = _run
POPEN = subprocess.Popen


def redact(cfg, text) -> str:
    """Replace the ssh destination, its host part, the public host and the key path in `text`.

    Local mode has nothing to hide: the text is returned unchanged."""
    result = str(text if text is not None else "")
    if not cfg.external:
        return result
    for value in sorted({cfg.stack_ssh, cfg.stack_public_host}, key=lambda v: -len(v or "")):
        if value:
            result = re.sub(rf"(?<![\w-]){re.escape(value)}(?![\w-])", "<stack host>", result)
    host = (cfg.stack_ssh or "").rsplit("@", 1)[-1]
    if host:
        result = re.sub(rf"(?<![\w-]){re.escape(host)}(?![\w-])", "<stack host>", result)
    if cfg.stack_ssh_key:
        for variant in {cfg.stack_ssh_key, cfg.stack_ssh_key.replace("\\", "/"), cfg.stack_ssh_key.replace("/", "\\")}:
            result = result.replace(variant, "<key>")
    return result


def _ssh_argv(cfg, program: str, *tail: str) -> list[str]:
    """`program` (ssh or scp) with the shared options and the identity file, then `tail`."""
    argv = [program, *SSH_OPTIONS]
    if cfg.stack_ssh_key:
        argv.extend(["-i", cfg.stack_ssh_key])
    argv.extend(tail)
    return argv


def _text(value) -> str:
    """Decode process output (bytes or str) and drop carriage returns, like util.wsl."""
    if isinstance(value, bytes):
        value = value.decode("utf-8", "replace")
    return (value or "").replace("\r", "")


def _execute(cfg, argv: list[str], timeout: float, input_bytes: bytes | None = None):
    """Run `argv` through RUNNER. Output is text; a launch failure or timeout raises RemoteError."""
    try:
        proc = RUNNER(argv, timeout, input_bytes)
    except subprocess.TimeoutExpired as exc:
        raise RemoteError(f"remote command timed out after {timeout:.0f}s") from exc
    except (OSError, subprocess.SubprocessError) as exc:
        raise RemoteError(redact(cfg, f"{type(exc).__name__}: {exc}")) from exc
    return subprocess.CompletedProcess(argv, proc.returncode, _text(proc.stdout), _text(proc.stderr))


def shell(cfg, command: str, timeout: float = 600):
    """Run a bash command in WSL (local mode) or on the stack host over SSH (external mode)."""
    if not cfg.external:
        return util.wsl(cfg.wsl_distro, command, timeout=timeout)
    # ssh joins its arguments with spaces and the remote login shell parses the result: the command is
    # quoted once here so that `bash -c` receives it as one word.
    return _execute(cfg, _ssh_argv(cfg, "ssh", cfg.stack_ssh, f"bash -c {shlex.quote(command)}"), timeout)


def copy_from(cfg, remote_path: str, local_path: Path, timeout: float = 600) -> None:
    """Copy one remote file to `local_path` with scp (external mode only)."""
    if not cfg.external:
        raise RemoteError("copy_from is only available for an external stack")
    argv = _ssh_argv(cfg, "scp", "-q", f"{cfg.stack_ssh}:{remote_path}", str(local_path))
    res = _execute(cfg, argv, timeout)
    if res.returncode != 0:
        raise RemoteError(f"scp failed (exit {res.returncode}): " + redact(cfg, res.stderr.strip()[:400]))


def write_text(cfg, remote_path: str, text: str, timeout: float = 60) -> None:
    """Write `text` to a remote file readable by its owner only (stdin of `umask 077 && cat > path`)."""
    if not cfg.external:
        raise RemoteError("write_text is only available for an external stack")
    command = f"umask 077 && cat > {shlex.quote(str(remote_path))}"
    argv = _ssh_argv(cfg, "ssh", cfg.stack_ssh, f"bash -c {shlex.quote(command)}")
    res = _execute(cfg, argv, timeout, text.encode("utf-8"))
    if res.returncode != 0:
        raise RemoteError(f"writing a remote file failed (exit {res.returncode}): "
                          + redact(cfg, res.stderr.strip()[:400]))


def _port_open(port: int, host: str = "127.0.0.1") -> bool:
    """True when something on this PC accepts a TCP connection on `port`."""
    with socket.socket(socket.AF_INET, socket.SOCK_STREAM) as sock:
        sock.settimeout(0.2)
        return sock.connect_ex((host, port)) == 0


class Forwards:
    """One `ssh -N` process that carries local TCP forwards to the stack host (127.0.0.1:p -> 127.0.0.1:p).

    The lab owns exactly this process: stop() ends its PID and nothing else."""

    def __init__(self) -> None:
        self.proc = None
        self.ports: list[int] = []
        self._stderr_path: Path | None = None
        self._cfg = None

    @property
    def held(self) -> bool:
        """True while the owned ssh process runs."""
        return self.proc is not None and self.proc.poll() is None

    def start(self, cfg, ports: list[int]) -> "Forwards":
        """Open the forwards and wait until every local port accepts a connection."""
        if not cfg.external or not ports:
            return self
        for port in ports:
            if _port_open(port):
                raise RemoteError(f"local port {port} is already in use (a local scratch stack, a native server or "
                                  "another forward holds it): cannot forward it from the stack host")
        argv = _ssh_argv(cfg, "ssh", "-N", "-o", "ExitOnForwardFailure=yes", "-o", "LogLevel=ERROR")
        for port in ports:
            argv.extend(["-L", f"127.0.0.1:{port}:127.0.0.1:{port}"])
        argv.append(cfg.stack_ssh)
        try:
            log_dir = cfg.runs_root / "stack"
            log_dir.mkdir(parents=True, exist_ok=True)
            # A refused forwarded connection can write a diagnostic on every probe. A regular file
            # cannot fill an undrained pipe and stall ssh's event loop during a server restart.
            with tempfile.NamedTemporaryFile(dir=log_dir, prefix="forwards-stderr-", suffix=".log",
                                             delete=False) as stderr:
                self._stderr_path = Path(stderr.name)
                self._cfg = cfg
                # Retain this start's diagnostics only; repeated runs share the stack directory.
                for previous in log_dir.glob("forwards-stderr-*.log"):
                    if previous != self._stderr_path:
                        try:
                            previous.unlink()
                        except OSError:
                            pass  # A locked diagnostic file must not prevent forwarding.
                self.proc = POPEN(argv, stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL, stderr=stderr)
        except OSError as exc:
            raise RemoteError(redact(cfg, f"cannot start the SSH forwards for ports {ports}: {exc}")) from exc
        self.ports = list(ports)
        deadline = time.monotonic() + FORWARD_READY_TIMEOUT_S
        while time.monotonic() < deadline:
            if self.proc.poll() is not None:
                raise RemoteError(f"SSH forwards for ports {ports} exited (code {self.proc.returncode}): "
                                  + redact(cfg, self._stderr()))
            if all(_port_open(port) for port in ports):
                return self
            time.sleep(0.1)
        waiting = [port for port in ports if not _port_open(port)]
        error = self._stderr()
        self.stop()
        raise RemoteError(f"SSH forwards for ports {waiting} did not accept connections within "
                          f"{FORWARD_READY_TIMEOUT_S:.0f}s" + (": " + redact(cfg, error) if error else ""))

    def ensure(self, cfg, ports: list[int]) -> "Forwards":
        """Keep the forwards for `ports`: reuse the running ones, replace ones that differ or died."""
        if self.held and sorted(self.ports) == sorted(ports):
            return self
        self.stop()
        return self.start(cfg, ports)

    def _stderr(self) -> str:
        """Read and redact the owned diagnostic file after ssh exited."""
        if self._stderr_path is None or self.proc is None or self.proc.poll() is None:
            return ""
        try:
            text = redact(self._cfg, _text(self._stderr_path.read_bytes()))
        except OSError:
            return ""
        # Keep the saved diagnostics redacted too, once the writer has exited.
        try:
            self._stderr_path.write_text(text, encoding="utf-8")
        except OSError:
            pass
        return text.strip()[:400]

    def stop(self) -> None:
        """End only the ssh process this object started."""
        proc = self.proc
        self.ports = []
        if proc is not None and proc.poll() is None:
            util.kill_tree(proc.pid)
        self._stderr()
        self.proc = None


FORWARDS = Forwards()


def describe(cfg) -> dict:
    """Where the stack runs, in words (no address)."""
    return {"mode": "external" if cfg.external else "local",
            "server_host": "server host (external, over SSH)" if cfg.external else "client host (WSL)",
            "client_host": "this PC"}
