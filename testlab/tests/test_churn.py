"""Unit tests for the G5 churn family (lab/churn.py, testlab/docs/G5-CHURN.md): the five shipped
cells against the pre-registration table (rpg-mmo-server
backend/docs/measurements/2026-12-21-g5-unity-churn-prereg.md section 4), the expansion's
refusals and idempotence, relaunch plans, player copies over a fake build tree, and the driver on a
virtual clock. Stdlib only; no stack, no Unity, no firewall.

    python3 -B testlab/tests/test_churn.py
"""

from __future__ import annotations

import copy
import json
import os
import sys
import tempfile
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))

from lab import churn, scenarios  # noqa: E402

# Pre-registration section 4, written out independently of the scenario files:
# id: (cell, mechanism, clients, cycle_s, offsets_s, drops per client, offline / relaunch s, duration_s)
PREREG = {
    "G5CAL": ("cal", "firewall_cut", 1, 75, [0], 3, 12, 300),
    "G5U0": ("u0", "none", 3, 75, [0, 25, 50], 10, None, 900),
    "G5U1": ("u1", "firewall_cut", 3, 75, [0, 25, 50], 10, 12, 900),
    "G5U2": ("u2", "leave_relaunch", 3, 90, [0, 30, 60], 10, 6, 1000),
    "G5U3": ("u3", "firewall_cut", 3, 90, [0, 30, 60], 5, 25, 600),
}
CONNECTED_S = 15
ENGAGED_S = 10
SUITE = ["G5CAL", "G5U0", "G5U1", "G5U2", "G5U3"]


def _base(**churn_kw):
    block = {"cell": "t", "mechanism": "firewall_cut", "clients": [0, 1, 2], "cycle_s": 75,
             "offsets_s": [0, 25, 50], "drops_per_client": 2, "connected_s": 15, "offline_s": 12,
             "engaged_s": 10, "relaunch_after_s": 6}
    block.update(churn_kw)
    sc = copy.deepcopy(scenarios.DEFAULTS)
    sc.update({"schema": "rpg.testlab.scenario.v1", "id": "T", "version": 1, "title": "t", "clients": 3,
               "duration_s": 300, "assertions": [{"id": "a", "check": "clients_in_world"}], "_path": "t.json",
               "churn": block})
    return sc


class ShippedCellTests(unittest.TestCase):
    def test_every_cell_matches_the_preregistration_table(self):
        for sid, (cell, mech, n, cycle, offsets, drops, off, duration) in PREREG.items():
            with self.subTest(sid=sid):
                sc = scenarios.load(sid)
                self.assertTrue(sc["_churn_expanded"])
                self.assertEqual(sc["churn"]["cell"], cell)
                self.assertEqual(sc["churn"]["mechanism"], mech)
                self.assertEqual(sc["clients"], n)
                self.assertEqual(sc["duration_s"], duration)
                self.assertEqual(sc["map"], "map_01")
                self.assertIs(sc["player_copies"], True)
                self.assertEqual(sc["join_timeout_s"], 120)
                self.assertNotIn("server_env", sc)        # enemy AI as shipped, no S17 override
                self.assertIsNone(sc["repeat_cycle_s"])
                sched = sc["churn_schedule"]
                self.assertEqual(len(sched), n * drops)
                expected = []
                for j in range(n):
                    for k in range(1, drops + 1):
                        at = offsets[j] + (k - 1) * cycle + CONNECTED_S
                        end = at + off if off is not None else at
                        expected.append((j, k, float(at), float(end), mech, "engaged" if k % 2 else "idle"))
                got = sorted((d["client"], d["drop"], d["at_s"], d["end_s"], d["mechanism"], d["context"]) for d in sched)
                self.assertEqual(got, sorted(expected))
                self.assertEqual([d["at_s"] for d in sched], sorted(d["at_s"] for d in sched))

    def test_named_drop_times(self):
        def at(sid, client, drop):
            return next(d for d in scenarios.load(sid)["churn_schedule"]
                        if d["client"] == client and d["drop"] == drop)
        self.assertEqual(at("G5U1", 2, 10)["at_s"], 740.0)      # 50 + 9 * 75 + 15
        self.assertEqual(at("G5U1", 2, 10)["end_s"], 752.0)
        self.assertEqual(at("G5CAL", 0, 3)["at_s"], 165.0)      # 0 + 2 * 75 + 15
        self.assertEqual(at("G5U2", 2, 10)["end_s"], 891.0)     # 60 + 9 * 90 + 15 + 6
        self.assertEqual(at("G5U3", 1, 5)["end_s"], 430.0)      # 30 + 4 * 90 + 15 + 25
        self.assertEqual(at("G5U0", 1, 1)["at_s"], 40.0)

    def test_cut_cells_have_one_disruption_per_drop(self):
        for sid in ("G5CAL", "G5U1", "G5U3"):
            sc = scenarios.load(sid)
            cuts = [d for d in sc["disruptions"] if d["kind"] == "firewall_cut"]
            self.assertEqual(len(cuts), len(sc["churn_schedule"]), sid)
            self.assertEqual(len(cuts), len(sc["disruptions"]), sid)
            for d in cuts:
                self.assertEqual(set(d), {"kind", "at_s", "client", "drop", "offline_s", "context"})
                self.assertEqual(d["offline_s"], float(PREREG[sid][6]))

    def test_engaged_drops_add_casts_before_the_drop(self):
        for sid in PREREG:
            sc = scenarios.load(sid)
            for i in range(sc["clients"]):
                plan = scenarios.client_plan(sc, i, "r")
                casts = [a for a in plan["actions"] if a["kind"] == "cast_nearest_enemy"]
                engaged = [d for d in sc["churn_schedule"] if d["client"] == i and d["context"] == "engaged"]
                self.assertEqual(len(casts), len(engaged), (sid, i))
                for a, d in zip(sorted(casts, key=lambda a: a["t0"]), sorted(engaged, key=lambda d: d["at_s"])):
                    self.assertEqual((a["t0"], a["t1"], a["interval_s"]), (d["at_s"] - ENGAGED_S, d["at_s"], 1.0))
                self.assertEqual(plan["steps"], [])

    def test_control_has_the_casts_and_no_disruption(self):
        u0, u1 = scenarios.load("G5U0"), scenarios.load("G5U1")
        self.assertEqual(u0["disruptions"], [])
        self.assertEqual(len(u0["churn_schedule"]), 30)
        for i in range(3):
            self.assertEqual(scenarios.client_plan(u0, i, "r")["actions"], scenarios.client_plan(u1, i, "r")["actions"])
        self.assertNotIn("firewall_clean", {a["check"] for a in u0["assertions"]})

    def test_leave_cell_quits_at_each_drop(self):
        sc = scenarios.load("G5U2")
        self.assertEqual(len([d for d in sc["disruptions"] if d["kind"] == "leave_relaunch"]), 30)
        for d in sc["disruptions"]:
            self.assertEqual(set(d), {"kind", "at_s", "client", "drop", "relaunch_after_s", "context"})
            self.assertEqual(d["relaunch_after_s"], 6.0)
        for i in range(3):
            quits = [a for a in scenarios.client_plan(sc, i, "r")["actions"] if a["kind"] == "quit"]
            want = [d["at_s"] for d in sc["churn_schedule"] if d["client"] == i]
            self.assertEqual([a["t0"] for a in quits], want)
            self.assertTrue(all(a["t1"] == a["t0"] for a in quits))

    def test_assertions_per_cell(self):
        common = {"clients_in_world", "server_alive", "server_tick", "churn_schedule", "churn_observers"}
        for sid in PREREG:
            sc = scenarios.load(sid)
            checks = {a["check"] for a in sc["assertions"]}
            cut = PREREG[sid][1] == "firewall_cut"
            self.assertEqual(checks, common | ({"firewall_clean", "cut_silence"} if cut else set()), sid)
            obs = next(a for a in sc["assertions"] if a["check"] == "churn_observers")
            self.assertEqual(obs["max_gap_ms"], 250)

    def test_suite_runs_the_cells_in_window_order(self):
        suites = json.loads((Path(scenarios.SCENARIO_DIR).parent / "suites.json").read_text(encoding="utf-8"))
        self.assertEqual(suites["g5-churn"], SUITE)


class ExpandTests(unittest.TestCase):
    def _refused(self, sc):
        with self.assertRaises(scenarios.ScenarioError):
            churn.expand(sc)

    def test_idempotent(self):
        sc = churn.expand(_base())
        once = copy.deepcopy(sc)
        self.assertEqual(churn.expand(sc), once)
        scenarios.validate(sc)
        loaded = scenarios.load("G5U1")
        again = churn.expand(copy.deepcopy(loaded))
        self.assertEqual(again, loaded)

    def test_scenario_without_churn_is_untouched(self):
        sc = _base()
        del sc["churn"]
        before = copy.deepcopy(sc)
        self.assertEqual(churn.expand(sc), before)
        self.assertNotIn("_churn_expanded", scenarios.load("S08"))

    def test_existing_actions_and_disruptions_are_kept(self):
        sc = _base(clients=[1], offsets_s=[0])
        sc["client_defaults"] = {"steps": [], "actions": [{"kind": "jump", "t0": 1, "t1": 2}]}
        sc["disruptions"] = [{"kind": "debug_kill", "at_s": 200, "client": 0}]
        churn.expand(sc)
        self.assertEqual(sc["disruptions"][0]["kind"], "debug_kill")
        kinds = [a["kind"] for a in scenarios.client_plan(sc, 1, "r")["actions"]]
        self.assertEqual(kinds, ["jump", "cast_nearest_enemy"])
        self.assertEqual([a["kind"] for a in scenarios.client_plan(sc, 0, "r")["actions"]], ["jump"])

    def test_overlapping_windows_are_refused(self):
        self._refused(_base(offsets_s=[0, 10, 50]))           # [15, 27] and [25, 37]
        self._refused(_base(offsets_s=[0, 12, 50]))           # touching at 27 s
        self._refused(_base(cycle_s=10, clients=[0], offsets_s=[0]))   # one client's own drops
        churn.expand(_base(offsets_s=[0, 13, 50]))            # [15, 27] and [28, 40]

    def test_duration_refusals(self):
        # Cut: last drop client 2 drop 2 at 50 + 75 + 15 = 140, end 152; 152 + 30 + 10 = 192.
        churn.expand(_base(clients=[0, 1, 2]) | {"duration_s": 192})
        sc = _base()
        sc["duration_s"] = 191
        self._refused(sc)
        # Leave: end 140 + 6 = 146; 146 + 40 = 186.
        sc = _base(mechanism="leave_relaunch")
        sc["duration_s"] = 186
        churn.expand(sc)
        sc = _base(mechanism="leave_relaunch")
        sc["duration_s"] = 185
        self._refused(sc)

    def test_parameter_refusals(self):
        self._refused(_base(mechanism="kill_by_image"))
        self._refused(_base(clients=[0, 1, 3]))
        self._refused(_base(clients=[0, 0, 1]))
        self._refused(_base(offsets_s=[0, 25]))
        self._refused(_base(cycle_s=0))
        self._refused(_base(connected_s=0))
        self._refused(_base(offline_s=0))
        self._refused(_base(mechanism="leave_relaunch", relaunch_after_s=0))
        self._refused(_base(engaged_s=16))
        self._refused(_base(drops_per_client=0))
        self._refused(_base(cell=""))
        sc = _base()
        sc["repeat_cycle_s"] = 75
        self._refused(sc)
        # offline_s is not needed by a leave or the control cell
        churn.expand(_base(mechanism="none", offline_s=None))
        churn.expand(_base(mechanism="leave_relaunch", offline_s=None))

    def test_validate_checks_the_churn_disruption_client(self):
        sc = churn.expand(_base())
        scenarios.validate(sc)
        sc["disruptions"][0]["client"] = 3
        with self.assertRaises(scenarios.ScenarioError):
            scenarios.validate(sc)
        sc = _base(mechanism="leave_relaunch")
        churn.expand(sc)
        sc["disruptions"][0].pop("client")
        with self.assertRaises(scenarios.ScenarioError):
            scenarios.validate(sc)


class RelaunchPlanTests(unittest.TestCase):
    def test_drops_everything_at_or_before_now(self):
        sc = scenarios.load("G5U2")
        plan = scenarios.client_plan(sc, 0, "r")
        # Client 0 quits at 15, 105, ...; relaunch of drop 1 at 21 s.
        out = churn.relaunch_plan(plan, 21.0)
        self.assertTrue(all(a["t0"] > 21.0 for a in out["actions"]))
        self.assertEqual(len(out["actions"]), len(plan["actions"]) - 2)   # drop 1's cast and quit
        self.assertEqual(out["actions"][0]["kind"], "quit")             # drop 2 is idle: next is its quit at 105
        self.assertEqual(out["actions"][0]["t0"], 105.0)
        self.assertEqual(len(plan["actions"]), 15)                      # the original plan is not changed

    def test_boundary_and_steps(self):
        plan = {"steps": [{"t0": 0.0, "t1": 5.0, "mode": "idle"}, {"t0": 10.0, "t1": 12.0, "mode": "idle"}],
                "actions": [{"kind": "quit", "t0": 10.0}, {"kind": "quit", "t0": 10.5}], "run_id": "r"}
        out = churn.relaunch_plan(plan, 10.0)
        self.assertEqual(out["steps"], [])
        self.assertEqual([a["t0"] for a in out["actions"]], [10.5])
        self.assertEqual(out["run_id"], "r")


class PlayerCopyTests(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.root = Path(self.tmp.name)
        self.build = self.root / "build"
        (self.build / "Game_Data" / "Managed").mkdir(parents=True)
        self.exe = self.build / "Game.exe"
        self.exe.write_bytes(b"exe-v1")
        (self.build / "Game_Data" / "Managed" / "NDC.TestLab.dll").write_bytes(b"dll-v1")
        (self.build / "UnityPlayer.dll").write_bytes(b"player")
        self.runs = self.root / "runs"

    def tearDown(self):
        self.tmp.cleanup()

    def test_copies_with_equal_hashes_then_reuse(self):
        first = churn.player_copies(self.exe, self.runs, 3)
        self.assertEqual([c["client"] for c in first], [0, 1, 2])
        self.assertTrue(all(c["copied"] for c in first))
        self.assertEqual(len({(c["exe_sha256"], c["testlab_sha256"]) for c in first}), 1)
        self.assertEqual(len({c["exe"] for c in first}), 3)
        for i, c in enumerate(first):
            self.assertEqual(Path(c["exe"]), (self.runs / "players" / f"p{i + 1}" / "Game.exe").resolve())
            self.assertTrue((Path(c["exe"]).parent / "UnityPlayer.dll").exists())
        marker = self.runs / "players" / "p2" / "keep.txt"
        marker.write_text("x")
        again = churn.player_copies(self.exe, self.runs, 3)
        self.assertFalse(any(c["copied"] for c in again))
        self.assertTrue(marker.exists())

    def test_only_the_mismatching_copy_is_recopied(self):
        churn.player_copies(self.exe, self.runs, 3)
        (self.runs / "players" / "p1" / "keep.txt").write_text("x")
        (self.runs / "players" / "p2" / "Game_Data" / "Managed" / "NDC.TestLab.dll").write_bytes(b"stale")
        out = churn.player_copies(self.exe, self.runs, 3)
        self.assertEqual([c["copied"] for c in out], [False, True, False])
        self.assertTrue((self.runs / "players" / "p1" / "keep.txt").exists())
        self.assertEqual((self.runs / "players" / "p2" / "Game_Data" / "Managed" / "NDC.TestLab.dll").read_bytes(), b"dll-v1")

    def test_new_build_recopies_every_copy(self):
        churn.player_copies(self.exe, self.runs, 2)
        self.exe.write_bytes(b"exe-v2")
        out = churn.player_copies(self.exe, self.runs, 2)
        self.assertEqual([c["copied"] for c in out], [True, True])
        self.assertEqual((self.runs / "players" / "p1" / "Game.exe").read_bytes(), b"exe-v2")

    def test_remaining_mismatch_is_refused(self):
        real = churn.shutil.copytree

        def bad_copy(src, dst, *a, **kw):
            out = real(src, dst, *a, **kw)
            (Path(dst) / "Game.exe").write_bytes(b"tampered")
            return out
        churn.shutil.copytree = bad_copy
        try:
            with self.assertRaises(churn.ChurnError):
                churn.player_copies(self.exe, self.runs, 1)
        finally:
            churn.shutil.copytree = real

    def test_build_without_testlab_dll_is_refused(self):
        os.remove(self.build / "Game_Data" / "Managed" / "NDC.TestLab.dll")
        with self.assertRaises(churn.ChurnError):
            churn.player_copies(self.exe, self.runs, 1)

    def test_copies_inside_the_build_are_refused(self):
        with self.assertRaises(churn.ChurnError):
            churn.player_copies(self.exe, self.build, 1)


class _Fake:
    """Driver callbacks that log every call; `exits` maps (client, drop) to the scenario time the
    process is seen gone (absent: it never exits)."""

    def __init__(self, exits=None, fail_cut=()):
        self.calls, self.exits, self.fail_cut, self.now = [], exits or {}, set(fail_cut), 0.0

    def cut(self, d):
        self.calls.append(("cut", d["client"], d["drop"], self.now))
        if (d["client"], d["drop"]) in self.fail_cut:
            raise OSError("New-NetFirewallRule failed")
        return {"ok": True, "rules": [f"g5unity-t-p{d['client'] + 1}-out", f"g5unity-t-p{d['client'] + 1}-in"],
                "mono": 1000.0 + self.now}

    def restore(self, d):
        self.calls.append(("restore", d["client"], d["drop"], self.now))
        return {"ok": True}

    def relaunch(self, d):
        self.calls.append(("relaunch", d["client"], d["drop"], self.now))
        return {"ok": True, "pid": 4000 + d["client"] * 100 + d["drop"]}

    def exited(self, d):
        t = self.exits.get((d["client"], d["drop"]))
        return t is not None and self.now >= t


def _drive(sc, fake, step=0.5, end=None):
    drv = churn.ChurnDriver(sc["churn_schedule"], cut=fake.cut, restore=fake.restore,
                            relaunch=fake.relaunch, exited=fake.exited)
    t, end = 0.0, end if end is not None else float(sc["duration_s"])
    while t <= end and not drv.done():
        fake.now = t
        drv.tick(t)
        t = round(t + step, 6)
    return drv


class DriverTests(unittest.TestCase):
    def test_cut_cell_on_a_virtual_clock(self):
        sc = scenarios.load("G5U1")
        fake = _Fake()
        drv = _drive(sc, fake)
        self.assertTrue(drv.done())
        cuts = [r for r in drv.records if r["kind"] == "firewall_cut"]
        restores = [r for r in drv.records if r["kind"] == "firewall_restore"]
        self.assertEqual((len(cuts), len(restores)), (30, 30))
        for r in cuts:
            self.assertEqual(r["st"], r["at_s"])
            self.assertTrue(r["ok"])
            self.assertEqual(len(r["rules"]), 2)
            self.assertEqual(r["mono"], 1000.0 + r["st"])
            self.assertIsNone(r["error"])
            self.assertIn(r["context"], ("engaged", "idle"))
        for r in restores:
            self.assertTrue(r["ok"])
            self.assertEqual(r["elapsed_s"], 12.0)
        last = next(r for r in cuts if r["client"] == 2 and r["drop"] == 10)
        self.assertEqual(last["at_s"], 740.0)
        self.assertEqual([c for c in fake.calls if c[1:3] == (2, 10)],
                         [("cut", 2, 10, 740.0), ("restore", 2, 10, 752.0)])
        self.assertEqual(sum(1 for c in fake.calls if c[0] == "relaunch"), 0)

    def test_failed_cut_is_recorded_and_still_restored(self):
        sc = scenarios.load("G5CAL")
        fake = _Fake(fail_cut={(0, 2)})
        drv = _drive(sc, fake)
        self.assertTrue(drv.done())
        bad = next(r for r in drv.records if r["kind"] == "firewall_cut" and r["drop"] == 2)
        self.assertFalse(bad["ok"])
        self.assertIn("New-NetFirewallRule failed", bad["error"])
        self.assertEqual(len([r for r in drv.records if r["kind"] == "firewall_restore"]), 3)

    def test_tick_returns_only_new_records(self):
        sc = scenarios.load("G5CAL")
        fake = _Fake()
        drv = churn.ChurnDriver(sc["churn_schedule"], cut=fake.cut, restore=fake.restore,
                                relaunch=fake.relaunch, exited=fake.exited)
        self.assertEqual(drv.tick(14.9), [])
        self.assertEqual([r["kind"] for r in drv.tick(15.0)], ["firewall_cut"])
        self.assertEqual(drv.tick(16.0), [])
        self.assertEqual([r["kind"] for r in drv.tick(27.0)], ["firewall_restore"])
        self.assertFalse(drv.done())
        self.assertEqual(len(drv.records), 2)

    def test_a_cut_is_timed_when_its_callback_returns(self):
        # fw.cut runs one PowerShell call (1-3 s on Windows PowerShell 5.1): the record's st is the instant the call
        # returned (the block is in place), tick_st the tick that started it; validity 1 is graded on st.
        sc = scenarios.load("G5CAL")
        now = [0.0]

        def slow_cut(d):
            now[0] += 2.5
            return {"ok": True, "rules": ["g5unity-t-p1-out", "g5unity-t-p1-in"]}

        drv = churn.ChurnDriver(sc["churn_schedule"][:1], cut=slow_cut, restore=lambda d: {"ok": True},
                                relaunch=None, exited=None, clock=lambda: now[0])
        at = sc["churn_schedule"][0]["at_s"]
        now[0] = at + 0.1
        rec = drv.tick(at + 0.1)[0]
        self.assertEqual((rec["tick_st"], rec["st"]), (at + 0.1, at + 2.6))
        end = sc["churn_schedule"][0]["end_s"]
        now[0] = end
        restore = drv.tick(end)[0]
        self.assertAlmostEqual(restore["elapsed_s"], end - (at + 2.6))

    def test_without_a_clock_the_cut_is_timed_at_its_tick(self):
        sc = scenarios.load("G5CAL")
        drv = churn.ChurnDriver(sc["churn_schedule"][:1], cut=lambda d: {"ok": True}, restore=lambda d: {"ok": True},
                                relaunch=None, exited=None)
        at = sc["churn_schedule"][0]["at_s"]
        rec = drv.tick(at + 0.2)[0]
        self.assertEqual((rec["tick_st"], rec["st"]), (at + 0.2, at + 0.2))

    def test_leave_cell_waits_for_exit_and_relaunches_at_end(self):
        sc = scenarios.load("G5U2")
        exits = {(d["client"], d["drop"]): d["at_s"] + 1.5 for d in sc["churn_schedule"]}
        exits[(1, 3)] = 225 + 9.0       # drop at 30 + 2 * 90 + 15; exits after the planned relaunch at 231
        fake = _Fake(exits=exits)
        drv = _drive(sc, fake)
        self.assertTrue(drv.done())
        recs = [r for r in drv.records if r["kind"] == "leave_relaunch"]
        self.assertEqual(len(recs), 30)
        self.assertEqual(len(drv.records), 30)
        for r in recs:
            self.assertTrue(r["exited"])
            self.assertTrue(r["relaunched"])
            self.assertNotIn("ok", r)
            self.assertEqual(r["pid"], 4000 + r["client"] * 100 + r["drop"])
        normal = next(r for r in recs if (r["client"], r["drop"]) == (0, 1))
        self.assertEqual((normal["at_s"], normal["exit_st"], normal["relaunch_st"]), (15.0, 16.5, 21.0))
        late = next(r for r in recs if (r["client"], r["drop"]) == (1, 3))
        self.assertEqual((late["at_s"], late["exit_st"], late["relaunch_st"]), (225.0, 234.0, 234.0))
        self.assertEqual(sum(1 for c in fake.calls if c[0] in ("cut", "restore")), 0)

    def test_leave_that_never_exits_is_recorded_not_relaunched(self):
        sc = scenarios.load("G5U2")
        exits = {(d["client"], d["drop"]): d["at_s"] + 1.0 for d in sc["churn_schedule"]}
        del exits[(2, 4)]
        fake = _Fake(exits=exits)
        drv = _drive(sc, fake)
        self.assertTrue(drv.done())
        stuck = next(r for r in drv.records if (r["client"], r["drop"]) == (2, 4))
        at = 60 + 3 * 90 + 15
        self.assertEqual(stuck["at_s"], float(at))
        self.assertIs(stuck["exited"], False)
        self.assertIs(stuck["relaunched"], False)
        self.assertIsNone(stuck["relaunch_st"])
        self.assertNotIn(("relaunch", 2, 4), [c[:3] for c in fake.calls])
        # The timeout is 20 s after at_s, not before.
        drv2 = churn.ChurnDriver([d for d in sc["churn_schedule"] if (d["client"], d["drop"]) == (2, 4)],
                                 cut=fake.cut, restore=fake.restore, relaunch=fake.relaunch, exited=lambda d: False)
        self.assertEqual(drv2.tick(at + 19.9), [])
        self.assertEqual(len(drv2.tick(at + 20.0)), 1)
        self.assertTrue(drv2.done())

    def test_control_cell_drives_nothing(self):
        sc = scenarios.load("G5U0")
        fake = _Fake()
        drv = _drive(sc, fake)
        self.assertTrue(drv.done())
        self.assertEqual(drv.records, [])
        self.assertEqual(fake.calls, [])


if __name__ == "__main__":
    unittest.main(verbosity=2)
