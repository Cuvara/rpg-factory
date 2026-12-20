import subprocess
import tempfile
import unittest
from pathlib import Path
import sys
sys.path.insert(0, str(Path(__file__).parents[1]))
from lab import config, remote, stack

class Fake:
    def __init__(self):
        self.calls = []
    def run(self, argv, timeout, data):
        self.calls.append((argv, timeout, data))
        return subprocess.CompletedProcess(argv, 0, b"ok\r\n", b"")

class ExternalTests(unittest.TestCase):
    def setUp(self):
        self.cfg = config.LabConfig(stack_mode="external", stack_ssh="testlab@stack.invalid",
                                    stack_ssh_key="C:/keys/test.key", stack_remote_dir="/srv/test lab")
        self.fake = Fake()
        self.old = remote.RUNNER
        remote.RUNNER = self.fake.run
    def tearDown(self):
        remote.RUNNER = self.old
        remote.FORWARDS.stop()
    def test_config_validation_fallback_and_redaction(self):
        with self.assertRaises(ValueError):
            config.LabConfig(stack_mode="external")
        self.assertEqual(self.cfg.stack_public_host, "stack.invalid")
        values = self.cfg.as_dict()
        self.assertEqual(values["stack_ssh"], "<set>")
        self.assertEqual(values["gateway_host"], "<set>")
        self.assertIn("<stack host>", remote.redact(self.cfg, "testlab@stack.invalid"))
    def test_shell_copy_and_write_quote_paths(self):
        remote.shell(self.cfg, "printf 'x'")
        remote.copy_from(self.cfg, "/tmp/a b", Path("out.bin"))
        remote.write_text(self.cfg, "/tmp/a b", "hello")
        self.assertIn("BatchMode=yes", self.fake.calls[0][0])
        self.assertIn("-i", self.fake.calls[0][0])
        self.assertIn("a b", self.fake.calls[1][0][-2])
        self.assertIn("umask 077", self.fake.calls[2][0][-1])
        self.assertEqual(self.fake.calls[2][2], b"hello")
    def test_env_and_local_mode(self):
        env = stack.env_for({}, self.cfg)
        self.assertEqual(env["GAMESERVER_PUBLIC_ADDR"], "stack.invalid:9300")
        local = config.LabConfig(workspace=Path("."))
        self.assertFalse(local.external)
    def test_netem_is_refused_external(self):
        with self.assertRaises(stack.StackError):
            stack.check_scenario_supported(self.cfg, {"disruptions": [{"kind": "netem"}]})
    def test_remote_commands_are_recorded(self):
        stack.server_head(self.cfg)
        stack.supports_git_revision(self.cfg)
        stack.compose_forwards(self.cfg, "GAMESERVER_PUBLIC_ADDR")
        self.assertGreaterEqual(len(self.fake.calls), 3)

if __name__ == "__main__":
    unittest.main()
