#!/usr/bin/env bash
# Slash commands: every commands/*.md is well-formed and calls factory-cmd.py with its own verb; the
# dispatcher validates arguments (exit 2 + usage) and really invokes the scripts (fixture workspace).
set -uo pipefail
. "$(dirname "${BASH_SOURCE[0]}")/../scripts/lib/compat.sh"
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && { pwd -W 2>/dev/null || pwd; })"
CMD="$ROOT/scripts/factory-cmd.py"
TMP="$(mktemp_win)" || exit 1; [ -d "$TMP" ] || exit 1; trap 'rm -rf "$TMP"' EXIT
export TMPDIR="$TMP" RPG_FACTORY_STATE_DIR="$TMP/state" CLAUDE_PLUGIN_ROOT="$ROOT"
pass=0; fail=0
ok() { pass=$((pass + 1)); echo "PASS  $1"; }
no() { fail=$((fail + 1)); echo "FAIL  $1"; }
# -- command files
for f in "$ROOT"/commands/*.md; do
  n=$(basename "$f" .md)
  head -1 "$f" | grep -q '^---$' && grep -q '^description: ' "$f" && grep -q '^disable-model-invocation: true$' "$f" \
    && ok "commands/$n.md frontmatter (description, user-only)" || no "commands/$n.md frontmatter"
  grep -qE '^!`python3 \$\{CLAUDE_PLUGIN_ROOT\}/scripts/factory-cmd.py '"$n"'( |`)' "$f" && ok "commands/$n.md runs factory-cmd.py $n" || no "commands/$n.md dispatch line"
  # the ! line must match the command's own allowed-tools pattern, or Claude Code refuses to run it
  pat=$(sed -n 's/^allowed-tools: Bash(\(.*\):\*)$/\1/p' "$f"); line=$(sed -n 's/^!`\(.*\)`$/\1/p' "$f")
  [ -n "$pat" ] && [ "${line#"$pat"}" != "$line" ] && ok "commands/$n.md ! line matches its allowed-tools prefix" || no "commands/$n.md: '$line' does not start with allowed '$pat'"
done
[ "$(ls "$ROOT"/commands/*.md | wc -l)" -eq 15 ] && ok "exactly 15 commands (status, route, check, doctor, domain, workflow, pipeline, ui, ui-figma, ui-components, ui-screen, ui-review, assetgen, vfx-plan, vfx-lint)" || no "command count"
# the usage text documents every command's verb
python3 -B "$CMD" --help 2>"$TMP/usage"
for f in "$ROOT"/commands/*.md; do
  n=$(basename "$f" .md)
  grep -qE "^  ([a-z-]+ [|] )*$n( |$)" "$TMP/usage" && ok "usage text documents '$n'" || no "usage text lacks '$n'"
done
# -- argument validation (exit 2, no script run)
for a in "" "bogus" "route" "route nosuchrepo x.go" "route server" "check" "check nosuchrepo" "status extra" "doctor extra" "route server x.go --lead" \
         "doctor --remote" "domain a b" "domain --bogus" "help extra" \
         "ui" "ui-figma" "ui-components" "ui-screen" "ui-review" "ui --project" "workflow" "workflow bogus spec.json" "pipeline" "pipeline bogus"          "assetgen" "assetgen bogus" "assetgen render --run x" "assetgen qa --run x" "assetgen manifest --run x" "assetgen embed --run x" "assetgen defringe --run x" "assetgen finalize --run x" "assetgen approve-record --run x --by y" "assetgen publish --run x --comfy-url y" "assetgen promote-anchor --run x --output 1" "assetgen reject --type direction --reason other" "assetgen resolve --purpose icon --out x.json" "assetgen style" "assetgen style init --id x --extends pixel-art" "assetgen style bump --id x" "assetgen style derive --style x --apply" \
         "vfx-plan" "vfx-plan --effect" "vfx-plan --bogus x" "vfx-lint" "vfx-lint --style x.md" "vfx-lint --recipe r.json" "vfx-lint --style x.md --recipe r.json --out o.json" "vfx-lint --style x.md --recipe r.json --output=o.json" "vfx-lint --style x.md --recipe r.json --wr o.json" "vfx-lint --style x.md --recipe r.json --bogus"; do
  python3 -B "$CMD" $a >/dev/null 2>"$TMP/err"; rc=$?
  [ $rc -eq 2 ] && grep -q "status \[--remote\]" "$TMP/err" && ok "usage error -> exit 2: '$a'" || no "expected usage error for '$a' (rc=$rc)"
done
python3 -B "$CMD" domain nosuchdomain >/dev/null 2>"$TMP/err"; rc=$?
[ $rc -eq 2 ] && grep -q "unknown domain 'nosuchdomain'; domains: engineering | .*design" "$TMP/err" && ok "unknown domain -> exit 2 listing the registry domains" || no "unknown domain rc=$rc: $(head -1 "$TMP/err")"
# -- help: the discovery surface for agents and Codex (every verb, both forms)
out=$(python3 -B "$CMD" help); rc=$?
[ $rc -eq 0 ] && grep -q '^- domain \[<id>\] \[--json\]' <<<"$out" && grep -q 'e.g. /rpg-factory:domain design  |  python3 -B .*/scripts/factory-cmd.py domain design' <<<"$out" \
  && ok "help: text lists verbs with Claude and Codex forms (exit 0)" || no "help text rc=$rc: $(head -c 300 <<<"$out")"
python3 -B "$CMD" help --json >"$TMP/help.json"; rc=$?
[ $rc -eq 0 ] && jq -e '.schema == "rpg-factory.commands/1" and (.commands | length) == 16
  and all(.commands[]; .verb as $v | (.args | type) == "string" and (.read_only | type) == "boolean" and (.example | startswith($v))
          and (.codex | test("^python3 -B .*/scripts/factory-cmd.py " + $v + "$")))
  and ([.commands[] | select(.read_only | not) | .verb] == ["check", "pipeline"])
  and ([.commands[] | select(.claude == null) | .verb] == ["help"])' "$TMP/help.json" >/dev/null \
  && ok "help --json: rpg-factory.commands/1, every verb with args, read-only flag, example, both forms" || no "help --json: $(head -c 300 "$TMP/help.json")"
for f in "$ROOT"/commands/*.md; do
  n=$(basename "$f" .md)
  jq -e --arg n "$n" 'any(.commands[]; .verb == $n and .claude == "/rpg-factory:" + $n)' "$TMP/help.json" >/dev/null \
    && ok "help --json lists '$n' with its slash command" || no "help --json lacks '$n'"
done
# -- real invocations on a fixture workspace
WS="$TMP/ws"; S="$WS/rpg-mmo-server"; C="$WS/IndieRPGMMOAdventure"
mkdir -p "$S/backend/gateway/server" "$C/ProjectSettings"; touch "$S/backend/TEAM.md" "$S/backend/gateway/server/server.go" "$C/ProjectSettings/ProjectVersion.txt"
for r in "$S" "$C"; do git -C "$r" init -q -b develop; git -C "$r" -c user.email=t@t -c user.name=t add -A; git -C "$r" -c user.email=t@t -c user.name=t commit -qm init; done
export RPG_FACTORY_WORKSPACE="$WS"
out=$(cd "$WS" && python3 -B "$CMD" route server backend/gateway/server/server.go)
grep -q 'Routing\*\* lead `rpg-factory:server-services`' <<<"$out" && grep -q "^Explain:" <<<"$out" && ok "route: lead + explanation" || no "route output: $(head -c 300 <<<"$out")"
out=$(cd "$WS" && python3 -B "$CMD" route "server backend/gateway/server/server.go")   # one quoted $ARGUMENTS string
grep -q 'lead `rpg-factory:server-services`' <<<"$out" && ok "route: single quoted argument string is split" || no "route quoted"
out=$(cd "$WS" && python3 -B "$CMD" route server backend/gateway/server/server.go --lead measure 2>&1); rc=$?
[ $rc -ne 0 ] && ok "route --lead with a non-candidate is rejected (rc=$rc)" || no "route --lead accepted a non-candidate"
out=$(cd "$WS" && python3 -B "$CMD" check server backend/gateway/server/server.go --status); rc=$?
grep -q "against the CURRENT tree (nothing was run)" <<<"$out" && grep -q "NOT_RUN" <<<"$out" && [ $rc -eq 1 ] && ok "check --status: NOT_RUN, nothing run, exit 1" || no "check --status: rc=$rc $(head -c 300 <<<"$out")"
out=$(cd "$WS" && python3 -B "$CMD" status); rc=$?
grep -q "# Factory status" <<<"$out" && grep -q "## Freshness" <<<"$out" && [ $rc -eq 0 ] && ok "status runs factory-status (exit 0)" || no "status rc=$rc"
out=$(cd "$WS" && python3 -B "$CMD" doctor 2>&1)
grep -q "## Install" <<<"$out" && ! grep -qE "## Tripwire|--ack" <<<"$out" && grep -q "persistent state: $TMP/state" <<<"$out" && ok "doctor: install, state paths, no tripwire section" || no "doctor: $(tail -c 300 <<<"$out")"
# -- --json for status, route, check --status and doctor
jsonok() { jq -e "$2" >/dev/null 2>&1 <<<"$3" && ok "$1" || no "$1: $(head -c 300 <<<"$3")"; }
jsonok "status --json is valid JSON" 'has("pending") and has("freshness")' "$(cd "$WS" && python3 -B "$CMD" status --json)"
jsonok "route <repo> <path> --json is valid JSON" '.repos[0].routing.lead == "server-services"' "$(cd "$WS" && python3 -B "$CMD" route server backend/gateway/server/server.go --json)"
jsonok "route --domain design --json is valid JSON" '.domain.lead == "game-design"' "$(cd "$WS" && python3 -B "$CMD" route --domain design --json)"
jsonok "check --status --json is valid JSON" 'type == "object"' "$(cd "$WS" && python3 -B "$CMD" check server backend/gateway/server/server.go --status --json)"
jsonok "doctor --json: install, registry, workspace, repos, tools, hooks, dev_tools" \
  '.schema == "rpg-factory.doctor/1" and ([keys[]] | contains(["install","registry","workspace","repos","tools","hooks","dev_tools"]))
   and .registry.ok and .repos.server.present and (.repos.authoring.present | not) and .hooks.PreToolUse and (.dev_tools | type) == "array"' \
  "$(cd "$WS" && python3 -B "$CMD" doctor --json 2>/dev/null)"
# -- doctor: machine-setup faults that make task QA report NOT_RUN (python3 Store stub, jq absent); host-independent
FAKE_STUB='C:\Users\x\AppData\Local\Microsoft\WindowsApps\python3.exe'
out=$(cd "$WS" && RPG_FACTORY_PYTHON3="$FAKE_STUB" python3 -B "$CMD" doctor 2>&1 | tr -d '\r')
grep -q '^- setup fault python3-store-stub: .*Microsoft Store stub .*WindowsApps.*task QA reports NOT_RUN. Fix: .*`python3` PATH shim first on PATH.*app execution alias' <<<"$out" \
  && ok "doctor: names the python3 Store stub with the PATH shim fix hint" || no "doctor python3 stub: $(grep -i 'setup fault' <<<"$out" | head -c 300)"
[ "$(grep -c 'WindowsApps' <<<"$out")" -eq 1 ] && ! grep -q '^- python3:' <<<"$out" && [ "$(grep '^- setup fault python3-store-stub:' <<<"$out" | grep -o 'PATH shim' | wc -l)" -eq 1 ] \
  && grep -q '^- setup fault python3-store-stub: .*Fix: .*The stub also makes every hook call start about 70 ms slower' <<<"$out" \
  && ok "doctor: the python3 Store stub fault and its fix hint print once (no second python3 advice line)" \
  || no "doctor python3 stub printed twice: $(grep -iE 'WindowsApps|^- python3:|PATH shim' <<<"$out" | head -c 400)"
out=$(cd "$WS" && RPG_FACTORY_PYTHON3="$FAKE_STUB" python3 -B "$CMD" doctor --json 2>/dev/null)
jsonok "doctor --json: tools.setup_faults carries the python3 Store stub with detail and fix" \
  '.tools.setup_faults | any(.[]; .id == "python3-store-stub" and (.detail | test("NOT_RUN")) and (.fix | test("PATH shim")))' "$out"
out=$(cd "$WS" && RPG_FACTORY_PYTHON3="" python3 -B "$CMD" doctor --json 2>/dev/null)
jsonok "doctor --json: a real python3 raises no python3-store-stub fault" '.tools.setup_faults | all(.[]; .id != "python3-store-stub")' "$out"
# jq absence: the function itself (every host), then end to end on a PATH without jq (POSIX only: wrappers for the other tools)
out=$(cd "$ROOT/scripts" && python3 -B - <<'EOF'
import importlib.util
spec = importlib.util.spec_from_file_location("factory_cmd", "factory-cmd.py")
m = importlib.util.module_from_spec(spec); spec.loader.exec_module(m)
print("none", m.setup_faults(None, "/usr/bin/jq"))
f = m.setup_faults(None, None)
print("jq", [x["id"] for x in f], all(x["detail"] and x["fix"] for x in f), "winget install jqlang.jq" in f[0]["fix"], "jq: command not found" in f[0]["detail"])
g = m.setup_faults("C:/x/WindowsApps/python3.exe", None)
print("both", [x["id"] for x in g])
EOF
)
grep -q "^none \[\]$" <<<"$out" && grep -q "^jq \['jq-missing'\] True True True$" <<<"$out" && grep -q "^both \['python3-store-stub', 'jq-missing'\]$" <<<"$out" \
  && ok "setup_faults: none with python3 real and jq present; jq-missing names the fix and the error; both in order" || no "setup_faults: $out"
if [ -z "$RPGF_WINDOWS" ]; then
  NJ="$TMP/nojq-bin"; mkdir -p "$NJ"
  for t in git bash sh python3 env dirname basename cat grep sed tr head tail ls mkdir date sort uniq wc uname readlink; do
    p=$(command -v "$t") || continue; printf '#!/bin/sh\nexec "%s" "$@"\n' "$p" > "$NJ/$t"; chmod +x "$NJ/$t"
  done
  PY=$(command -v python3)
  out=$(cd "$WS" && PATH="$NJ" "$PY" -B "$CMD" doctor 2>&1)
  grep -q '^- setup fault jq-missing: .*jq: command not found.*Fix: install jq 1.7 or newer.*winget install jqlang.jq.*jq. PATH shim' <<<"$out" \
    && ok "doctor: a PATH without jq names the missing jq with an install and shim fix hint" || no "doctor without jq: $(grep -i 'setup fault' <<<"$out" | head -c 300)"
  out=$(cd "$WS" && PATH="$NJ" "$PY" -B "$CMD" doctor --json 2>/dev/null)
  "$PY" -B -c 'import json,sys; d=json.loads(sys.stdin.read()); f=d["tools"]["setup_faults"]; assert [x["id"] for x in f]==["jq-missing"] and "jq" in d["tools"]["missing"], f' <<<"$out" \
    && ok "doctor --json: setup_faults lists jq-missing and tools.missing names jq" || no "doctor --json without jq: $(head -c 300 <<<"$out")"
else
  ok "doctor without jq end to end: POSIX only (the function case above covers Windows)"
fi
# -- domain: overview and detail, without and with the optional authoring repo
out=$(cd "$WS" && python3 -B "$CMD" domain --json); rc=$?
reg_domains=$(jq -c '[.domains | keys[]] | sort' "$ROOT/registry.json")
[ $rc -eq 0 ] && jq -e --argjson d "$reg_domains" '.schema == "rpg-factory.domain/1" and ([.domains[].id] | sort) == $d and (.authoring_present | not)
  and all(.domains[]; .artifacts == null)' >/dev/null <<<"$out" && ok "domain --json without authoring: every registry domain, no artifact counts" || no "domain list rc=$rc: $(head -c 300 <<<"$out")"
out=$(cd "$WS" && python3 -B "$CMD" domain); rc=$?
[ $rc -eq 0 ] && grep -q '^- design \[game-design\]: repos authoring absent; artifacts: authoring repo absent$' <<<"$out" \
  && grep -q '^- engineering \[module ownership\]: repos server present, client present' <<<"$out" && ok "domain text: one line per domain" || no "domain text: $out"
out=$(cd "$WS" && python3 -B "$CMD" domain design --json); rc=$?
[ $rc -eq 0 ] && jq -e '.schema == "rpg-factory.domain/1" and .domain.lead == "game-design" and .domain.authoring.present == false
  and .domain.artifacts == null and (.domain.artifact_kinds | index("feature-spec")) and (.domain.human_gates | index("design-review"))
  and any(.domain.handoffs[]; .id == "feature-spec-to-ui-spec" and .from == "design/features/")
  and any(.domain.next[]; test("authoring repo is absent")) and any(.domain.next[]; . == "invoke rpg-factory:factory-core, then the lead rpg-factory:game-design")' >/dev/null <<<"$out" \
  && ok "domain design --json without authoring: lead, kinds, gates, handoffs, absent authoring in next" || no "domain design (absent) rc=$rc: $(head -c 400 <<<"$out")"
out=$(cd "$WS" && python3 -B "$CMD" domain engineering); rc=$?
[ $rc -eq 0 ] && grep -q '^- lead: none - routes by --repo/--paths' <<<"$out" && grep -q '/rpg-factory:route <repo> <path>' <<<"$out" && ! grep -q '^## Artifacts' <<<"$out" \
  && ok "domain engineering: module-ownership routing, no artifact section" || no "domain engineering: $out"
[ -z "$(git -C "$S" status --porcelain)" ] && ok "read-only commands left the fixture repo untouched" || no "fixture repo changed"
A="$WS/game-authoring"; mkdir -p "$A"; cp -R "$ROOT/tests/fixtures/dogfood/game-authoring/." "$A/"
git -C "$A" init -q -b main; git -C "$A" -c user.email=t@t -c user.name=t add -A; git -C "$A" -c user.email=t@t -c user.name=t commit -qm seed
out=$(cd "$WS" && python3 -B "$CMD" domain --json)
jq -e '.authoring_present and (.domains[] | select(.id == "design") | .artifacts) == {"draft": 1}
  and (.domains[] | select(.id == "ui") | .artifacts) == {} and (.domains[] | select(.id == "engineering") | .artifacts) == null' >/dev/null <<<"$out" \
  && ok "domain --json with authoring: artifact counts per domain" || no "domain list with authoring: $(head -c 400 <<<"$out")"
out=$(cd "$WS" && python3 -B "$CMD" domain design --json); rc=$?
[ $rc -eq 0 ] && jq -e '.domain.authoring.present and .domain.artifacts == {"draft": 1} and .domain.stale == [] and .domain.failing == []
  and .domain.human_required == [] and (.domain.quality | has("FAIL")) and any(.domain.next[]; test("workflow plan <spec.json>"))' >/dev/null <<<"$out" \
  && ok "domain design --json with authoring: domain_summary counts, stale, FAIL/HUMAN_REQUIRED, workflow next" || no "domain design (present) rc=$rc: $(head -c 400 <<<"$out")"
out=$(cd "$WS" && python3 -B "$CMD" domain design); rc=$?
[ $rc -eq 0 ] && grep -q '^- by status: draft 1$' <<<"$out" && grep -q '^- FAIL/BLOCKED: none; HUMAN_REQUIRED: none$' <<<"$out" && grep -q '^## Next$' <<<"$out" \
  && ok "domain design text: artifacts by status, FAIL/HUMAN_REQUIRED, Next" || no "domain design text: $out"
[ -z "$(git -C "$A" status --porcelain)" ] && ok "domain left the authoring repo untouched" || no "authoring repo changed"
# a downstream artifact with an outdated upstream revision, and an approved binding concept missing its approval
python3 -B - "$A" <<'PY'
import json, pathlib, sys
root = pathlib.Path(sys.argv[1]); src = root / "design/concepts/GD-game-concept-001.artifact.json"
obj = json.loads(src.read_text(encoding="utf-8"))
down = dict(obj, id="GD-downstream-001", upstream=[{"id": "GD-game-concept-001", "rev": "0" * 40}])
(root / "design/concepts/GD-downstream-001.artifact.json").write_text(json.dumps(down), encoding="utf-8")
bad = dict(obj, id="GD-approved-001", status="approved", binding_values=True, spec={k: v for k, v in obj["spec"].items() if k != "concept"},
           acceptance=[{"id": "AC1", "text": "Concept is understandable", "verify": "review"}])
(root / "design/concepts/GD-approved-001.artifact.json").write_text(json.dumps(bad), encoding="utf-8")
PY
git -C "$A" -c user.email=t@t -c user.name=t add -A; git -C "$A" -c user.email=t@t -c user.name=t commit -qm "fixture: stale and gated"
out=$(cd "$WS" && python3 -B "$CMD" domain design --json); rc=$?
[ $rc -eq 0 ] && jq -e '.domain.artifacts == {"draft": 2, "approved": 1} and .domain.stale == ["GD-downstream-001"]
  and .domain.failing == ["GD-approved-001", "GD-downstream-001"] and .domain.human_required == ["GD-approved-001"] and .domain.quality.FAIL > 0
  and any(.domain.next[]; test("/rpg-factory:status")) and any(.domain.next[]; test("HUMAN_REQUIRED: a person approves GD-approved-001"))' >/dev/null <<<"$out" \
  && ok "domain design --json: stale, FAIL and HUMAN_REQUIRED artifacts with next steps (exit 0, read-only)" || no "domain design (gated) rc=$rc: $(jq -c "[.domain.artifacts,.domain.stale,.domain.failing,.domain.human_required,.domain.quality,.domain.next]" <<<"$out")"
cat >"$TMP/workflow.json" <<'EOF'
{"id":"demo","title":"Demo","goal":"Demo","targets":[{"kind":"feature-spec","sources":[],"acceptance":["Works"]}],"existing":[]}
EOF
out=$(cd "$WS" && python3 -B "$CMD" workflow plan "$TMP/workflow.json" --json 2>&1); rc=$?
[ "$rc" -eq 0 ] && python3 -c 'import json,sys; assert json.load(sys.stdin)["nodes"]' <<<"$out" && ok "workflow entry point dispatches plan" || no "workflow entry point rc=$rc: $(head -c 300 <<<"$out")"
out=$(python3 -B "$CMD" pipeline "planner --request 'add a crafting screen, then wire it' --runner orca" 2>/dev/null); rc=$?
# the Orca --spec is one line naming the spec file (under the test state dir), which holds the request verbatim
spec=$(python3 -c 'import os,pathlib,shlex,sys
args=shlex.split(sys.argv[1], posix=True); prompt=args[args.index("--spec")+1]
assert not any(c in prompt for c in "\r\n"), "multi-line --spec"
head, tail = "Read your task spec at ", " and follow it."
assert prompt.startswith(head) and tail in prompt, prompt
path = pathlib.Path(prompt[len(head):prompt.index(tail)])
state = pathlib.Path(os.environ["RPG_FACTORY_STATE_DIR"]).resolve()
assert state in path.resolve().parents, f"spec outside state dir: {path}"
print(path.read_text(encoding="utf-8"))' "$out" 2>&1)
[ "$rc" -eq 0 ] && [ "$(grep -c -- "--spec" <<<"$out")" -eq 1 ] && grep -qF "add a crafting screen, then wire it" <<<"$spec" && grep -q -- "--worktree current" <<<"$out" \
  && ok "pipeline entry point keeps the request text (one-line --spec, request verbatim in the spec file)" || no "pipeline entry point rc=$rc: $(head -c 300 <<<"$out") | $(head -c 300 <<<"$spec")"
printf '%s
' '{"schema":"rpg-factory.pipeline-plan/1","id":"cmd","title":"T","topic":"feat/core/cmd","tasks":[{"id":"a","repo":"nope","objective":"o","paths":["x/"],"acceptance":["a"]}]}' > "$TMP/pipeline-plan.json"
out=$(python3 -B "$CMD" pipeline status "$TMP/pipeline-plan.json" 2>&1); rc=$?
[ "$rc" -eq 1 ] && ! grep -q "pipeline needs" <<<"$out" && grep -qE "^Next: .* validate " <<<"$out" && ok "pipeline status is a pipeline verb (an invalid plan: exit 1, next is validate)" || no "pipeline status rc=$rc: $(head -c 300 <<<"$out")"
printf '%s
' '{"schema":"rpg-factory.pipeline-subplan/1","plan":"pipeline-plan.json","task":"a","subtasks":[{"id":"s","objective":"o","paths":["x/"]}]}' > "$TMP/pipeline-subplan.json"
python3 -B "$CMD" pipeline bogus >/dev/null 2>"$TMP/err"
grep -q "pipeline needs tier|validate|subplan|" "$TMP/err" && grep -qE "^  pipeline [a-z|]*subplan" "$TMP/err" \
  && ok "pipeline usage lists subplan (error and usage line)" || no "pipeline usage lacks subplan: $(head -c 300 "$TMP/err")"
out=$(python3 -B "$CMD" pipeline subplan validate "$TMP/pipeline-subplan.json" 2>&1); rc=$?
[ "$rc" -eq 1 ] && ! grep -q "pipeline needs" <<<"$out" && grep -qE "^(ERROR |INVALID)" <<<"$out" \
  && ok "pipeline subplan is a pipeline verb (reaches subplan validate: exit 1 with its ERROR lines)" || no "pipeline subplan rc=$rc: $(head -c 300 <<<"$out")"
out=$(python3 -B "$CMD" pipeline sweep --no-such-flag 2>&1); rc=$?
[ "$rc" -ne 0 ] && ! grep -q "pipeline needs" <<<"$out" && grep -q "unrecognized arguments: --no-such-flag" <<<"$out" && ! grep -q "invalid choice" <<<"$out" \
  && ok "pipeline sweep is a pipeline verb (forwarded to factory-pipeline.py, which rejects the unknown flag)" || no "pipeline sweep rc=$rc: $(head -c 300 <<<"$out")"
needs=$(sed -n 's/^factory-cmd: pipeline needs //p' "$TMP/err")
hint=$(sed -n 's/^argument-hint: "\([a-z|]*\) .*/\1/p' "$ROOT/commands/pipeline.md")
[ -n "$needs" ] && [ "$hint" = "$needs" ] && ok "/pipeline argument-hint lists every pipeline verb ($hint)" || no "/pipeline argument-hint '$hint' != verbs '$needs'"
# -- assetgen: read-only assetgen.py verbs; the game layer of the workspace authoring repo is picked up by default
out=$(python3 -B "$CMD" assetgen list --kind purpose --json); rc=$?
[ $rc -eq 0 ] && jq -e '.schema == "rpg-factory.assetgen-list/1" and any(.entries[]; .id == "icon" and .layer == "core")' <<<"$out" >/dev/null   && ok "assetgen list: core purposes through factory-cmd (exit 0)" || no "assetgen list rc=$rc: $(head -c 300 <<<"$out")"
mkdir -p "$WS/game-authoring/assetgen/styles"
printf '%s
' '{"schema": "rpg-factory.assetgen-style/1", "title": "Game house style", "prefix": "p", "suffix": "s", "avoid": []}' > "$WS/game-authoring/assetgen/styles/house.json"
out=$(python3 -B "$CMD" assetgen "resolve --purpose icon --style house --json"); rc=$?
[ $rc -eq 0 ] && jq -e '.style.id == "house" and .style.layer == "game" and .purpose.id == "icon"' <<<"$out" >/dev/null   && ok "assetgen resolve (one quoted string): --authoring defaults to the workspace authoring repo's game layer" || no "assetgen resolve rc=$rc: $(head -c 300 <<<"$out")"
out=$(python3 -B "$CMD" assetgen lint 2>&1); rc=$?
[ $rc -eq 0 ] && grep -q "house.json" <<<"$out" && grep -qE "^assetgen lint: [0-9]+ PASS, [0-9]+ WARN, 0 FAIL" <<<"$out"   && ok "assetgen lint: core and game-layer data, 0 FAIL" || no "assetgen lint rc=$rc: $(tail -3 <<<"$out")"
python3 -B "$CMD" assetgen resolve --purpose icon --out "$TMP/spec.json" >/dev/null 2>&1; rc=$?
[ $rc -eq 2 ] && [ ! -e "$TMP/spec.json" ] && ok "assetgen resolve --out refused (exit 2, nothing written)" || no "assetgen resolve --out rc=$rc"
# abbreviations of --out (argparse would expand them) are refused too, separate args or one quoted string
for a in "--ou=$TMP/abbr.json" "--ou $TMP/abbr.json" "--o=$TMP/abbr.json" "--out=$TMP/abbr.json"; do
  python3 -B "$CMD" assetgen resolve --purpose icon $a >/dev/null 2>"$TMP/err"; rc1=$?
  python3 -B "$CMD" assetgen "resolve --purpose icon $a" >/dev/null 2>>"$TMP/err"; rc2=$?
  [ $rc1 -eq 2 ] && [ $rc2 -eq 2 ] && [ ! -e "$TMP/abbr.json" ] && grep -q "abbreviation" "$TMP/err" \
    && ok "assetgen resolve $a refused (exit 2, nothing written)" || no "assetgen resolve $a rc=$rc1/$rc2" "$(head -2 "$TMP/err")"
done
python3 -B "$ROOT/scripts/assetgen/assetgen.py" resolve --purpose icon "--ou=$TMP/abbr.json" >/dev/null 2>"$TMP/err"; rc=$?
[ $rc -eq 2 ] && [ ! -e "$TMP/abbr.json" ] && grep -q "unrecognized arguments: --ou=" "$TMP/err" \
  && ok "assetgen.py itself does not expand --ou to --out (allow_abbrev=False)" || no "assetgen.py --ou rc=$rc" "$(cat "$TMP/err")"
# publish (network upload to ComfyUI) and embed (rewrites outputs) are assetgen.py verbs, never factory-cmd verbs
python3 -B "$CMD" assetgen publish --run "$TMP/x-001" --comfy-url y >/dev/null 2>"$TMP/err"; rc=$?
[ $rc -eq 2 ] && grep -q "publish uploads to ComfyUI: the asset-gen skill runs scripts/assetgen/assetgen.py directly" "$TMP/err"   && ok "assetgen publish is not exposed through factory-cmd (exit 2, points at assetgen.py)" || no "assetgen publish rc=$rc: $(head -2 "$TMP/err")"
python3 -B "$CMD" assetgen embed --run "$TMP/x-001" >/dev/null 2>"$TMP/err"; rc=$?
[ $rc -eq 2 ] && grep -q "embed writes into a run directory" "$TMP/err" && ok "assetgen embed is not exposed through factory-cmd (exit 2)" || no "assetgen embed rc=$rc: $(head -2 "$TMP/err")"
# defringe rewrites outputs and approve-record writes a person's approval record: never factory-cmd verbs
python3 -B "$CMD" assetgen defringe --run "$TMP/x-001" >/dev/null 2>"$TMP/err"; rc=$?
[ $rc -eq 2 ] && grep -q "defringe writes into a run directory" "$TMP/err" && ok "assetgen defringe is not exposed through factory-cmd (exit 2)" || no "assetgen defringe rc=$rc: $(head -2 "$TMP/err")"
python3 -B "$CMD" assetgen finalize --run "$TMP/x-001" >/dev/null 2>"$TMP/err"; rc=$?
[ $rc -eq 2 ] && grep -q "finalize writes into a run directory" "$TMP/err" && ok "assetgen finalize is not exposed through factory-cmd (exit 2)" || no "assetgen finalize rc=$rc: $(head -2 "$TMP/err")"
python3 -B "$CMD" assetgen "approve-record --run $TMP/x-001 --by Dana" >/dev/null 2>"$TMP/err"; rc=$?
[ $rc -eq 2 ] && grep -q "approve-record writes a person's approval record: the asset-gen skill runs it only on that person's explicit word" "$TMP/err"   && grep -q "vfx-visual-review of a vfx-asset: scripts/assetgen/approval.py approve-record --artifact" "$TMP/err"   && ok "assetgen approve-record is not exposed through factory-cmd (exit 2, only on the person's explicit word; names approval.py for a vfx-asset)" || no "assetgen approve-record rc=$rc: $(head -2 "$TMP/err")"
# style lock: drift is read-only and forwarded (--authoring defaults to the workspace authoring repo);
# review-cmd --run RUN-ID resolves under the workspace authoring repo (--authoring defaulted), from any directory
rd="$WS/game-authoring/assetgen/runs/cmd-icon-001"; mkdir -p "$rd"
python3 -B "$ROOT/scripts/assetgen/assetgen.py" resolve --purpose icon --style house --authoring "$WS/game-authoring" --out "$rd/spec.json" >/dev/null 2>&1
echo "Command test prompt." > "$rd/prompt.md"
out=$(cd "$TMP" && python3 -B "$CMD" assetgen review-cmd --phase prompt --run cmd-icon-001 --json); rc=$?
[ $rc -eq 0 ] && [ "$(jq -r .verdict <<<"$out")" = "$rd/review-prompt.json" ] && [ ! -e "$rd/review-prompt.json" ] \
  && ok "assetgen review-cmd --run RUN-ID: resolved in the workspace authoring repo (exit 0, nothing written)" || no "assetgen review-cmd run id rc=$rc: $(head -c 300 <<<"$out")"
out=$(python3 -B "$CMD" assetgen resolve --purpose icon --style house); rc=$?
[ $rc -eq 0 ] && grep -q "^params: " <<<"$out" && ! grep -q "^purpose.title  \[" <<<"$out" \
  && python3 -B "$CMD" assetgen resolve --purpose icon --style house --verbose | grep -q "^purpose.title  \[" \
  && ok "assetgen resolve: short summary through factory-cmd, --verbose forwarded" || no "assetgen resolve summary rc=$rc: $(head -5 <<<"$out")"
rm -rf "$rd"
# promote-anchor and reject write records into the authoring repo, so they stay assetgen.py verbs
out=$(python3 -B "$CMD" assetgen drift --json); rc=$?
[ $rc -eq 0 ] && jq -e '.schema == "rpg-factory.assetgen-drift/1" and (.items | type == "array")' <<<"$out" >/dev/null \
  && ok "assetgen drift forwarded (exit 0, drift JSON, --authoring defaulted)" || no "assetgen drift rc=$rc: $(head -c 300 <<<"$out")"
out=$(python3 -B "$CMD" assetgen "drift"); rc=$?
[ $rc -eq 0 ] && grep -qE "^assetgen drift: [0-9]+ item\(s\) behind the current style" <<<"$out" \
  && ok "assetgen drift text summary through factory-cmd" || no "assetgen drift text rc=$rc: $(tail -2 <<<"$out")"
for v in promote-anchor reject; do
  before=$(find "$WS/game-authoring/assetgen" -type f | sort | md5sum)
  python3 -B "$CMD" assetgen $v --run "$TMP/x-001" --output 1 --type direction --reason other >/dev/null 2>"$TMP/err"; rc=$?
  after=$(find "$WS/game-authoring/assetgen" -type f | sort | md5sum)
  [ $rc -eq 2 ] && [ "$before" = "$after" ] \
    && grep -q "$v writes a style-lock record into the authoring repo: the asset-gen skill runs scripts/assetgen/assetgen.py directly" "$TMP/err" \
    && ok "assetgen $v is not exposed through factory-cmd (exit 2, nothing written)" || no "assetgen $v rc=$rc: $(head -2 "$TMP/err")"
done
# style report is the only read-only style verb: forwarded (--authoring defaulted), writes nothing; the other style verbs
# (init and bump write into the authoring repo, derive proposes and merges style data) stay refused, also with --apply
ga="$WS/game-authoring"
before=$(find "$ga" | sort | md5sum); gbefore=$(git -C "$ga" status --porcelain 2>/dev/null | md5sum)
out=$(python3 -B "$CMD" assetgen style report --json); rc=$?
after=$(find "$ga" | sort | md5sum); gafter=$(git -C "$ga" status --porcelain 2>/dev/null | md5sum)
[ $rc -eq 0 ] && jq -e '.schema == "rpg-factory.assetgen-style-report/1"' <<<"$out" >/dev/null && [ "$before" = "$after" ] && [ "$gbefore" = "$gafter" ]   && ok "assetgen style report forwarded (exit 0, style report JSON, --authoring defaulted, nothing written)" || no "assetgen style report rc=$rc: $(head -c 300 <<<"$out")"
out=$(python3 -B "$CMD" assetgen "style report --json"); rc=$?
[ $rc -eq 0 ] && jq -e '.schema == "rpg-factory.assetgen-style-report/1"' <<<"$out" >/dev/null   && ok "assetgen style report as one quoted string (exit 0)" || no "assetgen style report (quoted) rc=$rc: $(head -c 300 <<<"$out")"
for sv in "style" "style init --id x --extends pixel-art" "style bump --id x" "style derive --style x" "style derive --style x --apply" "style --apply"; do
  before=$(find "$ga" | sort | md5sum)
  python3 -B "$CMD" assetgen $sv >/dev/null 2>"$TMP/err"; rc1=$?
  python3 -B "$CMD" assetgen "$sv" >/dev/null 2>>"$TMP/err"; rc2=$?
  after=$(find "$ga" | sort | md5sum)
  [ $rc1 -eq 2 ] && [ $rc2 -eq 2 ] && [ "$before" = "$after" ]     && grep -q "only .style report. is read-only; the asset-gen skill runs scripts/assetgen/assetgen.py directly" "$TMP/err"     && ok "assetgen $sv is not exposed through factory-cmd (exit 2, nothing written)" || no "assetgen $sv rc=$rc1/$rc2" "$(head -2 "$TMP/err")"
done
python3 -B "$CMD" help --json | jq -e '.commands[] | select(.verb == "assetgen") | (.args | test("style report")) and (.args | test("style (init|bump|derive)") | not) and .read_only' >/dev/null   && ok "help lists style report as the only style verb of assetgen (read-only)" || no "help assetgen args name a writing style verb or lack style report"
python3 -B "$CMD" help --json | jq -e '.commands[] | select(.verb == "assetgen") | (.args | test("publish|embed|promote-anchor|reject") | not) and (.args | test("drift")) and .read_only' >/dev/null \
  && ! grep -qE "publish|embed|promote-anchor|reject" "$ROOT/commands/assetgen.md" && grep -q "|drift " "$ROOT/commands/assetgen.md" \
  && ok "help and /rpg-factory:assetgen list assetgen as read-only with drift, without publish, embed, promote-anchor or reject" \
  || no "help or commands/assetgen.md names a writing verb or lacks drift"
# -- vfx-plan and vfx-lint: read-only VFX verbs (help with an example, --json, vfx-lint refuses every writing option)
VL="$ROOT/tests/fixtures/vfx/lint"; VP="$ROOT/tests/fixtures/vfx/style/profile.json"
python3 -B "$CMD" help --json | jq -e '[.commands[] | select(.verb == "vfx-plan" or .verb == "vfx-lint")] as $v | ($v | length) == 2
  and all($v[]; .verb as $n | .read_only and (.example | startswith($n)) and (.claude == "/rpg-factory:" + .verb) and (.args | test("--json")))
  and ([$v[] | select(.verb == "vfx-lint") | .args | contains("--golden <dir>")] | all)' >/dev/null \
  && ok "help lists vfx-plan and vfx-lint as read-only with an example and their slash commands" || no "help lacks vfx-plan or vfx-lint"
out=$(python3 -B "$CMD" help); grep -q '^- vfx-plan ' <<<"$out" && grep -q '^- vfx-lint ' <<<"$out" && grep -q 'e.g. /rpg-factory:vfx-lint --style ' <<<"$out" \
  && ok "help text: vfx-plan and vfx-lint with an e.g. line" || no "help text lacks the vfx verbs"
out=$(python3 -B "$CMD" vfx-plan --json Create a VFX for the fire burst); rc=$?
[ $rc -eq 3 ] && jq -e '.schema == "rpg-factory.vfx-plan/1" and .status == "NEEDS_CONTEXT" and (.missing | length) > 0' >/dev/null <<<"$out" \
  && ok "vfx-plan --json: rpg-factory.vfx-plan/1, NEEDS_CONTEXT keeps exit 3" || no "vfx-plan --json rc=$rc: $(head -c 300 <<<"$out")"
out=$(python3 -B "$CMD" vfx-plan "--json --effect fire-burst"); rc=$?
[ $rc -eq 3 ] && grep -q "fire-burst" <<<"$out" && jq -e '.schema == "rpg-factory.vfx-plan/1"' >/dev/null <<<"$out" \
  && ok "vfx-plan (one quoted string): --effect is passed through" || no "vfx-plan --effect rc=$rc: $(head -c 300 <<<"$out")"
out=$(python3 -B "$CMD" vfx-plan "Create a VFX for the fire burst"); rc=$?
[ $rc -eq 3 ] && grep -qi "missing" <<<"$out" && ok "vfx-plan: Markdown plan without --json (exit 3, Missing listed)" || no "vfx-plan text rc=$rc: $(head -c 300 <<<"$out")"
python3 -B "$CMD" vfx-plan --json Fix the failing unit test | jq -e '.status == "NOT_VFX"' >/dev/null \
  && ok "vfx-plan: a request that is not VFX is NOT_VFX" || no "vfx-plan NOT_VFX"
out=$(python3 -B "$CMD" vfx-lint --json --style "$VP" --recipe "$VL/good.vfxrecipe.json"); rc=$?
[ $rc -eq 0 ] && jq -e '.schema == "rpg-factory.vfx-lint/1" and .status != "FAIL" and (.inputs.recipe.sha256 | length) == 64' >/dev/null <<<"$out" \
  && ok "vfx-lint --json: rpg-factory.vfx-lint/1 of a good recipe (exit 0)" || no "vfx-lint good rc=$rc: $(head -c 300 <<<"$out")"
out=$(python3 -B "$CMD" vfx-lint --json --style "$VP" --recipe "$VL/good.vfxrecipe.json" --stats "$VL/good.stats.json" --golden "$ROOT/tests/fixtures/vfx/golden"); rc=$?
[ $rc -eq 0 ] && jq -e '.inputs.golden | endswith("tests/fixtures/vfx/golden")' >/dev/null <<<"$out" \
  && jq -e '.rows[] | select(.id == "golden-histogram") | .state != "NOT_AVAILABLE"' >/dev/null <<<"$out" \
  && ok "vfx-lint --golden passes anchor directory through and grades golden-histogram" || no "vfx-lint golden rc=$rc: $(head -c 300 <<<"$out")"
python3 -B "$CMD" vfx-lint --style "$VP" --recipe "$VL/good.vfxrecipe.json" --golden >/dev/null 2>"$TMP/err"; rc=$?
[ $rc -eq 2 ] && grep -q "vfx-lint --golden needs a value" "$TMP/err" \
  && ok "vfx-lint --golden missing value is a usage error" || no "vfx-lint missing --golden value rc=$rc: $(head -c 200 "$TMP/err")"
out=$(python3 -B "$CMD" vfx-lint "--style $VP --recipe $VL/good.vfxrecipe.json"); rc=$?
[ $rc -eq 0 ] && grep -qE "^vfx-lint: (PASS|WARN) - [0-9]+ PASS, [0-9]+ WARN, 0 FAIL, [0-9]+ NOT_AVAILABLE" <<<"$out" \
  && ok "vfx-lint (one quoted string): short summary with counts, exit 0" || no "vfx-lint summary rc=$rc: $(head -c 300 <<<"$out")"
out=$(python3 -B "$CMD" vfx-lint --style "$VP" --recipe "$VL/bad-palette.vfxrecipe.json"); rc=$?
[ $rc -eq 1 ] && grep -q "^vfx-lint: FAIL" <<<"$out" && grep -q "^FAIL palette" <<<"$out" \
  && ok "vfx-lint: a FAIL keeps exit 1 and prints the FAIL row" || no "vfx-lint bad recipe rc=$rc: $(head -c 300 <<<"$out")"
python3 -B "$CMD" vfx-lint --style "$VP" --recipe "$TMP/no-such.vfxrecipe.json" >/dev/null 2>"$TMP/err"; rc=$?
[ $rc -eq 3 ] && ok "vfx-lint: a missing recipe keeps vfx_style exit 3" || no "vfx-lint missing recipe rc=$rc: $(head -c 200 "$TMP/err")"
# a relative --style that does not exist from the current directory resolves under the workspace authoring repo
mkdir -p "$A/vfx/styles"; cp "$VP" "$A/vfx/styles/house.json"
out=$(cd "$TMP" && python3 -B "$CMD" vfx-lint --json --style vfx/styles/house.json --recipe "$VL/good.vfxrecipe.json"); rc=$?
[ $rc -eq 0 ] && jq -e '.style.path | test("game-authoring.vfx.styles.house.json$")' >/dev/null <<<"$out" \
  && ok "vfx-lint: a relative --style resolves under the authoring repo" || no "vfx-lint authoring resolve rc=$rc: $(head -c 300 <<<"$out")"
for w in "--out $TMP/lint.json" "--out=$TMP/lint.json" "--o $TMP/lint.json" "--ou=$TMP/lint.json" "--output $TMP/lint.json" "--output=$TMP/lint.json" "--outp $TMP/lint.json" "--write $TMP/lint.json" "--wr=$TMP/lint.json"; do
  python3 -B "$CMD" vfx-lint --style "$VP" --recipe "$VL/good.vfxrecipe.json" $w >/dev/null 2>"$TMP/err"; rc1=$?
  python3 -B "$CMD" vfx-lint "--style $VP --recipe $VL/good.vfxrecipe.json $w" >/dev/null 2>>"$TMP/err"; rc2=$?
  [ $rc1 -eq 2 ] && [ $rc2 -eq 2 ] && [ ! -e "$TMP/lint.json" ] && grep -q "the vfx verbs are read-only" "$TMP/err" \
    && ok "vfx-lint ${w%% *} refused (exit 2, read-only message, nothing written)" || no "vfx-lint $w rc=$rc1/$rc2: $(head -2 "$TMP/err")"
done
total=$((pass + fail)); echo "commands tests: $total run, $pass passed, $fail failed"
[ "$total" -gt 0 ] && [ "$fail" -eq 0 ]
