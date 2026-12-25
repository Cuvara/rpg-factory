#!/usr/bin/env python3
"""Entry point behind the rpg-factory slash commands. Validates arguments, then runs the real script.

  status [--remote] [--json]              factory-status.py: pending cross-repo work, evidence, freshness
  route (--domain ID | --kind KIND) | <repo> <path>... [--lead SKILL] [--json]
                                          factory-context.sh: domain or file routing, contracts, checks
                                          and gates for those files, and why
  check <repo> [<path>...] [--status] [--json]
                                          run-checks.py (fast tier) - or --status: grade stored evidence
                                          against the current tree without running anything
  doctor [--json]                         install state, registry, state paths, tools,
                                          dev tools (MCP servers, plugins, binaries) per skill
  domain [<id>] [--json]                  registry domains: lead, repos, artifact kinds, gates, handoffs,
                                          authoring artifact counts, stale/FAIL/HUMAN_REQUIRED, next steps
  workflow plan|status|dispatch|report     dependency-aware artifact workflow entry point
  pipeline tier|validate|subplan|planner|dispatch|verdict|gate|cleanup|status|sweep [args]
                                          factory-pipeline.py: task tier, plan and subplan validation, dispatch
                                          commands, review/QA verdicts, the READY_FOR_PR gate and run status
  ui [--json] [--project DIR] [--uitoolkit-ref REF] <request...>
                                          scripts/ui/ui_plan.py: UI plan - intent, ONLY the UI skills
                                          needed, lead route, missing context, components (exit 3 =
                                          NEEDS_CONTEXT)
  ui-figma | ui-components | ui-screen | ui-review  [same options] <request...>
                                          the same plan with the intent family forced (Figma import,
                                          component selection, screen implementation, review)
  assetgen list|show|resolve|lint|review-cmd|drift|style report [args]
                                          scripts/assetgen/assetgen.py, read-only verbs: asset-gen purposes, styles
                                          and ComfyUI templates (core + game layer), a resolved spec, data lint,
                                          the Codex review command (printed, never run), style drift of gen-runs
                                          and anchors, the style report (spread and QA rates over approved runs,
                                          suggested thresholds with their data; other style verbs stay refused);
                                          --authoring defaults to the workspace authoring repo when
                                          it has assetgen/ (also where a review-cmd --run <run-id> resolves);
                                          resolve prints a summary, --verbose adds the field sources
  vfx-plan [--json] [--effect ID] [--root DIR] [--project DIR] [--style FILE] [--spec ID|FILE] [--asset ID|FILE]
           [--gen-run ID]... [--captures DIR] [--lint FILE] <request...>
                                          scripts/vfx/vfx_plan.py: the eight production steps of one VFX effect
                                          (style, look-target, compose, capture, critic, lint, review, record), what is missing, next
                                          steps (exit 3 = NEEDS_CONTEXT)
  vfx-lint [--json] --style FILE --recipe FILE [--inspect FILE] [--stats FILE] [--spec FILE] [--golden DIR]
                                          scripts/vfx/vfx_style.py lint, read-only: a recipe against the vfx-style
                                          profile; a relative --style/--spec resolves under the authoring repo;
                                          --golden supplies anchor histograms; --out/--output/--write refused;
                                          exit 1 = a FAIL, 3 = input missing
  help [--json]                           every command with its arguments, an example, the Claude form
                                          (/rpg-factory:<verb>) and the Codex form (python3 -B ...)

Read-only except `check` without --status, which runs the fast checks (builds/tests) exactly like
run-checks.py (`workflow dispatch` only prints a contract). Exit code = the underlying script's; 2 = usage error.
"""
import json
import os
import shlex
import shutil
import subprocess
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.environ.get("CLAUDE_PLUGIN_ROOT") or os.path.dirname(HERE)
sys.path.append(os.path.join(HERE, "lib"))  # appended: stdlib lookups must not stat /mnt/c first
from shells import find_bash  # noqa: E402
from workspace import default_workspace  # noqa: E402

BASH = find_bash() or "bash"  # never the System32 WSL launcher on Windows
CODEX = "python3 -B " + os.path.join(ROOT, "scripts", "factory-cmd.py").replace(os.sep, "/")  # the shell form of a verb


def usage(msg=None):
    if msg:
        print(f"factory-cmd: {msg}\n", file=sys.stderr)
    print(__doc__, file=sys.stderr)
    return 2


def registry():
    return json.load(open(os.path.join(ROOT, "registry.json"), encoding="utf-8"))


def run(argv):
    sys.stdout.flush()
    return subprocess.run(argv, env={**os.environ, "CLAUDE_PLUGIN_ROOT": ROOT}).returncode


def split_args(args):
    """Accept `a b`, `a,b` and a single quoted "a b" argument (slash commands pass one string)."""
    out = []
    for a in args:
        for part in a.replace(",", " ").split():
            out.append(part)
    return out


def repo_and_paths(args, verb):
    reg = registry()
    if not args:
        raise ValueError(f"{verb} needs a repo: {' | '.join(reg['repos'])}")
    if args[0] not in reg["repos"]:
        raise ValueError(f"unknown repo '{args[0]}'; repos: {' | '.join(reg['repos'])}")
    return args[0], args[1:]


def cmd_status(args):
    extra = [a for a in args if a in ("--remote", "--json")]
    if [a for a in args if a not in ("--remote", "--json")]:
        raise ValueError("status takes only --remote and --json")
    return run([sys.executable, "-B", os.path.join(ROOT, "scripts", "factory-status.py"), *extra])


def cmd_route(args):
    as_json = "--json" in args
    args = [a for a in args if a != "--json"]
    if args and args[0] in ("--domain", "--kind"):
        # selector form: --domain <id> | --kind <kind>, optionally with --domain/--lead to resolve an AMBIGUOUS kind
        if len(args) % 2:
            raise ValueError(f"route {args[0]}: every flag needs exactly one value")
        for flag, value in zip(args[::2], args[1::2]):
            if flag not in ("--domain", "--kind", "--lead") or value.startswith("--"):
                raise ValueError(f"route {args[0]} accepts only --domain, --kind and --lead with one value each")
        return run([BASH, os.path.join(ROOT, "scripts", "factory-context.sh"), *args] + (["--json"] if as_json else []))
    lead = None
    if "--lead" in args:
        i = args.index("--lead")
        if i + 1 >= len(args):
            raise ValueError("--lead needs a skill name")
        lead, args = args[i + 1], args[:i] + args[i + 2:]
    repo, paths = repo_and_paths(args, "route")
    if not paths:
        raise ValueError("route needs at least one repo-relative path (the files the task will write)")
    argv = [BASH, os.path.join(ROOT, "scripts", "factory-context.sh"), "--repo", repo, "--explain"]
    if as_json:
        argv.append("--json")
    if lead:
        argv += ["--lead", lead]
    return run(argv + ["--paths", *paths])


def cmd_check(args):
    flags = [a for a in ("--status", "--json") if a in args]
    args = [a for a in args if a not in ("--status", "--json")]
    repo, paths = repo_and_paths(args, "check")
    argv = [sys.executable, "-B", os.path.join(ROOT, "scripts", "run-checks.py"), "--repo", repo, *flags]
    if paths:
        argv += ["--paths", *paths]
    return run(argv)


def capture(argv):
    p = subprocess.run(argv, env={**os.environ, "CLAUDE_PLUGIN_ROOT": ROOT}, capture_output=True, text=True,
                       encoding="utf-8", errors="replace")
    return p.returncode, p.stdout


def workspace(reg):
    return default_workspace(registry=reg)


def setup_faults(alias, jq_path):
    """Machine-setup faults that make test suites and task QA report NOT_RUN: a list of {id, detail, fix}.
    `alias` is hookspeed.python_alias() (the Windows Store `python3` stub, or None), `jq_path` the jq on PATH."""
    faults = []
    if alias:
        import hookspeed
        real = sys.executable if sys.executable and not hookspeed.is_store_alias(sys.executable) else None
        target = f"the real interpreter ({real})" if real else "the real interpreter"
        faults.append({
            "id": "python3-store-stub",
            "detail": f"`python3` in Git Bash resolves to the Microsoft Store stub {alias}: test suites and task QA run "
                      f"`python3` from Git Bash and the stub may not run, so task QA reports NOT_RUN",
            "fix": f"put a `python3` PATH shim first on PATH that execs {target} (a one-line sh script named python3 in "
                   f"a directory before WindowsApps), or turn off the python3 app execution alias in Windows settings "
                   f"(nothing was changed)"})
    if not jq_path:
        faults.append({
            "id": "jq-missing",
            "detail": "`jq` is not on PATH: checks and test suites need jq and fail with 'jq: command not found' or "
                      "report NOT_RUN",
            "fix": "install jq 1.7 or newer (for example `winget install jqlang.jq`, then reopen Git Bash), or put a "
                   "`jq` PATH shim that execs an installed jq.exe first on PATH (nothing was changed)"})
    return faults


def cmd_doctor(args):
    as_json = args == ["--json"]
    if args and not as_json:
        raise ValueError("doctor takes only --json")
    import fstate
    reg = registry()
    rc = 0
    install = [sys.executable, "-B", os.path.join(ROOT, "scripts", "install-status.py")]
    check_reg = [BASH, os.path.join(ROOT, "scripts", "check-registry.sh"), "--structure-only"]
    if as_json:
        irc, iout = capture(install + ["--json"])
        try:
            install_state = json.loads(iout)
        except ValueError:
            install_state = {"state": "UNKNOWN", "output": iout.strip()}
        rrc, rout = capture(check_reg)
        rc |= irc | rrc
        registry_state = {"ok": rrc == 0, "output": rout.strip().splitlines()}
    else:
        print("## Install")
        rc |= run(install)
        print("\n## Registry")
        rc |= run(check_reg)
    ws = workspace(reg)
    ok_ws = all(os.path.exists(os.path.join(ws, m)) for m in reg["workspace"]["root_markers"])
    repos = {k: {"path": os.path.join(ws, r["path"]), "optional": bool(r.get("optional")),
                 "present": os.path.isdir(os.path.join(ws, r["path"], ".git"))} for k, r in reg["repos"].items()}
    missing = [t for t in ("git", "jq", "python3", "bash") if not shutil.which(t)]
    import hookspeed
    alias = hookspeed.python_alias()  # detection only: doctor never changes PATH
    py3 = {"path": alias or shutil.which("python3"), "windows_store_alias": bool(alias), "advice": hookspeed.alias_advice()}
    faults = setup_faults(alias, shutil.which("jq"))
    hooks = json.load(open(os.path.join(ROOT, "hooks", "hooks.json"), encoding="utf-8"))["hooks"]
    hooks = {e: [h.get("matcher") or "*" for h in v] for e, v in hooks.items()}
    import devtools
    prober = devtools.Prober(ws, reg)
    tools, gaps = [], {}
    for t in reg.get("dev_tools", []):
        res = prober.tool(t)
        tools.append({"id": t["id"], "kind": t["kind"], "required": bool(t.get("required")), "state": res["state"],
                      "ok": res["ok"], "detail": res["detail"], "fallback": t.get("fallback"), "used_by": t.get("used_by", [])})
        if res["state"] == "MISSING" and t.get("required"):
            for s in t.get("used_by", []):
                gaps.setdefault(s, []).append(t["id"])
    if missing or not ok_ws:
        rc |= 1
    if as_json:
        print(json.dumps({"schema": "rpg-factory.doctor/1", "install": install_state, "registry": registry_state,
                          "workspace": {"path": ws, "markers_ok": ok_ws, "scratch_state": fstate.scratch(),
                                        "persistent_state": fstate.persistent(), "tmpdir": os.environ.get("TMPDIR")},
                          "repos": repos, "tools": {"required": ["git", "jq", "python3", "bash"], "missing": missing, "python3": py3,
                                    "setup_faults": faults},
                          "hooks": hooks, "dev_tools": tools, "skill_gaps": gaps, "exit": rc}, indent=2))
        return rc
    print("\n## Workspace and state")
    print(f"- workspace {ws}: {'OK' if ok_ws else 'MARKERS MISSING'}")
    for k, r in repos.items():
        print(f"- repo {k}: {'present' if r['present'] else 'absent'} ({r['path']})")
    print(f"- scratch state: {fstate.scratch()}  (TMPDIR={os.environ.get('TMPDIR', '<unset>')!r})")
    print(f"- persistent state: {fstate.persistent()}")
    print(f"- tools: {'all present' if not missing else 'MISSING ' + ', '.join(missing)}")
    stub_fault = any(f["id"] == "python3-store-stub" for f in faults)
    if py3["advice"] and not stub_fault:  # the stub fault below already carries the fix: one line per fault
        print(f"- python3: {py3['advice']}")
    for f in faults:
        extra = ". The stub also makes every hook call start about 70 ms slower." if f["id"] == "python3-store-stub" else ""
        print(f"- setup fault {f['id']}: {f['detail']}. Fix: {f['fix']}{extra}")
    print("- hooks: " + "; ".join(f"{e} [{', '.join(m)}]" for e, m in hooks.items()))
    print("\n## Dev tools (registry dev_tools; names only are read from MCP/plugin config)")
    for t in tools:
        need = "required" if t["required"] else "optional"
        print(f"- {t['id']} ({t['kind']}, {need}): **{t['state']}** - {'; '.join(t['detail'])}"
              + (f" - fallback: {t['fallback']}" if not t["ok"] and t["fallback"] else ""))
    for s, ids in sorted(gaps.items()):
        print(f"- skill {s} lacks required tool(s): {', '.join(ids)}")
    return rc


def cmd_workflow(args):
    if not args or args[0] not in ("plan", "status", "dispatch", "report"):
        raise ValueError("workflow needs plan|status|dispatch|report followed by a spec")
    return run([sys.executable, "-B", os.path.join(ROOT, "scripts", "factory-workflow.py"), *args])


PIPELINE_VERBS = ("tier", "validate", "subplan", "planner", "dispatch", "verdict", "gate", "cleanup", "status", "sweep")


def cmd_pipeline(raw):
    """Arguments keep their text (a planner request has blanks and commas); one quoted string is split shell-style."""
    args = shlex.split(raw[0]) if len(raw) == 1 else list(raw)
    if not args or args[0] not in PIPELINE_VERBS:
        raise ValueError("pipeline needs " + "|".join(PIPELINE_VERBS))
    return run([sys.executable, "-B", os.path.join(ROOT, "scripts", "factory-pipeline.py"), *args])


UI_VERBS = ("ui", "ui-figma", "ui-components", "ui-screen", "ui-review")


def cmd_ui(verb, raw):
    """UI verbs keep the request text intact (no comma splitting); one quoted string is split on blanks."""
    tokens = raw[0].split() if len(raw) == 1 else list(raw)
    opts, words, i = [], [], 0
    while i < len(tokens):
        t = tokens[i]
        if t == "--json":
            opts.append(t)
        elif t in ("--project", "--uitoolkit-ref"):
            if i + 1 >= len(tokens) or tokens[i + 1].startswith("--"):
                raise ValueError(f"{verb} {t} needs a value")
            opts += [t, tokens[i + 1]]
            i += 1
        elif t:
            words.append(t)
        i += 1
    text = " ".join(words).strip()
    if len(text) >= 2 and text[0] in "\"'" and text[-1] == text[0]:
        text = text[1:-1].strip()  # "$ARGUMENTS" quoted once more by the caller
    if not text:
        raise ValueError(f"{verb} needs a request, e.g. {verb} Create an inventory screen")
    return run([sys.executable, "-B", os.path.join(ROOT, "scripts", "ui", "ui_plan.py"), "--verb", verb, *opts, text])


ASSETGEN_VERBS = ("list", "show", "resolve", "lint", "review-cmd", "drift", "style report")


def cmd_assetgen(raw):
    """Read-only assetgen.py verbs; render, defringe, embed, qa, finalize and manifest write into a run directory,
    promote-anchor and reject write style-lock records into the authoring repo, approve-record writes a person's
    approval record, publish uploads to ComfyUI and the style verbs other than `style report` (init, bump, derive)
    write or propose style data: they stay with the asset-gen skill."""
    args = shlex.split(raw[0]) if len(raw) == 1 else list(raw)
    if args and args[0] == "style" and not (len(args) >= 2 and args[1] == "report"):
        sub = args[1] if len(args) >= 2 and not args[1].startswith("-") else ""
        raise ValueError("assetgen needs %s (style %s writes into the authoring repo or proposes and merges style data: "
                         "only `style report` is read-only; the asset-gen skill runs scripts/assetgen/assetgen.py directly)"
                         % ("|".join(ASSETGEN_VERBS), sub or "without `report`"))
    verb = "style report" if args and args[0] == "style" else (args[0] if args else "")
    if not args or (args[0] != "style" and args[0] not in ASSETGEN_VERBS):
        hint = (" (%s writes into a run directory: the asset-gen skill runs scripts/assetgen/assetgen.py directly)" % args[0]
                if args and args[0] in ("render", "defringe", "embed", "qa", "finalize", "manifest") else
                " (%s writes a style-lock record into the authoring repo: the asset-gen skill runs "
                "scripts/assetgen/assetgen.py directly)" % args[0]
                if args and args[0] in ("promote-anchor", "reject") else
                " (approve-record writes a person's approval record: the asset-gen skill runs it only on that person's "
                "explicit word, with scripts/assetgen/assetgen.py directly; approved reference boards: "
                "scripts/assetgen/approval.py approve-record --reference FILE; the owner's approval of a document, "
                "gate vfx-visual-review of a vfx-asset: scripts/assetgen/approval.py approve-record --artifact FILE, "
                "which also accepts vfx-style, vfx-direction and vfx-spec documents, gate vfx-artifact-approval)"
                if args and args[0] == "approve-record" else
                " (publish uploads to ComfyUI: the asset-gen skill runs scripts/assetgen/assetgen.py directly)"
                if args and args[0] == "publish" else "")
        raise ValueError("assetgen needs " + "|".join(ASSETGEN_VERBS) + hint)
    # --out writes a file. Refuse it and every prefix of it (--o, --ou, with or without =VALUE) for every verb, so an
    # abbreviation cannot slip past; assetgen.py also parses with allow_abbrev=False.
    if any(len(a.split("=", 1)[0]) >= 3 and "--out".startswith(a.split("=", 1)[0]) for a in args):
        raise ValueError("assetgen --out (or an abbreviation of it) writes a file: run scripts/assetgen/assetgen.py directly "
                         "(the asset-gen skill)")
    if verb in ("list", "show", "resolve", "lint", "drift", "review-cmd", "style report") and not any(a == "--authoring" or a.startswith("--authoring=") for a in args):
        reg = registry()
        game = os.path.join(workspace(reg), reg["repos"]["authoring"]["path"])
        if os.path.isdir(os.path.join(game, "assetgen")):
            args += ["--authoring", game]
    if args[0] == "review-cmd":
        args.append("--no-write")  # the image phase never builds review/tile-2x2.png from here
    return run([sys.executable, "-B", os.path.join(ROOT, "scripts", "assetgen", "assetgen.py"), *args])


VFX_VERBS = ("vfx-plan", "vfx-lint")
VFX_PLAN_VALUE_OPTS = ("--effect", "--root", "--project", "--style", "--spec", "--asset", "--gen-run", "--captures", "--lint")
VFX_LINT_VALUE_OPTS = ("--style", "--recipe", "--inspect", "--stats", "--spec", "--golden")
VFX_WRITING_OPTS = ("--out", "--output", "--write")


def vfx_tokens(raw):
    """One quoted string (a slash command passes $ARGUMENTS as one) is split on blanks, quotes honoured, backslashes
    kept (Windows paths); several arguments are taken as given."""
    if len(raw) != 1:
        return list(raw)
    lex = shlex.shlex(raw[0], posix=True)
    lex.whitespace_split, lex.escape, lex.commenters = True, "", ""
    try:
        return list(lex)
    except ValueError as e:
        raise ValueError(f"cannot read the arguments: {e}")


def vfx_option(tok, value_opts, verb):
    """Split `--name=value` into (name, value or None); a name that is not one of value_opts or --json is an error."""
    name, eq, value = tok.partition("=")
    if name != "--json" and name not in value_opts:
        raise ValueError(f"{verb} does not accept {name}; options: --json {' '.join(value_opts)}")
    if name == "--json" and eq:
        raise ValueError(f"{verb} --json takes no value")
    return name, (value if eq else None)


def cmd_vfx_plan(raw):
    """vfx_plan.py: the request text stays intact (one quoted string, outer quotes stripped); options pass through."""
    tokens = vfx_tokens(raw)
    opts, words, effect, i = [], [], False, 0
    while i < len(tokens):
        t = tokens[i]
        if t.startswith("--"):
            name, value = vfx_option(t, VFX_PLAN_VALUE_OPTS, "vfx-plan")
            if name == "--json":
                opts.append(name)
            else:
                if value is None:
                    if i + 1 >= len(tokens) or tokens[i + 1].startswith("--"):
                        raise ValueError(f"vfx-plan {name} needs a value")
                    value, i = tokens[i + 1], i + 1
                effect = effect or name == "--effect"
                opts += [name, value]
        elif t:
            words.append(t)
        i += 1
    text = " ".join(words).strip()
    if len(text) >= 2 and text[0] in "\"'" and text[-1] == text[0]:
        text = text[1:-1].strip()
    if not text and not effect:
        raise ValueError("vfx-plan needs a request or --effect ID, e.g. vfx-plan Create a VFX for the fire burst")
    return run([sys.executable, "-B", os.path.join(ROOT, "scripts", "vfx", "vfx_plan.py"), *opts, *([text] if text else [])])


def vfx_lint_summary(result):
    """Short human summary of one rpg-factory.vfx-lint/1 object: status, counts and the FAIL and WARN rows."""
    c = result.get("counts", {})
    print(f"vfx-lint: {result.get('status')} - " + ", ".join(f"{c.get(s, 0)} {s}" for s in ("PASS", "WARN", "FAIL", "NOT_AVAILABLE")))
    print(f"effect {result.get('effect')}; element {result.get('element') or '-'}; tier {result.get('tier') or '-'}")
    inputs = result.get("inputs", {})
    print(f"style {result.get('style', {}).get('path')}; recipe {inputs.get('recipe', {}).get('path')} "
          f"(sha256 {inputs.get('recipe', {}).get('sha256')})")
    for state in ("FAIL", "WARN"):
        for row in result.get("rows", []):
            if row.get("state") == state:
                print(f"{state} {row.get('id')}")
                for line in row.get("evidence", []):
                    print(f"  - {line}")


def cmd_vfx_lint(raw):
    """Read-only vfx_style.py lint. A relative --style or --spec that is not found from the current directory resolves
    under the workspace authoring repo. Every option that writes (--out/--output/--write and prefixes) is refused."""
    tokens = vfx_tokens(raw)
    for t in tokens:
        name = t.split("=", 1)[0]
        if len(name) >= 3 and name.startswith("--") and any(w.startswith(name) for w in VFX_WRITING_OPTS):
            raise ValueError(f"vfx-lint {name} writes a file: the vfx verbs are read-only (vfx-lint prints the result; "
                             "redirect the output in the shell when a file is needed)")
    opts, as_json, i = {}, False, 0
    while i < len(tokens):
        name, value = vfx_option(tokens[i], VFX_LINT_VALUE_OPTS, "vfx-lint")
        if name == "--json":
            as_json = True
        else:
            if value is None:
                if i + 1 >= len(tokens) or tokens[i + 1].startswith("--"):
                    raise ValueError(f"vfx-lint {name} needs a value")
                value, i = tokens[i + 1], i + 1
            if name in opts:
                raise ValueError(f"vfx-lint {name} given twice")
            opts[name] = value
        i += 1
    absent = [n for n in ("--style", "--recipe") if n not in opts]
    if absent:
        raise ValueError("vfx-lint needs " + " and ".join(absent) + ", e.g. vfx-lint --style Profile.md --recipe Fire.vfxrecipe.json")
    reg = registry()
    game = os.path.join(workspace(reg), reg["repos"]["authoring"]["path"])
    for name in ("--style", "--spec"):
        v = opts.get(name)
        if v and not os.path.exists(v) and not os.path.isabs(v) and os.path.exists(os.path.join(game, v)):
            opts[name] = os.path.join(game, v)
    argv = [sys.executable, "-B", os.path.join(ROOT, "scripts", "vfx", "vfx_style.py"), "lint"]
    for name, value in opts.items():
        argv += [name, value]
    if as_json:
        return run(argv)
    sys.stdout.flush()
    p = subprocess.run(argv, env={**os.environ, "CLAUDE_PLUGIN_ROOT": ROOT}, stdout=subprocess.PIPE, text=True,
                       encoding="utf-8", errors="replace")  # stderr (exit 3 reasons) goes straight through
    if p.returncode in (0, 1):
        try:
            vfx_lint_summary(json.loads(p.stdout))
            return p.returncode
        except ValueError:
            pass
    sys.stdout.write(p.stdout)
    return p.returncode


def cmd_domain(args):
    as_json = "--json" in args
    ids = [a for a in args if a != "--json"]
    if len(ids) > 1 or any(i.startswith("-") for i in ids):
        raise ValueError("domain takes at most one domain id and --json")
    import context
    import fstate
    from artifacts import domain_summary, scan
    reg = registry()
    domains = reg.get("domains", {})
    if ids and ids[0] not in domains:
        raise ValueError(f"unknown domain '{ids[0]}'; domains: {' | '.join(domains)}")
    ws = fstate.workspace(reg)
    auth = reg.get("repos", {}).get("authoring")
    auth_dir = os.path.normpath(os.path.join(ws, auth["path"])) if auth else None
    auth_present = bool(auth_dir and os.path.isdir(auth_dir))

    def base(did):
        r = context.domain_result(reg, did, ws)
        r["repos"] = [{"id": k, "path": os.path.normpath(os.path.join(ws, reg["repos"][k]["path"])),
                       "present": os.path.isdir(os.path.join(ws, reg["repos"][k]["path"])),
                       "optional": bool(reg["repos"][k].get("optional"))} for k in domains[did].get("repos", [])]
        r["uses_authoring"] = "authoring" in domains[did].get("repos", [])
        return r

    if not ids:
        arts = scan(auth_dir) if auth_present else {}
        rows = []
        for did in domains:
            r = base(did)
            counts = {}
            for art in arts.values():
                if art.get("domain") == did:
                    counts[art["status"]] = counts.get(art["status"], 0) + 1
            rows.append({"id": did, "lead": r["lead"], "status": r["status"],
                         "repos": {x["id"]: x["present"] for x in r["repos"]},
                         "artifacts": counts if r["uses_authoring"] and auth_present else None})
        if as_json:
            print(json.dumps({"schema": "rpg-factory.domain/1", "workspace": ws, "authoring_present": auth_present,
                              "domains": rows}, indent=2))
            return 0
        print(f"# Domains (registry; workspace {ws})\n")
        for row in rows:
            repos = ", ".join(f"{k} {'present' if v else 'absent'}" for k, v in row["repos"].items()) or "none"
            if row["artifacts"] is not None:
                arts_txt = ", ".join(f"{k} {v}" for k, v in sorted(row["artifacts"].items())) or "no artifacts yet"
            elif row["lead"] is None:
                arts_txt = "none (routes by module ownership)"
            else:
                arts_txt = "authoring repo absent"
            print(f"- {row['id']} [{row['lead'] or 'module ownership'}]: repos {repos}; artifacts: {arts_txt}")
        print(f"\nDetail: /rpg-factory:domain <id>  (Codex: {CODEX} domain <id>)")
        return 0

    did = ids[0]
    r = base(did)
    contracts = {c["id"]: c for c in reg.get("contracts", [])}
    r["handoffs"] = [{"id": h, "summary": c.get("summary"), "driver": c.get("driver"), "gate": c.get("gate"),
                      "from": c.get("source", {}).get("path"), "to": [x.get("path") for x in c.get("copies", [])]}
                     for h in r["handoffs"] for c in [contracts.get(h, {})]]
    order, cycle = context.handoff_graph(reg, did)
    r["handoff_order"], r["handoff_cycle"] = order, cycle
    summary = None
    if r["uses_authoring"] and auth_present:
        summary = domain_summary(reg, os.path.join(ROOT, "registry.json"), auth_dir, did)
    r["authoring"] = {"path": auth_dir, "present": auth_present} if r["uses_authoring"] else None
    for key in ("artifacts", "stale", "quality", "human_required", "failing"):
        r[key] = summary[key] if summary else None
    cmd = CODEX
    nxt = []
    if r["lead"]:
        nxt.append(f"invoke rpg-factory:factory-core, then the lead rpg-factory:{r['lead']}")
        nxt.append(f"route: /rpg-factory:route --domain {did}  (Codex: {cmd} route --domain {did})")
    else:
        nxt.append(f"route a change by its files: /rpg-factory:route <repo> <path>...  (Codex: {cmd} route <repo> <path>...)")
    if r["uses_authoring"] and not auth_present:
        nxt.append(f"the optional authoring repo is absent ({auth_dir}); {did} artifacts need it")
    elif r["artifact_kinds"]:
        nxt.append(f"plan artifacts: {cmd} workflow plan <spec.json> --json  (kinds: {', '.join(r['artifact_kinds'])})")
    if summary and (summary["stale"] or summary["failing"]):
        nxt.append(f"fix stale or failing artifacts with the lead, then recheck: /rpg-factory:status  (Codex: {cmd} status)")
    if summary and summary["human_required"]:
        nxt.append(f"HUMAN_REQUIRED: a person approves {', '.join(summary['human_required'])}; never self-approve")
    r["next"] = nxt
    if as_json:
        print(json.dumps({"schema": "rpg-factory.domain/1", "domain": r}, indent=2))
        return 0
    print(f"# Domain {did} ({r['status'] or 'unknown'})\n")
    if r["summary"]:
        print(r["summary"] + "\n")
    print(f"- lead: {('rpg-factory:' + r['lead']) if r['lead'] else 'none - routes by --repo/--paths (module ownership)'}")
    print("- repos: " + (", ".join(f"{x['id']} {'present' if x['present'] else 'absent'}{' (optional)' if x['optional'] else ''}"
                                   for x in r["repos"]) or "none"))
    for key in ("artifact_kinds", "quality_gates", "human_gates"):
        print(f"- {key.replace('_', ' ')}: {', '.join(r[key]) or 'none'}")
    print("- handoffs: " + ("none" if not r["handoffs"] else ""))
    for h in r["handoffs"]:
        print(f"  - {h['id']}: {h['from']} -> {', '.join(h['to'])}" + (f" (gate {h['gate']})" if h["gate"] else ""))
    print("- handoff order (all domains): " + (" -> ".join(order) if order else "CYCLE " + " -> ".join(cycle or [])))
    if r["uses_authoring"]:
        print("\n## Artifacts")
        if summary is None:
            print(f"- authoring repo absent ({auth_dir})")
        else:
            print("- by status: " + (", ".join(f"{k} {v}" for k, v in sorted(summary["artifacts"].items())) or "no artifacts yet"))
            print("- stale upstream: " + (", ".join(summary["stale"]) or "none"))
            print(f"- FAIL/BLOCKED: {', '.join(summary['failing']) or 'none'}; "
                  f"HUMAN_REQUIRED: {', '.join(summary['human_required']) or 'none'}")
    print("\n## Next")
    for line in nxt:
        print(f"- {line}")
    return 0


VERBS = [  # help: one entry per verb; read_only is False only where the verb runs builds/tests
    {"verb": "status", "args": "[--remote] [--json]", "read_only": True, "example": "status --json",
     "summary": "pending cross-repo work, authoring domains, validation evidence, fetch freshness"},
    {"verb": "route", "args": "(--domain <id> | --kind <kind>) | <repo> <path>... [--lead <skill>] [--json]", "read_only": True,
     "example": "route server backend/shared/proto/wire.proto", "summary": "lead, legs, contracts, checks and gates for a change, and why"},
    {"verb": "check", "args": "<repo> [<path>...] [--status] [--json]", "read_only": False, "example": "check server --status",
     "summary": "run the fast checks and store evidence; --status only grades stored evidence (read-only)"},
    {"verb": "doctor", "args": "[--json]", "read_only": True, "example": "doctor --json",
     "summary": "install state, registry, workspace, repos, tools, hooks, dev tools"},
    {"verb": "domain", "args": "[<id>] [--json]", "read_only": True, "example": "domain design",
     "summary": "registry domains: lead, repos, kinds, gates, handoffs, artifact counts, stale/FAIL/HUMAN_REQUIRED, next steps"},
    {"verb": "workflow", "args": "plan|status|dispatch|report <spec> [--json]", "read_only": True,
     "example": "workflow plan spec.json --json", "summary": "dependency-aware artifact workflow (dispatch only prints a contract)"},
    {"verb": "pipeline", "args": "tier|validate|subplan|planner|dispatch|verdict|gate|cleanup|status|sweep [args]", "read_only": False,
     "example": "pipeline tier -- --repo server --paths backend/shared/proto/wire.proto",
     "summary": "delivery pipeline: task tier, plan and subplan validation, worker dispatch, review/QA verdicts, READY_FOR_PR gate, cleanup, run status, machine-wide sweep of finished agent sessions and stale followers"},
    {"verb": "ui", "args": "[--json] [--project <dir>] [--uitoolkit-ref <ref>] <request>", "read_only": True,
     "example": "ui Create an inventory screen", "summary": "UI plan: intent, ONLY the UI skills needed, lead route, missing context"},
    {"verb": "ui-figma", "args": "[ui options] <request>", "read_only": True, "example": "ui-figma Import the shop frame",
     "summary": "UI plan forced to Figma import"},
    {"verb": "ui-components", "args": "[ui options] <request>", "read_only": True,
     "example": "ui-components Find components for a shop", "summary": "UI plan forced to component selection"},
    {"verb": "ui-screen", "args": "[ui options] <request>", "read_only": True, "example": "ui-screen Build a settings screen",
     "summary": "UI plan forced to screen implementation"},
    {"verb": "ui-review", "args": "[ui options] <request>", "read_only": True, "example": "ui-review Review the HUD",
     "summary": "UI plan forced to review"},
    {"verb": "assetgen", "args": "list|show|resolve|lint|review-cmd|drift|style report [args]", "read_only": True,
     "example": "assetgen list --kind purpose",
     "summary": "asset-gen data (purposes, styles, ComfyUI templates; core + game layer), resolved spec, lint, Codex review command (printed), style drift, style report (read-only; style init|bump|derive stay with the skill)"},
    {"verb": "vfx-plan", "args": "[--json] [--effect <id>] [--root <authoring>] [--project <dir>] [--style <file>] [--spec <id|file>] "
                                 "[--asset <id|file>] [--gen-run <id>]... [--captures <dir>] [--lint <file>] <request>",
     "read_only": True, "example": "vfx-plan --json --effect fire-burst --project C:/Game/Packages/vfx",
     "summary": "VFX production plan: state of the eight steps (style, look-target, compose, capture, critic, lint, review, record) of one effect and what is missing"},
    {"verb": "vfx-lint", "args": "[--json] --style <profile> --recipe <file> [--inspect <file>] [--stats <file>] [--spec <file>] [--golden <dir>]",
     "read_only": True, "example": "vfx-lint --style vfx/styles/house.md --recipe FireBurst.vfxrecipe.json --golden vfx/golden/fire-burst --json",
     "summary": "lint one VFX recipe against the project's vfx-style profile (read-only; --golden supplies anchor histograms for golden-histogram); a relative --style or --spec resolves under the authoring repo"},
    {"verb": "help", "args": "[--json]", "read_only": True, "example": "help --json",
     "summary": "this list; no slash command - agents and Codex discover the commands here"},
]


def cmd_help(args):
    if args not in ([], ["--json"]):
        raise ValueError("help takes only --json")
    cmd = CODEX
    rows = []
    for v in VERBS:
        has_md = os.path.isfile(os.path.join(ROOT, "commands", v["verb"] + ".md"))
        rows.append({**v, "claude": f"/rpg-factory:{v['verb']}" if has_md else None, "codex": f"{cmd} {v['verb']}"})
    if args:
        print(json.dumps({"schema": "rpg-factory.commands/1", "plugin_root": ROOT,
                          "exit_codes": {"0": "ok", "2": "usage error", "other": "the underlying script's"},
                          "commands": rows}, indent=2))
        return 0
    print("# rpg-factory commands\n")
    print(f"Claude: /rpg-factory:<verb> <args>.  Codex or any shell: {cmd} <verb> <args>.\n")
    for r in rows:
        rest = r["example"][len(r["verb"]):]
        print(f"- {r['verb']} {r['args']}  [{'read-only' if r['read_only'] else 'runs checks'}] - {r['summary']}")
        print(f"  e.g. " + (f"{r['claude']}{rest}  |  " if r["claude"] else "") + f"{r['codex']}{rest}")
    return 0


def main(argv):
    if not argv or argv[0] in ("-h", "--help"):
        return usage()
    if argv[0] == "pipeline":
        try:
            return cmd_pipeline(argv[1:])
        except ValueError as e:
            return usage(str(e))
    if argv[0] == "assetgen":
        try:
            return cmd_assetgen(argv[1:])
        except ValueError as e:
            return usage(str(e))
    if argv[0] in UI_VERBS:
        try:
            return cmd_ui(argv[0], argv[1:])
        except ValueError as e:
            return usage(str(e))
    if argv[0] in VFX_VERBS:
        try:
            return (cmd_vfx_plan if argv[0] == "vfx-plan" else cmd_vfx_lint)(argv[1:])
        except ValueError as e:
            return usage(str(e))
    verb, args = argv[0], split_args(argv[1:])
    fn = {"status": cmd_status, "route": cmd_route, "check": cmd_check, "doctor": cmd_doctor, "workflow": cmd_workflow,
          "domain": cmd_domain, "help": cmd_help}.get(verb)
    if not fn:
        return usage(f"unknown command '{verb}'")
    try:
        return fn(args)
    except ValueError as e:
        return usage(str(e))


if __name__ == "__main__":
    for _stream in (sys.stdout, sys.stderr):  # Windows pipes default to cp1252: output is UTF-8 everywhere
        if hasattr(_stream, "reconfigure"):
            _stream.reconfigure(encoding="utf-8", errors="replace")
    sys.exit(main(sys.argv[1:]))
