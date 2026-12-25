"""Unit tests for the four G5 churn checks (churn_schedule, firewall_clean, cut_silence, churn_observers) against
synthetic evidence: PASS and FAIL cases, missing evidence, and the loading of the extra evidence files.

    python3 -B testlab/tests/test_churn_checks.py
"""

from __future__ import annotations

import json
import sys
import tempfile
import unittest
from pathlib import Path
from unittest import mock

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
sys.path.insert(0, str(Path(__file__).resolve().parent))

from lab import analyze  # noqa: E402

CLIENT_T0 = 100.0       # a client's realtime at scenario time 0
CYCLE_S, CONNECTED_S = 75.0, 15.0
DURATION_S = 300.0


def _drop(client, k, at, end, mech, context=None):
    return {"client": client, "drop": k, "at_s": at, "end_s": end, "mechanism": mech,
            "context": context or ("engaged" if k % 2 else "idle")}


class Cell:
    """A synthetic churn cell: schedule, per-client events and snapshots, disruption records and firewall evidence.
    Every field a test breaks is a plain attribute, so a case changes one thing at a time."""

    def __init__(self, mech="firewall_cut", clients=(0, 1, 2), offsets=(0.0, 25.0, 50.0), drops=2, offline=12.0,
                 relaunch_after=6.0, duration=DURATION_S):
        self.mech, self.clients, self.duration = mech, list(clients), duration
        self.schedule = []
        for j, client in enumerate(self.clients):
            for k in range(1, drops + 1):
                at = offsets[j] + (k - 1) * CYCLE_S + CONNECTED_S
                end = {"firewall_cut": at + offline, "leave_relaunch": at + relaunch_after, "none": at}[mech]
                self.schedule.append(_drop(client, k, at, end, mech))
        self.schedule.sort(key=lambda d: (d["at_s"], d["client"], d["drop"]))
        self.events = {c: [{"t": CLIENT_T0, "st": 0.0, "event": "scenario_start"},
                           {"t": CLIENT_T0 + 1, "st": 1.0, "event": "in_world", "user_id": f"u{c}"}]
                       for c in self.clients}
        self.snapshots = {c: self._snapshots(c) for c in self.clients}
        self.disruptions, self.rules, self.after = [], [], {"remaining": []}
        for d in self.schedule:
            if mech == "firewall_cut":
                self._cut(d)
            elif mech == "leave_relaunch":
                self._leave(d)

    # ---- evidence builders
    def _snapshots(self, client, rate=15.0):
        """Realtime receive times, no snapshot from 0.5 s after a cut until 3 s after it ends (the rejoin)."""
        quiet = [(d["at_s"] + 0.5, d["end_s"] + 3.0) for d in self.schedule if d["client"] == client
                 and self.mech != "none"]
        out, st = [], 1.0
        while st < self.duration:
            if not any(q0 <= st < q1 for q0, q1 in quiet):
                out.append({"t": round(CLIENT_T0 + st, 4)})
            st += 1.0 / rate
        return out

    def rule_names(self, d):
        return [f"g5unity-u1-x-p{d['client'] + 1}-out", f"g5unity-u1-x-p{d['client'] + 1}-in"]

    def _cut(self, d):
        names = self.rule_names(d)
        self.disruptions.append({"kind": "firewall_cut", "client": d["client"], "drop": d["drop"], "at_s": d["at_s"],
                                 "st": d["at_s"] + 0.1, "mono": 1.0, "ok": True, "rules": names, "error": None,
                                 "context": d["context"]})
        self.disruptions.append({"kind": "firewall_restore", "client": d["client"], "drop": d["drop"],
                                 "st": d["end_s"] + 0.1, "mono": 2.0, "ok": True,
                                 "elapsed_s": d["end_s"] - d["at_s"], "error": None})
        for n in names:
            self.rules.append({"event": "create", "name": n, "client": d["client"], "ok": True, "error": None})
        for n in names:
            self.rules.append({"event": "remove", "name": n, "client": d["client"], "ok": True, "error": None,
                               "elapsed_s": d["end_s"] - d["at_s"] + 0.2})
        self.events[d["client"]].append({"t": CLIENT_T0 + d["end_s"] + 2, "st": d["end_s"] + 2, "event": "reconnected"})

    def _leave(self, d):
        c = d["client"]
        self.events[c].append({"t": CLIENT_T0 + d["at_s"], "st": d["at_s"], "event": "quit_requested"})
        self.events[c].append({"t": 5.0, "st": d["end_s"] + 3, "event": "in_world", "user_id": f"u{c}"})
        self.disruptions.append({"kind": "leave_relaunch", "client": c, "drop": d["drop"], "at_s": d["at_s"],
                                 "exit_st": d["at_s"] + 1.5, "exited": True, "relaunch_st": d["end_s"],
                                 "relaunched": True, "pid": 4242, "context": d["context"]})

    def drop(self, client, k):
        return next(d for d in self.schedule if d["client"] == client and d["drop"] == k)

    def record(self, kind, client, k):
        return next(r for r in self.disruptions if r["kind"] == kind and r["client"] == client and r["drop"] == k)

    # ---- the evidence dict the analyzer reads
    def ev(self):
        clients = []
        for c in self.clients:
            clients.append({"index": c, "dir": Path(f"client-{c}"), "status": {}, "summary": None, "summaries": [],
                            "events": list(self.events[c]), "samples": [], "snapshots": list(self.snapshots[c]),
                            "inputs": [], "plan": {}, "logs": {}, "history": {}, "frames": []})
        return {"run_dir": Path("run"), "meta": {}, "clients": clients, "redis": {},
                "scenario": {"duration_s": self.duration, "clients": len(self.clients), "churn_schedule": self.schedule},
                "disruptions": list(self.disruptions),
                "firewall": {"rules": list(self.rules), "after": self.after}}


def _run(check, ev, **a):
    return analyze.CHECKS[check](ev, a)


class ChurnScheduleTests(unittest.TestCase):
    def test_every_drop_on_time_restored_passes(self):
        res = _run("churn_schedule", Cell().ev())
        self.assertEqual(res["status"], analyze.PASS, res)
        self.assertEqual(len(res["detail"]["drops"]), 6)
        self.assertTrue(all(r["valid"] for r in res["detail"]["drops"]))

    def test_a_cut_more_than_one_second_late_is_invalid(self):
        cell = Cell()
        cell.record("firewall_cut", 1, 2)["st"] = cell.drop(1, 2)["at_s"] + 1.5
        res = _run("churn_schedule", cell.ev())
        self.assertEqual(res["status"], analyze.FAIL)
        self.assertEqual(res["measured"]["invalid"], [(1, 2)])
        self.assertAlmostEqual(next(r for r in res["detail"]["drops"] if (r["client"], r["drop"]) == (1, 2))["cut_delay_s"], 1.5)

    def test_a_cut_within_one_second_passes(self):
        cell = Cell()
        cell.record("firewall_cut", 0, 1)["st"] = cell.drop(0, 1)["at_s"] + 0.9
        self.assertEqual(_run("churn_schedule", cell.ev())["status"], analyze.PASS)

    def test_a_cut_that_was_not_restored_is_invalid(self):
        cell = Cell()
        cell.disruptions.remove(cell.record("firewall_restore", 2, 1))
        res = _run("churn_schedule", cell.ev())
        self.assertEqual(res["status"], analyze.FAIL)
        self.assertEqual(res["measured"]["invalid"], [(2, 1)])

    def test_a_failed_restore_or_a_failed_cut_is_invalid(self):
        for kind in ("firewall_restore", "firewall_cut"):
            cell = Cell()
            rec = cell.record(kind, 0, 1)
            rec["ok"], rec["error"] = False, "denied"
            res = _run("churn_schedule", cell.ev())
            self.assertEqual(res["status"], analyze.FAIL, kind)

    def test_a_drop_without_any_record_is_invalid(self):
        cell = Cell()
        for r in [r for r in cell.disruptions if (r["client"], r["drop"]) == (1, 1)]:
            cell.disruptions.remove(r)
        res = _run("churn_schedule", cell.ev())
        self.assertEqual(res["status"], analyze.FAIL)
        self.assertEqual(res["measured"]["invalid"], [(1, 1)])

    def test_no_disruption_record_at_all_is_inconclusive(self):
        cell = Cell()
        cell.disruptions = []
        self.assertEqual(_run("churn_schedule", cell.ev())["status"], analyze.INCONCLUSIVE)

    def test_a_scenario_without_a_schedule_is_inconclusive(self):
        ev = Cell().ev()
        del ev["scenario"]["churn_schedule"]
        self.assertEqual(_run("churn_schedule", ev)["status"], analyze.INCONCLUSIVE)

    def test_a_cut_record_without_a_time_is_not_judged(self):
        cell = Cell()
        del cell.record("firewall_cut", 0, 1)["st"]
        self.assertEqual(_run("churn_schedule", cell.ev())["status"], analyze.INCONCLUSIVE)

    def test_the_control_cell_schedules_and_injects_nothing(self):
        res = _run("churn_schedule", Cell("none").ev())
        self.assertEqual(res["status"], analyze.PASS, res)
        self.assertIn("control", res["detail"]["drops"][0]["note"])

    def test_a_control_drop_that_was_injected_fails(self):
        cell = Cell("none")
        cell.disruptions.append({"kind": "firewall_cut", "client": 0, "drop": 1, "st": 15.0, "ok": True, "rules": []})
        self.assertEqual(_run("churn_schedule", cell.ev())["status"], analyze.FAIL)

    def test_leave_exited_relaunched_and_in_world_passes(self):
        res = _run("churn_schedule", Cell("leave_relaunch").ev())
        self.assertEqual(res["status"], analyze.PASS, res)
        self.assertIsNotNone(res["detail"]["drops"][0]["in_world_st"])

    def test_a_relaunch_without_in_world_is_invalid(self):
        cell = Cell("leave_relaunch")
        d = cell.drop(1, 2)
        cell.events[1] = [e for e in cell.events[1]
                          if not (e["event"] == "in_world" and e["st"] > d["at_s"] and e["st"] < d["at_s"] + 20)]
        res = _run("churn_schedule", cell.ev())
        self.assertEqual(res["status"], analyze.FAIL)
        self.assertEqual(res["measured"]["invalid"], [(1, 2)])
        self.assertIn("never reached in_world", res["detail"]["drops"][0 if False else
                      next(i for i, r in enumerate(res["detail"]["drops"]) if (r["client"], r["drop"]) == (1, 2))]["problems"][0])

    def test_a_leave_that_never_relaunched_or_never_exited_is_invalid(self):
        for field in ("relaunched", "exited"):
            cell = Cell("leave_relaunch")
            cell.record("leave_relaunch", 0, 1)[field] = False
            self.assertEqual(_run("churn_schedule", cell.ev())["status"], analyze.FAIL, field)

    def test_a_leave_off_plan_by_more_than_a_second_is_invalid(self):
        cell = Cell("leave_relaunch")
        for e in cell.events[0]:
            if e["event"] == "quit_requested" and e["st"] == cell.drop(0, 1)["at_s"]:
                e["st"] += 2.0
        self.assertEqual(_run("churn_schedule", cell.ev())["status"], analyze.FAIL)

    def test_a_leave_without_a_quit_event_is_not_judged(self):
        cell = Cell("leave_relaunch")
        cell.events[0] = [e for e in cell.events[0] if e["event"] != "quit_requested"]
        self.assertEqual(_run("churn_schedule", cell.ev())["status"], analyze.INCONCLUSIVE)

    def test_an_unknown_mechanism_fails(self):
        ev = Cell().ev()
        ev["scenario"]["churn_schedule"][0]["mechanism"] = "kill"
        self.assertEqual(_run("churn_schedule", ev)["status"], analyze.FAIL)


class FirewallCleanTests(unittest.TestCase):
    def test_every_rule_removed_in_time_with_nothing_left_passes(self):
        res = _run("firewall_clean", Cell().ev())
        self.assertEqual(res["status"], analyze.PASS, res)
        self.assertEqual(res["measured"], {"rules_created": 12, "rules_removed": 12, "remaining": 0, "failed_creates": 0})

    def test_a_rule_that_was_never_removed_fails(self):
        cell = Cell()
        gone = cell.rule_names(cell.drop(2, 2))[1]
        cell.rules = [r for r in cell.rules if not (r["event"] == "remove" and r["name"] == gone)]
        res = _run("firewall_clean", cell.ev())
        self.assertEqual(res["status"], analyze.FAIL)
        self.assertEqual(res["detail"]["unremoved"], [gone])

    def test_a_remove_that_failed_fails(self):
        cell = Cell()
        rm = next(r for r in cell.rules if r["event"] == "remove")
        rm["ok"], rm["error"] = False, "not found"
        self.assertEqual(_run("firewall_clean", cell.ev())["status"], analyze.FAIL)

    def test_a_leftover_rule_in_after_json_fails(self):
        cell = Cell()
        cell.after = {"remaining": ["g5unity-u1-x-p2-out"]}
        res = _run("firewall_clean", cell.ev())
        self.assertEqual(res["status"], analyze.FAIL)
        self.assertEqual(res["detail"]["remaining"], ["g5unity-u1-x-p2-out"])

    def test_a_removal_slower_than_offline_plus_two_seconds_fails(self):
        cell = Cell()
        for r in cell.rules:
            if r["event"] == "remove" and r["client"] == 1:
                r["elapsed_s"] = 12.0 + 2.5
                break
        res = _run("firewall_clean", cell.ev())
        self.assertEqual(res["status"], analyze.FAIL)
        self.assertTrue(res["detail"]["rules"][0 if False else 0] is not None)

    def test_a_removal_at_the_limit_passes(self):
        cell = Cell()
        for r in cell.rules:
            if r["event"] == "remove":
                r["elapsed_s"] = 14.0
        self.assertEqual(_run("firewall_clean", cell.ev())["status"], analyze.PASS)

    def test_a_missing_rule_log_of_a_cut_cell_fails(self):
        cell = Cell()
        cell.rules = []
        res = _run("firewall_clean", cell.ev())
        self.assertEqual(res["status"], analyze.FAIL)
        self.assertIn("rules.ndjson", res["detail"]["problems"][0])

    def test_a_missing_after_json_of_a_cut_cell_fails(self):
        cell = Cell()
        cell.after = None
        self.assertEqual(_run("firewall_clean", cell.ev())["status"], analyze.FAIL)

    def test_a_cut_naming_a_rule_that_was_not_created_fails(self):
        cell = Cell()
        cell.rules = [r for r in cell.rules if not (r["event"] == "create" and r["client"] == 0)]
        cell.rules = [r for r in cell.rules if not (r["event"] == "remove" and r["client"] == 0)]
        self.assertEqual(_run("firewall_clean", cell.ev())["status"], analyze.FAIL)

    def test_a_rolled_back_cut_keeps_its_own_place_in_the_pairing(self):
        # Drop 1 of client 0: the outbound rule was created, the inbound one failed, the outbound one was rolled back
        # (cut record rules [], created [out]). Drop 2 is a normal cut. The n-th create of a name pairs with the
        # n-th drop that created it, so the rollback's create/remove is drop 1's, not drop 2's.
        cell = Cell()
        d1, d2 = cell.drop(0, 1), cell.drop(0, 2)
        out, inn = cell.rule_names(d1)
        cut1 = cell.record("firewall_cut", 0, 1)
        cut1.update(ok=False, rules=[], created=[out], rolled_back=True, error=f"{inn}: denied")
        cell.record("firewall_cut", 0, 2)["created"] = [out, inn]
        cell.disruptions.remove(cell.record("firewall_restore", 0, 1))
        others = [r for r in cell.rules if r["client"] != 0]
        mine = [{"event": "create", "name": out, "client": 0, "ok": True, "error": None},
                {"event": "create", "name": inn, "client": 0, "ok": False, "error": "denied"},
                {"event": "remove", "name": out, "client": 0, "ok": True, "error": None, "elapsed_s": 0.0}]
        for n in (out, inn):
            mine.append({"event": "create", "name": n, "client": 0, "ok": True, "error": None})
        for n in (out, inn):
            mine.append({"event": "remove", "name": n, "client": 0, "ok": True, "error": None,
                         "elapsed_s": d2["end_s"] - d2["at_s"] + 0.2})
        cell.rules = mine + others
        res = _run("firewall_clean", cell.ev())
        self.assertEqual(res["status"], analyze.PASS, res)
        self.assertEqual(res["measured"]["failed_creates"], 1)
        self.assertEqual([r["drop"] for r in res["detail"]["rules"] if r["rule"] == out], [(0, 1), (0, 2)])
        self.assertEqual([r["drop"] for r in res["detail"]["rules"] if r["rule"] == inn], [(0, 2)])
        # the rolled-back cut still fails its drop in churn_schedule
        self.assertEqual(_run("churn_schedule", cell.ev())["measured"]["invalid"], [(0, 1)])

    def test_a_cut_record_without_created_falls_back_to_its_rules(self):
        cell = Cell()
        for r in cell.disruptions:
            r.pop("created", None)
        self.assertEqual(_run("firewall_clean", cell.ev())["status"], analyze.PASS)

    def test_a_removal_without_elapsed_is_not_judged(self):
        cell = Cell()
        for r in cell.rules:
            if r["event"] == "remove":
                del r["elapsed_s"]
        self.assertEqual(_run("firewall_clean", cell.ev())["status"], analyze.INCONCLUSIVE)

    def test_a_cell_without_a_cut_touches_no_rule(self):
        cell = Cell("none")
        res = _run("firewall_clean", cell.ev())
        self.assertEqual(res["status"], analyze.PASS)
        self.assertEqual(res["measured"]["rules_created"], 0)

    def test_a_leave_cell_that_created_a_rule_is_still_judged(self):
        cell = Cell("leave_relaunch")
        cell.rules = [{"event": "create", "name": "g5unity-u2-x-p1-out", "client": 0, "ok": True}]
        cell.after = {"remaining": []}
        self.assertEqual(_run("firewall_clean", cell.ev())["status"], analyze.FAIL)

    def test_a_scenario_without_a_schedule_is_inconclusive(self):
        ev = Cell().ev()
        del ev["scenario"]["churn_schedule"]
        self.assertEqual(_run("firewall_clean", ev)["status"], analyze.INCONCLUSIVE)


class CutSilenceTests(unittest.TestCase):
    def test_no_snapshot_inside_the_cut_passes(self):
        res = _run("cut_silence", Cell().ev())
        self.assertEqual(res["status"], analyze.PASS, res)
        self.assertEqual(len(res["detail"]["drops"]), 6)
        self.assertTrue(all(r["snapshots_in_window"] == 0 for r in res["detail"]["drops"]))

    def test_a_snapshot_inside_the_cut_fails(self):
        cell = Cell()
        d = cell.drop(0, 2)
        cell.snapshots[0].append({"t": CLIENT_T0 + d["at_s"] + 6.0})
        cell.snapshots[0].sort(key=lambda x: x["t"])
        res = _run("cut_silence", cell.ev())
        self.assertEqual(res["status"], analyze.FAIL)
        self.assertEqual(res["measured"]["with_snapshots_in_cut"], [(0, 2)])

    def test_a_snapshot_in_the_first_second_after_the_cut_starts_is_allowed(self):
        cell = Cell()
        d = cell.drop(1, 1)
        cell.snapshots[1].append({"t": CLIENT_T0 + d["at_s"] + 0.9})
        cell.snapshots[1].sort(key=lambda x: x["t"])
        self.assertEqual(_run("cut_silence", cell.ev())["status"], analyze.PASS)

    def test_a_snapshot_at_the_end_of_the_cut_fails(self):
        cell = Cell()
        d = cell.drop(1, 1)
        cell.snapshots[1].append({"t": CLIENT_T0 + d["end_s"]})
        cell.snapshots[1].sort(key=lambda x: x["t"])
        self.assertEqual(_run("cut_silence", cell.ev())["status"], analyze.FAIL)

    def test_a_client_without_snapshots_is_not_judged(self):
        cell = Cell()
        cell.snapshots[2] = []
        res = _run("cut_silence", cell.ev())
        self.assertEqual(res["status"], analyze.INCONCLUSIVE)
        self.assertEqual({c for c, _ in res["measured"]["not_judged"]}, {2})

    def test_snapshots_that_cannot_be_placed_on_the_scenario_clock_are_not_judged(self):
        cell = Cell()
        cell.events[0] = [e for e in cell.events[0] if e["event"] != "scenario_start"]
        self.assertEqual(_run("cut_silence", cell.ev())["status"], analyze.INCONCLUSIVE)

    def test_start_realtime_of_the_summary_places_snapshots_without_a_scenario_start(self):
        cell = Cell()
        cell.events[0] = [e for e in cell.events[0] if e["event"] != "scenario_start"]
        ev = cell.ev()
        ev["clients"][0]["summary"] = {"start_realtime": CLIENT_T0}
        self.assertEqual(_run("cut_silence", ev)["status"], analyze.PASS)

    def test_a_failure_wins_over_an_unjudged_client(self):
        cell = Cell()
        cell.snapshots[2] = []
        d = cell.drop(0, 1)
        cell.snapshots[0].append({"t": CLIENT_T0 + d["at_s"] + 5.0})
        cell.snapshots[0].sort(key=lambda x: x["t"])
        self.assertEqual(_run("cut_silence", cell.ev())["status"], analyze.FAIL)

    def test_a_cell_without_a_cut_is_inconclusive(self):
        self.assertEqual(_run("cut_silence", Cell("none").ev())["status"], analyze.INCONCLUSIVE)

    def test_a_relaunched_process_clock_is_placed_with_its_own_offset(self):
        cell = Cell("firewall_cut", clients=(0,), offsets=(0.0,), drops=1, duration=100.0)
        d = cell.drop(0, 1)
        # a second launch restarts its realtime at 5 s and logs its own scenario_start at scenario time 60 s
        cell.snapshots[0] = ([{"t": CLIENT_T0 + 1 + i / 15} for i in range(15 * 20)] +
                             [{"t": 5.0 + i / 15} for i in range(15 * 20)])
        cell.events[0].append({"t": 5.0, "st": 60.0, "event": "scenario_start"})
        st = analyze._g5_snapshot_st(cell.ev()["clients"][0])
        self.assertAlmostEqual(st[0], 1.0, places=3)
        self.assertAlmostEqual(st[-1], 60.0 + 20 - 1 / 15, places=3)
        self.assertGreater(d["at_s"], 0)


class ChurnObserversTests(unittest.TestCase):
    def test_a_clean_cell_passes_and_the_drop_windows_are_excluded(self):
        res = _run("churn_observers", Cell().ev())
        self.assertEqual(res["status"], analyze.PASS, res)
        self.assertEqual(res["measured"]["findings"], 0)
        self.assertEqual(len(res["detail"]["drops"]), 6)

    def test_the_dropped_clients_own_session_events_inside_its_window_pass(self):
        cell = Cell()
        d = cell.drop(0, 1)
        cell.events[0] += [{"t": 1.0, "st": d["at_s"] + 2.0, "event": "session_closed"},
                           {"t": 1.0, "st": d["at_s"] + 4.0, "event": "reconnect_attempt"},
                           {"t": 1.0, "st": d["end_s"] + 1.0, "event": "reconnect_attempt"}]
        self.assertEqual(_run("churn_observers", cell.ev())["status"], analyze.PASS)

    def test_an_observer_session_close_outside_its_windows_fails(self):
        cell = Cell()
        cell.events[2].append({"t": 1.0, "st": cell.drop(0, 1)["at_s"] + 3.0, "event": "session_closed"})
        res = _run("churn_observers", cell.ev())
        self.assertEqual(res["status"], analyze.FAIL)
        self.assertEqual(res["detail"]["drops"][0]["findings"][0]["client"], 2)

    def test_an_observer_gap_of_300_ms_fails(self):
        cell = Cell()
        cell.snapshots[1] = [x for x in cell.snapshots[1]
                             if not CLIENT_T0 + 201.0 < x["t"] < CLIENT_T0 + 201.3]
        res = _run("churn_observers", cell.ev())
        self.assertEqual(res["status"], analyze.FAIL, res)
        found = res["detail"]["outside_every_window"] + [f for r in res["detail"]["drops"] for f in r["findings"]]
        self.assertTrue(any(f["kind"] == "snapshot_gap" and f["client"] == 1 and f["gap_ms"] > 250 for f in found))

    def test_a_gap_of_240_ms_passes(self):
        cell = Cell()
        cell.snapshots[1] = [x for x in cell.snapshots[1]
                             if not CLIENT_T0 + 201.0 < x["t"] < CLIENT_T0 + 201.17]
        self.assertEqual(_run("churn_observers", cell.ev())["status"], analyze.PASS)

    def test_the_gap_limit_is_the_assertion_parameter(self):
        cell = Cell()
        cell.snapshots[1] = [x for x in cell.snapshots[1]
                             if not CLIENT_T0 + 201.0 < x["t"] < CLIENT_T0 + 201.3]
        self.assertEqual(_run("churn_observers", cell.ev(), max_gap_ms=500)["status"], analyze.PASS)

    def test_a_gap_of_the_dropped_client_outside_its_window_fails(self):
        cell = Cell()
        d = cell.drop(0, 2)
        lo = CLIENT_T0 + d["end_s"] + 30.0
        cell.snapshots[0] = [x for x in cell.snapshots[0] if not lo < x["t"] < lo + 0.6]
        self.assertEqual(_run("churn_observers", cell.ev())["status"], analyze.FAIL)

    def test_an_unplanned_reconnect_attempt_on_the_control_fails(self):
        cell = Cell("none")
        cell.events[1].append({"t": 1.0, "st": 120.0, "event": "reconnect_attempt"})
        res = _run("churn_observers", cell.ev())
        self.assertEqual(res["status"], analyze.FAIL, res)
        self.assertEqual(res["detail"]["outside_every_window"][0]["kind"], "reconnect_attempt")

    def test_a_quiet_control_passes(self):
        res = _run("churn_observers", Cell("none").ev())
        self.assertEqual(res["status"], analyze.PASS, res)
        self.assertEqual(res["detail"]["drops"], [])

    def test_a_session_event_after_the_scenario_window_is_ignored(self):
        cell = Cell()
        cell.events[1].append({"t": 1.0, "st": DURATION_S + 5.0, "event": "session_closed"})
        self.assertEqual(_run("churn_observers", cell.ev())["status"], analyze.PASS)

    def test_a_client_without_snapshots_is_not_judged(self):
        cell = Cell()
        cell.snapshots[1] = []
        res = _run("churn_observers", cell.ev())
        self.assertEqual(res["status"], analyze.INCONCLUSIVE)
        self.assertEqual(res["detail"]["not_judged"][0]["client"], 1)

    def test_a_client_without_events_is_not_judged(self):
        cell = Cell()
        cell.events[2] = []
        res = _run("churn_observers", cell.ev())
        self.assertEqual(res["status"], analyze.INCONCLUSIVE)

    def test_a_drop_without_a_snapshot_after_the_rejoin_is_not_judged(self):
        cell = Cell(clients=(0,), offsets=(0.0,), drops=1)
        d = cell.drop(0, 1)
        cell.snapshots[0] = [x for x in cell.snapshots[0] if x["t"] < CLIENT_T0 + d["at_s"] + 0.5]
        res = _run("churn_observers", cell.ev())
        self.assertEqual(res["status"], analyze.INCONCLUSIVE)

    def test_a_leave_cell_excuses_the_relaunch_gap_of_the_leaver_only(self):
        cell = Cell("leave_relaunch", drops=1)
        res = _run("churn_observers", cell.ev())
        self.assertEqual(res["status"], analyze.PASS, res)
        cell.events[1].append({"t": 1.0, "st": cell.drop(0, 1)["at_s"] + 1.0, "event": "session_closed"})
        self.assertEqual(_run("churn_observers", cell.ev())["status"], analyze.FAIL)

    def test_a_scenario_without_a_schedule_is_inconclusive(self):
        ev = Cell().ev()
        del ev["scenario"]["churn_schedule"]
        self.assertEqual(_run("churn_observers", ev)["status"], analyze.INCONCLUSIVE)


class RegistrationAndLoadingTests(unittest.TestCase):
    NAMES = ("churn_schedule", "firewall_clean", "cut_silence", "churn_observers")

    def test_the_four_checks_are_registered(self):
        for n in self.NAMES:
            self.assertIn(n, analyze.CHECKS)

    def test_bare_evidence_without_the_churn_keys_is_inconclusive_never_pass(self):
        ev = {"run_dir": Path("run"), "meta": {}, "scenario": {"duration_s": 10}, "clients": [], "redis": {}}
        for n in self.NAMES:
            self.assertEqual(_run(n, ev)["status"], analyze.INCONCLUSIVE, n)

    def test_a_scenario_that_does_not_list_the_checks_never_runs_them(self):
        ev = Cell().ev()
        ev["scenario"]["assertions"] = []
        with mock.patch.object(analyze, "ALWAYS", ()):  # the always-on environment checks are not under test
            self.assertEqual(analyze.evaluate(ev), [])

    def test_the_evidence_loader_reads_the_firewall_files_and_tolerates_their_absence(self):
        with tempfile.TemporaryDirectory() as d:
            run = Path(d)
            (run / "scenario.json").write_text(json.dumps({"clients": 0, "duration_s": 10}), encoding="utf-8")
            ev = analyze.load_evidence(run)
            self.assertEqual(ev["firewall"], {"rules": [], "after": None})
            (run / "firewall").mkdir()
            (run / "firewall" / "rules.ndjson").write_text(
                json.dumps({"event": "create", "name": "g5unity-u1-x-p1-out", "ok": True}) + "\n", encoding="utf-8")
            (run / "firewall" / "after.json").write_text(json.dumps({"remaining": []}), encoding="utf-8")
            ev = analyze.load_evidence(run)
            self.assertEqual(ev["firewall"]["rules"][0]["name"], "g5unity-u1-x-p1-out")
            self.assertEqual(ev["firewall"]["after"], {"remaining": []})

    def test_a_check_graded_through_evaluate_carries_its_id_and_status(self):
        ev = Cell().ev()
        ev["scenario"]["assertions"] = [{"id": "g5_cut_silence", "check": "cut_silence", "title": "silence"}]
        with mock.patch.object(analyze, "ALWAYS", ()):
            rows = analyze.evaluate(ev)
        self.assertEqual([(r["id"], r["check"], r["status"]) for r in rows], [("g5_cut_silence", "cut_silence", analyze.PASS)])


if __name__ == "__main__":
    unittest.main()
