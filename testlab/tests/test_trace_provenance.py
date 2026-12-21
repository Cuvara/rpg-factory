"""Unit tests for the snapshot-trace block of the run provenance (lab/provenance.py): trace_record
reads the server writers' rows written/dropped counters from the last /status sample, and verify()
turns dropped rows, unknown counters and a missing sibling file into provenance problems. No stack,
no Unity, no network.

    python3 -B testlab/tests/test_trace_provenance.py
"""

from __future__ import annotations

import copy
import json
import sys
import tempfile
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))

from lab import analyze, provenance, scenarios  # noqa: E402

MAIN = "snapshot-trace.csv"
DELIVERY = "snapshot-trace.csv.delivery.csv"
KCP = "snapshot-trace.csv.kcp.csv"
SIBLINGS = (DELIVERY, KCP)

# A healthy last /status sample: all three writers on, nothing dropped.
OK_STATUS = {"snapshot_trace_rows_written": 5000, "snapshot_trace_rows_dropped": 0,
             "snapshot_delivery_rows_written": 4000, "snapshot_delivery_rows_dropped": 0,
             "kcp_sample_rows_written": 300, "kcp_sample_rows_dropped": 0}


def _scenario(**kw):
    sc = copy.deepcopy(scenarios.DEFAULTS)
    sc.update({"schema": "rpg.testlab.scenario.v1", "id": "T", "version": 1, "title": "t",
               "assertions": [{"id": "a", "check": "clients_in_world"}], "_path": "t.json"})
    sc.update(kw)
    return sc


def _write(path: Path, text: str) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    with open(path, "w", encoding="utf-8", newline="\n") as fh:
        fh.write(text)


def _fetch(missing=(), error="cat: can't open: No such file or directory", store="tmpfs"):
    """The result shape of stack.fetch_snapshot_trace: three files, the missing siblings listed."""
    files = {MAIN: {"copied": True, "bytes": 100, "error": None}}
    for name in SIBLINGS:
        if name in missing:
            files[name] = {"copied": False, "bytes": 0, "error": error}
        else:
            files[name] = {"copied": True, "bytes": 50, "error": None}
    return {"store": store, "container_path": "/tmp/testlab-snapshot-trace.csv", "copied": True,
            "path": "server/snapshot-trace.csv", "bytes": 100, "error": None, "files": files,
            "missing": list(missing)}


def _status_lines(*rows) -> str:
    return "".join(json.dumps(r) + "\n" for r in rows)


def _run_dir(root: Path, *, status=OK_STATUS, status_text=None, fetch=None, with_fetch=True,
             scenario_kw=None, siblings=SIBLINGS, run_id="20260101T000000Z-T-abcd"):
    """A finished zero-client run directory whose provenance record carries the snapshot_trace block.
    Returns (run_dir, scenario)."""
    run = root / run_id
    sc = _scenario(**{"clients": 0, "snapshot_trace": True, **(scenario_kw or {})})
    _write(run / "scenario.json", json.dumps(sc))
    for rel in provenance.expected_inventory(sc)[1:]:  # [0] is scenario.json, written above
        _write(run / rel, "{}\n")
    _write(run / "server" / MAIN, "t,row\n1,2\n")
    for name in siblings:
        _write(run / "server" / name, "t,row\n1,2\n")
    if status_text is None:
        status_text = _status_lines({"_mono": 1.0, "current_tick": 10}, dict(status or {}, _mono=2.0))
    _write(run / "server" / "status.ndjson", status_text)
    prov = {
        "schema": provenance.SCHEMA, "run_id": run_id,
        "factory": {"sha": "f" * 40}, "server": {"sha": "s" * 40, "image_id": "sha256:" + "i" * 64},
        "client": {"sha": "c" * 40}, "netcode": {"embedded": False, "sha": None},
        "player": {"exe_sha256": "e" * 64, "managed_sha256": "m" * 64},
        "scenario": {"id": sc["id"], "version": sc["version"], "sha256": provenance.sha256_file(run / "scenario.json")},
        "host_quiet": {"load_start": {"cpu_load_pct": 5}, "load_end": {"cpu_load_pct": 6}},
        "started_utc": "20260101T000000Z", "ended_utc": "20260101T000100Z",
    }
    if with_fetch:
        prov["snapshot_trace"] = provenance.trace_record(run, fetch if fetch is not None else _fetch())
    prov["manifest"] = provenance.manifest(run)
    meta = {"run_id": run_id, "provenance": prov}
    _write(run / "run.json", json.dumps(meta))
    return run, sc


def _verify(run: Path, sc: dict) -> list[str]:
    meta = json.loads((run / "run.json").read_text(encoding="utf-8"))
    return provenance.verify(run, meta, sc, [])


def _trace_problems(run: Path, sc: dict) -> list[str]:
    return [p for p in _verify(run, sc) if "snapshot_trace" in p or "snapshot-trace" in p]


class TraceRecordTests(unittest.TestCase):
    def test_none_when_the_run_fetched_no_trace(self):
        with tempfile.TemporaryDirectory() as d:
            self.assertIsNone(provenance.trace_record(Path(d), None))

    def test_reads_the_counters_of_the_last_parsable_sample(self):
        with tempfile.TemporaryDirectory() as d:
            run = Path(d)
            early = dict(OK_STATUS, snapshot_trace_rows_written=10)
            late = dict(OK_STATUS, snapshot_trace_rows_written=9000, snapshot_trace_rows_dropped=7)
            # A cut-short last line (a killed probe) is skipped: the last parsable sample counts.
            _write(run / "server" / "status.ndjson", _status_lines(early, late) + '{"snapshot_trace_rows_wri')
            rec = provenance.trace_record(run, _fetch())
            self.assertEqual(rec["rows_written"], {"snapshot_trace": 9000, "snapshot_delivery": 4000, "kcp_sample": 300})
            self.assertEqual(rec["rows_dropped"], {"snapshot_trace": 7, "snapshot_delivery": 0, "kcp_sample": 0})
            self.assertEqual(rec["source"], "server/status.ndjson last sample")

    def test_carries_the_fetch_result(self):
        with tempfile.TemporaryDirectory() as d:
            _write(Path(d) / "server" / "status.ndjson", _status_lines(OK_STATUS))
            fetch = _fetch(missing=[KCP], store="bind")
            rec = provenance.trace_record(Path(d), fetch)
            self.assertEqual(rec["store"], "bind")
            self.assertEqual(rec["container_path"], fetch["container_path"])
            self.assertEqual(rec["files"], fetch["files"])
            self.assertEqual(rec["missing"], [KCP])

    def test_absent_counters_are_none_not_zero(self):
        with tempfile.TemporaryDirectory() as d:
            _write(Path(d) / "server" / "status.ndjson", _status_lines({"current_tick": 5}))
            rec = provenance.trace_record(Path(d), _fetch())
            self.assertEqual(set(rec["rows_written"].values()), {None})
            self.assertEqual(set(rec["rows_dropped"].values()), {None})

    def test_no_status_file_gives_none_counters(self):
        with tempfile.TemporaryDirectory() as d:
            rec = provenance.trace_record(Path(d), _fetch())
            self.assertEqual(set(rec["rows_dropped"].values()), {None})
            self.assertEqual(set(rec["rows_written"]), {"snapshot_trace", "snapshot_delivery", "kcp_sample"})

    def test_a_non_integer_counter_is_not_a_count(self):
        with tempfile.TemporaryDirectory() as d:
            _write(Path(d) / "server" / "status.ndjson",
                   _status_lines(dict(OK_STATUS, snapshot_trace_rows_dropped="0", kcp_sample_rows_dropped=True)))
            rec = provenance.trace_record(Path(d), _fetch())
            self.assertIsNone(rec["rows_dropped"]["snapshot_trace"])
            self.assertIsNone(rec["rows_dropped"]["kcp_sample"])


class TraceVerifyTests(unittest.TestCase):
    def test_a_complete_trace_record_has_no_problem(self):
        with tempfile.TemporaryDirectory() as d:
            run, sc = _run_dir(Path(d))
            self.assertEqual(_verify(run, sc), [])

    def test_a_scenario_without_snapshot_trace_is_unaffected(self):
        with tempfile.TemporaryDirectory() as d:
            run, sc = _run_dir(Path(d), with_fetch=False, scenario_kw={"snapshot_trace": False},
                               status={"snapshot_trace_rows_dropped": 99})
            self.assertEqual(_verify(run, sc), [])

    def test_a_missing_block_is_a_problem(self):
        with tempfile.TemporaryDirectory() as d:
            run, sc = _run_dir(Path(d), with_fetch=False)
            problems = _trace_problems(run, sc)
            self.assertEqual(len(problems), 1)
            self.assertIn("provenance.snapshot_trace missing", problems[0])

    def test_main_writer_dropped_rows_name_the_writer_and_the_count(self):
        with tempfile.TemporaryDirectory() as d:
            run, sc = _run_dir(Path(d), status=dict(OK_STATUS, snapshot_trace_rows_dropped=37))
            problems = _trace_problems(run, sc)
            self.assertEqual(len(problems), 1)
            self.assertIn("snapshot_trace writer dropped 37", problems[0])

    def test_each_sibling_writer_drop_is_a_problem(self):
        with tempfile.TemporaryDirectory() as d:
            run, sc = _run_dir(Path(d), status=dict(OK_STATUS, snapshot_delivery_rows_dropped=2,
                                                    kcp_sample_rows_dropped=5))
            text = "\n".join(_trace_problems(run, sc))
            self.assertIn("snapshot_delivery writer dropped 2", text)
            self.assertIn("kcp_sample writer dropped 5", text)

    def test_unknown_counters_are_a_problem(self):
        with tempfile.TemporaryDirectory() as d:
            # The last /status sample has no trace counters at all (probe failed, or a server without them).
            run, sc = _run_dir(Path(d), status_text=_status_lines({"current_tick": 5}))
            problems = _trace_problems(run, sc)
            self.assertTrue(any("snapshot_trace writer's rows_written/rows_dropped counters are unknown" in p
                                for p in problems), problems)

    def test_missing_status_file_makes_the_counters_unknown(self):
        with tempfile.TemporaryDirectory() as d:
            run, sc = _run_dir(Path(d), status_text="")
            self.assertTrue(any("counters are unknown" in p for p in _trace_problems(run, sc)))

    def test_a_writer_that_is_off_has_no_drops_and_needs_no_sibling(self):
        with tempfile.TemporaryDirectory() as d:
            off = dict(OK_STATUS, snapshot_delivery_rows_written=-1, snapshot_delivery_rows_dropped=-1,
                       kcp_sample_rows_written=-1, kcp_sample_rows_dropped=-1)
            run, sc = _run_dir(Path(d), status=off, siblings=(),
                               fetch=_fetch(missing=SIBLINGS))
            self.assertEqual(_verify(run, sc), [])

    def test_an_expected_sibling_missing_from_the_manifest_is_a_problem(self):
        with tempfile.TemporaryDirectory() as d:
            # Both siblings' writers report rows, but the delivery file never reached the run directory.
            run, sc = _run_dir(Path(d), siblings=(KCP,), fetch=_fetch(missing=[DELIVERY], error="cat: no such file"))
            problems = _trace_problems(run, sc)
            self.assertEqual(len(problems), 1, problems)
            self.assertIn(f"server/{DELIVERY} is not in the manifest", problems[0])
            self.assertIn("snapshot_delivery writer was on", problems[0])
            self.assertIn("cat: no such file", problems[0])

    def test_a_fetched_sibling_that_is_in_the_manifest_is_fine(self):
        with tempfile.TemporaryDirectory() as d:
            run, sc = _run_dir(Path(d))
            meta = json.loads((run / "run.json").read_text(encoding="utf-8"))
            for name in SIBLINGS:
                self.assertIn(f"server/{name}", meta["provenance"]["manifest"])
            self.assertEqual(_trace_problems(run, sc), [])

    def test_a_trimmed_manifest_that_omits_a_sibling_is_caught(self):
        with tempfile.TemporaryDirectory() as d:
            run, sc = _run_dir(Path(d))
            meta = json.loads((run / "run.json").read_text(encoding="utf-8"))
            meta["provenance"]["manifest"].pop(f"server/{KCP}")
            _write(run / "run.json", json.dumps(meta))
            self.assertTrue(any(f"server/{KCP} is not in the manifest" in p for p in _trace_problems(run, sc)))

    def test_dropped_rows_make_the_provenance_check_inconclusive(self):
        with tempfile.TemporaryDirectory() as d:
            run, _ = _run_dir(Path(d), status=dict(OK_STATUS, snapshot_trace_rows_dropped=1))
            res = analyze.check_provenance(analyze.load_evidence(run), {})
            self.assertEqual(res["status"], analyze.INCONCLUSIVE)
            self.assertTrue(any("dropped 1" in p for p in res["detail"]["problems"]))

    def test_a_clean_trace_run_passes_the_provenance_check(self):
        with tempfile.TemporaryDirectory() as d:
            run, _ = _run_dir(Path(d))
            res = analyze.check_provenance(analyze.load_evidence(run), {})
            self.assertEqual(res["status"], analyze.PASS, res["detail"]["problems"])


if __name__ == "__main__":
    unittest.main()
