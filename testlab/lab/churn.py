"""G5 rendered-client churn family (cells CAL, U0-U3): schedule expansion, player copies, relaunch
plans and the drop driver.

Contract: testlab/docs/G5-CHURN.md ("Cells", "Scenario block churn", "Player copies", "Leave and
relaunch", "Driver and evidence"). The cell parameters come from the rpg-mmo-server pre-registration
`backend/docs/measurements/2026-12-21-g5-unity-churn-prereg.md` section 4; section 5 fixes how a
drop is injected (a program-scoped firewall cut or the client's own graceful quit, never a kill by
image name).

Everything here is pure except `player_copies` (file copies under `<runs_root>/players/`). The
firewall commands live in lab/firewall.py; the driver only calls the callbacks it is given, so the
same driver runs the real cell and the `--dry-run` with a virtual clock.
"""

from __future__ import annotations

import copy
import hashlib
import shutil
from pathlib import Path

from . import scenarios

MECHANISMS = ("none", "firewall_cut", "leave_relaunch")

# The server holds a dropped player for 30 s (EntityHoldTTL); a cut cell must still run 10 s after
# the hold of its last drop ends, a leave cell 40 s after its last planned relaunch.
HOLD_S = 30.0
CUT_TAIL_S = 10.0
LEAVE_TAIL_S = 40.0

TESTLAB_DLL = "Managed/NDC.TestLab.dll"


class ChurnError(RuntimeError):
    """A churn run cannot start or continue (for example a player copy whose hashes differ)."""


# --------------------------------------------------------------------------- schedule expansion

def _num(block: dict, key: str, sid: str, *, required: bool = True, default=None) -> float | None:
    if key not in block or block[key] is None:
        if required:
            raise scenarios.ScenarioError(f"{sid}: churn needs '{key}'")
        return default
    try:
        return float(block[key])
    except (TypeError, ValueError):
        raise scenarios.ScenarioError(f"{sid}: churn '{key}' must be a number: {block[key]!r}")


def expand(sc: dict) -> dict:
    """Expand the scenario's `churn` block in place and return the scenario.

    Adds the per-client cast and quit actions, the `firewall_cut` / `leave_relaunch` disruptions and
    `sc["churn_schedule"]` (every drop, sorted by `at_s`). Idempotent: a scenario marked
    `_churn_expanded` is returned unchanged; a scenario without `churn` is not touched. Raises
    scenarios.ScenarioError when the block is invalid.
    """
    if sc.get("_churn_expanded") or not sc.get("churn"):
        return sc
    sid = sc.get("id") or sc.get("_path") or "?"
    ch = sc["churn"]
    if not isinstance(ch, dict):
        raise scenarios.ScenarioError(f"{sid}: churn must be an object")
    mech = ch.get("mechanism")
    if mech not in MECHANISMS:
        raise scenarios.ScenarioError(f"{sid}: unknown churn mechanism {mech!r} (known: {', '.join(MECHANISMS)})")
    if not isinstance(ch.get("cell"), str) or not ch["cell"]:
        raise scenarios.ScenarioError(f"{sid}: churn needs a 'cell' name")
    if sc.get("repeat_cycle_s"):
        raise scenarios.ScenarioError(f"{sid}: churn writes every drop; repeat_cycle_s must be unset")

    n_clients = int(sc.get("clients", 0))
    clients = ch.get("clients")
    if not isinstance(clients, list) or not clients:
        raise scenarios.ScenarioError(f"{sid}: churn needs a non-empty 'clients' list")
    try:
        clients = [int(c) for c in clients]
    except (TypeError, ValueError):
        raise scenarios.ScenarioError(f"{sid}: churn clients must be integers: {ch['clients']!r}")
    if len(set(clients)) != len(clients):
        raise scenarios.ScenarioError(f"{sid}: churn clients repeat an index: {clients}")
    bad = [c for c in clients if not 0 <= c < n_clients]
    if bad:
        raise scenarios.ScenarioError(f"{sid}: churn client index {bad} outside 0..{n_clients - 1}")
    offsets = ch.get("offsets_s")
    if not isinstance(offsets, list) or len(offsets) != len(clients):
        raise scenarios.ScenarioError(f"{sid}: churn offsets_s needs one offset per client ({len(clients)})")
    try:
        offsets = [float(o) for o in offsets]
    except (TypeError, ValueError):
        raise scenarios.ScenarioError(f"{sid}: churn offsets_s must be numbers: {ch['offsets_s']!r}")
    if any(o < 0 for o in offsets):
        raise scenarios.ScenarioError(f"{sid}: churn offsets_s must be >= 0: {offsets}")

    cycle = _num(ch, "cycle_s", sid)
    connected = _num(ch, "connected_s", sid)
    engaged = _num(ch, "engaged_s", sid)
    for key, val in (("cycle_s", cycle), ("connected_s", connected)):
        if val <= 0:
            raise scenarios.ScenarioError(f"{sid}: churn {key} must be positive: {val}")
    if not 0 < engaged <= connected:
        raise scenarios.ScenarioError(f"{sid}: churn engaged_s must be in (0, connected_s={connected}]: {engaged}")
    try:
        drops = int(ch.get("drops_per_client"))
    except (TypeError, ValueError):
        raise scenarios.ScenarioError(f"{sid}: churn drops_per_client must be an integer: {ch.get('drops_per_client')!r}")
    if drops < 1:
        raise scenarios.ScenarioError(f"{sid}: churn drops_per_client must be >= 1: {drops}")
    offline = relaunch_after = None
    if mech == "firewall_cut":
        offline = _num(ch, "offline_s", sid)
        if offline <= 0:
            raise scenarios.ScenarioError(f"{sid}: churn offline_s must be positive: {offline}")
    if mech == "leave_relaunch":
        relaunch_after = _num(ch, "relaunch_after_s", sid)
        if relaunch_after <= 0:
            raise scenarios.ScenarioError(f"{sid}: churn relaunch_after_s must be positive: {relaunch_after}")
    duration = float(sc["duration_s"])

    schedule, added = [], {c: [] for c in clients}
    disruptions = []
    for j, client in enumerate(clients):
        for k in range(1, drops + 1):
            at = offsets[j] + (k - 1) * cycle + connected
            end = at + offline if mech == "firewall_cut" else at + relaunch_after if mech == "leave_relaunch" else at
            context = "engaged" if k % 2 == 1 else "idle"
            schedule.append({"client": client, "drop": k, "at_s": at, "end_s": end,
                             "mechanism": mech, "context": context})
            if context == "engaged":
                added[client].append({"kind": "cast_nearest_enemy", "t0": at - engaged, "t1": at, "interval_s": 1})
            if mech == "leave_relaunch":
                added[client].append({"kind": "quit", "t0": at})
                disruptions.append({"kind": "leave_relaunch", "at_s": at, "client": client, "drop": k,
                                    "relaunch_after_s": relaunch_after, "context": context})
            elif mech == "firewall_cut":
                disruptions.append({"kind": "firewall_cut", "at_s": at, "client": client, "drop": k,
                                    "offline_s": offline, "context": context})
    schedule.sort(key=lambda d: (d["at_s"], d["client"], d["drop"]))

    # Cuts are staggered: no two drop windows [at_s, end_s] may share an instant (one client's
    # successive drops included).
    reach = None
    prev = None
    for d in schedule:
        if reach is not None and d["at_s"] <= reach:
            raise scenarios.ScenarioError(
                f"{sid}: churn drop windows overlap: client {prev['client']} drop {prev['drop']} "
                f"[{prev['at_s']}, {prev['end_s']}] and client {d['client']} drop {d['drop']} [{d['at_s']}, {d['end_s']}]")
        if reach is None or d["end_s"] > reach:
            reach, prev = d["end_s"], d
    last = max(schedule, key=lambda d: d["end_s"])
    if mech == "firewall_cut" and last["end_s"] + HOLD_S + CUT_TAIL_S > duration:
        raise scenarios.ScenarioError(
            f"{sid}: churn cut client {last['client']} drop {last['drop']} ends at {last['end_s']} s; "
            f"end + {HOLD_S:g} s hold + {CUT_TAIL_S:g} s is after duration_s {duration}")
    if mech == "leave_relaunch" and last["end_s"] + LEAVE_TAIL_S > duration:
        raise scenarios.ScenarioError(
            f"{sid}: churn leave client {last['client']} drop {last['drop']} relaunches at {last['end_s']} s; "
            f"end + {LEAVE_TAIL_S:g} s is after duration_s {duration}")

    per_client = list(sc.get("per_client") or [])
    defaults = sc.get("client_defaults") or {}
    for client in clients:
        while len(per_client) <= client:
            per_client.append({})
        block = dict(per_client[client] or {})
        base = block["actions"] if "actions" in block else defaults.get("actions", [])
        block["actions"] = sorted([*copy.deepcopy(base), *added[client]], key=lambda a: float(a["t0"]))
        per_client[client] = block
    sc["per_client"] = per_client
    sc["disruptions"] = [*(sc.get("disruptions") or []), *disruptions]
    sc["churn_schedule"] = schedule
    sc["_churn_expanded"] = True
    return sc


def relaunch_plan(plan: dict, now_st: float) -> dict:
    """The plan of a relaunched player: a copy of `plan` without every step and action whose `t0` is
    at or before `now_st` (a one-shot `quit` with a past t0 would fire at the first frame)."""
    out = copy.deepcopy(plan)
    out["steps"] = [s for s in out.get("steps", []) if float(s["t0"]) > now_st]
    out["actions"] = [a for a in out.get("actions", []) if float(a["t0"]) > now_st]
    return out


# --------------------------------------------------------------------------- player copies

def _sha256(path: Path) -> str | None:
    try:
        h = hashlib.sha256()
        with open(path, "rb") as f:
            for chunk in iter(lambda: f.read(1 << 20), b""):
                h.update(chunk)
        return h.hexdigest()
    except OSError:
        return None


def _hashes(exe: Path) -> tuple[str | None, str | None]:
    return _sha256(exe), _sha256(exe.parent / f"{exe.stem}_Data" / TESTLAB_DLL)


def player_copies(exe, root, n: int) -> list[dict]:
    """Copy the player build directory (`exe`'s parent) to `<root>/players/p<i+1>/` for each of `n`
    clients, `root` being the runs root. A copy whose `.exe` and `<stem>_Data/Managed/NDC.TestLab.dll`
    sha256 already equal the build's is reused; a mismatching copy is deleted (only under
    `<root>/players/`) and copied again. Raises ChurnError when the build lacks either file or a copy
    still differs. Returns `[{"client", "exe", "exe_sha256", "testlab_sha256", "copied"}]`."""
    exe = Path(exe).resolve()
    src = exe.parent
    players = (Path(root) / "players").resolve()
    want = _hashes(exe)
    if want[0] is None:
        raise ChurnError(f"player build exe not readable: {exe}")
    if want[1] is None:
        raise ChurnError(f"player build has no {exe.stem}_Data/{TESTLAB_DLL}: {src}")
    if players == src or src in players.parents:
        raise ChurnError(f"player copies dir {players} is inside the build dir {src}")
    if players in src.parents:
        raise ChurnError(f"player build {src} is inside the player copies dir {players}")
    out = []
    for i in range(int(n)):
        dest = players / f"p{i + 1}"
        dest_exe = dest / exe.name
        copied = False
        if not dest.exists() or _hashes(dest_exe) != want:
            if dest.exists():
                if players not in dest.resolve().parents:
                    raise ChurnError(f"refusing to delete {dest}: not under {players}")
                shutil.rmtree(dest)
            dest.parent.mkdir(parents=True, exist_ok=True)
            shutil.copytree(src, dest)
            copied = True
        got = _hashes(dest_exe)
        if got != want:
            raise ChurnError(f"player copy p{i + 1} differs from the build after copying: "
                             f"exe {got[0]} vs {want[0]}, testlab {got[1]} vs {want[1]}")
        out.append({"client": i, "exe": str(dest_exe), "exe_sha256": got[0], "testlab_sha256": got[1],
                    "copied": copied})
    return out


# --------------------------------------------------------------------------- driver

_CUT_OWN = ("kind", "client", "drop", "at_s", "st", "tick_st", "context")
_RESTORE_OWN = ("kind", "client", "drop", "st")
_LEAVE_OWN = ("kind", "client", "drop", "at_s", "exit_st", "exited", "relaunch_st", "context")


def _call(fn, drop: dict) -> dict:
    """Run a callback; a dict result is merged into the record, a bool is `ok`, an exception is a
    failed action (the driver never raises out of the runner's loop)."""
    try:
        res = fn(drop)
    except Exception as exc:  # noqa: BLE001 - a failed callback is evidence, not a crash
        return {"ok": False, "error": f"{type(exc).__name__}: {exc}"}
    if isinstance(res, dict):
        return dict(res)
    if isinstance(res, bool):
        return {"ok": res}
    return {"ok": False, "error": f"callback returned {res!r}"}


def _merge(rec: dict, res: dict, own: tuple) -> dict:
    rec.update({k: v for k, v in res.items() if k not in own})
    return rec


class ChurnDriver:
    """Drives every drop of a churn schedule from the runner's loop (`tick(now_st)` with scenario
    time). `cut(drop)` at `at_s` and `restore(drop)` at `end_s` for a firewall cut; for a leave the
    client quits by its own plan, the driver waits until `exited(drop)` and calls `relaunch(drop)` at
    `end_s` (or at once when the exit comes later), and records `exited: false` without relaunching
    when the process has not exited `leave_timeout_s` after `at_s`. `none` drops need nothing.
    Callbacks return a dict (merged into the record: `ok`, `rules`, `error`, `elapsed_s`, `pid`,
    `relaunched`, `mono`), a bool (`ok`) or raise (a failed action).

    A cut record's `st` is the scenario time when the `cut` callback returned (`clock()`, the instant the block
    is in place), `tick_st` the tick that started it; without a `clock` both are the tick time."""

    def __init__(self, schedule, *, cut, restore, relaunch, exited, leave_timeout_s: float = 20.0, clock=None):
        self.schedule = sorted((dict(d) for d in schedule), key=lambda d: (d["at_s"], d["client"], d["drop"]))
        self.cut, self.restore, self.relaunch, self.exited = cut, restore, relaunch, exited
        self.leave_timeout_s = float(leave_timeout_s)
        self.clock = clock
        self.records: list[dict] = []
        self._state = ["pending"] * len(self.schedule)
        self._cut_st: dict[int, float] = {}
        self._exit_st: dict[int, float] = {}

    def done(self) -> bool:
        return all(s == "finished" for s in self._state)

    def pending(self) -> list[dict]:
        return [d for d, s in zip(self.schedule, self._state) if s != "finished"]

    def tick(self, now_st: float) -> list[dict]:
        now_st = float(now_st)
        out = []
        for i, d in enumerate(self.schedule):
            state = self._state[i]
            if state == "finished" or now_st < d["at_s"]:
                continue
            mech = d["mechanism"]
            if mech == "firewall_cut":
                if state == "pending":
                    res = _call(self.cut, d)
                    done_st = float(self.clock()) if self.clock is not None else now_st
                    rec = {"kind": "firewall_cut", "client": d["client"], "drop": d["drop"], "at_s": d["at_s"],
                           "st": done_st, "tick_st": now_st, "ok": False, "rules": [], "error": None,
                           "context": d["context"]}
                    out.append(_merge(rec, res, _CUT_OWN))
                    self._cut_st[i] = done_st
                    self._state[i] = "cut"
                elif state == "cut" and now_st >= d["end_s"]:
                    rec = {"kind": "firewall_restore", "client": d["client"], "drop": d["drop"], "st": now_st,
                           "ok": False, "elapsed_s": round(now_st - self._cut_st[i], 3), "error": None}
                    out.append(_merge(rec, _call(self.restore, d), _RESTORE_OWN))
                    self._state[i] = "finished"
            elif mech == "leave_relaunch":
                if i not in self._exit_st:
                    try:
                        gone = bool(self.exited(d))
                    except Exception:  # noqa: BLE001 - an unreadable state is "not exited yet"
                        gone = False
                    if gone:
                        self._exit_st[i] = now_st
                    elif now_st >= d["at_s"] + self.leave_timeout_s:
                        out.append({"kind": "leave_relaunch", "client": d["client"], "drop": d["drop"],
                                    "at_s": d["at_s"], "exit_st": None, "exited": False, "relaunch_st": None,
                                    "relaunched": False, "context": d["context"]})
                        self._state[i] = "finished"
                        continue
                if i in self._exit_st and now_st >= d["end_s"]:
                    rec = {"kind": "leave_relaunch", "client": d["client"], "drop": d["drop"], "at_s": d["at_s"],
                           "exit_st": self._exit_st[i], "exited": True, "relaunch_st": now_st,
                           "relaunched": False, "context": d["context"]}
                    res = _call(self.relaunch, d)
                    ok = res.pop("ok", None)
                    res.setdefault("relaunched", bool(ok))
                    out.append(_merge(rec, res, _LEAVE_OWN))
                    self._state[i] = "finished"
            else:  # none: the control cell schedules the drop and injects nothing
                self._state[i] = "finished"
        self.records.extend(out)
        return out
