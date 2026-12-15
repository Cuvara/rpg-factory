"""Model policy of the delivery pipeline: which agent, model and effort each pipeline step runs with.

Source of truth: registry `pipeline.models` (scope, agent_tool_alias, routes, lead, prices, token_weights,
default_grade, rubric). Policy text: skills/delivery/references/delivery.md section 10 "Model choice". Nothing here
runs an agent or writes a file.

  scope          agent -> model id -> allowed efforts: what may run at all.
  routes         step -> {"use": text, "chain": [{"agent", "model", "effort"}, ...]}: the first chain entry is the
                 default, the rest are fallbacks in order. Every entry is inside scope and names an agent of
                 pipeline.agents (check()). Steps: STEPS; roles map to steps through ROLE_STEPS (step_for()).
  lead           {"handoff_at": tokens}: a lead hands off to a fresh session once its context reaches it.
  prices         model -> {"in", "cached", "write"?, "out"} USD per million tokens, plus "as_of". Empty in the
                 registry: prices are point-in-time values the owner fills in a personal file.
  token_weights  {"in", "cached", "write", "out"}: weighted tokens for a model without a price.
  runner         optional, orca | agent: set only by a personal routing file's backend.

resolve_step() picks the first chain entry whose agent is available and in scope, honouring `avoid` (the
implementer's family, for review and qa; only that family left = SAME_MODEL) and `prefer`. resolve() is the legacy
agent/role wrapper over the same routes.

Personal files (not committed) are merged over the registry in this order and the result is re-checked, so an entry
left outside a narrowed scope is an error, never silently dispatched:

  routing file   $RPG_FACTORY_ROUTING, else <persistent state dir>/routing.json (lib/fstate.py), the dev-flow
                 routing format: {"backend": "orca"|"cli", "lead": {"handoffAt": n}, "prices": {...},
                 "efforts": {model: [efforts]}, "steps": {step: {"use", "chain"}}}; keys starting with "$" are
                 comments. efforts narrows the scope of each model it names; steps replaces those routes.
  override       $RPG_FACTORY_MODEL_POLICY, else <persistent state dir>/model-policy.json:
                 {"scope": {"claude": {"claude-sonnet-5-5": ["high"]}}, "routes": {"impl": {"chain": [...]}},
                  "lead": {"handoff_at": n}, "prices": {...}}

Both may only narrow the registry scope (models and efforts must already be in it). A missing default file is no
override. An individual plan may then widen scope with documented owner approval or necessity (model_scope_widen);
routes remain unchanged.
"""
import copy
import json
import os

import fstate

GRADES = ("light", "standard", "heavy")
ROLES = ("planner", "lead", "review", "qa") + GRADES  # legacy roles of resolve()
EFFORTS = ("low", "medium", "high", "xhigh", "max", "ultra")
STEPS = ("lead", "planner", "explore", "mechanical", "impl", "impl-risk", "ui-draft", "qa", "qa-risk",
         "fix-1", "fix-1-risk", "fix-2", "fix-2-risk", "review", "ui-review", "integrate")
RUNNERS = ("orca", "agent")
BACKENDS = {"orca": "orca", "cli": "agent"}
TOKEN_KINDS = ("in", "cached", "write", "out")
OVERRIDE_KEYS = ("scope", "routes", "lead", "prices", "description")
ROUTING_KEYS = ("backend", "lead", "prices", "efforts", "steps")
WIDEN_BASES = ("owner-approved", "necessary")
WIDEN_KEYS = ("agent", "model", "efforts", "basis", "reason")
CHAIN_KEYS = ("agent", "model", "effort")
STEP_KEYS = ("use", "chain")

# The one role -> step table. Fix rounds are computed (fix-N, heavy: fix-N-risk) by step_for().
ROLE_STEPS = {
    ("implement", "light"): "mechanical",
    ("implement", "standard"): "impl",
    ("implement", "heavy"): "impl-risk",
    ("qa", None): "qa",
    ("qa", "heavy"): "qa-risk",
    ("review", None): "review",
    ("subagent", None): "explore",
    ("lead", None): "lead",
    ("integrate", None): "integrate",
    ("planner", None): "planner",
}


class PolicyError(Exception):
    """The policy (registry plus personal files) is missing, malformed, outside its scope, or cannot resolve a request."""


def override_path():
    """$RPG_FACTORY_MODEL_POLICY when set, else <persistent state dir>/model-policy.json."""
    env = os.environ.get("RPG_FACTORY_MODEL_POLICY", "")
    return env if env else os.path.join(fstate.persistent(), "model-policy.json")


def routing_path():
    """$RPG_FACTORY_ROUTING when set, else <persistent state dir>/routing.json."""
    env = os.environ.get("RPG_FACTORY_ROUTING", "")
    return env if env else os.path.join(fstate.persistent(), "routing.json")


def policy_of(reg):
    """A copy of the registry's pipeline.models, unchecked (check() lists what is wrong). When the registry's
    pipeline.agents is an object, its keys are kept as `pipeline_agents` for check()'s agent membership test."""
    pipeline = (reg or {}).get("pipeline") or {}
    models = pipeline.get("models")
    if not isinstance(models, dict):
        raise PolicyError("registry pipeline.models is missing")
    policy = copy.deepcopy(models)
    agents = pipeline.get("agents")
    if isinstance(agents, dict):
        policy["pipeline_agents"] = list(agents)
    return policy


def _read_json(path, label):
    try:
        with open(path, encoding="utf-8") as fh:
            data = json.load(fh)
    except FileNotFoundError:
        return None
    except (OSError, ValueError) as exc:  # JSONDecodeError and UnicodeDecodeError are ValueErrors
        raise PolicyError(f"{label} {path}: unreadable or not JSON ({exc})")
    if not isinstance(data, dict):
        raise PolicyError(f"{label} {path}: expected a JSON object")
    return data


def _source(given, default_path, label):
    """(data, source name) of a personal file argument: None = the default file (missing is fine), a path string =
    that file (missing is an error), a dict = already parsed, False = none."""
    if given is False:
        return None, None
    if given is None:
        return _read_json(default_path, label), default_path
    if isinstance(given, str):
        data = _read_json(given, label)
        if data is None:
            raise PolicyError(f"{label} {given}: file not found")
        return data, given
    if isinstance(given, dict):
        return given, "(given)"
    raise PolicyError(f"{label}: expected a path, an object or False")


def _strip_comments(obj):
    """obj without the keys that start with "$" (comments), at every level."""
    if isinstance(obj, dict):
        return {k: _strip_comments(v) for k, v in obj.items() if not (isinstance(k, str) and k.startswith("$"))}
    if isinstance(obj, list):
        return [_strip_comments(v) for v in obj]
    return obj


def _check_narrow_scope(scope, base, where):
    """Raise when an override scope is malformed or names a model or effort outside the registry scope."""
    if not isinstance(scope, dict):
        raise PolicyError(f"{where}: scope must be an object")
    for agent, models in scope.items():
        if agent not in base:
            raise PolicyError(f"{where}: scope agent {agent} is not in the registry scope")
        if not isinstance(models, dict) or not models:
            raise PolicyError(f"{where}: scope {agent} must name at least one model")
        for model, efforts in models.items():
            if model not in base[agent]:
                raise PolicyError(f"{where}: scope {agent}/{model} is outside the registry "
                                  f"scope (an override may only narrow it)")
            if not isinstance(efforts, list) or not efforts:
                raise PolicyError(f"{where}: scope {agent}/{model} must list efforts")
            extra = [e for e in efforts if e not in base[agent][model]]
            if extra:
                raise PolicyError(f"{where}: scope {agent}/{model} effort {', '.join(map(str, extra))} "
                                  f"is outside the registry scope (an override may only narrow it)")


def _replace_route(policy, step, value, where, key):
    """Replace routes[step] with {use, chain} from a personal file; use is kept from the policy when omitted."""
    if not isinstance(value, dict):
        raise PolicyError(f"{where}: {key}.{step} must be an object")
    for k in value:
        if k not in STEP_KEYS:
            raise PolicyError(f"{where}: unknown key {key}.{step}.{k}")
    routes = policy.get("routes")
    if not isinstance(routes, dict):
        routes = policy["routes"] = {}
    old = routes.get(step) if isinstance(routes.get(step), dict) else {}
    routes[step] = {"use": value.get("use", old.get("use")), "chain": copy.deepcopy(value.get("chain"))}


def _merge_keys(policy, name, value, where):
    """Replace policy[name][key] for each key of value (lead, prices)."""
    if not isinstance(value, dict):
        raise PolicyError(f"{where}: {name} must be an object")
    target = policy.get(name)
    if not isinstance(target, dict):
        target = policy[name] = {}
    for k, v in value.items():
        target[k] = copy.deepcopy(v)


def _merge(policy, override, source, base_scope):
    """Apply a model-policy.json override (scope, routes, lead, prices) to policy."""
    where = f"model policy override {source}"
    if "profiles" in override:
        raise PolicyError(f"{where}: profiles was replaced by routes (registry pipeline.models.routes)")
    unknown = sorted(set(override) - set(OVERRIDE_KEYS))
    if unknown:
        raise PolicyError(f"{where}: unknown key(s) {', '.join(unknown)} (allowed: {', '.join(OVERRIDE_KEYS)})")
    scope = override.get("scope", {})
    _check_narrow_scope(scope, base_scope, where)
    for agent, models in scope.items():
        policy["scope"][agent] = copy.deepcopy(models)
    routes = override.get("routes", {})
    if not isinstance(routes, dict):
        raise PolicyError(f"{where}: routes must be an object")
    for step, value in routes.items():
        if step not in STEPS:
            raise PolicyError(f"{where}: unknown key routes.{step} (steps: {', '.join(STEPS)})")
        _replace_route(policy, step, value, where, "routes")
    for name in ("lead", "prices"):
        if name in override:
            _merge_keys(policy, name, override[name], where)


def _routing_agent(model, steps, base_scope):
    """The agent of a model named in a routing file's efforts: from a chain entry of the file's steps, else the
    registry-scope agent that has the model, else None."""
    for value in (steps or {}).values():
        chain = value.get("chain") if isinstance(value, dict) else None
        for entry in chain if isinstance(chain, list) else []:
            if isinstance(entry, dict) and entry.get("model") == model and isinstance(entry.get("agent"), str):
                return entry["agent"]
    for agent, models in base_scope.items():
        if isinstance(models, dict) and model in models:
            return agent
    return None


def _apply_routing(policy, data, source, base_scope):
    """Translate a dev-flow routing file into policy: steps -> routes, efforts -> scope, lead.handoffAt ->
    lead.handoff_at, prices kept, backend -> runner. Keys starting with "$" are ignored."""
    where = f"routing file {source}"
    data = _strip_comments(data)
    for k in data:
        if k not in ROUTING_KEYS:
            raise PolicyError(f"{where}: unknown key {k} (allowed: {', '.join(ROUTING_KEYS)})")
    if "backend" in data:
        if data["backend"] not in BACKENDS:
            raise PolicyError(f"{where}: backend must be orca or cli")
        policy["runner"] = BACKENDS[data["backend"]]
    if "lead" in data:
        lead = data["lead"]
        if not isinstance(lead, dict):
            raise PolicyError(f"{where}: lead must be an object")
        for k in lead:
            if k != "handoffAt":
                raise PolicyError(f"{where}: unknown key lead.{k}")
        if "handoffAt" in lead:
            _merge_keys(policy, "lead", {"handoff_at": lead["handoffAt"]}, where)
    if "prices" in data:
        _merge_keys(policy, "prices", data["prices"], where)
    steps = data.get("steps", {})
    if not isinstance(steps, dict):
        raise PolicyError(f"{where}: steps must be an object")
    for step, value in steps.items():
        if step not in STEPS:
            raise PolicyError(f"{where}: unknown key steps.{step}")
        _replace_route(policy, step, value, where, "steps")
    efforts = data.get("efforts", {})
    if not isinstance(efforts, dict):
        raise PolicyError(f"{where}: efforts must be an object")
    known = ", ".join(EFFORTS)
    for model, listed in efforts.items():
        agent = _routing_agent(model, steps, base_scope)
        if agent is None or model not in (base_scope.get(agent) or {}):
            raise PolicyError(f"{where}: efforts.{model}: model is outside the registry scope")
        if not isinstance(listed, list) or not listed:
            raise PolicyError(f"{where}: efforts.{model}: bad effort {json.dumps(listed)} (use {known})")
        for e in listed:
            if not isinstance(e, str) or e not in EFFORTS:
                raise PolicyError(f"{where}: efforts.{model}: bad effort {e} (use {known})")
        narrowed = [e for e in base_scope[agent][model] if e in listed]
        if not narrowed:
            raise PolicyError(f"{where}: efforts.{model}: no effort inside the registry scope")
        policy.setdefault("scope", {}).setdefault(agent, {})[model] = narrowed


def load(reg, override=None, routing=None):
    """The checked policy: registry pipeline.models, then the routing file, then the override file.

    override and routing each: None = the default file (override_path(), routing_path(); a missing file is fine);
    a path string = that file (missing is an error); a dict = already parsed; False = none. Raises PolicyError when
    the registry has no policy, a personal file is malformed or widens the registry scope, or the merged policy
    fails check()."""
    policy = policy_of(reg)
    base_scope = copy.deepcopy(policy.get("scope") if isinstance(policy.get("scope"), dict) else {})
    applied = []
    data, source = _source(routing, routing_path() if routing is None else None, "routing file")
    if data is not None:
        _apply_routing(policy, data, source, base_scope)
        applied.append(f"routing file {source}")
    data, source = _source(override, override_path() if override is None else None, "model policy override")
    if data is not None:
        _merge(policy, data, source, base_scope)
        applied.append(f"override {source}")
    errors = check(policy)
    if errors:
        where = f" (registry plus {' plus '.join(applied)})" if applied else ""
        raise PolicyError(f"model policy{where}: " + "; ".join(errors))
    return policy


def in_scope(policy, agent, model, effort):
    """True when model and effort are allowed for agent by the policy's scope."""
    models = (policy.get("scope") or {}).get(agent)
    return isinstance(models, dict) and isinstance(models.get(model), list) and effort in models[model]


def widen_problems(policy, entries):
    """Validate plan scope additions and note entries already covered by the base policy."""
    errors, notes = [], []
    if entries is None:
        return errors, notes
    if not isinstance(entries, list):
        return ["model_scope_widen: must be an array"], notes
    for i, entry in enumerate(entries):
        prefix = f"model_scope_widen[{i}]: "
        if not isinstance(entry, dict):
            errors.append(prefix + "must be an object")
            continue
        problems = []
        for key in sorted(set(entry) - set(WIDEN_KEYS)):
            problems.append(f"unknown key {key}")
        for key in WIDEN_KEYS:
            if key not in entry:
                problems.append(f"missing key {key}")
        agent, model, efforts = entry.get("agent"), entry.get("model"), entry.get("efforts")
        if not isinstance(agent, str) or agent not in policy.get("scope", {}):
            problems.append("unknown agent")
        if not isinstance(model, str) or not model.strip():
            problems.append("model must be a non-empty string")
        if not isinstance(efforts, list) or not efforts or not all(isinstance(e, str) and e.strip() for e in efforts):
            problems.append("efforts must be a non-empty list of non-empty strings")
        if entry.get("basis") not in WIDEN_BASES:
            problems.append("unknown basis")
        if not isinstance(entry.get("reason"), str) or not entry["reason"].strip():
            problems.append("empty reason")
        errors.extend(prefix + problem for problem in problems)
        if not problems and all(in_scope(policy, agent, model, effort) for effort in efforts):
            notes.append(prefix + f"{agent} {model} / {', '.join(efforts)} is already in the model scope (no widening needed)")
    return errors, notes


def widen(policy, entries):
    """Return a checked copy of policy with the plan's additions to scope."""
    errors, _ = widen_problems(policy, entries)
    if errors:
        raise PolicyError("; ".join(errors))
    result = copy.deepcopy(policy)
    for entry in entries or []:
        efforts = result["scope"][entry["agent"]].setdefault(entry["model"], [])
        for effort in entry["efforts"]:
            if effort not in efforts:
                efforts.append(effort)
    errors = check(result)
    if errors:
        raise PolicyError("model policy: " + "; ".join(errors))
    return result


def load_for_plan(reg, plan, override=None, routing=None):
    """Load the personal policy and apply only this plan's scope additions."""
    policy = load(reg, override, routing)
    return widen(policy, plan.get("model_scope_widen")) if "model_scope_widen" in plan else policy


def widening_for(base_policy, entries, agent, model, effort):
    """Find the first valid entry granting a choice absent from the base policy."""
    if in_scope(base_policy, agent, model, effort) or not isinstance(entries, list):
        return None
    for entry in entries:
        if not widen_problems(base_policy, [entry])[0] and entry["agent"] == agent and entry["model"] == model and effort in entry["efforts"]:
            return entry
    return None


def widening_text(entry):
    return f"{entry['agent']} {entry['model']} [{', '.join(entry['efforts'])}] (basis {entry['basis']}: {entry['reason']})"


def _is_amount(v):
    return isinstance(v, (int, float)) and not isinstance(v, bool) and v >= 0


def _check_routes(policy, agents):
    errors = []
    routes = policy.get("routes")
    if not isinstance(routes, dict):
        return ["routes must be an object"]
    for step in STEPS:
        if step not in routes:
            errors.append(f"routes: missing step {step}")
    for step, route in routes.items():
        if step not in STEPS:
            errors.append(f"routes: unknown step {step} (use {', '.join(STEPS)})")
            continue
        if not isinstance(route, dict):
            errors.append(f"routes {step}: must be an object with use and chain")
            continue
        for k in route:
            if k not in STEP_KEYS:
                errors.append(f"routes {step}: unknown key {k}")
        if not isinstance(route.get("use"), str) or not route["use"].strip():
            errors.append(f"routes {step}: use must be a non-empty string")
        chain = route.get("chain")
        if not isinstance(chain, list) or not chain:
            errors.append(f"routes {step}: chain must name at least one entry")
            continue
        for i, entry in enumerate(chain):
            where = f"routes {step}/chain[{i}]"
            if not isinstance(entry, dict) or not all(isinstance(entry.get(k), str) and entry[k] for k in CHAIN_KEYS):
                errors.append(f"{where}: needs string agent, model and effort")
                continue
            for k in entry:
                if k not in CHAIN_KEYS:
                    errors.append(f"{where}: unknown key {k}")
            agent, model, effort = entry["agent"], entry["model"], entry["effort"]
            if agents is not None and agent not in agents:
                errors.append(f"{where}: agent {agent} is not in pipeline.agents")
            if not in_scope(policy, agent, model, effort):
                errors.append(f"{where}: {agent} {model} / {effort} is outside the scope")
    return errors


def _check_costs(policy):
    errors = []
    lead = policy.get("lead")
    if not isinstance(lead, dict):
        errors.append("lead must be an object with handoff_at")
    else:
        for k in lead:
            if k != "handoff_at":
                errors.append(f"lead: unknown key {k}")
        n = lead.get("handoff_at")
        if not isinstance(n, int) or isinstance(n, bool) or n <= 0:
            errors.append("lead.handoff_at must be a positive integer")
    prices = policy.get("prices")
    if not isinstance(prices, dict):
        errors.append("prices must be an object")
    else:
        for model, price in prices.items():
            if model == "as_of":
                if not isinstance(price, str) or not price.strip():
                    errors.append("prices.as_of must be a non-empty string")
                continue
            if not isinstance(price, dict):
                errors.append(f"prices {model}: must be an object with in, cached, out and optional write")
                continue
            for k in price:
                if k not in TOKEN_KINDS:
                    errors.append(f"prices {model}: unknown key {k}")
            for k in TOKEN_KINDS:
                if k not in price:
                    if k != "write":
                        errors.append(f"prices {model}: missing {k}")
                elif not _is_amount(price[k]):
                    errors.append(f"prices {model}: {k} must be a number >= 0")
    weights = policy.get("token_weights")
    if not isinstance(weights, dict):
        errors.append(f"token_weights must be an object with {', '.join(TOKEN_KINDS)}")
    else:
        for k in weights:
            if k not in TOKEN_KINDS:
                errors.append(f"token_weights: unknown key {k}")
        for k in TOKEN_KINDS:
            if k not in weights:
                errors.append(f"token_weights: missing {k}")
            elif not _is_amount(weights[k]):
                errors.append(f"token_weights: {k} must be a number >= 0")
    if "runner" in policy and policy["runner"] not in RUNNERS:
        errors.append("runner must be orca or agent")
    return errors


def check(policy, agents=None):
    """Every problem of a policy as a string: scope, routes (missing or unknown steps, empty chains, entries outside
    scope or naming an agent outside pipeline.agents), lead, prices, token_weights, runner, grades and aliases.

    agents: the pipeline.agents names; None = policy["pipeline_agents"] (set by policy_of()); when neither is known
    the agent membership test is skipped."""
    errors = []
    if agents is None:
        agents = policy.get("pipeline_agents")
    if agents is not None:
        agents = set(agents)
    scope = policy.get("scope")
    if not isinstance(scope, dict) or not scope:
        errors.append("scope must name at least one agent")
        scope = {}
    for agent, models in scope.items():
        if not isinstance(models, dict) or not models:
            errors.append(f"scope {agent}: must name at least one model")
            continue
        for model, efforts in models.items():
            if not isinstance(efforts, list) or not efforts or not all(isinstance(e, str) and e for e in efforts):
                errors.append(f"scope {agent}/{model}: efforts must be a non-empty list of strings")
                continue
            for e in efforts:
                if e not in EFFORTS:
                    errors.append(f"scope {agent}/{model}: unknown effort {e}")
    if "profiles" in policy:
        errors.append("profiles: removed, use routes")
    errors.extend(_check_routes(policy, agents))
    errors.extend(_check_costs(policy))
    if policy.get("default_grade") not in GRADES:
        errors.append(f"default_grade must be one of {', '.join(GRADES)}")
    rubric = policy.get("rubric")
    if not isinstance(rubric, dict) or any(not isinstance(rubric.get(g), str) or not rubric[g] for g in GRADES):
        errors.append("rubric must give one sentence per grade (light, standard, heavy)")
    alias_map = policy.get("agent_tool_alias")
    if not isinstance(alias_map, dict):
        errors.append("agent_tool_alias must be an object")
    else:
        for model, name in alias_map.items():
            if not isinstance(name, str) or not name.strip():
                errors.append(f"agent_tool_alias {model}: must be a non-empty string")
    return errors


def step_for(role, grade=None, fix_round=None):
    """The step of a role (implement, qa, review, fix, subagent, lead, planner; a legacy grade role light, standard
    or heavy = implement with that grade). PolicyError for an unknown role, a bad implement grade or fix round."""
    if role in GRADES:
        role, grade = "implement", role
    if role == "implement":
        if grade not in GRADES:
            raise PolicyError(f"implement: grade {grade!r} is not one of {', '.join(GRADES)}")
        return ROLE_STEPS[("implement", grade)]
    if role == "qa":
        return ROLE_STEPS[("qa", "heavy" if grade == "heavy" else None)]
    if role == "fix":
        rounds = sorted({int(s.split("-")[1]) for s in STEPS if s.startswith("fix-")})
        if not isinstance(fix_round, int) or isinstance(fix_round, bool) or fix_round < 1:
            raise PolicyError(f"fix: round {fix_round!r} must be an integer >= 1")
        step = f"fix-{fix_round}" + ("-risk" if grade == "heavy" else "")
        if step not in STEPS:
            raise PolicyError(f"no fix round {fix_round} (fix rounds: {', '.join(map(str, rounds))})")
        return step
    if (role, None) in ROLE_STEPS:
        return ROLE_STEPS[(role, None)]
    raise PolicyError(f"unknown role {role!r} (use implement, qa, review, fix, subagent, lead, planner "
                      f"or a grade {', '.join(GRADES)})")


def _chain_of(policy, step):
    route = (policy.get("routes") or {}).get(step)
    if not isinstance(route, dict):
        raise PolicyError(f"unknown step {step!r} (use {', '.join(STEPS)})")
    chain = route.get("chain")
    return chain if isinstance(chain, list) else []


def _entry_text(entry):
    return f"{entry.get('agent')} {entry.get('model')} {entry.get('effort')}"


def resolve_step(policy, step, available_agents, avoid=None, prefer=None):
    """{'agent', 'model', 'effort', 'step', 'why', 'same_model'} of the first chain entry of step whose agent is
    available and in scope.

    avoid (the implementer's agent, for review and qa) skips that family; when only that family is usable, its
    first usable entry is taken and same_model says SAME_MODEL (fallback: <agent> unavailable). prefer (the task's
    implementer or agent_routing[kind]) picks that agent's first remaining entry; avoid wins over prefer. why names
    every entry skipped before the picked one, or says "first entry"."""
    chain = _chain_of(policy, step)
    available = set(available_agents or ())
    reasons = {}
    usable = []
    for i, entry in enumerate(chain):
        if not isinstance(entry, dict) or not all(isinstance(entry.get(k), str) for k in CHAIN_KEYS):
            reasons[i] = "malformed entry"
        elif entry["agent"] not in available:
            reasons[i] = f"{entry['agent']} unavailable"
        elif not in_scope(policy, entry["agent"], entry["model"], entry["effort"]):
            reasons[i] = "outside the model scope"
        else:
            usable.append(i)
    if not usable:
        why = "; ".join(f"{_entry_text(chain[i])}: {reasons[i]}" for i in sorted(reasons)) or "empty chain"
        raise PolicyError(f"step {step}: no chain entry is available and in scope ({why})")
    pool, same_model = usable, None
    if avoid:
        others = [i for i in usable if chain[i]["agent"] != avoid]
        if others:
            for i in usable:
                if i not in others:
                    reasons[i] = "avoided (implementer family)"
            pool = others
        else:
            other = next((e.get("agent") for e in chain if isinstance(e, dict) and e.get("agent") != avoid), None)
            same_model = f"SAME_MODEL (fallback: {other or 'other family'} unavailable)"
    pick, prefer_note = pool[0], None
    if prefer:
        preferred = [i for i in pool if chain[i]["agent"] == prefer]
        if preferred:
            pick = preferred[0]
            for i in pool:
                if i < pick:
                    reasons[i] = f"not preferred (prefer {prefer})"
        else:
            prefer_note = f"prefer {prefer}: no usable entry"
    parts = [same_model] if same_model else []
    parts += [f"{_entry_text(chain[i])}: {reasons[i]}" for i in range(pick) if i in reasons]
    if prefer_note:
        parts.append(prefer_note)
    entry = chain[pick]
    return {"agent": entry["agent"], "model": entry["model"], "effort": entry["effort"], "step": step,
            "why": "; ".join(parts) or "first entry", "same_model": same_model}


def resolve(policy, agent, role):
    """{'model', 'effort'} of agent for a legacy role or grade: the first in-scope entry of agent in the role's
    route (step_for()). PolicyError for an unknown role or step, or a route without an in-scope entry for agent."""
    if role not in ROLES:
        raise PolicyError(f"unknown role or grade {role!r} (use {', '.join(ROLES)})")
    step = step_for(role)
    for entry in _chain_of(policy, step):
        if (isinstance(entry, dict) and entry.get("agent") == agent
                and in_scope(policy, agent, entry.get("model"), entry.get("effort"))):
            return {"model": entry["model"], "effort": entry["effort"]}
    raise PolicyError(f"{agent} {role}: route {step} has no in-scope entry for {agent}")


def alias(policy, model):
    """The Claude Code Agent tool model alias of a model id (opus, sonnet, haiku), or None."""
    name = (policy.get("agent_tool_alias") or {}).get(model)
    return name if isinstance(name, str) and name.strip() else None


def rubric(policy):
    """grade -> one sentence on how a lead grades a task or subtask."""
    return dict(policy.get("rubric") or {})
