"""Integrate verified task branches and share a per-plan/checkout lock with run-lead commits.

Python callers use ``lock_dir_for(plan, home, h)`` and ``integration_lock(..., checkout=home)``. CLI callers use
``integrate plan.json --lock-only --repo KEY -- <command ...>``; the command runs without a shell.
Readiness and dependency state come from the pipeline helpers passed to run(), never a second gate.
Exit codes: 0 success, 1 blockers, 2 usage/protected, 3 conflict, 4 busy lock, 5 merge failed without a conflict.
Rejected merge hooks with no unmerged files are failures; abort any pending merge before returning exit 5.
Lock cleanup errors warn without replacing the operation's result.
"""
import contextlib
import hashlib
import math
import os
import shutil
import subprocess
import time
import uuid
from datetime import datetime, timezone

import fstate


class LockBusy(Exception):
    """The integration lock could not be acquired; holder identifies its current owner."""

    def __init__(self, lock_dir, holder):
        self.lock_dir = lock_dir
        self.holder = holder
        super().__init__(_busy_message(lock_dir, holder))


def _checkout_path(home):
    return os.path.normcase(os.path.realpath(home)).replace("\\", "/")


def lock_dir_for(plan, home, h):
    """Return the shared lock for all repo keys resolving to this integration checkout."""
    key = hashlib.sha1(_checkout_path(home).encode("utf-8")).hexdigest()[:16]
    return os.path.join(h.verdict_dir(plan), f"integrate-{key}.lock")


def _holder(lock_dir):
    holder = {"task": "?", "pid": None, "start": "?", "checkout": "?"}
    try:
        with open(os.path.join(lock_dir, "holder.txt"), encoding="utf-8") as fh:
            for line in fh:
                key, sep, value = line.rstrip("\r\n").partition("=")
                if sep and key in holder:
                    holder[key] = value
    except (OSError, UnicodeError):
        pass
    try:
        holder["pid"] = int(holder["pid"])
        if holder["pid"] <= 0:
            holder["pid"] = None
    except (TypeError, ValueError):
        holder["pid"] = None
    return holder


def _pid_gone(pid):
    """Only a positively identified dead PID is stale. Never use os.kill on Windows."""
    if os.name == "nt":
        import ctypes
        from ctypes import wintypes

        kernel = ctypes.WinDLL("kernel32", use_last_error=True)
        kernel.OpenProcess.argtypes = [wintypes.DWORD, wintypes.BOOL, wintypes.DWORD]
        kernel.OpenProcess.restype = wintypes.HANDLE
        kernel.GetExitCodeProcess.argtypes = [wintypes.HANDLE, ctypes.POINTER(wintypes.DWORD)]
        kernel.CloseHandle.argtypes = [wintypes.HANDLE]
        # DWORD is the native PID type; an out-of-range value is no evidence of a dead process.
        if pid > 0xffffffff:
            return False
        handle = kernel.OpenProcess(0x1000, False, pid)  # PROCESS_QUERY_LIMITED_INFORMATION
        if not handle:
            return ctypes.get_last_error() == 87  # ERROR_INVALID_PARAMETER: PID no longer exists
        try:
            code = wintypes.DWORD()
            return bool(kernel.GetExitCodeProcess(handle, ctypes.byref(code))) and code.value != 259
        finally:
            kernel.CloseHandle(handle)
    try:
        os.kill(pid, 0)
    except ProcessLookupError:
        return True
    except (OSError, OverflowError):
        return False
    return False


def _lock_state(lock_dir):
    try:
        stat = os.stat(lock_dir)
    except FileNotFoundError:
        return None
    holder = _holder(lock_dir)
    stale = (_pid_gone(holder["pid"]) if holder["pid"] is not None
             else time.time() - stat.st_mtime > 60)
    return holder, stale, (stat.st_dev, stat.st_ino)


def _busy_message(lock_dir, holder):
    return (f"integrate: lock busy: held by {holder['task']} pid {holder['pid'] or '?'} "
            f"since {holder['start']} ({lock_dir})")


def _stale_message(lock_dir, holder, dry_run=False):
    action = "would take it over" if dry_run else "taking it over"
    return (f"integrate: stale lock {lock_dir} (holder {holder['task']} pid {holder['pid'] or '?'} "
            f"is gone): {action}")


@contextlib.contextmanager
def _recovery_guard(lock_dir):
    """Serialize stale takers across their check/rename window; the OS releases this guard on a crash.

    The small sibling .recovery file stays in state: unlinking it would let different takers lock different inodes.
    This guard never covers a merge; mkdir remains the integration lock and the final arbiter of its next owner.
    """
    with open(f"{lock_dir}.recovery", "a+b") as fh:
        if os.name == "nt":
            import msvcrt

            if fh.seek(0, os.SEEK_END) == 0:
                fh.write(b"\0")
                fh.flush()
            fh.seek(0)
            acquire = lambda: msvcrt.locking(fh.fileno(), msvcrt.LK_NBLCK, 1)
            release = lambda: msvcrt.locking(fh.fileno(), msvcrt.LK_UNLCK, 1)
        else:
            import fcntl

            acquire = lambda: fcntl.flock(fh.fileno(), fcntl.LOCK_EX | fcntl.LOCK_NB)
            release = lambda: fcntl.flock(fh.fileno(), fcntl.LOCK_UN)
        try:
            acquire()
        except OSError:
            yield False
            return
        try:
            yield True
        finally:
            release()


def _retire_lock(lock_dir, identity):
    """Detach a stale directory before deleting it, so cleanup cannot remove its replacement."""
    with _recovery_guard(lock_dir) as acquired:
        if not acquired:
            return False
        try:
            state = _lock_state(lock_dir)
            if state is None or not state[1] or state[2] != identity:
                return False
            retired = f"{lock_dir}.stale-{os.getpid()}-{uuid.uuid4().hex}"
            os.rename(lock_dir, retired)
        except FileNotFoundError:
            return False
        shutil.rmtree(retired)
        return True


@contextlib.contextmanager
def integration_lock(lock_dir, holder, timeout=600, no_wait=False, out=print, checkout=None):
    """Acquire an atomic mkdir lock, recover dead owners, and release only our own lock in finally.

    lock_dir comes from lock_dir_for(plan, home, h), under fstate's persistent root.
    LockBusy carries the holder dict when --no-wait is requested or the monotonic timeout expires.
    """
    if not math.isfinite(timeout) or timeout < 0:
        raise ValueError("timeout must be a finite, non-negative number")
    lock_dir = os.path.abspath(lock_dir)
    os.makedirs(os.path.dirname(lock_dir), exist_ok=True)
    deadline, waiting = time.monotonic() + timeout, False
    while True:
        try:
            os.mkdir(lock_dir)
        except FileExistsError:
            state = _lock_state(lock_dir)
            if state is None:
                continue
            current, stale, identity = state
            if stale and _retire_lock(lock_dir, identity):
                out(_stale_message(lock_dir, current))
                continue
            if no_wait or time.monotonic() >= deadline:
                raise LockBusy(lock_dir, current)
            if not waiting:
                out(f"integrate: lock held by {current['task']} pid {current['pid'] or '?'}: "
                    f"waiting up to {timeout:g}s")
                waiting = True
            time.sleep(min(1, max(0, deadline - time.monotonic())))
        else:
            break
    try:
        fstate.write_text(os.path.join(lock_dir, "holder.txt"),
                          f"task={holder}\npid={os.getpid()}\nstart={datetime.now(timezone.utc).isoformat()}\n"
                          f"checkout={_checkout_path(checkout) if checkout is not None else '?'}\n")
        yield
    finally:
        if _holder(lock_dir)["pid"] == os.getpid():
            try:
                shutil.rmtree(lock_dir)
            except OSError as e:
                out(f"integrate: warning: cannot remove lock {lock_dir}: {e}")


def _protected(topic):
    return topic in {"develop", "main", "master", "staging"} or topic.startswith("release-")


def _refuse_protected(topic):
    if _protected(topic):
        print(f"integrate: refused: topic {topic} is a protected branch "
              "(develop, main, master, staging, release-*)")
        return True
    return False


def _clean_blockers(path, label, h):
    status, rc = h.git(path, "status", "--porcelain", "--untracked-files=normal")
    if rc:
        return [f"cannot read {label} {path} status"]
    return [f"{label} {path} has uncommitted changes"] if status else []


def _checkout_blockers(path, topic, h, clean=True):
    if not path:
        return []
    branch, rc = h.git(path, "symbolic-ref", "--quiet", "--short", "HEAD")
    blockers = [] if not rc and branch == topic else [f"integration checkout {path} is not on {topic}"]
    if clean:
        blockers += _clean_blockers(path, "integration checkout", h)
    return blockers


def _blockers(plan, reg, task, info, branch, head, h):
    tid, topic = task["id"], plan["topic"]
    blockers = [] if head else [f"no task branch {branch}"]
    row, _ = h.task_status(plan, reg, task, h.serial_count(plan, reg, task["repo"]))
    for phase, label in (("review", "review"), ("qa", "QA")):
        rec, stale = h.verdict_of(plan, reg, tid, phase)
        if not rec:
            blockers.append(f"no {label} verdict: run verify first")
            if stale:
                blockers.append(f"{label} verdict is STALE: the plan's task changed since it was recorded")
            continue
        sha = rec["sha"]
        if rec.get("state") != "PASS":
            blockers.append(f"{label} {rec.get('state')} at {sha[:10]}")
        if head and sha != head:
            blockers.append(f"{label} is at {sha[:10]}, task HEAD is {head[:10]}")
    blockers += list(row["stale"].values())
    if head:
        blockers += h.subtask_failures(plan, reg, tid, head)
    report = fstate.read_json(h.lead_report_file(plan, tid))
    if not isinstance(report, dict) or not report.get("sha"):
        blockers.append("no lead report: run report first")
    elif head and report["sha"] != head:
        blockers.append(f"lead report is for {report['sha'][:10]}, task HEAD is {head[:10]}")
    for dep_id in task.get("deps", []):
        dep = h.find_task(plan, dep_id)
        dep_row, _ = h.task_status(plan, reg, dep, h.serial_count(plan, reg, dep["repo"]))
        if dep_row["phase"] not in ("integrated", "qa"):
            blockers.append(f"dependency {dep_id} is not integrated into {topic} "
                            f"(phase {dep_row['phase']}): integrate {dep_id} first")
    task_home = h.worktree_for(info["path"], branch)[0] if info["path"] else None
    if task_home:
        blockers += _clean_blockers(task_home, "task worktree", h)
    home = h.worktree_for(info["path"], topic)[0] if info["path"] else None
    if not home:
        blockers.append(f"{topic} is not checked out in any worktree of {info['path']}")
    else:
        blockers += _checkout_blockers(home, topic, h)
    return blockers, home


def _print_blockers(tid, blockers):
    for blocker in blockers:
        print("BLOCKER " + blocker)
    print(f"integrate: {tid} NOT integrated ({len(blockers)} blocker(s))")
    return 1


def _lock_only(a, plan, reg, h):
    if not a.repo or a.repo not in (plan.get("repos", {}).keys() | reg.get("repos", {}).keys()):
        h.die("--lock-only needs --repo <plan repo key>")
    if not a.command:
        h.die("--lock-only needs a command after --")
    if a.dry_run or a.send:
        h.die("--dry-run and --send require --task")
    info = h.repo_info(plan, reg, a.repo)
    home = h.worktree_for(info["path"], plan["topic"])[0] if info["path"] else None
    if not home:
        return _print_blockers(a.holder, [f"{plan['topic']} is not checked out in any worktree of {info['path']}"])
    lock_dir = lock_dir_for(plan, home, h)
    with integration_lock(lock_dir, a.holder, a.timeout, a.no_wait, checkout=home):
        blockers = _checkout_blockers(home, plan["topic"], h, clean=False)
        if blockers:
            return _print_blockers(a.holder, blockers)
        try:
            return subprocess.run(a.command, cwd=home, shell=False).returncode
        except OSError as e:
            print(f"integrate: cannot run {a.command[0]}: {e}")
            return 1


def _merge(a, plan, reg, task, info, branch, head, home, h):
    tid, topic, path = task["id"], plan["topic"], info["path"]
    lock_dir = lock_dir_for(plan, home, h)
    if a.dry_run:
        state = _lock_state(lock_dir)
        if state:
            holder, stale, _ = state
            if not stale:
                raise LockBusy(lock_dir, holder)
            print(_stale_message(lock_dir, holder, dry_run=True))
        print(f"integrate: dry run: {tid} @{head[:10]} can be merged into {topic} (no merge made)")
        return 0
    with integration_lock(lock_dir, tid, a.timeout, a.no_wait, checkout=home):
        if _refuse_protected(topic):
            return 2
        blockers = _checkout_blockers(home, topic, h)
        # show is deliberately uncached: another task or the run lead may have moved a ref while we waited.
        current, rc = h.git(path, "show", "-s", "--format=%H", f"refs/heads/{branch}")
        if rc or current != head:
            blockers.append(f"task branch {branch} changed while waiting for the lock: run verify and report again")
        if blockers:
            return _print_blockers(tid, blockers)
        if h.is_ancestor(path, head, f"refs/heads/{topic}"):
            print(f"integrate: {tid} @{head[:10]} is already in {topic}")
            return 0
        merge_error = None
        try:
            merge = subprocess.run(["git", "-c", "core.quotePath=false", "-C", home, "merge", "--no-ff", "--no-edit",
                                    "-m", f"Merge task {tid} into {topic}", branch], capture_output=True, text=True,
                                   encoding="utf-8", errors="replace", stdin=subprocess.DEVNULL, timeout=1800)
        except (OSError, subprocess.SubprocessError) as e:  # includes TimeoutExpired
            merge_error = " ".join(str(e).splitlines()) or type(e).__name__
        finally:
            # Clear the memo even when the subprocess fails after changing refs or merge state.
            h.git(home, "update-index", "-q", "--refresh")
        if merge_error is not None:
            if h.git(home, "rev-parse", "--verify", "--quiet", "MERGE_HEAD")[0]:
                _, abort_rc = h.git(home, "merge", "--abort")
                if abort_rc:
                    print(f"integrate: merge --abort failed in {home}; resolve the merge before retrying")
            print(f"integrate: merge failed: {merge_error} ({topic} unchanged)")
            return 5
        merge_rc = merge.returncode
        if merge_rc:
            merging = h.git(home, "rev-parse", "--verify", "--quiet", "MERGE_HEAD")[0]
            if not merging:
                errors = [line.strip() for line in merge.stderr.splitlines() if line.strip()]
                error = errors[-1] if errors else f"git merge exited {merge_rc}"
                print(f"integrate: merge failed: {error} ({topic} unchanged)")
                return 5
            conflicts = (h.git(home, "diff", "--name-only", "--diff-filter=U")[0] or "").splitlines()
            _, abort_rc = h.git(home, "merge", "--abort")
            merging = h.git(home, "rev-parse", "--verify", "--quiet", "MERGE_HEAD")[0]
            if not conflicts:
                if abort_rc:
                    print(f"integrate: merge --abort failed in {home}; resolve the merge before retrying")
                    return 3
                errors = [line.strip() for line in merge.stderr.splitlines() if line.strip()]
                error = errors[-1] if errors else f"git merge exited {merge_rc}"
                print(f"integrate: merge failed: {error} ({topic} unchanged)")
                return 5
        else:
            merge_sha, rc = h.git(home, "rev-parse", "--verify", "HEAD")
            if rc or not merge_sha:
                print(f"integrate: merged {tid}, but cannot read the merge SHA in {home}")
                return 1
            fstate.write_json(os.path.join(h.verdict_dir(plan), f"{h.safe_name(tid)}__integrated.json"),
                              {"plan": plan["id"], "task": tid, "repo": task["repo"], "branch": branch, "topic": topic,
                               "task_sha": head, "merge_sha": merge_sha, "at": h.now_utc()}, indent=2)
            h.sync_dependents(plan, reg, tid, a.send)  # sync prints send failures; the merge itself succeeded
    if merge_rc:
        if abort_rc and merging:
            print(f"integrate: merge --abort failed in {home}; resolve the merge before retrying")
        else:
            print(f"integrate: CONFLICT merging {branch} into {topic}: merge aborted, {topic} unchanged")
        for name in conflicts:
            print(f"  conflict: {name}")
        print(f"remedy: merge {topic} into {branch} in the task worktree (never rebase), "
              "resolve inside the owned paths, run a delta verify, then integrate again")
        return 3
    print(f"integrated {tid} @{head[:10]} into {topic} as {merge_sha[:10]}")
    return 0


def run(a, plan, reg, h):
    """CLI entry, with the host's existing gate/status/sync helpers supplied as a namespace."""
    task = h.find_task(plan, a.task) if a.task is not None else None
    topic = plan["topic"]
    if _refuse_protected(topic):
        return 2
    if not math.isfinite(a.timeout) or a.timeout < 0:
        h.die("--timeout must be a finite, non-negative number")
    try:
        if a.lock_only:
            return _lock_only(a, plan, reg, h)
        if a.command or a.repo:
            h.die("--repo and a command after -- require --lock-only")
        tid = task["id"]
        if h.xs_plan(plan, task):
            print(f"integrate: {tid} is tier XS: its commits are already on {topic}, nothing to merge")
            return 0
        info = h.repo_info(plan, reg, task["repo"])
        if not info["worktrees"]:
            print(f"integrate: repo {task['repo']} has no task worktrees: {tid} commits on {topic} directly, nothing to merge")
            return 0
        branch = h.task_branch(plan, info, task)
        head = h.git(info["path"], "rev-parse", "--verify", "--quiet", f"refs/heads/{branch}")[0] if info["path"] else None
        if head and h.is_ancestor(info["path"], head, f"refs/heads/{topic}"):
            print(f"integrate: {tid} @{head[:10]} is already in {topic}")
            return 0
        blockers, home = _blockers(plan, reg, task, info, branch, head, h)
        if blockers:
            return _print_blockers(tid, blockers)
        return _merge(a, plan, reg, task, info, branch, head, home, h)
    except LockBusy as e:
        print(str(e))
        return 4
    except OSError as e:
        print(f"integrate: {e}")
        return 1
