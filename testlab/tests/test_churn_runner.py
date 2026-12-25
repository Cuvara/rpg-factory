"""Unit tests for the G5 churn family in the runner (testlab/docs/G5-CHURN.md "Player copies", "Firewall cut",
"Leave and relaunch", "Driver and evidence", "Dry run"): the `--dry-run` of every cell (CAL, U0-U3) through the
testlab.py entry, the per-PID player program in active-pids.json, the firewall preflight refusal before any launch,
and the end-of-cell sweep. Stdlib only; no stack, no Unity, no firewall command.

    python3 -B testlab/tests/test_churn_runner.py
"""

from __future__ import annotations

import importlib.util
import io
import json
import os
import sys
import tempfile
import unittest
from contextlib import redirect_stdout
from pathlib import Path
from unittest import mock

TESTLAB = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(TESTLAB))

from lab import analyze, churn, clients, config, failsum, firewall, runner, stack, thresholds, util  # noqa: E402

_spec = importlib.util.spec_from_file_location("testlab_cli", TESTLAB / "testlab.py")
cli = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(cli)

# Written out from the pre-registration table (G5-CHURN.md "Cells"), not read from the scenario files:
# id: (mechanism, drops, cuts, relaunches)
CELLS = {
    "G5CAL": ("firewall_cut", 3, 3, 0),
    "G5U0": ("none", 30, 0, 0),
    "G5U1": ("firewall_cut", 30, 30, 0),
    "G5U2": ("leave_relaunch", 30, 0, 30),
    "G5U3": ("firewall_cut", 15, 15, 0),
}


def _forbid(name):
    def boom(*a, **k):
        raise AssertionError(f"{name} must not run in a dry run")
    return boom


class _NoSideEffects:
    """Patches every entry to the stack, the players and the real firewall so a dry run that touches one fails."""

    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.root = Path(self.tmp.name)
        patches = [
            mock.patch.object(stack, "down", _forbid("stack.down")),
            mock.patch.object(stack, "ensure", _forbid("stack.ensure")),
            mock.patch.object(stack, "preflight", _forbid("stack.preflight")),
            mock.patch.object(stack, "WslKeepAlive", _forbid("stack.WslKeepAlive")),
            mock.patch.object(clients, "launch", _forbid("clients.launch")),
            mock.patch.object(firewall.PowerShellBackend, "run", _forbid("PowerShellBackend.run")),
            mock.patch.object(firewall.subprocess, "Popen", _forbid("a process (watchdog, player, stack)")),
        ]
        for p in patches:
            p.start()
            self.addCleanup(p.stop)

    def tearDown(self):
        self.tmp.cleanup()

    def cli(self, *argv) -> int:
        with redirect_stdout(io.StringIO()) as out:
            code = cli.main(["--runs-root", str(self.root), *argv])
        self.stdout = out.getvalue()
        return code

    def cell_dirs(self) -> list[Path]:
        return sorted((self.root / "dry-runs").iterdir())


class DryRunCellTests(_NoSideEffects, unittest.TestCase):
    def test_every_cell_runs_ok_with_the_planned_cut_counts(self):
        for sid, (mech, drops, cuts, relaunches) in CELLS.items():
            with self.subTest(cell=sid):
                before = set((self.root / "dry-runs").iterdir()) if (self.root / "dry-runs").exists() else set()
                self.assertEqual(self.cli("run", sid, "--dry-run"), 0, self.stdout)
                new = sorted(set(self.cell_dirs()) - before)
                self.assertEqual(len(new), 1)
                d = new[0]
                doc = util.read_json(d / "dry-run.json")
                self.assertTrue(doc["ok"], doc["problems"])
                self.assertEqual((doc["mechanism"], doc["drops"], doc["cuts"], doc["relaunches"]),
                                 (mech, drops, cuts, relaunches))
                self.assertEqual(doc["rules_created"], 2 * cuts)
                self.assertEqual(doc["rules_removed"], 2 * cuts)
                self.assertEqual(doc["remaining"], [])
                for name in ("scenario.json", "schedule.json", "disruptions.ndjson"):
                    self.assertTrue((d / name).is_file(), name)
                self.assertEqual(len(util.read_json(d / "schedule.json")), drops)
                for i in range(int(util.read_json(d / "scenario.json")["clients"])):
                    self.assertTrue((d / f"client-{i}" / "plan.json").is_file())
                self.assertEqual(doc["churn"]["cell_record_id"], "g5u-" + doc["churn"]["cell_id"])
                self.assertEqual((d / "firewall").exists(), mech == "firewall_cut")

    def test_every_rule_created_is_removed_by_its_exact_name_and_none_remains(self):
        for sid in ("G5CAL", "G5U1", "G5U3"):
            with self.subTest(cell=sid):
                self.assertEqual(self.cli("run", sid, "--dry-run"), 0, self.stdout)
                d = self.cell_dirs()[-1]
                cell_id = util.read_json(d / "dry-run.json")["churn"]["firewall_cell_id"]
                rows = util.read_ndjson(d / "firewall" / "rules.ndjson")
                created = [r["name"] for r in rows if r["event"] == "create" and r["ok"]]
                removed = [r["name"] for r in rows if r["event"] == "remove" and r["ok"]]
                self.assertEqual(len(created), 2 * CELLS[sid][2])
                self.assertEqual(sorted(created), sorted(removed))
                for name in created:
                    self.assertRegex(name, rf"^g5unity-{cell_id}-p[1-3]-(out|in)$")
                self.assertEqual(util.read_json(d / "firewall" / "after.json"), {"remaining": []})
                scripts = (d / "firewall" / "commands.ps1").read_text(encoding="utf-8").splitlines()
                removals = [s for s in scripts if "Remove-NetFirewallRule" in s]
                self.assertEqual(len(removals), len(removed))
                for s in removals:
                    self.assertNotIn("*", s)
                # Each client's cut names its own copy's program.
                for r in rows:
                    if r["event"] == "create":
                        self.assertTrue(r["program"].replace("\\", "/").endswith(f"players/p{r['client'] + 1}/IndieRPGMMOAdventure.exe"),
                                        r["program"])

    def test_one_record_of_each_kind_per_drop_and_restores_after_offline_s(self):
        self.assertEqual(self.cli("run", "G5U1", "--dry-run"), 0, self.stdout)
        d = self.cell_dirs()[-1]
        recs = util.read_ndjson(d / "disruptions.ndjson")
        sched = util.read_json(d / "schedule.json")
        for kind in ("firewall_cut", "firewall_restore"):
            keys = [(r["client"], r["drop"]) for r in recs if r["kind"] == kind]
            self.assertEqual(sorted(keys), sorted((s["client"], s["drop"]) for s in sched), kind)
        for r in recs:
            if r["kind"] == "firewall_cut":
                self.assertLessEqual(abs(r["st"] - r["at_s"]), runner.LOOP_S)
            if r["kind"] == "firewall_restore":
                self.assertAlmostEqual(r["elapsed_s"], 12.0, delta=runner.LOOP_S + 1e-6)

    def test_the_leave_cell_writes_relaunch_plans_without_past_actions(self):
        self.assertEqual(self.cli("run", "G5U2", "--dry-run"), 0, self.stdout)
        d = self.cell_dirs()[-1]
        leaves = [r for r in util.read_ndjson(d / "disruptions.ndjson") if r["kind"] == "leave_relaunch"]
        self.assertEqual(len(leaves), 30)
        for r in leaves:
            self.assertTrue(r["exited"] and r["relaunched"], r)
            self.assertAlmostEqual(r["relaunch_st"], r["at_s"] + 6.0, delta=runner.LOOP_S + 1e-6)
            plan = util.read_json(d / f"client-{r['client']}" / r["plan"])
            past = [x for x in [*plan["steps"], *plan["actions"]] if float(x["t0"]) <= r["relaunch_st"]]
            self.assertEqual(past, [], (r["client"], r["drop"]))
            if r["drop"] < 10:
                # the next drop's quit is still in the plan; this drop's own quit is gone
                quits = [a["t0"] for a in plan["actions"] if a["kind"] == "quit"]
                self.assertTrue(quits and min(quits) > r["relaunch_st"])
                self.assertNotIn(r["at_s"], quits)
        for i in range(3):
            files = sorted(p.name for p in (d / f"client-{i}").glob("plan-*.json"))
            self.assertEqual(files, sorted(f"plan-{n}.json" for n in range(2, 12)))

    def test_the_suite_runs_every_cell_and_exits_zero(self):
        self.assertEqual(self.cli("suite", "g5-churn", "--dry-run"), 0, self.stdout)
        ids = [util.read_json(d / "dry-run.json")["scenario"] for d in self.cell_dirs()]
        self.assertEqual(sorted(ids), sorted(CELLS))

    def test_a_rule_that_cannot_be_removed_makes_the_dry_run_fail(self):
        class StuckRemove(firewall.DryRunBackend):
            def _run(self, script):
                if "Remove-NetFirewallRule" in script:
                    return 1, "", "dry-run: removal refused"
                return super()._run(script)

        with mock.patch.object(firewall, "DryRunBackend", StuckRemove):
            self.assertEqual(self.cli("run", "G5CAL", "--dry-run"), 1, self.stdout)
        doc = util.read_json(self.cell_dirs()[-1] / "dry-run.json")
        self.assertFalse(doc["ok"])
        self.assertEqual(len(doc["remaining"]), 2)
        self.assertEqual(doc["rules_removed"], 0)


class ActivePidsTests(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.root = Path(self.tmp.name)
        self.cfg = config.LabConfig(workspace=self.root, runs_root=self.root / "runs")
        self.build = self.root / "build" / "Game.exe"
        self.copy1 = self.root / "runs" / "players" / "p1" / "Game.exe"
        self.copy2 = self.root / "runs" / "players" / "p2" / "Game.exe"

    def tearDown(self):
        self.tmp.cleanup()

    def test_register_active_records_each_pids_own_exe_beside_exe(self):
        clients.register_active(self.cfg, "r1", [101, 102], self.build, exes={101: self.copy1, 102: self.copy2})
        entry = util.read_json(self.cfg.runs_root / clients.ACTIVE_FILE)["r1"]
        self.assertEqual(entry["pids"], [101, 102])
        self.assertEqual(entry["exe"], str(self.build))
        self.assertEqual(entry["exes"], {"101": str(self.copy1), "102": str(self.copy2)})

    def test_clean_orphans_ends_a_pid_only_while_it_runs_its_own_copy(self):
        clients.register_active(self.cfg, "r1", [101, 102, 103], self.build, exes={101: self.copy1, 102: self.copy2})
        images = {101: str(self.copy1),      # its own copy: killed
                  102: str(self.copy1),      # another client's copy (a reused PID): never killed
                  103: str(self.build)}      # no exes entry: the run's exe applies
        killed = []
        with mock.patch.object(util, "process_image", lambda pid: images.get(pid)), \
                mock.patch.object(util, "kill_tree", lambda pid: killed.append(pid) or True):
            notes = clients.clean_orphans(self.cfg)
        self.assertEqual(killed, [101, 103])
        self.assertEqual(len(notes), 2)
        self.assertEqual(util.read_json(self.cfg.runs_root / clients.ACTIVE_FILE), {})

    def test_a_legacy_entry_without_exes_still_compares_with_exe(self):
        util.write_json(self.cfg.runs_root / clients.ACTIVE_FILE, {"old": {"pids": [7, 8], "exe": str(self.build)}})
        killed = []
        with mock.patch.object(util, "process_image", lambda pid: {7: str(self.build), 8: str(self.copy1)}[pid]), \
                mock.patch.object(util, "kill_tree", lambda pid: killed.append(pid) or True):
            clients.clean_orphans(self.cfg)
        self.assertEqual(killed, [7])

    def test_launch_runs_the_players_own_copy(self):
        self.copy1.parent.mkdir(parents=True)
        self.copy1.write_bytes(b"exe")
        run_dir = self.root / "runs" / "runs" / "x"
        p = clients.Player(0, run_dir, "x", "dev-0", exe=self.copy1)
        seen = {}

        class FakeProc:
            pid = 4242

            def __init__(self, args, cwd=None, **kw):
                seen.update(args=args, cwd=cwd)

        with mock.patch.object(clients.subprocess, "Popen", FakeProc):
            clients.launch(self.cfg, {"map": "map_01"}, p, run_dir / "plan.json", run_dir / "control.json")
        self.assertEqual(seen["args"][0], str(self.copy1))
        self.assertEqual(seen["cwd"], str(self.copy1.parent))
        self.assertEqual(p.pid, 4242)


class _FakeRunTests:
    """runner.run on a temp runs root with a fake player build; stack and players are patched out."""

    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.root = Path(self.tmp.name)
        exe = self.root / "build" / "StandaloneWindows64" / "IndieRPGMMOAdventure.exe"
        managed = exe.parent / "IndieRPGMMOAdventure_Data" / "Managed"
        managed.mkdir(parents=True)
        exe.write_bytes(b"player exe")
        (managed / "NDC.TestLab.dll").write_bytes(b"testlab dll")
        self.cfg = config.LabConfig(workspace=self.root, runs_root=self.root / "runs", player_exe=exe)
        self.launched = []
        self.stack_calls = []
        patches = [
            mock.patch.object(clients, "launch", lambda *a, **k: self.launched.append(a)),
            mock.patch.object(stack, "preflight", lambda cfg: self.stack_calls.append("preflight") or (_ for _ in ()).throw(
                AssertionError("the stack preflight ran after a refusal"))),
            mock.patch.object(runner, "_host_load", lambda: None),
            mock.patch.object(firewall.Firewall, "start_watchdog", _forbid("the watchdog after a refusal")),
        ]
        for p in patches:
            p.start()
            self.addCleanup(p.stop)

    def tearDown(self):
        self.tmp.cleanup()

    def run_cell(self, sid, backend):
        with mock.patch.object(runner, "_firewall_backend", lambda log_dir: backend(log_dir)):
            res = runner.run(self.cfg, sid, quiet=True)
        run_dir = self.cfg.runs_root / "runs" / res["run_id"]
        return res, run_dir, util.read_json(run_dir / "run.json")


class PreflightRefusalTests(_FakeRunTests, unittest.TestCase):
    def test_a_failed_preflight_stops_the_run_before_any_launch_or_copy(self):
        res, run_dir, meta = self.run_cell("G5U1", lambda d: firewall.DryRunBackend(d, elevated=False))
        self.assertEqual(self.launched, [])
        self.assertEqual(self.stack_calls, [])
        self.assertIn("firewall preflight refused", meta["harness_error"])
        self.assertIn("not elevated", meta["harness_error"])
        self.assertFalse((self.cfg.runs_root / "players").exists(), "copies are made only after the preflight")
        rows = util.read_ndjson(run_dir / "firewall" / "rules.ndjson")
        self.assertEqual([r["event"] for r in rows if r["event"] in ("preflight", "create")], ["preflight"])
        self.assertFalse(rows[0]["ok"])
        self.assertEqual(util.read_json(run_dir / "firewall" / "after.json"), {"remaining": []})
        ch = meta["churn"]
        self.assertTrue(ch["cell_record_id"].startswith("g5u-u1-"))
        self.assertEqual(ch["firewall_cell_id"], ch["cell_id"])
        self.assertEqual(len(ch["schedule"]), 30)
        self.assertFalse(ch["firewall_preflight"]["ok"])
        self.assertNotEqual(res["outcome"], "PASS")

    def test_an_existing_g5unity_rule_refuses_and_is_never_removed_by_this_cell(self):
        stale = "g5unity-u1-20200101t000000z-p1-out"
        res, run_dir, meta = self.run_cell("G5U1", lambda d: firewall.DryRunBackend(d, rules=[stale]))
        self.assertEqual(self.launched, [])
        self.assertIn("already exist", meta["harness_error"])
        self.assertEqual(util.read_json(run_dir / "firewall" / "after.json"), {"remaining": [stale]})
        self.assertFalse(any(r["event"] == "remove" for r in util.read_ndjson(run_dir / "firewall" / "rules.ndjson")))

    def test_the_loopback_hops_are_recorded_as_evidence(self):
        cfg = config.LabConfig(workspace=self.root, runs_root=self.root / "runs", gateway_host="203.0.113.7",
                               nakama_host="127.0.0.1")
        sc = {"churn": {"cell": "u1", "mechanism": "firewall_cut"}, "churn_schedule": [],
              "disruptions": [{"kind": "firewall_cut", "at_s": 15}]}
        meta = runner.churn_meta(cfg, sc, stamp="20261225T000000Z")
        self.assertEqual(meta["cell_id"], "u1-20261225t000000z")
        self.assertEqual(meta["cell_record_id"], "g5u-u1-20261225t000000z")
        self.assertEqual((meta["loopback"]["gateway_host"], meta["loopback"]["nakama_host"]), (False, True))
        self.assertIn("nakama", meta["loopback"]["note"])
        for host, want in (("localhost", True), ("::1", True), ("127.0.0.2", True), ("10.0.0.5", False),
                           ("stack.example.invalid", False)):
            self.assertEqual(runner._is_loopback(host), want, host)


class DriverWiringTests(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.dir = Path(self.tmp.name)

    def tearDown(self):
        self.tmp.cleanup()

    def test_disrupt_leaves_the_churn_kinds_to_the_driver(self):
        for kind in runner.CHURN_KINDS:
            runner._disrupt(None, {}, {"kind": kind, "at_s": 15.0, "client": 0}, [], [], None, lambda m: None, self.dir)
        self.assertFalse((self.dir / "disruptions.ndjson").exists())

    def test_a_cut_left_open_by_a_harness_error_is_swept_at_the_end_of_the_cell(self):
        fw = firewall.Firewall("u1-20261225t000000z", self.dir / "firewall", firewall.DryRunBackend(self.dir / "firewall"))
        cut, restore = runner.fw_callbacks(fw, lambda i: f"C:/runs/players/p{i + 1}/Game.exe", lambda: 0.0)
        sched = [{"client": 0, "drop": 1, "at_s": 15.0, "end_s": 27.0, "mechanism": "firewall_cut", "context": "engaged"}]
        driver = churn.ChurnDriver(sched, cut=cut, restore=restore, relaunch=None, exited=None)
        recs = driver.tick(15.0)
        self.assertTrue(recs[0]["ok"])
        self.assertEqual(len(recs[0]["rules"]), 2)
        # the harness stops here (an error or Ctrl-C): the runner's finally runs firewall_end
        end = runner.firewall_end(fw)
        self.assertEqual(sorted(end["swept"]), sorted(recs[0]["rules"]))
        self.assertEqual(end["remaining"], [])
        self.assertEqual(util.read_json(self.dir / "firewall" / "after.json"), {"remaining": []})

    def test_the_watchdog_is_stopped_by_its_handle_only_after_a_clean_sweep(self):
        class Proc:
            pid, returncode = 7777, None
            terminated = 0

            def poll(self):
                return self.returncode

            def terminate(self):
                Proc.terminated += 1
                self.returncode = 1

            def wait(self, timeout=None):
                return self.returncode

        class Live(firewall.DryRunBackend):
            dry_run = False

        fw_dir = self.dir / "firewall"
        fw = firewall.Firewall("u1-20261225t000000z", fw_dir, Live(fw_dir))
        self.assertTrue(fw.start_watchdog(2_000_000_000.0, popen=lambda argv, **kw: Proc())["started"])
        fw.cut(0, "C:/runs/players/p1/Game.exe")
        fw.backend.fail_remove.add(firewall.rule_names("u1-20261225t000000z", 0)[1])
        dirty = runner.firewall_end(fw)
        kept = runner.stop_watchdog_if_clean(fw, dirty)
        self.assertEqual((kept["stopped"], kept["kept"], Proc.terminated), (False, True, 0))
        fw.backend.fail_remove.clear()
        clean = runner.firewall_end(fw)
        self.assertTrue(runner.is_clean_end(clean), clean)
        stop = runner.stop_watchdog_if_clean(fw, clean)
        self.assertEqual((stop["stopped"], stop["kept"], stop["pid"], Proc.terminated), (True, False, 7777, 1))
        rows = util.read_ndjson(fw_dir / firewall.RULES_LOG)
        self.assertEqual([(r.get("phase"), r.get("pid")) for r in rows if r["event"] == "watchdog"],
                         [("start", 7777), ("stopped", 7777)])

    def test_the_dry_run_records_the_watchdog_stop(self):
        cfg = config.LabConfig(workspace=self.dir, runs_root=self.dir / "runs")
        with mock.patch.object(firewall.subprocess, "Popen", _forbid("a watchdog process")):
            doc = runner.dry_run(cfg, "G5CAL")
        self.assertTrue(doc["ok"], doc["problems"])
        stop = doc["churn"]["watchdog_stop"]
        self.assertEqual((stop["stopped"], stop["kept"], stop["dry_run"], stop["pid"]), (False, False, True, None))

    def test_a_cut_without_a_firewall_is_a_failed_record(self):
        cut, restore = runner.fw_callbacks(None, lambda i: "x", lambda: 0.0)
        self.assertFalse(cut({"client": 0})["ok"])
        self.assertFalse(restore({"client": 0})["ok"])


class WatchdogDeadlineTests(unittest.TestCase):
    # This host's wall clock runs up to 17 % fast against the monotonic clock the run is timed on (lab/util.py mono).
    FAST = 1.17

    def test_the_cut_cells_deadline_survives_a_17_percent_fast_wall_clock(self):
        launch = 1_800_000_000.0
        for sid in ("G5U1", "G5U3", "G5CAL"):
            with self.subTest(cell=sid):
                sc = runner.scenarios.load(sid)
                planned = (float(sc["join_timeout_s"]) + float(sc["start_delay_s"]) + float(sc["duration_s"])
                           + float(sc.get("finish_grace_s", 20)))
                inputs = runner.watchdog_deadline(sc, launch)
                self.assertEqual(inputs["planned_s"], planned)
                # the planned wall end on a 17 % fast clock, plus the 120 s tail
                self.assertGreater(inputs["deadline_epoch"], launch + self.FAST * planned + 120.0)
                # and so after the last cut of the cell ends, however late the join came within its timeout
                last_end = max(d["end_s"] for d in sc["churn_schedule"])
                worst = launch + self.FAST * (float(sc["join_timeout_s"]) + float(sc["start_delay_s"]) + last_end)
                self.assertGreater(inputs["deadline_epoch"], worst)
                self.assertEqual(inputs["clock_margin"], runner.WATCHDOG_CLOCK_MARGIN)
                self.assertGreater(runner.WATCHDOG_CLOCK_MARGIN, self.FAST)

    def test_the_formula_inputs_are_recorded(self):
        with tempfile.TemporaryDirectory() as tmp:
            cfg = config.LabConfig(workspace=Path(tmp), runs_root=Path(tmp) / "runs")
            with mock.patch.object(firewall.subprocess, "Popen", _forbid("a watchdog process")):
                doc = runner.dry_run(cfg, "G5U1")
        wd = doc["churn"]["watchdog"]
        self.assertTrue(wd["dry_run"])
        f = wd["formula"]
        for key in ("launch_epoch", "join_timeout_s", "start_delay_s", "duration_s", "finish_grace_s", "planned_s",
                    "clock_margin", "tail_s", "deadline_epoch", "rule"):
            self.assertIn(key, f)
        self.assertEqual(wd["deadline_epoch"], f["deadline_epoch"])
        self.assertAlmostEqual(f["deadline_epoch"], f["launch_epoch"] + f["clock_margin"] * f["planned_s"] + f["tail_s"])


class TablesTests(unittest.TestCase):
    def test_thresholds_summarise_a_churn_cell_in_one_row(self):
        text = thresholds.render()
        rows = [line for line in text.splitlines() if line.startswith("| G5U1 | 900 |")]
        self.assertEqual(len(rows), 1)
        self.assertIn("30 drops", rows[0])
        self.assertIn("offline 12", rows[0])
        self.assertNotIn("firewall_cut at", rows[0])
        leave = [line for line in text.splitlines() if line.startswith("| G5U2 | 1000 |")]
        self.assertIn("relaunch 6", leave[0])

    def test_failsum_places_every_churn_check(self):
        for check in ("churn_schedule", "firewall_clean", "cut_silence", "churn_observers"):
            self.assertIn(check, analyze.CHECKS)
            self.assertIn(failsum.LAYER_BY_CHECK.get(check), ("harness", "server"), check)


if __name__ == "__main__":
    unittest.main(verbosity=1)
