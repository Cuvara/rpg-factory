#!/usr/bin/env bash
# VFX production planner: eight steps, lifecycle states, evidence binding, owner gates and read-only operation.
# case-map: plan scripts/vfx/vfx_plan.py scripts/vfx/data/* tests/fixtures/vfx/plan/*
set -uo pipefail
. "$(dirname "${BASH_SOURCE[0]}")/../scripts/lib/compat.sh"
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && { pwd -W 2>/dev/null || pwd; })"
TMP="$(mktemp_win)" || exit 1; [ -d "$TMP" ] || exit 1; trap 'rm -rf "$TMP"' EXIT
export TMPDIR="$TMP" RPG_FACTORY_STATE_DIR="$TMP/state" CLAUDE_PLUGIN_ROOT="$ROOT"
export RPG_FACTORY_WORKSPACE=C:/Workspaces/UnityIndie
pass=0; fail=0
ok() { pass=$((pass + 1)); echo "PASS  $1"; }
no() { fail=$((fail + 1)); echo "FAIL  $1"; }
PLAN="$ROOT/scripts/vfx/vfx_plan.py"; STYLE="$ROOT/scripts/vfx/vfx_style.py"; FX="$ROOT/tests/fixtures/vfx"
NONET="$TMP/nonet"; mkdir -p "$NONET"
cat > "$NONET/sitecustomize.py" <<'PY'
import socket, subprocess

def blocked(*args, **kwargs):
    raise RuntimeError("vfx-plan suite: network and subprocess use are blocked")
socket.socket.connect = blocked
socket.socket.connect_ex = blocked
socket.create_connection = blocked
socket.getaddrinfo = blocked
subprocess.Popen.__init__ = blocked
PY
export PYTHONPATH="$NONET"
py() { python3 -B "$@"; }
q() { jq -r "$1" "$TMP/o.json"; }
run() { rm -f "$TMP/o.json" "$TMP/err"; py "$@" > "$TMP/o.json" 2>"$TMP/err"; }
snapshot() {
  py - "$ROOT" "$RPG_FACTORY_STATE_DIR" <<'PY'
import hashlib, os, sys
root, state = sys.argv[1:]
for top in (os.path.join(root, "tests/fixtures/vfx/plan"), os.path.join(root, "scripts/vfx"), state):
    for folder, dirs, files in os.walk(top):
        dirs.sort()
        for name in sorted(files) + [x + "/" for x in dirs]:
            path = os.path.join(folder, name.rstrip("/"))
            digest = hashlib.sha256(open(path, "rb").read()).hexdigest() if os.path.isfile(path) else "dir"
            print(os.path.relpath(path, root).replace(os.sep, "/"), digest)
PY
}
snapshot > "$TMP/before.txt"
probe=$(py -c 'import subprocess; subprocess.run(["git", "--version"])' 2>&1)
[[ "$probe" == *"network and subprocess use are blocked"* ]] && ok "planner subprocess blocker is active" || no "subprocess blocker inactive"

# -- vfx_plan.py
P="$FX/plan"
plan() { rm -f "$TMP/o.json" "$TMP/err"; py "$PLAN" "$@" > "$TMP/o.json" 2>"$TMP/err"; }
steps() { q '[.steps[] | .id + "=" + .state] | join(",")'; }
plan --json --effect fire-bolt --root "$P/done/authoring" --project "$P/done/project"; rc=$?
[ $rc -eq 0 ] && [ "$(q .schema)" = rpg-factory.vfx-plan/1 ] && [ "$(q .status)" = PLAN ] && [ "$(q .effect)" = fire-bolt ] \
  && ok "plan done: exit 0, rpg-factory.vfx-plan/1, PLAN, effect fire-bolt" || no "plan done: rc=$rc status=$(q .status) $(head -c 200 "$TMP/err")"
[ "$(q 'keys_unsorted | join(",")')" = "schema,request,status,effect,context,steps,current_step,missing,lead,next" ] \
  && ok "plan JSON has the rpg-factory.vfx-plan/1 keys in order" || no "plan keys: $(q 'keys_unsorted')"
[ "$(q '[.steps[] | (.n | tostring) + ":" + .id] | join(",")')" = "1:style,2:look-target,3:compose,4:capture,5:critic,6:lint,7:review,8:record" ] \
  && [ "$(q '[.steps[] | select((.title | length) > 5 and (.action | length) > 10 and (.lead | length) > 0 and (.evidence | length) > 0)] | length')" = 8 ] \
  && ok "plan: the eight steps in order, each with title, state, evidence, lead and action" || no "plan steps: $(q '[.steps[] | [.n,.id]]')"
[ "$(steps)" = "style=DONE,look-target=DONE,compose=DONE,capture=DONE,critic=DONE,lint=DONE,review=DONE,record=DONE" ] && [ "$(q .current_step)" = null ] && [ "$(q '.missing | length')" = 0 ] \
  && ok "plan done: every step DONE, no current step, nothing missing" || no "plan done steps: $(steps) current=$(q .current_step)"
[ "$(q '.lead.skill + " " + (.lead.route | join(" "))')" = "vfx --domain vfx" ] && [ "$(q '[.steps[].lead] | join(",")')" = "vfx,vfx,vfx,vfx,vfx,vfx,vfx,vfx" ] \
  && q '.steps[1].action' | grep -q 'rpg-factory:asset-gen' \
  && ok "plan: lead route vfx --domain vfx; look-target led by vfx and names asset-gen" || no "plan lead: $(q .lead) $(q '[.steps[].lead]')"
[ "$(q '.context.style.id + " " + .context.spec.id + " " + .context.asset.id + " " + .context.gen_runs[0].id')" = "VFX-style-001 VFX-spec-001 VFX-asset-001 AGEN-fire-bolt-glow-001" ] \
  && [ "$(q '.context.recipe.path + " " + .context.built_asset.path')" = "Effects/FireBolt/FireBolt.vfxrecipe.json Effects/FireBolt/FireBolt.vfx" ] \
  && ok "plan done: context names the profile, spec, record, gen-run, recipe and built asset" || no "plan context: $(q '.context | tojson' | head -c 300)"
q '.next[0]' | grep -q '^invoke rpg-factory:factory-core and Route with: factory-context.sh --domain vfx$' \
  && ok "plan next: factory-core first with the lead route" || no "plan next: $(q .next)"

plan --json --effect fire-bolt --root "$P/style-only/authoring" --project "$P/style-only/project"; rc=$?
[ $rc -eq 0 ] && [ "$(q .status)" = PLAN ] && [ "$(steps)" = "style=DONE,look-target=TODO,compose=TODO,capture=TODO,critic=TODO,lint=TODO,review=NEEDS_APPROVAL,record=TODO" ] \
  && [ "$(q .current_step)" = look-target ] && ok "plan style-only: style DONE, the rest TODO, current step look-target" \
  || no "plan style-only: rc=$rc $(steps) current=$(q .current_step)"
plan --json --effect fire-bolt --root "$P/empty/authoring" --project "$P/empty/project"; rc=$?
[ $rc -eq 0 ] && [ "$(q .status)" = PLAN ] && [ "$(steps)" = "style=TODO,look-target=TODO,compose=TODO,capture=TODO,critic=TODO,lint=TODO,review=NEEDS_APPROVAL,record=TODO" ] \
  && [ "$(q .current_step)" = style ] && ok "plan empty: every step TODO, current step style" \
  || no "plan empty: rc=$rc $(steps) current=$(q .current_step)"
plan --effect fire-bolt --root "$P/style-only/authoring" --project "$P/style-only/project"; rc=$?
[ $rc -eq 0 ] && grep -q '^\*\*Status: PLAN\*\* - effect `fire-bolt`$' "$TMP/o.json" \
  && [ "$(grep -cE '^[1-8]\. \*\*' "$TMP/o.json")" = 8 ] && grep -q 'Reference board and texture sources approved\*\* - TODO' "$TMP/o.json" \
  && ok "plan Markdown: status line and the eight numbered steps" || no "plan Markdown: rc=$rc $(head -c 300 "$TMP/o.json")"

plan --json "$(cat "$P/not-vfx/request.txt")"; rc=$?
[ $rc -eq 0 ] && [ "$(q .status)" = NOT_VFX ] && [ "$(q '.steps | length')" = 0 ] && [ "$(q .lead)" = null ] \
  && ok "plan NOT_VFX: a Nakama request has no VFX signal (exit 0, no steps, no lead)" || no "plan NOT_VFX: rc=$rc status=$(q .status)"
for req in "shadow strike cooldown" "reduce the shadow strike cooldown" "increase the fire bolt damage by 10%"; do
  plan --json "$req"; rc=$?
  [ $rc -eq 0 ] && [ "$(q .status)" = NOT_VFX ] && [ "$(q '.steps | length')" = 0 ] && [ "$(q .lead)" = null ] \
    && ok "plan NOT_VFX: gameplay wording '$req' has no VFX signal" || no "plan NOT_VFX '$req': rc=$rc status=$(q .status)"
done
plan --json "make a shadow strike" --root "$P/empty/authoring" --project "$P/empty/project"; rc=$?
[ $rc -eq 3 ] && [ "$(q .status)" = NEEDS_CONTEXT ] \
  && ok "plan: positive control 'make a shadow strike' still plans as VFX (the gameplay lookahead does not hide the visual noun)" \
  || no "plan positive control: rc=$rc status=$(q .status)"
plan --json --effect fire-bolt --root "$P/empty/authoring" --project "$P/empty/project"; rc=$?
[ $rc -eq 0 ] && [ "$(q '[.steps[] | select(.id == "compose" or .id == "capture") | select(.action | contains("rpg-factory:unity-package"))] | length')" = 2 ] \
  && [ "$(q '[.steps[] | select(.id != "compose" and .id != "capture") | select(.action | contains("unity-package"))] | length')" = 0 ] \
  && ok "plan steps: only compose and capture name the unity-package leg for the com.cuvara.vfx package" \
  || no "plan unity-package leg: rc=$rc $(q '[.steps[] | .id + ":" + (.action | contains("unity-package") | tostring)] | join(",")')"
for req in "make a fire burst" "create a burst of lightning for the staff" "add a frost nova"; do
  plan --json "$req" --root "$P/empty/authoring" --project "$P/empty/project"; rc=$?
  [ $rc -eq 3 ] && [ "$(q .status)" = NEEDS_CONTEXT ] && [ "$(q .lead)" != null ] \
    && ok "plan: '$req' is a VFX request (NEEDS_CONTEXT for the effect id, not NOT_VFX)" || no "plan '$req': rc=$rc status=$(q .status)"
done
plan --json "add a fire effect to the fireball spell" --root "$P/empty/authoring" --project "$P/empty/project"; rc=$?
[ $rc -eq 3 ] && [ "$(q .status)" = NEEDS_CONTEXT ] && [ "$(q '[.missing[].item] | join(",")')" = effect-id ] \
  && q '.next[0]' | grep -q '^ask the user for exactly: effect-id' \
  && ok "plan NEEDS_CONTEXT: a VFX request without an effect id (exit 3, missing effect-id, ask for exactly it)" \
  || no "plan NEEDS_CONTEXT effect-id: rc=$rc status=$(q .status) missing=$(q '[.missing[].item]')"
plan --json --effect fire-bolt --root "$P/empty/authoring"; rc=$?
[ $rc -eq 3 ] && [ "$(q .status)" = NEEDS_CONTEXT ] && [ "$(q '[.missing[].item] | join(",")')" = project ] \
  && ok "plan NEEDS_CONTEXT: no --project is never guessed (missing project)" || no "plan no project: rc=$rc missing=$(q '[.missing[].item]')"
# Without --project the recipe and capture steps have no input to grade: NOT_AVAILABLE, the authoring steps graded.
plan --json --effect fire-bolt --root "$P/done/authoring"; rc=$?
[ $rc -eq 3 ] && [ "$(steps)" = "style=DONE,look-target=DONE,compose=NOT_AVAILABLE,capture=NOT_AVAILABLE,critic=NOT_AVAILABLE,lint=NOT_AVAILABLE,review=DONE,record=DONE" ] \
  && [ "$(q .current_step)" = compose ] && [ "$(q '.steps[2].evidence[0]')" = "no project" ] \
  && ok "plan: without --project the recipe and capture steps are NOT_AVAILABLE, the authoring steps still graded" \
  || no "plan NOT_AVAILABLE: rc=$rc $(steps) $(q '.steps[2].evidence')"
plan --json --effect fire-bolt --root "$TMP/no-such-root" --project "$TMP/no-such-project"; rc=$?
[ $rc -eq 3 ] && [ "$(q '[.missing[].item] | join(",")')" = "authoring-root,project" ] \
  && ok "plan NEEDS_CONTEXT: a --root and --project that are not directories" || no "plan bad dirs: rc=$rc missing=$(q '[.missing[].item]')"
plan --json --effect fire-bolt --root "$P/done/authoring" --project "$P/done/project" --style "$TMP/missing-style.md"; rc=$?
[ $rc -eq 3 ] && [ "$(q '[.missing[].item] | join(",")')" = style-profile ] \
  && ok "plan NEEDS_CONTEXT: a --style that cannot be read (missing style-profile)" || no "plan bad style: rc=$rc missing=$(q '[.missing[].item]')"

for args in "" "--json" "--effect" "--json --bogus x fire effect"; do
  plan $args; rc=$?
  [ $rc -eq 2 ] && [ ! -s "$TMP/o.json" ] && ok "plan usage exit 2: '${args:-no arguments}'" || no "plan usage '${args}': rc=$rc $(head -c 200 "$TMP/err")"
done

# Step states beyond DONE and TODO, on a copy of the done fixture (the fixture itself stays untouched).
W="$TMP/work"; mkdir -p "$W"; cp -R "$P/done" "$W/done"
wplan() { plan --json --effect fire-bolt --root "$W/done/authoring" --project "$W/done/project"; }
REC="$W/done/project/Effects/FireBolt/FireBolt.vfxrecipe.json"; cp "$REC" "$TMP/recipe.bak"
printf ' ' >> "$REC"; wplan; rc=$?
[ $rc -eq 0 ] && [ "$(q '.steps[3].state')" = STALE ] && [ "$(q .current_step)" = capture ] \
  && ok "plan: a recipe edited after its capture makes the capture step STALE" || no "plan stale capture: rc=$rc $(steps)"
cp "$TMP/recipe.bak" "$REC"; mv "$W/done/project/Effects/FireBolt/FireBolt.vfx" "$TMP/FireBolt.vfx.bak"; wplan; rc=$?
[ $rc -eq 0 ] && [ "$(q '.steps[2].state')" = IN_PROGRESS ] && [ "$(q .current_step)" = compose ] \
  && ok "plan: a recipe without its built .vfx makes the recipe step IN_PROGRESS" || no "plan unbuilt recipe: rc=$rc $(steps)"
mv "$TMP/FireBolt.vfx.bak" "$W/done/project/Effects/FireBolt/FireBolt.vfx"
CAP="$W/done/project/Captures/FireBolt/seed-1234-gameplay-dusk"
# The canned fixture records completed perf/golden rows and both current input digests.
plan --json --effect fire-bolt --root "$P/done/authoring" --project "$P/done/project"
[ "$(q '.context.lint.recipe_sha256')" = "$(q '.context.recipe.sha256')" ] \
  && [ "$(q '.context.lint.stats_hash')" = "$(q '.context.capture.sha256')" ] \
  && ok "plan fixture: lint binds both current input hashes" || no "fixture lint input binding"
# A lint result vfx_style.py prints on the work copy, saved next to the capture, binds the lint step to the recipe.
run "$STYLE" lint --style "$W/done/authoring/vfx/style/vfx-style.md" --recipe "$REC" --stats "$CAP/stats.json"
cp "$TMP/o.json" "$CAP/vfx-lint.json"; cp "$TMP/o.json" "$TMP/bound-lint.json"; wplan; rc=$?
[ $rc -eq 0 ] && [ "$(q '.steps[5].state')" = IN_PROGRESS ] && [ "$(q '.context.lint.recipe_sha256')" = "$(q '.context.recipe.sha256')" ] \
  && [ "$(q '.context.lint.recipe_sha256 | length')" = 64 ] && q '.steps[5].evidence[-1]' | grep -q 'completed rows:.*budget-gpu-ms' \
  && ok "plan: a vfx_style.py lint result is bound to its recipe (inputs.recipe.sha256) and missing perf/golden keeps lint IN_PROGRESS" \
  || no "plan lint bound: rc=$rc $(steps) lint=$(q .context.lint) recipe=$(q .context.recipe.sha256)"
# The same lint result bound to another recipe (its inputs.recipe.sha256 differs) makes the lint step STALE.
jq '.inputs.recipe.sha256 = "0000000000000000000000000000000000000000000000000000000000000000"' "$TMP/bound-lint.json" > "$CAP/vfx-lint.json"
wplan; rc=$?
[ $rc -eq 0 ] && [ "$(q '.steps[5].state')" = STALE ] && [ "$(q .current_step)" = lint ] \
  && q '.steps[5].evidence[-1]' | grep -q 'bound to recipe sha256 000000000000, not the current recipe' \
  && ok "plan: a lint result whose recipe hash differs makes the lint step STALE" || no "plan lint other recipe: rc=$rc $(steps) $(q '.steps[5].evidence')"
# A lint result that names no recipe SHA-256 (inputs.recipe a bare path) is not bound: IN_PROGRESS, lint again.
jq '.inputs.recipe = .inputs.recipe.path' "$TMP/bound-lint.json" > "$CAP/vfx-lint.json"
wplan; rc=$?
[ $rc -eq 0 ] && [ "$(q '.steps[5].state')" = IN_PROGRESS ] && [ "$(q '.context.lint.recipe_sha256')" = null ] \
  && q '.steps[5].evidence[-1]' | grep -q 'names no recipe SHA-256' \
  && ok "plan: a lint result without inputs.recipe.sha256 is not bound (lint step IN_PROGRESS)" || no "plan lint unbound: rc=$rc $(steps) $(q '.steps[5].evidence')"
# A bound lint result with a FAIL row (alive.peak above every platform budget) makes the lint step FAIL.
jq '.alive.peak = 100000' "$CAP/stats.json" > "$TMP/stats-alive.json"
run "$STYLE" lint --style "$W/done/authoring/vfx/style/vfx-style.md" --recipe "$REC" --stats "$TMP/stats-alive.json"
cp "$TMP/o.json" "$CAP/vfx-lint.json"; wplan; rc=$?
[ $rc -eq 0 ] && [ "$(q '.steps[5].state')" = FAIL ] && [ "$(q .current_step)" = lint ] && [ "$(q '.context.lint.fail')" = 1 ] \
  && q '.steps[5].evidence[-1]' | grep -q 'budget-alive' \
  && ok "plan: a vfx_style.py lint result with a FAIL row makes the lint step FAIL" || no "plan lint FAIL: rc=$rc $(steps) lint=$(q .context.lint)"
rm -f "$CAP/vfx-lint.json"; wplan; rc=$?
[ $rc -eq 0 ] && [ "$(q '.steps[5].state')" = IN_PROGRESS ] && ok "plan: a capture without a lint result is IN_PROGRESS" \
  || no "plan no lint: rc=$rc $(steps)"
cp "$P/done/project/Captures/FireBolt/seed-1234-gameplay-dusk/vfx-lint.json" "$CAP/vfx-lint.json"
STY="$W/done/authoring/vfx/style/vfx-style.md"
python3 -B - "$STY" <<'PY'
import sys
p = sys.argv[1]; t = open(p, encoding="utf-8").read()
open(p, "w", encoding="utf-8", newline="").write(t.replace('"status": "approved"', '"status": "in-review"', 1))
PY
wplan; rc=$?
[ $rc -eq 0 ] && [ "$(q '.steps[0].state')" = IN_PROGRESS ] && [ "$(q .current_step)" = style ] \
  && ok "plan: a style profile in review is IN_PROGRESS and the current step" || no "plan style in review: rc=$rc $(steps)"
cp "$P/done/authoring/vfx/style/vfx-style.md" "$STY"
printf '\n' >> "$STY"; wplan; rc=$?
[ $rc -eq 0 ] && [ "$(q '.steps[0].state')" = STALE ] \
  && ok "plan: a binding profile changed after its approval is STALE" || no "plan stale approval: rc=$rc $(steps)"
cp "$P/done/authoring/vfx/style/vfx-style.md" "$STY"
# A rejected gen-run blocks the textures step (status before any approval record is read).
GEN="$W/done/authoring/assetgen/runs/fire-bolt-glow-001/run.md"; cp "$GEN" "$TMP/run.md.bak"
python3 -B - "$GEN" <<'PY'
import sys
p = sys.argv[1]; t = open(p, encoding="utf-8").read()
open(p, "w", encoding="utf-8", newline="").write(t.replace('"status": "approved"', '"status": "rejected"', 1))
PY
wplan; rc=$?
[ $rc -eq 0 ] && [ "$(steps)" = "style=DONE,look-target=BLOCKED,compose=DONE,capture=DONE,critic=DONE,lint=DONE,review=DONE,record=DONE" ] \
  && [ "$(q .current_step)" = look-target ] && [ "$(q '.context.gen_runs[0].state')" = BLOCKED ] \
  && q '.steps[1].evidence | join(" ")' | grep -q 'AGEN-fire-bolt-glow-001 is rejected' \
  && ok "plan: a rejected gen-run makes the textures step BLOCKED and the current step" \
  || no "plan blocked gen-run: rc=$rc $(steps) $(q '.steps[1].evidence')"
cp "$TMP/run.md.bak" "$GEN"
rm -rf "$W/done/authoring/approvals/VFX-style-001" "$W/done/authoring/approvals/AGEN-fire-bolt-glow-001"; wplan; rc=$?
[ $rc -eq 0 ] && [ "$(steps)" = "style=NEEDS_APPROVAL,look-target=NEEDS_APPROVAL,compose=DONE,capture=DONE,critic=DONE,lint=DONE,review=DONE,record=DONE" ] \
  && [ "$(q .current_step)" = style ] && q '.steps[0].evidence[0]' | grep -q 'no approval record' \
  && ok "plan: an approved profile and gen-run without approval records are NEEDS_APPROVAL" || no "plan needs approval: rc=$rc $(steps)"

# -- eight-step regressions, each on an independent copy
reset_work() { rm -rf "$W/done"; cp -R "$P/done" "$W/done"; }
patch_json() { jq "$1" "$2" > "$TMP/patched.json" && cp "$TMP/patched.json" "$2"; }
CRIT="$CAP/critique.json"
LINT="$CAP/vfx-lint.json"
REF="$W/done/authoring/vfx/references/fire-bolt-contact-fixture/ref.json"
REVIEW="$W/done/authoring/approvals/VFX-asset-001/visual-review.json"

reset_work
patch_json '.grader_session = .builder_session' "$CRIT"; wplan; rc=$?
[ $rc -eq 0 ] && [ "$(q '.steps[4].state')" = FAIL ] && [ "$(q .current_step)" = critic ] \
  && q '.steps[4].evidence | join(" ")' | grep -q "grader_session='builder-fixture', builder_session='builder-fixture'" \
  && ok "critic: grader_session equal to builder_session FAILs, never DONE, with both identities" \
  || no "critic self-grade: rc=$rc $(steps)"

reset_work
patch_json '.stats_hash = ("0" * 64)' "$CRIT"; wplan; rc=$?
[ $rc -eq 0 ] && [ "$(q '.steps[4].state')" = STALE ] \
  && ok "critic: another capture stats_hash is STALE" || no "critic stale: rc=$rc $(steps)"

reset_work
patch_json '.rows[0].grade = "FAIL"' "$CRIT"
# Rebind the delivery's critique digest after intentional edits, so row grading is what this case exercises.
refresh_critique_citation() {
  py - "$W/done/authoring/vfx/assets/fire-bolt.md" "$CRIT" <<'PY'
import hashlib, json, pathlib, re, sys
path, critique = map(pathlib.Path, sys.argv[1:])
obj = json.loads(re.search(r'---json\s*\n(.*?)\n---', path.read_text(), re.S).group(1))
obj['spec']['critique']['sha256'] = hashlib.sha256(critique.read_bytes()).hexdigest()
path.write_text('---json\n' + json.dumps(obj) + '\n---\n')
PY
}
refresh_critique_citation; wplan; rc=$?
[ $rc -eq 0 ] && [ "$(q '.steps[4].state')" = FAIL ] \
  && q '.steps[4].evidence | join(" ")' | grep -q 'critique FAIL rows: A1' \
  && ok "critic: a bound record with a FAIL row FAILs the step" || no "critic FAIL row: rc=$rc $(steps)"
reset_work
patch_json '.grader_model = "Codex fixture" | .independence = "SAME_MODEL"' "$CRIT"
refresh_critique_citation; wplan; rc=$?
[ $rc -eq 0 ] && [ "$(q '.steps[4].state')" = DONE ] && [ "$(q '.context.critique.independence')" = SAME_MODEL ] \
  && q '.steps[4].evidence | join(" ")' | grep -q 'grader_model=Codex fixture.*independence=SAME_MODEL' \
  && ok "critic: grader_model and independence are reported as evidence (SAME_MODEL fallback is DONE)" \
  || no "critic model evidence: rc=$rc $(steps)"
# The critic step is DONE only with the critic metadata: a legacy record without it, or an invalid value, stays open.
for patch in 'del(.grader_model)' 'del(.independence)' '.grader_model = "  "' '.grader_model = 42' \
             '.independence = "OTHER_MODEL"' '.independence = null' 'del(.grader_model, .independence)'; do
  reset_work
  patch_json "$patch" "$CRIT"
  refresh_critique_citation; wplan; rc=$?
  [ $rc -eq 0 ] && [ "$(q '.steps[4].state')" = IN_PROGRESS ] && [ "$(q .current_step)" = critic ] \
    && q '.steps[4].evidence | join(" ")' | grep -q 'critique missing critic metadata' \
    && ok "critic: $patch keeps the critic step IN_PROGRESS (metadata named)" \
    || no "critic metadata $patch: rc=$rc $(steps) $(q '.steps[4].evidence')"
done
# The planner applies the vfx-critique check's identity rule (scripts/checks/domains/vfx.py): sessions compare without
# surrounding whitespace, so a padded builder session is still the builder and never DONE.
for patch in '.grader_session = "  " + .builder_session + " "' '.grader_session = .builder_session + "\t\n"' \
             '.builder_session = " " + .builder_session + "  " | .grader_session = "builder-fixture"'; do
  reset_work
  patch_json "$patch" "$CRIT"
  refresh_critique_citation; wplan; rc=$?
  [ $rc -eq 0 ] && [ "$(q '.steps[4].state')" = FAIL ] && [ "$(q .current_step)" = critic ] \
    && q '.steps[4].evidence | join(" ")' \
       | grep -qF "grader_session equals builder_session ('builder-fixture' after stripping whitespace)" \
    && ok "critic: $patch is the builder after stripping whitespace and FAILs, never DONE" \
    || no "critic padded self-grade $patch: rc=$rc $(steps) $(q '.steps[4].evidence')"
done
# Control: padding alone never fails a distinct critic session.
reset_work
patch_json '.grader_session = " " + .grader_session + "\t"' "$CRIT"
refresh_critique_citation; wplan; rc=$?
[ $rc -eq 0 ] && [ "$(q '.steps[4].state')" = DONE ] \
  && ok "critic: a padded but distinct grader_session stays DONE" \
  || no "critic padded distinct: rc=$rc $(steps) $(q '.steps[4].evidence')"
# A session identity that is not a non-empty string is never DONE, even when both values are equal.
for patch in '.grader_session = 42' '.builder_session = ["builder-fixture"]' '.grader_session = null' \
             'del(.builder_session)' '.builder_session = "   "' '.grader_session = 7 | .builder_session = 7'; do
  reset_work
  patch_json "$patch" "$CRIT"
  refresh_critique_citation; wplan; rc=$?
  [ $rc -eq 0 ] && [ "$(q '.steps[4].state')" = IN_PROGRESS ] && [ "$(q .current_step)" = critic ] \
    && q '.steps[4].evidence | join(" ")' | grep -q 'both critic session identities are required' \
    && ok "critic: $patch keeps the critic step IN_PROGRESS (session identity named)" \
    || no "critic session identity $patch: rc=$rc $(steps) $(q '.steps[4].evidence')"
done

reset_work
patch_json '.status = "draft"' "$REF"; wplan; rc=$?
[ $rc -eq 0 ] && [ "$(q '.steps[1].state')" = NEEDS_APPROVAL ] && [ "$(q .current_step)" = look-target ] \
  && q '.steps[1].action' | grep -q "explicit yes in chat" \
  && ok "look-target: complete board with one draft ref needs the combined owner approval" \
  || no "look-target draft: rc=$rc $(steps)"

reset_work
patch_json '.phase = "spread"' "$REF"; wplan; rc=$?
[ $rc -eq 0 ] && [ "$(q '.steps[1].state')" = IN_PROGRESS ] \
  && q '.steps[1].evidence | join(" ")' | grep -q 'missing phases: contact' \
  && ok "look-target: a missing contact phase is IN_PROGRESS and named" || no "look-target missing phase: rc=$rc $(steps)"

reset_work
rm -f "$W/done/project/Effects/FireBolt/FireBolt.vfxeffect.json"; wplan; rc=$?
[ $rc -eq 0 ] && [ "$(q '.steps[2].state')" = IN_PROGRESS ] && [ "$(q .current_step)" = compose ] \
  && q '.steps[2].evidence | join(" ")' | grep -q 'compose from the module library' \
  && ok "compose: a built recipe without its effect composition is IN_PROGRESS" || no "compose raw recipe: rc=$rc $(steps)"

reset_work
wplan; rc=$?
[ $rc -eq 0 ] && [ "$(q '.context.capture.schema')" = cuvara.vfx-capture/1 ] \
  && [ "$(q '.context.capture.quality_tiers | keys | join(",")')" = High,Low,Medium ] \
  && ok "capture: v1 identity retains the capture-v2 measurements per tier" || no "capture per tier: rc=$rc $(steps)"

reset_work
patch_json '.rows |= map(select(.id != "budget-gpu-ms" and .id != "budget-overdraw" and .id != "tier-parity"))' "$LINT"
wplan; rc=$?
[ $rc -eq 0 ] && [ "$(q '.steps[5].state')" = IN_PROGRESS ] \
  && q '.steps[5].evidence | join(" ")' | grep -q 'budget-gpu-ms, budget-overdraw, tier-parity' \
  && ok "lint: missing perf rows are IN_PROGRESS and named" || no "lint missing perf: rc=$rc $(steps)"

reset_work
patch_json '.rows |= map(select(.id != "golden-histogram"))' "$LINT"; wplan; rc=$?
[ $rc -eq 0 ] && [ "$(q '.steps[5].state')" = IN_PROGRESS ] \
  && q '.steps[5].evidence | join(" ")' | grep -q 'golden-histogram' \
  && ok "lint: missing golden-histogram is IN_PROGRESS" || no "lint missing golden: rc=$rc $(steps)"

reset_work
patch_json '.inputs.stats.sha256 = ("0" * 64)' "$LINT"; wplan; rc=$?
[ $rc -eq 0 ] && [ "$(q '.steps[5].state')" = STALE ] \
  && ok "lint: report of another capture is STALE" || no "lint stale capture: rc=$rc $(steps)"

# A capture overwritten at the same path after lint ran: the digest recorded at lint time no longer matches.
reset_work
printf '\n' >> "$CAP/stats.json"; wplan; rc=$?
[ $rc -eq 0 ] && [ "$(q '.steps[3].state')" = DONE ] && [ "$(q '.steps[5].state')" = STALE ] \
  && [ "$(q '.context.lint.stats_hash')" != "$(q '.context.capture.sha256')" ] \
  && ok "lint: stats.json overwritten at the same path after lint is STALE, never DONE" \
  || no "lint overwritten capture: rc=$rc $(steps) lint=$(q .context.lint)"

# A legacy path-only stats input is never hashed at plan time: no digest from lint time, so not bound.
for patch in '.inputs.stats = .inputs.stats.path' '.inputs.stats = {path: .inputs.stats.path}' \
             '.inputs.stats.sha256 = "not-a-digest"'; do
  reset_work
  patch_json "$patch" "$LINT"; wplan; rc=$?
  [ $rc -eq 0 ] && [ "$(q '.steps[5].state')" = IN_PROGRESS ] && [ "$(q '.context.lint.stats_hash')" = null ] \
    && q '.steps[5].evidence | join(" ")' | grep -q 'records no capture digest' \
    && ok "lint: $patch leaves the lint step IN_PROGRESS (no invented digest)" \
    || no "lint path-only $patch: rc=$rc $(steps) lint=$(q .context.lint)"
done
# The same legacy report after the capture is overwritten at the same path: still never DONE.
reset_work
patch_json '.inputs.stats = .inputs.stats.path' "$LINT"; printf '\n' >> "$CAP/stats.json"; wplan; rc=$?
[ $rc -eq 0 ] && [ "$(q '.steps[5].state')" != DONE ] && [ "$(q '.context.lint.stats_hash')" = null ] \
  && ok "lint: a path-only report with stats.json overwritten after lint is not DONE" \
  || no "lint path-only overwritten: rc=$rc $(steps) lint=$(q .context.lint)"

# A real vfx_style.py lint result completes the lint step: a profile with perf budgets and a golden threshold, a
# capture with gpu_platform and a luminance histogram, and --golden on a fixture anchor give every required row.
reset_work
py - "$W/done/authoring/vfx/style/vfx-style.md" "$TMP/perf-style.md" "$CAP/stats.json" <<'PY'
import json, re, sys
src, dst, stats = sys.argv[1:]
text = open(src, encoding="utf-8").read(); m = re.match(r"---json\s*\n(.*?)\n---", text, re.S); obj = json.loads(m.group(1))
obj["spec"]["perf_budgets"] = {"desktop": {q: {"max_gpu_ms_p95": 1.0, "max_overdraw_p99": 8.0} for q in ("High", "Medium", "Low")}}
obj["spec"]["golden"] = {"max_histogram_distance": 0.5}
open(dst, "w", encoding="utf-8", newline="\n").write("---json\n" + json.dumps(obj, indent=1) + "\n---\n" + text[m.end():])
cap = json.load(open(stats, encoding="utf-8")); cap["gpu_platform"] = "desktop"; cap["luminance"] = {"histogram": [60, 15, 10, 6, 4, 3, 1, 1]}
open(stats, "w", encoding="utf-8", newline="\n").write(json.dumps(cap, indent=1))
PY
run "$STYLE" lint --style "$TMP/perf-style.md" --recipe "$REC" --stats "$CAP/stats.json" --golden "$FX/golden/ember-burst"; rc=$?
cp "$TMP/o.json" "$LINT"
LINT_STATS_SHA="$(jq -r .inputs.stats.sha256 "$LINT")"
wplan; rc2=$?
[ $rc -eq 0 ] && [ $rc2 -eq 0 ] && [ "$(q '.steps[5].state')" = DONE ] && [ "$(q '.context.lint.stats_hash')" = "$LINT_STATS_SHA" ] \
  && [ "$LINT_STATS_SHA" = "$(q '.context.capture.sha256')" ] && [ "$(q '.context.lint.recipe_sha256')" = "$(q '.context.recipe.sha256')" ] \
  && q '.steps[5].evidence[-1]' | grep -q 'lint bound to recipe sha256 .* and current capture' \
  && ok "lint: a real vfx_style.py lint result (inputs.stats {path, sha256}, every required row) completes the lint step" \
  || no "lint real result DONE: rc=$rc/$rc2 $(steps) lint=$(q .context.lint) $(q '.steps[5].evidence')"
# The same real lint result after stats.json is overwritten at its path: the recorded digest no longer matches.
printf '\n' >> "$CAP/stats.json"; wplan; rc=$?
[ $rc -eq 0 ] && [ "$(q '.steps[5].state')" = STALE ] && [ "$(q '.context.lint.stats_hash')" = "$LINT_STATS_SHA" ] \
  && ok "lint: the real lint result goes STALE when stats.json changes after it ran" \
  || no "lint real result overwritten: rc=$rc $(steps) lint=$(q .context.lint)"

reset_work
rm -f "$REVIEW"; wplan; rc=$?
[ $rc -eq 0 ] && [ "$(q '.steps[6].state')" = NEEDS_APPROVAL ] && [ "$(q .current_step)" = review ] \
  && ok "review: no person's approval is NEEDS_APPROVAL" || no "review missing approval: rc=$rc $(steps)"
reset_work
patch_json '.gate = "other-gate"' "$REVIEW"; wplan; rc=$?
[ $rc -eq 0 ] && [ "$(q '.steps[6].state')" = NEEDS_APPROVAL ] \
  && ok "review: another human gate cannot satisfy vfx-visual-review" || no "review wrong gate: rc=$rc $(steps)"
reset_work
patch_json '.rev = ("0" * 40)' "$REVIEW"; wplan; rc=$?
[ $rc -eq 0 ] && [ "$(q '.steps[6].state')" = NEEDS_APPROVAL ] \
  && ok "review: approval of an older asset revision needs a new owner decision" || no "review stale: rc=$rc $(steps)"
reset_work
patch_json 'del(.by)' "$REVIEW"; wplan; rc=$?
[ $rc -eq 0 ] && [ "$(q '.steps[6].state')" = NEEDS_APPROVAL ] \
  && ok "review: approval without a named person cannot be DONE" || no "review no person: rc=$rc $(steps)"

# Explicit board citations take precedence over unrelated refs collected for the effect; procedural maps
# use the same provenance fields as vfx-asset-textures and never need an AI gen-run.
reset_work
py - "$W/done" <<'PY'
import hashlib, json, pathlib, re, sys
base = pathlib.Path(sys.argv[1]); path = base / 'authoring/vfx/specs/fire-bolt.md'
obj = json.loads(re.search(r'---json\s*\n(.*?)\n---', path.read_text(), re.S).group(1))
obj['sources'] = []
obj['spec']['reference_ids'] = ['fire-bolt-contact-fixture']
texture = base / 'project/Effects/FireBolt/noise.png'
texture.write_bytes(b'synthetic procedural data-map fixture')
digest = hashlib.sha256(texture.read_bytes()).hexdigest()
texture.with_suffix('.provenance.json').write_text(json.dumps({'generator': 'fixture', 'version': '1', 'params': {}, 'sha256': digest}))
obj['spec']['textures'] = [{'source': 'procedural', 'path': 'Effects/FireBolt/noise.png', 'sha256': digest, 'provenance': 'Effects/FireBolt/noise.provenance.json'}]
path.write_text('---json\n' + json.dumps(obj) + '\n---\n')
asset = base / 'authoring/vfx/assets/fire-bolt.md'
record = json.loads(re.search(r'---json\s*\n(.*?)\n---', asset.read_text(), re.S).group(1))
record['sources'] = ['VFX-spec-001']
asset.write_text('---json\n' + json.dumps(record) + '\n---\n')
PY
wplan; rc=$?
[ $rc -eq 0 ] && [ "$(q '.steps[1].state')" = IN_PROGRESS ] && [ "$(q '.context.references | length')" = 1 ] \
  && [ "$(q '.context.gen_runs | length')" = 0 ] \
  && q '.steps[1].evidence | join(" ")' | grep -q 'procedural texture and provenance bind' \
  && ok "look-target: explicit board restricts phases; procedural data-map provenance replaces gen-runs" \
  || no "look-target explicit/procedural: rc=$rc $(steps)"

# -- texture source ladder: the spec's 'Textures to make' table resolved through scripts/vfx/data/texture-sources.json
# spec_table <status or ""> <Markdown table lines>: rewrite the work spec's body with a '## Textures to make' table.
spec_table() {
  py - "$W/done/authoring/vfx/specs/fire-bolt.md" "$1" "$2" <<'PY'
import json, re, sys
path, status, table = sys.argv[1:]
text = open(path, encoding='utf-8').read()
obj = json.loads(re.search(r'---json\s*\n(.*?)\n---', text, re.S).group(1))
if status:
    obj['status'] = status
open(path, 'w', encoding='utf-8').write('---json\n' + json.dumps(obj, indent=1) + '\n---\n\n## Textures to make\n\n' + table + '\n')
PY
}
HEAD='| Texture id | Kind | Source | Generator | Reason |
|---|---|---|---|---|'
rows() { q '[.context.texture_rows[] | .id + "=" + .state] | join(",")'; }
row() { q ".context.texture_rows[] | select(.id == \"$1\") | $2"; }
evid() { q '.steps[1].evidence | join("\n")'; }

reset_work
spec_table approved "$HEAD
| tex.noise | noise | | Textures/Noise.texspec.json | |
| tex.edge | ring | procedural | | |
| tex.sixway | sixway | | | |"; wplan; rc=$?
[ $rc -eq 0 ] && [ "$(q '.steps[1].state')" = TODO ] && [ "$(q '.context.texture_rows | length')" = 3 ] \
  && [ "$(rows)" = "tex.noise=TODO,tex.edge=TODO,tex.sixway=TODO" ] \
  && [ "$(row tex.noise .source)/$(row tex.noise .class)" = procedural/data ] \
  && [ "$(row tex.noise .command)" = "python Tools~/texgen/texgen.py build Textures/Noise.texspec.json (run in UnityVFX)" ] \
  && [ "$(row tex.edge .generator)" = texgen ] && [ "$(row tex.sixway .generator)" = editor-procedural:sixway ] \
  && [ "$(q '[.context.texture_rows[] | select(.state == "NEEDS_APPROVAL")] | length')" = 0 ] \
  && evid | grep -q 'texture tex.noise: kind noise (data), source procedural, make with: python Tools~/texgen/texgen.py build Textures/Noise.texspec.json' \
  && ok "textures: data and shape rows resolve to their texgen command or editor generator; unmade procedural rows hold the step at TODO and never need approval" \
  || no "textures procedural rows: rc=$rc $(steps) $(rows) $(q '.steps[1].evidence')"

# The printed editor command is the real vfxcli verb: 'procedural' with the verb's JSON arguments, and the verb's own kind
# name (UnityVFX Editor/Verbs/ProceduralVerb.cs: kind rocks|cracks|sixway|rings|distortion; the table's 'crack' is 'cracks').
[ "$(row tex.sixway .command)" = "python Tools~/vfxcli.py procedural --json '{\"kind\": \"sixway\"}' (editor-procedural:sixway, run in UnityVFX)" ] \
  && ok "textures: a default editor generator prints the real vfxcli procedural command (--json with the verb's kind)" \
  || no "textures editor command (default): $(row tex.sixway .command)"
reset_work
spec_table approved "$HEAD
| tex.crack | crack | procedural | editor-procedural:crack | |
| tex.dist | distortion | procedural | editor-procedural:distortion | |"; wplan; rc=$?
[ $rc -eq 0 ] \
  && [ "$(row tex.crack .command)" = "python Tools~/vfxcli.py procedural --json '{\"kind\": \"cracks\"}' (editor-procedural:crack, run in UnityVFX)" ] \
  && [ "$(row tex.dist .command)" = "python Tools~/vfxcli.py procedural --json '{\"kind\": \"distortion\"}' (editor-procedural:distortion, run in UnityVFX)" ] \
  && ok "textures: a named editor generator prints the verb's kind name (crack is cracks)" \
  || no "textures editor command (named): rc=$rc $(row tex.crack .command) $(row tex.dist .command)"
reset_work
spec_table approved "$HEAD
| tex.n | noise | procedural | editor-procedural:noise | |"; wplan; rc=$?
[ $rc -eq 0 ] && [ "$(q '.steps[1].state')" = FAIL ] && evid | grep -q 'the procedural verb has no generator for kind noise (kinds with one: distortion, sixway, crack)' \
  && ok "textures: editor-procedural:<kind> for a kind the procedural verb does not generate is FAIL" \
  || no "textures editor kind without verb: rc=$rc $(steps) $(q '.steps[1].evidence')"

reset_work
spec_table approved "$HEAD
| tex.noise | noise | gen-run | vfx-sprite | |"; wplan; rc=$?
[ $rc -eq 0 ] && [ "$(q '.steps[1].state')" = FAIL ] && [ "$(row tex.noise .state)" = FAIL ] \
  && evid | grep -q 'source gen-run is not allowed for noise (class data: allowed procedural); a data map is never made by a gen-run' \
  && ok "textures: a data kind with source gen-run is FAIL" || no "textures data gen-run: rc=$rc $(steps) $(q '.steps[1].evidence')"

reset_work
spec_table draft "$HEAD
| tex.x | plasma-swirl | procedural | | |"; wplan; rc=$?
[ $rc -eq 0 ] && [ "$(q '.steps[1].state')" = FAIL ] && evid | grep -q "unknown kind 'plasma-swirl'" \
  && ok "textures: an unknown kind is FAIL even in a draft spec" || no "textures unknown kind: rc=$rc $(steps) $(q '.steps[1].evidence')"

reset_work
spec_table approved "$HEAD
| tex.n | noise | procedural | made-by-hand.png | |"; wplan; rc=$?
[ $rc -eq 0 ] && [ "$(q '.steps[1].state')" = FAIL ] && evid | grep -q "unknown generator 'made-by-hand.png'" \
  && ok "textures: a procedural row with an unknown generator is FAIL" || no "textures unknown generator: rc=$rc $(steps) $(q '.steps[1].evidence')"

reset_work
spec_table approved "$HEAD
| tex.glow | glow | gen-run | vfx-sprite | |"; wplan; rc=$?
[ $rc -eq 0 ] && [ "$(q '.steps[1].state')" = FAIL ] && [ "$(row tex.glow .state)" = FAIL ] \
  && evid | grep -q 'glow is a shape kind: a gen-run needs a recorded reason' \
  && ok "textures: a shape gen-run without a reason is FAIL once the spec is past draft" || no "textures shape no reason: rc=$rc $(steps) $(q '.steps[1].evidence')"
spec_table draft "$HEAD
| tex.glow | glow | gen-run | vfx-sprite | |"; wplan; rc=$?
[ $rc -eq 0 ] && [ "$(q '.steps[1].state')" = NEEDS_APPROVAL ] && [ "$(row tex.glow .state)" = NEEDS_APPROVAL ] \
  && evid | grep -q 'warning: glow is a shape kind' \
  && ok "textures: the same row in a draft spec is a warning in evidence and the state stays" || no "textures shape draft: rc=$rc $(steps) $(q '.steps[1].evidence')"
spec_table approved "$HEAD
| tex.glow | glow | gen-run | vfx-sprite | texgen glow candidate failed the side-by-side row of the contact frame: flat disc, no bloom |"; wplan; rc=$?
[ $rc -eq 0 ] && [ "$(row tex.glow .state)" = NEEDS_APPROVAL ] && [ "$(row tex.glow .purpose)" = vfx-sprite ] \
  && [ "$(row tex.glow .generator)" = asset-gen:vfx-sprite ] && [ "$(q '.steps[1].state')" = NEEDS_APPROVAL ] \
  && ok "textures: a shape gen-run with a reason resolves to its asset-gen purpose and NEEDS_APPROVAL" \
  || no "textures shape reason: rc=$rc $(steps) $(rows) $(q '.steps[1].evidence')"

reset_work
spec_table approved "$HEAD
| tex.flame | flame | | | |
| tex.tint | albedo-variation | | | |
| tex.smoke | smoke-flipbook | gen-run | | |
| tex.bake | fire-flipbook | procedural | | |"; wplan; rc=$?
[ $rc -eq 0 ] && [ "$(q '.steps[1].state')" = FAIL ] && [ "$(row tex.flame .purpose)" = vfx-sprite ] && [ "$(row tex.smoke .purpose)" = vfx-flipbook ] \
  && [ "$(row tex.tint .purpose)" = vfx-albedo-variation ] && [ "$(row tex.flame .state)" = NEEDS_APPROVAL ] \
  && [ "$(row tex.tint .source)" = gen-run ] && [ "$(row tex.bake .state)" = FAIL ] \
  && evid | grep -q 'texture tex.flame: kind flame (organic), source gen-run, asset-gen purpose vfx-sprite' \
  && evid | grep -q 'procedural fire-flipbook names no generator and the kind has no default (candidate: texgen-v2 heat-field sheet' \
  && ok "textures: organic and albedo rows default to their gen-run purpose and NEEDS_APPROVAL; a procedural organic row must name a generator" \
  || no "textures organic rows: rc=$rc $(steps) $(rows) $(q '.steps[1].evidence')"
# Without the failing row, an unmade procedural row holds the step at TODO (make it before asking for approval); the gen
# row stays NEEDS_APPROVAL, and alone it holds the step there: the owner approves the gen-run, procedural rows never do.
spec_table approved "$HEAD
| tex.flame | flame | gen-run | | |
| tex.noise | noise | | | |"; wplan; rc=$?
[ $rc -eq 0 ] && [ "$(q '.steps[1].state')" = TODO ] && [ "$(row tex.noise .state)" = TODO ] && [ "$(row tex.flame .state)" = NEEDS_APPROVAL ] \
  && ok "textures: an unmade procedural row keeps the step TODO while the gen row stays NEEDS_APPROVAL" || no "textures unmade procedural: rc=$rc $(steps) $(rows)"
spec_table approved "$HEAD
| tex.flame | flame | gen-run | | |"; wplan; rc=$?
[ $rc -eq 0 ] && [ "$(q '.steps[1].state')" = NEEDS_APPROVAL ] && [ "$(row tex.flame .state)" = NEEDS_APPROVAL ] \
  && ok "textures: NEEDS_APPROVAL comes from the gen row alone" || no "textures approval only gen: rc=$rc $(steps) $(rows)"
# A draft spec's procedural row that names no generator has no row state (it only warns): it is unresolved and must hold
# the step at TODO, never leave it DONE. A draft spec's other grading is unchanged (line above: NEEDS_APPROVAL stays).
spec_table draft "$HEAD
| tex.bake | fire-flipbook | procedural | | |"; wplan; rc=$?
[ $rc -eq 0 ] && [ "$(q '.steps[1].state')" = TODO ] && [ "$(q '.context.texture_rows | length')" = 1 ] \
  && [ "$(row tex.bake .state)" = null ] && evid | grep -q 'warning: procedural fire-flipbook names no generator' \
  && ok "textures: a draft spec's unresolved procedural row (no generator, state None) holds the step at TODO" \
  || no "textures draft unresolved procedural row: rc=$rc $(steps) $(rows) $(q '.steps[1].evidence')"
spec_table draft "$HEAD
| tex.bake | fire-flipbook | procedural | | |
| tex.flame | flame | gen-run | | |"; wplan; rc=$?
[ $rc -eq 0 ] && [ "$(q '.steps[1].state')" = TODO ] \
  && ok "textures: the unresolved draft row also holds the step below a NEEDS_APPROVAL row (TODO precedes it)" || no "textures draft unresolved + gen: rc=$rc $(steps) $(rows)"
# A procedural row is DONE once spec.textures holds a texture with its id whose file and provenance bind; the step follows.
spec_table approved "$HEAD
| tex.noise | noise | | | |"
py - "$W/done" <<'PY'
import hashlib, json, pathlib, re, sys
base = pathlib.Path(sys.argv[1]); path = base / 'authoring/vfx/specs/fire-bolt.md'
text = path.read_text(encoding='utf-8')
head = re.search(r'---json\s*\n(.*?)\n---', text, re.S)
obj = json.loads(head.group(1))
texture = base / 'project/Effects/FireBolt/noise.png'
texture.write_bytes(b'synthetic procedural data-map fixture')
digest = hashlib.sha256(texture.read_bytes()).hexdigest()
texture.with_suffix('.provenance.json').write_text(json.dumps({'generator': 'fixture', 'version': '1', 'params': {}, 'sha256': digest}))
obj['spec']['textures'] = [{'id': 'tex.noise', 'source': 'procedural', 'path': 'Effects/FireBolt/noise.png', 'sha256': digest, 'provenance': 'Effects/FireBolt/noise.provenance.json'}]
path.write_text('---json\n' + json.dumps(obj, indent=1) + '\n---' + text[head.end():], encoding='utf-8')
PY
wplan; rc=$?
[ $rc -eq 0 ] && [ "$(row tex.noise .state)" = DONE ] && [ "$(q '.steps[1].state')" = DONE ] \
  && ok "textures: a procedural row bound by its texture and provenance is DONE and so is the step" \
  || no "textures bound procedural row: rc=$rc $(steps) $(rows) $(q '.steps[1].evidence')"
# A gen row that cites an approved gen-run (AGEN id in the row) is DONE.
spec_table approved "$HEAD
| tex.flame | flame | gen-run | vfx-sprite | AGEN-fire-bolt-glow-001 |"; wplan; rc=$?
[ $rc -eq 0 ] && [ "$(row tex.flame .gen_run)" = AGEN-fire-bolt-glow-001 ] && [ "$(row tex.flame .state)" = DONE ] && [ "$(q '.steps[1].state')" = DONE ] \
  && ok "textures: a gen row that cites an approved gen-run is DONE" || no "textures cited gen-run: rc=$rc $(steps) $(rows)"

reset_work
spec_table approved '| Texture id | Engine file | Source | Purpose |
|---|---|---|---|
| tex.old | Old.png | procedural (texgen) | mask |'; wplan; rc=$?
[ $rc -eq 0 ] && [ "$(q '.steps[1].state')" = DONE ] && [ "$(q '.context.texture_rows | length')" = 0 ] \
  && evid | grep -q "texture table has no Kind column: see skills/vfx/references/production-loop.md section 'Texture sources'" \
  && ok "textures: a table without a Kind column keeps the old grading and is noted in evidence" \
  || no "textures no kind column: rc=$rc $(steps) $(q '.steps[1].evidence')"

plan --json --effect fire-bolt --root "$P/style-only/authoring" --project "$P/style-only/project"; rc=$?
[ $rc -eq 0 ] && [ "$(q '.steps[1].state')" = TODO ] \
  && q '.steps[1].evidence | join("\n")' | grep -q "no texture sources: the ladder is procedural first (texgen build <texspec> or editor-procedural:<kind>), gen-runs only for organic and albedo kinds or a shape kind with a recorded reason (see skills/vfx/references/production-loop.md section 'Texture sources')" \
  && ok "textures: 'no texture sources' names the ladder and its section" || no "textures no sources text: rc=$rc $(q '.steps[1].evidence')"

# -- an approved reference counts only when its approval record is committed and signed (artifact-trace's rule)
# artifact-trace walks front-matter artifacts only, never a ref.json: vfx_plan applies the same helper to the record.
# The suite blocks subprocesses for the planner; these cases lift the block (PYTHONPATH empty) on temp git repos built here.
g() { git -c user.name=fixture -c user.email=fixture@example.invalid -c core.hooksPath= "$@"; }
gplan() {
  rm -f "$TMP/o.json" "$TMP/err"
  PYTHONPATH="" RPG_FACTORY_REGISTRY="$2" py "$PLAN" --json --effect fire-bolt --root "$1" --project "$P/done/project" \
    > "$TMP/o.json" 2>"$TMP/err"
}
revid() { q '[.steps[1].evidence[] | select(startswith("reference fire-bolt-contact-fixture:"))] | join(" | ")'; }
mkrepo() {
  rm -rf "$1"; mkdir -p "$1"; cp -R "$P/done/authoring/." "$1/"; g -C "$1" init -q
  for f in "$1"/approvals/fire-bolt-*/vfx-reference-approval-*.json; do patch_json '.by = "fixture-owner"' "$f"; done
}
KEYS="$TMP/keys"; mkdir -p "$KEYS"
have_ssh=1
ssh-keygen -q -t ed25519 -N "" -C trusted -f "$KEYS/trusted" >/dev/null 2>&1 \
  && ssh-keygen -q -t ed25519 -N "" -C other -f "$KEYS/other" >/dev/null 2>&1 || have_ssh=0
REG="$KEYS/registry.json"; REG0="$KEYS/registry-no-keys.json"
if [ $have_ssh -eq 1 ]; then
  jq --arg k "$(cat "$KEYS/trusted.pub")" '.domains.vfx.approvers = [{principal: "fixture-owner", ssh_public_key: $k}]' "$ROOT/registry.json" > "$REG"
else
  cp "$ROOT/registry.json" "$REG"
fi
jq '.domains.vfx.approvers = []' "$ROOT/registry.json" > "$REG0"
RR="$TMP/refrepo"

# the record is on disk but not committed
mkrepo "$RR"; g -C "$RR" add vfx assetgen; g -C "$RR" -c commit.gpgsign=false commit -q -m "board without approval records"
gplan "$RR" "$REG"; rc=$?
[ $rc -eq 0 ] && [ "$(q '.steps[1].state')" = NEEDS_APPROVAL ] && [ "$(q '.context.references | map(.state) | unique | join(",")')" = NEEDS_APPROVAL ] \
  && [ "$(revid)" = "reference fire-bolt-contact-fixture: approval present but not committed/signed (approvals/fire-bolt-contact-fixture/vfx-reference-approval-0b055865e12e6a3adadc860ade2114259c5d4751.json) | reference fire-bolt-contact-fixture: approved, 1 stored frame(s), NEEDS_APPROVAL" ] \
  && ok "reference approval: a record that is not committed makes the board NEEDS_APPROVAL (approval present but not committed/signed)" \
  || no "reference uncommitted record: rc=$rc $(steps) $(revid) $(head -c 200 "$TMP/err")"

# committed in an unsigned commit: NEEDS_APPROVAL with the signature reason (trusted keys configured), and with no keys
g -C "$RR" add approvals; g -C "$RR" -c commit.gpgsign=false commit -q -m "approval records, unsigned"
gplan "$RR" "$REG"; rc=$?
if [ $have_ssh -eq 1 ]; then
  [ $rc -eq 0 ] && [ "$(q '.steps[1].state')" = NEEDS_APPROVAL ] \
    && revid | grep -qF "approval present but not committed/signed (approvals/fire-bolt-contact-fixture/vfx-reference-approval-0b055865e12e6a3adadc860ade2114259c5d4751.json): approval signature untrusted or invalid" \
    && ok "reference approval: a record in an unsigned commit is NEEDS_APPROVAL (signature untrusted or invalid)" \
    || no "reference unsigned commit: rc=$rc $(steps) $(revid) $(head -c 200 "$TMP/err")"
else
  echo "SKIP  reference approval: unsigned commit with a trusted key (no ssh-keygen on this machine)"
fi
gplan "$RR" "$REG0"; rc=$?
[ $rc -eq 0 ] && [ "$(q '.steps[1].state')" = NEEDS_APPROVAL ] && revid | grep -qF "): no trusted approver keys" \
  && ok "reference approval: with no trusted approver keys in the registry a committed record is NEEDS_APPROVAL (no trusted approver keys)" \
  || no "reference no trusted keys: rc=$rc $(steps) $(revid)"

# committed in a commit signed by the registry's approver: DONE; signed by another key: NEEDS_APPROVAL
signed_commit() { g -C "$1" -c gpg.format=ssh -c user.signingkey="$KEYS/$2" -c commit.gpgsign=true commit -q -m "$3" >/dev/null 2>&1; }
if [ $have_ssh -eq 1 ]; then
  mkrepo "$RR"; g -C "$RR" add vfx assetgen approvals
  if signed_commit "$RR" trusted "signed board"; then
    gplan "$RR" "$REG"; rc=$?
    [ $rc -eq 0 ] && [ "$(q '.steps[1].state')" = DONE ] && [ "$(q '.context.references | map(.state) | unique | join(",")')" = DONE ] \
      && revid | grep -qF "approval record approvals/fire-bolt-contact-fixture/vfx-reference-approval-0b055865e12e6a3adadc860ade2114259c5d4751.json is committed and signed" \
      && ok "reference approval: a record added by a commit signed by a registry approver is DONE (committed and signed)" \
      || no "reference signed commit: rc=$rc $(steps) $(revid) $(head -c 200 "$TMP/err")"
    gplan "$RR" "$REG0"; rc=$?
    [ $rc -eq 0 ] && [ "$(q '.steps[1].state')" = NEEDS_APPROVAL ] \
      && ok "reference approval: the same signed commit is NEEDS_APPROVAL when the registry trusts no key" \
      || no "reference signed commit, no keys: rc=$rc $(steps) $(revid)"
  else
    echo "SKIP  reference approval: signed commit by a trusted key (git cannot sign with ssh-keygen here)"
  fi
  mkrepo "$RR"; g -C "$RR" add vfx assetgen approvals
  if signed_commit "$RR" other "board signed by an untrusted key"; then
    gplan "$RR" "$REG"; rc=$?
    [ $rc -eq 0 ] && [ "$(q '.steps[1].state')" = NEEDS_APPROVAL ] && revid | grep -qF "): approval signature untrusted or invalid" \
      && ok "reference approval: a commit signed by a key the registry does not list is NEEDS_APPROVAL" \
      || no "reference untrusted signer: rc=$rc $(steps) $(revid)"
  else
    echo "SKIP  reference approval: commit signed by an untrusted key (git cannot sign with ssh-keygen here)"
  fi
else
  echo "SKIP  reference approval: signed commit cases (no ssh-keygen on this machine; the unsigned and uncommitted cases above still run)"
fi

# git cannot run (the suite's subprocess block, or a root that is not a git work tree): nothing is verified, the board
# keeps the old grading and the evidence says so
reset_work; wplan; rc=$?
[ $rc -eq 0 ] && [ "$(q '.steps[1].state')" = DONE ] \
  && q '.steps[1].evidence | join("\n")' | grep -qF "not verified as committed and signed: git or artifact-trace cannot run" \
  && ok "reference approval: with git blocked the record is not verified, the board stays DONE and evidence says so" \
  || no "reference git blocked: rc=$rc $(steps) $(q '.steps[1].evidence')"
reset_work; gplan "$W/done/authoring" "$REG"; rc=$?
[ $rc -eq 0 ] && [ "$(q '.steps[1].state')" = DONE ] \
  && q '.steps[1].evidence | join("\n")' | grep -qF "is not the top of a git work tree" \
  && ok "reference approval: a root that is not a git work tree is not verified (evidence names it), state unchanged" \
  || no "reference no work tree: rc=$rc $(steps) $(q '.steps[1].evidence')"

# -- nothing was written by the planner
snapshot > "$TMP/after.txt"
cmp -s "$TMP/before.txt" "$TMP/after.txt" && ok "planner left fixtures, scripts and state unchanged" \
  || no "planner wrote files: $(diff "$TMP/before.txt" "$TMP/after.txt" | head -5)"
[ ! -e "$RPG_FACTORY_STATE_DIR" ] && ok "planner wrote no Factory state" || no "planner wrote Factory state"
echo "vfx-plan: $pass passed, $fail failed"
[ $fail -eq 0 ]
