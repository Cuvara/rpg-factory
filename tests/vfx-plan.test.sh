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

# -- nothing was written by the planner
snapshot > "$TMP/after.txt"
cmp -s "$TMP/before.txt" "$TMP/after.txt" && ok "planner left fixtures, scripts and state unchanged" \
  || no "planner wrote files: $(diff "$TMP/before.txt" "$TMP/after.txt" | head -5)"
[ ! -e "$RPG_FACTORY_STATE_DIR" ] && ok "planner wrote no Factory state" || no "planner wrote Factory state"
echo "vfx-plan: $pass passed, $fail failed"
[ $fail -eq 0 ]
