"""Read only Codex configuration and installed cache names; never expose values."""
import functools
import os
import re
try:
    from .pluginroot import is_codex
except ImportError:
    from pluginroot import is_codex


def home():
    return os.environ.get("CODEX_HOME") or os.path.join(os.path.expanduser("~"), ".codex")


def config_path():
    return os.path.join(home(), "config.toml")


def config():
    try:
        import tomllib
        with open(config_path(), "rb") as fh:
            data = tomllib.load(fh)
            return data if isinstance(data, dict) else {}
    except (ImportError, OSError, ValueError):
        return {}


def hooks_state():
    """Read-only view of the Codex hook trust table (`[hooks.state.'<key>']` in config.toml).

    Returns (table, None) with table = {key: {'enabled': bool, 'trusted': bool}}: `enabled` is False only when the
    entry sets enabled = false (Codex runs the hook otherwise), `trusted` says whether a non-empty `trusted_hash` is
    stored. Returns (None, why) when the config cannot be read. Never returns, compares or computes a hash value."""
    try:
        import tomllib
    except ImportError:
        return None, 'no tomllib (Python 3.11+ reads the Codex config)'
    path = config_path()
    try:
        with open(path, "rb") as fh:
            data = tomllib.load(fh)
    except FileNotFoundError:
        return None, 'no Codex config at ' + path
    except OSError as e:
        return None, 'Codex config unreadable (' + type(e).__name__ + ')'
    except ValueError:
        return None, 'Codex config is not valid TOML'
    hooks = data.get("hooks") if isinstance(data, dict) else None
    state = hooks.get("state") if isinstance(hooks, dict) else None
    if not isinstance(state, dict):
        return {}, None
    out = {}
    for key, entry in state.items():
        if not isinstance(entry, dict):
            continue
        digest = entry.get("trusted_hash")
        out[str(key)] = {"enabled": entry.get("enabled") is not False,
                         "trusted": isinstance(digest, str) and bool(digest.strip())}
    return out, None


def enabled_plugins():
    if not is_codex():
        return set()
    plugins = config().get("plugins", {})
    if not isinstance(plugins, dict):
        return set()
    return {k.split("@", 1)[0] for k, v in plugins.items()
            if isinstance(v, dict) and v.get("enabled", False)}


def mcp_servers():
    if not is_codex():
        return set()
    servers = config().get("mcp_servers", {})
    return set(servers) if isinstance(servers, dict) else set()


def active_root():
    """Match Codex 0.164 core-plugin-common/installed.rs version selection."""
    base = os.path.join(home(), "plugins", "cache", "rpg-factory", "rpg-factory")
    try:
        versions = [v for v in os.listdir(base) if re.fullmatch(r"[A-Za-z0-9.+_-]+", v)
                    and v not in {".", ".."} and os.path.isdir(os.path.join(base, v))]
    except OSError:
        return None

    def key(v):
        m = re.fullmatch(r"(0|[1-9]\d*)\.(0|[1-9]\d*)\.(0|[1-9]\d*)(?:-([0-9A-Za-z.-]+))?(?:\+([0-9A-Za-z.-]+))?", v)
        if not m:
            return None
        pre = m[4]
        ids = pre.split(".") if pre else []
        if any(not x or (x.isdigit() and len(x) > 1 and x[0] == "0") for x in ids):
            return None
        return (tuple(map(int, m.group(1, 2, 3))), not pre,
                tuple((0, int(x)) if x.isdigit() else (1, x) for x in ids), m[5] or "")

    def compare(a, b):
        ka, kb = key(a), key(b)
        a, b = (ka, kb) if ka is not None and kb is not None else (a, b)
        return (a > b) - (a < b)

    version = "local" if "local" in versions else max(versions, key=functools.cmp_to_key(compare), default=None)
    return os.path.join(base, version) if version else None
