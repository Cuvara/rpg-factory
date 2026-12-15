#!/usr/bin/env python3
"""scripts/lib/model_policy.py over the shipped registry.json: step routes (pipeline.models.routes), resolve_step
(default entry, fallback when an agent is down, avoid-family and SAME_MODEL, prefer), the role -> step table,
the legacy resolve() wrapper, check() on mutated copies, the personal override file (routes, lead, prices) and the
personal routing file in the dev-flow format (tests/fixtures/model-policy/routing-sample.json, a byte copy of
docs/plans/routing-chains/routing-sample.json), and model_scope_widen.

Usage: tests/model-policy.test.py   (standalone; own temp TMPDIR and RPG_FACTORY_STATE_DIR; no network, no host tools)
Exit 1 on any failure.
"""
import copy
import json
import os
import shutil
import sys
import tempfile

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
TMP = tempfile.mkdtemp(prefix="model-policy-")
STATE = os.path.join(TMP, "state")
os.environ["TMPDIR"] = TMP
os.environ["RPG_FACTORY_STATE_DIR"] = STATE
for _var in ("RPG_FACTORY_MODEL_POLICY", "RPG_FACTORY_ROUTING"):
    os.environ.pop(_var, None)
sys.path.insert(0, os.path.join(ROOT, "scripts", "lib"))
sys.dont_write_bytecode = True
import model_policy as mp  # noqa: E402

with open(os.path.join(ROOT, "registry.json"), encoding="utf-8") as fh:
    REG = json.load(fh)
with open(os.path.join(ROOT, "skills", "delivery", "pipeline-defaults.json"), encoding="utf-8") as fh:
    DEFAULTS = json.load(fh)
SAMPLE_PATH = os.path.join(ROOT, "tests", "fixtures", "model-policy", "routing-sample.json")
with open(SAMPLE_PATH, encoding="utf-8") as fh:
    SAMPLE = json.load(fh)

STEPS = ("lead", "integrate", "planner", "explore", "mechanical", "impl", "impl-risk", "ui-draft", "qa", "qa-risk",
         "fix-1", "fix-1-risk", "fix-2", "fix-2-risk", "review", "ui-review")
AGENTS = ("claude", "codex")
LEAD_CHAIN = [{"agent": "claude", "model": "claude-opus-5-5", "effort": "medium"},
              {"agent": "codex", "model": "gpt-6.1-sol", "effort": "high"}]
EXPECTED_ROUTES = {
    "lead": {"use": "Task lead and run lead sessions: plan the task, dispatch sessions, record verdicts, integrate",
             "chain": LEAD_CHAIN},
    "integrate": {"use": "Integrator session: integration QA, gate, run report, PR and CI watch of one repo",
                  "chain": LEAD_CHAIN},
    "planner": {"use": "Plan authoring before any task is dispatched", "chain": LEAD_CHAIN},
}
for _step in STEPS:
    if _step not in EXPECTED_ROUTES:
        EXPECTED_ROUTES[_step] = {"use": SAMPLE["steps"][_step]["use"], "chain": SAMPLE["steps"][_step]["chain"]}
EXPECTED_SCOPE = {
    "claude": {"claude-opus-5-5": ["medium", "high", "xhigh"], "claude-sonnet-5-5": ["medium", "high"]},
    "codex": {"gpt-6.1-sol": ["medium", "high", "xhigh", "max"], "gpt-6-luna": ["medium", "high", "xhigh"],
              "gpt-6.1-terra": ["medium", "high"]},
}
LEGACY_STEP = {"light": "mechanical", "standard": "impl", "heavy": "impl-risk", "qa": "qa", "review": "review",
               "lead": "lead", "planner": "planner"}

passed = failed = 0


def ok(label):
    global passed
    passed += 1
    print("PASS  " + label)


def no(label, detail=""):
    global failed
    failed += 1
    print("FAIL  " + label)
    if detail:
        print("".join("      " + line + "\n" for line in str(detail).splitlines()), end="")


def expect(label, cond, detail=""):
    ok(label) if cond else no(label, detail)


def raises(fn):
    """The PolicyError text of fn(), None when it returns; any other exception is reported as its repr."""
    try:
        fn()
    except mp.PolicyError as exc:
        return str(exc)
    except Exception as exc:  # noqa: BLE001 - an unexpected exception is a failure, shown in the detail
        return "UNEXPECTED " + repr(exc)
    return None


def safe(fn, default=None):
    try:
        return fn()
    except Exception as exc:  # noqa: BLE001
        return default if default is not None else {"error": repr(exc)}


def entry(e):
    return {"agent": e["agent"], "model": e["model"], "effort": e["effort"]}


def picked(res):
    return {k: res.get(k) for k in ("agent", "model", "effort")} if isinstance(res, dict) else res


def write(name, data):
    path = os.path.join(TMP, name)
    with open(path, "w", encoding="utf-8") as fh:
        if isinstance(data, str):
            fh.write(data)
        else:
            json.dump(data, fh)
    return path


def base():
    return mp.load(REG, override=False, routing=False)


try:
    POLICY = base()
except Exception as exc:  # noqa: BLE001
    POLICY = None
    no("the shipped registry policy loads (no override, no routing file)", repr(exc))
if POLICY is None:
    print(f"model policy tests: {passed + failed} run, {passed} passed, {failed} failed")
    shutil.rmtree(TMP, ignore_errors=True)
    sys.exit(1)

print("-- constants and the shipped policy shape")
expect("STEPS is the design order", tuple(getattr(mp, "STEPS", ())) == STEPS, getattr(mp, "STEPS", None))
expect("EFFORTS are the known effort words",
       tuple(getattr(mp, "EFFORTS", ())) == ("low", "medium", "high", "xhigh", "max", "ultra"),
       getattr(mp, "EFFORTS", None))
expect("RUNNERS are orca and agent", tuple(getattr(mp, "RUNNERS", ())) == ("orca", "agent"))
expect("ROLES unchanged (legacy resolve roles)",
       tuple(mp.ROLES) == ("planner", "lead", "review", "qa", "light", "standard", "heavy"), mp.ROLES)
models = REG["pipeline"]["models"]
expect("registry routes list every step in STEPS order", list(models.get("routes", {})) == list(STEPS),
       list(models.get("routes", {})))
for step in STEPS:
    expect(f"registry route {step} matches the sample (lead, integrate and planner: the design)",
           models.get("routes", {}).get(step) == EXPECTED_ROUTES[step], models.get("routes", {}).get(step))
expect("registry scope is widened to every route model and effort", models.get("scope") == EXPECTED_SCOPE,
       models.get("scope"))
expect("registry lead.handoff_at is 200000", models.get("lead") == {"handoff_at": 200000}, models.get("lead"))
expect("registry prices are empty (point-in-time values live in a personal file)", models.get("prices") == {},
       models.get("prices"))
expect("registry token_weights", models.get("token_weights") == {"in": 1, "cached": 0.1, "write": 1.25, "out": 5},
       models.get("token_weights"))
expect("registry has no profiles", "profiles" not in models)
expect("registry has no runner (only a routing file sets one)", "runner" not in models)
dmodels = DEFAULTS["pipeline"]["models"]
expect("pipeline-defaults.json routes list every step in STEPS order", list(dmodels.get("routes", {})) == list(STEPS),
       list(dmodels.get("routes", {})))
with open(os.path.join(ROOT, "docs", "registry.schema.json"), encoding="utf-8") as fh:
    schema_routes = json.load(fh)["properties"]["pipeline"]["properties"]["models"]["properties"]["routes"]
expect("registry schema requires every route in STEPS order", schema_routes["required"] == list(STEPS),
       schema_routes["required"])
expect("registry schema route properties follow STEPS order", list(schema_routes["properties"]) == list(STEPS),
       list(schema_routes["properties"]))
for key in ("scope", "routes", "lead", "prices", "token_weights", "agent_tool_alias", "default_grade", "rubric"):
    expect(f"pipeline-defaults.json mirrors registry pipeline.models.{key}", dmodels.get(key) == models.get(key),
           dmodels.get(key))
expect("pipeline-defaults.json has no profiles", "profiles" not in dmodels)
msg = raises(lambda: mp.load(DEFAULTS, override=False, routing=False))
expect("pipeline-defaults.json policy loads and checks", msg is None, msg)

print("-- resolve_step: default resolution, both agents available")
for step in STEPS:
    res = safe(lambda: mp.resolve_step(POLICY, step, list(AGENTS)))
    first = entry(EXPECTED_ROUTES[step]["chain"][0])
    expect(f"{step}: the first chain entry, why 'first entry'",
           picked(res) == first and res.get("step") == step and res.get("why") == "first entry"
           and res.get("same_model") is None, res)

print("-- resolve_step: codex down -> the claude fallback")
for step in STEPS:
    chain = EXPECTED_ROUTES[step]["chain"]
    idx = next(i for i, e in enumerate(chain) if e["agent"] == "claude")
    want_why = "; ".join(f"{e['agent']} {e['model']} {e['effort']}: codex unavailable" for e in chain[:idx]) \
        or "first entry"
    res = safe(lambda: mp.resolve_step(POLICY, step, ["claude"]))
    expect(f"{step} with only claude: {chain[idx]['model']} {chain[idx]['effort']}, why '{want_why}'",
           picked(res) == entry(chain[idx]) and res.get("why") == want_why and res.get("same_model") is None, res)
res = safe(lambda: mp.resolve_step(POLICY, "impl", ["codex"]))
expect("impl with only codex: the codex default", picked(res) == entry(EXPECTED_ROUTES["impl"]["chain"][0]), res)
res = safe(lambda: mp.resolve_step(POLICY, "review", ["codex"]))
expect("review with only codex: skips claude, why names it",
       picked(res) == {"agent": "codex", "model": "gpt-6.1-sol", "effort": "xhigh"}
       and res.get("why") == "claude claude-opus-5-5 high: claude unavailable", res)
msg = raises(lambda: mp.resolve_step(POLICY, "impl", []))
expect("no agent available: PolicyError naming the step",
       msg is not None and "step impl: no chain entry is available and in scope" in msg, msg)

print("-- resolve_step: scope")
narrow = copy.deepcopy(POLICY)
narrow["scope"]["codex"]["gpt-6.1-sol"] = ["high", "xhigh", "max"]
res = safe(lambda: mp.resolve_step(narrow, "impl", list(AGENTS)))
expect("an entry outside the scope is skipped with its reason",
       picked(res) == {"agent": "claude", "model": "claude-sonnet-5-5", "effort": "high"}
       and res.get("why") == "codex gpt-6.1-sol medium: outside the model scope", res)
narrow["scope"]["claude"]["claude-sonnet-5-5"] = ["medium"]
msg = raises(lambda: mp.resolve_step(narrow, "impl", list(AGENTS)))
expect("no in-scope entry: PolicyError", msg is not None and "step impl: no chain entry" in msg, msg)

print("-- resolve_step: avoid (implementer family) and SAME_MODEL")
res = safe(lambda: mp.resolve_step(POLICY, "review", list(AGENTS), avoid="claude"))
expect("review avoid claude: codex gpt-6.1-sol xhigh, why names the avoided entry",
       picked(res) == {"agent": "codex", "model": "gpt-6.1-sol", "effort": "xhigh"}
       and res.get("why") == "claude claude-opus-5-5 high: avoided (implementer family)"
       and res.get("same_model") is None, res)
res = safe(lambda: mp.resolve_step(POLICY, "qa", list(AGENTS), avoid="codex"))
expect("qa avoid codex: claude sonnet high",
       picked(res) == {"agent": "claude", "model": "claude-sonnet-5-5", "effort": "high"}
       and res.get("why") == "codex gpt-6.1-sol high: avoided (implementer family)"
       and res.get("same_model") is None, res)
res = safe(lambda: mp.resolve_step(POLICY, "review", ["claude"], avoid="claude"))
expect("review avoid claude with codex down: SAME_MODEL on claude, exact text",
       picked(res) == {"agent": "claude", "model": "claude-opus-5-5", "effort": "high"}
       and res.get("same_model") == "SAME_MODEL (fallback: codex unavailable)"
       and str(res.get("why", "")).startswith("SAME_MODEL (fallback: codex unavailable)"), res)
res = safe(lambda: mp.resolve_step(POLICY, "qa", ["codex"], avoid="codex"))
expect("qa avoid codex with claude down: SAME_MODEL on codex",
       picked(res) == {"agent": "codex", "model": "gpt-6.1-sol", "effort": "high"}
       and res.get("same_model") == "SAME_MODEL (fallback: claude unavailable)"
       and str(res.get("why", "")).startswith("SAME_MODEL (fallback: claude unavailable)"), res)
res = safe(lambda: mp.resolve_step(POLICY, "review", list(AGENTS), avoid="gemini"))
expect("avoid an agent with no entry: the default, no SAME_MODEL",
       picked(res) == entry(EXPECTED_ROUTES["review"]["chain"][0]) and res.get("same_model") is None, res)

print("-- resolve_step: prefer")
res = safe(lambda: mp.resolve_step(POLICY, "impl", list(AGENTS), prefer="claude"))
expect("impl prefer claude: claude sonnet high, why names the skipped codex entry",
       picked(res) == {"agent": "claude", "model": "claude-sonnet-5-5", "effort": "high"}
       and res.get("why") == "codex gpt-6.1-sol medium: not preferred (prefer claude)", res)
res = safe(lambda: mp.resolve_step(POLICY, "impl", list(AGENTS), prefer="codex"))
expect("impl prefer codex (already first): first entry",
       picked(res) == entry(EXPECTED_ROUTES["impl"]["chain"][0]) and res.get("why") == "first entry", res)
res = safe(lambda: mp.resolve_step(POLICY, "impl", ["codex"], prefer="claude"))
expect("prefer an unavailable agent: the pool's first entry, why says no usable entry",
       picked(res) == entry(EXPECTED_ROUTES["impl"]["chain"][0])
       and "prefer claude: no usable entry" in str(res.get("why", "")), res)
res = safe(lambda: mp.resolve_step(POLICY, "review", list(AGENTS), avoid="claude", prefer="claude"))
expect("avoid beats prefer", isinstance(res, dict) and res.get("agent") == "codex" and res.get("same_model") is None,
       res)

print("-- resolve_step: unknown step")
msg = raises(lambda: mp.resolve_step(POLICY, "deploy", list(AGENTS)))
expect("unknown step: PolicyError naming the step and the steps",
       msg is not None and "unknown step 'deploy'" in msg and "lead" in msg and "ui-review" in msg, msg)

print("-- step_for: the role -> step table")
for args, kwargs, want in (
    (("implement",), {"grade": "light"}, "mechanical"),
    (("implement",), {"grade": "standard"}, "impl"),
    (("implement",), {"grade": "heavy"}, "impl-risk"),
    (("light",), {}, "mechanical"),
    (("standard",), {}, "impl"),
    (("heavy",), {}, "impl-risk"),
    (("qa",), {}, "qa"),
    (("qa",), {"grade": "light"}, "qa"),
    (("qa",), {"grade": "standard"}, "qa"),
    (("qa",), {"grade": "heavy"}, "qa-risk"),
    (("review",), {}, "review"),
    (("review",), {"grade": "heavy"}, "review"),
    (("subagent",), {}, "explore"),
    (("subagent",), {"grade": "heavy"}, "explore"),
    (("lead",), {}, "lead"),
    (("integrate",), {}, "integrate"),
    (("planner",), {}, "planner"),
    (("fix",), {"fix_round": 1}, "fix-1"),
    (("fix",), {"fix_round": 1, "grade": "heavy"}, "fix-1-risk"),
    (("fix",), {"fix_round": 1, "grade": "standard"}, "fix-1"),
    (("fix",), {"fix_round": 2}, "fix-2"),
    (("fix",), {"fix_round": 2, "grade": "heavy"}, "fix-2-risk"),
):
    got = safe(lambda: mp.step_for(*args, **kwargs))
    expect(f"step_for{args + tuple(f'{k}={v}' for k, v in kwargs.items())} -> {want}", got == want, got)
msg = raises(lambda: mp.step_for("fix", fix_round=3))
expect("fix round 3: PolicyError", msg is not None and "no fix round 3 (fix rounds: 1, 2)" in msg, msg)
msg = raises(lambda: mp.step_for("fix", grade="heavy", fix_round=3))
expect("fix round 3 heavy: PolicyError", msg is not None and "no fix round 3" in msg, msg)
for bad in (0, True, None, "1"):
    msg = raises(lambda: mp.step_for("fix", fix_round=bad))
    expect(f"fix round {bad!r}: PolicyError", msg is not None and not msg.startswith("UNEXPECTED"), msg)
msg = raises(lambda: mp.step_for("implement"))
expect("implement without a grade: PolicyError", msg is not None and not msg.startswith("UNEXPECTED"), msg)
msg = raises(lambda: mp.step_for("implement", grade="epic"))
expect("implement with an unknown grade: PolicyError", msg is not None and not msg.startswith("UNEXPECTED"), msg)
msg = raises(lambda: mp.step_for("janitor"))
expect("unknown role: PolicyError naming the role", msg is not None and "janitor" in msg, msg)

print("-- resolve(): the legacy wrapper")
for role in mp.ROLES:
    for agent in AGENTS:
        chain = EXPECTED_ROUTES[LEGACY_STEP[role]]["chain"]
        want = next(({"model": e["model"], "effort": e["effort"]} for e in chain if e["agent"] == agent), None)
        got = safe(lambda: mp.resolve(POLICY, agent, role))
        expect(f"resolve {agent} {role} -> route {LEGACY_STEP[role]}: {want}", got == want, got)
msg = raises(lambda: mp.resolve(POLICY, "claude", "janitor"))
expect("resolve unknown role: PolicyError naming the role", msg is not None and "janitor" in msg, msg)
msg = raises(lambda: mp.resolve(POLICY, "gemini", "lead"))
expect("resolve unknown agent: PolicyError naming route and agent",
       msg is not None and "gemini lead: route lead has no in-scope entry for gemini" in msg, msg)
narrow = copy.deepcopy(POLICY)
narrow["scope"]["claude"]["claude-opus-5-5"] = ["high", "xhigh"]
msg = raises(lambda: mp.resolve(narrow, "claude", "lead"))
expect("resolve with the agent's entry outside the scope: PolicyError",
       msg is not None and "claude lead: route lead has no in-scope entry for claude" in msg, msg)
expect("in_scope still works", mp.in_scope(POLICY, "codex", "gpt-6.1-sol", "max")
       and not mp.in_scope(POLICY, "claude", "claude-sonnet-5-5", "xhigh"))
expect("alias still works", mp.alias(POLICY, "claude-opus-5-5") == "opus" and mp.alias(POLICY, "gpt-6.1-sol") is None)

print("-- check(): shipped registry and mutated copies")
errs = safe(lambda: mp.check(mp.policy_of(REG)), default=["UNEXPECTED exception"])
expect("check() is empty on the shipped registry (pipeline.agents from the registry)", errs == [], errs)
errs = safe(lambda: mp.check(mp.policy_of(REG), agents=list(AGENTS)), default=["UNEXPECTED exception"])
expect("check() is empty with explicit agents", errs == [], errs)


def mutated_errors(fn, agents=None):
    pol = mp.policy_of(REG)
    fn(pol)
    return mp.check(pol, agents) if agents is not None else mp.check(pol)


def chain_of(step):
    return lambda p: p["routes"][step]["chain"]


def set_entry(step, i, **kw):
    return lambda p: p["routes"][step]["chain"][i].update(kw)


CHECK_CASES = (
    ("profiles present", lambda p: p.update(profiles={}), "profiles: removed, use routes"),
    ("unknown scope effort", lambda p: p["scope"]["claude"]["claude-opus-5-5"].append("turbo"),
     "scope claude/claude-opus-5-5: unknown effort turbo"),
    ("routes not an object", lambda p: p.update(routes=[]), "routes"),
    ("routes missing", lambda p: p.pop("routes"), "routes"),
    ("missing step", lambda p: p["routes"].pop("qa"), "routes: missing step qa"),
    ("unknown step", lambda p: p["routes"].update(deploy={"use": "x", "chain": LEAD_CHAIN}),
     "routes: unknown step deploy (use "),
    ("empty use", lambda p: p["routes"]["impl"].update(use=""), "routes impl: use must be a non-empty string"),
    ("missing use", lambda p: p["routes"]["impl"].pop("use"), "routes impl: use must be a non-empty string"),
    ("empty chain", lambda p: p["routes"]["impl"].update(chain=[]), "routes impl: chain must name at least one entry"),
    ("chain not a list", lambda p: p["routes"]["impl"].update(chain={}),
     "routes impl: chain must name at least one entry"),
    ("entry without effort", lambda p: p["routes"]["impl"]["chain"][0].pop("effort"),
     "routes impl/chain[0]: needs string agent, model and effort"),
    ("entry with a non-string model", set_entry("impl", 1, model=5),
     "routes impl/chain[1]: needs string agent, model and effort"),
    ("entry with an extra key", set_entry("impl", 0, note="x"), "routes impl/chain[0]: unknown key note"),
    ("entry agent not in pipeline.agents", set_entry("review", 2, agent="gemini"),
     "routes review/chain[2]: agent gemini is not in pipeline.agents"),
    ("entry outside the scope", set_entry("impl", 1, effort="xhigh"),
     "routes impl/chain[1]: claude claude-sonnet-5-5 / xhigh is outside the scope"),
    ("entry with an unknown model", set_entry("lead", 0, model="claude-haiku-5-5"),
     "routes lead/chain[0]: claude claude-haiku-5-5 / medium is outside the scope"),
    ("lead.handoff_at zero", lambda p: p["lead"].update(handoff_at=0), "lead.handoff_at must be a positive integer"),
    ("lead.handoff_at bool", lambda p: p["lead"].update(handoff_at=True), "lead.handoff_at must be a positive integer"),
    ("lead.handoff_at string", lambda p: p["lead"].update(handoff_at="200000"),
     "lead.handoff_at must be a positive integer"),
    ("lead.handoff_at missing", lambda p: p["lead"].pop("handoff_at"), "lead.handoff_at must be a positive integer"),
    ("lead unknown key", lambda p: p["lead"].update(foo=1), "lead: unknown key foo"),
    ("prices as_of empty", lambda p: p.update(prices={"as_of": ""}), "as_of"),
    ("prices negative", lambda p: p.update(prices={"as_of": "2026-11-30",
                                                    "claude-opus-5-5": {"in": -1, "cached": 1, "out": 1}}),
     "prices claude-opus-5-5: "),
    ("prices bool", lambda p: p.update(prices={"as_of": "2026-11-30",
                                                "claude-opus-5-5": {"in": True, "cached": 1, "out": 1}}),
     "prices claude-opus-5-5: "),
    ("prices missing out", lambda p: p.update(prices={"as_of": "2026-11-30",
                                                       "claude-opus-5-5": {"in": 1, "cached": 1}}),
     "prices claude-opus-5-5: "),
    ("prices unknown key", lambda p: p.update(prices={"as_of": "2026-11-30",
                                                       "claude-opus-5-5": {"in": 1, "cached": 1, "out": 1, "x": 1}}),
     "prices claude-opus-5-5: "),
    ("prices model not an object", lambda p: p.update(prices={"as_of": "2026-11-30", "claude-opus-5-5": 3}),
     "prices claude-opus-5-5: "),
    ("token_weights missing out", lambda p: p["token_weights"].pop("out"), "token_weights: "),
    ("token_weights extra key", lambda p: p["token_weights"].update(x=1), "token_weights: "),
    ("token_weights negative", lambda p: p["token_weights"].update(cached=-0.1), "token_weights: "),
    ("runner unknown", lambda p: p.update(runner="cloud"), "runner must be orca or agent"),
    ("default_grade unknown", lambda p: p.update(default_grade="epic"), "default_grade must be one of"),
)
for label, fn, needle in CHECK_CASES:
    errs = safe(lambda: mutated_errors(fn), default=["UNEXPECTED exception"])
    expect(f"check() reports {label}", any(needle in e for e in errs), errs)
for label, fn in (
    ("valid prices with an optional write", lambda p: p.update(prices={
        "as_of": "2026-11-30", "claude-opus-5-5": {"in": 5, "cached": 0.5, "write": 6.25, "out": 25},
        "gpt-6.1-sol": {"in": 1.25, "cached": 0.125, "out": 10}})),
    ("runner orca", lambda p: p.update(runner="orca")),
    ("runner agent", lambda p: p.update(runner="agent")),
    ("zero token weight", lambda p: p["token_weights"].update(cached=0)),
):
    errs = safe(lambda: mutated_errors(fn), default=["UNEXPECTED exception"])
    expect(f"check() accepts {label}", errs == [], errs)
errs = safe(lambda: mutated_errors(lambda p: None, agents=["claude"]), default=["UNEXPECTED exception"])
expect("check(agents=[claude]) rejects every codex entry",
       any("agent codex is not in pipeline.agents" in e for e in errs), errs)


def no_agents(p):
    p.pop("pipeline_agents", None)
    p["routes"]["review"]["chain"][2]["agent"] = "gemini"


errs = safe(lambda: mutated_errors(no_agents), default=["UNEXPECTED exception"])
expect("without pipeline agents the membership check is skipped (scope still checked)",
       not any("pipeline.agents" in e for e in errs) and any("outside the scope" in e for e in errs), errs)

print("-- personal override file (model-policy.json)")
pol = safe(lambda: mp.load(REG, override={"routes": {"impl": {"chain": [
    {"agent": "claude", "model": "claude-opus-5-5", "effort": "high"}]}}}, routing=False))
expect("override routes replace a step's chain and keep the registry use",
       isinstance(pol, dict) and "routes" in pol
       and pol["routes"]["impl"] == {"use": EXPECTED_ROUTES["impl"]["use"],
                                     "chain": [{"agent": "claude", "model": "claude-opus-5-5", "effort": "high"}]}
       and pol["routes"]["qa"] == EXPECTED_ROUTES["qa"], pol)
pol = safe(lambda: mp.load(REG, override={"routes": {"impl": {"use": "Mine", "chain": LEAD_CHAIN}}}, routing=False))
expect("override routes may replace use", isinstance(pol, dict) and pol.get("routes", {}).get("impl")
       == {"use": "Mine", "chain": LEAD_CHAIN}, pol)
pol = safe(lambda: mp.load(REG, override={"lead": {"handoff_at": 150000}}, routing=False))
expect("override lead.handoff_at", isinstance(pol, dict) and pol.get("lead") == {"handoff_at": 150000}, pol)
price = {"in": 5, "cached": 0.5, "write": 6.25, "out": 25}
pol = safe(lambda: mp.load(REG, override={"prices": {"as_of": "2026-11-30", "claude-opus-5-5": price}},
                           routing=False))
expect("override prices", isinstance(pol, dict)
       and pol.get("prices") == {"as_of": "2026-11-30", "claude-opus-5-5": price}, pol)
pol = safe(lambda: mp.load(REG, override={"scope": {"codex": {
    "gpt-6.1-sol": ["medium", "high", "xhigh", "max"], "gpt-6-luna": ["medium", "high", "xhigh"]}}}, routing=False))
expect("override scope narrows an agent (unused model dropped)",
       isinstance(pol, dict) and "gpt-6.1-terra" not in pol.get("scope", {}).get("codex", {"gpt-6.1-terra": 1}), pol)
of = write("override-profiles.json", {"profiles": {"claude": {}}})
msg = raises(lambda: mp.load(REG, override=of, routing=False))
expect("override profiles rejected, naming the file",
       msg is not None and "profiles was replaced by routes" in msg and of in msg, msg)
of = write("override-step.json", {"routes": {"deploy": {"chain": LEAD_CHAIN}}})
msg = raises(lambda: mp.load(REG, override=of, routing=False))
expect("override unknown step rejected, naming the file and routes.<step>",
       msg is not None and of in msg and "routes.deploy" in msg, msg)
of = write("override-unknown.json", {"backend": "orca"})
msg = raises(lambda: mp.load(REG, override=of, routing=False))
expect("override unknown key rejected", msg is not None and of in msg and "backend" in msg, msg)
of = write("override-outside.json", {"routes": {"impl": {"chain": [
    {"agent": "claude", "model": "claude-sonnet-5-5", "effort": "xhigh"}]}}})
msg = raises(lambda: mp.load(REG, override=of, routing=False))
expect("override route outside the scope fails check, prefix names the override",
       msg is not None and f"plus override {of}" in msg and "outside the scope" in msg, msg)
of = write("override-narrow.json", {"scope": {"claude": {"claude-opus-5-5": ["high"]}}})
msg = raises(lambda: mp.load(REG, override=of, routing=False))
expect("override scope that strands a route entry fails check (never silently dispatched)",
       msg is not None and "outside the scope" in msg, msg)
msg = raises(lambda: mp.load(REG, override=os.path.join(TMP, "missing.json"), routing=False))
expect("a named override file that is missing is an error", msg is not None and "missing.json" in msg, msg)
of = write("override-env.json", {"lead": {"handoff_at": 123456}})
os.environ["RPG_FACTORY_MODEL_POLICY"] = of
expect("override_path() follows RPG_FACTORY_MODEL_POLICY", mp.override_path() == of, mp.override_path())
pol = safe(lambda: mp.load(REG, routing=False))
expect("load() reads the override from RPG_FACTORY_MODEL_POLICY",
       isinstance(pol, dict) and pol.get("lead") == {"handoff_at": 123456}, pol)
del os.environ["RPG_FACTORY_MODEL_POLICY"]
expect("override_path() default is <state>/model-policy.json",
       mp.override_path() == os.path.join(STATE, "model-policy.json"), mp.override_path())

print("-- personal routing file (dev-flow format)")
expect("the fixture is a byte copy of the plan's sample", open(SAMPLE_PATH, "rb").read() == open(
    os.path.join(ROOT, "docs", "plans", "routing-chains", "routing-sample.json"), "rb").read()
    if os.path.exists(os.path.join(ROOT, "docs", "plans", "routing-chains", "routing-sample.json")) else True)
pol = safe(lambda: mp.load(REG, override=False, routing=SAMPLE_PATH))
good = isinstance(pol, dict) and "routes" in pol
expect("the sample translates and validates", good, pol)
if good:
    expect("sample backend orca -> runner orca", pol.get("runner") == "orca", pol.get("runner"))
    expect("sample lead.handoffAt -> lead.handoff_at 200000", pol.get("lead") == {"handoff_at": 200000}, pol.get("lead"))
    expect("sample $comment keys are ignored (prices stay empty)", pol.get("prices") == {}, pol.get("prices"))
    expect("sample routes equal the sample steps",
           all(pol["routes"].get(s) == {"use": v["use"], "chain": v["chain"]} for s, v in SAMPLE["steps"].items()),
           pol["routes"])
    expect("sample lead and planner come from the registry",
           pol["routes"].get("lead") == EXPECTED_ROUTES["lead"]
           and pol["routes"].get("planner") == EXPECTED_ROUTES["planner"], pol["routes"])
    want_scope = copy.deepcopy(EXPECTED_SCOPE)
    for agent, ms in want_scope.items():
        for model in list(ms):
            if model in SAMPLE["efforts"]:
                ms[model] = [e for e in EXPECTED_SCOPE[agent][model] if e in SAMPLE["efforts"][model]]
    expect("sample efforts narrow the scope to the registry efforts it lists", pol.get("scope") == want_scope,
           pol.get("scope"))
narrow_routing = {"$comment": "narrow luna", "efforts": {"gpt-6-luna": ["xhigh", "ultra"]}, "steps": {
    "explore": {"chain": [{"agent": "claude", "model": "claude-sonnet-5-5", "effort": "medium"}]},
    "mechanical": {"$comment": "x", "use": "Mine",
                   "chain": [{"agent": "claude", "model": "claude-sonnet-5-5", "effort": "medium"}]}}}
rf = write("routing-narrow.json", narrow_routing)
pol = safe(lambda: mp.load(REG, override=False, routing=rf))
expect("routing efforts narrow one model (registry order, unknown-to-registry efforts dropped)",
       isinstance(pol, dict) and pol.get("scope", {}).get("codex", {}).get("gpt-6-luna") == ["xhigh"]
       and pol["scope"]["codex"].get("gpt-6.1-sol") == EXPECTED_SCOPE["codex"]["gpt-6.1-sol"], pol)
expect("routing steps keep the registry use when omitted and take a given one",
       isinstance(pol, dict) and pol.get("routes", {}).get("explore", {}).get("use") == EXPECTED_ROUTES["explore"]["use"]
       and pol["routes"]["mechanical"]["use"] == "Mine" and "$comment" not in pol["routes"]["mechanical"], pol)
expect("no routing file: no runner", "runner" not in POLICY)
rf = write("routing-cli.json", {"backend": "cli"})
pol = safe(lambda: mp.load(REG, override=False, routing=rf))
expect("backend cli -> runner agent", isinstance(pol, dict) and pol.get("runner") == "agent", pol)
rf = write("routing-env.json", {"backend": "cli", "lead": {"handoffAt": 90000}})
os.environ["RPG_FACTORY_ROUTING"] = rf
expect("routing_path() follows RPG_FACTORY_ROUTING", safe(lambda: mp.routing_path()) == rf,
       safe(lambda: mp.routing_path()))
pol = safe(lambda: mp.load(REG, override=False))
expect("load() reads the routing file from RPG_FACTORY_ROUTING",
       isinstance(pol, dict) and pol.get("runner") == "agent" and pol.get("lead") == {"handoff_at": 90000}, pol)
del os.environ["RPG_FACTORY_ROUTING"]
default_routing = os.path.join(STATE, "routing.json")
expect("routing_path() default is <state>/routing.json", safe(lambda: mp.routing_path()) == default_routing,
       safe(lambda: mp.routing_path()))
pol = safe(lambda: mp.load(REG, override=False))
expect("no default routing file is fine", isinstance(pol, dict) and "runner" not in pol, pol)
os.makedirs(STATE, exist_ok=True)
shutil.copyfile(SAMPLE_PATH, default_routing)
pol = safe(lambda: mp.load(REG, override=False))
expect("load() reads <state>/routing.json by default", isinstance(pol, dict) and pol.get("runner") == "orca", pol)
os.remove(default_routing)
msg = raises(lambda: mp.load(REG, override=False, routing=os.path.join(TMP, "no-routing.json")))
expect("a named routing file that is missing is an error", msg is not None and "no-routing.json" in msg, msg)

print("-- routing file then override file")
rf = write("routing-order.json", {"lead": {"handoffAt": 100000},
                                  "prices": {"gpt-6.1-sol": {"in": 1.25, "cached": 0.125, "out": 10}},
                                  "steps": {"impl": {"chain": LEAD_CHAIN}}})
of = write("override-order.json", {"lead": {"handoff_at": 150000},
                                   "prices": {"as_of": "2026-11-30", "claude-opus-5-5": price},
                                   "routes": {"impl": {"chain": [
                                       {"agent": "claude", "model": "claude-sonnet-5-5", "effort": "high"}]}}})
pol = safe(lambda: mp.load(REG, override=of, routing=rf))
expect("the override wins over the routing file (lead, routes)",
       isinstance(pol, dict) and pol.get("lead") == {"handoff_at": 150000}
       and pol.get("routes", {}).get("impl", {}).get("chain")
       == [{"agent": "claude", "model": "claude-sonnet-5-5", "effort": "high"}], pol)
expect("prices merge per key across both files",
       isinstance(pol, dict) and pol.get("prices") == {"as_of": "2026-11-30", "claude-opus-5-5": price,
                                                       "gpt-6.1-sol": {"in": 1.25, "cached": 0.125, "out": 10}}, pol)
of = write("override-bad-lead.json", {"lead": {"handoff_at": 0}})
msg = raises(lambda: mp.load(REG, override=of, routing=SAMPLE_PATH))
expect("an error after both files names both sources",
       msg is not None and f"registry plus routing file {SAMPLE_PATH} plus override {of}" in msg
       and "lead.handoff_at must be a positive integer" in msg, msg)

print("-- routing file errors name the file and the key")
for label, data, needle in (
    ("unknown key", {"foo": 1}, "unknown key foo (allowed: backend, lead, prices, efforts, steps)"),
    ("unknown lead key", {"lead": {"handoffAt": 1000, "x": 2}}, "unknown key lead.x"),
    ("unknown step", {"steps": {"deploy": {"chain": LEAD_CHAIN}}}, "unknown key steps.deploy"),
    ("unknown step key", {"steps": {"impl": {"chain": LEAD_CHAIN, "x": 1}}}, "unknown key steps.impl.x"),
    ("bad effort", {"efforts": {"gpt-6.1-sol": ["turbo"]}}, "efforts.gpt-6.1-sol: bad effort turbo"),
    ("efforts not a list", {"efforts": {"gpt-6.1-sol": "high"}}, "efforts.gpt-6.1-sol: bad effort"),
    ("efforts empty", {"efforts": {"gpt-6.1-sol": []}}, "efforts.gpt-6.1-sol"),
    ("model outside the registry scope", {"efforts": {"gpt-9": ["high"]}},
     "efforts.gpt-9: model is outside the registry scope"),
    ("no effort inside the registry scope", {"efforts": {"gpt-6-luna": ["low", "ultra"]}},
     "efforts.gpt-6-luna: no effort inside the registry scope"),
    ("bad backend", {"backend": "cloud"}, "backend must be orca or cli"),
    ("bad handoffAt (check after translation)", {"lead": {"handoffAt": -5}},
     "lead.handoff_at must be a positive integer"),
    ("step chain outside the scope", {"steps": {"impl": {"chain": [
        {"agent": "claude", "model": "claude-sonnet-5-5", "effort": "max"}]}}}, "outside the scope"),
):
    rf = write("routing-bad.json", data)
    msg = raises(lambda: mp.load(REG, override=False, routing=rf))
    expect(f"routing {label}: PolicyError naming the file and key",
           msg is not None and rf in msg and needle in msg, msg)
rf = write("routing-not-json.json", "{not json")
msg = raises(lambda: mp.load(REG, override=False, routing=rf))
expect("routing file that is not JSON: PolicyError naming the file",
       msg is not None and rf in msg and not msg.startswith("UNEXPECTED"), msg)

print("-- model_scope_widen keeps working")
widen_entry = {"agent": "claude", "model": "claude-sonnet-5-5", "efforts": ["xhigh"], "basis": "owner-approved",
               "reason": "test widening"}
wide = safe(lambda: mp.widen(POLICY, [widen_entry]))
expect("widen adds the effort", isinstance(wide, dict)
       and mp.in_scope(wide, "claude", "claude-sonnet-5-5", "xhigh")
       and not mp.in_scope(POLICY, "claude", "claude-sonnet-5-5", "xhigh"), wide)
errs, notes = mp.widen_problems(POLICY, [{"agent": "claude"}])
expect("widen_problems reports a broken entry", any("missing key model" in e for e in errs), errs)
errs, notes = mp.widen_problems(POLICY, [dict(widen_entry, efforts=["high"])])
expect("widen_problems notes an entry already in scope", errs == [] and any("already in the model scope" in n
                                                                            for n in notes), (errs, notes))
expect("widening_for finds the granting entry",
       mp.widening_for(POLICY, [widen_entry], "claude", "claude-sonnet-5-5", "xhigh") == widen_entry)
expect("widening_text", mp.widening_text(widen_entry)
       == "claude claude-sonnet-5-5 [xhigh] (basis owner-approved: test widening)", mp.widening_text(widen_entry))
pol = safe(lambda: mp.load_for_plan(REG, {"model_scope_widen": [widen_entry]}, override=False, routing=False))
expect("load_for_plan applies the plan's widening",
       isinstance(pol, dict) and "scope" in pol and mp.in_scope(pol, "claude", "claude-sonnet-5-5", "xhigh"), pol)
res = safe(lambda: mp.resolve_step(pol, "impl", ["claude"]))
expect("resolve_step works on a widened policy", picked(res) == {"agent": "claude", "model": "claude-sonnet-5-5",
                                                                 "effort": "high"}, res)

print(f"model policy tests: {passed + failed} run, {passed} passed, {failed} failed")
shutil.rmtree(TMP, ignore_errors=True)
sys.exit(1 if failed else 0)
