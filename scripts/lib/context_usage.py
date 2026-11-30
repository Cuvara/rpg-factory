"""Context size and token usage of agent sessions, read from their transcripts.

Read-only and stdlib-only: nothing here writes a file, starts a process or returns message text. Every return value
holds only numbers, model ids and paths.

Transcripts:
  Claude Code  <claude_config_dir()>/projects/<encoded cwd>/<session>.jsonl, one JSON object per line; subagent
               transcripts sit below it (<session>/subagents/agent-*.jsonl). The encoded cwd is the absolute working
               directory (native spelling on Windows) with every character outside [A-Za-z0-9] replaced by '-'.
               Claude Code writes one line per content block, so one assistant message can span several lines with
               the same message.id (and the same usage).
  Codex        <codex_home()>/sessions/YYYY/MM/DD/rollout-*.jsonl; the first line is a session_meta whose payload.cwd
               is the session's working directory; turn_context lines carry the model, event_msg token_count lines
               carry payload.info.last_token_usage (the last turn) and total_token_usage (running sum).

API (used by scripts/factory-pipeline.py `context`, `status`, `orca-wait` and `cost`):
  canon(path)                 one spelling of a path for matching
  claude_config_dir(), codex_home(), claude_project_dir(cwd)
  claude_transcripts(cwd)     every Claude transcript of cwd, subagents included
  codex_rollouts(cwd)         every Codex rollout whose session_meta cwd matches
  last_context(path)          {'tokens', 'source', 'model'}: the context size of the last turn
  context(cwd, transcript, session_id)
                              {'tokens', 'source', 'model', 'transcript', 'why'}: the session of cwd (its own
                              id first, else the newest)
  usage(path, since)           {model: {'in', 'cached', 'write', 'out'}} summed over one transcript (records
                              stamped before since skipped)
  parse_time(text)            a timezone-aware datetime from ISO 8601, or None
  usd(counts, price), weighted(counts, weights)
"""
import datetime
import json
import os
import re

KEYS = ("in", "cached", "write", "out")
_DRIVE = re.compile(r"^([A-Za-z]):(?:[\\/]|$)")
_POSIX_DRIVE = re.compile(r"^(?:/mnt)?/([A-Za-z])(/.*)?$")
_CHUNK = 1 << 16


def canon(path):
    """A path in one spelling for matching: forward slashes, no trailing slash, an MSYS (/c/x) or WSL (/mnt/c/x)
    drive path as c:/x, case-folded (the rule of _canon in scripts/factory-pipeline.py)."""
    p = str(path or "").replace("\\", "/").rstrip("/")
    m = _POSIX_DRIVE.match(p)
    if m:
        p = f"{m.group(1)}:{m.group(2) or ''}"
    return p.casefold()


def _home():
    return os.path.expanduser("~")


def claude_config_dir():
    """CLAUDE_CONFIG_DIR, else <home>/.claude."""
    return os.path.normpath(os.environ.get("CLAUDE_CONFIG_DIR") or os.path.join(_home(), ".claude"))


def codex_home():
    """CODEX_HOME, else <home>/.codex."""
    return os.path.normpath(os.environ.get("CODEX_HOME") or os.path.join(_home(), ".codex"))


def _absolute(cwd):
    """The absolute cwd as Claude Code records it. On Windows the native spelling (C:\\x\\y, also for /c/x/y and
    /mnt/c/x/y). A drive path (C:/x) counts as absolute on every OS, so a fixture cwd encodes the same everywhere."""
    p = str(cwd if cwd is not None else os.getcwd())
    if os.name == "nt":
        m = _POSIX_DRIVE.match(p.replace("\\", "/"))
        if m:
            p = f"{m.group(1)}:{m.group(2) or '/'}"
        p = os.path.abspath(p)
    elif not _DRIVE.match(p):
        p = os.path.abspath(p)
    m = _DRIVE.match(p)
    if m:
        p = m.group(1).upper() + p[1:]
    return p


def _encode(path):
    return re.sub(r"[^A-Za-z0-9]", "-", path)


def claude_project_dir(cwd=None):
    """<claude_config_dir()>/projects/<encoded absolute cwd>. When that directory is missing, a directory of the
    same name in another letter case is used (Windows paths are case-insensitive)."""
    projects = os.path.join(claude_config_dir(), "projects")
    name = _encode(_absolute(cwd))
    path = os.path.join(projects, name)
    if not os.path.isdir(path):
        try:
            for entry in os.listdir(projects):
                if entry.casefold() == name.casefold() and os.path.isdir(os.path.join(projects, entry)):
                    return os.path.join(projects, entry)
        except OSError:
            pass
    return path


def _walk_files(root, match):
    out = []
    if not os.path.isdir(root):
        return out
    for dirpath, _dirs, files in os.walk(root):
        for f in files:
            if match(f):
                out.append(os.path.join(dirpath, f))
    return sorted(out)


def claude_transcripts(cwd=None):
    """Every *.jsonl below the Claude project dir of cwd (subagent transcripts included); [] when it is missing."""
    return _walk_files(claude_project_dir(cwd), lambda f: f.endswith(".jsonl"))


def _session_meta(path, max_lines=5):
    """The session_meta payload of a Codex rollout (its first decodable lines only), else None."""
    try:
        with open(path, "r", encoding="utf-8", errors="replace") as fh:
            for _ in range(max_lines):
                line = fh.readline()
                if not line:
                    break
                d = _loads(line)
                if d is None:
                    continue
                if d.get("type") == "session_meta" and isinstance(d.get("payload"), dict):
                    return d["payload"]
                return None
    except OSError:
        pass
    return None


def codex_rollouts(cwd=None):
    """Every rollout-*.jsonl under <codex_home()>/sessions whose session_meta payload.cwd canon-matches cwd."""
    want = canon(_absolute(cwd))
    out = []
    for path in _walk_files(os.path.join(codex_home(), "sessions"),
                            lambda f: f.startswith("rollout-") and f.endswith(".jsonl")):
        meta = _session_meta(path)
        if meta and isinstance(meta.get("cwd"), str) and canon(meta["cwd"]) == want:
            out.append(path)
    return out


def _loads(line):
    try:
        d = json.loads(line)
    except (ValueError, TypeError):
        return None
    return d if isinstance(d, dict) else None


def _lines_reversed(path):
    """The lines of a file from the last to the first, read in chunks from the end (a lead's transcript can be large
    and only its tail matters)."""
    with open(path, "rb") as fh:
        fh.seek(0, os.SEEK_END)
        pos, rest = fh.tell(), b""
        while pos > 0:
            step = min(_CHUNK, pos)
            pos -= step
            fh.seek(pos)
            buf = fh.read(step) + rest
            parts = buf.split(b"\n")
            rest = parts[0]
            for raw in reversed(parts[1:]):
                if raw.strip():
                    yield raw.decode("utf-8", errors="replace")
        if rest.strip():
            yield rest.decode("utf-8", errors="replace")


def _first_record(path):
    try:
        with open(path, "r", encoding="utf-8", errors="replace") as fh:
            for line in fh:
                if line.strip():
                    d = _loads(line)
                    if d is not None:
                        return d
    except OSError:
        pass
    return None


def _is_claude_record(d):
    return "sessionId" in d or (d.get("type") in ("user", "assistant") and isinstance(d.get("message"), dict))


def _kind(path):
    """'codex' when the first record is a session_meta, 'claude' when a Claude Code record appears in the first lines,
    else None."""
    first = _first_record(path)
    if first is None:
        return None
    if first.get("type") == "session_meta":
        return "codex"
    try:
        with open(path, "r", encoding="utf-8", errors="replace") as fh:
            for i, line in enumerate(fh):
                if i >= 50:
                    break
                d = _loads(line)
                if d is not None and _is_claude_record(d):
                    return "claude"
    except OSError:
        pass
    return None


def _int(v):
    return v if isinstance(v, int) and not isinstance(v, bool) and v >= 0 else 0


def _claude_assistant(d):
    """(message, usage) of a counted Claude assistant record, else None: synthetic (API error) messages are skipped."""
    if d.get("type") != "assistant":
        return None
    msg = d.get("message")
    if not isinstance(msg, dict) or not isinstance(msg.get("usage"), dict):
        return None
    if msg.get("model") == "<synthetic>":
        return None
    return msg, msg["usage"]


def _claude_context(u):
    return _int(u.get("input_tokens")) + _int(u.get("cache_read_input_tokens")) + \
        _int(u.get("cache_creation_input_tokens"))


def _token_info(d):
    """payload.info of a Codex token_count event, else None."""
    if d.get("type") != "event_msg":
        return None
    p = d.get("payload")
    if not isinstance(p, dict) or p.get("type") != "token_count":
        return None
    info = p.get("info")
    return info if isinstance(info, dict) else None


def _turn_model(d):
    if d.get("type") != "turn_context":
        return None
    p = d.get("payload")
    m = p.get("model") if isinstance(p, dict) else None
    return m if isinstance(m, str) and m else None


def last_context(path):
    """The context size of the last turn of one transcript: {'tokens': int|None, 'source': 'claude'|'codex'|None,
    'model': str|None}.

    Claude Code: the last main-chain assistant record with message.usage (synthetic API-error records skipped; a
    sidechain record counts only in a file without main-chain records, such as a subagent transcript): input_tokens + cache_read_input_tokens + cache_creation_input_tokens, model = message.model.
    Codex: the last token_count event with info.last_token_usage: input_tokens (which includes the cached tokens) +
    cache_write_input_tokens, model = the last turn_context payload.model. tokens is None when the format is not
    recognised or no usage record exists; undecodable lines are skipped."""
    out = {"tokens": None, "source": None, "model": None}
    try:
        kind = _kind(path)
        if kind is None:
            return out
        out["source"] = kind
        if kind == "claude":
            side = None
            for line in _lines_reversed(path):
                if '"assistant"' not in line or '"usage"' not in line:
                    continue
                d = _loads(line)
                hit = _claude_assistant(d) if d else None
                if not hit:
                    continue
                if d.get("isSidechain") is True:
                    side = side or hit
                    continue
                side = hit
                break
            if side:
                msg, u = side
                out["tokens"] = _claude_context(u)
                out["model"] = msg.get("model") if isinstance(msg.get("model"), str) else None
            return out
        for line in _lines_reversed(path):
            if out["tokens"] is None and '"token_count"' in line:
                d = _loads(line)
                info = _token_info(d) if d else None
                last = info.get("last_token_usage") if info else None
                if isinstance(last, dict):
                    out["tokens"] = _int(last.get("input_tokens")) + _int(last.get("cache_write_input_tokens"))
            elif out["model"] is None and '"turn_context"' in line:
                d = _loads(line)
                out["model"] = _turn_model(d) if d else None
            if out["tokens"] is not None and out["model"] is not None:
                break
        return out
    except OSError:
        return {"tokens": None, "source": None, "model": None}


def _mtime(path):
    try:
        return os.path.getmtime(path)
    except OSError:
        return -1.0


def _newest(paths):
    paths = [p for p in paths if _mtime(p) >= 0]
    return max(paths, key=lambda p: (_mtime(p), p)) if paths else None


SESSION_ENV = ("CLAUDE_CODE_SESSION_ID", "CODEX_THREAD_ID", "CODEX_SESSION_ID")
_SESSION_ID = re.compile(r"^[A-Za-z0-9][A-Za-z0-9._-]*$")


def own_session_ids(cwd=None):
    """The session ids of the calling process from SESSION_ENV, in that order, when cwd is None or the current
    directory (an id belongs to the session the process runs in, whose transcripts sit under the current directory);
    [] for any other cwd. Only ids of [A-Za-z0-9._-] count (an id becomes part of a file name)."""
    if cwd is not None and canon(_absolute(cwd)) != canon(_absolute(None)):
        return []
    ids = [os.environ.get(k, "").strip() for k in SESSION_ENV]
    return [i for i in ids if _SESSION_ID.match(i)]


def _session_transcript(pdir, rollouts, ids):
    """The transcript of the first id that has one: the Claude Code <pdir>/<id>.jsonl, else the newest Codex rollout
    of cwd whose file name or session_meta id contains the id; None when no id has one."""
    for sid in ids:
        if not _SESSION_ID.match(sid):
            continue
        path = os.path.join(pdir, sid + ".jsonl")
        if os.path.isfile(path):
            return path
        hits = []
        for r in rollouts:
            meta = _session_meta(r) or {}
            if sid in os.path.basename(r) or (isinstance(meta.get("id"), str) and sid in meta["id"]):
                hits.append(r)
        if _newest(hits):
            return _newest(hits)
    return None


def context(cwd=None, transcript=None, session_id=None):
    """The context size of the session working in cwd: {'tokens', 'source', 'model', 'transcript', 'why'}.

    transcript given: last_context of that file. Otherwise the session's own transcript when an id is known:
    session_id, or with session_id None the caller's own ids (own_session_ids: CLAUDE_CODE_SESSION_ID,
    CODEX_THREAD_ID, CODEX_SESSION_ID, read only when cwd is None or the current directory); session_id '' reads no
    id. The id picks <Claude project dir>/<id>.jsonl, else the newest Codex rollout of cwd whose file name or
    session_meta id contains it: in a shared worktree several sessions write transcripts to one project dir, and the
    newest is often another session's. Without an id, or when no transcript has it, the newer by mtime of the newest
    top-level *.jsonl of the Claude project dir (subagent transcripts are not the session) and the newest Codex
    rollout of cwd. tokens is None with a why when nothing is usable: 'no transcript for <cwd>',
    'format not recognised: <file>' or 'no usage in <file>'."""
    if transcript is None:
        ids = own_session_ids(cwd) if session_id is None else ([str(session_id)] if session_id else [])
        cwd = _absolute(cwd)
        pdir = claude_project_dir(cwd)
        rollouts = codex_rollouts(cwd)
        transcript = _session_transcript(pdir, rollouts, ids) if ids else None
        if transcript is None:
            top = []
            try:
                top = [os.path.join(pdir, f) for f in os.listdir(pdir)
                       if f.endswith(".jsonl") and os.path.isfile(os.path.join(pdir, f))]
            except OSError:
                pass
            picks = [p for p in (_newest(top), _newest(rollouts)) if p]
            transcript = _newest(picks)
        if transcript is None:
            return {"tokens": None, "source": None, "model": None, "transcript": None,
                    "why": f"no transcript for {cwd}"}
    transcript = str(transcript)
    if not os.path.isfile(transcript):
        return {"tokens": None, "source": None, "model": None, "transcript": transcript,
                "why": f"no transcript for {transcript}"}
    got = last_context(transcript)
    why = None
    if got["source"] is None:
        why = f"format not recognised: {transcript}"
    elif got["tokens"] is None:
        why = f"no usage in {transcript}"
    return {"tokens": got["tokens"], "source": got["source"], "model": got["model"], "transcript": transcript,
            "why": why}


def _add(acc, model, counts):
    row = acc.setdefault(model, {k: 0 for k in KEYS})
    for k in KEYS:
        row[k] += counts[k]


def parse_time(text):
    """A timezone-aware datetime from an ISO 8601 string (a trailing Z and a naive value are UTC), else None."""
    if not isinstance(text, str) or not text.strip():
        return None
    t = text.strip()
    if t[-1:] in ("Z", "z"):
        t = t[:-1] + "+00:00"
    t = re.sub(r"(\.\d{6})\d+", lambda m: m.group(1), t)  # fromisoformat before 3.11 takes at most microseconds
    try:
        d = datetime.datetime.fromisoformat(t)
    except ValueError:
        return None
    return d if d.tzinfo else d.replace(tzinfo=datetime.timezone.utc)


def _before(d, since):
    """True when record d carries a timestamp before since (a record without a readable timestamp counts)."""
    if since is None or not isinstance(d, dict):
        return False
    t = parse_time(d.get("timestamp"))
    return t is not None and t < since


def _claude_usage(path, since=None):
    seen = {}
    with open(path, "r", encoding="utf-8", errors="replace") as fh:
        for n, line in enumerate(fh):
            if '"assistant"' not in line or '"usage"' not in line:
                continue
            d = _loads(line)
            hit = _claude_assistant(d) if d else None
            if not hit:
                continue
            if _before(d, since):
                continue
            msg, u = hit
            model = msg.get("model") if isinstance(msg.get("model"), str) and msg.get("model") else "unknown"
            key = msg.get("id") or d.get("requestId") or f"line:{n}"
            # one message spans several lines with the same id and usage: the last line of the id counts once
            seen[key] = (model, {"in": _int(u.get("input_tokens")), "cached": _int(u.get("cache_read_input_tokens")),
                                 "write": _int(u.get("cache_creation_input_tokens")),
                                 "out": _int(u.get("output_tokens"))})
    acc = {}
    for model, counts in seen.values():
        _add(acc, model, counts)
    return acc


def _codex_totals(t):
    return {"input": _int(t.get("input_tokens")), "cached": _int(t.get("cached_input_tokens")),
            "write": _int(t.get("cache_write_input_tokens")), "out": _int(t.get("output_tokens"))}


def _codex_usage(path, since=None):
    acc, model, prev = {}, "unknown", {"input": 0, "cached": 0, "write": 0, "out": 0}
    with open(path, "r", encoding="utf-8", errors="replace") as fh:
        for line in fh:
            if '"turn_context"' in line:
                d = _loads(line)
                m = _turn_model(d) if d else None
                if m:
                    model = m
                continue
            if '"token_count"' not in line:
                continue
            d = _loads(line)
            info = _token_info(d) if d else None
            total = info.get("total_token_usage") if info else None
            if not isinstance(total, dict):
                continue
            cur = _codex_totals(total)
            delta = {k: cur[k] - prev[k] for k in cur}
            if any(v < 0 for v in delta.values()):
                delta = dict(cur)  # the running total restarted: the new total is the delta
            prev = cur
            if not any(delta.values()) or _before(d, since):
                continue  # a turn before since still moves the running total, it is only not counted
            _add(acc, model, {"in": max(delta["input"] - delta["cached"], 0), "cached": delta["cached"],
                              "write": delta["write"], "out": delta["out"]})
    return acc


def usage(path, since=None):
    """Token usage per model summed over one transcript: {model: {'in', 'cached', 'write', 'out'}}; {} when the
    format is not recognised or the file cannot be read. With since (a timezone-aware datetime), a record whose
    `timestamp` (ISO 8601, on the Claude line and the Codex line alike) is before since is skipped; a record without a
    readable timestamp counts.

    Claude Code: every assistant message once (deduplicated by message.id, else requestId), in = input_tokens,
    cached = cache_read_input_tokens, write = cache_creation_input_tokens, out = output_tokens; '<synthetic>' is
    skipped. Codex: the deltas of info.total_token_usage between consecutive token_count events, attributed to the
    current turn_context model; in = input_tokens - cached_input_tokens, cached = cached_input_tokens,
    write = cache_write_input_tokens (0 when absent), out = output_tokens."""
    try:
        kind = _kind(path)
        if kind == "claude":
            return _claude_usage(path, since)
        if kind == "codex":
            return _codex_usage(path, since)
    except OSError:
        pass
    return {}


def _num(v):
    return v if isinstance(v, (int, float)) and not isinstance(v, bool) else 0


def usd(counts, price):
    """USD of one model's counts at price {'in', 'cached', 'write'?, 'out'} (USD per million tokens); a price without
    write charges write at the in rate."""
    rate = {k: _num(price.get(k)) for k in KEYS}
    if "write" not in price:
        rate["write"] = _num(price.get("in"))
    return sum(_num(counts.get(k)) * rate[k] for k in KEYS) / 1e6


def weighted(counts, weights):
    """Weighted tokens of one model's counts: sum of counts[k] * weights[k] over in, cached, write, out."""
    return float(sum(_num(counts.get(k)) * _num(weights.get(k)) for k in KEYS))
