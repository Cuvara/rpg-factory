"""Unit tests for the external stack mode (lab/remote.py, lab/config.py, lab/stack.py, lab/provenance.py) and its
wiring (testlab.py flags and lifecycle, lab/runner.py meta, lab/hostguard.py preflight P1-P7 in external mode).

The stack runs on a remote Linux host reached over SSH; the players stay on this PC. Every remote operation is
tested against a scripted stand-in for `remote.RUNNER` / `remote.POPEN` that records the argv and never starts a
process: no test runs ssh, scp, wsl or docker. Hosts and keys are documentation values only
(testlab@stack.invalid, 203.0.113.x).

    python3 -B testlab/tests/test_external.py
"""

from __future__ import annotations

import argparse
import calendar
import contextlib
import hashlib
import io
import json
import os
import re
import shlex
import subprocess
import sys
import tempfile
import time
import unittest
from pathlib import Path
from unittest import mock

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
sys.path.insert(0, str(Path(__file__).resolve().parent))

import testlab as cli  # noqa: E402
import test_lab as helpers  # noqa: E402  (its CleanupTests._patched_run builds a fully patched runner; not collected here)
from lab import analyze, clients, config, hostguard, provenance, remote, runner, stack, util  # noqa: E402

SSH = "testlab@stack.invalid"
HOST = "stack.invalid"
IP = "203.0.113.10"
KEY = "C:/keys/stack-test.key"
REMOTE_DIR = "/srv/test lab"
DEPLOY = "/srv/test lab/backend/deploy"      # the server checkout's deploy dir: read-only probes only
COPY = "/srv/test lab/backend/.testlab-deploy"  # the lab-owned scratch copy stack.sh and compose run in
SHA = "a" * 40
STATUS_PORT = 9501
METRICS_PORT = 9502
GATEWAY_PORT = 9000
NAKAMA_PORT = 8350
GAME_PORT = 9300
# Container IDs the fake docker ps resolves the scratch compose services to (scratch_container_id).
GS_ID = "a1" * 32
REDIS_ID = "b2" * 32
GW_ID = "c3" * 32
SERVICE_IDS = {"gameserver-dotnet": GS_ID, "redis": REDIS_ID, "gateway": GW_ID}


def lookup(service: str) -> str:
    """The docker ps command stack.scratch_container_id runs for one compose service of the scratch project."""
    return ("docker ps --all --quiet --no-trunc --filter label=com.docker.compose.project=rpg-mmo-scratch "
            f"--filter label=com.docker.compose.service={service}")


def service_needle(service: str) -> str:
    return f"label=com.docker.compose.service={service}"


def up_action(record: dict) -> str:
    """The record's `stack.sh --scratch up` action (the scratch copy refresh is recorded before it)."""
    return next(action for action in record["actions"] if action.startswith("stack.sh --scratch up"))


class FakeProc:
    """Popen-like process of the SSH forwards."""

    def __init__(self, pid: int, argv: list, ports: list, exit_code=None, stderr: str = ""):
        self.pid = pid
        self.args = argv
        self.ports = ports
        self.returncode = exit_code
        self.stderr = io.BytesIO(stderr.encode())

    def poll(self):
        return self.returncode


class FakeRemote:
    """Stands in for remote.RUNNER and remote.POPEN: records every call, answers from scripted rules."""

    def __init__(self):
        self.calls = []             # (kind, argv, data, command, timeout) in call order; kind "run" or "popen"
        self.rules = []             # newest first: (needle, stdout, code, stderr, effect)
        self.listening = set()      # local ports that accept a connection
        self.procs = []
        self.popen_exit = None      # (code, stderr): the next forwards process exits at once
        self.popen_ready = True     # False: the forwards process runs but never opens its ports

    def on(self, needle: str, stdout="", code: int = 0, stderr: str = "", effect=None) -> None:
        """Answer every command that contains `needle` (the newest rule wins). `stdout` may be a callable of the
        command (evaluated after `effect`) returning the text or a (code, stdout, stderr) tuple."""
        self.rules.insert(0, (needle, stdout, code, stderr, effect))

    @staticmethod
    def command_of(argv: list) -> str:
        """What the remote `bash -c` receives for an ssh argv; the whole argv text for anything else."""
        if argv[0] == "ssh" and argv[-1].startswith("bash -c "):
            return shlex.split(argv[-1])[2]
        return " ".join(argv)

    def run(self, argv, timeout, data):
        command = self.command_of(argv)
        self.calls.append(("run", argv, data, command, timeout))
        for needle, stdout, code, stderr, effect in self.rules:
            if needle in command:
                if effect is not None:
                    effect(argv)
                text = stdout(command) if callable(stdout) else stdout
                if isinstance(text, tuple):             # (code, stdout, stderr) from a callable
                    code, text, stderr = text
                return subprocess.CompletedProcess(argv, code, text.encode(), stderr.encode())
        return subprocess.CompletedProcess(argv, 0, b"", b"")

    def popen(self, argv, **kwargs):
        self.calls.append(("popen", argv, kwargs, " ".join(argv), None))
        ports = [int(argv[i + 1].split(":")[1]) for i, arg in enumerate(argv) if arg == "-L"]
        exit_code, stderr = self.popen_exit or (None, "")
        if kwargs.get("stderr") not in (None, subprocess.PIPE, subprocess.DEVNULL):
            kwargs["stderr"].write(stderr.encode())
            kwargs["stderr"].flush()
        proc = FakeProc(4200 + len(self.procs), argv, ports, exit_code, stderr)
        self.procs.append(proc)
        if exit_code is None and self.popen_ready:
            self.listening.update(ports)
        return proc

    def kill(self, pid: int) -> bool:
        """util.kill_tree: end the process and close its ports."""
        for proc in self.procs:
            if proc.pid == pid and proc.returncode is None:
                proc.returncode = -9
                self.listening.difference_update(proc.ports)
        return True

    def commands(self, kind: str = "run") -> list:
        return [call[3] for call in self.calls if call[0] == kind]

    def ran(self, needle: str) -> list:
        return [command for command in self.commands() if needle in command]


class ExternalCase(unittest.TestCase):
    """A temp workspace, an external config, and the fake remote wired into the modules."""

    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.tmp = Path(tmp.name)
        env = {k: v for k, v in os.environ.items() if not k.startswith("TESTLAB_STACK_")}
        patcher = mock.patch.dict(os.environ, env, clear=True)
        patcher.start()
        self.addCleanup(patcher.stop)
        self.fake = FakeRemote()
        self.forwards = remote.Forwards()
        for target, name, value in ((remote, "RUNNER", self.fake.run), (remote, "POPEN", self.fake.popen),
                                    (remote, "FORWARDS", self.forwards),
                                    (remote, "_port_open", lambda port, host="127.0.0.1": port in self.fake.listening),
                                    (remote.util, "kill_tree", self.fake.kill),
                                    (remote.time, "sleep", lambda seconds: None)):
            patched = mock.patch.object(target, name, value)
            patched.start()
            self.addCleanup(patched.stop)
        # Each scratch compose service resolves to one container (tests override a service to model 0 or 2).
        for service, cid in SERVICE_IDS.items():
            self.fake.on(service_needle(service), stdout=cid + "\n")
        self.script_scratch_copy()
        self.cfg = self.make_cfg()

    # Needles of the four commands of stack._prepare_scratch_deploy: guard, refresh, check, .env write.
    GUARD, REFRESH, CHECK, WRITE = "realpath -e", "tar -cf -", "echo stack-sh-clean", "echo env-regular"

    def script_scratch_copy(self, dst: str = COPY) -> None:
        """The scratch copy on the stack host is a directory of its own with a regular .env.example and a stack.sh
        that does not name deploy/.env."""
        self.fake.on(self.GUARD, stdout=f"src={DEPLOY}\ndst={dst}\n")
        self.fake.on(self.CHECK, stdout="example-ok\nstack-sh-clean\n")
        self.fake.on(self.WRITE, stdout="env-regular\n")

    def make_cfg(self, **kw) -> config.LabConfig:
        values = dict(workspace=self.tmp, runs_root=self.tmp / "runs", stack_mode="external", stack_ssh=SSH,
                      stack_ssh_key=KEY, stack_remote_dir=REMOTE_DIR)
        values.update(kw)
        return config.LabConfig(**values)

    def make_local(self, **kw) -> config.LabConfig:
        return config.LabConfig(workspace=self.tmp, runs_root=self.tmp / "runs", server_repo=self.tmp / "server", **kw)

    def script_healthy(self) -> None:
        """The remote stack answers: /status ok, Nakama 200, gateway port open, the map registered."""
        self.fake.on("curl -fsS", stdout='{"ok": true}')
        self.fake.on("/healthcheck", stdout="200")
        self.fake.on("/dev/tcp/", code=0)
        self.fake.on("smembers", stdout="gs-dotnet-map_01\n")


class ConfigTests(ExternalCase):
    def test_local_is_the_default_and_carries_no_stack_settings(self):
        cfg = self.make_local()
        self.assertEqual(cfg.stack_mode, "local")
        self.assertFalse(cfg.external)
        self.assertIsNone(cfg.stack_ssh)
        self.assertEqual((cfg.gateway_host, cfg.nakama_host), ("127.0.0.1", "127.0.0.1"))
        self.assertIsNone(cfg.as_dict()["stack_ssh"])

    def test_unknown_stack_mode_is_refused(self):
        with self.assertRaisesRegex(ValueError, "stack_mode"):
            self.make_local(stack_mode="cloud")

    def test_external_requires_ssh_and_remote_dir_and_names_the_setting(self):
        with self.assertRaisesRegex(ValueError, "TESTLAB_STACK_SSH"):
            self.make_cfg(stack_ssh=None)
        with self.assertRaisesRegex(ValueError, "TESTLAB_STACK_REMOTE_DIR"):
            self.make_cfg(stack_remote_dir=None)

    def test_remote_dir_must_be_absolute_and_the_message_does_not_echo_it(self):
        with self.assertRaises(ValueError) as caught:
            self.make_cfg(stack_remote_dir="relative/secret-dir")
        self.assertNotIn("secret-dir", str(caught.exception))
        self.assertNotIn("MSYS", str(caught.exception))

    def test_windows_remote_dir_has_an_msys_hint_without_echoing_the_path(self):
        for path in ("C:/Program Files/Git/srv/secret-dir", r"C:\msys64\srv\secret-dir"):
            with self.subTest(path=path), self.assertRaises(ValueError) as caught:
                self.make_cfg(stack_remote_dir=path)
            message = str(caught.exception)
            self.assertIn("absolute POSIX path", message)
            self.assertIn("MSYS_NO_PATHCONV=1", message)
            self.assertIn("MSYS2_ENV_CONV_EXCL=TESTLAB_STACK_REMOTE_DIR", message)
            self.assertNotIn("secret-dir", message)

    def test_an_environment_path_converted_by_msys_has_the_same_hint(self):
        with mock.patch.dict(os.environ, {"TESTLAB_STACK_REMOTE_DIR": "C:/Program Files/Git/srv/secret-dir"}):
            with self.assertRaisesRegex(ValueError, "MSYS_NO_PATHCONV=1"):
                self.make_cfg(stack_remote_dir=None)

    def test_native_server_cannot_use_an_external_stack(self):
        with self.assertRaisesRegex(ValueError, "native"):
            self.make_cfg(server_mode="native")

    def test_stack_forward_accepts_only_gateway_and_nakama(self):
        with self.assertRaisesRegex(ValueError, "stack_forward"):
            self.make_cfg(stack_forward="gateway,redis")
        self.assertEqual(self.make_cfg(stack_forward="gateway, nakama").stack_forwards, ["gateway", "nakama"])

    def test_stack_ports_accept_only_undialled_services_and_integer_unprivileged_ports(self):
        ports = {name: 12000 + i for i, name in enumerate(config.STACK_PORT_NAMES)}
        self.assertEqual(self.make_cfg(stack_ports=ports).stack_ports, ports)
        self.assertEqual(self.make_cfg(stack_ports={"REDIS_PORT": 1024}).stack_ports, {"REDIS_PORT": 1024})
        self.assertEqual(self.make_cfg(stack_ports={"REDIS_PORT": 65535}).stack_ports, {"REDIS_PORT": 65535})
        for bad in ("GATEWAY_CONTAINER_PORT", "GAMESERVER_CONTAINER_PORT", "NAKAMA_HTTP_PORT",
                    "GATEWAY_METRICS_PORT", "GAMESERVER_METRICS_PORT", "UNKNOWN_PORT"):
            with self.subTest(name=bad), self.assertRaisesRegex(ValueError, "allows only"):
                self.make_cfg(stack_ports={bad: 7399})
        for bad in (True, False, "7399", 7399.0, None, 1023, 65536, -1):
            with self.subTest(port=bad), self.assertRaisesRegex(ValueError, "integer from 1024 to 65535"):
                self.make_cfg(stack_ports={"REDIS_PORT": bad})
        for bad in (None, [], "REDIS_PORT=7399"):
            with self.subTest(value=bad), self.assertRaisesRegex(ValueError, "must be an object"):
                self.make_cfg(stack_ports=bad)

    def test_stack_ports_are_external_only_and_recorded_as_numbers(self):
        with self.assertRaisesRegex(ValueError, "requires --stack-mode external"):
            self.make_local(stack_ports={"REDIS_PORT": 7399})
        shown = self.make_cfg(stack_ports={"REDIS_PORT": 7399}).as_dict()
        self.assertEqual(shown["stack_ports"], {"REDIS_PORT": 7399})
        self.assertIs(type(shown["stack_ports"]["REDIS_PORT"]), int)

    def test_environment_fills_unset_settings_only(self):
        env = {"TESTLAB_STACK_SSH": "ops@env.invalid", "TESTLAB_STACK_SSH_KEY": "C:/keys/env.key",
               "TESTLAB_STACK_REMOTE_DIR": "/srv/env", "TESTLAB_STACK_PUBLIC_HOST": IP}
        with mock.patch.dict(os.environ, env):
            cfg = config.LabConfig(workspace=self.tmp, runs_root=self.tmp / "runs", stack_mode="external")
            self.assertEqual((cfg.stack_ssh, cfg.stack_ssh_key, cfg.stack_remote_dir, cfg.stack_public_host),
                             ("ops@env.invalid", "C:/keys/env.key", "/srv/env", IP))
            explicit = self.make_cfg()
            self.assertEqual((explicit.stack_ssh, explicit.stack_ssh_key, explicit.stack_remote_dir), (SSH, KEY, REMOTE_DIR))

    def test_environment_is_ignored_in_local_mode(self):
        with mock.patch.dict(os.environ, {"TESTLAB_STACK_SSH": SSH}):
            self.assertIsNone(self.make_local().stack_ssh)

    def test_public_host_defaults_to_the_host_part_of_the_ssh_destination(self):
        self.assertEqual(self.make_cfg().stack_public_host, HOST)
        self.assertEqual(self.make_cfg(stack_ssh="stackbox").stack_public_host, "stackbox")
        self.assertEqual(self.make_cfg(stack_public_host=IP).stack_public_host, IP)

    def test_a_later_ssh_destination_moves_a_derived_public_host(self):
        cfg = self.make_cfg()
        cfg.apply({"stack_ssh": "ops@other.invalid"})
        self.assertEqual((cfg.stack_public_host, cfg.gateway_host), ("other.invalid", "other.invalid"))

    def test_player_hosts_follow_the_forwarded_services(self):
        plain = self.make_cfg()
        self.assertEqual((plain.gateway_host, plain.nakama_host), (HOST, HOST))
        gateway = self.make_cfg(stack_forward="gateway")
        self.assertEqual((gateway.gateway_host, gateway.nakama_host), ("127.0.0.1", HOST))
        both = self.make_cfg(stack_forward="gateway,nakama")
        self.assertEqual((both.gateway_host, both.nakama_host), ("127.0.0.1", "127.0.0.1"))
        explicit = self.make_cfg()
        explicit.apply({"gateway_host": "10.0.0.5"})
        self.assertEqual(explicit.gateway_host, "10.0.0.5")

    def test_as_dict_redacts_the_address_the_key_and_the_hosts_derived_from_it(self):
        values = self.make_cfg(stack_public_host=IP).as_dict()
        self.assertEqual((values["stack_ssh"], values["stack_ssh_key"], values["stack_public_host"]),
                         ("<set>", "<set>", "<set>"))
        self.assertEqual((values["gateway_host"], values["nakama_host"]), ("<set>", "<set>"))
        text = json.dumps(values)
        for secret in (HOST, IP, "stack-test.key", "testlab@"):
            self.assertNotIn(secret, text)
        forwarded = self.make_cfg(stack_forward="gateway").as_dict()
        self.assertEqual((forwarded["gateway_host"], forwarded["nakama_host"]), ("127.0.0.1", "<set>"))

    def test_as_dict_of_a_local_config_is_the_plain_field_dump(self):
        values = self.make_local().as_dict()
        self.assertEqual(values["wsl_distro"], "Ubuntu")
        self.assertEqual(values["gateway_host"], "127.0.0.1")
        self.assertEqual(values["stack_mode"], "local")


class RemoteLayerTests(ExternalCase):
    def test_shell_builds_a_batch_mode_ssh_command_with_the_key_and_one_quoted_remote_command(self):
        command = "echo 'a b' \"$HOME\"; docker ps --format '{{.Names}}'"
        self.fake.on("echo", stdout="hi\r\n")
        res = remote.shell(self.cfg, command, timeout=42)
        _, argv, data, _, timeout = self.fake.calls[0]
        self.assertEqual(argv[:7], ["ssh", "-o", "BatchMode=yes", "-o", "ConnectTimeout=15",
                                    "-o", "ServerAliveInterval=15"])
        self.assertEqual(argv[7:10], ["-i", KEY, SSH])
        self.assertEqual(len(argv), 11)
        self.assertEqual(shlex.split(argv[10]), ["bash", "-c", command])
        self.assertEqual((data, timeout), (None, 42))
        self.assertEqual((res.returncode, res.stdout), (0, "hi\n"))

    def test_shell_without_a_key_has_no_identity_option(self):
        cfg = self.make_cfg(stack_ssh_key=None)
        remote.shell(cfg, "true")
        self.assertNotIn("-i", self.fake.calls[0][1])

    def test_shell_returns_exit_code_and_text_without_carriage_returns(self):
        self.fake.on("fail", stdout="out\r\n", code=3, stderr="boom\r\n")
        res = remote.shell(self.cfg, "fail")
        self.assertEqual((res.returncode, res.stdout, res.stderr), (3, "out\n", "boom\n"))

    def test_shell_launch_failure_is_a_redacted_remote_error(self):
        def broken(argv, timeout, data):
            raise OSError(f"cannot run ssh to {SSH}")
        with mock.patch.object(remote, "RUNNER", broken):
            with self.assertRaises(remote.RemoteError) as caught:
                remote.shell(self.cfg, "true")
        self.assertNotIn(HOST, str(caught.exception))
        self.assertIn("<stack host>", str(caught.exception))

    def test_shell_timeout_is_a_remote_error(self):
        def slow(argv, timeout, data):
            raise subprocess.TimeoutExpired(argv, timeout)
        with mock.patch.object(remote, "RUNNER", slow):
            with self.assertRaisesRegex(remote.RemoteError, "timed out after 7s"):
                remote.shell(self.cfg, "true", timeout=7)

    def test_local_shell_is_util_wsl_with_the_same_arguments(self):
        done = subprocess.CompletedProcess([], 0, "out", "")
        with mock.patch.object(util, "wsl", return_value=done) as wsl:
            res = remote.shell(self.make_local(), "echo x", timeout=12)
        wsl.assert_called_once_with("Ubuntu", "echo x", timeout=12)
        self.assertIs(res, done)
        self.assertEqual(self.fake.calls, [])

    def test_copy_from_uses_scp_with_the_same_options(self):
        remote.copy_from(self.cfg, "/tmp/trace.csv", self.tmp / "out.csv")
        argv = self.fake.calls[0][1]
        self.assertEqual(argv[0], "scp")
        self.assertEqual(argv[1:7], ["-o", "BatchMode=yes", "-o", "ConnectTimeout=15", "-o", "ServerAliveInterval=15"])
        self.assertEqual(argv[7:9], ["-i", KEY])
        self.assertEqual(argv[-2:], [f"{SSH}:/tmp/trace.csv", str(self.tmp / "out.csv")])

    def test_copy_from_failure_is_redacted(self):
        self.fake.on("scp", code=1, stderr=f"{SSH}: Permission denied (publickey)")
        with self.assertRaises(remote.RemoteError) as caught:
            remote.copy_from(self.cfg, "/tmp/trace.csv", self.tmp / "out.csv")
        self.assertIn("Permission denied", str(caught.exception))
        self.assertNotIn(HOST, str(caught.exception))

    def test_write_text_sends_the_text_on_stdin_with_a_private_umask(self):
        remote.write_text(self.cfg, f"{DEPLOY}/.testlab-extra.env", "A=1\nB=two words\n")
        _, argv, data, command, _ = self.fake.calls[0]
        self.assertEqual(data, b"A=1\nB=two words\n")
        self.assertEqual(command, f"umask 077 && cat > {shlex.quote(DEPLOY + '/.testlab-extra.env')}")
        self.assertEqual(argv[0], "ssh")

    def test_write_text_failure_is_redacted(self):
        self.fake.on("umask 077", code=1, stderr=f"cat: {SSH}: no space left")
        with self.assertRaises(remote.RemoteError) as caught:
            remote.write_text(self.cfg, "/srv/x", "A=1\n")
        self.assertNotIn(HOST, str(caught.exception))

    def test_copy_and_write_exist_only_for_an_external_stack(self):
        local = self.make_local()
        with self.assertRaises(remote.RemoteError):
            remote.copy_from(local, "/tmp/x", self.tmp / "x")
        with self.assertRaises(remote.RemoteError):
            remote.write_text(local, "/tmp/x", "A=1\n")
        self.assertEqual(self.fake.calls, [])

    def test_redact_removes_destination_host_address_and_key_path(self):
        cfg = self.make_cfg(stack_public_host=IP)
        text = f"connect to {SSH} port 22; {HOST}; {IP}. key {KEY} and C:\\keys\\stack-test.key"
        out = remote.redact(cfg, text)
        for secret in (SSH, HOST, IP, "stack-test.key"):
            self.assertNotIn(secret, out)
        self.assertIn("<stack host>", out)
        self.assertIn("<key>", out)

    def test_redact_replaces_whole_tokens_only_and_leaves_local_text_alone(self):
        self.assertEqual(remote.redact(self.cfg, f"{HOST}x and x{HOST}"), f"{HOST}x and x{HOST}")
        self.assertEqual(remote.redact(self.make_local(), f"{SSH} {IP}"), f"{SSH} {IP}")
        self.assertEqual(remote.redact(self.cfg, None), "")

    def test_describe_names_the_hosts_without_an_address(self):
        external = remote.describe(self.cfg)
        self.assertEqual(external["mode"], "external")
        self.assertEqual(external["server_host"], "server host (external, over SSH)")
        self.assertEqual(external["client_host"], "this PC")
        local = remote.describe(self.make_local())
        self.assertEqual((local["mode"], local["server_host"]), ("local", "client host (WSL)"))
        self.assertNotIn(HOST, json.dumps(external))


class ForwardsTests(ExternalCase):
    def test_start_opens_one_ssh_process_with_every_local_forward(self):
        self.forwards.start(self.cfg, [STATUS_PORT, METRICS_PORT])
        kind, argv, kwargs, _, _ = self.fake.calls[0]
        self.assertEqual(kind, "popen")
        self.assertEqual(argv[0], "ssh")
        self.assertIn("-N", argv)
        self.assertIn("ExitOnForwardFailure=yes", argv)
        self.assertEqual(argv[argv.index("-i") + 1], KEY)
        self.assertEqual([argv[i + 1] for i, a in enumerate(argv) if a == "-L"],
                         [f"127.0.0.1:{STATUS_PORT}:127.0.0.1:{STATUS_PORT}",
                          f"127.0.0.1:{METRICS_PORT}:127.0.0.1:{METRICS_PORT}"])
        self.assertEqual(argv[-1], SSH)
        self.assertEqual(kwargs["stdin"], subprocess.DEVNULL)
        self.assertTrue(self.forwards.held)
        self.assertEqual(self.forwards.ports, [STATUS_PORT, METRICS_PORT])

    def test_forward_stderr_is_a_lab_owned_file_never_an_undrained_pipe(self):
        self.forwards.start(self.cfg, [STATUS_PORT])
        _, argv, kwargs, _, _ = self.fake.calls[0]
        self.assertIn("LogLevel=ERROR", argv)
        self.assertNotEqual(kwargs["stderr"], subprocess.PIPE)
        log = Path(kwargs["stderr"].name)
        self.assertEqual(log.parent, self.cfg.runs_root / "stack")
        self.assertTrue(log.is_file())
        self.assertEqual(log.read_bytes(), b"")

    def test_each_start_keeps_only_the_newest_forward_log_and_preserves_other_stack_files(self):
        log_dir = self.cfg.runs_root / "stack"
        log_dir.mkdir(parents=True)
        for name in ("forwards-stderr-old.log", "forwards-stderr-older.log", "stack.log", "state-external.json"):
            (log_dir / name).write_text("keep or prune", encoding="utf-8")
        self.forwards.ensure(self.cfg, [STATUS_PORT])
        first = Path(self.fake.calls[-1][2]["stderr"].name)
        self.assertEqual(list(log_dir.glob("forwards-stderr-*.log")), [first])
        self.forwards.ensure(self.cfg, [STATUS_PORT, METRICS_PORT])
        newest = Path(self.fake.calls[-1][2]["stderr"].name)
        self.assertNotEqual(newest, first)
        self.assertFalse(first.exists())
        self.assertEqual(list(log_dir.glob("forwards-stderr-*.log")), [newest])
        for name in ("stack.log", "state-external.json"):
            self.assertEqual((log_dir / name).read_text(encoding="utf-8"), "keep or prune")

    def test_forward_diagnostics_are_read_only_after_exit_and_redacted(self):
        self.fake.popen_exit = (255, f"{SSH}: cannot open identity {KEY}; public host {IP}")
        cfg = self.make_cfg(stack_public_host=IP)
        with self.assertRaises(remote.RemoteError) as caught:
            self.forwards.start(cfg, [STATUS_PORT])
        log = Path(self.fake.calls[0][2]["stderr"].name)
        self.assertIn("cannot open identity <key>", str(caught.exception))
        for text in (str(caught.exception), log.read_text(encoding="utf-8"), self.forwards._stderr()):
            for secret in (SSH, HOST, KEY, IP):
                self.assertNotIn(secret, text)

        self.fake.popen_exit = None
        self.forwards.start(cfg, [STATUS_PORT])
        log = Path(self.fake.calls[-1][2]["stderr"].name)
        log.write_text(f"{SSH}: connection refused", encoding="utf-8")
        self.assertEqual(self.forwards._stderr(), "")
        self.forwards.stop()
        self.assertEqual(log.read_text(encoding="utf-8"), "<stack host>: connection refused")

    def test_a_local_port_already_in_use_is_refused_before_ssh_starts(self):
        self.fake.listening.add(STATUS_PORT)
        with self.assertRaisesRegex(remote.RemoteError, str(STATUS_PORT)):
            self.forwards.start(self.cfg, [STATUS_PORT, METRICS_PORT])
        self.assertEqual(self.fake.calls, [])
        self.assertFalse(self.forwards.held)

    def test_an_ssh_process_that_exits_names_the_ports_and_hides_the_host(self):
        self.fake.popen_exit = (255, f"{SSH}: Permission denied (publickey)")
        with self.assertRaises(remote.RemoteError) as caught:
            self.forwards.start(self.cfg, [STATUS_PORT])
        message = str(caught.exception)
        self.assertIn(str(STATUS_PORT), message)
        self.assertIn("Permission denied", message)
        self.assertNotIn(HOST, message)
        self.assertFalse(self.forwards.held)

    def test_forwards_that_never_accept_connections_are_killed_and_named(self):
        self.fake.popen_ready = False
        with mock.patch.object(remote, "FORWARD_READY_TIMEOUT_S", 0.05):
            with self.assertRaisesRegex(remote.RemoteError, f"ports \\[{STATUS_PORT}\\] did not accept"):
                self.forwards.start(self.cfg, [STATUS_PORT])
        self.assertEqual(self.fake.procs[0].returncode, -9)
        self.assertFalse(self.forwards.held)

    def test_stop_ends_only_its_own_process_once(self):
        self.forwards.start(self.cfg, [STATUS_PORT])
        pid = self.fake.procs[0].pid
        with mock.patch.object(remote.util, "kill_tree", side_effect=self.fake.kill) as kill:
            self.forwards.stop()
            self.forwards.stop()
        kill.assert_called_once_with(pid)
        self.assertFalse(self.forwards.held)
        self.assertNotIn(STATUS_PORT, self.fake.listening)

    def test_held_is_false_once_the_process_died(self):
        self.forwards.start(self.cfg, [STATUS_PORT])
        self.fake.procs[0].returncode = 0
        self.assertFalse(self.forwards.held)

    def test_ensure_reuses_running_forwards_and_replaces_different_ones(self):
        self.forwards.ensure(self.cfg, [STATUS_PORT, METRICS_PORT])
        self.forwards.ensure(self.cfg, [METRICS_PORT, STATUS_PORT])
        self.assertEqual(len(self.fake.procs), 1)
        self.forwards.ensure(self.cfg, [STATUS_PORT, METRICS_PORT, GATEWAY_PORT])
        self.assertEqual(len(self.fake.procs), 2)
        self.assertEqual(self.fake.procs[0].returncode, -9)
        self.assertTrue(self.forwards.held)
        self.assertEqual(self.forwards.ports, [STATUS_PORT, METRICS_PORT, GATEWAY_PORT])

    def test_ensure_restarts_forwards_whose_process_died(self):
        self.forwards.ensure(self.cfg, [STATUS_PORT])
        self.fake.procs[0].returncode = 1
        self.fake.listening.clear()
        self.forwards.ensure(self.cfg, [STATUS_PORT])
        self.assertEqual(len(self.fake.procs), 2)

    def test_a_local_config_opens_no_forwards(self):
        self.forwards.start(self.make_local(), [STATUS_PORT])
        self.assertEqual(self.fake.calls, [])
        self.assertFalse(self.forwards.held)


class PreflightTests(ExternalCase):
    def script(self, running=True, listening=(GATEWAY_PORT, NAKAMA_PORT, STATUS_PORT), published=None, stack_sh=None,
               udp_listening=()):
        containers = "rpgs-gameserver\tUp 2 minutes\nrpgs-redis\tUp 2 minutes\nrpg-postgres\tUp 3 hours\n" if running else ""
        if published is None:
            published = (f"rpgs-gameserver\t0.0.0.0:{GAME_PORT}->{GAME_PORT}/udp, 0.0.0.0:{STATUS_PORT}->{STATUS_PORT}/tcp\n"
                         f"rpgs-gateway\t0.0.0.0:{GATEWAY_PORT}->{GATEWAY_PORT}/tcp\n"
                         f"rpgs-nakama\t0.0.0.0:{NAKAMA_PORT}->7350/tcp, [::]:{NAKAMA_PORT}->7350/tcp\n"
                         "rpg-postgres\t0.0.0.0:5432->5432/tcp")
        lines = "".join(f"tcp LISTEN 0 4096 0.0.0.0:{port} 0.0.0.0:*\n" for port in listening)
        lines += "".join(f"udp UNCONN 0 0 [::]:{port} [::]:*\n" for port in udp_listening)
        if running:
            lines += f"udp UNCONN 0 0 0.0.0.0:{GAME_PORT} 0.0.0.0:*\ntcp LISTEN 0 4096 [::]:5432 [::]:*\n"
        self.fake.on("docker ps -a", stdout=containers)
        self.fake.on("docker ps --format", stdout=published)
        self.fake.on("ss -Hlntu", stdout=lines)
        self.fake.on("test -f", stdout="present\nextra-env\nlf\n" if stack_sh is None else stack_sh)

    def rows(self, report) -> dict:
        return {row["id"]: row for row in report["checks"]}

    def test_every_check_is_a_row_naming_the_host_it_ran_on(self):
        self.script()
        report = stack.preflight(self.cfg)
        rows = self.rows(report)
        self.assertEqual(report["conflicts"], [])
        self.assertTrue(report["docker"])
        self.assertEqual(report["host"]["mode"], "external")
        self.assertEqual(sorted(report["scratch_running"]), ["rpgs-gameserver", "rpgs-redis"])
        self.assertEqual({key: row["host"] for key, row in rows.items()},
                         {"docker": "server", "stack-sh": "server", "port-gateway": "server",
                          "port-nakama": "server", "port-gameserver": "server", "port-game": "server",
                          "port-postgres": "server", "port-postgres-game": "server", "port-redis": "server",
                          "port-nakama-grpc": "server", "port-nakama-console": "server",
                          "port-nakama-metrics": "server", "port-gateway-metrics": "server", "port-loki": "server",
                          f"forward-{STATUS_PORT}": "client", f"forward-{METRICS_PORT}": "client"})
        self.assertTrue(all(row["ok"] for row in rows.values()), rows)
        self.assertTrue(all(row["detail"] for row in rows.values()))

    def test_the_checks_run_on_the_stack_host_with_quoted_paths(self):
        self.script()
        stack.preflight(self.cfg)
        probe = self.fake.ran("test -f")[0]
        self.assertIn(shlex.quote(f"{DEPLOY}/stack.sh"), probe)
        self.assertEqual(len(self.fake.ran("ss -Hlntu")), 1)

    def test_an_unrelated_tcp_redis_listener_fails_its_server_row(self):
        self.script(running=False, listening=(7379,), published="rpg-redis\t127.0.0.1:7379->6379/tcp")
        report = stack.preflight(self.cfg)
        row = self.rows(report)["port-redis"]
        self.assertFalse(row["ok"])
        self.assertEqual(row["host"], "server")
        self.assertIn("TCP", row["detail"])
        self.assertIn("7379", row["detail"])
        self.assertEqual(len(report["conflicts"]), 1)

    def test_redis_ownership_is_protocol_aware_and_requires_a_scratch_container(self):
        for published, ok in (("rpgs-redis\t127.0.0.1:7379->6379/tcp", True),
                              ("rpgs-redis\t127.0.0.1:7379->6379/udp", False),
                              ("rpg-redis\t127.0.0.1:7379->6379/tcp", False)):
            with self.subTest(published=published):
                self.script(listening=(7379,), published=published)
                self.assertEqual(self.rows(stack.preflight(self.cfg))["port-redis"]["ok"], ok)

    def test_the_redis_override_moves_the_check_away_from_an_occupied_default(self):
        cfg = self.make_cfg(stack_ports={"REDIS_PORT": 7399})
        self.script(running=False, listening=(7379,))
        self.fake.on("sed -n", stdout='\t echo "REDIS_PORT=7379"\n')
        report = stack.preflight(cfg)
        self.assertEqual(report["conflicts"], [])
        self.assertTrue(self.rows(report)["port-redis"]["ok"])
        self.assertIn("7399", self.rows(report)["port-redis"]["detail"])
        self.script(running=False, listening=(7399,))
        self.assertFalse(self.rows(stack.preflight(cfg))["port-redis"]["ok"])

    def test_the_parsed_remote_port_list_follows_changed_and_new_scratch_ports(self):
        self.script(running=False, listening=(7401, 9555), udp_listening=(9401,))
        self.fake.on("sed -n", stdout='\t echo "REDIS_PORT=7401"\n\t echo "FUTURE_PORT=9555"\n'
                                     '\t echo "GAMESERVER_CONTAINER_PORT=9401"\n'
                                     '\t echo "GATEWAY_CONTAINER_PORT=9001"\n')
        report = stack.preflight(self.cfg)
        rows = self.rows(report)
        self.assertEqual({key for key in rows if key.startswith("port-")},
                         {"port-redis", "port-future", "port-game", "port-gateway"})
        for name in ("redis", "future", "game"):
            self.assertFalse(rows[f"port-{name}"]["ok"])
        self.assertIn("7401", rows["port-redis"]["detail"])
        self.assertIn("9401", rows["port-game"]["detail"])
        self.assertIn("UDP", rows["port-game"]["detail"])
        self.assertIn("9001", rows["port-gateway"]["detail"])
        probe = self.fake.ran("sed -n")[0]
        self.assertIn(shlex.quote(f"{DEPLOY}/stack.sh"), probe)
        self.assertIn("grep -E", probe)
        self.assertIn("SCRATCH", probe)

    def test_no_parsed_assignments_uses_the_complete_fallback_port_list(self):
        self.script(running=False, listening=())
        self.fake.on("sed -n", stdout="not a literal port assignment\n", code=1)
        rows = self.rows(stack.preflight(self.cfg))
        expected = {"postgres": 6432, "postgres-game": 6433, "redis": 7379, "nakama-grpc": 8349,
                    "nakama": 8350, "nakama-console": 8351, "nakama-metrics": 9500, "gateway": 9000,
                    "game": 9300, "gateway-metrics": 9502, "gameserver": 9501, "loki": 4100}
        self.assertEqual({key for key in rows if key.startswith("port-")}, {f"port-{key}" for key in expected})
        for name, port in expected.items():
            row = rows[f"port-{name}"]
            self.assertTrue(row["ok"])
            self.assertEqual(row["host"], "server")
            self.assertIn(str(port), row["detail"])
            self.assertIn("UDP" if name == "game" else "TCP", row["detail"])

    def test_a_scratch_port_held_by_another_container_is_a_conflict(self):
        self.script(published=f"rpgs-gameserver\t0.0.0.0:{GAME_PORT}->{GAME_PORT}/udp, "
                              f"0.0.0.0:{STATUS_PORT}->{STATUS_PORT}/tcp\n"
                              f"rpgs-gateway\t0.0.0.0:{GATEWAY_PORT}->{GATEWAY_PORT}/tcp\n"
                              f"rpg-nakama\t0.0.0.0:{NAKAMA_PORT}->7350/tcp")
        report = stack.preflight(self.cfg)
        self.assertFalse(self.rows(report)["port-nakama"]["ok"])
        self.assertEqual(len(report["conflicts"]), 1)
        self.assertIn(str(NAKAMA_PORT), report["conflicts"][0])
        self.assertIn("stack host", report["conflicts"][0])

    def test_a_listener_with_no_scratch_stack_running_is_a_conflict(self):
        self.script(running=False, listening=(GATEWAY_PORT,), published="")
        report = stack.preflight(self.cfg)
        self.assertEqual(report["scratch_running"], [])
        self.assertFalse(self.rows(report)["port-gateway"]["ok"])
        self.assertEqual(len(report["conflicts"]), 1)
        self.assertTrue(self.rows(report)["port-nakama"]["ok"])

    def test_udp_only_listeners_do_not_conflict_with_the_tcp_services(self):
        self.script(running=False, listening=(), udp_listening=(GATEWAY_PORT, NAKAMA_PORT, STATUS_PORT))
        report = stack.preflight(self.cfg)
        self.assertEqual(report["conflicts"], [])
        for check in ("port-gateway", "port-nakama", "port-gameserver"):
            self.assertTrue(self.rows(report)[check]["ok"])
            self.assertIn("free", self.rows(report)[check]["detail"])

    def test_a_tcp_listener_does_not_conflict_with_the_udp_game_port(self):
        self.script(running=False, listening=(GAME_PORT,))
        report = stack.preflight(self.cfg)
        self.assertEqual(report["conflicts"], [])
        self.assertTrue(self.rows(report)["port-game"]["ok"])

    def test_a_scratch_udp_publication_owns_the_game_port_but_not_tcp_on_the_same_number(self):
        cfg = self.make_cfg(gateway_port=GAME_PORT)
        self.script(listening=(GAME_PORT,), published=f"rpgs-gameserver\t0.0.0.0:{GAME_PORT}->{GAME_PORT}/udp")
        report = stack.preflight(cfg)
        rows = self.rows(report)
        self.assertTrue(rows["port-game"]["ok"])
        self.assertIn("held by the scratch stack", rows["port-game"]["detail"])
        self.assertFalse(rows["port-gateway"]["ok"])
        self.assertEqual(len(report["conflicts"]), 1)

    def test_a_scratch_tcp_publication_does_not_own_the_udp_game_port(self):
        self.script(listening=(), published=f"rpgs-gameserver\t0.0.0.0:{GAME_PORT}->{GAME_PORT}/tcp")
        report = stack.preflight(self.cfg)
        self.assertFalse(self.rows(report)["port-game"]["ok"])
        self.assertEqual(len(report["conflicts"]), 1)

    def test_published_port_ranges_keep_their_protocol(self):
        self.script(published="rpgs-gameserver\t0.0.0.0:9299-9301->9299-9301/udp, [::]:9501->9501/tcp\n"
                              "rpg-gateway\t0.0.0.0:9000->9000/tcp")
        self.assertEqual(stack._scratch_published_ports(self.cfg),
                         {("udp", 9299), ("udp", GAME_PORT), ("udp", 9301), ("tcp", STATUS_PORT)})

    def test_without_ss_the_port_rows_fail_without_inventing_a_conflict(self):
        self.script()
        self.fake.on("ss -Hlntu", code=127, stderr="ss: command not found")
        report = stack.preflight(self.cfg)
        self.assertEqual(report["conflicts"], [])
        self.assertFalse(self.rows(report)["port-gateway"]["ok"])
        self.assertIn("not verified", self.rows(report)["port-gateway"]["detail"])

    def test_a_local_forward_port_in_use_is_a_conflict_on_the_client(self):
        self.script()
        self.fake.listening.add(STATUS_PORT)
        report = stack.preflight(self.cfg)
        self.assertFalse(self.rows(report)[f"forward-{STATUS_PORT}"]["ok"])
        self.assertEqual(self.rows(report)[f"forward-{STATUS_PORT}"]["host"], "client")
        self.assertEqual(len(report["conflicts"]), 1)
        self.assertIn(f"local port {STATUS_PORT}", report["conflicts"][0])

    def test_the_lab_own_forwards_are_not_a_conflict(self):
        self.script()
        self.forwards.start(self.cfg, stack.forward_ports(self.cfg))
        report = stack.preflight(self.cfg)
        self.assertEqual(report["conflicts"], [])

    def test_forwarded_services_add_their_local_ports(self):
        cfg = self.make_cfg(stack_forward="gateway,nakama")
        self.assertEqual(stack.forward_ports(cfg), [STATUS_PORT, METRICS_PORT, GATEWAY_PORT, NAKAMA_PORT])
        self.assertEqual(stack.forward_ports(self.cfg), [STATUS_PORT, METRICS_PORT])

    def test_a_missing_stack_script_is_refused_without_naming_the_host(self):
        self.script(stack_sh="")
        with self.assertRaisesRegex(stack.StackError, "stack.sh not found") as caught:
            stack.preflight(self.cfg)
        self.assertNotIn(HOST, str(caught.exception))

    def test_a_stack_script_without_extra_env_or_with_crlf_is_refused(self):
        self.script(stack_sh="present\nlf\n")
        with self.assertRaisesRegex(stack.StackError, "STACK_SCRATCH_EXTRA_ENV"):
            stack.preflight(self.cfg)
        self.script(stack_sh="present\nextra-env\n")
        with self.assertRaisesRegex(stack.StackError, "CRLF"):
            stack.preflight(self.cfg)

    def test_docker_unreachable_on_the_stack_host_is_redacted(self):
        self.script()
        self.fake.on("docker ps -a", code=1, stderr=f"{SSH}: Permission denied (publickey)")
        with self.assertRaisesRegex(stack.StackError, "on the stack host") as caught:
            stack.preflight(self.cfg)
        self.assertIn("Permission denied", str(caught.exception))
        self.assertNotIn(HOST, str(caught.exception))
        self.assertNotIn("inside WSL", str(caught.exception))


class LocalModeUnchangedTests(ExternalCase):
    """Local mode keeps its util.wsl commands, its messages and its report keys."""

    def wsl_double(self, replies=None):
        """util.wsl stand-in: `replies` first, then each scratch compose service resolves to its fake ID."""
        calls = []
        replies = dict(replies or {})
        for service, cid in SERVICE_IDS.items():
            replies.setdefault(service_needle(service), (0, cid + "\n", ""))

        def wsl(distro, command, timeout=600, check=False):
            calls.append((distro, command, timeout))
            for needle, (code, out, err) in replies.items():
                if needle in command:
                    return subprocess.CompletedProcess([], code, out, err)
            return subprocess.CompletedProcess([], 0, "", "")
        return calls, wsl

    def local_with_stack_sh(self, content=b"STACK_SCRATCH_EXTRA_ENV\n") -> config.LabConfig:
        cfg = self.make_local()
        (cfg.deploy_dir).mkdir(parents=True)
        (cfg.deploy_dir / "stack.sh").write_bytes(content)
        return cfg

    def test_local_commands_are_wsl_commands_that_address_the_container_ids_resolved_from_the_compose_labels(self):
        cfg = self.make_local()
        calls, wsl = self.wsl_double({"docker stats": (0, "1.5%\t10MiB / 1GiB\n", "")})
        with mock.patch.object(util, "wsl", wsl):
            stack.redis_cli(cfg, "ping")
            stack.restart_gameserver(cfg)
            stack.docker_stats(cfg)
            stack.image_revision(cfg)
            stack.scratch_containers(cfg)
            provenance.docker_image_id(cfg)
        gs, redis = ("Ubuntu", lookup("gameserver-dotnet"), 60), ("Ubuntu", lookup("redis"), 60)
        self.assertEqual([(d, c, t) for d, c, t in calls], [
            redis,
            ("Ubuntu", f"docker exec {REDIS_ID} sh -c 'redis-cli ${{REDIS_PASSWORD:+-a \"$REDIS_PASSWORD\"}} "
                       "--no-auth-warning ping'", 30),
            gs, ("Ubuntu", f"docker restart {GS_ID}", 120),
            gs, ("Ubuntu", f"docker stats --no-stream --format '{{{{.CPUPerc}}}}\t{{{{.MemUsage}}}}' {GS_ID}", 30),
            gs, ("Ubuntu", "docker inspect --format '{{ index .Config.Labels \"org.opencontainers.image.revision\" }}' "
                           + GS_ID, 60),
            ("Ubuntu", "docker ps -a --format '{{.Names}}\t{{.Status}}'", 60),
            gs, ("Ubuntu", f"docker inspect --format '{{{{.Image}}}}' {GS_ID}", 60),
        ])
        self.assertEqual(self.fake.calls, [])

    def test_local_preflight_keeps_its_keys_wording_and_adds_client_rows(self):
        cfg = self.local_with_stack_sh()
        calls, wsl = self.wsl_double()
        with mock.patch.object(util, "wsl", wsl), mock.patch.object(stack, "_port_open", return_value=True):
            report = stack.preflight(cfg)
        self.assertEqual(report["conflicts"], [
            "port 9000 (gateway) is in use and no rpgs-* container is running",
            "port 8350 (nakama) is in use and no rpgs-* container is running",
            "port 9501 (gameserver status) is in use and no rpgs-* container is running"])
        self.assertEqual((report["docker"], report["scratch_running"]), (True, []))
        self.assertEqual(report["host"]["mode"], "local")
        self.assertEqual({row["host"] for row in report["checks"]}, {"client"})
        self.assertEqual([row["id"] for row in report["checks"]],
                         ["docker", "port-gateway", "port-nakama", "port-gameserver", "stack-sh"])
        self.assertEqual(self.fake.calls, [])

    def test_local_preflight_with_free_ports_has_no_conflicts(self):
        cfg = self.local_with_stack_sh()
        calls, wsl = self.wsl_double()
        with mock.patch.object(util, "wsl", wsl), mock.patch.object(stack, "_port_open", return_value=False):
            report = stack.preflight(cfg)
        self.assertEqual(report["conflicts"], [])
        self.assertTrue(all(row["ok"] for row in report["checks"]))

    def test_local_preflight_errors_keep_their_wording(self):
        calls, wsl = self.wsl_double()
        with mock.patch.object(util, "wsl", wsl), mock.patch.object(stack, "_port_open", return_value=False):
            missing = self.make_local()
            with self.assertRaises(stack.StackError) as caught:
                stack.preflight(missing)
            self.assertEqual(str(caught.exception), f"stack.sh not found under {missing.deploy_dir} (set server_repo)")
            crlf = self.local_with_stack_sh(b"STACK_SCRATCH_EXTRA_ENV\r\n")
            with self.assertRaisesRegex(stack.StackError, "has CRLF line endings; bash in WSL cannot run it"):
                stack.preflight(crlf)
        _, broken = self.wsl_double({"docker ps": (1, "", "daemon down")})
        with mock.patch.object(util, "wsl", broken):
            with self.assertRaisesRegex(stack.StackError, "^docker is not reachable inside WSL: daemon down$"):
                stack.preflight(self.make_local())

    def test_local_env_has_no_public_address_and_local_netem_is_allowed(self):
        env = stack.env_for({"map": "map_01"}, self.make_local())
        self.assertNotIn("GAMESERVER_PUBLIC_ADDR", env)
        netem = {"disruptions": [{"kind": "netem"}]}
        stack.check_scenario_supported(self.make_local(), netem)
        with self.assertRaisesRegex(stack.StackError, "cannot shape a native Windows process"):
            stack.check_scenario_supported(self.make_local(server_mode="native"), netem)

    def test_local_down_and_state_file_are_untouched_by_the_external_state(self):
        cfg = self.make_local()
        state = cfg.runs_root / "stack" / "state.json"
        state.parent.mkdir(parents=True)
        state.write_text("{}", encoding="utf-8")
        external_state = cfg.runs_root / "stack" / "state-external.json"
        external_state.write_text("{}", encoding="utf-8")
        calls, wsl = self.wsl_double()
        with mock.patch.object(util, "wsl", wsl), mock.patch("lab.native.stop", return_value=None):
            summary = stack.down(cfg)
        self.assertEqual(summary, "stack.sh --scratch down exit=0")
        self.assertFalse(state.exists())
        self.assertTrue(external_state.exists())
        self.assertEqual(calls[0][1], f"cd '{util.to_wsl_path(cfg.deploy_dir)}' && ./stack.sh --scratch down")


class EnvTests(ExternalCase):
    def test_env_for_adds_the_public_game_address_in_external_mode(self):
        env = stack.env_for({"map": "map_01"}, self.cfg)
        self.assertEqual(env["GAMESERVER_PUBLIC_ADDR"], f"{HOST}:{GAME_PORT}")
        self.assertEqual(env["GAMESERVER_MAP_ID"], "map_01")
        self.assertIn("JWT_SECRET", env)
        custom = stack.env_for({}, self.make_cfg(stack_public_host=IP, game_port=9400))
        self.assertEqual(custom["GAMESERVER_PUBLIC_ADDR"], f"{IP}:9400")

    def test_the_recorded_env_masks_secrets_and_the_public_address(self):
        shown = stack._shown_env(self.cfg, stack.env_for({"map": "map_01"}, self.cfg))
        self.assertEqual(shown["GAMESERVER_PUBLIC_ADDR"], f"<stack public host>:{GAME_PORT}")
        self.assertEqual(shown["JWT_SECRET"], "<lab secret>")
        self.assertEqual(shown["JOIN_TOKEN_SECRET"], "<lab secret>")
        self.assertNotIn(HOST, json.dumps(shown))


class EnsureExternalTests(ExternalCase):
    def ensure(self, env=None, build=False, restart=False, cfg=None):
        cfg = cfg or self.cfg
        env = env if env is not None else stack.env_for({"map": "map_01"}, cfg)
        log = self.tmp / "logs" / "stack.log"
        with mock.patch.object(stack.time, "sleep"):
            return stack.ensure(cfg, env, build=build, log_path=log, force_restart_gameserver=restart)

    def test_a_fresh_stack_gets_the_env_file_an_up_and_forwards_before_the_readiness_wait(self):
        self.script_healthy()
        self.fake.on("stack.sh --scratch up", stdout="started\n")
        record = self.ensure()
        events = [(kind, command) for kind, _, _, command, _ in self.fake.calls]
        write = next(i for i, (_, c) in enumerate(events) if c.startswith("umask 077"))
        up = next(i for i, (_, c) in enumerate(events) if "stack.sh --scratch up" in c)
        forwards = next(i for i, (k, _) in enumerate(events) if k == "popen")
        wait = next(i for i, (_, c) in enumerate(events) if "smembers" in c)
        self.assertLess(write, up)
        self.assertLess(up, forwards)
        self.assertLess(forwards, wait)
        written = next(call[2] for call in self.fake.calls if call[3].startswith("umask 077")).decode()
        self.assertIn(f"GAMESERVER_PUBLIC_ADDR={HOST}:{GAME_PORT}\n", written)
        self.assertIn("GAMESERVER_MAP_ID=map_01\n", written)
        up_cmd = self.fake.ran("stack.sh --scratch up")[0]
        self.assertEqual(up_cmd, f"cd {shlex.quote(COPY)} && STACK_SCRATCH_EXTRA_ENV="
                                 f"{shlex.quote(COPY + '/.testlab-extra.env')} ./stack.sh --scratch up --no-build")
        self.assertRegex(up_action(record), r"^stack\.sh --scratch up --no-build exit=0 in [\d.]+s \(settings changed\)$")
        self.assertEqual(record["stack_host"]["mode"], "external")
        self.assertEqual(record["server_repo"], REMOTE_DIR)
        self.assertEqual(record["env"]["GAMESERVER_PUBLIC_ADDR"], f"<stack public host>:{GAME_PORT}")
        self.assertEqual(record["env"]["JWT_SECRET"], "<lab secret>")
        self.assertTrue(record["health"]["ok"])
        self.assertEqual(record["health"]["host"], "server")
        self.assertTrue(self.forwards.held)
        self.assertEqual(self.forwards.ports, [STATUS_PORT, METRICS_PORT])
        state = json.loads((self.cfg.runs_root / "stack" / "state-external.json").read_text(encoding="utf-8"))
        self.assertEqual(state["server_repo"], REMOTE_DIR)
        self.assertNotIn("state.json", [p.name for p in (self.cfg.runs_root / "stack").iterdir()])

    def test_the_ssh_log_is_written_redacted(self):
        self.script_healthy()
        self.fake.on("stack.sh --scratch up", stdout=f"deployed on {SSH}\n", stderr=f"warning from {HOST}\n")
        self.ensure()
        log = (self.tmp / "logs" / "stack.log").read_text(encoding="utf-8")
        self.assertIn("<stack host>", log)
        self.assertNotIn(HOST, log)

    def test_a_healthy_stack_with_unchanged_settings_is_reused_and_its_forwards_kept(self):
        self.script_healthy()
        self.ensure()
        self.fake.calls.clear()
        record = self.ensure()
        self.assertEqual(record["actions"], ["reused healthy scratch stack (settings unchanged)"])
        self.assertEqual(self.fake.ran("stack.sh --scratch up"), [])
        self.assertEqual(self.fake.ran("umask 077"), [])
        self.assertEqual(self.fake.commands("popen"), [])
        self.assertEqual(len(self.fake.procs), 1)

    def test_external_state_is_bound_to_a_hashed_ssh_destination(self):
        self.script_healthy()
        env = stack.env_for({"map": "map_01"}, self.cfg)
        self.ensure(env=env)
        state_path = self.cfg.runs_root / "stack" / "state-external.json"
        first = json.loads(state_path.read_text(encoding="utf-8"))
        self.assertEqual(first["host_fingerprint"], hashlib.sha256(SSH.encode()).hexdigest()[:16])
        self.forwards.stop()
        self.fake.calls.clear()
        # Keep directory, public address and every setting equal so only the SSH destination differs.
        other = self.make_cfg(stack_ssh="testlab@other.invalid", stack_public_host=HOST)
        record = self.ensure(env=env, cfg=other)
        second = json.loads(state_path.read_text(encoding="utf-8"))
        self.assertEqual(second["env_hash"], first["env_hash"])
        self.assertNotEqual(second["host_fingerprint"], first["host_fingerprint"])
        self.assertEqual(len(self.fake.ran("stack.sh --scratch up")), 1)
        self.assertIn("(settings changed)", up_action(record))
        for secret in (SSH, HOST, other.stack_ssh, "other.invalid", KEY):
            self.assertNotIn(secret, state_path.read_text(encoding="utf-8"))

    def test_state_without_a_host_fingerprint_is_not_reused(self):
        self.script_healthy()
        self.ensure()
        self.forwards.stop()
        path = self.cfg.runs_root / "stack" / "state-external.json"
        state = json.loads(path.read_text(encoding="utf-8"))
        del state["host_fingerprint"]
        path.write_text(json.dumps(state), encoding="utf-8")
        self.fake.calls.clear()
        self.ensure()
        self.assertEqual(len(self.fake.ran("stack.sh --scratch up")), 1)

    def test_state_of_a_stack_started_outside_the_scratch_copy_is_not_reused(self):
        self.script_healthy()
        self.ensure()
        self.forwards.stop()
        path = self.cfg.runs_root / "stack" / "state-external.json"
        state = json.loads(path.read_text(encoding="utf-8"))
        self.assertEqual(state["deploy_dir"], COPY)
        for old in (None, DEPLOY):    # a lab without the copy wrote no deploy_dir; another layout names another dir
            if old is None:
                del state["deploy_dir"]
            else:
                state["deploy_dir"] = old
            path.write_text(json.dumps(state), encoding="utf-8")
            self.fake.calls.clear()
            record = self.ensure()
            self.forwards.stop()
            (up,) = self.fake.ran("stack.sh --scratch up")
            self.assertTrue(up.startswith(f"cd {shlex.quote(COPY)} && "), up)
            self.assertIn("(settings changed)", up_action(record))
            state = json.loads(path.read_text(encoding="utf-8"))
            self.assertEqual(state["deploy_dir"], COPY)

    def test_changed_settings_run_up_again(self):
        self.script_healthy()
        self.ensure()
        env = stack.env_for({"map": "map_01", "server_env": {"GAMESERVER_TICK_RATE": "30"}}, self.cfg)
        self.fake.calls.clear()
        record = self.ensure(env=env)
        self.assertEqual(len(self.fake.ran("stack.sh --scratch up")), 1)
        self.assertIn("(settings changed)", up_action(record))
        self.assertEqual(len(self.fake.procs), 1)

    def test_stack_ports_are_last_in_extra_env_numeric_in_records_and_force_up_when_changed(self):
        self.script_healthy()
        first = self.ensure()
        self.fake.calls.clear()
        self.cfg.apply({"stack_ports": {"REDIS_PORT": 7399, "POSTGRES_PORT": 6442}})
        # Even an env supplied directly to ensure must respect the config's final override.
        record = self.ensure(env={**stack.env_for({"map": "map_01"}, self.cfg), "REDIS_PORT": "7379"})
        self.assertNotEqual(first["env_hash"], record["env_hash"])
        self.assertEqual(len(self.fake.ran("stack.sh --scratch up")), 1)
        self.assertIn("(settings changed)", up_action(record))
        written = next(call[2] for call in self.fake.calls if call[3].startswith("umask 077")).decode()
        self.assertIn("REDIS_PORT=7399\n", written)
        self.assertIn("POSTGRES_PORT=6442\n", written)
        self.assertNotIn("REDIS_PORT=7379", written)
        self.assertIn("STACK_SCRATCH_EXTRA_ENV=", self.fake.ran("stack.sh --scratch up")[0])
        saved = self.tmp / "stack.json"
        util.write_json(saved, record)
        stored = json.loads(saved.read_text(encoding="utf-8"))
        self.assertEqual(stored["stack_ports"], {"REDIS_PORT": 7399, "POSTGRES_PORT": 6442})
        self.assertIs(type(stored["env"]["REDIS_PORT"]), int)
        self.fake.calls.clear()
        self.assertEqual(self.ensure()["actions"], ["reused healthy scratch stack (settings unchanged)"])
        self.assertFalse(self.fake.ran("stack.sh --scratch up"))

    def test_an_unhealthy_stack_with_unchanged_settings_is_brought_up_again(self):
        self.script_healthy()
        self.ensure()
        self.fake.on("curl -fsS", code=22, stderr="curl: (22) The requested URL returned error")
        # The up command brings the status endpoint back.
        self.fake.on("stack.sh --scratch up",
                     effect=lambda argv: self.fake.on("curl -fsS", stdout='{"ok": true}'))
        self.fake.calls.clear()
        record = self.ensure()
        self.assertEqual(len(self.fake.ran("stack.sh --scratch up")), 1)
        self.assertIn("(stack unhealthy)", up_action(record))
        self.assertEqual(len(self.fake.procs), 1)

    def test_a_build_request_builds_even_when_the_stack_is_healthy_and_stamps_the_revision(self):
        self.script_healthy()
        self.ensure()
        self.fake.on("grep -q STACK_GIT_REVISION", code=0)
        self.fake.on("rev-parse HEAD", stdout=SHA + "\n")
        self.fake.calls.clear()
        record = self.ensure(build=True)
        up_cmd = self.fake.ran("stack.sh --scratch up")[0]
        self.assertTrue(up_cmd.endswith("./stack.sh --scratch up"))
        self.assertIn(f"STACK_GIT_REVISION={SHA} STACK_SCRATCH_EXTRA_ENV=", up_cmd)
        self.assertEqual(record["stamped_revision"], SHA)
        self.assertIn("(build requested)", up_action(record))
        self.assertIn(f"git -C {shlex.quote(REMOTE_DIR)} rev-parse HEAD", self.fake.ran("rev-parse")[0])

    def test_a_forced_restart_restarts_the_container_after_a_reuse_only(self):
        self.script_healthy()
        self.ensure()
        self.fake.calls.clear()
        record = self.ensure(restart=True)
        self.assertEqual(self.fake.ran("docker restart"), [f"docker restart {GS_ID}"])
        self.assertIn("docker restart rpgs-gameserver (fresh world for this scenario)", record["actions"])
        self.fake.calls.clear()
        env = stack.env_for({"map": "map_01", "seed": 7}, self.cfg)
        self.ensure(env=env, restart=True)
        self.assertEqual(self.fake.ran("docker restart"), [])

    def test_forwarded_services_are_opened_with_the_stack(self):
        self.script_healthy()
        cfg = self.make_cfg(stack_forward="gateway,nakama")
        self.ensure(cfg=cfg)
        self.assertEqual(self.forwards.ports, [STATUS_PORT, METRICS_PORT, GATEWAY_PORT, NAKAMA_PORT])

    def test_a_failed_up_raises_with_the_exit_code_and_a_redacted_log_path(self):
        self.script_healthy()
        self.fake.on("stack.sh --scratch up", code=2, stderr=f"ssh {SSH} lost\n")
        with self.assertRaises(stack.StackError) as caught:
            self.ensure()
        self.assertIn("exit 2", str(caught.exception))
        self.assertIn("log:", str(caught.exception))
        self.assertFalse((self.cfg.runs_root / "stack" / "state-external.json").exists())
        self.assertEqual(self.fake.commands("popen"), [])

    def test_an_unwritable_env_file_is_a_stack_error_without_the_host(self):
        self.fake.on("umask 077 && cat >", code=1, stderr=f"{SSH}: read-only file system")
        with self.assertRaises(stack.StackError) as caught:
            self.ensure()
        self.assertNotIn(HOST, str(caught.exception))
        self.assertEqual(self.fake.ran("stack.sh --scratch up"), [])

    def test_a_forward_failure_is_a_stack_error(self):
        self.script_healthy()
        self.fake.listening.add(STATUS_PORT)
        with self.assertRaisesRegex(stack.StackError, str(STATUS_PORT)):
            self.ensure()

    def test_no_native_server_is_stopped_in_external_mode(self):
        self.script_healthy()
        with mock.patch("lab.native.stop") as native_stop:
            self.ensure()
        native_stop.assert_not_called()


class ScratchCopyTests(ExternalCase):
    """ensure() of an external stack runs stack.sh in a lab-owned copy of backend/deploy and never reads the stack
    host's shared backend/deploy/.env (stack._prepare_scratch_deploy)."""

    def ensure(self):
        with mock.patch.object(stack.time, "sleep"):
            return stack.ensure(self.cfg, stack.env_for({"map": "map_01"}, self.cfg), build=False,
                                log_path=self.tmp / "logs" / "stack.log", force_restart_gameserver=False)

    def assert_refused(self, *needles):
        with self.assertRaises(stack.StackError) as caught:
            self.ensure()
        message = str(caught.exception)
        self.assertIn("backend/deploy/.env", message)
        self.assertIn("refusing to start the scratch stack", message)
        for needle in needles:
            self.assertIn(needle, message)
        self.assertNotIn(HOST, message)
        self.assertEqual(self.fake.ran("./stack.sh"), [])
        self.assertEqual(self.fake.ran("umask 077 && cat >"), [])     # no scenario env file either
        return message

    @staticmethod
    def without_tar_excludes(command: str) -> str:
        return re.sub(r"--exclude=('[^']*'|\S+)", "", command)

    def test_ensure_never_reads_the_shared_env_and_runs_stack_sh_in_the_copy(self):
        self.script_healthy()
        record = self.ensure()
        commands = self.fake.commands()
        for command in commands:
            rest = self.without_tar_excludes(command)
            self.assertNotIn("deploy/.env", rest, command)
            self.assertNotIn(f"{DEPLOY}/.env", rest, command)
            self.assertNotIn("cat .env", command)
            self.assertNotIn(". ./.env ", command + " ")
            self.assertNotIn("source", command)
            # Nothing but the read-only refresh (tar of the tree, .env excluded) and probes names the source dir.
            if shlex.quote(DEPLOY) in command:
                self.assertTrue(self.REFRESH in command or self.GUARD in command or "test -f" in command, command)
        (up,) = self.fake.ran("stack.sh --scratch up")
        self.assertTrue(up.startswith(f"cd {shlex.quote(COPY)} && "), up)
        self.assertIn(f"STACK_SCRATCH_EXTRA_ENV={shlex.quote(COPY + '/.testlab-extra.env')}", up)
        self.assertIn("scratch deploy copy refreshed (no shared .env): backend/.testlab-deploy, .env from .env.example",
                      record["actions"])
        # Order: guard, refresh, check, .env write, then the scenario env file, then stack.sh.
        order = [next(i for i, c in enumerate(commands) if needle in c)
                 for needle in (self.GUARD, self.REFRESH, self.CHECK, self.WRITE, "umask 077 && cat >",
                                "./stack.sh --scratch up")]
        self.assertEqual(order, sorted(order))

    def test_the_refresh_excludes_every_env_file_but_env_example_and_keeps_a_built_plugin(self):
        self.script_healthy()
        self.ensure()
        (refresh,) = self.fake.ran(self.REFRESH)
        cd, tree, example = refresh.split(" && tar -cf - ")
        self.assertEqual(cd, f"cd {shlex.quote(DEPLOY)}")
        tree, plugin = tree.split(" && if ")
        for pattern in ("--exclude=.env ", "--exclude=.env.scratch ", "--exclude='.env.*'", "--exclude='.testlab-*'",
                        "--exclude='kubeconfig.local*'", "--exclude=./modules/nakama.so "):
            self.assertIn(pattern, tree)
        self.assertIn(f"tar -xpf - --no-overwrite-dir -C {shlex.quote(COPY)}", tree)
        # The plugin alone, never skipped for good: --keep-newer-files keeps a newer one the lab built in the copy
        # and lets a newer one of the checkout replace it.
        self.assertEqual(plugin, "[ -f ./modules/nakama.so ]; then tar -cf - ./modules/nakama.so | "
                                 f"tar -xpf - --keep-newer-files -C {shlex.quote(COPY)}; fi")
        self.assertNotIn("keep=", refresh)
        # .env.example alone, after the tree (the .env.* pattern excluded it there).
        self.assertTrue(example.startswith("./.env.example | tar -xpf -"), example)
        (write,) = self.fake.ran(self.WRITE)
        self.assertIn("umask 077 && rm -f .env && cp .env.example .env && chmod 600 .env", write)
        self.assertTrue(write.startswith(f"cd {shlex.quote(COPY)} && "), write)

    def test_a_symlinked_copy_is_refused(self):
        self.fake.on(self.GUARD, stdout="link\n")
        self.assert_refused(".testlab-deploy is a symlink")
        self.assertEqual(self.fake.ran(self.REFRESH), [])

    def test_a_copy_that_resolves_to_the_checkout_deploy_dir_is_refused(self):
        self.fake.on(self.GUARD, stdout=f"src={DEPLOY}\ndst={DEPLOY}\n")
        self.assert_refused("resolves to the server checkout's deploy directory")
        self.assertEqual(self.fake.ran(self.REFRESH), [])

    def test_unresolvable_paths_are_refused(self):
        self.fake.on(self.GUARD, stdout="")
        self.assert_refused("cannot resolve the real paths")

    def test_a_missing_env_example_is_refused(self):
        self.fake.on(self.CHECK, stdout="stack-sh-clean\n")
        self.assert_refused(".env.example is missing")
        self.assertEqual(self.fake.ran(self.WRITE), [])

    def test_a_stack_sh_that_names_the_shared_env_is_refused(self):
        self.fake.on(self.CHECK, stdout="example-ok\nstack-sh-shared-env\n")
        self.assert_refused("names the shared deploy/.env by path")
        self.assertEqual(self.fake.ran(self.WRITE), [])
        (check,) = self.fake.ran(self.CHECK)
        # Comment lines do not count; any other line naming deploy/.env does.
        self.assertIn("grep -vE '^[[:space:]]*#' stack.sh | grep -qE 'deploy/\\.env'", check)

    def test_a_copy_env_that_is_not_a_regular_file_is_refused(self):
        self.fake.on(self.WRITE, stdout="")
        self.assert_refused("not a regular file after the write")

    def test_a_failed_refresh_stops_before_stack_sh(self):
        self.fake.on(self.REFRESH, code=2, stderr=f"tar: {SSH}: Cannot open")
        with self.assertRaises(stack.StackError) as caught:
            self.ensure()
        self.assertIn("refreshing it from the server checkout", str(caught.exception))
        self.assertNotIn(HOST, str(caught.exception))
        self.assertEqual(self.fake.ran("./stack.sh"), [])

    def test_a_reused_stack_does_not_refresh_the_copy(self):
        self.script_healthy()
        self.ensure()
        self.forwards.stop()
        self.fake.calls.clear()
        self.ensure()
        self.assertEqual(self.fake.ran(self.REFRESH), [])

    def test_the_server_checkout_dirty_check_ignores_the_copy(self):
        res = runner._server_repo(self.cfg)
        (status,) = self.fake.ran("status --porcelain")
        self.assertIn(shlex.quote(":(exclude)backend/.testlab-deploy"), status)
        self.assertFalse(res["dirty"])


class NakamaTlsReadinessTests(ExternalCase):
    """Readiness against the scratch Nakama over plaintext or TLS (the self-signed scratch certificate)."""

    HTTP = f"http://127.0.0.1:{NAKAMA_PORT}/healthcheck"
    HTTPS = f"https://127.0.0.1:{NAKAMA_PORT}/healthcheck"

    def script(self, http: str, https: str) -> None:
        self.fake.on("curl -fsS", stdout='{"ok": true}')
        self.fake.on("/dev/tcp/", code=0)
        self.fake.on("smembers", stdout="gs-dotnet-map_01\n")
        self.fake.on(self.HTTP, stdout=http)
        self.fake.on(self.HTTPS, stdout=https)

    def test_a_tls_nakama_passes_readiness_over_https_without_verification(self):
        self.script(http="400", https="200")
        health = stack.health(self.cfg)
        self.assertTrue(health["ok"])
        self.assertEqual((health["nakama"], health["nakama_scheme"]), (200, "https"))
        (probe,) = self.fake.ran(self.HTTPS)
        self.assertEqual(probe, f"curl -sk -o /dev/null -w '%{{http_code}}' {self.HTTPS}")
        with mock.patch.object(stack.time, "sleep"):
            stack.wait_ready(self.cfg, "map_01", timeout=5)
        self.fake.on("--no-auth-warning ping", stdout="PONG\n")
        self.assertTrue(stack.health_backing(self.cfg))

    def test_a_plaintext_nakama_answers_over_http_and_https_is_not_asked(self):
        self.script(http="200", https="000")
        health = stack.health(self.cfg)
        self.assertTrue(health["ok"])
        self.assertEqual((health["nakama"], health["nakama_scheme"]), (200, "http"))
        self.assertEqual(self.fake.ran(self.HTTPS), [])

    def test_no_answer_on_either_scheme_is_not_ready(self):
        self.script(http="000", https="000")
        health = stack.health(self.cfg)
        self.assertFalse(health["ok"])
        self.assertEqual((health["nakama"], health["nakama_scheme"]), (0, None))

    def test_a_failing_tls_nakama_reports_its_https_status(self):
        self.script(http="400", https="503")
        health = stack.health(self.cfg)
        self.assertFalse(health["ok"])
        self.assertEqual((health["nakama"], health["nakama_scheme"]), (503, "https"))

    def test_local_mode_keeps_its_plaintext_probe(self):
        cfg = self.make_local()
        with mock.patch.object(stack.util, "http_json", return_value={"ok": True}), \
                mock.patch.object(stack.util, "http_get", return_value=(200, "")) as http_get, \
                mock.patch.object(stack, "_port_open", return_value=True):
            health = stack.health(cfg)
        self.assertNotIn("nakama_scheme", health)
        self.assertEqual(http_get.call_args[0][0], f"http://127.0.0.1:{cfg.nakama_port}/healthcheck")
        self.assertEqual(self.fake.calls, [])


class RemoteOperationTests(ExternalCase):
    def test_health_reads_status_nakama_and_the_gateway_port_on_the_stack_host(self):
        self.script_healthy()
        health = stack.health(self.cfg)
        self.assertEqual(health, {"ok": True, "status_ok": True, "nakama": 200, "nakama_scheme": "http",
                                  "gateway_port_open": True, "host": "server"})
        commands = self.fake.commands()
        self.assertIn(f"curl -fsS http://127.0.0.1:{STATUS_PORT}/status", commands)
        self.assertIn(f"curl -s -o /dev/null -w '%{{http_code}}' http://127.0.0.1:{NAKAMA_PORT}/healthcheck", commands)
        self.assertIn("timeout 3 bash -c " + shlex.quote(f"</dev/tcp/127.0.0.1/{GATEWAY_PORT}"), commands)

    def test_health_reports_each_failing_part(self):
        self.script_healthy()
        self.fake.on("curl -fsS", stdout='{"ok": false}')
        self.fake.on("/healthcheck", stdout="503")
        self.fake.on("/dev/tcp/", code=1)
        health = stack.health(self.cfg)
        self.assertEqual((health["ok"], health["status_ok"], health["nakama"], health["gateway_port_open"]),
                         (False, False, 503, False))

    def test_health_of_an_unreachable_host_is_not_ok_and_redacted(self):
        self.fake.on("curl", code=255, stderr=f"ssh: connect to host {HOST} port 22: Connection timed out")
        self.fake.on("/dev/tcp/", code=255, stderr="x")
        health = stack.health(self.cfg)
        self.assertFalse(health["ok"])
        self.assertIn("Connection timed out", health["error"])
        self.assertNotIn(HOST, health["error"])

    def test_health_survives_an_ssh_that_cannot_start(self):
        def broken(argv, timeout, data):
            raise OSError("no ssh")
        with mock.patch.object(remote, "RUNNER", broken):
            self.assertFalse(stack.health(self.cfg)["ok"])
            self.assertFalse(stack.health_backing(self.cfg))

    def test_health_backing_needs_nakama_the_gateway_and_redis(self):
        self.script_healthy()
        self.fake.on("--no-auth-warning ping", stdout="PONG\n")
        self.assertTrue(stack.health_backing(self.cfg))
        self.fake.on("/dev/tcp/", code=1)
        self.assertFalse(stack.health_backing(self.cfg))
        self.fake.on("/dev/tcp/", code=0)
        self.fake.on("/healthcheck", stdout="503")
        self.assertFalse(stack.health_backing(self.cfg))

    def test_redis_keys_are_listed_through_docker_exec_on_the_stack_host(self):
        self.fake.on("--scan", stdout="session:aaa\nsession:bbb\n\n")
        self.assertEqual(stack.redis_session_keys(self.cfg), ["session:aaa", "session:bbb"])
        self.assertEqual(self.fake.commands(), [
            lookup("redis"),
            f"docker exec {REDIS_ID} sh -c 'redis-cli ${{REDIS_PASSWORD:+-a \"$REDIS_PASSWORD\"}} "
            "--no-auth-warning --scan --pattern \"session:*\"'"])

    def test_redis_failure_and_unreachable_host_give_no_keys(self):
        self.fake.on("redis-cli", code=1, stderr="no such container")
        self.assertEqual(stack.redis_cli(self.cfg, "ping"), [])
        self.fake.rules.clear()

        def broken(argv, timeout, data):
            raise subprocess.TimeoutExpired(argv, timeout)
        with mock.patch.object(remote, "RUNNER", broken):
            self.assertEqual(stack.redis_cli(self.cfg, "ping"), [])

    def test_redis_is_the_scratch_project_redis_whatever_container_name_is_configured(self):
        # The configured name is never a target: the command addresses the ID the compose labels resolve to.
        self.fake.on("ping", stdout="PONG\n")
        self.assertEqual(stack.redis_cli(self.make_cfg(redis_container="rpg-redis"), "ping"), ["PONG"])
        self.assertFalse(any("rpg-redis" in command for command in self.fake.commands()))
        (exec_command,) = self.fake.ran("docker exec")
        self.assertTrue(exec_command.startswith(f"docker exec {REDIS_ID} "), exec_command)

    def test_redis_without_a_container_or_with_a_failed_lookup_is_a_failed_probe_without_an_exec(self):
        for code, out in ((0, ""), (1, "")):
            self.fake.calls.clear()
            self.fake.on(service_needle("redis"), stdout=out, code=code, stderr="Cannot connect to the Docker daemon")
            self.assertEqual(stack.redis_cli(self.cfg, "ping"), [])
            self.assertEqual(self.fake.ran("docker exec"), [])

    def test_two_redis_containers_in_the_scratch_project_are_refused(self):
        self.fake.on(service_needle("redis"), stdout=REDIS_ID + "\n" + GW_ID + "\n")
        with self.assertRaisesRegex(stack.StackError, "2 containers of service redis in compose project rpg-mmo-scratch"):
            stack.redis_cli(self.cfg, "ping")
        self.assertEqual(self.fake.ran("docker exec"), [])

    def test_docker_stats_parse_cpu_and_memory(self):
        self.fake.on("docker stats", stdout="12.5%\t512MiB / 2GiB\n")
        stats = stack.server_stats(self.cfg)
        self.assertEqual(stats["cpu_pct"], 12.5)
        self.assertEqual(stats["mem_bytes"], 512 * 1024 ** 2)
        self.assertEqual(self.fake.commands(), [lookup("gameserver-dotnet"),
                                                f"docker stats --no-stream --format '{{{{.CPUPerc}}}}\t{{{{.MemUsage}}}}' {GS_ID}"])
        self.fake.on("docker stats", code=1)
        self.assertIsNone(stack.docker_stats(self.cfg))
        # A sample never raises: no container, two containers or a failed docker ps give None and no stats command.
        for out, code in (("", 0), (GS_ID + "\n" + GW_ID + "\n", 0), ("", 1)):
            self.fake.calls.clear()
            self.fake.on(service_needle("gameserver-dotnet"), stdout=out, code=code)
            self.assertIsNone(stack.docker_stats(self.cfg))
            self.assertEqual(self.fake.ran("docker stats"), [])

    def test_restart_runs_docker_restart_on_the_scratch_container_only(self):
        stack.restart_gameserver(self.cfg)
        self.assertEqual(self.fake.commands(), [lookup("gameserver-dotnet"), f"docker restart {GS_ID}"])
        self.fake.on("docker restart", code=1, stderr=f"{SSH}: refused")
        with self.assertRaises(stack.StackError) as caught:
            stack.restart_gameserver(self.cfg)
        self.assertNotIn(HOST, str(caught.exception))
        self.fake.calls.clear()
        self.fake.on(service_needle("gameserver-dotnet"), stdout="")
        with self.assertRaisesRegex(stack.StackError, "no container of service gameserver-dotnet in compose project "
                                                      "rpg-mmo-scratch; refusing to restart it"):
            stack.restart_gameserver(self.make_cfg(gameserver_container="rpg-gameserver"))
        self.assertEqual(self.fake.ran("docker restart"), [])

    def test_scratch_containers_lists_only_scratch_names(self):
        self.fake.on("docker ps -a", stdout="rpg-redis\tUp\nrpgs-redis\tUp 1 minute\nrpgs-gameserver\tExited (0)\n")
        self.assertEqual(stack.scratch_containers(self.cfg), {"rpgs-redis": "Up 1 minute",
                                                              "rpgs-gameserver": "Exited (0)"})

    def test_image_revision_and_image_id_run_on_the_stack_host(self):
        self.fake.on("docker inspect --format '{{ index", stdout="abcdef1234567\n")
        self.fake.on("docker inspect --format '{{.Image}}'", stdout="sha256:" + "b" * 64 + "\n")
        self.assertEqual(stack.image_revision(self.cfg), "abcdef1234567")
        self.assertEqual(provenance.docker_image_id(self.cfg), "sha256:" + "b" * 64)
        self.assertEqual(len(self.fake.calls), 4)
        self.assertTrue(all(call[1][0] == "ssh" for call in self.fake.calls))
        self.assertEqual([c for c in self.fake.commands() if c.startswith("docker inspect")],
                         ["docker inspect --format '{{ index .Config.Labels \"org.opencontainers.image.revision\" }}' "
                          + GS_ID, f"docker inspect --format '{{{{.Image}}}}' {GS_ID}"])
        # An unresolvable or ambiguous game server leaves both unknown and inspects nothing.
        for out in ("", GS_ID + "\n" + GW_ID + "\n"):
            self.fake.calls.clear()
            self.fake.on(service_needle("gameserver-dotnet"), stdout=out)
            self.assertIsNone(stack.image_revision(self.cfg))
            self.assertIsNone(provenance.docker_image_id(self.cfg))
            self.assertEqual(self.fake.ran("docker inspect"), [])

    def test_nakama_module_check_runs_test_f_on_the_stack_host(self):
        stack.check_nakama_module(self.cfg, build=False)
        # The copy's plugin, or the checkout's that the next refresh copies into it.
        self.assertEqual(self.fake.commands(), [f"test -f {shlex.quote(COPY + '/modules/nakama.so')} || "
                                                f"test -f {shlex.quote(DEPLOY + '/modules/nakama.so')}"])
        self.fake.on("test -f", code=1)
        with self.assertRaisesRegex(stack.StackError, "missing on the stack host") as caught:
            stack.check_nakama_module(self.cfg, build=False)
        self.assertNotIn(HOST, str(caught.exception))
        self.fake.calls.clear()
        stack.check_nakama_module(self.cfg, build=True)
        self.assertEqual(self.fake.calls, [])

    def test_compose_forwards_reads_the_remote_compose_file(self):
        self.fake.on("docker-compose.yml", stdout="    environment:\n      - GAMESERVER_SNAPSHOT_TRACE=${X}\n")
        self.assertTrue(stack.compose_forwards(self.cfg, "GAMESERVER_SNAPSHOT_TRACE"))
        self.assertFalse(stack.compose_forwards(self.cfg, "GAMESERVER_OTHER"))
        self.assertEqual(self.fake.commands()[0], f"cat {shlex.quote(DEPLOY + '/docker-compose.yml')}")
        self.fake.on("docker-compose.yml", code=1)
        self.assertFalse(stack.compose_forwards(self.cfg, "GAMESERVER_SNAPSHOT_TRACE"))

    def test_server_head_and_git_revision_support_are_read_on_the_stack_host(self):
        self.fake.on("rev-parse HEAD", stdout=SHA + "\n")
        self.assertEqual(stack.server_head(self.cfg), SHA)
        self.assertEqual(self.fake.commands()[0], f"git -C {shlex.quote(REMOTE_DIR)} rev-parse HEAD")
        self.fake.on("rev-parse HEAD", stdout="not a sha\n")
        self.assertIsNone(stack.server_head(self.cfg))
        self.fake.on("rev-parse HEAD", code=128, stdout=SHA)
        self.assertIsNone(stack.server_head(self.cfg))
        self.assertTrue(stack.supports_git_revision(self.cfg))
        self.assertEqual(self.fake.commands()[-1], f"grep -q STACK_GIT_REVISION {shlex.quote(DEPLOY + '/stack.sh')}")
        self.fake.on("grep -q STACK_GIT_REVISION", code=1)
        self.assertFalse(stack.supports_git_revision(self.cfg))

    def test_netem_is_refused_for_an_external_stack(self):
        scenario = {"disruptions": [{"kind": "netem", "loss_pct": 5}]}
        with self.assertRaisesRegex(stack.StackError, "external host"):
            stack.check_scenario_supported(self.cfg, scenario)
        stack.check_scenario_supported(self.cfg, {"disruptions": [{"kind": "kill"}]})
        stack.check_scenario_supported(self.cfg, {})


class ContainerIdTests(ExternalCase):
    """stack.scratch_container_id: one container of a compose service of the scratch project, by labels, or a refusal."""

    def test_one_match_is_returned_from_a_label_filtered_docker_ps_on_the_stack_host(self):
        self.assertEqual(stack.scratch_container_id(self.cfg, stack.GAMESERVER_SERVICE, action="x"), GS_ID)
        self.assertEqual(self.fake.commands(), [lookup("gameserver-dotnet")])
        self.assertEqual((self.fake.calls[0][1][0], self.fake.calls[0][4]), ("ssh", 60))
        self.assertEqual(stack.scratch_container_id(self.cfg, stack.REDIS_SERVICE, action="x"), REDIS_ID)
        self.assertEqual(stack.scratch_container_id(self.cfg, stack.GATEWAY_SERVICE, action="x"), GW_ID)

    def test_the_service_names_are_the_compose_services_not_container_names(self):
        from lab import native
        self.assertEqual((stack.GAMESERVER_SERVICE, stack.REDIS_SERVICE, stack.GATEWAY_SERVICE),
                         (native.SERVICE, "redis", "gateway"))
        cfg = self.make_cfg(gameserver_container="anything", container_prefix="rpgs-other-")
        stack.scratch_container_id(cfg, stack.GAMESERVER_SERVICE, action="x")
        self.assertEqual(self.fake.commands(), [lookup("gameserver-dotnet")])

    def test_no_match_is_refused_unless_missing_is_ok(self):
        self.fake.on(service_needle("gateway"), stdout="\n")
        with self.assertRaises(stack.StackError) as caught:
            stack.scratch_container_id(self.cfg, stack.GATEWAY_SERVICE, action="do it")
        self.assertEqual(str(caught.exception),
                         "no container of service gateway in compose project rpg-mmo-scratch; refusing to do it")
        self.assertNotIsInstance(caught.exception, stack.ContainerLookupError)
        self.assertIsNone(stack.scratch_container_id(self.cfg, stack.GATEWAY_SERVICE, action="do it", missing_ok=True))

    def test_two_matches_are_refused_even_when_missing_is_ok(self):
        self.fake.on(service_needle("gameserver-dotnet"), stdout=f"{GS_ID}\n{'d4' * 32}\n")
        for missing_ok in (False, True):
            with self.assertRaisesRegex(stack.StackError, "^2 containers of service gameserver-dotnet in compose project "
                                                          "rpg-mmo-scratch, expected one; refusing to do it$"):
                stack.scratch_container_id(self.cfg, stack.GAMESERVER_SERVICE, action="do it", missing_ok=missing_ok)

    def test_output_that_is_not_container_ids_is_refused(self):
        for out in ("rpgs-gameserver\n", "abc\n", GS_ID.upper() + "\n", f"{GS_ID} extra\n"):
            self.fake.on(service_needle("gameserver-dotnet"), stdout=out)
            with self.assertRaisesRegex(stack.StackError, "unexpected docker ps output .*refusing to do it", msg=out):
                stack.scratch_container_id(self.cfg, stack.GAMESERVER_SERVICE, action="do it", missing_ok=True)
        self.fake.on(service_needle("gameserver-dotnet"), stdout="0123456789ab\n")     # a short ID is an ID
        self.assertEqual(stack.scratch_container_id(self.cfg, stack.GAMESERVER_SERVICE, action="x"), "0123456789ab")

    def test_a_failed_docker_ps_is_a_redacted_lookup_error(self):
        self.fake.on(service_needle("redis"), code=255, stderr=f"ssh: connect to host {HOST} port 22: refused")
        with self.assertRaises(stack.ContainerLookupError) as caught:
            stack.scratch_container_id(self.cfg, stack.REDIS_SERVICE, action="do it", missing_ok=True)
        self.assertIn("cannot list the containers of service redis in compose project rpg-mmo-scratch (exit 255",
                      str(caught.exception))
        self.assertIn("refusing to do it", str(caught.exception))
        self.assertNotIn(HOST, str(caught.exception))

        def broken(argv, timeout, data):
            raise OSError("no ssh")
        with mock.patch.object(remote, "RUNNER", broken):
            with self.assertRaisesRegex(stack.ContainerLookupError, "cannot list the containers.*refusing to do it"):
                stack.scratch_container_id(self.cfg, stack.REDIS_SERVICE, action="do it")

    def test_a_local_lookup_runs_in_wsl_and_a_caller_runner_replaces_remote_shell(self):
        calls = []

        def wsl(distro, command, timeout=600, check=False):
            calls.append((distro, command, timeout))
            return subprocess.CompletedProcess([], 0, GS_ID + "\n", "")
        with mock.patch.object(util, "wsl", wsl):
            self.assertEqual(stack.scratch_container_id(self.make_local(), stack.GAMESERVER_SERVICE, action="x"), GS_ID)
        self.assertEqual(calls, [("Ubuntu", lookup("gameserver-dotnet"), 60)])
        seen = []
        shell = lambda command, timeout: seen.append((command, timeout)) or subprocess.CompletedProcess([], 0, REDIS_ID, "")
        self.assertEqual(stack.scratch_container_id(self.cfg, stack.REDIS_SERVICE, action="x", shell=shell), REDIS_ID)
        self.assertEqual(seen, [(lookup("redis"), 60)])
        self.assertEqual(self.fake.calls, [])


# Attributes that hold configured container names (or their prefix): no command a lab module runs may use them.
NAME_ATTRS = {"gameserver_container", "redis_container", "container_prefix"}
# Calls that run a shell command, and the position of the command argument.
COMMAND_CALLS = {("remote", "shell"): 1, ("util", "wsl"): 1, (None, "_probe"): 1, (None, "_trace_step"): 1,
                 ("self", "_sh"): 0}
TARGETING = re.compile(r"\bdocker (exec|stop|inspect|rm|restart|stats|cp|kill|start|logs|top|pause)\b")


def name_uses_in_commands(source: str, filename: str) -> tuple[list, int]:
    """(file:line of every command expression that reads a configured container name, how many command calls were
    checked). A command passed as a local variable is checked through its assignments in the same function."""
    import ast
    tree = ast.parse(source, filename)
    found, checked = [], 0
    for func in [n for n in ast.walk(tree) if isinstance(n, (ast.FunctionDef, ast.AsyncFunctionDef))]:
        assigns = {}
        for node in ast.walk(func):
            if isinstance(node, ast.Assign):
                for target in node.targets:
                    if isinstance(target, ast.Name):
                        assigns.setdefault(target.id, []).append(node.value)
        for call in [n for n in ast.walk(func) if isinstance(n, ast.Call)]:
            f = call.func
            key = ((f.value.id, f.attr) if isinstance(f, ast.Attribute) and isinstance(f.value, ast.Name)
                   else (None, f.id) if isinstance(f, ast.Name) else None)
            index = COMMAND_CALLS.get(key)
            if index is None or len(call.args) <= index:
                continue
            checked += 1
            arg = call.args[index]
            exprs = [arg] + (assigns.get(arg.id, []) if isinstance(arg, ast.Name) else [])
            for expr in exprs:
                if any(isinstance(sub, ast.Attribute) and sub.attr in NAME_ATTRS for sub in ast.walk(expr)):
                    found.append(f"{filename}:{call.lineno}")
    return found, checked


class NoContainerNameInCommandsTests(ExternalCase):
    """Every docker command that targets a container addresses a resolved ID, never a configured name."""

    LAB = Path(__file__).resolve().parents[1] / "lab"

    def test_no_command_in_a_lab_module_reads_a_configured_container_name(self):
        total, found = 0, []
        for path in sorted(self.LAB.glob("*.py")):
            uses, checked = name_uses_in_commands(path.read_text(encoding="utf-8"), path.name)
            found += uses
            total += checked
        self.assertEqual(found, [])
        self.assertGreater(total, 40)        # the scan reached the command calls of the modules

    def test_the_scan_finds_a_bare_name_in_a_command_directly_or_through_a_variable(self):
        direct = "def f(cfg):\n    remote.shell(cfg, f'docker stop {cfg.gameserver_container}', timeout=1)\n"
        via = "def f(self):\n    cmd = 'docker inspect ' + self.cfg.redis_container\n    self._sh(cmd)\n"
        step = "def f(cfg):\n    _trace_step(cfg, 'docker stop x', f'stopping {cfg.gameserver_container}', 1)\n"
        self.assertEqual(name_uses_in_commands(direct, "d.py"), (["d.py:2"], 1))
        self.assertEqual(name_uses_in_commands(via, "v.py"), (["v.py:3"], 1))
        self.assertEqual(name_uses_in_commands(step, "s.py"), ([], 1))     # the step description is not the command

    def drive_external(self) -> list:
        """Every external call site that targets a container, against the fake stack host."""
        self.script_healthy()
        self.fake.on("df -Pk", stdout=TraceBindEnsureTests.DF.format(avail=150_000_000))
        self.fake.on(".Mounts", stdout="/trace\n")
        self.fake.on("scp", effect=lambda argv: Path(argv[-1]).write_bytes(b"h\n"))
        self.fake.on("docker inspect --format '{{json .}}'", stdout=inspect_output())
        stack.redis_cli(self.cfg, "ping")
        stack.restart_gameserver(self.cfg)
        stack.docker_stats(self.cfg)
        stack.image_revision(self.cfg)
        provenance.docker_image_id(self.cfg)
        runner.stack_uptime(self.cfg)
        stack.fetch_snapshot_trace(self.cfg, self.tmp / "t" / "trace.csv")
        stack.trace_file_sizes(self.cfg, self.tmp / "t" / "trace.csv")
        env = stack.env_for({"map": "map_01", "snapshot_trace": True, "clients": 3, "duration_s": 3600}, self.cfg)
        with mock.patch.object(stack.time, "sleep"):
            stack.ensure(self.cfg, env, build=False, log_path=self.tmp / "logs" / "stack.log",
                         force_restart_gameserver=True, trace_estimate=1)
        return self.fake.commands()

    def drive_local(self) -> list:
        """The local call sites (WSL), including the native bring-up's container removal and the netem shaper."""
        from lab import native, netem
        calls = []

        def wsl(distro, command, timeout=600, check=False):
            calls.append(command)
            for service, cid in SERVICE_IDS.items():
                if service_needle(service) in command:
                    return subprocess.CompletedProcess([], 0, cid + "\n", "")
            if "docker inspect -f" in command:
                return subprocess.CompletedProcess([], 0, "true 4242", "")
            return subprocess.CompletedProcess([], 0, "", "")
        local = self.make_local()
        with mock.patch.object(util, "wsl", wsl):
            stack.redis_cli(local, "ping")
            stack.restart_gameserver(local)
            stack.docker_stats(local)
            stack.image_revision(local)
            provenance.docker_image_id(local)
            stack.fetch_snapshot_trace(local, self.tmp / "l" / "trace.csv")
            stack.trace_file_sizes(local, self.tmp / "l" / "trace.csv")
            self.assertEqual(netem.Shaper(local).pid(), 4242)
            native_cfg = self.make_local(server_mode="native")
            with mock.patch.object(stack, "health_backing", return_value=True), mock.patch.object(stack, "wait_ready"), \
                    mock.patch.object(stack, "wait_port_free"), mock.patch.object(stack, "health", return_value={}), \
                    mock.patch.object(stack, "advertised_game_addr", return_value="127.0.0.1:9300"), \
                    mock.patch.object(native, "build", return_value={k: "x" for k in (
                        "kind", "dotnet_sdk", "dotnet_runtime", "source_sha", "source_dirty", "exe_sha256", "dll_sha256",
                        "build_seconds")}), \
                    mock.patch.object(native, "compose_config", return_value={"services": {}}), \
                    mock.patch.object(native, "native_env", return_value={"GAMESERVER_MAP_ID": "map_01"}), \
                    mock.patch.object(native, "running", return_value=None), \
                    mock.patch.object(native, "read_state", return_value={}), \
                    mock.patch.object(native, "stop", return_value=None), \
                    mock.patch.object(native, "start", return_value=1), \
                    mock.patch.object(native, "provenance", return_value={}):
                stack.ensure(native_cfg, {"GAMESERVER_MAP_ID": "map_01"}, build=False, log_path=self.tmp / "n.log",
                             force_restart_gameserver=True)
        return calls

    def test_every_targeting_command_of_every_call_site_addresses_a_resolved_container_id(self):
        ids = set(SERVICE_IDS.values())
        commands = self.drive_external() + self.drive_local()
        targeting = [c for c in commands if TARGETING.search(c)]
        verbs = {TARGETING.search(c).group(1) for c in targeting}
        self.assertEqual(verbs, {"exec", "stop", "inspect", "rm", "restart", "stats"})
        for command in targeting:
            for name in ("rpgs-gameserver", "rpgs-redis", "rpgs-gateway"):
                self.assertNotIn(name, command)
            self.assertTrue(ids & set(shlex.split(command)), command)


TRACE_NAMES = ("trace.csv", "trace.csv.delivery.csv", "trace.csv.kcp.csv")


class SnapshotTraceTests(ExternalCase):
    """fetch_snapshot_trace: three files, read where the server wrote them, never `docker cp`."""

    def copy_effect(self, argv):
        Path(argv[-1]).write_bytes(b"tick,seq\n1,1\n")

    def exec_commands(self):
        return self.fake.ran(f"docker exec {GS_ID} cat")

    def test_the_three_files_are_read_with_docker_exec_cat_through_remote_temp_files_that_are_removed(self):
        self.fake.on("scp", effect=self.copy_effect)
        # The stock game server's /tmp is a tmpfs: docker cp cannot read it (issue 178), exec cat can.
        self.fake.on("docker cp", code=1, stderr="Error response from daemon: Could not find the file")
        dest = self.tmp / "run" / "trace.csv"
        result = stack.fetch_snapshot_trace(self.cfg, dest)
        self.assertTrue(result["copied"], result)
        self.assertEqual((result["store"], result["host"], result["bytes"], result["path"]), ("tmpfs", "server", 13, str(dest)))
        self.assertEqual(result["container_path"], stack.SNAPSHOT_TRACE_PATH)
        self.assertIsNone(result["error"])
        self.assertEqual(result["missing"], [])
        self.assertEqual(list(result["files"]), list(TRACE_NAMES))
        self.assertTrue(all(entry == {"copied": True, "bytes": 13, "error": None} for entry in result["files"].values()))
        self.assertEqual(self.fake.ran("docker cp"), [])
        cats = self.exec_commands()
        self.assertEqual(len(cats), 3)
        for cat, suffix in zip(cats, stack.TRACE_SUFFIXES):
            self.assertRegex(cat, rf"^docker exec {GS_ID} cat {stack.SNAPSHOT_TRACE_PATH}{suffix.replace('.', r'[.]')} "
                                  r"> /tmp/testlab-trace-[0-9a-f]{12}[.]csv$")
        scps = [call[1] for call in self.fake.calls if call[1][0] == "scp"]
        self.assertEqual([scp[-1] for scp in scps], [str(self.tmp / "run" / name) for name in TRACE_NAMES])
        tmp_files = [cat.split(" > ")[1] for cat in cats]
        self.assertEqual([scp[-2] for scp in scps], [f"{SSH}:{tmp}" for tmp in tmp_files])
        self.assertEqual(self.fake.commands()[-1], f"rm -f {tmp_files[-1]}")
        self.assertEqual({c for c in self.fake.commands() if c.startswith("rm -f")}, {f"rm -f {tmp}" for tmp in tmp_files})
        self.assertTrue(all((self.tmp / "run" / name).exists() for name in TRACE_NAMES))

    def test_the_temp_files_are_removed_when_the_copy_fails(self):
        self.fake.on("scp", code=1, stderr=f"{SSH}: Connection reset")
        dest = self.tmp / "trace.csv"
        result = stack.fetch_snapshot_trace(self.cfg, dest)
        self.assertFalse(result["copied"])
        self.assertIsNone(result["path"])
        self.assertIn("Connection reset", result["error"])
        self.assertNotIn(HOST, result["error"])
        self.assertEqual(result["missing"], list(TRACE_NAMES))
        self.assertEqual(len([c for c in self.fake.commands() if c.startswith("rm -f /tmp/testlab-trace-")]), 3)
        self.assertTrue(self.fake.commands()[-1].startswith("rm -f /tmp/testlab-trace-"))
        self.assertFalse(any((self.tmp / name).exists() for name in TRACE_NAMES))

    def test_the_temp_file_is_removed_when_ssh_dies_during_the_copy(self):
        def dying(argv):
            raise subprocess.TimeoutExpired(argv, 300)
        self.fake.on("scp", effect=dying)
        result = stack.fetch_snapshot_trace(self.cfg, self.tmp / "trace.csv")
        self.assertFalse(result["copied"])
        self.assertIn("timed out", result["error"])
        self.assertTrue(self.fake.commands()[-1].startswith("rm -f /tmp/testlab-trace-"))

    def test_a_missing_main_file_fails_clearly_and_siblings_are_still_fetched(self):
        self.fake.on("scp", effect=self.copy_effect)
        self.fake.on(f"cat {stack.SNAPSHOT_TRACE_PATH} >", code=1,
                     stderr=f"cat: can't open '{stack.SNAPSHOT_TRACE_PATH}': No such file or directory")
        dest = self.tmp / "run" / "trace.csv"
        result = stack.fetch_snapshot_trace(self.cfg, dest)
        self.assertFalse(result["copied"])
        self.assertIsNone(result["path"])
        self.assertEqual(result["missing"], ["trace.csv"])
        for part in ("server/trace.csv", stack.SNAPSHOT_TRACE_PATH, "is not in rpgs-gameserver", "exit 1", "No such file"):
            self.assertIn(part, result["error"])
        self.assertNotIn(HOST, result["error"])
        self.assertFalse(dest.exists())
        self.assertTrue(result["files"]["trace.csv.delivery.csv"]["copied"])
        # The failed file is not copied from the stack host.
        self.assertEqual(len([call for call in self.fake.calls if call[1][0] == "scp"]), 2)

    def test_a_missing_sibling_is_listed_and_keeps_the_main_trace_copied(self):
        self.fake.on("scp", effect=self.copy_effect)
        self.fake.on(".kcp.csv >", code=1, stderr="cat: can't open: No such file or directory")
        dest = self.tmp / "trace.csv"
        result = stack.fetch_snapshot_trace(self.cfg, dest)
        self.assertTrue(result["copied"])
        self.assertIsNone(result["error"])
        self.assertEqual(result["missing"], ["trace.csv.kcp.csv"])
        entry = result["files"]["trace.csv.kcp.csv"]
        self.assertFalse(entry["copied"])
        self.assertIn(stack.SNAPSHOT_TRACE_PATH + ".kcp.csv", entry["error"])
        self.assertFalse((self.tmp / "trace.csv.kcp.csv").exists())
        self.assertTrue((self.tmp / "trace.csv.delivery.csv").exists())

    def test_a_partial_local_file_is_deleted_when_the_copy_fails(self):
        def partial_then_fail(argv):
            Path(argv[-1]).write_bytes(b"tick,se")
        self.fake.on("scp", code=1, stderr="lost connection", effect=partial_then_fail)
        result = stack.fetch_snapshot_trace(self.cfg, self.tmp / "trace.csv")
        self.assertFalse(result["copied"])
        self.assertFalse(any((self.tmp / name).exists() for name in TRACE_NAMES))

    def test_a_bind_store_is_copied_from_the_host_directory_without_docker(self):
        self.fake.on("scp", effect=self.copy_effect)
        dest = self.tmp / "run" / "trace.csv"
        result = stack.fetch_snapshot_trace(self.cfg, dest, stack.TRACE_BIND_PATH)
        self.assertTrue(result["copied"], result)
        self.assertEqual((result["store"], result["container_path"], result["host"]),
                         ("bind", stack.TRACE_BIND_PATH, "server"))
        self.assertEqual(result["missing"], [])
        scps = [call[1] for call in self.fake.calls]
        self.assertTrue(all(argv[0] == "scp" for argv in scps))
        host_files = [f"{SSH}:{COPY}/.testlab-trace/testlab-snapshot-trace.csv{suffix}" for suffix in stack.TRACE_SUFFIXES]
        self.assertEqual([argv[-2] for argv in scps], host_files)
        self.assertEqual([argv[-1] for argv in scps], [str(self.tmp / "run" / name) for name in TRACE_NAMES])
        self.assertEqual(self.fake.ran("docker"), [])

    def test_a_bind_store_with_a_missing_file_reports_it(self):
        self.fake.on("scp", effect=self.copy_effect)
        self.fake.on(".delivery.csv", code=1, stderr=f"scp: {COPY}/.testlab-trace/x: No such file or directory ({SSH})")
        result = stack.fetch_snapshot_trace(self.cfg, self.tmp / "trace.csv", stack.TRACE_BIND_PATH)
        self.assertTrue(result["copied"])
        self.assertEqual(result["missing"], ["trace.csv.delivery.csv"])
        self.assertIn("No such file", result["files"]["trace.csv.delivery.csv"]["error"])
        self.assertNotIn(HOST, result["files"]["trace.csv.delivery.csv"]["error"])
        self.fake.on("scp", code=1, stderr="No such file or directory")
        gone = stack.fetch_snapshot_trace(self.cfg, self.tmp / "other.csv", stack.TRACE_BIND_PATH)
        self.assertFalse(gone["copied"])
        self.assertIn("server/other.csv", gone["error"])
        self.assertIn(stack.TRACE_BIND_PATH, gone["error"])

    def test_the_default_path_is_the_tmpfs_path(self):
        self.fake.on("scp", effect=self.copy_effect)
        result = stack.fetch_snapshot_trace(self.cfg, self.tmp / "trace.csv", None)
        self.assertEqual((result["store"], result["container_path"]), ("tmpfs", stack.SNAPSHOT_TRACE_PATH))

    def test_local_trace_copy_uses_docker_exec_cat_into_wsl_paths_not_docker_cp(self):
        cfg = self.make_local()
        dest = self.tmp / "trace.csv"
        done = subprocess.CompletedProcess([], 1, "", "cat: can't open: No such file or directory")
        found = subprocess.CompletedProcess([], 0, GS_ID + "\n", "")
        with mock.patch.object(util, "wsl", side_effect=lambda distro, command, **kw: found if "docker ps" in command else done) as wsl:
            result = stack.fetch_snapshot_trace(cfg, dest)
        commands = [call[0][1] for call in wsl.call_args_list]
        self.assertEqual(commands[0], lookup("gameserver-dotnet"))
        self.assertEqual(commands[1:], [
            f"docker exec {GS_ID} cat {stack.SNAPSHOT_TRACE_PATH}{suffix} > "
            f"'{util.to_wsl_path(self.tmp / ('trace.csv' + suffix))}'" for suffix in stack.TRACE_SUFFIXES])
        self.assertFalse(any("docker cp" in command for command in commands))
        self.assertNotIn("host", result)
        self.assertFalse(result["copied"])
        self.assertIn("is not in rpgs-gameserver", result["error"])
        self.assertEqual(self.fake.calls, [])

    def test_a_bind_path_is_refused_for_a_local_stack(self):
        with self.assertRaisesRegex(stack.StackError, "external"):
            stack.fetch_snapshot_trace(self.make_local(), self.tmp / "trace.csv", stack.TRACE_BIND_PATH)


    def test_the_container_id_is_resolved_once_before_the_exec_cat_of_a_tmpfs_trace(self):
        self.fake.on("scp", effect=self.copy_effect)
        stack.fetch_snapshot_trace(self.cfg, self.tmp / "trace.csv")
        commands = self.fake.commands()
        lookups = [i for i, c in enumerate(commands) if c == lookup("gameserver-dotnet")]
        self.assertEqual(len(lookups), 1)          # the three files come from one container
        self.assertLess(lookups[0], min(i for i, c in enumerate(commands) if c.startswith("docker exec")))
        self.assertEqual(len(self.exec_commands()), 3)

    def test_no_or_two_scratch_game_servers_or_a_failed_lookup_refuse_the_read(self):
        self.fake.on("scp", effect=self.copy_effect)
        for out, code, message in (("", 0, "no container of service gameserver-dotnet in compose project rpg-mmo-scratch; "
                                            "refusing to read the snapshot trace from it"),
                                   (GS_ID + "\n" + GW_ID + "\n", 0, "2 containers of service gameserver-dotnet in compose "
                                                                    "project rpg-mmo-scratch, expected one; refusing to read"),
                                   ("", 1, "cannot list the containers of service gameserver-dotnet in compose project "
                                           "rpg-mmo-scratch \\(exit 1: Cannot connect\\); refusing to read"),
                                   ("rpgs-gameserver\n", 0, "unexpected docker ps output .*refusing to read")):
            self.fake.calls.clear()
            self.fake.on(service_needle("gameserver-dotnet"), stdout=out, code=code, stderr="Cannot connect")
            with self.assertRaisesRegex(stack.StackError, message):
                stack.fetch_snapshot_trace(self.cfg, self.tmp / "trace.csv")
            self.assertEqual(self.fake.ran("docker exec"), [])
            self.assertEqual([call for call in self.fake.calls if call[1][0] == "scp"], [])


class ConsistentTraceFetchTests(ExternalCase):
    """fetch_snapshot_trace_consistent: a quiet phase over the counters and the sizes in place, the copy, a re-read,
    a bounded recopy, and INCONCLUSIVE with the row delta when the copy never stood still.

    The fake stack host models the three files in place (self.place, by suffix; None = absent) and the writer
    counters (self.read); `docker exec <ID> stat` reports the sizes, `docker exec <ID> cat` snapshots a file into a
    temporary file that scp then writes locally, and self.on_copy(name) runs after each local copy (a flush during
    the copy)."""

    MAIN = "snapshot-trace.csv"
    DELIVERY = MAIN + ".delivery.csv"
    KCP = MAIN + ".kcp.csv"

    def setUp(self):
        super().setUp()
        self.place = {"": self.csv(5), ".delivery.csv": self.csv(3), ".kcp.csv": None}
        self.tmp_files = {}
        self.copies = []
        self.on_copy = lambda name: None
        self.fake.on(f"docker exec {GS_ID} stat", stdout=self.stat_reply)
        self.fake.on(f"docker exec {GS_ID} cat", stdout=self.cat_reply)
        self.fake.on("scp", effect=self.scp_effect)
        self.dest = self.tmp / "run" / self.MAIN
        sleeper = mock.patch.object(stack.time, "sleep")
        self.sleep = sleeper.start()
        self.addCleanup(sleeper.stop)

    @staticmethod
    def csv(rows: int, partial: bool = False) -> bytes:
        return b"tick,seq\n" + b"1,1\n" * rows + (b"1,2" if partial else b"")

    @staticmethod
    def counters(main: int, delivery: int = 3, kcp: int = -1, dropped: int = 0) -> dict:
        return {"snapshot_trace_rows_written": main, "snapshot_trace_rows_dropped": dropped,
                "snapshot_delivery_rows_written": delivery, "snapshot_delivery_rows_dropped": -1 if delivery < 0 else 0,
                "kcp_sample_rows_written": kcp, "kcp_sample_rows_dropped": -1 if kcp < 0 else 0}

    def suffix_of(self, path: str) -> str:
        base = path.rsplit("/", 1)[1]
        return base[len("testlab-snapshot-trace.csv"):]

    def stat_reply(self, command: str):
        lines, missing = [], []
        for path in shlex.split(command)[6:] if command.startswith("docker") else shlex.split(command)[3:]:
            data = self.place[self.suffix_of(path)]
            (missing if data is None else lines).append(path if data is None else f"{path} {len(data)}")
        err = "".join(f"stat: can't stat '{path}': No such file or directory\n" for path in missing)
        return (1 if missing else 0, "".join(line + "\n" for line in lines), err)

    def cat_reply(self, command: str):
        parts = shlex.split(command)
        path, tmp = parts[4], parts[6]
        data = self.place[self.suffix_of(path)]
        if data is None:
            return (1, "", f"cat: can't open '{path}': No such file or directory")
        self.tmp_files[tmp] = data
        return (0, "", "")

    def scp_effect(self, argv):
        source, local = argv[-2].split(":", 1)[1], Path(argv[-1])
        data = self.tmp_files.get(source)
        if data is None:      # a bind-store copy reads the host directory directly
            data = self.place[self.suffix_of(source)]
        local.write_bytes(data)
        self.copies.append(local.name)
        self.on_copy(local.name)

    def fetch(self, read_counters, container_path=None, **kw):
        return stack.fetch_snapshot_trace_consistent(self.cfg, self.dest, container_path, read_counters, **kw)

    def problems(self, result) -> list:
        recorded = {f"server/{self.DELIVERY}", f"server/{self.KCP}"}
        return provenance.trace_problems(provenance.trace_record(self.tmp, result), recorded)

    def test_the_wait_spans_more_than_one_flush_interval_of_the_server_writers(self):
        self.assertEqual(stack.TRACE_FLUSH_INTERVAL_S, 0.25)       # CsvTraceWriter.FlushIntervalMs
        self.assertGreater(stack.TRACE_QUIET_WAIT_S, stack.TRACE_FLUSH_INTERVAL_S)
        self.assertGreater(stack.TRACE_QUIET_POLL_S, stack.TRACE_FLUSH_INTERVAL_S)

    def test_quiet_writers_give_one_stable_copy_and_no_problem(self):
        result = self.fetch(lambda: self.counters(5))
        self.assertTrue(result["copied"], result)
        self.assertEqual((result["fetch_attempts"], result["stable"], result["quiet"], result["quiet_polls"]),
                         (1, True, True, 1))
        sizes = {self.MAIN: len(self.csv(5)), self.DELIVERY: len(self.csv(3)), self.KCP: None}
        self.assertEqual((result["sizes_before"], result["sizes_after"]), (sizes, sizes))
        self.assertEqual(result["rows_moved_during_copy"], {"snapshot_trace": 0, "snapshot_delivery": 0, "kcp_sample": 0})
        self.assertEqual(result["unstable_reasons"], [])
        self.assertEqual(result["final_status"], self.counters(5))
        self.assertEqual(result["missing"], [self.KCP])
        # The off sibling (written -1) has no entry; the other two are exact.
        self.assertEqual(result["tail_check"], {
            "snapshot_trace": {"file": self.MAIN, "rows_in_file": 5, "complete_last_line": True, "rows_written": 5,
                               "consistent": True},
            "snapshot_delivery": {"file": self.DELIVERY, "rows_in_file": 3, "complete_last_line": True, "rows_written": 3,
                                  "consistent": True}})
        self.assertEqual(self.sleep.call_args_list, [mock.call(stack.TRACE_QUIET_WAIT_S), mock.call(stack.TRACE_QUIET_POLL_S)])
        self.assertEqual(self.problems(result), [])
        block = provenance.trace_record(self.tmp, result)
        for key in provenance.QUIET_FETCH_KEYS:
            self.assertEqual(block[key], result[key], key)
        self.assertEqual(block["rows_dropped"], {"snapshot_trace": 0, "snapshot_delivery": 0, "kcp_sample": -1})

    def test_counters_that_move_across_the_first_copy_repeat_it_after_a_new_quiet_phase(self):
        state = {"main": 5}

        def flush(name):          # the writer flushes a sixth row while the first copy runs
            if name == self.MAIN and state["main"] == 5:
                state["main"] = 6
                self.place[""] = self.csv(6)
        self.on_copy = flush
        result = self.fetch(lambda: self.counters(state["main"]))
        self.assertEqual((result["fetch_attempts"], result["stable"], result["quiet"]), (2, True, True))
        self.assertEqual(self.copies.count(self.MAIN), 2)
        self.assertEqual(self.dest.read_bytes(), self.csv(6))
        self.assertEqual(result["final_status"], self.counters(6))
        self.assertEqual(result["tail_check"]["snapshot_trace"]["rows_in_file"], 6)
        self.assertEqual(result["rows_moved_during_copy"]["snapshot_trace"], 0)
        self.assertEqual(self.sleep.call_count, 4)                   # each copy after its own wait and poll
        self.assertEqual(self.problems(result), [])

    def test_a_file_that_grows_across_the_copy_with_unchanged_counters_is_copied_again(self):
        grown = {"done": False}

        def grow(name):
            if name == self.DELIVERY and not grown["done"]:
                grown["done"] = True
                self.place[".delivery.csv"] = self.csv(4)
        self.on_copy = grow
        result = self.fetch(lambda: self.counters(5, delivery=4))
        self.assertEqual((result["fetch_attempts"], result["stable"]), (2, True))
        self.assertEqual((self.tmp / "run" / self.DELIVERY).read_bytes(), self.csv(4))
        self.assertEqual(result["sizes_after"][self.DELIVERY], len(self.csv(4)))
        self.assertEqual(self.problems(result), [])

    def test_writers_that_never_stop_are_bounded_and_graded_inconclusive_with_the_row_delta(self):
        state = {"main": 5}

        def read():                # every read finds one more row written (and in the file)
            state["main"] += 1
            self.place[""] = self.csv(state["main"])
            return self.counters(state["main"])
        result = self.fetch(read)
        self.assertEqual((result["fetch_attempts"], result["stable"], result["quiet"], result["quiet_polls"]),
                         (stack.TRACE_FETCH_MAX_COPIES, False, False, stack.TRACE_QUIET_MAX_POLLS))
        self.assertEqual(self.copies.count(self.MAIN), stack.TRACE_FETCH_MAX_COPIES)
        self.assertEqual(self.sleep.call_count, stack.TRACE_FETCH_MAX_COPIES * (1 + stack.TRACE_QUIET_MAX_POLLS))
        self.assertEqual(result["rows_moved_during_copy"], {"snapshot_trace": 1, "snapshot_delivery": 0, "kcp_sample": 0})
        self.assertIn("the writer counters moved across the copy", result["unstable_reasons"])
        problems = self.problems(result)
        cut = [p for p in problems if "not a consistent cut" in p]
        self.assertEqual(len(cut), 1, problems)
        for part in ("provenance.snapshot_trace: the writers were still writing", "snapshot_trace: +1 rows across the copy",
                     f"did not go quiet within {stack.TRACE_QUIET_MAX_POLLS} polls"):
            self.assertIn(part, cut[0])
        block = provenance.trace_record(self.tmp, result)
        self.assertEqual((block["stable"], block["fetch_attempts"], block["rows_moved_during_copy"]["snapshot_trace"]),
                         (False, 3, 1))

    def test_a_quiet_phase_that_never_settles_still_copies_once_and_is_not_stable(self):
        calls = {"n": 0}

        def read():                # moves during the quiet phase only, then stands still at its last value
            calls["n"] += 1
            return self.counters(min(calls["n"], 1 + stack.TRACE_QUIET_MAX_POLLS), delivery=3)
        self.place[""] = self.csv(20)
        result = self.fetch(read)
        self.assertEqual((result["quiet"], result["quiet_polls"], result["fetch_attempts"], result["stable"]),
                         (False, stack.TRACE_QUIET_MAX_POLLS, 1, False))
        self.assertTrue(result["copied"])
        self.assertEqual(result["rows_moved_during_copy"]["snapshot_trace"], 0)
        self.assertEqual(result["unstable_reasons"],
                         [f"the writers did not go quiet within {stack.TRACE_QUIET_MAX_POLLS} polls 0.5 s apart"])
        cut = [p for p in self.problems(result) if "not a consistent cut" in p]
        self.assertEqual(len(cut), 1)
        self.assertNotIn("rows across the copy", cut[0])

    def test_unreadable_file_sizes_are_recorded_as_unknown_and_the_copy_is_not_stable(self):
        self.fake.on(f"docker exec {GS_ID} stat", code=126, stderr="OCI runtime exec failed: stat: not found")
        result = self.fetch(lambda: self.counters(5))
        self.assertTrue(result["copied"])
        self.assertEqual((result["quiet"], result["stable"], result["fetch_attempts"]), (False, False, 1))
        self.assertEqual((result["sizes_before"], result["sizes_after"]), (None, None))
        self.assertIn("the trace file sizes in place could not be read", result["unstable_reasons"])
        self.assertTrue(any("not a consistent cut" in p for p in self.problems(result)))

    def test_stat_output_gives_sizes_absent_files_and_failures(self):
        paths = {"a": "/tmp/a", "b": "/tmp/b c"}
        done = subprocess.CompletedProcess([], 0, "/tmp/a 12\n/tmp/b c 0\n", "")
        self.assertEqual(stack._stat_sizes(paths, done), {"a": 12, "b": 0})
        partial = subprocess.CompletedProcess([], 1, "/tmp/a 12\n", "stat: can't stat '/tmp/b c': No such file or directory")
        self.assertEqual(stack._stat_sizes(paths, partial), {"a": 12, "b": None})
        none = subprocess.CompletedProcess([], 1, "", "stat: cannot statx '/tmp/a': No such file or directory")
        self.assertEqual(stack._stat_sizes(paths, none), {"a": None, "b": None})
        for failed in (subprocess.CompletedProcess([], 1, "", "Error response from daemon: container is not running"),
                       subprocess.CompletedProcess([], 126, "", "OCI runtime exec failed")):
            self.assertIsNone(stack._stat_sizes(paths, failed))

    def test_a_failed_container_lookup_leaves_the_sizes_unknown_without_raising(self):
        self.fake.on(service_needle("gameserver-dotnet"), code=1, stderr="Cannot connect to the Docker daemon")
        self.assertIsNone(stack.trace_file_sizes(self.cfg, self.dest))
        self.assertEqual(self.fake.ran("stat -c"), [])

    def test_a_missing_main_file_is_not_retried_keeps_its_clear_error_and_adds_no_cut_problem(self):
        self.place[""] = None
        result = self.fetch(lambda: self.counters(5))
        self.assertFalse(result["copied"])
        self.assertEqual((result["fetch_attempts"], result["stable"], result["tail_check"]), (1, False, {}))
        for part in ("server/snapshot-trace.csv", "is not in rpgs-gameserver", "No such file"):
            self.assertIn(part, result["error"])
        self.assertEqual(result["sizes_after"][self.MAIN], None)
        self.assertFalse(any("not a consistent cut" in p for p in self.problems(result)))

    def test_unreadable_counters_still_record_the_rows_in_the_file_and_are_not_stable(self):
        for read in (lambda: None, lambda: (_ for _ in ()).throw(OSError("no ssh")), None):
            self.sleep.reset_mock()
            result = self.fetch(read)
            entry = result["tail_check"]["snapshot_trace"]
            self.assertEqual((entry["rows_written"], entry["rows_in_file"], entry["consistent"]), (None, 5, True))
            self.assertEqual((result["fetch_attempts"], result["stable"], result["quiet"]), (1, False, False))
            self.assertIn("the writer counters could not be read", result["unstable_reasons"])
            self.assertNotIn("final_status", result)
            self.assertEqual(result["rows_moved_during_copy"],
                             {"snapshot_trace": None, "snapshot_delivery": None, "kcp_sample": None})

    def test_a_partial_last_row_is_still_flagged_by_the_tail_check_without_a_recopy(self):
        self.place[""] = self.csv(4, partial=True)
        result = self.fetch(lambda: self.counters(4))
        self.assertEqual((result["fetch_attempts"], result["stable"]), (1, True))
        entry = result["tail_check"]["snapshot_trace"]
        self.assertEqual((entry["complete_last_line"], entry["rows_in_file"], entry["consistent"]), (False, 4, False))
        problems = self.problems(result)
        self.assertTrue(any("snapshot_trace file ends with a partial row" in p for p in problems), problems)

    def test_the_fetch_never_stops_the_server_and_addresses_only_the_resolved_container_id(self):
        self.fetch(lambda: self.counters(5))
        for needle in ("docker stop", "docker pause", "docker restart", "docker kill", "docker cp"):
            self.assertEqual(self.fake.ran(needle), [], needle)
        execs = self.fake.ran("docker exec")
        self.assertTrue(execs)
        self.assertTrue(all(command.startswith(f"docker exec {GS_ID} ") for command in execs), execs)
        self.assertFalse(any("rpgs-gameserver" in command for command in self.fake.commands()))

    def test_a_bind_store_reads_its_sizes_on_the_host_directory_without_docker(self):
        self.place[".kcp.csv"] = b"tick\n"          # scp of the host directory has no missing-file model here
        self.fake.on("stat -c", stdout=self.stat_reply)
        result = self.fetch(lambda: self.counters(5), stack.TRACE_BIND_PATH)
        self.assertEqual((result["store"], result["stable"], result["fetch_attempts"]), ("bind", True, 1))
        self.assertEqual(self.fake.ran("docker"), [])
        stats = self.fake.ran("stat -c")
        self.assertTrue(stats)
        self.assertTrue(all(shlex.quote(f"{COPY}/.testlab-trace/testlab-snapshot-trace.csv") in c for c in stats))


class TraceStoreTests(ExternalCase):
    """The store is chosen by the scenario's size; the choice is part of the env, so of its hash."""

    def scenario(self, name="S01", **overrides):
        from lab import scenarios
        return {**scenarios.load(name, overrides), "snapshot_trace": True}

    def test_the_estimate_is_bytes_per_player_second_times_players_seconds_and_margin(self):
        sc = {"clients": 3, "bots": {"players": 2}, "duration_s": 100, "start_delay_s": 3, "finish_grace_s": 7}
        self.assertEqual(stack.trace_estimate_bytes(sc), 3000 * 5 * 110 * 2)
        defaults = stack.trace_estimate_bytes({})
        self.assertEqual(defaults, 3000 * 3 * (30 + 3 + stack.FINISH_GRACE_DEFAULT_S) * 2)

    def test_an_s01_sized_run_keeps_the_tmpfs_and_a_one_hour_s09_gets_the_bind_mount(self):
        s01 = self.scenario("S01")
        s09 = self.scenario("S09", duration_s=3600)
        self.assertLessEqual(stack.trace_estimate_bytes(s01), stack.TRACE_TMPFS_BUDGET)
        self.assertGreater(stack.trace_estimate_bytes(s09), stack.TRACE_TMPFS_BUDGET)
        self.assertEqual(stack.trace_store(s01, self.cfg), "tmpfs")
        self.assertEqual(stack.trace_store(s09, self.cfg), "bind")
        self.assertEqual(stack.trace_store(self.scenario("S09"), self.cfg), "tmpfs")      # the 300 s default fits
        self.assertEqual(stack.env_for(s01, self.cfg)["GAMESERVER_SNAPSHOT_TRACE"], stack.SNAPSHOT_TRACE_PATH)
        self.assertEqual(stack.env_for(s09, self.cfg)["GAMESERVER_SNAPSHOT_TRACE"], stack.TRACE_BIND_PATH)

    def test_bots_count_as_players(self):
        sc = {"snapshot_trace": True, "clients": 3, "duration_s": 300, "bots": {"players": 40}}
        self.assertEqual(stack.trace_store(sc, self.cfg), "bind")
        self.assertEqual(stack.trace_store({**sc, "bots": None}, self.cfg), "tmpfs")

    def test_a_scenario_without_a_trace_has_no_trace_env(self):
        self.assertNotIn("GAMESERVER_SNAPSHOT_TRACE", stack.env_for({**self.scenario("S09", duration_s=3600),
                                                                      "snapshot_trace": False}, self.cfg))

    def test_the_env_hash_differs_per_store(self):
        short = stack.env_for(self.scenario("S09"), self.cfg)
        long = stack.env_for(self.scenario("S09", duration_s=3600), self.cfg)
        self.assertNotEqual(stack._env_hash(short), stack._env_hash(long))
        self.assertNotEqual(stack._env_hash({**short, "GAMESERVER_SNAPSHOT_TRACE": stack.TRACE_BIND_PATH}),
                            stack._env_hash(short))

    def test_a_local_run_over_the_tmpfs_budget_is_refused_with_the_numbers(self):
        local = self.make_local()
        with self.assertRaises(stack.StackError) as caught:
            stack.env_for(self.scenario("S09", duration_s=3600), local)
        self.assertRegex(str(caught.exception), r"estimated at \d+\.\d MiB, over the 8 MiB budget")
        self.assertEqual(stack.env_for(self.scenario("S01"), local)["GAMESERVER_SNAPSHOT_TRACE"], stack.SNAPSHOT_TRACE_PATH)

    def test_a_native_run_is_never_refused(self):
        native_cfg = self.make_local(server_mode="native")
        self.assertEqual(stack.trace_store(self.scenario("S09", duration_s=3600), native_cfg), "native")
        self.assertEqual(stack.env_for(self.scenario("S09", duration_s=3600), native_cfg)["GAMESERVER_SNAPSHOT_TRACE"],
                         stack.SNAPSHOT_TRACE_PATH)


class ReadStatusTests(ExternalCase):
    """stack.read_status: one /status document, read on the stack host in external mode."""

    def test_an_external_read_curls_the_status_endpoint_on_the_stack_host(self):
        self.fake.on("/status", stdout='{"ok": true, "snapshot_trace_rows_written": 5}')
        self.assertEqual(stack.read_status(self.cfg), {"ok": True, "snapshot_trace_rows_written": 5})
        self.assertEqual(len(self.fake.ran(f"curl -fsS http://127.0.0.1:{self.cfg.status_port}/status")), 1)

    def test_a_failed_or_unparsable_read_is_none(self):
        self.fake.on("/status", code=22, stderr="curl: (22) 503")
        self.assertIsNone(stack.read_status(self.cfg))
        self.fake.on("/status", stdout="<html>")
        self.assertIsNone(stack.read_status(self.cfg))
        self.fake.on("/status", stdout="[1, 2]")
        self.assertIsNone(stack.read_status(self.cfg))

    def test_a_local_read_uses_the_status_url(self):
        local = self.make_local()
        with mock.patch.object(stack.util, "http_json", return_value={"ok": True}) as get:
            self.assertEqual(stack.read_status(local), {"ok": True})
        self.assertEqual(get.call_args.args[0], local.status_url)


class TraceBindEnsureTests(ExternalCase):
    """ensure() of an external stack whose trace is bind-mounted: override, stop, rm, up, inspect, in that order."""

    DF = "Filesystem 1024-blocks Used Available Capacity Mounted on\n/dev/sda1 200000000 1000 {avail} 1% /srv\n"
    # The removal of the trace files under the copy's .testlab-trace/ (not the `rm -f .env` of the copy's .env write).
    TRACE_RM = "rm -f " + shlex.quote(f"{COPY}/.testlab-trace/x")[:-len("x'")]

    def setUp(self):
        super().setUp()
        self.script_healthy()
        self.fake.on("df -Pk", stdout=self.DF.format(avail=150_000_000))      # 150 GB in KiB
        self.fake.on(".Mounts", stdout="/trace\n/var/run\n")
        self.sc = {"map": "map_01", "snapshot_trace": True, "clients": 3, "duration_s": 3600}
        self.env = stack.env_for(self.sc, self.cfg)
        self.estimate = stack.trace_estimate_bytes(self.sc)

    def ensure(self, env=None, estimate="default", restart=True, cfg=None):
        env = self.env if env is None else env
        estimate = self.estimate if estimate == "default" else estimate
        with mock.patch.object(stack.time, "sleep"):
            return stack.ensure(cfg or self.cfg, env, build=False, log_path=self.tmp / "logs" / "stack.log",
                                force_restart_gameserver=restart, trace_estimate=estimate)

    def index(self, needle, start=0):
        commands = self.fake.commands()
        return next(i for i, c in enumerate(commands) if i >= start and needle in c)

    def test_the_override_is_written_the_server_stopped_its_files_removed_and_started_with_the_mount_in_order(self):
        self.assertEqual(self.env["GAMESERVER_SNAPSHOT_TRACE"], stack.TRACE_BIND_PATH)
        record = self.ensure()
        qdir = shlex.quote(COPY + "/.testlab-trace")
        up_stack = self.index("stack.sh --scratch up")
        order = [self.index(f"mkdir -p {qdir} && chmod 0777 {qdir}", up_stack), self.index("df -Pk"),
                 self.index(f"cat > {shlex.quote(COPY + '/.testlab-trace.override.yml')}"),
                 self.index(f"docker stop {GS_ID}"), self.index(self.TRACE_RM, self.index("docker stop")),
                 self.index("docker compose"), self.index(".Mounts")]
        self.assertEqual(order, sorted(order))
        self.assertGreater(order[0], up_stack)
        self.assertEqual(self.fake.ran("docker restart"), [])
        host_files = " ".join(shlex.quote(f"{COPY}/.testlab-trace/testlab-snapshot-trace.csv{suffix}")
                              for suffix in stack.TRACE_SUFFIXES)
        self.assertEqual(self.fake.commands()[order[4]], f"rm -f {host_files}")
        self.assertEqual(self.fake.commands()[order[5]],
                         f"cd {shlex.quote(COPY)} && docker compose -p rpg-mmo-scratch -f docker-compose.yml "
                         "-f .testlab-trace.override.yml --env-file .env.scratch --profile realtime up -d --no-deps "
                         "--no-build gameserver-dotnet")
        override = next(call[2] for call in self.fake.calls if "testlab-trace.override.yml" in call[3] and call[2]).decode()
        self.assertEqual(override, "services:\n  gameserver-dotnet:\n    volumes:\n      - ./.testlab-trace:/trace:rw\n")
        self.assertEqual(record["snapshot_trace_store"], {"store": "bind", "host_dir": "<deploy dir>/.testlab-trace",
                                                          "estimate_bytes": self.estimate, "free_bytes": 150_000_000 * 1024})
        self.assertTrue(any(a.startswith("trace store bind:") for a in record["actions"]))
        self.assertNotIn(REMOTE_DIR, json.dumps(record["snapshot_trace_store"]))

    def test_no_tls_dir_in_the_scratch_env_file_keeps_the_compose_files_to_the_base_and_the_override(self):
        record = self.ensure()
        probe = self.fake.ran("TLS_DIR")
        self.assertEqual(len(probe), 1)
        self.assertIn(". ./.env.scratch", probe[0])
        up = self.fake.ran("docker compose")[0]
        self.assertNotIn(stack.TLS_OVERLAY_NAME, up)
        self.assertFalse(any("TLS overlay" in a for a in record["actions"]))

    def test_a_non_empty_tls_dir_adds_the_tls_overlay_between_the_base_file_and_the_override(self):
        self.fake.on("TLS_DIR", stdout="tls\n")
        record = self.ensure()
        self.assertEqual(self.fake.ran("docker compose"), [
            f"cd {shlex.quote(COPY)} && docker compose -p rpg-mmo-scratch -f docker-compose.yml "
            "-f docker-compose.tls.yml -f .testlab-trace.override.yml --env-file .env.scratch --profile realtime "
            "up -d --no-deps --no-build gameserver-dotnet"])
        self.assertTrue(any("TLS overlay" in a for a in record["actions"]))
        # The probe runs before the compose up, after the server is stopped and the old files are removed.
        self.assertLess(self.index("TLS_DIR"), self.index("docker compose"))

    def test_a_failing_tls_probe_stops_the_run_before_the_server_is_recreated(self):
        self.fake.on("TLS_DIR", code=1, stderr=f"{SSH}: .env.scratch: No such file or directory")
        with self.assertRaises(stack.StackError) as caught:
            self.ensure()
        self.assertIn("reading TLS_DIR of the scratch env file", str(caught.exception))
        self.assertNotIn(HOST, str(caught.exception))
        self.assertEqual(self.fake.ran("docker compose"), [])

    def test_a_reused_stack_gets_the_mount_again_because_a_later_up_recreates_the_server_without_it(self):
        self.ensure()
        self.fake.calls.clear()
        record = self.ensure()
        self.assertEqual(self.fake.ran("stack.sh --scratch up"), [])
        self.assertEqual(len(self.fake.ran(f"docker stop {GS_ID}")), 1)
        self.assertEqual(len(self.fake.ran("docker compose")), 1)
        self.assertEqual(record["snapshot_trace_store"]["store"], "bind")
        self.assertEqual(self.fake.ran("docker restart"), [])

    def test_the_run_is_refused_when_the_stack_host_has_less_than_twice_the_estimate_free(self):
        avail_kib = (2 * self.estimate - 1) // 1024
        self.fake.on("df -Pk", stdout=self.DF.format(avail=avail_kib))
        with self.assertRaisesRegex(stack.StackError, r"MiB free, \d+ MiB needed"):
            self.ensure()
        self.assertEqual(self.fake.ran("docker stop"), [])
        self.assertEqual(self.fake.ran("docker compose"), [])
        self.assertEqual(self.fake.ran(self.TRACE_RM), [])
        self.fake.on("df -Pk", stdout=self.DF.format(avail=(2 * self.estimate) // 1024 + 1))
        self.ensure()

    def test_an_unreadable_df_refuses_the_run(self):
        self.fake.on("df -Pk", stdout="df: weird\n")
        with self.assertRaisesRegex(stack.StackError, "free space"):
            self.ensure()
        self.assertEqual(self.fake.ran("docker stop"), [])

    def test_without_an_estimate_a_fixed_minimum_must_be_free(self):
        self.fake.on("df -Pk", stdout=self.DF.format(avail=(stack.TRACE_MIN_FREE_BYTES - 1024) // 1024))
        with self.assertRaisesRegex(stack.StackError, "MiB free"):
            self.ensure(estimate=None)

    def test_a_server_started_without_the_mount_fails_the_run(self):
        self.fake.on(".Mounts", stdout="/var/run\n")
        with self.assertRaisesRegex(stack.StackError, "without a /trace mount"):
            self.ensure()

    def test_a_failing_step_names_itself_and_redacts_the_host(self):
        self.fake.on("docker compose", code=1, stderr=f"{SSH}: no configuration file provided")
        with self.assertRaises(stack.StackError) as caught:
            self.ensure()
        self.assertIn("starting gameserver-dotnet with the trace mount", str(caught.exception))
        self.assertNotIn(HOST, str(caught.exception))
        self.fake.on("docker compose", code=0)
        self.fake.on("docker stop", code=1, stderr="No such container")
        with self.assertRaisesRegex(stack.StackError, "stopping rpgs-gameserver failed"):
            self.ensure()

    def test_the_container_id_is_resolved_before_docker_stop_and_again_before_the_mounts_are_read(self):
        self.ensure()
        commands = self.fake.commands()
        lookups = [i for i, c in enumerate(commands) if c == lookup("gameserver-dotnet") and i > self.index("df -Pk")]
        self.assertEqual(len(lookups), 2)
        self.assertLess(lookups[0], self.index(f"docker stop {GS_ID}"))
        self.assertLess(self.index("docker compose"), lookups[1])
        self.assertLess(lookups[1], self.index(".Mounts"))

    def test_the_recreated_container_is_inspected_by_its_new_id(self):
        new_id = "d4" * 32
        self.fake.on("docker compose", effect=lambda argv: self.fake.on(service_needle("gameserver-dotnet"),
                                                                        stdout=new_id + "\n"))
        self.ensure()
        self.assertEqual(len(self.fake.ran(f"docker stop {GS_ID}")), 1)
        (inspect,) = self.fake.ran(".Mounts")
        self.assertTrue(inspect.endswith(" " + new_id), inspect)
        self.assertNotIn(GS_ID, inspect)

    def test_no_or_two_scratch_game_servers_or_a_failed_lookup_refuse_before_docker_stop(self):
        for out, code, message in (("", 0, "no container of service gameserver-dotnet in compose project rpg-mmo-scratch; "
                                            "refusing to stop it"),
                                   (GS_ID + "\n" + "d4" * 32 + "\n", 0, "2 containers of service gameserver-dotnet in "
                                                                       "compose project rpg-mmo-scratch, expected one; "
                                                                       "refusing to stop it"),
                                   ("", 1, "cannot list the containers of service gameserver-dotnet .*refusing to stop it")):
            self.fake.calls.clear()
            self.fake.on(service_needle("gameserver-dotnet"), stdout=out, code=code, stderr="Cannot connect")
            with self.assertRaisesRegex(stack.StackError, message):
                self.ensure()
            for needle in ("docker stop", "docker compose", self.TRACE_RM, ".Mounts", "docker exec"):
                self.assertEqual(self.fake.ran(needle), [], needle)

    def test_a_recreated_server_that_is_not_one_scratch_container_is_not_inspected_for_mounts(self):
        self.fake.on("docker compose", effect=lambda argv: self.fake.on(service_needle("gameserver-dotnet"), stdout=""))
        with self.assertRaisesRegex(stack.StackError, "no container of service gameserver-dotnet in compose project "
                                                      "rpg-mmo-scratch; refusing to inspect it"):
            self.ensure()
        self.assertEqual(len(self.fake.ran(f"docker stop {GS_ID}")), 1)
        self.assertEqual(self.fake.ran(".Mounts"), [])

    def test_a_tmpfs_trace_still_restarts_the_container_and_records_the_store(self):
        env = stack.env_for({"map": "map_01", "snapshot_trace": True, "clients": 3, "duration_s": 30}, self.cfg)
        self.assertEqual(env["GAMESERVER_SNAPSHOT_TRACE"], stack.SNAPSHOT_TRACE_PATH)
        # The first ensure runs stack.sh up (a fresh start, no restart); the second reuses the healthy stack, and
        # only a reused stack needs the restart for a fresh world.
        self.ensure(env=env, estimate=1234)
        self.assertEqual(self.fake.ran("docker restart"), [])
        self.fake.calls.clear()
        record = self.ensure(env=env, estimate=1234)
        self.assertEqual(self.fake.ran("stack.sh --scratch up"), [])
        self.assertEqual(len(self.fake.ran(f"docker restart {GS_ID}")), 1)
        for needle in ("df -Pk", "docker stop", "docker compose", ".testlab-trace", "TLS_DIR"):
            self.assertEqual(self.fake.ran(needle), [], needle)
        self.assertEqual(record["snapshot_trace_store"], {"store": "tmpfs", "estimate_bytes": 1234})

    def test_a_scenario_without_a_trace_does_nothing_extra(self):
        env = stack.env_for({"map": "map_01"}, self.cfg)
        record = self.ensure(env=env, estimate=None, restart=False)
        self.assertNotIn("snapshot_trace_store", record)
        self.assertEqual(self.fake.ran("docker stop"), [])

    def test_down_removes_the_override_and_the_trace_files(self):
        stack.down(self.cfg)
        self.assertEqual(self.fake.commands(), [DOWN_COMMAND, REMOVE_COMMAND])


# The teardown of an external stack: stack.sh --wipe down in the scratch copy, then the removal of its env files.
DOWN_COMMAND = f"cd {shlex.quote(COPY)} && ./stack.sh --scratch --wipe down"
_ENV_FILES = [shlex.quote(f"{COPY}/{name}") for name in (".env", ".env.scratch", ".testlab-extra.env")]
REMOVE_COMMAND = (f"rm -f {' '.join(_ENV_FILES)} {shlex.quote(COPY + '/.testlab-trace.override.yml')} "
                  f"{shlex.quote(COPY + '/.testlab-trace/testlab-snapshot-trace.csv')}* && "
                  + " && ".join(f"[ ! -e {path} ]" for path in _ENV_FILES))


class DownExternalTests(ExternalCase):
    def test_down_stops_the_forwards_runs_stack_down_and_removes_the_env_file_and_state(self):
        self.forwards.start(self.cfg, [STATUS_PORT, METRICS_PORT])
        stack_dir = self.cfg.runs_root / "stack"
        stack_dir.mkdir(parents=True, exist_ok=True)
        (stack_dir / "state-external.json").write_text("{}", encoding="utf-8")
        (stack_dir / "state.json").write_text("{}", encoding="utf-8")
        summary = stack.down(self.cfg)
        self.assertEqual(summary, "stack.sh --scratch --wipe down exit=0; scratch env files removed")
        self.assertFalse(self.forwards.held)
        self.assertEqual(self.fake.procs[0].returncode, -9)
        self.assertEqual(self.fake.commands(), [DOWN_COMMAND, REMOVE_COMMAND])
        self.assertFalse((stack_dir / "state-external.json").exists())
        self.assertTrue((stack_dir / "state.json").exists())

    def test_down_wipes_the_scratch_volumes_and_removes_every_scratch_env_file_of_the_copy(self):
        stack.down(self.cfg)
        down, remove = self.fake.commands()
        # --wipe: stack.sh runs `docker compose down -v` for the rpg-mmo-scratch project only, in the copy.
        self.assertIn("./stack.sh --scratch --wipe down", down)
        self.assertTrue(down.startswith(f"cd {shlex.quote(COPY)} && "))
        for name in (".env", ".env.scratch", ".testlab-extra.env"):
            self.assertIn(shlex.quote(f"{COPY}/{name}"), remove)
            self.assertIn(f"[ ! -e {shlex.quote(f'{COPY}/{name}')} ]", remove)
        # Nothing of the teardown touches the checkout's deploy directory.
        self.assertFalse(any(DEPLOY in command for command in self.fake.commands()))

    def test_a_failed_down_keeps_the_state_reports_the_exit_code_and_still_removes_the_env_files(self):
        stack_dir = self.cfg.runs_root / "stack"
        stack_dir.mkdir(parents=True)
        (stack_dir / "state-external.json").write_text("{}", encoding="utf-8")
        self.fake.on("stack.sh --scratch --wipe down", code=1)
        self.assertEqual(stack.down(self.cfg), "stack.sh --scratch --wipe down exit=1; scratch env files removed")
        self.assertTrue((stack_dir / "state-external.json").exists())
        self.assertEqual(self.fake.commands(), [DOWN_COMMAND, REMOVE_COMMAND])

    def test_env_files_that_could_not_be_removed_are_reported_without_the_host(self):
        self.fake.on("rm -f", code=1, stderr=f"{SSH}: rm: cannot remove: Permission denied")
        summary = stack.down(self.cfg)
        self.assertTrue(summary.startswith("stack.sh --scratch --wipe down exit=0; scratch env files NOT removed (exit 1"),
                        summary)
        self.assertNotIn(HOST, summary)

    def test_a_down_that_cannot_run_still_tries_the_removal_and_raises(self):
        self.fake.on("stack.sh --scratch --wipe down", effect=self._raise_timeout)
        with self.assertRaises(stack.StackError) as caught:
            stack.down(self.cfg)
        self.assertIn("could not run on the stack host", str(caught.exception))
        self.assertIn("scratch env files removed", str(caught.exception))
        self.assertEqual(self.fake.ran("rm -f"), [REMOVE_COMMAND])

    @staticmethod
    def _raise_timeout(argv):
        raise subprocess.TimeoutExpired(argv, 600)

    def test_an_unreachable_host_is_a_stack_error_after_the_forwards_were_stopped(self):
        self.forwards.start(self.cfg, [STATUS_PORT])

        def broken(argv, timeout, data):
            raise OSError("no ssh")
        with mock.patch.object(remote, "RUNNER", broken):
            with self.assertRaises(stack.StackError):
                stack.down(self.cfg)
        self.assertFalse(self.forwards.held)

    def test_down_refuses_non_scratch_containers(self):
        with self.assertRaises(stack.StackError):
            stack.down(self.make_cfg(container_prefix="rpg-", gameserver_container="rpg-gameserver"))
        self.assertEqual(self.fake.calls, [])


# ----------------------------------------------------------------------------- wiring: testlab.py, runner.py, hostguard.py

NOW = calendar.timegm((2026, 12, 20, 9, 0, 0))
FORWARD_PORTS = [STATUS_PORT, METRICS_PORT]


def started(seconds_ago: int) -> str:
    """A docker StartedAt value (RFC 3339 UTC, nanoseconds) `seconds_ago` before NOW."""
    return time.strftime("%Y-%m-%dT%H:%M:%S", time.gmtime(NOW - seconds_ago)) + ".123456789Z"


NAME_IDS = {"rpgs-gameserver": GS_ID, "rpgs-gateway": GW_ID}


def inspect_line(name: str, status: str = "running", ago: int = 3600, health: str = "healthy", restarts: int = 0,
                 cid: str | None = None) -> str:
    """One line of the `docker inspect --format '{{json .}}'` stack_uptime runs (one JSON object per container).
    health "none" leaves out State.Health, as Docker 29 does for a container without a healthcheck."""
    state = {"Status": status, "StartedAt": started(ago)}
    if health != "none":
        state["Health"] = {"Status": health}
    return json.dumps({"Id": cid or NAME_IDS[name], "Name": f"/{name}", "State": state, "RestartCount": restarts}) + "\n"


def inspect_output(**kw) -> str:
    """What the remote `date; docker inspect` of both scratch containers prints."""
    return f"{NOW}\n" + inspect_line("rpgs-gameserver", **kw) + inspect_line("rpgs-gateway", **kw)


def container(name: str, **kw) -> dict:
    """A record as runner.stack_uptime returns it."""
    rec = {"name": name, "found": True, "status": "running", "health": "healthy", "restart_count": 0, "uptime_s": 3600.0}
    rec.update(kw)
    return rec


class CliCase(ExternalCase):
    """ExternalCase plus an argparse namespace and a main() runner that captures the output."""

    def ns(self, **kw) -> argparse.Namespace:
        values = dict(config=None, server_repo=None, player=None, project=None, runs_root=str(self.tmp / "runs"))
        values.update(kw)
        return argparse.Namespace(**values)

    def run_main(self, argv: list) -> tuple:
        out, err = io.StringIO(), io.StringIO()
        with contextlib.redirect_stdout(out), contextlib.redirect_stderr(err):
            code = cli.main(["--runs-root", str(self.tmp / "runs")] + argv)
        return code, out.getvalue(), err.getvalue()


class CliConfigTests(CliCase):
    def write_config(self, **data) -> str:
        path = self.tmp / "lab.json"
        path.write_text(json.dumps({"runs_root": str(self.tmp / "runs"), **data}), encoding="utf-8")
        return str(path)

    def test_a_config_file_with_external_mode_takes_its_ssh_target_from_the_command_line(self):
        # The known gap: the file names stack_mode external, the target comes only from the flags.
        cfg = cli._cfg(self.ns(config=self.write_config(stack_mode="external"), stack_ssh=SSH, stack_remote_dir=REMOTE_DIR,
                               stack_ssh_key=KEY, stack_forward="gateway"))
        self.assertTrue(cfg.external)
        self.assertEqual((cfg.stack_ssh, cfg.stack_remote_dir, cfg.stack_ssh_key), (SSH, REMOTE_DIR, KEY))
        self.assertEqual(cfg.gateway_host, "127.0.0.1")
        self.assertEqual(cfg.nakama_host, HOST)

    def test_a_config_file_with_external_mode_takes_its_ssh_target_from_the_environment(self):
        with mock.patch.dict(os.environ, {"TESTLAB_STACK_SSH": SSH, "TESTLAB_STACK_REMOTE_DIR": REMOTE_DIR}):
            cfg = cli._cfg(self.ns(config=self.write_config(stack_mode="external")))
        self.assertEqual((cfg.stack_ssh, cfg.stack_remote_dir), (SSH, REMOTE_DIR))

    def test_the_command_line_wins_over_the_config_file(self):
        other = "other@other.invalid"
        cfg = cli._cfg(self.ns(config=self.write_config(stack_mode="external", stack_ssh=other, stack_remote_dir="/srv/file"),
                               stack_ssh=SSH, stack_remote_dir=REMOTE_DIR))
        self.assertEqual((cfg.stack_ssh, cfg.stack_remote_dir, cfg.stack_public_host), (SSH, REMOTE_DIR, HOST))

    def test_external_mode_with_no_target_anywhere_names_the_flag_and_not_a_value(self):
        with self.assertRaises(ValueError) as caught:
            cli._cfg(self.ns(config=self.write_config(stack_mode="external")))
        self.assertIn("--stack-ssh", str(caught.exception))

    def test_stack_mode_external_from_the_command_line_alone(self):
        cfg = cli._cfg(self.ns(stack_mode="external", stack_ssh=SSH, stack_remote_dir=REMOTE_DIR))
        self.assertTrue(cfg.external)
        self.assertEqual(cfg.as_dict()["stack_ssh"], "<set>")

    def test_a_local_invocation_builds_the_same_config_as_config_load(self):
        args = self.ns(server_mode="docker", native_build=None, stack_mode=None)
        expected = config.load(None, {"runs_root": self.tmp / "runs", "server_mode": "docker"})
        self.assertEqual(cli._cfg(args).as_dict(), expected.as_dict())
        self.assertFalse(cli._cfg(args).external)

    def test_cli_port_overrides_merge_with_the_config_and_the_last_cli_value_wins(self):
        path = self.write_config(stack_mode="external", stack_ports={"REDIS_PORT": 7388, "POSTGRES_PORT": 6442})
        cfg = cli._cfg(self.ns(config=path, stack_ssh=SSH, stack_remote_dir=REMOTE_DIR,
                               stack_port=["REDIS_PORT=7390"], stack_port_sub=["REDIS_PORT=7399", "LOKI_PORT=4110"]))
        self.assertEqual(cfg.stack_ports, {"REDIS_PORT": 7399, "POSTGRES_PORT": 6442, "LOKI_PORT": 4110})
        from_file = cli._cfg(self.ns(config=path, stack_ssh=SSH, stack_remote_dir=REMOTE_DIR))
        self.assertEqual(from_file.stack_ports, {"REDIS_PORT": 7388, "POSTGRES_PORT": 6442})

    def test_bad_cli_ports_are_refused_before_any_ssh_and_do_not_echo_connection_values(self):
        flags = ["--stack-mode", "external", "--stack-ssh", SSH, "--stack-remote-dir", REMOTE_DIR]
        for value in ("UNKNOWN_PORT=7399", "GATEWAY_CONTAINER_PORT=9001", "REDIS_PORT=1023", "REDIS_PORT=65536",
                      "REDIS_PORT=oops", "REDIS_PORT=7399.5", "REDIS_PORT", "REDIS_PORT=", "=7399"):
            with self.subTest(value=value):
                code, _, err = self.run_main(["stack", "status"] + flags + ["--stack-port", value])
                self.assertEqual(code, 3)
                self.assertIn("--stack-port", err)
                self.assertNotIn(HOST, err)
                self.assertEqual(self.fake.calls, [])

    def test_cli_and_config_port_overrides_require_external_mode(self):
        code, _, err = self.run_main(["stack", "status", "--stack-port", "REDIS_PORT=7399"])
        self.assertEqual(code, 3)
        self.assertIn("requires --stack-mode external", err)
        with self.assertRaisesRegex(ValueError, "requires --stack-mode external"):
            cli._cfg(self.ns(config=self.write_config(stack_ports={"REDIS_PORT": 7399})))
        self.assertEqual(self.fake.calls, [])

    def test_an_unknown_stack_mode_is_refused_by_the_parser(self):
        with self.assertRaises(SystemExit), contextlib.redirect_stderr(io.StringIO()):
            cli.main(["stack", "status", "--stack-mode", "remote"])


class CliParserTests(CliCase):
    def parse(self, argv: list) -> dict:
        seen = {}

        def fake(args):
            seen.update(vars(args))
            return 0
        with mock.patch.object(cli, "cmd_stack", fake):
            code = cli.main(argv)
        self.assertEqual(code, 0)
        return seen

    def test_every_stack_flag_works_after_the_subcommand(self):
        seen = self.parse(["stack", "status", "--stack-mode", "external", "--stack-ssh", SSH, "--stack-ssh-key", KEY,
                           "--stack-remote-dir", REMOTE_DIR, "--stack-public-host", IP, "--stack-forward", "gateway,nakama"])
        self.assertEqual((seen["stack_mode"], seen["stack_ssh"], seen["stack_ssh_key"], seen["stack_remote_dir"],
                          seen["stack_public_host"], seen["stack_forward"]),
                         ("external", SSH, KEY, REMOTE_DIR, IP, "gateway,nakama"))

    def test_the_flags_work_before_the_subcommand_too(self):
        seen = self.parse(["--stack-mode", "external", "--stack-ssh", SSH, "stack", "status"])
        self.assertEqual((seen["stack_mode"], seen["stack_ssh"]), ("external", SSH))

    def test_a_flag_after_the_subcommand_does_not_reset_one_before_it(self):
        seen = self.parse(["--stack-ssh", SSH, "stack", "status", "--stack-mode", "external"])
        self.assertEqual((seen["stack_mode"], seen["stack_ssh"]), ("external", SSH))

    def test_repeatable_stack_port_flags_before_and_after_the_subcommand_are_preserved(self):
        seen = self.parse(["--stack-port", "POSTGRES_PORT=6442", "--stack-port", "REDIS_PORT=7390",
                           "stack", "status", "--stack-port", "REDIS_PORT=7399", "--stack-port", "LOKI_PORT=4110"])
        self.assertEqual(seen["stack_port"], ["POSTGRES_PORT=6442", "REDIS_PORT=7390"])
        self.assertEqual(seen["stack_port_sub"], ["REDIS_PORT=7399", "LOKI_PORT=4110"])
        seen = self.parse(["--stack-port", "REDIS_PORT=7399", "stack", "status"])
        self.assertEqual(seen["stack_port"], ["REDIS_PORT=7399"])
        self.assertNotIn("stack_port_sub", seen)

    def test_without_flags_every_stack_value_is_unset(self):
        seen = self.parse(["stack", "status"])
        for name in cli.STACK_ARGS:
            self.assertIsNone(seen[name], name)

    def test_the_flags_exist_on_run_suite_sweep_and_preflight_soak(self):
        for argv, name in ((["run", "S01"], "cmd_run"), (["suite", "smoke"], "cmd_suite"),
                           (["sweep", "S07", "--levels", "0"], "cmd_sweep"), (["preflight-soak"], "cmd_preflight_soak")):
            seen = {}
            with mock.patch.object(cli, name, lambda args, seen=seen: seen.update(vars(args)) or 0):
                self.assertEqual(cli.main(argv + ["--stack-mode", "external", "--stack-ssh", SSH,
                                                   "--stack-port", "REDIS_PORT=7399"]), 0)
            self.assertEqual((seen["stack_mode"], seen["stack_ssh"]), ("external", SSH), argv[0])
            self.assertEqual(seen["stack_port_sub"], ["REDIS_PORT=7399"], argv[0])

    def test_client_host_unmanaged_exists_on_run_suite_and_preflight_soak_only(self):
        for argv, name in ((["run", "S01"], "cmd_run"), (["suite", "smoke"], "cmd_suite"), (["preflight-soak"], "cmd_preflight_soak")):
            seen = {}
            with mock.patch.object(cli, name, lambda args, seen=seen: seen.update(vars(args)) or 0):
                self.assertEqual(cli.main(argv + ["--client-host-unmanaged", "no orca here"]), 0)
            self.assertEqual(seen["client_host_unmanaged"], "no orca here")
        with self.assertRaises(SystemExit), contextlib.redirect_stderr(io.StringIO()):
            cli.main(["sweep", "S07", "--levels", "0", "--client-host-unmanaged", "x"])


class CliLifecycleTests(CliCase):
    def teardown(self, cfg, body, keep_stack=False):
        return cli._with_stack_teardown(cfg, mock.Mock(keep_stack=keep_stack), body)

    def test_an_external_stack_holds_no_wsl_keepalive_and_the_forwards_end_after_the_stack_is_down(self):
        order = []
        self.forwards.start(self.cfg, FORWARD_PORTS)
        with mock.patch.object(stack, "WslKeepAlive") as keepalive, \
                mock.patch.object(stack, "down", side_effect=lambda cfg: order.append("down") or "down ok"):
            def body():
                order.append(("body", stack.KEEPALIVE, self.forwards.held))
                return 0
            self.assertEqual(self.teardown(self.cfg, body), 0)
        keepalive.assert_not_called()
        self.assertEqual(order, [("body", None, True), "down"])
        self.assertFalse(self.forwards.held)
        self.assertIsNone(stack.KEEPALIVE)

    def test_the_forwards_end_with_the_invocation_also_when_the_stack_is_kept(self):
        self.forwards.start(self.cfg, FORWARD_PORTS)
        with mock.patch.object(stack, "down") as down:
            self.assertEqual(self.teardown(self.cfg, lambda: 0, keep_stack=True), 0)
        down.assert_not_called()
        self.assertFalse(self.forwards.held)
        self.assertEqual(self.fake.procs[0].returncode, -9)

    def test_the_forwards_end_when_the_body_raises_and_when_the_stack_cannot_be_stopped(self):
        self.forwards.start(self.cfg, FORWARD_PORTS)
        with mock.patch.object(stack, "down", return_value="ok"):
            with self.assertRaises(KeyError):
                self.teardown(self.cfg, lambda: {}["x"])
        self.assertFalse(self.forwards.held)
        self.forwards.start(self.cfg, FORWARD_PORTS)
        with mock.patch.object(stack, "down", side_effect=stack.StackError("down failed")):
            self.assertEqual(self.teardown(self.cfg, lambda: 0), 3)
        self.assertFalse(self.forwards.held)
        failure = json.loads((self.cfg.runs_root / "stack" / "teardown-failure.json").read_text(encoding="utf-8"))
        self.assertIn("down failed", failure["error"])

    def test_a_local_stack_still_holds_the_wsl_keepalive(self):
        keep = mock.Mock()
        keep.start.return_value = keep
        local = self.make_local()
        with mock.patch.object(stack, "WslKeepAlive", return_value=keep) as cls, \
                mock.patch.object(stack, "down", return_value="ok"):
            self.assertEqual(self.teardown(local, lambda: 0), 0)
        cls.assert_called_once_with(local.wsl_distro)
        keep.stop.assert_called_once()

    def test_run_through_main_passes_the_unmanaged_reason_and_keeps_the_stack_host_out_of_the_output(self):
        seen = {}

        def fake_run(cfg, name, **kw):
            seen.update(kw, external=cfg.external)
            return {"outcome": "PASS", "assertions": [], "run_id": "r"}
        with mock.patch.object(runner, "run", fake_run), mock.patch.object(stack, "down", return_value="down ok"), \
                mock.patch.object(stack, "WslKeepAlive") as keepalive:
            code, out, err = self.run_main(["--stack-mode", "external", "--stack-ssh", SSH, "--stack-remote-dir", REMOTE_DIR,
                                            "run", "S01", "--client-host-unmanaged", "  lab PC has no Orca "])
        self.assertEqual(code, 0, err)
        self.assertEqual((seen["external"], seen["client_host_unmanaged"]), (True, "lab PC has no Orca"))
        keepalive.assert_not_called()
        for secret in (SSH, HOST, KEY):
            self.assertNotIn(secret, out + err)

    def test_run_without_the_flag_passes_no_unmanaged_argument(self):
        seen = {}

        def fake_run(cfg, name, **kw):
            seen.update(kw)
            return {"outcome": "PASS", "assertions": [], "run_id": "r"}
        with mock.patch.object(runner, "run", fake_run), mock.patch.object(stack, "down", return_value="ok"), \
                mock.patch.object(stack, "WslKeepAlive"):
            self.assertEqual(self.run_main(["run", "S01"])[0], 0)
        self.assertNotIn("client_host_unmanaged", seen)

    def test_the_unmanaged_flag_is_a_usage_error_in_local_mode_before_anything_starts(self):
        with mock.patch.object(runner, "run", side_effect=AssertionError("started")), \
                mock.patch.object(stack, "down", side_effect=AssertionError("touched the stack")), \
                mock.patch.object(stack, "WslKeepAlive", side_effect=AssertionError("kept WSL alive")):
            code, _, err = self.run_main(["run", "S01", "--client-host-unmanaged", "no orca"])
            self.assertEqual(code, 3)
            self.assertIn("--stack-mode external", err)
            code, _, err = self.run_main(["--stack-mode", "external", "--stack-ssh", SSH, "--stack-remote-dir", REMOTE_DIR,
                                          "run", "S01", "--client-host-unmanaged", "  "])
            self.assertEqual(code, 3)
            self.assertIn("needs a reason", err)

    def test_stack_up_opens_the_forwards_for_the_command_and_ends_them_with_it(self):
        def fake_ensure(cfg, env, **kw):
            self.forwards.start(cfg, FORWARD_PORTS)
            return {"actions": ["up"]}
        with mock.patch.object(stack, "ensure", side_effect=fake_ensure) as ensure:
            code, out, err = self.run_main(["stack", "up", "--stack-mode", "external", "--stack-ssh", SSH,
                                            "--stack-remote-dir", REMOTE_DIR])
        self.assertEqual(code, 0, err)
        self.assertEqual(ensure.call_args.args[1]["GAMESERVER_PUBLIC_ADDR"], f"{HOST}:{GAME_PORT}")
        self.assertFalse(self.forwards.held)
        self.assertEqual(json.loads(out)["actions"], ["up"])

    def test_stack_status_and_down_work_in_external_mode_and_end_the_forwards(self):
        self.forwards.start(self.cfg, FORWARD_PORTS)
        with mock.patch.object(stack, "preflight", return_value={"conflicts": [], "checks": []}), \
                mock.patch.object(stack, "health", return_value={"ok": True}):
            code, out, _ = self.run_main(["stack", "status", "--stack-mode", "external", "--stack-ssh", SSH,
                                          "--stack-remote-dir", REMOTE_DIR])
        self.assertEqual(code, 0)
        self.assertTrue(json.loads(out)["health"]["ok"])
        self.assertFalse(self.forwards.held)
        with mock.patch.object(stack, "down", return_value="stack.sh --scratch down exit=0") as down:
            code, out, _ = self.run_main(["stack", "down", "--stack-mode", "external", "--stack-ssh", SSH,
                                          "--stack-remote-dir", REMOTE_DIR])
        self.assertEqual(code, 0)
        self.assertTrue(down.call_args.args[0].external)


class PreflightSoakCliTests(CliCase):
    RESULT = {"ok": True, "failed": [], "not_applicable": ["P3"], "samples": 3, "sample_s": 2.0,
              "rows": [{"id": "P1", "status": "PASS", "host": "client", "detail": "quiet"},
                       {"id": "P3", "status": "NOT_APPLICABLE", "host": "client", "reason": "lab PC has no Orca",
                        "detail": "not applicable: attested"},
                       {"id": "P6", "status": "PASS", "host": "server", "detail": "stack up", "note": "n"}]}

    def call(self, argv: list):
        seen = {}

        def fake(**kw):
            seen.update(kw)
            return self.RESULT
        with mock.patch.object(hostguard, "preflight", fake):
            code, out, err = self.run_main(["preflight-soak", "--sample-s", "1"] + argv)
        return seen, code, out, err

    def test_external_mode_passes_the_stack_reader_and_the_attestation_and_prints_the_host_per_row(self):
        self.fake.on("docker inspect", stdout=inspect_output())
        seen, code, out, err = self.call(["--stack-mode", "external", "--stack-ssh", SSH, "--stack-ssh-key", KEY,
                                          "--stack-remote-dir", REMOTE_DIR, "--client-host-unmanaged", "lab PC has no Orca"])
        self.assertEqual(code, 0, err)
        self.assertEqual((seen["stack_mode"], seen["client_host_unmanaged"]), ("external", "lab PC has no Orca"))
        self.assertEqual([r["name"] for r in seen["stack_uptime"]()], ["rpgs-gameserver", "rpgs-gateway"])
        self.assertIn("P1 PASS [client]: quiet", out)
        self.assertIn("P3 NOT_APPLICABLE [client]: not applicable: attested", out)
        self.assertIn("P6 PASS [server]: stack up [n]", out)
        self.assertIn("preflight-soak: OK; not applicable: P3", out)
        for secret in (SSH, HOST, KEY):
            self.assertNotIn(secret, out + err)

    def test_local_mode_calls_preflight_exactly_as_before_and_prints_the_client_host(self):
        seen, code, out, _ = self.call([])
        self.assertEqual(code, 0)
        for key in ("stack_mode", "stack_uptime", "client_host_unmanaged"):
            self.assertNotIn(key, seen)
        self.assertIn("P1 PASS [client]: quiet", out)

    def test_the_unmanaged_flag_is_refused_in_local_mode_without_sampling(self):
        with mock.patch.object(hostguard, "preflight", side_effect=AssertionError("sampled")):
            code, _, err = self.run_main(["preflight-soak", "--client-host-unmanaged", "no orca"])
        self.assertEqual(code, 3)
        self.assertIn("--stack-mode external", err)

    def test_a_failed_row_exits_2(self):
        failed = {**self.RESULT, "ok": False, "failed": ["P6"], "not_applicable": []}
        with mock.patch.object(hostguard, "preflight", return_value=failed):
            code, out, _ = self.run_main(["preflight-soak"])
        self.assertEqual(code, 2)
        self.assertIn("FAILED P6", out)


class StackUptimeTests(ExternalCase):
    def test_both_scratch_containers_are_resolved_and_read_with_one_docker_inspect_on_the_stack_host(self):
        self.fake.on("docker inspect", stdout=inspect_output(ago=3600))
        records = runner.stack_uptime(self.cfg)
        self.assertEqual([r["name"] for r in records], ["rpgs-gameserver", "rpgs-gateway"])
        self.assertTrue(all(r["found"] and r["status"] == "running" and r["health"] == "healthy" for r in records))
        self.assertEqual([r["uptime_s"] for r in records], [3600.0, 3600.0])
        self.assertEqual(self.fake.commands()[:2], [lookup("gameserver-dotnet"), lookup("gateway")])
        (inspect,) = self.fake.ran("docker inspect")
        self.assertIn("--format '{{json .}}'", inspect)
        self.assertNotIn(".State.Health", inspect)
        self.assertIn(f"{GS_ID} {GW_ID} 2>/dev/null", inspect)
        self.assertNotIn("rpgs-", inspect)
        self.assertTrue(all(call[1][0] == "ssh" for call in self.fake.calls))

    def test_a_missing_container_is_a_record_with_found_false(self):
        self.fake.on("docker inspect", stdout=f"{NOW}\n" + inspect_line("rpgs-gameserver"))
        records = runner.stack_uptime(self.cfg)
        self.assertTrue(records[0]["found"])
        self.assertEqual(records[1], {"name": "rpgs-gateway", "found": False, "status": None, "health": None,
                                      "restart_count": None, "uptime_s": None})
        # A service without any container is not inspected at all; its record is named after the configured name.
        self.fake.calls.clear()
        self.fake.on(service_needle("gateway"), stdout="")
        records = runner.stack_uptime(self.cfg)
        self.assertTrue(records[0]["found"])
        self.assertEqual((records[1]["name"], records[1]["found"]), ("rpgs-gateway", False))
        self.assertNotIn(GW_ID, self.fake.ran("docker inspect")[0])
        # No container at all: no docker inspect, both records found false.
        self.fake.calls.clear()
        self.fake.on(service_needle("gameserver-dotnet"), stdout="")
        self.assertEqual([r["found"] for r in runner.stack_uptime(self.cfg)], [False, False])
        self.assertEqual(self.fake.ran("docker inspect"), [])

    def test_an_ambiguous_or_unlistable_service_gives_none_without_an_inspect(self):
        for out, code in ((GW_ID + "\n" + "d4" * 32 + "\n", 0), ("", 1)):
            self.fake.calls.clear()
            self.fake.on(service_needle("gateway"), stdout=out, code=code)
            self.assertIsNone(runner.stack_uptime(self.cfg))
            self.assertEqual(self.fake.ran("docker inspect"), [])

    def test_state_health_and_restart_count_are_parsed(self):
        self.fake.on("docker inspect", stdout=f"{NOW}\n" + inspect_line("rpgs-gameserver", status="restarting", ago=5,
                                                                          health="none", restarts=7)
                     + inspect_line("rpgs-gateway", health="unhealthy"))
        gameserver, gateway = runner.stack_uptime(self.cfg)
        self.assertEqual((gameserver["status"], gameserver["restart_count"], gameserver["uptime_s"]), ("restarting", 7, 5.0))
        self.assertEqual(gateway["health"], "unhealthy")
        # Docker 29 leaves State.Health out for a container without a healthcheck (G3 attempt 4, 2026-12-21: the old
        # Go template failed on it and P6 read both containers as missing); the record says "none".
        self.assertEqual(gameserver["health"], "none")
        self.assertTrue(gameserver["found"])

    def test_malformed_inspect_lines_are_skipped_not_fatal(self):
        bad = ("not json\n" + json.dumps([1, 2]) + "\n" + json.dumps({"Id": ["x"], "State": {}}) + "\n"
               + json.dumps({"Id": {"a": 1}, "State": {}}) + "\n" + json.dumps({"Id": GW_ID, "State": "running"}) + "\n")
        self.fake.on("docker inspect", stdout=f"{NOW}\n" + bad + inspect_line("rpgs-gameserver"))
        gameserver, gateway = runner.stack_uptime(self.cfg)
        self.assertTrue(gameserver["found"])
        self.assertFalse(gateway["found"])

    def test_an_unreachable_host_or_unreadable_clock_gives_none(self):
        def broken(argv, timeout, data):
            raise OSError("no ssh")
        with mock.patch.object(remote, "RUNNER", broken):
            self.assertIsNone(runner.stack_uptime(self.cfg))
        self.fake.on("docker inspect", stdout="not a number\n")
        self.assertIsNone(runner.stack_uptime(self.cfg))
        self.fake.on("docker inspect", code=255, stderr=f"ssh: could not resolve hostname {HOST}")
        self.assertIsNone(runner.stack_uptime(self.cfg))

    def test_an_unset_start_time_has_no_uptime(self):
        self.assertIsNone(runner._parse_docker_time("0001-01-01T00:00:00Z"))
        self.assertIsNone(runner._parse_docker_time("garbage"))
        self.assertEqual(runner._parse_docker_time("2026-12-20T08:00:00.5Z"), NOW - 3600)

    def test_a_configured_name_is_never_a_target_only_the_label_of_a_missing_container(self):
        # A misconfigured prefix cannot widen anything: the targets are the scratch project's compose services.
        self.fake.on("docker inspect", stdout=inspect_output())
        cfg = self.make_cfg(container_prefix="rpg-", gameserver_container="rpg-gameserver")
        records = runner.stack_uptime(cfg)
        self.assertEqual([r["name"] for r in records], ["rpgs-gameserver", "rpgs-gateway"])    # docker's .Name
        for command in self.fake.commands():
            self.assertNotIn("rpg-gameserver", command)
            self.assertNotIn("rpg-gateway", command)


class HostPreflightTests(ExternalCase):
    """hostguard.preflight with every input injected; no PowerShell, no Orca, no SSH."""
    PS_OK = {"result": {"worktrees": []}}
    WORKERS_OK = {"result": {"workers": []}}
    UNAVAILABLE = {"ok": False, "error": "orca CLI unavailable"}
    BUSY = {"result": {"worktrees": [{"repo": "repo", "displayName": "agent", "path": "C:/Agent/Tree/", "worktreeId": "id-1",
                                      "liveTerminalCount": 1, "terminalVerdict": "live",
                                      "agents": [{"state": "working", "agentType": "codex", "prompt": "p"}]}]}}

    def pf(self, records=None, mode="external", ps=None, workers=None, unmanaged=None, wsl=3600.0, **kw):
        args = dict(sampler=lambda _: [{"first": True, "ad_cpu": 0.0, "cpu": 10.0, "groups": {"build": 0.0, "av": 0.0}}],
                    processes=lambda: [], orca_ps=lambda: ps or self.PS_OK, orca_workers=lambda: workers or self.WORKERS_OK,
                    wsl_uptime=lambda: wsl, paths=hostguard.AnyDeskPaths(None, None), announced="test", include_p7=False,
                    stack_mode=mode, client_host_unmanaged=unmanaged)
        if mode == "external":
            args["stack_uptime"] = lambda: records
        args.update(kw)
        return hostguard.preflight(**args)

    @staticmethod
    def row(result: dict, pid: str) -> dict:
        return next(r for r in result["rows"] if r["id"] == pid)

    @staticmethod
    def both(**kw) -> list:
        return [container("rpgs-gameserver", **kw), container("rpgs-gateway", **kw)]

    def test_p6_reads_the_remote_stack_and_every_row_names_its_host(self):
        result = self.pf(self.both(), wsl=None)
        self.assertTrue(result["ok"], result["failed"])
        p6 = self.row(result, "P6")
        self.assertEqual((p6["status"], p6["host"]), ("PASS", "server"))
        self.assertIn("remote scratch stack running", p6["detail"])
        self.assertEqual([c["name"] for c in p6["measured"]["containers"]], ["rpgs-gameserver", "rpgs-gateway"])
        self.assertEqual({r["id"]: r["host"] for r in result["rows"]},
                         {"P1": "client", "P2": "client", "P3": "client", "P4": "client", "P5": "client", "P6": "server"})
        self.assertEqual((result["stack_mode"], result["not_applicable"]), ("external", []))

    def test_p6_does_not_ask_for_the_wsl_uptime_in_external_mode(self):
        def forbidden():
            raise AssertionError("WSL uptime read for an external stack")
        self.assertTrue(self.pf(self.both(), wsl_uptime=forbidden)["ok"])

    def test_p6_fails_for_a_stopped_restarting_unhealthy_young_or_missing_container(self):
        cases = {
            "stopped": ([container("rpgs-gameserver", status="exited"), container("rpgs-gateway")], "rpgs-gameserver is exited"),
            "restarting": ([container("rpgs-gameserver"), container("rpgs-gateway", status="restarting")], "restarting"),
            "unhealthy": ([container("rpgs-gameserver", health="unhealthy"), container("rpgs-gateway")], "unhealthy"),
            "too young": ([container("rpgs-gameserver", uptime_s=599.0), container("rpgs-gateway")], "want >= 600 s"),
            "no start time": ([container("rpgs-gameserver", uptime_s=None), container("rpgs-gateway")], "up unknown"),
            "missing": ([container("rpgs-gameserver"), {"name": "rpgs-gateway", "found": False}], "remote scratch stack not up"),
            "nothing read": (None, "remote scratch stack not up"),
            "empty": ([], "remote scratch stack not up"),
        }
        for label, (records, expect) in cases.items():
            result = self.pf(records)
            p6 = self.row(result, "P6")
            self.assertEqual((p6["status"], result["ok"], result["failed"]), ("FAIL", False, ["P6"]), label)
            self.assertIn(expect, p6["detail"], label)

    def test_p6_accepts_a_container_without_a_healthcheck_and_exactly_the_minimum_uptime(self):
        records = [container("rpgs-gameserver", health="none", uptime_s=600.0), container("rpgs-gateway", health="none")]
        self.assertTrue(self.pf(records)["ok"])

    def test_the_container_state_is_read_once_per_preflight(self):
        calls = []
        self.assertTrue(self.pf(stack_uptime=lambda: calls.append(1) or self.both())["ok"])
        self.assertEqual(len(calls), 1)

    def test_an_external_preflight_needs_the_stack_reader(self):
        with self.assertRaises(ValueError):
            self.pf(mode="external", stack_uptime=None)

    def test_an_unknown_stack_mode_is_refused(self):
        with self.assertRaises(ValueError):
            self.pf(mode="remote")

    def test_p3_runs_as_before_when_the_orca_inventory_exists_even_with_the_attestation(self):
        passing = self.row(self.pf(self.both(), unmanaged="no orca here"), "P3")
        self.assertEqual(passing["status"], "PASS")
        self.assertNotIn("attested", passing)
        blocked = self.pf(self.both(), ps=self.BUSY, unmanaged="no orca here")
        self.assertEqual(self.row(blocked, "P3")["status"], "FAIL")
        self.assertFalse(blocked["ok"])

    def test_a_missing_orca_inventory_stays_a_fail_without_the_attestation(self):
        result = self.pf(self.both(), ps=self.UNAVAILABLE, workers=self.UNAVAILABLE)
        self.assertEqual(self.row(result, "P3")["status"], "FAIL")
        self.assertEqual((result["ok"], result["failed"], result["not_applicable"]), (False, ["P3"], []))

    def test_the_attestation_records_p3_as_not_applicable_never_pass(self):
        result = self.pf(self.both(), ps=self.UNAVAILABLE, workers=self.UNAVAILABLE, unmanaged="lab PC has no Orca")
        p3 = self.row(result, "P3")
        self.assertEqual(p3["status"], "NOT_APPLICABLE")
        self.assertTrue(p3["attested"])
        self.assertEqual(p3["reason"], "lab PC has no Orca")
        self.assertIn("lab PC has no Orca", p3["detail"])
        self.assertIn("orca", p3["unavailable_detail"].lower())
        self.assertEqual((result["ok"], result["failed"], result["not_applicable"]), (True, [], ["P3"]))
        hostguard.enforce(result)

    def test_the_attestation_covers_a_workers_list_that_is_missing_while_worktree_ps_is_there(self):
        result = self.pf(self.both(), workers=self.UNAVAILABLE, unmanaged="lab PC has no Orca")
        self.assertEqual(self.row(result, "P3")["status"], "NOT_APPLICABLE")

    def test_the_attestation_never_hides_another_failed_row(self):
        result = self.pf(None, ps=self.UNAVAILABLE, workers=self.UNAVAILABLE, unmanaged="lab PC has no Orca")
        self.assertEqual((result["ok"], result["failed"], result["not_applicable"]), (False, ["P6"], ["P3"]))
        with self.assertRaisesRegex(RuntimeError, "host preflight failed: P6"):
            hostguard.enforce(result)

    def test_the_attestation_is_refused_in_local_mode_and_without_a_reason(self):
        with self.assertRaisesRegex(ValueError, "--stack-mode external"):
            self.pf(mode="local", unmanaged="no orca")
        for reason in ("", "   "):
            with self.assertRaisesRegex(ValueError, "needs a reason"):
                self.pf(self.both(), unmanaged=reason)

    def test_local_mode_keeps_p3_and_p6_and_only_gains_the_client_host_on_every_row(self):
        local = self.pf(mode="local", wsl=3600.0)
        self.assertTrue(local["ok"])
        self.assertEqual({r["host"] for r in local["rows"]}, {"client"})
        self.assertEqual(self.row(local, "P6")["measured"], {"uptime_s": 3600.0})
        self.assertIn("WSL uptime >= 600 s", self.row(local, "P6")["detail"])
        self.assertEqual((local["stack_mode"], local["not_applicable"]), ("local", []))
        cold = self.pf(mode="local", wsl=0.0)
        self.assertEqual((cold["failed"], self.row(cold, "P6")["status"]), (["P6"], "FAIL"))
        unavailable = self.pf(mode="local", ps=self.UNAVAILABLE, workers=self.UNAVAILABLE)
        self.assertEqual((unavailable["failed"], self.row(unavailable, "P3")["status"]), (["P3"], "FAIL"))

    def test_p7_is_unchanged_and_a_client_row(self):
        result = self.pf(self.both(), include_p7=True, announced=None)
        self.assertEqual((self.row(result, "P7")["status"], self.row(result, "P7")["host"]), ("FAIL", "client"))

    def test_format_row_shows_status_host_detail_and_note(self):
        self.assertEqual(hostguard.format_row({"id": "P6", "status": "PASS", "host": "server", "detail": "up", "note": "n"}),
                         "P6 PASS [server]: up [n]")
        self.assertEqual(hostguard.format_row({"id": "P1", "status": "FAIL", "detail": "x"}), "P1 FAIL [client]: x")

    def test_a_not_applicable_p3_is_not_read_as_pass_by_the_analysis_helpers(self):
        result = self.pf(self.both(), ps=self.UNAVAILABLE, workers=self.UNAVAILABLE, unmanaged="lab PC has no Orca")
        self.assertEqual(hostguard.g3_baseline(result)["max_pct"], 0.0)       # P2 only; P3 does not matter
        meta = {"host_guard": {"preflight": {"ok": True, "failed": [], "not_applicable": ["P3"],
                                             "attestations": [{"id": "P3", "reason": "lab PC has no Orca", "attested": True}]}}}
        quals = analyze.qualifications([], meta)
        self.assertEqual([q["id"] for q in quals], ["P3"])
        self.assertIn("NOT_APPLICABLE", quals[0]["text"])
        self.assertIn("not a PASS", quals[0]["text"])
        self.assertEqual(analyze.qualifications([], {"host_guard": {"preflight": {"ok": True, "failed": []}}}), [])
        self.assertEqual(analyze.qualifications([], None), [])


class FakeProcSampler:
    """No PowerShell in the runner tests: the process sampler is covered by its own tests."""
    interval_s, top_n = 1.0, 5

    def __init__(self, out_dir):
        pass

    def start(self):
        pass

    def stop(self):
        return {}


class RunnerExternalTests(ExternalCase):
    """runner.run of an external stack against the fully patched runner of test_lab (players, probe, guard)."""

    def start(self, d: str):
        helper = helpers.CleanupTests("test_a_join_timeout_stops_players_and_is_never_pass")
        self.addCleanup(helper.doCleanups)
        base, _ = helper._patched_run(d, clients.ClientError("timeout waiting for all clients"))
        paths = dict(workspace=Path(d), runs_root=base.runs_root, player_exe=base.player_exe,
                     server_repo=base.server_repo, client_project=base.client_project)
        external = config.LabConfig(**paths, stack_mode="external", stack_ssh=SSH, stack_ssh_key=KEY, stack_remote_dir=REMOTE_DIR)
        return external, config.LabConfig(**paths)

    @staticmethod
    def run_dir(cfg) -> Path:
        (run_dir,) = list((cfg.runs_root / "runs").iterdir())
        return run_dir

    def test_the_run_record_names_the_stack_host_and_where_each_kind_of_evidence_comes_from(self):
        checks = [{"id": "docker", "ok": True, "host": "server", "detail": "docker reachable on the stack host"},
                  {"id": "forward-9501", "ok": True, "host": "client", "detail": "local forward port 9501 free"}]
        self.fake.on("rev-parse HEAD", stdout=SHA + "\n")
        self.fake.on("rev-parse --abbrev-ref", stdout="feat/x\n")
        self.fake.on("status --porcelain", stdout=" M file\n")
        with tempfile.TemporaryDirectory() as d:
            cfg, _ = self.start(d)
            with mock.patch.object(stack, "preflight", return_value={"conflicts": [], "checks": checks}):
                result = runner.run(cfg, "S01", quiet=True)
            run_dir = self.run_dir(cfg)
            meta = json.loads((run_dir / "run.json").read_text(encoding="utf-8"))
            texts = {path.name: path.read_text(encoding="utf-8", errors="replace") for path in run_dir.rglob("*")
                     if path.is_file() and path.suffix in (".json", ".md", ".log", ".txt")}
        self.assertEqual(meta["stack_host"], remote.describe(cfg))
        self.assertEqual(meta["stack_host"]["mode"], "external")
        att = meta["attribution"]
        self.assertEqual((att["mode"], att["host_guard"], att["host_load"], att["players"]), ("external", "client", "client", "client"))
        for key in ("server_stats", "server_status", "server_metrics", "redis", "snapshot_trace"):
            self.assertEqual(att[key], "server", key)
        self.assertEqual(att["host_preflight"]["P6"], "server")
        self.assertEqual(meta["wsl_keepalive"], {"held": False, "error": None, "not_applicable": "external stack"})
        self.assertEqual(meta["config"]["stack_ssh"], "<set>")
        # the server checkout of the record is the one on the stack host, not this PC's server_repo
        self.assertEqual(meta["repos"]["server"], {"path": REMOTE_DIR, "host": "server", "head": SHA, "branch": "feat/x",
                                                   "dirty": True})
        self.assertEqual(meta["provenance"]["server"]["sha"], SHA)
        log = texts["orchestrator.log"]
        self.assertIn("stack preflight docker ok [server]: docker reachable on the stack host", log)
        self.assertIn("stack preflight forward-9501 ok [client]", log)
        self.assertNotIn("WSL keep-alive is NOT held", log)
        self.assertIn("| stack host |", texts["report.md"])
        self.assertIn("Server runtime: docker (scratch container on the stack host", texts["report.md"])
        results = json.loads(texts["results.json"])
        self.assertEqual(results["stack_host"]["mode"], "external")
        self.assertEqual(results["attribution"]["server_stats"], "server")
        for name, text in texts.items():
            for secret in (SSH, HOST, KEY, IP):
                self.assertNotIn(secret, text, f"{secret!r} leaked into {name}")
        self.assertIn(result["outcome"], ("INCONCLUSIVE", "FAIL"))

    def test_a_traced_run_reads_status_around_the_fetch_and_records_the_counters_read_after_it(self):
        order = []
        status = {"ok": True, "current_tick": 9, "snapshot_trace_rows_written": 900, "snapshot_trace_rows_dropped": 3,
                  "snapshot_delivery_rows_written": -1, "snapshot_delivery_rows_dropped": -1}

        def fake_status(cfg_):
            order.append("status")
            return status

        def fake_fetch(cfg_, dest, container_path=None):
            order.append("fetch")
            return {"store": "tmpfs", "container_path": container_path, "copied": True, "path": str(dest), "bytes": 1,
                    "error": None, "files": {}, "missing": []}
        with tempfile.TemporaryDirectory() as d:
            cfg, _ = self.start(d)
            with mock.patch.object(stack, "read_status", fake_status), \
                    mock.patch.object(stack, "compose_forwards", return_value=True), \
                    mock.patch.object(stack, "fetch_snapshot_trace", fake_fetch):
                runner.run(cfg, "S01", quiet=True, overrides={"snapshot_trace": True})
            meta = json.loads((self.run_dir(cfg) / "run.json").read_text(encoding="utf-8"))
        # The counters are read twice in the quiet phase before the copy (equal: quiet at the first poll) and once
        # after it; the ones after it are the recorded final status.
        self.assertEqual(order, ["status", "status", "fetch", "status"])
        self.assertEqual((meta["snapshot_trace"]["quiet"], meta["snapshot_trace"]["stable"]), (True, True))
        self.assertEqual(meta["snapshot_trace"]["final_status"],
                         {"snapshot_trace_rows_written": 900, "snapshot_trace_rows_dropped": 3,
                          "snapshot_delivery_rows_written": -1, "snapshot_delivery_rows_dropped": -1})
        block = meta["provenance"]["snapshot_trace"]
        self.assertEqual(block["source"], provenance.TRACE_COUNTER_SOURCE_FINAL)
        self.assertEqual((block["rows_written"]["snapshot_trace"], block["rows_dropped"]["snapshot_trace"]), (900, 3))

    def test_the_recorded_final_counters_are_the_ones_read_after_the_copy(self):
        fetched = []

        def fake_status(cfg_):
            # 900 rows before the copy, 950 after it (the writer flushed during the copy)
            return {"snapshot_trace_rows_written": 950 if fetched else 900, "snapshot_trace_rows_dropped": 0}

        def fake_fetch(cfg_, dest, container_path=None):
            fetched.append(dest)
            return {"store": "tmpfs", "container_path": container_path, "copied": True, "path": str(dest), "bytes": 1,
                    "error": None, "files": {}, "missing": []}
        with tempfile.TemporaryDirectory() as d:
            cfg, _ = self.start(d)
            with mock.patch.object(stack, "read_status", fake_status), \
                    mock.patch.object(stack, "compose_forwards", return_value=True), \
                    mock.patch.object(stack, "fetch_snapshot_trace", fake_fetch):
                runner.run(cfg, "S01", quiet=True, overrides={"snapshot_trace": True})
            meta = json.loads((self.run_dir(cfg) / "run.json").read_text(encoding="utf-8"))
        # attempt 1: before 900, after 950 (not stable); attempt 2: before 950, after 950 (stable)
        self.assertEqual(len(fetched), 2)
        self.assertEqual(meta["snapshot_trace"]["fetch_attempts"], 2)
        self.assertTrue(meta["snapshot_trace"]["stable"])
        self.assertEqual(meta["snapshot_trace"]["final_status"]["snapshot_trace_rows_written"], 950)
        self.assertEqual(meta["provenance"]["snapshot_trace"]["rows_written"]["snapshot_trace"], 950)
        self.assertEqual(meta["provenance"]["snapshot_trace"]["source"], provenance.TRACE_COUNTER_SOURCE_FINAL)

    def test_a_failing_status_read_does_not_stop_the_fetch_and_leaves_the_last_sample_to_provenance(self):
        def broken(cfg_):
            raise OSError("no ssh")
        with tempfile.TemporaryDirectory() as d:
            cfg, _ = self.start(d)
            with mock.patch.object(stack, "read_status", broken), \
                    mock.patch.object(stack, "compose_forwards", return_value=True), \
                    mock.patch.object(stack, "fetch_snapshot_trace",
                                      return_value={"store": "tmpfs", "copied": True, "files": {}, "missing": []}) as fetch:
                runner.run(cfg, "S01", quiet=True, overrides={"snapshot_trace": True})
            meta = json.loads((self.run_dir(cfg) / "run.json").read_text(encoding="utf-8"))
        fetch.assert_called_once()
        self.assertNotIn("final_status", meta["snapshot_trace"])
        self.assertEqual(meta["provenance"]["snapshot_trace"]["source"], provenance.TRACE_COUNTER_SOURCE)

    def test_a_local_run_record_says_local_and_keeps_the_wsl_keepalive_wording(self):
        with tempfile.TemporaryDirectory() as d:
            _, local = self.start(d)
            runner.run(local, "S01", quiet=True)
            run_dir = self.run_dir(local)
            meta = json.loads((run_dir / "run.json").read_text(encoding="utf-8"))
            report_md = (run_dir / "report.md").read_text(encoding="utf-8")
        self.assertEqual(meta["stack_host"]["mode"], "local")
        self.assertEqual(meta["attribution"]["server_stats"], "client")
        self.assertEqual(meta["wsl_keepalive"], {"held": False, "error": "not started"})
        self.assertIn("Server runtime: docker (scratch container; its clock is the WSL VM's).", report_md)
        self.assertNotIn("| stack host |", report_md)

    def test_the_run_record_keeps_stack_port_overrides_as_numbers(self):
        with tempfile.TemporaryDirectory() as d:
            cfg, _ = self.start(d)
            cfg.apply({"stack_ports": {"REDIS_PORT": 7399}})
            runner.run(cfg, "S01", quiet=True)
            meta = json.loads((self.run_dir(cfg) / "run.json").read_text(encoding="utf-8"))
        self.assertEqual(meta["config"]["stack_ports"], {"REDIS_PORT": 7399})
        self.assertIs(type(meta["config"]["stack_ports"]["REDIS_PORT"]), int)

    def test_a_clean_host_run_passes_the_stack_reader_and_the_attestation_to_the_preflight(self):
        self.fake.on("docker inspect", stdout=inspect_output())
        seen = {}
        row_p3 = {"id": "P3", "status": "NOT_APPLICABLE", "host": "client", "attested": True, "reason": "lab PC has no Orca",
                  "detail": "not applicable: attested", "measured": {}}
        row_p6 = {"id": "P6", "status": "PASS", "host": "server", "detail": "stack up", "measured": {}}
        pf = {"ok": True, "failed": [], "not_applicable": ["P3"], "rows": [row_p3, row_p6], "anydesk_pids": []}

        def fake_preflight(**kw):
            seen.update(kw)
            return pf
        with tempfile.TemporaryDirectory() as d:
            cfg, _ = self.start(d)
            with mock.patch.object(runner.hostguard, "preflight", fake_preflight), \
                    mock.patch.object(runner.hostguard, "ProcSampler", FakeProcSampler):
                runner.run(cfg, "S01", quiet=True, require_clean_host=True, client_host_unmanaged="lab PC has no Orca")
            run_dir = self.run_dir(cfg)
            meta = json.loads((run_dir / "run.json").read_text(encoding="utf-8"))
            report_md = (run_dir / "report.md").read_text(encoding="utf-8")
            log = (run_dir / "orchestrator.log").read_text(encoding="utf-8")
            stored = json.loads((run_dir / "host" / "preflight.json").read_text(encoding="utf-8"))
        self.assertEqual((seen["stack_mode"], seen["client_host_unmanaged"]), ("external", "lab PC has no Orca"))
        self.assertEqual([r["name"] for r in seen["stack_uptime"]()], ["rpgs-gameserver", "rpgs-gateway"])
        self.assertEqual(meta["host_guard"]["preflight"]["not_applicable"], ["P3"])
        self.assertEqual(meta["host_guard"]["preflight"]["attestations"],
                         [{"id": "P3", "reason": "lab PC has no Orca", "attested": True}])
        self.assertIn("host preflight P3 NOT_APPLICABLE [client]: not applicable: attested", log)
        self.assertIn("host preflight P6 PASS [server]: stack up", log)
        self.assertIn("NOT_APPLICABLE, attested by the operator and not measured: lab PC has no Orca", report_md)
        self.assertIn("host: host preflight P3 is NOT_APPLICABLE", report_md)
        self.assertEqual(stored["not_applicable"], ["P3"])

    def test_a_local_clean_host_run_calls_the_preflight_without_external_arguments(self):
        seen = {}

        def fake_preflight(**kw):
            seen.update(kw)
            return {"ok": True, "failed": [], "rows": [], "anydesk_pids": []}
        with tempfile.TemporaryDirectory() as d:
            _, local = self.start(d)
            with mock.patch.object(runner.hostguard, "preflight", fake_preflight), \
                    mock.patch.object(runner.hostguard, "ProcSampler", FakeProcSampler):
                runner.run(local, "S01", quiet=True, require_clean_host=True)
        for key in ("stack_mode", "stack_uptime", "client_host_unmanaged"):
            self.assertNotIn(key, seen)

    def test_an_unreadable_remote_checkout_is_unknown_not_a_failed_run(self):
        def broken(argv, timeout, data):
            raise OSError("no ssh")
        with mock.patch.object(remote, "RUNNER", broken):
            self.assertEqual(runner._server_repo(self.cfg), {"path": REMOTE_DIR, "host": "server", "head": None,
                                                             "branch": None, "dirty": False})

    def test_the_server_repo_of_a_local_run_is_the_local_checkout(self):
        local = self.make_local()
        with mock.patch.object(runner, "_git", return_value="x"):
            self.assertEqual(runner._server_repo(local), {"path": str(local.server_repo), "head": "x", "branch": "x", "dirty": True})
        self.assertEqual(self.fake.calls, [])

    def test_attribution_of_a_local_stack_is_all_client(self):
        att = runner.attribution(self.make_local())
        self.assertEqual({att[k] for k in ("server_stats", "server_status", "server_metrics", "redis", "snapshot_trace")}, {"client"})
        self.assertEqual(att["host_preflight"]["P6"], "client")


class AnalysisRedactionTests(unittest.TestCase):
    """The analysis writes no stack host or address into results.json / report.md (external), and keeps local output."""

    ADDR = "203.0.113.7:9300"

    def build(self, mode: str, addrs: list) -> Path:
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        run = Path(tmp.name) / "run"
        run.mkdir()
        util.write_json(run / "run.json", {"run_id": "r1", "stack_host": {"mode": mode}})
        util.write_json(run / "scenario.json", {
            "id": "S01", "version": 1, "title": "t", "clients": len(addrs), "duration_s": 10,
            "assertions": [{"id": "one_server", "check": "same_game_server", "title": "same server"}]})
        for i, addr in enumerate(addrs):
            d = run / f"client-{i}"
            d.mkdir()
            (d / "player.log").write_text(f"[GatewayClient] dial gateway {addr.split(':')[0]}:9000\n"
                                          f"[GatewayClient] assigned to {addr}\n", encoding="utf-8")
        return run

    def one_server(self, results) -> dict:
        return next(r for r in results if r["id"] == "one_server")

    def test_an_external_run_passes_with_the_address_redacted_everywhere_it_is_written(self):
        from lab import report
        run = self.build("external", [self.ADDR] * 3)
        ev = analyze.load_evidence(run)
        results = analyze.evaluate(ev)
        one = self.one_server(results)
        self.assertEqual(one["status"], "PASS")
        self.assertEqual(one["measured"], ["<stack host>:9300"])
        self.assertEqual(one["detail"]["by_client"], {0: "<stack host>:9300", 1: "<stack host>:9300", 2: "<stack host>:9300"})
        report.write(run, ev, results, analyze.overall(results), None, out_dir=run / "out")
        for name in ("results.json", "report.md"):
            text = (run / "out" / name).read_text(encoding="utf-8")
            self.assertNotIn("203.0.113.7", text, name)
        self.assertNotIn("203.0.113.7", json.dumps(results, default=str))
        # no redact callable was passed (an offline `analyze <run_dir>`), and run.json holds no address
        self.assertNotIn("203.0.113", (run / "run.json").read_text(encoding="utf-8"))
        # the raw player log is evidence and keeps the address
        self.assertIn("203.0.113.7", (run / "client-0" / "player.log").read_text(encoding="utf-8"))

    def test_the_comparison_runs_on_the_raw_values(self):
        run = self.build("external", ["203.0.113.7:9300", "203.0.113.8:9300", "203.0.113.7:9300"])
        results = analyze.evaluate(analyze.load_evidence(run))
        one = self.one_server(results)
        self.assertEqual(one["status"], "FAIL")
        self.assertNotIn("203.0.113", json.dumps(results, default=str))

    def test_a_local_run_keeps_the_loopback_address_and_its_output_is_untouched(self):
        run = self.build("local", ["127.0.0.1:9300"] * 3)
        ev = analyze.load_evidence(run)
        one = self.one_server(analyze.evaluate(ev))
        self.assertEqual(one["status"], "PASS")
        self.assertEqual(one["measured"], ["127.0.0.1:9300"])
        self.assertEqual(one["detail"]["by_client"], {0: "127.0.0.1:9300", 1: "127.0.0.1:9300", 2: "127.0.0.1:9300"})
        # even a local run's non-loopback address is not rewritten
        local_public = analyze.evaluate(analyze.load_evidence(self.build("local", [self.ADDR] * 3)))
        self.assertEqual(self.one_server(local_public)["measured"], [self.ADDR])

    def test_an_external_run_keeps_a_loopback_address_and_redacts_a_host_name_and_free_text(self):
        external = {"meta": {"stack_host": {"mode": "external"}}}
        self.assertEqual(analyze.redact_addr(external, "localhost:9300"), "localhost:9300")
        self.assertEqual(analyze.redact_addr(external, "127.0.0.1:9300"), "127.0.0.1:9300")
        self.assertEqual(analyze.redact_addr(external, "gamehost.invalid:9300"), "<stack host>:9300")
        self.assertEqual(analyze.scrub_text(external, "dial 203.0.113.7:9000 and 127.0.0.1:9000"),
                         "dial <stack host>:9000 and 127.0.0.1:9000")
        self.assertEqual(analyze.scrub_text({"meta": {}}, "dial 203.0.113.7:9000"), "dial 203.0.113.7:9000")
        run = self.build("external", ["gamehost.invalid:9300"] * 3)
        results = analyze.evaluate(analyze.load_evidence(run), redact=lambda text: text.replace("secret.invalid", "<stack host>"))
        self.assertNotIn("gamehost.invalid", json.dumps(results, default=str))
        self.assertEqual(self.one_server(results)["measured"], ["<stack host>:9300"])


if __name__ == "__main__":
    unittest.main()
