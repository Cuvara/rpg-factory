#!/usr/bin/env bash
# factory-pipeline.py sweep (scripts/lib/pipeline_sweep.py): the machine-wide sweep of finished Factory sessions,
# unreleased workers and stale `tail` followers. Every source is a fixture: a fake `orca` and a fake `gh` first on PATH
# (they answer canned JSON and log their argv), RPG_FACTORY_PROCESS_TABLE, RPG_FACTORY_STATE_DIR and TMPDIR in a temp
# dir. RPG_FACTORY_SWEEP_STOP_LOG is the stop seam (set for the whole run: a stop is only ever logged, never done) and
# RPG_FACTORY_SWEEP_RECHECK_TABLE the identity re-check table. Never a real process, terminal, orca or gh call.
set -o pipefail
CASES='session-idle session-busy lead-not-integrated unmapped non-agent run-lead followers apply apply-failed workers sources-unavailable json exited no-git'
usage() {
  printf '%s\n' 'Usage: pipeline-sweep.test.sh [--case NAMES | --only NAMES] [--list-cases] [-h|--help]' \
    'NAMES is a comma-separated list; selectors may be repeated. No selector runs every case.'
}
SELECTED=; list_cases=0
add_selector() {
  local compact="${1//[[:space:]]/}"
  case "$compact" in
    ''|,*|*,|*,,*) printf 'Empty case name in selector: %s\n' "$1" >&2; usage >&2; exit 2 ;;
  esac
  SELECTED+=" ${1//,/ }"
}
while [ "$#" -gt 0 ]; do
  case "$1" in
    -h|--help) usage; exit 0 ;;
    --list-cases) list_cases=1; shift ;;
    --case|--only) [ "$#" -ge 2 ] || { usage >&2; exit 2; }; add_selector "$2"; shift 2 ;;
    --case=*|--only=*) add_selector "${1#*=}"; shift ;;
    *) printf 'Unknown argument: %s\n' "$1" >&2; usage >&2; exit 2 ;;
  esac
done
for selected in $SELECTED; do
  [[ " $CASES " == *" $selected "* ]] || { printf 'Unknown case: %s\n' "$selected" >&2; exit 2; }
done
if [ "$list_cases" = 1 ]; then printf '%s\n' $CASES; exit 0; fi
[ -n "$SELECTED" ] || SELECTED="$CASES"
has_case() { [[ " $SELECTED " == *" $1 "* ]]; }

. "$(dirname "${BASH_SOURCE[0]}")/../scripts/lib/compat.sh"
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && { pwd -W 2>/dev/null || pwd; })"
P="$ROOT/scripts/factory-pipeline.py"
pass=0; fail=0
ok() { pass=$((pass + 1)); echo "PASS  $1"; }
no() { fail=$((fail + 1)); echo "FAIL  $1"; [ -n "${2:-}" ] && printf '%s\n' "$2" | head -25 | sed 's/^/      /'; return 0; }

TMP="$(mktemp_win)" || exit 1; [ -d "$TMP" ] || exit 1; trap 'rm -rf "$TMP"' EXIT
STATE="$TMP/state"; OD="$TMP/orca-data"; FB="$TMP/bin"; FD="$TMP/follow"
mkdir -p "$STATE" "$OD" "$FB" "$FD" "$TMP/tmp" "$TMP/plans"
export RPG_FACTORY_STATE_DIR="$STATE" TMPDIR="$TMP/tmp" RPG_FACTORY_PROCESS_TABLE="$TMP/proc.json"
export RPG_FACTORY_SWEEP_STOP_LOG="$TMP/stop.log"
export FAKE_ORCA_DIR="$OD" FAKE_ORCA_LOG="$TMP/orca.log" FAKE_GH_LOG="$TMP/gh.log" FAKE_GH_STATES="$TMP/gh-states.txt" FAKE_GIT_LOG="$TMP/git.log"
unset RPG_FACTORY_SWEEP_RECHECK_TABLE FAKE_ORCA_FAIL FAKE_ORCA_FAIL_ACTION FAKE_GH_FAIL

# --- fakes: orca and gh answer canned JSON from files and log their argv (one line per call); git logs, then runs the real git
PYEXE=$(python3 -c 'import sys; print(sys.executable)') || { echo "FAIL  python3 is not runnable"; exit 1; }
cat > "$FB/fake_orca.py" <<'PY'
import json, os, sys
argv = sys.argv[1:]
with open(os.environ["FAKE_ORCA_LOG"], "a", encoding="utf-8") as fh:
    fh.write(" ".join(argv) + "\n")
d = os.environ["FAKE_ORCA_DIR"]
fail = os.environ.get("FAKE_ORCA_FAIL", "").split(",")
def reply(name):
    if "all" in fail or name in fail:
        print("orca: cannot reach the Orca runtime", file=sys.stderr); sys.exit(1)
    print(json.dumps({"ok": True, "result": json.load(open(os.path.join(d, name + ".json"), encoding="utf-8"))}))
    sys.exit(0)
if argv[:2] == ["terminal", "list"]:
    reply("terminals")
if argv[:2] == ["diagnostics", "memory"]:
    reply("memory")
if argv[:2] == ["orchestration", "worker-list"]:
    reply("workers")
if argv[:2] in (["terminal", "close"], ["orchestration", "worker-release"]):
    act = "close" if argv[0] == "terminal" else "release"
    if os.environ.get("FAKE_ORCA_FAIL_ACTION") == act:
        print("orca: " + act + " refused", file=sys.stderr); sys.exit(1)
    print(json.dumps({"ok": True, "result": {}})); sys.exit(0)
print("fake orca: unexpected call " + " ".join(argv), file=sys.stderr); sys.exit(2)
PY
cat > "$FB/fake_gh.py" <<'PY'
import os, sys
argv = sys.argv[1:]
with open(os.environ["FAKE_GH_LOG"], "a", encoding="utf-8") as fh:
    fh.write(" ".join(argv) + "\n")
if os.environ.get("FAKE_GH_FAIL"):
    print("gh: HTTP 502", file=sys.stderr); sys.exit(1)
if argv[:2] == ["pr", "view"] and argv[3:] == ["--json", "state"]:
    for line in open(os.environ["FAKE_GH_STATES"], encoding="utf-8"):
        url, _, state = line.strip().partition(" ")
        if url == argv[2]:
            print('{"state": "%s"}' % state); sys.exit(0)
print("gh: no such pull request", file=sys.stderr); sys.exit(1)
PY
for tool in orca gh; do
  if [ -n "$RPGF_WINDOWS" ]; then printf '@"%s" "%%~dp0fake_%s.py" %%*\r\n' "$PYEXE" "$tool" > "$FB/$tool.cmd"
  else printf '#!/bin/sh\nexec "%s" "$(dirname "$0")/fake_%s.py" "$@"\n' "$PYEXE" "$tool" > "$FB/$tool"; chmod +x "$FB/$tool"; fi
done
REALGIT=$(command -v git || true)
printf '#!/bin/sh\necho "$@" >> "%s"\nexec "%s" "$@"\n' "$FAKE_GIT_LOG" "$REALGIT" > "$FB/git"; chmod +x "$FB/git"
if [ -n "$RPGF_WINDOWS" ]; then printf '@echo %%* >> "%s"\r\n@"%s" %%*\r\n' "$FAKE_GIT_LOG" "$(cygpath -w "$REALGIT")" > "$FB/git.cmd"; fi
export PATH="$(path_entry "$FB"):$PATH"

# --- fixture builders
# Every time-based fixture is built relative to the moment it is created (never to the suite start), so no case
# depends on how long the suite has been running: term() reads the clock per call, STARTED is refreshed by reset().
now_local() { python3 -c 'import datetime; print(datetime.datetime.now().strftime("%Y-%m-%dT%H:%M:%S"))'; }
STARTED=$(now_local)
ago() { python3 -c 'import datetime, sys; print((datetime.datetime.now() - datetime.timedelta(hours=float(sys.argv[1]))).strftime("%Y-%m-%dT%H:%M:%S"))' "$1"; }
age_file() { python3 -c 'import os, sys, time; t = time.time() - float(sys.argv[2]) * 3600; os.utime(sys.argv[1], (t, t))' "$1" "$2"; }
term() { # name idle-minutes verdict
  jq -nc --arg h "term_$1" --arg p "pty_$1@@1" --arg t "$1" --argjson ms "$(( ($(date +%s) - $2 * 60) * 1000 ))" --arg v "$3" \
    '{handle:$h,ptyId:$p,title:$t,worktreePath:"",verdict:$v,lastOutputAt:$ms}'; }
sess() { jq -nc --arg s "pty_$1@@1" --argjson p "$2" --argjson m "$3" '{sessionId:$s,pid:$p,memory:$m}'; }
prow() { # pid ppid name command started
  jq -nc --argjson p "$1" --argjson pp "$2" --arg n "$3" --arg c "$4" --arg s "$5" '{pid:$p,ppid:$pp,name:$n,command:$c,started:$s}'; }
plan_file() { # plan [json]: the plan-path record of a plan
  local json="${2:-}"; [ -n "$json" ] || json='{"tasks":[]}'
  mkdir -p "$STATE/pipeline/$1"
  printf '%s\n' "$json" > "$TMP/plans/$1.json"
  printf '%s\n' "$TMP/plans/$1.json" > "$STATE/pipeline/$1/plan-path"
}
rec() { mkdir -p "$STATE/pipeline/$1"; printf '{"at":"%s"}\n' "$3" > "$STATE/pipeline/$1/$2"; }
done_task() { rec "$1" "$2__integrated.json" 2026-12-25T10:00:00Z; rec "$1" "$2__lead-report.json" 2026-12-25T10:01:00Z; }
reset() {
  STARTED=$(now_local)
  TERMS=(); SESS=(); PROCS=(); NEXTPID=1000; MEM_TOTAL=34359738368; MEM_AVAIL=8589934592
  rm -rf "$STATE" "$TMP/plans" "$FD"; mkdir -p "$STATE/pipeline" "$TMP/plans" "$FD"
  : > "$TMP/orca.log"; : > "$TMP/gh.log"; : > "$TMP/gh-states.txt"; rm -f "$TMP/stop.log" "$TMP/recheck.json"
  unset RPG_FACTORY_SWEEP_RECHECK_TABLE FAKE_ORCA_FAIL FAKE_ORCA_FAIL_ACTION FAKE_GH_FAIL
  export RPG_FACTORY_STATE_DIR="$STATE" RPG_FACTORY_PROCESS_TABLE="$TMP/proc.json"
  jq -nc '{workers:[],page:{hasMore:false,nextCursor:null}}' > "$OD/workers.json"
}
spec() { printf '%s/pipeline/%s/specs/%s.md' "$STATE" "$1" "$2"; }
lead() { # plan task idle-minutes [memory]: a live task-lead terminal whose process names its spec
  local n="$1-$2" pid=$((NEXTPID += 10))
  TERMS+=("$(term "$n" "$3" live)"); SESS+=("$(sess "$n" "$pid" "${4:-400000000}")")
  PROCS+=("$(prow "$pid" 1 bash bash "$STARTED")" "$(prow $((pid + 1)) "$pid" claude.exe "claude --dangerously-skip-permissions \"$(spec "$1" "$2-lead-0123456789abcdef")\"" "$STARTED")")
  [ -e "$STATE/pipeline/$1/plan-path" ] || plan_file "$1"
}
runlead() { # plan idle-minutes: a live run-lead terminal
  local n="$1-run-lead" pid=$((NEXTPID += 10))
  TERMS+=("$(term "$n" "$2" live)"); SESS+=("$(sess "$n" "$pid" 400000000)")
  PROCS+=("$(prow "$pid" 1 bash bash "$STARTED")" "$(prow $((pid + 1)) "$pid" claude.exe "claude \"$(spec "$1" run-lead-run-lead-0123456789abcdef)\"" "$STARTED")")
  [ -e "$STATE/pipeline/$1/plan-path" ] || plan_file "$1"
}
chat() { # name idle-minutes [memory]: a live terminal that maps to nothing (an owner chat)
  local pid=$((NEXTPID += 10))
  TERMS+=("$(term "$1" "$2" live)"); SESS+=("$(sess "$1" "$pid" "${3:-100000000}")")
  PROCS+=("$(prow "$pid" 1 bash bash "$STARTED")" "$(prow $((pid + 1)) "$pid" claude.exe "claude --resume owner-chat" "$STARTED")")
}
tree() { # name idle-minutes memory [process-name command]...: a live terminal whose session root (bash) has this chain
  local n="$1" pid=$((NEXTPID += 10)) parent
  TERMS+=("$(term "$n" "$2" live)"); SESS+=("$(sess "$n" "$pid" "$3")"); PROCS+=("$(prow "$pid" 1 bash bash "$STARTED")")
  shift 3; parent=$pid
  while [ "$#" -ge 2 ]; do pid=$((pid + 1)); PROCS+=("$(prow "$pid" "$parent" "$1" "$2" "$STARTED")"); parent=$pid; shift 2; done
}
exited_term() { TERMS+=("$(term "$1" 600 exited)"); }
commit() {
  printf '%s\n' "${TERMS[@]}" | jq -s '{terminals:.}' > "$OD/terminals.json"
  printf '%s\n' "${SESS[@]}" | jq -s --argjson t "$MEM_TOTAL" --argjson a "$MEM_AVAIL" \
    '{host:{totalMemory:$t,availableMemory:$a},worktrees:[{sessions:.}]}' > "$OD/memory.json"
  printf '%s\n' "${PROCS[@]}" | jq -s '.' > "$TMP/proc.json"
}
sw() { python3 -B "$P" sweep "$@" > "$TMP/out" 2> "$TMP/err"; RC=$?; OUT=$(tr -d '\r' < "$TMP/out"); }
orca_writes() { grep -E '^(terminal close|orchestration worker-release)' "$TMP/orca.log" | sort; }

# --- assertions on the last run ($OUT, $RC)
rc_is() { if [ "$RC" = "$2" ]; then ok "$1"; else no "$1 (exit $RC, expected $2)" "$OUT"; fi; }
has() { if printf '%s\n' "$OUT" | grep -qE -- "$2"; then ok "$1"; else no "$1 (missing '$2')" "$OUT"; fi; }
hasnt() { if printf '%s\n' "$OUT" | grep -qE -- "$2"; then no "$1 (found '$2')" "$OUT"; else ok "$1"; fi; }
jq_is() { local got; got=$(printf '%s\n' "$OUT" | jq -r "$2" 2>&1); if [ "$got" = "$3" ]; then ok "$1"; else no "$1 (got '$got', expected '$3')" "$OUT"; fi; }
fcount() { jq_is "$1" '[.findings[] | select(.class=="'"$2"'")] | length' "$3"; }
log_is() { local got; got=$(orca_writes | paste -sd'|' -); if [ "$got" = "$2" ]; then ok "$1"; else no "$1 (orca writes '$got', expected '$2')" "$(cat "$TMP/orca.log")"; fi; }
file_is() { local got=; [ -f "$2" ] && got=$(paste -sd'|' - < "$2"); if [ "$got" = "$3" ]; then ok "$1"; else no "$1 (got '$got', expected '$3')"; fi; }

# ============================================================================================================
if has_case session-idle; then
echo "--- session-idle: an integrated task's idle lead terminal"
reset; lead p1 gw 60; done_task p1 gw; commit
sw
rc_is "idle integrated lead: exit 1 (a SESSION finding is left)" 1
has "idle integrated lead: SESSION finding for p1/gw" '^SESSION  p1/gw: terminal term_p1-gw'
has "idle integrated lead: the close command is printed" '^  action: orca terminal close --terminal term_p1-gw$'
has "idle integrated lead: nothing was changed" 'Nothing was changed'
log_is "idle integrated lead: no close ran without --apply" ""
sw --json
jq_is "json: the finding names class, plan, task, terminal and action" '.findings[0] | [.class, .plan, .task, .terminal, .action] | join(" ")' \
  'SESSION p1 gw term_p1-gw orca terminal close --terminal term_p1-gw'
jq_is "json: the evidence carries the idle time (at least the 60 minutes) and the records" \
  '.findings[0].evidence | [(.idle_minutes >= 59), (.integrated_at != null), (.lead_report_at != null)] | join(",")' 'true,true,true'
fi

if has_case session-busy; then
echo "--- session-busy: the idle guard"
reset; lead p1 gw 2; done_task p1 gw; commit
sw
rc_is "recent output: exit 0" 0
hasnt "recent output: no SESSION finding" '^SESSION'
has "recent output: the skip is an INFO line with the guard" '^INFO  skipped p1/gw: terminal term_p1-gw output .* \(idle guard 10 min\)'
sw --idle-minutes 1
rc_is "--idle-minutes 1: the 2-minute-old terminal is a finding" 1
has "--idle-minutes 1: SESSION finding" '^SESSION  p1/gw:'
reset; lead p1 gw 20; done_task p1 gw; commit
sw --idle-minutes 30
rc_is "--idle-minutes 30: a 20-minute-old terminal is skipped" 0
hasnt "--idle-minutes 30: no SESSION finding" '^SESSION'
fi

if has_case lead-not-integrated; then
echo "--- lead-not-integrated: a lead whose task is not integrated is never a finding"
reset; lead p1 gw 120; commit
sw
rc_is "no records at all: exit 0" 0
hasnt "no records at all: no SESSION finding" '^SESSION'
reset; lead p1 gw 120; rec p1 gw__lead-report.json 2026-12-25T10:01:00Z; commit
sw
rc_is "a lead report without an integrated record: exit 0" 0
hasnt "a lead report without an integrated record: no SESSION finding" '^SESSION'
reset; lead p1 gw 120; rec p1 gw__integrated.json 2026-12-25T10:00:00Z; commit
sw
rc_is "an integrated record without a lead report: exit 0" 0
hasnt "an integrated record without a lead report: no SESSION finding" '^SESSION'
reset; lead p1 gw 120; lead p1 srv 120; done_task p1 srv; commit
sw --json
fcount "two leads of one plan, one integrated: one SESSION finding" SESSION 1
jq_is "two leads of one plan, one integrated: it is the integrated task" '.findings[0].task' srv
fi

if has_case unmapped; then
echo "--- unmapped: an owner chat or shell is never a finding and never closed"
reset; chat owner-chat 600; done_task p1 gw; commit
sw --apply
rc_is "unmapped idle terminal under --apply: exit 0" 0
hasnt "unmapped idle terminal: no finding" '^(SESSION|WORKER|FOLLOWER)'
log_is "unmapped idle terminal: --apply closed nothing" ""
reset; chat owner-chat 600; lead p1 gw 60; done_task p1 gw; commit
sw --apply
rc_is "an unmapped and an integrated lead terminal under --apply: exit 0 (the lead is closed)" 0
log_is "--apply closes only the integrated lead, not the owner chat" "terminal close --terminal term_p1-gw"
fi

if has_case non-agent; then
echo "--- non-agent: only an agent process (claude, codex, node running their CLI) that names a spec maps a terminal"
LSPEC=$(spec p1 gw-lead-0123456789abcdef)
reset; done_task p1 gw; plan_file p1
tree cat-shell 60 100000000 bash.exe "bash -c 'cat $LSPEC'" cat.exe "cat $LSPEC"
tree node-other 60 100000000 node.exe "node server.js $LSPEC"; commit
sw --apply --json
rc_is "a cat, a shell and a non-agent node naming a lead spec: exit 0" 0
fcount "a cat, a shell and a non-agent node naming a lead spec: no SESSION finding" SESSION 0
jq_is "a non-agent descendant: the terminals count as unmapped (other)" '.plans | map(.plan + "=" + (.sessions | tostring)) | join(",")' 'other=2'
log_is "a non-agent descendant: --apply closed nothing" ""
reset; done_task p1 gw; plan_file p1
tree node-claude 60 100000000 node.exe "node C:/npm/node_modules/@anthropic-ai/claude-code/cli.js --dangerously-skip-permissions \"Read your task spec at $LSPEC and follow it.\""; commit
sw
has "node running the claude-code CLI with a lead spec: SESSION finding" '^SESSION  p1/gw: terminal term_node-claude'
reset; done_task p1 gw; plan_file p1
tree codex-lead 60 100000000 codex.exe "codex --yolo \"Read your task spec at $LSPEC and follow it.\""; commit
sw
has "codex with a lead spec: SESSION finding" '^SESSION  p1/gw: terminal term_codex-lead'
reset; done_task p1 gw; plan_file p1
tree claude-under-shell 60 100000000 bash.exe "bash -c 'claude --resume x'" claude.exe "claude \"--\" \"Read your task spec at $LSPEC and follow it.\""; commit
sw
has "claude.exe below a shell with a lead spec: SESSION finding" '^SESSION  p1/gw: terminal term_claude-under-shell'
fi

if has_case run-lead; then
echo "--- run-lead: INFO without --remote, a SESSION when every PR is MERGED"
PR1=https://github.com/Cuvara/rpg-factory/pull/901; PR2=https://github.com/Cuvara/rpg-mmo-server/pull/902
setup_rl() { # [two|two-missing]: a plan of repo plugin (two*: and repo server; two: with its integration report)
  local tasks='{"id":"a","repo":"plugin"},{"id":"a2","repo":"plugin"}'
  reset; [ -n "${1:-}" ] && tasks+=',{"id":"b","repo":"server"}'
  plan_file p1 "{\"tasks\":[$tasks]}"; runlead p1 90; rec p1 run-lead__lead-report.json 2026-12-25T11:00:00Z
  printf '{"at":"2026-12-25T11:00:00Z","summary":"READY_FOR_PR %s"}\n' "$PR1" > "$STATE/pipeline/p1/integration_plugin__lead-report.json"
  if [ "${1:-}" = two ]; then printf '{"at":"2026-12-25T11:00:00Z","state":"PASS","summary":"integration QA 12 passed, PR %s"}\n' "$PR2" > "$STATE/pipeline/p1/integration_server__lead-report.json"; fi
  commit; }
setup_rl; printf '%s MERGED\n' "$PR1" > "$FAKE_GH_STATES"
sw
rc_is "run lead without --remote: exit 0" 0
hasnt "run lead without --remote: no SESSION finding" '^SESSION'
has "run lead without --remote: an INFO line with the report age" '^INFO  run lead p1: terminal term_p1-run-lead, last run-lead report .* ago \(--remote checks its PRs\)'
if [ ! -s "$TMP/gh.log" ]; then ok "run lead without --remote: no gh call"; else no "run lead without --remote: gh was called" "$(cat "$TMP/gh.log")"; fi
sw --remote
rc_is "--remote, every PR MERGED: exit 1" 1
has "--remote, every PR MERGED: SESSION finding for the run lead" '^SESSION  p1/run-lead: terminal term_p1-run-lead'
has "--remote, every PR MERGED: the close command" '^  action: orca terminal close --terminal term_p1-run-lead$'
if [ "$(wc -l < "$TMP/gh.log" | tr -d ' ')" = 1 ] && grep -qx "pr view $PR1 --json state" "$TMP/gh.log"; then ok "--remote: one gh pr view call for the one PR"; else no "--remote: gh calls" "$(cat "$TMP/gh.log")"; fi
sw --remote --json
jq_is "--remote json: the PR state is in the evidence" '.findings[0].evidence.prs[0] | [.repo, .url, .state] | join(" ")' "plugin $PR1 MERGED"
setup_rl two; printf '%s MERGED\n%s OPEN\n' "$PR1" "$PR2" > "$FAKE_GH_STATES"
sw --remote
rc_is "--remote, one PR OPEN: exit 0" 0
hasnt "--remote, one PR OPEN: no SESSION finding" '^SESSION'
has "--remote, one PR OPEN: the INFO line names the open PR" "^INFO  run lead p1: not done: $PR2 OPEN"
setup_rl two; printf '%s MERGED\n%s MERGED\n' "$PR1" "$PR2" > "$FAKE_GH_STATES"
sw --remote
rc_is "--remote, two PRs both MERGED: exit 1" 1
has "--remote, two PRs both MERGED: SESSION finding" '^SESSION  p1/run-lead:'
if [ "$(wc -l < "$TMP/gh.log" | tr -d ' ')" = 2 ]; then ok "--remote: one gh call per PR (two PRs, two calls)"; else no "--remote: gh call count" "$(cat "$TMP/gh.log")"; fi
setup_rl two-missing; printf '%s MERGED\n%s MERGED\n' "$PR1" "$PR2" > "$FAKE_GH_STATES"
sw --remote
rc_is "--remote, two-repo plan, plugin MERGED, server not integrated yet: exit 0" 0
hasnt "--remote, two-repo plan, server report missing: no SESSION finding" '^SESSION'
has "--remote, two-repo plan, server report missing: not done names the repo" '^INFO  run lead p1: not done: repo server: no integration report'
setup_rl; printf '{"at":"x","state":"BLOCKED","summary":"BLOCKED: CI red on %s"}\n' "$PR1" > "$STATE/pipeline/p1/integration_plugin__lead-report.json"
printf '%s MERGED\n' "$PR1" > "$FAKE_GH_STATES"
sw --remote
rc_is "--remote, a BLOCKED report quoting a MERGED PR: exit 0" 0
hasnt "--remote, a BLOCKED report quoting a MERGED PR: no SESSION finding" '^SESSION'
has "--remote, a BLOCKED report: not ready (state BLOCKED)" '^INFO  run lead p1: not done: repo plugin: integration report is not ready \(state BLOCKED\)'
setup_rl; printf '{"at":"x","summary":"BLOCKED waiting on %s"}\n' "$PR1" > "$STATE/pipeline/p1/integration_plugin__lead-report.json"
sw --remote
has "--remote, a summary starting BLOCKED (no state): not ready" '^INFO  run lead p1: not done: repo plugin: integration report is not ready \(summary BLOCKED\)'
setup_rl; printf '{"at":"x","summary":"READY_FOR_PR","body":"PR %s"}\n' "$PR1" > "$STATE/pipeline/p1/integration_plugin__lead-report.json"
sw --remote
has "--remote, the PR URL only in the body: names no PR URL" '^INFO  run lead p1: not done: repo plugin: integration report names no PR URL'
reset; runlead p1 90; printf '{"summary":"READY_FOR_PR %s"}\n' "$PR1" > "$STATE/pipeline/p1/integration_plugin__lead-report.json"; commit
sw --remote
rc_is "--remote, a plan with no tasks: exit 0" 0
has "--remote, a plan with no tasks: not done" '^INFO  run lead p1: not done: the plan has no task repo'
setup_rl; rm -f "$TMP/plans/p1.json"
sw --remote
rc_is "--remote, plan file unreadable: exit 0" 0
has "--remote, plan file unreadable: not done" '^INFO  run lead p1: not done: plan file cannot be read'
if [ ! -s "$TMP/gh.log" ]; then ok "--remote, not ready plans: no gh call"; else no "--remote, not ready plans: gh was called" "$(cat "$TMP/gh.log")"; fi
setup_rl; export FAKE_GH_FAIL=1
sw --remote
rc_is "--remote, gh fails: exit 0 (NOT_AVAILABLE is no finding)" 0
hasnt "--remote, gh fails: no SESSION finding" '^SESSION'
has "--remote, gh fails: NOT_AVAILABLE" 'PR state NOT_AVAILABLE'
unset FAKE_GH_FAIL
setup_rl; : > "$FAKE_GH_STATES"
sw --remote
rc_is "--remote, gh knows no such PR: exit 0" 0
has "--remote, gh knows no such PR: NOT_AVAILABLE" 'PR state NOT_AVAILABLE'
setup_rl; rm -f "$STATE/pipeline/p1/integration_plugin__lead-report.json"; commit
sw --remote
rc_is "--remote, no integration report: exit 0" 0
has "--remote, no integration report: not done" '^INFO  run lead p1: not done: repo plugin: no integration report'
setup_rl; printf '{"at":"x","summary":"READY_FOR_PR without a url"}\n' > "$STATE/pipeline/p1/integration_plugin__lead-report.json"
sw --remote
has "--remote, a report names no PR URL: not done" '^INFO  run lead p1: not done: repo plugin: integration report names no PR URL'
reset; plan_file p1 '{"tasks":[{"id":"a","repo":"plugin"}]}'; runlead p1 2; rec p1 run-lead__lead-report.json 2026-12-25T11:00:00Z
printf '{"summary":"PASS %s"}\n' "$PR1" > "$STATE/pipeline/p1/integration_plugin__lead-report.json"; printf '%s MERGED\n' "$PR1" > "$FAKE_GH_STATES"; commit
sw --remote
rc_is "--remote, every PR MERGED but the run lead is busy: exit 0" 0
has "--remote, busy run lead: skipped by the idle guard" '^INFO  skipped p1/run-lead:'
fi

if has_case followers; then
echo "--- followers: stale tail followers in every path spelling"
reset
declare -a SPELL_NAMES=(native); declare -a SPELL_FILES=("$FD"); declare -a SPELL_SEP=("/")
if [ -n "$RPGF_WINDOWS" ]; then
  # the MSYS drive form (/c/x): cygpath -u would print the /tmp mount point of a Git Bash temp dir instead
  U="$(printf '%s' "$FD" | sed -E 's|^([A-Za-z]):|/\L\1|')"
  SPELL_NAMES+=(backslash msys wsl); SPELL_FILES+=("$(cygpath -w "$FD")" "$U" "/mnt$U"); SPELL_SEP+=("\\" / /)
fi
STALE_PIDS=; FRESH_PIDS=; pid=5000
for i in "${!SPELL_NAMES[@]}"; do
  base="${SPELL_FILES[$i]}"; nm="${SPELL_NAMES[$i]}"; sep="${SPELL_SEP[$i]}"
  : > "$FD/stale-$nm.log"; age_file "$FD/stale-$nm.log" 5
  : > "$FD/fresh-$nm.log"
  pid=$((pid + 1)); STALE_PIDS+="${STALE_PIDS:+,}$pid"
  PROCS+=("$(prow "$pid" 1 tail "tail -f $base${sep}stale-$nm.log" "$(ago 6)")")
  pid=$((pid + 100)); FRESH_PIDS+="${FRESH_PIDS:+,}$pid"
  PROCS+=("$(prow "$pid" 1 tail "tail -f $base${sep}fresh-$nm.log" "$(ago 6)")"); pid=$((pid - 100))
done
if [ -z "$RPGF_WINDOWS" ]; then echo "SKIP  the Windows, MSYS and WSL path spellings need Git Bash on Windows (only the native spelling ran)"; fi
commit
sw --json
rc_is "stale followers: exit 1" 1
jq_is "stale followers: a FOLLOWER finding per spelling, no other PID" '[.findings[] | select(.class=="FOLLOWER") | .pid] | sort | join(",")' "$STALE_PIDS"
jq_is "stale followers: the action is a stop by PID" '[.findings[] | .action] | unique | join("|")' "$(for p in ${STALE_PIDS//,/ }; do echo "stop PID $p"; done | sort | paste -sd'|' -)"
jq_is "stale followers: the evidence carries the age and the file state" '.findings[0].evidence | [.name, (.age_hours >= 5.5), .files[0].state] | join(",")' 'tail,true,old'
sw
has "followers: the text names a FOLLOWER with its PID" '^FOLLOWER  PID 5001: tail started'
has "followers: nothing was changed" 'Nothing was changed'
if [ ! -e "$TMP/stop.log" ]; then ok "followers: nothing was stopped without --apply"; else no "followers: stop log exists without --apply" "$(cat "$TMP/stop.log")"; fi

reset
: > "$FD/fresh.log"; : > "$FD/old.log"; age_file "$FD/old.log" 5
PROCS+=("$(prow 6001 1 tail "tail -f $FD/does-not-exist.log" "$(ago 6)")")
PROCS+=("$(prow 6002 1 tail "tail -20 $FD/old.log" "$(ago 6)")")
PROCS+=("$(prow 6003 1 tail "tail -f $FD/fresh.log" "$(ago 6)")")
PROCS+=("$(prow 6004 1 tail "tail -f $FD/fresh.log $FD/old.log" "$(ago 6)")")
PROCS+=("$(prow 6005 1 tail "tail -n 20 $FD/old.log" "$(ago 6)")")
PROCS+=("$(prow 6006 1 tail "tail -F $FD/old.log" "$(ago 6)")")
PROCS+=("$(prow 6007 1 tail "tail --follow=name $FD/old.log" "$(ago 6)")")
PROCS+=("$(prow 6008 1 tail "tail -f $FD/old.log" "$(ago 1)")")
PROCS+=("$(prow 6009 1 tail "tail -n 5 -f $FD/old.log" "$(ago 6)")")
PROCS+=("$(prow 6010 1 less "less +F $FD/old.log" "$(ago 6)")")
PROCS+=("$(prow 6011 1 tail "tail -f $FD/old.log" "")")
commit
sw --json
jq_is "follow rules: missing file, -F, --follow=name, -n 5 -f are found; -20, -n 20, a fresh or mixed file, a young process, less and an unknown start are not" \
  '[.findings[] | select(.class=="FOLLOWER") | .pid] | sort | join(",")' '6001,6006,6007,6009'
jq_is "follow rules: a missing file is reported as missing" '.findings[] | select(.pid==6001) | .evidence.files[0].state' missing
sw --json --stale-hours 0.5
jq_is "--stale-hours 0.5: the 1-hour-old follower of a 5-hour-old file is found too" '[.findings[] | select(.class=="FOLLOWER") | .pid] | sort | join(",")' '6001,6006,6007,6008,6009'
fi

if has_case apply; then
echo "--- apply: close, release and stop exactly for the findings"
mk_apply() { reset
  lead p1 gw 60; done_task p1 gw; lead p1 srv 60; chat owner-chat 600; chat other-shell 300
  plan_file p1 '{"tasks":[{"id":"gw","repo":"x","orca_run":"run:run_T"}]}'
  jq -nc --argjson a "$(jq -nc '{dispatchId:"ctx_rel",runId:"run_T",workerState:"succeeded",dispatchStatus:"completed",terminalState:"released",resource:{releaseState:"released"},projection:{stage:{detail:"settled"}}}')" \
         --argjson b "$(jq -nc '{dispatchId:"ctx_live",runId:"run_T",workerState:"succeeded",dispatchStatus:"completed",terminalState:"active",resource:{releaseState:"active"},projection:{stage:{detail:"settled"}}}')" \
         --argjson c "$(jq -nc '{dispatchId:"ctx_run",runId:"run_T",workerState:"running",dispatchStatus:"dispatched",terminalState:"active",resource:{releaseState:"active"},projection:{stage:{detail:"running"}}}')" \
         '{workers:[$a,$b,$c],page:{hasMore:false,nextCursor:null}}' > "$OD/workers.json"
  : > "$FD/old.log"; age_file "$FD/old.log" 5
  PROCS+=("$(prow 7001 1 tail "tail -f $FD/old.log" "$(ago 6)")")
  PROCS+=("$(prow 7002 1 node.exe "node.exe server.js" "$(ago 30)")")
  PROCS+=("$(prow 7003 1 tail "tail -20 $FD/old.log" "$(ago 6)")")
  commit; }
mk_apply
sw
rc_is "without --apply: exit 1" 1
has "without --apply: the SESSION close command is printed" '^  action: orca terminal close --terminal term_p1-gw$'
has "without --apply: the WORKER release command is printed" '^  action: orca orchestration worker-release --dispatch ctx_live$'
has "without --apply: the FOLLOWER PID is named" '^FOLLOWER  PID 7001:'
log_is "without --apply: no close and no release ran" ""
if [ ! -e "$TMP/stop.log" ]; then ok "without --apply: no stop"; else no "without --apply: stop log exists" "$(cat "$TMP/stop.log")"; fi
mk_apply
sw --apply
rc_is "--apply: exit 0 (every finding done)" 0
log_is "--apply: close and release exactly for the findings (not the unfinished lead, the owner chats or the released and running workers)" \
  "orchestration worker-release --dispatch ctx_live|terminal close --terminal term_p1-gw"
file_is "--apply: exactly the stale follower's PID was stopped (not node.exe, not the tail -20)" "$TMP/stop.log" "7001"
has "--apply: DONE SESSION line" '^DONE SESSION p1/gw: orca terminal close --terminal term_p1-gw$'
has "--apply: DONE WORKER line" '^DONE WORKER p1/gw: orca orchestration worker-release --dispatch ctx_live$'
has "--apply: DONE FOLLOWER line" '^DONE FOLLOWER PID 7001: stop PID 7001$'
mk_apply
sw --apply --json
jq_is "--apply json: every finding has a DONE result" '[.findings[] | .result.state] | unique | join(",")' DONE
jq_is "--apply json: three findings (SESSION, WORKER, FOLLOWER)" '[.findings[] | .class] | sort | join(",")' 'FOLLOWER,SESSION,WORKER'
fi

if has_case apply-failed; then
echo "--- apply-failed: failures are FAILED lines and exit 1; a reused PID is never stopped"
mk_fail() { reset; lead p1 gw 60; done_task p1 gw
  plan_file p1 '{"tasks":[{"id":"gw","repo":"x","orca_run":"run:run_T"}]}'
  jq -nc --argjson b "$(jq -nc '{dispatchId:"ctx_live",runId:"run_T",workerState:"succeeded",dispatchStatus:"completed",terminalState:"active",resource:{releaseState:"active"},projection:{stage:{detail:"settled"}}}')" \
    '{workers:[$b],page:{hasMore:false,nextCursor:null}}' > "$OD/workers.json"
  : > "$FD/old.log"; age_file "$FD/old.log" 5
  PROCS+=("$(prow 8001 1 tail "tail -f $FD/old.log" "$(ago 6)")"); commit; }
mk_fail; export FAKE_ORCA_FAIL_ACTION=close
sw --apply
rc_is "terminal close fails: exit 1" 1
has "terminal close fails: a FAILED SESSION line with the reason" '^FAILED SESSION p1/gw: orca terminal close --terminal term_p1-gw: exited 1: .*close refused'
has "terminal close fails: the other actions still ran (DONE WORKER)" '^DONE WORKER p1/gw:'
file_is "terminal close fails: the follower was still stopped" "$TMP/stop.log" "8001"
mk_fail; export FAKE_ORCA_FAIL_ACTION=release
sw --apply
rc_is "worker release fails: exit 1" 1
has "worker release fails: a FAILED WORKER line" '^FAILED WORKER p1/gw: orca orchestration worker-release --dispatch ctx_live: exited 1: .*release refused'
unset FAKE_ORCA_FAIL_ACTION
# identity re-check: the PID shows another command now, a changed start time, or is gone
mk_fail
jq -nc '[{pid:8001,ppid:1,name:"python.exe",command:"python.exe important.py"}]' > "$TMP/recheck.json"; export RPG_FACTORY_SWEEP_RECHECK_TABLE="$TMP/recheck.json"
sw --apply
rc_is "PID now shows another command: exit 1" 1
has "PID now shows another command: a FAILED FOLLOWER line" '^FAILED FOLLOWER PID 8001: stop PID 8001: identity changed'
if [ ! -e "$TMP/stop.log" ]; then ok "PID now shows another command: it was not stopped"; else no "PID now shows another command: stop log exists" "$(cat "$TMP/stop.log")"; fi
mk_fail
jq -nc --arg c "tail -f $FD/old.log" '[{pid:8001,ppid:1,name:"tail",command:$c,started:"2020-01-01T00:00:00"}]' > "$TMP/recheck.json"; export RPG_FACTORY_SWEEP_RECHECK_TABLE="$TMP/recheck.json"
sw --apply
has "PID with another start time (PID reuse): FAILED FOLLOWER line" '^FAILED FOLLOWER PID 8001:.*identity changed'
if [ ! -e "$TMP/stop.log" ]; then ok "PID with another start time: it was not stopped"; else no "PID with another start time: stop log exists" "$(cat "$TMP/stop.log")"; fi
mk_fail; echo '[]' > "$TMP/recheck.json"; export RPG_FACTORY_SWEEP_RECHECK_TABLE="$TMP/recheck.json"
sw --apply
has "PID gone before the stop: FAILED FOLLOWER line" '^FAILED FOLLOWER PID 8001:.*identity changed'
mk_fail; cp "$TMP/proc.json" "$TMP/recheck.json"; export RPG_FACTORY_SWEEP_RECHECK_TABLE="$TMP/recheck.json"
sw --apply
file_is "an unchanged identity in the re-check table: the PID is stopped" "$TMP/stop.log" "8001"
fi

if has_case workers; then
echo "--- workers: settled unreleased workers of plans with a live mapped session"
reset; lead p1 gw 5
plan_file p1 '{"tasks":[{"id":"gw","repo":"x","orca_run":"run:run_T"}]}'
plan_file p3 '{"tasks":[{"id":"zz","repo":"x","orca_run":"run:run_OTHER"}]}'
jq -nc --argjson b "$(jq -nc '{dispatchId:"ctx_live",runId:"run_T",workerState:"succeeded",dispatchStatus:"completed",terminalState:"active",resource:{releaseState:"active"},projection:{stage:{detail:"settled"}}}')" \
  '{workers:[$b],page:{hasMore:false,nextCursor:null}}' > "$OD/workers.json"
commit
sw
rc_is "unreleased worker: exit 1" 1
has "unreleased worker: WORKER finding with the run and dispatch" '^WORKER  p1/gw: run run_T dispatch ctx_live settled'
if grep -q -- '--run run_T' "$TMP/orca.log" && ! grep -q -- 'run_OTHER' "$TMP/orca.log"; then ok "workers: only the plan with a live mapped session is asked (run_T, not run_OTHER)"; else no "workers: worker-list calls" "$(cat "$TMP/orca.log")"; fi
reset; lead p1 gw 5; plan_file p1 '{"tasks":[{"id":"gw","repo":"x","orca_run":"run:run_T"}]}'; rm -f "$TMP/plans/p1.json"; commit
sw
rc_is "plan file unreadable: exit 0" 0
has "plan file unreadable: NOT_AVAILABLE, no finding" '^INFO  workers of p1 NOT_AVAILABLE: plan file cannot be read'
reset; lead p1 gw 5; plan_file p1 '{"tasks":[{"id":"gw","repo":"x","orca_run":"run:run_T"}]}'; commit
export FAKE_ORCA_FAIL=workers
sw
rc_is "worker-list fails: exit 0" 0
has "worker-list fails: NOT_AVAILABLE, no finding" '^INFO  workers of p1 run run_T NOT_AVAILABLE'
unset FAKE_ORCA_FAIL
reset; chat owner-chat 5; plan_file p3 '{"tasks":[{"id":"zz","repo":"x","orca_run":"run:run_OTHER"}]}'; commit
sw
if ! grep -q 'worker-list' "$TMP/orca.log"; then ok "workers: a plan with no live mapped session costs no worker-list call"; else no "workers: worker-list was called" "$(cat "$TMP/orca.log")"; fi
fi

if has_case sources-unavailable; then
echo "--- sources-unavailable: NOT_AVAILABLE, exit 0, no finding, no crash"
reset; lead p1 gw 120; done_task p1 gw; commit
export FAKE_ORCA_FAIL=all RPG_FACTORY_PROCESS_TABLE=none RPG_FACTORY_STATE_DIR="$TMP/no-such-state"
sw --apply
rc_is "every source fails: exit 0" 0
has "every source fails: terminals NOT_AVAILABLE" 'terminals NOT_AVAILABLE'
has "every source fails: memory NOT_AVAILABLE" 'memory NOT_AVAILABLE'
has "every source fails: processes NOT_AVAILABLE" 'processes NOT_AVAILABLE'
has "every source fails: state NOT_AVAILABLE" 'state NOT_AVAILABLE'
has "every source fails: host memory NOT_AVAILABLE" 'host memory NOT_AVAILABLE'
hasnt "every source fails: no finding" '^(SESSION|WORKER|FOLLOWER)'
has "every source fails: the sweep says so" 'No SESSION, WORKER or FOLLOWER finding'
log_is "every source fails: --apply ran nothing" ""
sw --json
rc_is "every source fails (json): exit 0" 0
jq_is "every source fails (json): no findings" '.findings | length' 0
jq_is "every source fails (json): every source is NOT_AVAILABLE with a reason" '[.sources[] | select(.state=="NOT_AVAILABLE" and (.reason | length) > 0)] | length' 4
jq_is "every source fails (json): the host is NOT_AVAILABLE" '.host.state' NOT_AVAILABLE
reset; lead p1 gw 120; done_task p1 gw; commit; export FAKE_ORCA_FAIL=memory
sw
rc_is "memory unavailable: exit 0" 0
hasnt "memory unavailable: no SESSION finding (the terminal cannot be mapped)" '^SESSION'
has "memory unavailable: the mapping is NOT_AVAILABLE" '^INFO  session mapping NOT_AVAILABLE: orca diagnostics memory'
unset FAKE_ORCA_FAIL
reset; lead p1 gw 120; done_task p1 gw; commit; export RPG_FACTORY_PROCESS_TABLE=none
sw
rc_is "process table unavailable: exit 0" 0
hasnt "process table unavailable: no SESSION finding" '^SESSION'
has "process table unavailable: the mapping is NOT_AVAILABLE" '^INFO  session mapping NOT_AVAILABLE: the process table'
has "process table unavailable: processes NOT_AVAILABLE" 'processes NOT_AVAILABLE'
reset; lead p1 gw 120; done_task p1 gw; commit; export FAKE_ORCA_FAIL=terminals
sw
rc_is "terminal list unavailable: exit 0" 0
hasnt "terminal list unavailable: no SESSION finding" '^SESSION'
has "terminal list unavailable: terminals NOT_AVAILABLE" 'terminals NOT_AVAILABLE'
unset FAKE_ORCA_FAIL
fi

if has_case json; then
echo "--- json: schema rpg-factory.pipeline-sweep/1, host, plans, exit codes"
reset; MEM_TOTAL=34359738368; MEM_AVAIL=8589934592
lead p1 gw 60 400000000; done_task p1 gw; lead p2 srv 5 900000000; chat owner-chat 600 100000000
tree wk 30 200000000 claude.exe "claude \"--\" \"You are a worker started by Orca. Run orca orchestration brief --dispatch ctx_w1\""; commit
sw --json
rc_is "json with a finding: exit 1" 1
jq_is "json: schema" '.schema' 'rpg-factory.pipeline-sweep/1'
jq_is "json: host total and available" '.host | [.total, .available] | join(",")' '34359738368,8589934592'
jq_is "json: live agent sessions" '.live_sessions' 4
jq_is "json: memory per plan, largest first, mapped workers under workers, unmapped under other" '.plans | map(.plan + "=" + (.memory | tostring)) | join(",")' 'p2=900000000,p1=400000000,workers=200000000,other=100000000'
jq_is "json: sessions per plan" '.plans | map(.sessions) | join(",")' '1,1,1,1'
jq_is "json: options echo the defaults" '.options | [(.idle_minutes | floor), (.stale_hours | floor), .remote] | join(",")' '10,2,false'
jq_is "json: every source is OK" '[.sources[] | .state] | unique | join(",")' OK
jq_is "json: findings and info are arrays" '[(.findings | type), (.info | type)] | join(",")' 'array,array'
jq_is "json without --apply: no result key on a finding" '[.findings[] | has("result")] | any' false
sw --json --idle-minutes 120 --stale-hours 9
jq_is "json: options echo the given values" '.options | [(.idle_minutes | floor), (.stale_hours | floor)] | join(",")' '120,9'
rc_is "json with no finding: exit 0" 0
sw
has "text: host memory line" '^Sweep: host memory 32\.0 GiB total, 8\.0 GiB available; 4 live agent session\(s\)'
has "text: PLAN lines, largest first" '^PLAN  p2: 1 session\(s\), .*'
has "text: the unmapped sessions are under other" '^PLAN  other: 1 session\(s\)'
has "text: the mapped worker sessions are under workers" '^PLAN  workers: 1 session\(s\)'
sw --idle-minutes -1
if [ "$RC" = 2 ]; then ok "a negative --idle-minutes is a usage error (exit 2)"; else no "a negative --idle-minutes: exit $RC, expected 2" "$OUT"; fi
fi

if has_case exited; then
echo "--- exited: terminals Orca reports as exited are INFO only"
reset; exited_term dead-one; exited_term dead-two; commit
sw --apply
rc_is "exited terminals: exit 0" 0
has "exited terminals: the count and the close forms" '^INFO  2 terminal\(s\) Orca reports as exited: orca terminal close --terminal term_dead-one; orca terminal close --terminal term_dead-two$'
hasnt "exited terminals: no finding" '^(SESSION|WORKER|FOLLOWER)'
log_is "exited terminals: --apply closed none of them" ""
fi

if has_case no-git; then
echo "--- no-git: the sweep runs no git command (a fake git on PATH logs every call)"
reset; lead p1 gw 60; done_task p1 gw
plan_file p1 '{"tasks":[{"id":"gw","repo":"x","orca_run":"run:run_T"}]}'
: > "$FAKE_GIT_LOG"; commit
sw; sw --json; sw --apply; sw --remote
if [ ! -s "$FAKE_GIT_LOG" ]; then ok "no git command in four sweeps (plain, --json, --apply, --remote)"; else no "git was called" "$(cat "$FAKE_GIT_LOG")"; fi
if ! grep -qE 'cleanup|status' "$TMP/orca.log" 2>/dev/null; then ok "no per-plan status or cleanup call to orca"; else no "orca log" "$(cat "$TMP/orca.log")"; fi
fi

echo
echo "$pass passed, $fail failed"
[ "$fail" -eq 0 ]
