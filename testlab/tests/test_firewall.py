"""Unit tests for the G5 churn firewall cut (lab/firewall.py): rule names, the emitted PowerShell, quoting,
rollback, preflight, the exact-name sweep, scrubbing, the ndjson log and the watchdog. No elevation and no
real firewall: every test runs against DryRunBackend or a fake subprocess runner.

    python3 -B testlab/tests/test_firewall.py
"""

from __future__ import annotations

import json
import re
import sys
import tempfile
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))

from lab import firewall  # noqa: E402
from lab.firewall import DryRunBackend, Firewall, FirewallError  # noqa: E402

CELL = "u1-20261222t143015z"
EXE = r"C:\Users\alice\rpg\runs\players\p1\Player.exe"
EXE2 = r"C:\Users\alice\rpg\runs\players\p2\Player.exe"


class SlowBackend(DryRunBackend):
    """A DryRunBackend whose every create call takes `create_s` on `clock` (PowerShell 5.1 takes 1-3 s)."""

    def __init__(self, log_dir, clock, create_s, **kw):
        super().__init__(log_dir, **kw)
        self.clock, self.create_s = clock, create_s

    def _run(self, script):
        if "New-NetFirewallRule" in script:
            self.clock.advance(self.create_s)
        return super()._run(script)


class FakeProc:
    """A watchdog process handle: `terminate` ends it unless `stuck`."""

    def __init__(self, pid=4321, exited=False, stuck=False):
        self.pid, self.returncode, self.stuck = pid, (0 if exited else None), stuck
        self.calls = []

    def poll(self):
        self.calls.append("poll")
        return self.returncode

    def terminate(self):
        self.calls.append("terminate")
        if not self.stuck:
            self.returncode = 1

    def wait(self, timeout=None):
        self.calls.append(("wait", timeout))
        if self.returncode is None:
            raise firewall.subprocess.TimeoutExpired("watchdog", timeout)
        return self.returncode


class LiveDryRunBackend(DryRunBackend):
    """A DryRunBackend that claims to be live, so start_watchdog starts (a fake) process."""

    dry_run = False


class FakeClock:
    """One clock for both the epoch and the monotonic reading; `sleep` advances it."""

    def __init__(self, start: float = 1_766_400_000.0):
        self.now = start
        self.sleeps: list[float] = []

    def __call__(self) -> float:
        return self.now

    def advance(self, s: float) -> None:
        self.now += s

    def sleep(self, s: float) -> None:
        self.sleeps.append(s)
        self.now += s


class Base(unittest.TestCase):
    def setUp(self):
        self._tmp = tempfile.TemporaryDirectory()
        self.dir = Path(self._tmp.name) / "firewall"
        self.clock = FakeClock()

    def tearDown(self):
        self._tmp.cleanup()

    def fw(self, backend=None, cell=CELL) -> Firewall:
        self.backend = backend if backend is not None else DryRunBackend(self.dir)
        return Firewall(cell, self.dir, self.backend, clock=self.clock, mono=self.clock)

    def rows(self, name=firewall.RULES_LOG) -> list[dict]:
        path = self.dir / name
        if not path.exists():
            return []
        return [json.loads(line) for line in path.read_text(encoding="utf-8").splitlines() if line.strip()]

    def removes(self) -> list[str]:
        return [s for s in self.backend.scripts if "Remove-NetFirewallRule" in s]


class RuleNameTests(unittest.TestCase):
    def test_names_are_per_client_and_direction(self):
        self.assertEqual(firewall.rule_names(CELL, 0),
                         ("g5unity-u1-20261222t143015z-p1-out", "g5unity-u1-20261222t143015z-p1-in"))
        self.assertEqual(firewall.rule_names("cal-20261222t140000z", 2)[1], "g5unity-cal-20261222t140000z-p3-in")

    def test_invalid_cell_ids_are_refused(self):
        for bad in ("U1-x", "u1_x", "", "u1 x", "u1*", "u1?", "u1'x", None, 3):
            with self.subTest(bad=bad), self.assertRaises(FirewallError):
                firewall.rule_names(bad, 0)

    def test_invalid_client_indices_are_refused(self):
        for bad in (-1, True, "1", 1.0, None):
            with self.subTest(bad=bad), self.assertRaises(FirewallError):
                firewall.rule_names(CELL, bad)

    def test_a_rule_name_needs_the_prefix_and_no_wildcard(self):
        for bad in ("g5unity-*", "g5unity-u1?", "other-u1-p1-out", "G5UNITY-u1-p1-out", "g5unity-u1 p1"):
            with self.subTest(bad=bad), self.assertRaises(FirewallError):
                firewall.remove_script(bad)


class ScriptTests(Base):
    def test_cut_emits_two_block_rules_with_exact_names_in_one_call(self):
        fw = self.fw()
        rec = fw.cut(0, EXE)
        out, inn = firewall.rule_names(CELL, 0)
        self.assertTrue(rec["ok"], rec)
        self.assertEqual(rec["rules"], [out, inn])
        self.assertEqual(rec["created"], [out, inn])
        creates = [s for s in self.backend.scripts if "New-NetFirewallRule" in s]
        self.assertEqual(len(creates), 1)
        self.assertEqual(creates[0], firewall.cut_script((out, inn), EXE))
        stmts = creates[0][len("$ErrorActionPreference = 'Stop'; "):].split("; New-NetFirewallRule")
        self.assertEqual(len(stmts), 2)
        self.assertLess(creates[0].index("-Direction Outbound"), creates[0].index("-Direction Inbound"))
        for script, name, direction in zip(stmts, (out, inn), ("Outbound", "Inbound")):
            self.assertIn(f"-DisplayName '{name}' ", script)
            self.assertIn(f"'created={name}'", script)
            self.assertIn(f"-Program '{EXE}' ", script)
            self.assertIn(f"-Direction {direction} -Action Block -Profile Any", script)
            self.assertNotIn("-Protocol", script)
            self.assertNotIn("-LocalPort", script)
        self.assertEqual(self.backend.rules[out], {"direction": "Outbound", "program": EXE})
        self.assertEqual(self.backend.rules[inn], {"direction": "Inbound", "program": EXE})

    def test_restore_removes_each_rule_by_exact_name(self):
        fw = self.fw()
        fw.cut(0, EXE)
        self.clock.advance(12.25)
        rec = fw.restore(0)
        self.assertTrue(rec["ok"], rec)
        self.assertEqual(rec["elapsed_s"], 12.25)
        out, inn = firewall.rule_names(CELL, 0)
        self.assertEqual(self.removes(), [f"$ErrorActionPreference = 'Stop'; Remove-NetFirewallRule -DisplayName '{n}'"
                                          for n in (out, inn)])
        self.assertEqual(self.backend.rules, {})
        for script in self.backend.scripts:
            self.assertNotIn("*", script)
        self.assertFalse(fw.restore(0)["ok"])

    def test_a_second_cut_of_the_same_client_is_refused(self):
        fw = self.fw()
        self.assertTrue(fw.cut(0, EXE)["ok"])
        rec = fw.cut(0, EXE)
        self.assertFalse(rec["ok"])
        self.assertIn("already cut", rec["error"])
        self.assertEqual(len([s for s in self.backend.scripts if "New-NetFirewallRule" in s]), 1)

    def test_the_rules_life_starts_when_the_one_call_returns(self):
        backend = SlowBackend(self.dir, self.clock, 2.5)
        fw = self.fw(backend)
        start = self.clock.now
        rec = fw.cut(0, EXE)
        self.assertTrue(rec["ok"], rec)
        self.assertEqual(rec["epoch"], start)
        self.assertEqual(rec["done_epoch"], start + 2.5)
        creates = [r for r in self.rows() if r["event"] == "create"]
        self.assertEqual([r["epoch"] for r in creates], [start + 2.5, start + 2.5])
        self.clock.advance(12.0)
        self.assertEqual(fw.restore(0)["elapsed_s"], 12.0)

    def test_a_cut_call_that_exits_0_without_both_names_fails_and_rolls_back(self):
        out, inn = firewall.rule_names(CELL, 0)

        class Partial(DryRunBackend):
            def _run(self, script):
                rc, stdout, err = super()._run(script)
                if "New-NetFirewallRule" in script:
                    self.rules.pop(inn, None)
                    return 0, f"created={out}\n", ""
                return rc, stdout, err

        fw = self.fw(Partial(self.dir))
        rec = fw.cut(0, EXE)
        self.assertFalse(rec["ok"])
        self.assertTrue(rec["rolled_back"])
        self.assertEqual(rec["created"], [out])
        self.assertIn("reported only", rec["error"])
        self.assertEqual(self.backend.rules, {})

    def test_the_powershell_cut_reads_the_created_names_from_a_failed_call(self):
        out, inn = firewall.rule_names(CELL, 0)
        calls = []

        class Done:
            def __init__(self, rc, stdout, stderr):
                self.returncode, self.stdout, self.stderr = rc, stdout, stderr

        def runner(argv, **kw):
            calls.append(argv[-1])
            if "New-NetFirewallRule" in argv[-1]:
                return Done(1, f"created={out}\n", "New-NetFirewallRule : Access is denied.")
            return Done(0, "", "")

        fw = self.fw(firewall.PowerShellBackend(runner=runner))
        rec = fw.cut(0, EXE)
        self.assertFalse(rec["ok"])
        self.assertTrue(rec["rolled_back"])
        self.assertIn("Access is denied", rec["error"])
        self.assertEqual(len(calls), 2)
        self.assertEqual(calls[1], firewall.remove_script(out))

    def test_listing_filters_by_an_ordinal_prefix_not_a_wildcard(self):
        script = firewall.list_script("g5unity-")
        self.assertIn(".StartsWith('g5unity-', [System.StringComparison]::Ordinal)", script)
        self.assertNotIn("*", script)
        with self.assertRaises(FirewallError):
            firewall.list_script("g5unity-*")

    def test_no_script_holds_a_double_quote(self):
        fw = self.fw()
        fw.preflight()
        fw.cut(0, EXE)
        fw.restore(0)
        fw.sweep()
        for script in self.backend.scripts:
            self.assertNotIn('"', script)

    def test_the_module_never_names_a_process_or_changes_the_network(self):
        source = Path(firewall.__file__).read_text(encoding="utf-8")
        for token in ("taskkill", "Stop-Process", "Get-Process", "pkill", "killall", "netsh", "Disable-NetAdapter",
                      "Suspend-Process", "New-NetRoute", "route add", "-LocalPort", "/IM"):
            with self.subTest(token=token):
                self.assertNotIn(token, source)


class QuotingTests(Base):
    def test_a_quote_in_the_program_path_is_doubled(self):
        exe = r"C:\Games\O'Brien\players\p1\Player.exe"
        fw = self.fw()
        self.assertTrue(fw.cut(0, exe)["ok"])
        self.assertIn(r"-Program 'C:\Games\O''Brien\players\p1\Player.exe' ", self.backend.scripts[0])
        self.assertEqual(self.backend.rules[firewall.rule_names(CELL, 0)[0]]["program"], exe)

    def test_unicode_single_quotes_are_doubled_too(self):
        text = "a\u2019b\u2018c'd"
        quoted = firewall.ps_quote(text)
        self.assertEqual(quoted, "'a\u2019\u2019b\u2018\u2018c''d'")
        self.assertEqual(firewall.ps_unquote(quoted[1:-1]), text)

    def test_unusable_program_paths_are_refused(self):
        fw = self.fw()
        for bad in ("", 'C:\\a"b\\p.exe', "C:\\a\nb\\p.exe", None):
            with self.subTest(bad=bad), self.assertRaises(FirewallError):
                fw.cut(0, bad)
        self.assertEqual(self.backend.scripts, [])

    def test_powershell_backend_runs_one_noninteractive_command(self):
        calls = []

        class Done:
            returncode, stdout, stderr = 0, "True\n", ""

        def runner(argv, **kw):
            calls.append((argv, kw))
            return Done()

        backend = firewall.PowerShellBackend(runner=runner)
        self.assertEqual(backend.run(firewall.ELEVATED_SCRIPT), (0, "True\n", ""))
        argv, kw = calls[0]
        self.assertEqual(argv, ["powershell", "-NoProfile", "-NonInteractive", "-Command", firewall.ELEVATED_SCRIPT])
        self.assertIn("timeout", kw)
        with self.assertRaises(FirewallError):
            backend.run('Write-Output "x"')

    def test_powershell_backend_reports_a_missing_shell(self):
        def runner(argv, **kw):
            raise FileNotFoundError(argv[0])

        rc, _, err = firewall.PowerShellBackend(runner=runner).run(firewall.ELEVATED_SCRIPT)
        self.assertEqual(rc, 127)
        self.assertIn("not found", err)


class RollbackTests(Base):
    def test_the_first_rule_is_removed_when_the_second_fails(self):
        out, inn = firewall.rule_names(CELL, 1)
        fw = self.fw(DryRunBackend(self.dir, fail_create={inn}))
        rec = fw.cut(1, EXE2)
        self.assertFalse(rec["ok"])
        self.assertTrue(rec["rolled_back"])
        self.assertEqual(rec["rules"], [])
        self.assertEqual(rec["created"], [out])
        self.assertIn(inn, rec["error"])
        self.assertEqual(self.backend.rules, {})
        self.assertEqual([(r["event"], r["name"], r["ok"]) for r in self.rows()],
                         [("create", out, True), ("create", inn, False), ("remove", out, True)])
        self.assertFalse(fw.restore(1)["ok"])

    def test_no_second_rule_when_the_first_fails(self):
        out, _ = firewall.rule_names(CELL, 0)
        fw = self.fw(DryRunBackend(self.dir, fail_create={out}))
        rec = fw.cut(0, EXE)
        self.assertFalse(rec["ok"])
        self.assertFalse(rec["rolled_back"])
        self.assertEqual(rec["created"], [])
        self.assertEqual(len(self.backend.scripts), 1)
        self.assertEqual(self.backend.rules, {})

    def test_a_failed_rollback_leaves_the_rule_to_the_sweep(self):
        out, inn = firewall.rule_names(CELL, 0)
        backend = DryRunBackend(self.dir, fail_create={inn}, fail_remove={out})
        fw = self.fw(backend)
        rec = fw.cut(0, EXE)
        self.assertFalse(rec["ok"])
        self.assertFalse(rec["rolled_back"])
        self.assertEqual(rec["rules"], [out])
        self.assertIn("rollback", rec["error"])
        backend.fail_remove.clear()
        self.assertEqual([(r["name"], r["ok"]) for r in fw.sweep()], [(out, True)])
        self.assertEqual(backend.rules, {})


class PreflightTests(Base):
    def test_a_clean_elevated_host_passes(self):
        rec = self.fw().preflight()
        self.assertTrue(rec["ok"], rec)
        self.assertEqual(rec["existing"], [])
        self.assertEqual(self.rows()[-1]["event"], "preflight")

    def test_an_existing_g5unity_rule_refuses(self):
        rec = self.fw(DryRunBackend(self.dir, rules=["g5unity-old-20261201t000000z-p1-out", "Other rule"])).preflight()
        self.assertFalse(rec["ok"])
        self.assertEqual(rec["existing"], ["g5unity-old-20261201t000000z-p1-out"])
        self.assertIn("already exist", rec["error"])

    def test_an_unrelated_rule_does_not_refuse(self):
        self.assertTrue(self.fw(DryRunBackend(self.dir, rules=["g5unityx", "Core Networking"])).preflight()["ok"])

    def test_not_elevated_refuses(self):
        rec = self.fw(DryRunBackend(self.dir, elevated=False)).preflight()
        self.assertFalse(rec["ok"])
        self.assertFalse(rec["elevated"])
        self.assertIn("not elevated", rec["error"])

    def test_no_running_firewall_refuses(self):
        rec = self.fw(DryRunBackend(self.dir, service="Stopped")).preflight()
        self.assertFalse(rec["ok"])
        self.assertFalse(rec["available"])

    def test_a_disabled_firewall_profile_refuses(self):
        rec = self.fw(DryRunBackend(self.dir, disabled_profiles=["Public"])).preflight()
        self.assertFalse(rec["ok"])
        self.assertEqual(rec["disabled_profiles"], ["Public"])
        self.assertIn("profile(s) disabled: Public", rec["error"])
        row = self.rows()[-1]
        self.assertEqual((row["event"], row["ok"], row["disabled_profiles"]), ("preflight", False, ["Public"]))

    def test_a_failed_listing_refuses(self):
        rec = self.fw(DryRunBackend(self.dir, fail_list=True)).preflight()
        self.assertFalse(rec["ok"])
        self.assertIsNone(rec["existing"])


class SweepTests(Base):
    def test_sweep_removes_only_this_cells_rules_one_by_one(self):
        other_cell = "g5unity-u2-20261222t150000z-p1-out"
        adjacent = "g5unity-u1-20261222t143015zz-p1-out"
        mine = [*firewall.rule_names(CELL, 0), firewall.rule_names(CELL, 1)[0]]
        backend = DryRunBackend(self.dir, rules=[*mine, other_cell, adjacent, "Unrelated"])
        fw = self.fw(backend)
        records = fw.sweep()
        self.assertEqual(sorted(r["name"] for r in records), sorted(mine))
        self.assertTrue(all(r["ok"] for r in records))
        self.assertEqual(sorted(backend.rules), sorted([other_cell, adjacent, "Unrelated"]))
        removes = self.removes()
        self.assertEqual(len(removes), 3)
        for script, name in zip(removes, sorted(mine)):
            self.assertTrue(script.endswith(f"-DisplayName '{name}'"), script)
        self.assertEqual(fw.remaining(), [adjacent, other_cell])

    def test_sweep_after_a_clean_cell_removes_nothing(self):
        fw = self.fw()
        fw.cut(0, EXE)
        fw.restore(0)
        self.assertEqual(fw.sweep(), [])
        self.assertEqual(fw.remaining(), [])

    def test_sweep_removes_a_rule_left_by_a_failed_restore(self):
        out, inn = firewall.rule_names(CELL, 0)
        backend = DryRunBackend(self.dir)
        fw = self.fw(backend)
        fw.cut(0, EXE)
        backend.fail_remove.add(inn)
        rec = fw.restore(0)
        self.assertFalse(rec["ok"])
        self.assertEqual(rec["rules"], [out])
        backend.fail_remove.clear()
        self.clock.advance(5)
        records = fw.sweep()
        self.assertEqual([(r["name"], r["ok"]) for r in records], [(inn, True)])
        self.assertEqual(records[0]["elapsed_s"], 5)
        self.assertEqual(backend.rules, {})

    def test_remaining_raises_when_the_listing_fails(self):
        fw = self.fw(DryRunBackend(self.dir, fail_list=True))
        with self.assertRaises(FirewallError):
            fw.remaining()

    def test_sweep_falls_back_to_the_created_rules_when_listing_fails(self):
        backend = DryRunBackend(self.dir)
        fw = self.fw(backend)
        fw.cut(0, EXE)
        backend.fail_list = True
        self.assertEqual(sorted(r["name"] for r in fw.sweep() if r["ok"]), sorted(firewall.rule_names(CELL, 0)))
        self.assertEqual(backend.rules, {})


class ScrubAndLogTests(Base):
    def test_scrub_program_replaces_the_user_name(self):
        cases = {
            r"C:\Users\alice\rpg\p1\Player.exe": r"C:\Users\<user>\rpg\p1\Player.exe",
            "c:/users/Bob Smith/rpg/p.exe": "c:/users/<user>/rpg/p.exe",
            "/c/Users/alice/rpg/p.exe": "/c/Users/<user>/rpg/p.exe",
            "/mnt/c/Users/alice/rpg/p.exe": "/mnt/c/Users/<user>/rpg/p.exe",
            r"D:\Games\players\p1\Player.exe": r"D:\Games\players\p1\Player.exe",
            r"C:\Games\Superusers\x\p.exe": r"C:\Games\Superusers\x\p.exe",
        }
        for raw, want in cases.items():
            with self.subTest(raw=raw):
                self.assertEqual(firewall.scrub_program(raw), want)

    def test_every_log_line_has_the_documented_fields(self):
        fw = self.fw()
        fw.preflight()
        fw.cut(0, EXE)
        self.clock.advance(12.0)
        fw.restore(0)
        fw.sweep()
        rows = self.rows()
        self.assertEqual([r["event"] for r in rows], ["preflight", "create", "create", "remove", "remove", "list"])
        for row in rows:
            for key in firewall.LOG_FIELDS:
                self.assertIn(key, row)
            self.assertRegex(row["utc"], r"^\d{4}-\d\d-\d\dT\d\d:\d\d:\d\d\.\d{3}Z$")
            self.assertIsInstance(row["epoch"], float)
        create, remove = rows[1], rows[3]
        self.assertEqual((create["direction"], create["client"], create["ok"]), ("out", 0, True))
        self.assertIsNone(create["elapsed_s"])
        self.assertEqual(create["program"], r"C:\Users\<user>\rpg\runs\players\p1\Player.exe")
        self.assertEqual((remove["name"], remove["elapsed_s"], remove["client"]),
                         (firewall.rule_names(CELL, 0)[0], 12.0, 0))

    def test_no_log_or_command_file_holds_the_user_name(self):
        fw = self.fw()
        fw.cut(0, EXE)
        fw.restore(0)
        for name in (firewall.RULES_LOG, firewall.COMMANDS_LOG):
            text = (self.dir / name).read_text(encoding="utf-8")
            with self.subTest(name=name):
                self.assertNotIn("alice", text)
                self.assertIn("<user>", text)
        self.assertIn("alice", self.backend.scripts[0])  # only the executed script names the real path

    def test_commands_ps1_has_one_line_per_script(self):
        fw = self.fw()
        fw.preflight()
        fw.cut(0, EXE)
        lines = (self.dir / firewall.COMMANDS_LOG).read_text(encoding="utf-8").splitlines()
        self.assertEqual(len(lines), len(self.backend.scripts))


class WatchdogTests(Base):
    def test_the_watchdog_removes_leftovers_only_after_the_deadline(self):
        other = "g5unity-u3-20261222t160000z-p1-out"
        mine = list(firewall.rule_names(CELL, 0)) + list(firewall.rule_names(CELL, 2))
        backend = DryRunBackend(self.dir, rules=[*mine, other])
        self.backend = backend
        deadline = self.clock.now + 100.0

        def sleep(s):
            self.assertFalse(self.removes(), "removal before the deadline")
            self.clock.sleep(s)

        result = firewall.watchdog(CELL, deadline, self.dir, backend, clock=self.clock, mono=self.clock, sleep=sleep,
                                   poll_s=30.0)
        self.assertTrue(result["ok"], result)
        self.assertGreaterEqual(result["fired_epoch"], deadline)
        self.assertEqual(self.clock.sleeps, [30.0, 30.0, 30.0, 10.0])
        self.assertEqual(sorted(result["removed"]), sorted(mine))
        self.assertEqual(sorted(backend.rules), [other])
        self.assertEqual(len(self.removes()), 4)
        rows = self.rows(firewall.WATCHDOG_LOG)
        self.assertEqual([(r["event"], r.get("phase")) for r in rows if r["event"] == "watchdog"],
                         [("watchdog", "armed"), ("watchdog", "fired")])
        self.assertTrue(all(r["epoch"] >= deadline for r in rows if r["event"] == "remove"))
        self.assertFalse((self.dir / firewall.RULES_LOG).exists())

    def test_a_watchdog_past_its_deadline_fires_at_once(self):
        backend = DryRunBackend(self.dir, rules=[firewall.rule_names(CELL, 0)[0]])
        result = firewall.watchdog(CELL, self.clock.now - 1, self.dir, backend, clock=self.clock, mono=self.clock,
                                   sleep=self.fail)
        self.assertEqual(result["removed"], [firewall.rule_names(CELL, 0)[0]])

    def test_a_listing_that_keeps_failing_is_not_ok_and_says_the_rules_are_unknown(self):
        name = firewall.rule_names(CELL, 0)[0]
        backend = DryRunBackend(self.dir, rules=[name], fail_list=True)
        self.backend = backend
        result = firewall.watchdog(CELL, self.clock.now, self.dir, backend, clock=self.clock, mono=self.clock,
                                   sleep=self.clock.sleep, list_tries=3, list_retry_s=2.0)
        self.assertFalse(result["ok"])
        self.assertFalse(result["listed"])
        self.assertIn("rules unknown", result["error"])
        self.assertEqual(self.clock.sleeps, [2.0, 2.0])
        self.assertEqual(len([s for s in backend.scripts if "Get-NetFirewallRule" in s]), 3)
        self.assertEqual(self.removes(), [])
        fired = [r for r in self.rows(firewall.WATCHDOG_LOG) if r.get("phase") == "fired"]
        self.assertEqual(len(fired), 1)
        self.assertFalse(fired[0]["ok"])
        self.assertIn("rules unknown", fired[0]["error"])

    def test_a_listing_that_fails_once_is_retried(self):
        name = firewall.rule_names(CELL, 0)[0]

        class FlakyList(DryRunBackend):
            lists = 0

            def _run(self, script):
                if "Get-NetFirewallRule" in script:
                    FlakyList.lists += 1
                    if FlakyList.lists == 1:
                        return 1, "", "transient"
                return super()._run(script)

        backend = FlakyList(self.dir, rules=[name])
        result = firewall.watchdog(CELL, self.clock.now, self.dir, backend, clock=self.clock, mono=self.clock,
                                   sleep=self.clock.sleep)
        self.assertTrue(result["ok"], result)
        self.assertEqual(result["removed"], [name])
        self.assertEqual(self.clock.sleeps, [firewall.WATCHDOG_LIST_RETRY_S])

    def test_a_failed_removal_is_reported(self):
        name = firewall.rule_names(CELL, 0)[0]
        backend = DryRunBackend(self.dir, rules=[name], fail_remove={name})
        result = firewall.watchdog(CELL, self.clock.now, self.dir, backend, clock=self.clock, mono=self.clock)
        self.assertFalse(result["ok"])
        self.assertEqual(result["failed"], [name])

    def test_start_watchdog_with_the_dry_run_backend_only_records_it(self):
        fw = self.fw()
        deadline = self.clock.now + 1200
        rec = fw.start_watchdog(deadline)
        self.assertTrue(rec["dry_run"])
        self.assertFalse(rec["started"])
        self.assertIsNone(rec["pid"])
        argv = rec["argv"]
        self.assertEqual(argv[1:6], ["-B", "-m", "lab.firewall", "watchdog", "--cell-id"])
        self.assertEqual(argv[6], CELL)
        self.assertEqual(float(argv[argv.index("--deadline-epoch") + 1]), deadline)
        self.assertEqual(argv[argv.index("--log-dir") + 1], firewall.scrub_program(self.dir))
        row = self.rows()[-1]
        self.assertEqual((row["event"], row["ok"], row["phase"]), ("watchdog", True, "start"))

    def test_stop_watchdog_terminates_the_process_it_started_by_its_handle(self):
        proc = FakeProc(pid=4321)
        started = []
        fw = self.fw(LiveDryRunBackend(self.dir))

        def popen(argv, **kw):
            started.append(argv)
            return proc

        rec = fw.start_watchdog(self.clock.now + 1200, popen=popen)
        self.assertEqual((rec["started"], rec["pid"]), (True, 4321))
        stop = fw.stop_watchdog()
        self.assertEqual((stop["stopped"], stop["pid"], stop["error"]), (True, 4321, None))
        self.assertEqual(proc.calls, ["poll", "terminate", ("wait", firewall.WATCHDOG_STOP_WAIT_S)])
        row = self.rows()[-1]
        self.assertEqual((row["event"], row["phase"], row["pid"], row["ok"]), ("watchdog", "stopped", 4321, True))
        # a second stop has no process left to stop
        self.assertFalse(fw.stop_watchdog()["stopped"])

    def test_stop_watchdog_of_an_exited_or_stuck_process(self):
        fw = self.fw(LiveDryRunBackend(self.dir))
        done = FakeProc(exited=True)
        fw.start_watchdog(self.clock.now + 1200, popen=lambda argv, **kw: done)
        rec = fw.stop_watchdog()
        self.assertTrue(rec["stopped"] and rec["already_exited"])
        self.assertNotIn("terminate", done.calls)
        stuck = FakeProc(stuck=True)
        fw.start_watchdog(self.clock.now + 1200, popen=lambda argv, **kw: stuck)
        rec = fw.stop_watchdog(wait_s=0.5)
        self.assertFalse(rec["stopped"])
        self.assertIn("still runs", rec["error"])

    def test_stop_watchdog_in_a_dry_run_has_no_process(self):
        fw = self.fw()
        fw.start_watchdog(self.clock.now + 1200)
        rec = fw.stop_watchdog()
        self.assertEqual((rec["stopped"], rec["pid"], rec["error"], rec["dry_run"]), (False, None, None, True))

    def test_bad_deadlines_are_refused(self):
        fw = self.fw()
        for bad in (float("nan"), float("inf"), -5, "soon", None):
            with self.subTest(bad=bad), self.assertRaises(FirewallError):
                fw.start_watchdog(bad)

    def test_the_cli_entry_runs_the_watchdog(self):
        rc = firewall.main(["watchdog", "--cell-id", CELL, "--deadline-epoch", "1", "--log-dir", str(self.dir),
                            "--dry-run"])
        self.assertEqual(rc, 0)
        phases = [r.get("phase") for r in self.rows(firewall.WATCHDOG_LOG) if r["event"] == "watchdog"]
        self.assertEqual(phases, ["armed", "fired"])

    def test_the_cli_refuses_a_bad_cell_id(self):
        rc = firewall.main(["watchdog", "--cell-id", "U1*", "--deadline-epoch", "1", "--log-dir", str(self.dir),
                            "--dry-run"])
        self.assertEqual(rc, 2)


class DryRunBackendTests(Base):
    def test_an_unknown_script_fails(self):
        backend = DryRunBackend(self.dir)
        self.assertEqual(backend.run("Get-NetFirewallRule -DisplayName 'g5unity-*' | Remove-NetFirewallRule")[0], 1)

    def test_removing_a_missing_rule_fails(self):
        backend = DryRunBackend(self.dir)
        rc, _, err = backend.run(firewall.remove_script(firewall.rule_names(CELL, 0)[0]))
        self.assertEqual(rc, 1)
        self.assertIn("No MSFT_NetFirewallRule", err)

    def test_a_wildcard_removal_is_refused_by_the_dry_run(self):
        backend = DryRunBackend(self.dir, rules=["g5unity-a-p1-out"])
        rc, _, _ = backend.run("$ErrorActionPreference = 'Stop'; Remove-NetFirewallRule -DisplayName 'g5unity-*'")
        self.assertEqual(rc, 1)
        self.assertEqual(list(backend.rules), ["g5unity-a-p1-out"])


if __name__ == "__main__":
    unittest.main(verbosity=1)
