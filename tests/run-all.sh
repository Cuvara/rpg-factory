#!/usr/bin/env bash
# run-all.sh — every local validation for the plugin. Read-only against the workspace.
# Prints one line per check and a final count. Exits 0 when at least one check passed and none failed; exits 1 when
# anything failed or nothing passed, except one shape: an affected run with a base (--affected or --base resolved one,
# --inline-only, --workspace-only --base) where no check ran and every skip is a not-affected skip prints
# 'run-all: nothing the change reaches: no check ran (not affected: N)' after the summary, then
# 'run-all: exit 6 = NOT_RUN: no evidence; run without --base (or with --only-suites) for a verdict', and exits 6.
# Exit codes: 0 pass, 1 fail, 2 misuse, 3 busy (--no-wait), 4 duplicate run, 5 --attach without a result record,
# 6 NOT_RUN (the change reaches no check: no evidence, never a pass).
# Dead parallel workers fail with buffered output; added branch/worktree config sections warn, other mutations fail.
# A WARN is counted: the summary reads "..., S skipped, W warned" only when W > 0; the exit code ignores it. RETRY lines
# a passing suite printed (a flaky step it retried) are shown under its PASS line; they are no failure.
#
# Usage: tests/run-all.sh [-j N] [--no-workspace] [--no-claude] [--release] [--affected [--base REF [--within L]]]
#                         [--inline-only] [--only-suites L [--only-cases C]] [--workspace-only [--base REF]]
#                         [--reuse] [--no-reuse] [--no-wait] [--list-suites] [--attach] [--last-result [--checkout DIR]]
#   -j N, --jobs N  run up to N independent suites at once (default 1). Lines print in the -j 1 order with the
#                   same count and exit code. Read-only live-workspace checks (runl, block) run one at a time
#                   next to the fixture suites; run1 suites (shared git config guard, installed plugin, claude
#                   validate) run alone. Ends with the wall time.
#   --affected      run only the suites the change touches (tests/affected.py: files changed since
#                   merge-base(REF|origin/main|main) plus untracked); the cheap inline checks (JSON parse,
#                   executable bits, suite registration, manifest and wording greps, resolver and fixture checks)
#                   always run. Suite registration: every tests/*.test.sh has a run line here or a SUITE_EXEMPT entry
#                   (with its reason); an exemption for a missing or registered file fails too.
#                   For iteration and task QA; the full run (no --affected, no --only-suites) is integration
#                   QA's gate before a PR (once per batch, not each task's) and runs for --release.
#                   With --affected or --only-suites, a check that runs a script outside a suite line (the live
#                   blocks: scripts/checks/skill-citations.py, scripts/factory-context.sh, and in the live checks
#                   scripts/checks/pin-status.py, pin-plan.py, package-ready.py, netcode-headless.sh) is selected
#                   like a suite by that script path, else it counts as not affected.
#                   When the change reaches no check at all (0 passed, 0 failed, every skip not affected) the run
#                   prints the 'nothing the change reaches' line and the 'exit 6 = NOT_RUN' line and exits 6: no
#                   evidence, never a pass; a skip for another reason (a missing tool) or no base keeps the rule that
#                   0 passes exit 1. Such a run publishes no suite PASS record.
#                   Suites with a case map receive --case A,B for only the affected cases (shown in results).
#                   An explicit --only-suites name runs all its cases unless --only-cases gives it a subset. Case
#                   subsets never publish suite PASS records (a full-suite PASS record still satisfies one).
#                   Selection needs python3: when it cannot run (not on PATH, or the Microsoft Store stub that Git Bash
#                   finds on Windows), --affected prints the reason and exits 2 before any suite, lock or slot instead
#                   of widening to every suite. A full run never probes python3.
#   --within L      (also --within=L; needs --affected, normally with --base REF) the scoped selection for task QA: only the
#                   comma-separated suites and gated scripts L run (the names --only-suites accepts), each with only its
#                   affected cases (--case, as --affected passes them; ALL cases when the change reaches it without a case
#                   map or tests/affected.py is unsure). A named suite the change does not reach still runs, with all its
#                   cases: it is the task's explicit check. The suites and gated scripts the change selects outside L do not
#                   run (they count as not affected, CI runs them) and one line before the checks names them:
#                   'left to CI: N suites (a, b)' ('left to CI: no base ...' without a base: only L runs). The inline checks
#                   (JSON parse, bash -n, py_compile, jq compile, executable bits, suite registration, manifest and wording
#                   greps, resolver and fixture checks) keep the --affected rule. The repo-wide enforcement lines (English-only, Portable-paths and
#                   Workspace readers, scripts/checks/english-only.py, portable-paths.py and workspace-readers.sh: seconds each,
#                   reached by every change that touches what they scan) run too whenever the change reaches them, so a breach
#                   fails task QA; without a base they do not run (only L does).
#                   A targeted run (no full-run lock or record, takes a test slot).
#                   Conflicts (exit 2) with --only-suites, --only-cases, --inline-only, --release, --workspace-only,
#                   --list-suites; exit 2 without --affected.
#   --inline-only   run only the inline checks (JSON parse, bash -n, py_compile, jq compile, executable bits, suite
#                   registration, manifest and wording greps, resolver and fixture checks): exactly --affected with an empty changed list,
#                   so every suite and gated script counts as not affected and affected.py is never asked. A targeted
#                   run (no full-run lock or record, takes a test slot). For a PR that selects no suite (scripts/ci-plan.py).
#                   Conflicts (exit 2) with --affected, --base, --only-suites, --within, --release, --workspace-only,
#                   --list-suites.
#   --reuse         reuse a clean PASS full-run record for the same tree and coverage flags
#   --no-wait       exit 3 when the full-run lock or every targeted test slot is busy
#   --attach        if the same checkout and arguments already hold a live test slot, wait for its result and
#                   return its exit status; exit 5 when the holder ended (or died) without a result record.
#                   Without this flag a duplicate exits 4 before running any check.
#                   --no-wait and --attach are ignored when comparing arguments; all other arguments keep their order.
#   --last-result   read-only: print this checkout's newest persistent result (exit 0), or say none exists (exit 1).
#                   Also show live slots or a full run for this checkout; no check, lock or slot is started.
#                   The record keeps the last 40 output lines of each failure, printed indented under its FAILED line.
#   --checkout DIR  checkout to inspect with --last-result (default: this checkout); requires --last-result.
#   --only-suites L run comma-separated suite paths, unioned with --affected (no full-run lock); a path may also
#                   be a gated script above (e.g. scripts/checks/netcode-headless.sh). A name that is not in
#                   --list-suites (no run line runs it, e.g. tests/orca-wait.test.sh) exits 2, naming each one;
#                   so does a release-only suite (tests/installed-safety.sh) without --release.
#   --only-cases C  (also --only-cases=C) give the one --only-suites suite the comma-separated case subset C: the suite
#                   gets --case C as --affected passes it (results show "(cases C)", no suite PASS record). ALL or an
#                   empty C runs every case (a normal run and record). For CI (scripts/ci-plan.py plans the cases).
#                   Exits 2 before any check without exactly one --only-suites name, for a suite without a case map
#                   ('# case-map:' header lines, tests/affected.py case_map), for a case the map does not name, and
#                   with --release or --inline-only.
#   --list-suites   print every suite and gated script path the current flags can select (one per line, exactly
#                   the names --only-suites accepts, in run order; release-only suites only with --release) and
#                   exit 0; runs no check, takes no lock
#   --no-reuse      force suites to run instead of reusing matching input PASS records
#   --release       the installed plugin must equal the source (install-status CURRENT), the source
#                   must be committed, and tests/installed-safety.sh must pass against the installed hooks
#   --workspace-only run only checks requiring the live workspace or Claude; conflicts with --no-workspace and --release.
#                   With --base REF (integration QA) it runs only the workspace checks the change reaches: each is gated like
#                   a suite (tests/affected.py WORKSPACE_INPUTS; unsure or a global input runs it), the two `claude plugin
#                   validate` lines by the key claude-plugin-validate; the others count as not affected. It takes no test slot.
#                   Without --base every workspace check runs; --release always runs everything.
#   --no-workspace  skip checks that need the RPG MMO workspace on disk
#   --no-claude     skip `claude plugin validate`
#   Targeted runs (--affected / --only-suites / --inline-only) share RPG_FACTORY_TEST_SLOTS machine-wide slots (default 2;
#                   0 disables the cap), under the persistent state directory's locks/run-all-slots/<n>.
#                   Busy slots queue with a wait message; dead holders are reclaimed. Full runs keep their own lock.
#   Timings: every suite that ran (not a reused PASS record, a syntax line, or a block and the run lines inside it)
#                   records its wall seconds in <persistent state dir>/run-all/timings.json, JSON Lines, one object
#                   per suite path ({"suite", "seconds", "rc", "cases": "A,B" or null, "head", "date"}, sorted by
#                   suite); a suite run again replaces its line, the other suites' lines stay. Estimates only: it never
#                   changes a count, a line, the exit code or suite reuse, and a timings error is ignored. Concurrent
#                   runs merge under the lock dir <persistent state dir>/locks/run-all-timings (waited for at most
#                   10 s, then the write is skipped; a lock older than 60 s or held by a dead pid is taken over).
#   Per-check durations: the result record (rpg-factory.run-all-result/1) holds `durations`, a list of {"name", "seconds",
#                   "status"} in run order, one entry per run/runl/runp/run1 line (not the bash -n, py_compile, json and jq
#                   compile lines, nor a line inside a block) and per block (named "block <function>"); status is pass, fail
#                   or skip. A suite reused from a PASS record has no entry (it did not run). The summary prints the five
#                   slowest after the wall time line ('slowest checks:'). Also an interrupted run's record holds the
#                   checks that ended before it.
set -uo pipefail
RUNALL_ARGV=("$@")   # preserve the caller's arguments before parsing shifts them
. "$(dirname "${BASH_SOURCE[0]}")/../scripts/lib/compat.sh"
. "$(dirname "${BASH_SOURCE[0]}")/../scripts/lib/workspace.sh"
. "$(dirname "${BASH_SOURCE[0]}")/../scripts/lib/gitcfg-guard.sh"

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && { pwd -W 2>/dev/null || pwd; })"
cd "$ROOT" || exit 1
RUNALL_SELF="$ROOT/tests/run-all.sh"   # the run lines --list-suites reads (stand-in plans set RUNALL_SUITES_FROM)
RELEASE_ONLY="tests/installed-safety.sh"   # run only with --release: --list-suites omits them, --only-suites rejects them without it
# tests/*.test.sh files with no run line on purpose (the suite registration inline check), one reason per entry:
SUITE_EXEMPT="tests/orca-wait.test.sh"   # run nested by tests/parallel-policy.test.sh (case-map orca-wait)
use_ws=true; use_claude=true; release=false; affected=false; base=""; jobs=1; reuse=false; no_wait=false; suite_reuse=true; only_suites=""
list_only=false; workspace_only=false; inline_only=false; base_given=false; affected_given=false
only_cases=""; only_cases_given=false; within=""; within_given=false; ws_scoped=false
attach=false; last_result=false; result_checkout=""; checkout_given=false
RUNALL_ARGS=""
for runall_arg in "${RUNALL_ARGV[@]}"; do
  case "$runall_arg" in --no-wait|--attach) continue ;; esac
  printf -v runall_quoted '%q' "$runall_arg"
  RUNALL_ARGS+="${RUNALL_ARGS:+ }$runall_quoted"
done
while [ $# -gt 0 ]; do
  case "$1" in --workspace-only) workspace_only=true ;; -h|--help) sed -n '1{/^#!/d;}; /^set -uo pipefail/q; /^#/p' "$RUNALL_SELF"; exit 0 ;; --no-workspace) use_ws=false ;; --no-claude) use_claude=false ;; --release) release=true ;;
    --reuse) reuse=true ;; --no-wait) no_wait=true ;; --no-reuse) suite_reuse=false ;;
    --only-suites) only_suites="${2:-}"; [ -n "$only_suites" ] || { echo "run-all: --only-suites needs a list" >&2; exit 2; }; shift ;;
    --only-suites=*) only_suites="${1#--only-suites=}"; [ -n "$only_suites" ] || { echo "run-all: --only-suites needs a list" >&2; exit 2; } ;;
    --only-cases) only_cases="${2:-}"; only_cases_given=true; [ $# -lt 2 ] || shift ;;
    --only-cases=*) only_cases="${1#--only-cases=}"; only_cases_given=true ;;
    --within) within="${2:-}"; within_given=true; [ $# -lt 2 ] || shift ;;
    --within=*) within="${1#--within=}"; within_given=true ;;
    --list-suites) list_only=true ;;
    --attach) attach=true ;; --last-result) last_result=true ;;
    --checkout) result_checkout="${2:-}"; checkout_given=true; [ -n "$result_checkout" ] || { echo 'run-all: --checkout needs a directory' >&2; exit 2; }; shift ;;
    --affected) affected=true; affected_given=true ;; --base) base="${2:-}"; base_given=true; shift ;;
    --inline-only) inline_only=true ;;
    -j|--jobs) jobs="${2:-}"; shift ;; -j*) jobs="${1#-j}" ;; --jobs=*) jobs="${1#--jobs=}" ;; *) sed -n '1{/^#!/d;}; /^set -uo pipefail/q; /^#/p' "$RUNALL_SELF" >&2; exit 2 ;; esac
  shift
done
if $checkout_given && ! $last_result; then echo 'run-all: --checkout requires --last-result' >&2; exit 2; fi
if $workspace_only && { ! $use_ws || $release; }; then
  echo "run-all: --workspace-only conflicts with --no-workspace and --release" >&2; exit 2
fi
if $within_given; then   # the scoped selection: only the named suites run (task QA, with --affected --base)
  conflicts=""
  [ -z "$only_suites" ] || conflicts+=", --only-suites"; $only_cases_given && conflicts+=", --only-cases"; $inline_only && conflicts+=", --inline-only"
  $release && conflicts+=", --release"; $workspace_only && conflicts+=", --workspace-only"; $list_only && conflicts+=", --list-suites"
  [ -z "$conflicts" ] || { echo "run-all: --within conflicts with ${conflicts#, }" >&2; exit 2; }
  [ -n "$within" ] || { echo "run-all: --within needs a list" >&2; exit 2; }
  $affected_given || { echo "run-all: --within requires --affected" >&2; exit 2; }
fi
if $workspace_only && $base_given; then ws_scoped=true; affected=true; fi   # only the workspace checks the change reaches
if $inline_only; then   # --inline-only is --affected with an empty changed list: a targeted run of the inline checks only
  conflicts=""
  $affected_given && conflicts+=", --affected"; $base_given && conflicts+=", --base"; [ -z "$only_suites" ] || conflicts+=", --only-suites"
  $only_cases_given && conflicts+=", --only-cases"
  $release && conflicts+=", --release"; $workspace_only && conflicts+=", --workspace-only"; $list_only && conflicts+=", --list-suites"
  [ -z "$conflicts" ] || { echo "run-all: --inline-only conflicts with ${conflicts#, }" >&2; exit 2; }
  affected=true
fi
if $only_cases_given; then   # a case subset for the one --only-suites suite (its case map is checked in runall_prepare)
  if $release; then echo "run-all: --only-cases conflicts with --release (a release runs every case)" >&2; exit 2; fi
  [ -n "$only_suites" ] || { echo "run-all: --only-cases needs --only-suites with exactly one suite" >&2; exit 2; }
  case "$only_suites" in *,*) echo "run-all: --only-cases needs exactly one --only-suites name, got '$only_suites'" >&2; exit 2 ;; esac
  [ "$only_cases" != ALL ] || only_cases=""   # ALL or empty: every case, no --case argument
fi
case "$jobs" in ''|*[!0-9]*|0*) echo "run-all: -j/--jobs needs a positive integer, got '$jobs'" >&2; exit 2 ;; esac
t_start=$(date +%s)
AFF=""
if $inline_only && ! $last_result; then
  AFF=$(mktemp_win)/changed.txt; : > "$AFF"
  echo "inline-only mode: inline checks only, no suite and no gated script runs"
elif $affected && ! $release && ! $last_result; then
  # Without a working python3 affected.py cannot select, and the fallback below would widen the run to every suite:
  # fail loudly instead (Git Bash on Windows may find the Microsoft Store stub, which prints a hint and exits 9009).
  py_why=""
  if ! command -v python3 >/dev/null 2>&1; then py_why="not found on PATH"
  else
    py_out=$(python3 -B -c 'import sys' 2>&1 < /dev/null); py_rc=$?
    if [ "$py_rc" -ne 0 ]; then
      py_why=$(printf '%s\n' "$py_out" | sed -n '/[^[:space:]]/{s/\r$//;p;q;}')
      [ -n "$py_why" ] || py_why="exit status $py_rc"
    fi
  fi
  if [ -n "$py_why" ]; then
    echo "run-all: --affected needs python3 to select suites, and python3 cannot run: $py_why" >&2; exit 2
  fi
  AFF=$(mktemp_win)/changed.txt
  if python3 -B "${RUNALL_AFFECTED_PY:-tests/affected.py}" changed ${base:+"$base"} > "$AFF"; then echo "affected mode: $(wc -l < "$AFF" | tr -d ' ') changed file(s)"
  elif [ -n "$only_suites" ]; then echo "affected mode: no base, running only --only-suites $only_suites"; rm -rf "${AFF%/*}"; AFF=""
  elif $within_given; then echo "affected mode: no base, running only --within $within"; rm -rf "${AFF%/*}"; AFF=""
  else echo "affected mode: no base, running everything"; rm -rf "${AFF%/*}"; AFF=""; fi
fi

pass=0; fail=0; skip=0; warn=0; naff=0; cleanup=(); failures=(); failure_tails=(); GITCFG_KEEP=""
STATE=""; LOCK=""; LOCK_TOKEN=""; TREE=""; HEAD_SHA=""; CLEAN_START=false
SLOT=""; SLOT_TOKEN=""
RESULT=""; RESULT_DIR=""; RESULT_STARTED=""; RESULT_WINPID=""; RESULT_ADMITTED=false
HASHES=(); HASH_SUITES=(); CACHE_PATHS=(); CACHE_BEFORE=""
# slot_progress <check> <result>: while this run holds a test slot, keep $SLOT/progress current so `factory-pipeline.py
# status` can tell a live run from an orphan. One key=value per line (updated UTC, check, result, passed, failed), written
# to a temp file and renamed over it; a failed write never fails the run. Parent shell only (a block job has its own
# counters), and no slot (full run, cap 0) means no file. The check name loses its trailing " [Ns]" timing.
slot_progress() {
  [ -n "$SLOT_TOKEN" ] && [ -z "${IN_BLOCK:-}" ] || return 0
  local c=${1% \[*s\]} tmp="$SLOT/progress.tmp.$$"
  c=${c//$'\r'/}; c=${c//$'\n'/ }
  { printf 'updated=%s\ncheck=%s\nresult=%s\npassed=%s\nfailed=%s\n' "$(date -u +%Y-%m-%dT%H:%M:%SZ)" "$c" "$2" "$pass" "$fail" > "$tmp" \
      && mv -f "$tmp" "$SLOT/progress"; } 2>/dev/null || rm -f "$tmp" 2>/dev/null || :
  return 0
}
_ok()   { pass=$((pass + 1)); echo "PASS  $1"; slot_progress "$1" PASS; }
# failure_tails keeps, in step with failures, the last 40 detail lines of each failure ("" without detail) for the
# result record, so a failed suite's output survives a run whose terminal is gone.
_bad()  { failures+=("$1"); fail=$((fail + 1)); echo "FAIL  $1"; failure_tails+=("")
  if [ -n "${2:-}" ]; then echo "$2" | sed 's/^/      /'; failure_tails[${#failure_tails[@]}-1]=$(tail -n 40 <<<"$2"); fi
  slot_progress "$1" FAIL; }
_skp()  { skip=$((skip + 1)); echo "SKIP  $1 ($2)"; slot_progress "$1" SKIP; }
_note() { echo "$1"; }
# A WARN is counted apart (never a pass or a fail, the exit code ignores it) and shown in the summary only when non-zero.
_wrn()  { warn=$((warn + 1)); echo "WARN  $1"; [ -n "${2:-}" ] && echo "$2" | sed 's/^/      /'; }
# retry_lines <printer> <suite output>: the RETRY lines a suite printed (a flaky-step retry it survived), through
# <printer> (note at -j 1, _note in the ordered queue), indented under the suite's PASS line. They are no failure:
# the suite passed, so its PASS record is published as before.
retry_lines() {
  local l
  while IFS= read -r l; do
    l=${l%$'\r'}
    case "$l" in "RETRY "*) "$1" "      $l" ;; esac
  done <<<"$2"
}
# Suites read /dev/null, never the caller's stdin. -j 1: every line prints when its check ends. -j N: suites are
# queued and started in the background (at most N at a time: live-lane suites first, one at a time, one slot for the
# earliest queued suite, then the SLOW ones, then the rest in order; output buffered in $QD). Every line - suite results and inline checks alike - waits
# in the queue until the lines before it are out, so the output order, the count and the exit code are those of -j 1.
QD=""; qn=0; qnext=0; nrun=0; nlive=0; nord=0; QK=(); QM=(); QX=(); QC=(); QS=(); QN=(); QL=(); QA=(); QP=(); QT=(); QTC=(); QR=(); PEND=()
# timing_add <suite path> <seconds> <rc> [<case list>]: one suite that ran, for timings_write (four fields per suite)
TIMINGS=()
timing_add() { TIMINGS+=("$1" "$2" "$3" "${4:-}"); }
# per-check durations for the result record and the slowest-checks lines (flat: name, seconds, status per check, in run
# order). dur_mark before the check's own pass/fail/skip lines are counted, dur_add <name> <seconds> after them: the
# status is read from the counters (fail beats pass; only skips: skip). Every path runs in the parent shell, so at -j N
# the seconds a background job measured arrive through the queue (flush).
DURATIONS=(); DUR_P=0; DUR_F=0; DUR_S=0
dur_mark() { DUR_P=$pass; DUR_F=$fail; DUR_S=$skip; }
dur_add() {
  local st=pass
  if [ "$fail" -gt "$DUR_F" ]; then st=fail; elif [ "$pass" -eq "$DUR_P" ] && [ "$skip" -gt "$DUR_S" ]; then st=skip; fi
  DURATIONS+=("$1" "$2" "$st")
}
# runall_slowest: the five slowest checks (seconds, name), longest first; nothing when no check was timed
runall_slowest() {
  local i tab=$'\t'
  [ "${#DURATIONS[@]}" -gt 0 ] || return 0
  echo "slowest checks:"
  for ((i = 0; i < ${#DURATIONS[@]}; i += 3)); do printf '%s\t%s\n' "${DURATIONS[i+1]}" "${DURATIONS[i]}"; done \
    | sort -s -t "$tab" -k1,1nr | head -n 5 | while IFS="$tab" read -r secs name; do echo "  ${secs}s  $name"; done
}
# the longest suites (Windows, -j 1), started early so none of them is the tail of the parallel phase
SLOW="tests/parallel-policy.test.sh tests/git-guard.test.sh tests/run-checks.test.sh tests/routing-golden.test.sh
      tests/check-registry.test.sh tests/checks-candidate.test.sh tests/factory-status.test.sh tests/new-skill.test.sh
      tests/devtools.test.sh tests/domains.test.sh tests/assetgen.test.sh testlab/tests/test_lab.py"
runall_cleanup() {
  local runall_rc=$? pid   # capture the original status before any cleanup command
  # The record path is the last line of the output (also after a signal), so a caller that keeps only the tail can find
  # the FAIL blocks. Printed only when the record exists; result_write itself stays silent.
  if $RESULT_ADMITTED && result_write "$runall_rc" >/dev/null 2>&1 && [ -n "$RESULT" ] && [ -f "$RESULT" ]; then
    echo "run-all: result record $RESULT (FAIL blocks: tests/run-all.sh --last-result)"
  fi
  for pid in $(jobs -p); do kill "$pid" 2>/dev/null || :; done
  [ -z "$QD" ] || rm -rf "$QD"
  [ -z "$AFF" ] || rm -rf "${AFF%/*}"
  # every exit (also --list-suites, a --reuse hit, --no-wait, an unknown suite) removes the config copy, except after a
  # shared-config FAIL, whose message names the copy
  [ -z "${GITCFG_COPY:-}" ] || [ -n "$GITCFG_KEEP" ] || rm -f "$GITCFG_COPY"
  if [ -n "$LOCK_TOKEN" ] && [ "$(cat "$LOCK/owner" 2>/dev/null)" = "$LOCK_TOKEN" ]; then
    rm -f "$LOCK/owner" "$LOCK/pid" "$LOCK/checkout" "$LOCK/started" "$LOCK/winpid" "$LOCK/args" "$LOCK/record"
    rmdir "$LOCK" 2>/dev/null || :
  fi
  if [ -n "$SLOT_TOKEN" ] && [ "$(cat "$SLOT/owner" 2>/dev/null)" = "$SLOT_TOKEN" ]; then
    rm -f "$SLOT/owner" "$SLOT/pid" "$SLOT/checkout" "$SLOT/started" "$SLOT/winpid" "$SLOT/args" "$SLOT/record" "$SLOT/progress" "$SLOT"/progress.tmp.*
    rmdir "$SLOT" 2>/dev/null || :
  fi
  return "$runall_rc"
}
[ "$jobs" -gt 1 ] && ! $last_result && QD=$(mktemp_win)
trap runall_cleanup EXIT
trap 'exit 130' INT
trap 'exit 143' TERM
trap 'exit 129' HUP
queue() { # kind message [detail]
  if [ -z "$QD" ]; then "_$1" "$2" "${3:-}"; return; fi
  QK[qn]=$1; QM[qn]=$2; QX[qn]=${3:-}; qn=$((qn + 1)); flush
}
ok()   { queue ok "$@"; }
bad()  { queue bad "$@"; }
skp()  { queue skp "$@"; }
wrn()  { queue wrn "$@"; }
note() { queue note "$1"; }
worker_result() { # synthesize a failure only for a started worker that exited without publishing its result
  local i=$1 pid=${QP[$1]:-}
  if [ ! -f "$QD/$i.res" ] && [ -n "$pid" ] && ! kill -0 "$pid" 2>/dev/null; then
    # The worker publishes by rename: it may have finished between the first test and kill -0.
    [ -f "$QD/$i.res" ] && return 0
    printf '\nsuite worker died without a result (pid %s)\n' "$pid" >> "$QD/$i.out"
    printf '137 0\n' > "$QD/$i.res"
  fi
}
flush() { # print the queue up to the first suite still running
  local i st secs suite_out
  while [ "$qnext" -lt "$qn" ]; do
    i=$qnext
    if [ "${QK[i]}" = job ]; then
      worker_result "$i"
      [ -f "$QD/$i.res" ] || return 0
      read -r st secs < "$QD/$i.res"
      [ -z "${QT[i]:-}" ] || timing_add "${QT[i]}" "$secs" "$st" "${QTC[i]:-}"
      dur_mark
      if [ "$st" = 137 ] && grep -q 'suite worker died without a result' "$QD/$i.out"; then _bad "${QM[i]} [${secs}s]" "$(cat "$QD/$i.out")"
      elif [ -n "${QX[i]}" ]; then "${QX[i]}" "$st" "$(cat "$QD/$i.out")" "${QM[i]}"
      elif [ "$st" = 0 ]; then
        suite_out=$(cat "$QD/$i.out"); suite_cache_pass "${QN[i]}" "$suite_out"; _ok "${QM[i]} [${secs}s]"; retry_lines _note "$suite_out"
      else _bad "${QM[i]} [${secs}s]" "$(cat "$QD/$i.out")"; fi
      if [ -n "${QR[i]:-}" ]; then   # a block entry is named after its function
        if [ "${QX[i]}" = replay ]; then dur_add "block ${QM[i]}" "$secs"; else dur_add "${QM[i]}" "$secs"; fi
      fi
      rm -f "$QD/$i.res" "$QD/$i.out"
    else "_${QK[i]}" "${QM[i]}" "${QX[i]}"; fi
    unset 'QK[i]' 'QM[i]' 'QX[i]' 'QC[i]' 'QS[i]' 'QN[i]' 'QL[i]' 'QA[i]' 'QP[i]' 'QT[i]' 'QTC[i]' 'QR[i]'; qnext=$((i + 1))
  done
}
running() { # sets nrun (started, not ended), nlive (of them in the live lane), nord (started as the in-order one)
  local i; nrun=0; nlive=0; nord=0
  for ((i = qnext; i < qn; i++)); do
    [ "${QK[i]}" = job ] && worker_result "$i"
    [ -n "${QL[i]:-}" ] && [ ! -f "$QD/$i.res" ] && { nrun=$((nrun + 1)); [ -n "${QA[i]:-}" ] && nlive=$((nlive + 1))
      [ "${QL[i]}" = o ] && nord=$((nord + 1)); }
  done
}
start() { # queue index [o: the in-order pick]
  QL[$1]=${2:-1}
  slot_progress "${QM[$1]}" running
  ( t0=$(date +%s); eval "${QC[$1]}" > "$QD/$1.out" 2>&1 < /dev/null; rc=$?; t1=$(date +%s)
    echo "$rc $((t1 - t0))" > "$QD/$1.tmp" && mv "$QD/$1.tmp" "$QD/$1.res" ) &
  QP[$1]=$!
}
pump() { # start queued suites while fewer than $jobs run: a live-lane one when none runs, the earliest queued one when
  # none of those runs (keeps the output moving), else SLOW first, else in order
  local i k pick kind
  while [ ${#PEND[@]} -gt 0 ]; do
    running; [ "$nrun" -lt "$jobs" ] || return 0
    pick=""; kind=""
    [ "$nlive" -eq 0 ] && for i in "${!PEND[@]}"; do [ -n "${QA[${PEND[i]}]}" ] && { pick=$i; break; }; done
    [ -n "$pick" ] || [ "$nord" -gt 0 ] || for i in "${!PEND[@]}"; do [ -z "${QA[${PEND[i]}]}" ] && { pick=$i; kind=o; break; }; done
    [ -n "$pick" ] || for k in $SLOW; do for i in "${!PEND[@]}"; do [ "${QS[${PEND[i]}]}" = "$k" ] && { pick=$i; break 2; }; done; done
    [ -n "$pick" ] || for i in "${!PEND[@]}"; do [ -z "${QA[${PEND[i]}]}" ] && { pick=$i; break; }; done
    [ -n "$pick" ] || return 0   # only live-lane suites left and one is running
    start "${PEND[pick]}" "$kind"; unset 'PEND[pick]'
  done
}
drain() { [ -n "$QD" ] || return 0; while pump; flush; [ "$qnext" -lt "$qn" ]; do sleep 0.2; done; }
# suite_of <args>: sets $s to the test or script file a run line executes (the unit tests/affected.py selects on)
suite_of() { local a; s=""; for a in "$@"; do case "$a" in tests/*|testlab/*|scripts/*) s=$a; return ;; esac; done; }
# run <name> <cmd...>: a suite; with -j N it runs in the background.
# runl <name> <cmd...>: a read-only suite against the live workspace: in the background, but never two at once.
# run1 <name> <cmd...>: a suite that must run alone (shared git config, installed plugin, `claude plugin validate`):
#   every queued suite ends first.
# runp <name> <post> <cmd...>: like run, but <post> <rc> <output> grades the result (with _ok/_bad/_skp).
# block <fn>: inline checks in function <fn> as one live-lane suite; its PASS/FAIL/SKIP lines are counted (replay).
run()  { _run bg "" "" "$@"; }
runl() { _run bg "" live "$@"; }
runp() { local name="$1" post="$2"; shift 2; _run bg "$post" "" "$name" "$@"; }
run1() { drain; _run fg "" "" "$@"; }
# A block's checks read the live workspace: LIVE_BLOCK keeps every run line inside it out of suite reuse (-j 1 and -j N).
block() {
  if [ -z "$QD" ]; then local LIVE_BLOCK=1 b0 b1; dur_mark; b0=$(date +%s); "$1"; b1=$(date +%s); dur_add "block $1" "$((b1 - b0))"
  else _run bg replay live "$1" in_block "$1"; fi
}
in_block() { ( QD=""; IN_BLOCK=1; LIVE_BLOCK=1; "$1"; echo "<end of block>" ); }   # inside the job: the checks print at once
IN_BLOCK=""; LIVE_BLOCK=""
# not_affected: count a check the change does not touch (inside a block job, a marker line replay counts)
not_affected() { if [ -n "$IN_BLOCK" ]; then echo "<not affected>"; else skip=$((skip + 1)); naff=$((naff + 1)); fi; }
# gated <script>: guard for a check that runs <script> outside a run/runl line (block or inline). In a full run or
# --release it always runs; with --affected / --only-suites only when <script> is listed or affected.
gated() { suite_selected "$1" && return 0; not_affected; return 1; }
# ws_gate <key>: gated, but only for --workspace-only --base (the scoped workspace run); every other run keeps the check
ws_gate() { $ws_scoped || return 0; gated "$1"; }
replay() { # rc output name: the lines a block printed, counted by their prefix
  local l done=""
  while IFS= read -r l; do
    case "$l" in "PASS  "*) pass=$((pass + 1)) ;; "WARN  "*) warn=$((warn + 1)) ;; "FAIL  "*) fail=$((fail + 1)); failures+=("${l#FAIL  }"); failure_tails+=("") ;; "SKIP  "*) skip=$((skip + 1)) ;;
      "<not affected>") skip=$((skip + 1)); naff=$((naff + 1)); continue ;;
      "<end of block>") done=1; continue ;; esac
    printf '%s\n' "$l"
  done <<<"$2"
  [ -n "$done" ] || _bad "checks block $3 ended early (rc=$1)"
}
_run() {
  local mode="$1" post="$2" lane="$3" name="$4"; shift 4; local out s t0 t1 n rc case_list=""
  suite_of "$@"
  # a syntax line is an inline check: --affected selects it by its file, --within does not limit it
  local kind="" dur=1
  case "$name" in 'bash -n:'*|'py_compile:'*|'json:'*|'jq compile:'*) kind=syntax; dur="" ;; esac
  if [ -n "$s" ] && ! suite_selected "$s" "$kind"; then not_affected; return; fi
  # Postprocessors can turn rc=0 into SKIP/FAIL, so they always grade fresh output.
  local cache_suite="$s" timed="$s"
  suite_cases_for "$s"; case_list=$suite_cases
  [ -z "$kind" ] || { cache_suite=""; case_list=""; timed=""; }
  # durations: every check line (a block is one entry), not the syntax lines nor the lines inside a block
  [ -z "$LIVE_BLOCK" ] || dur=""
  # timings: a block (replay) and the run lines inside one are not timed suites (in a -j N block job they could not be)
  [ "$post" != replay ] && [ -z "$LIVE_BLOCK" ] || timed=""
  # never reused: graded by a handler, live lane (runl, block), inside a block, or reading a workspace
  [ -z "$post$lane$LIVE_BLOCK" ] || cache_suite=""
  case " $* " in *" --no-history "*|*" RPG_FACTORY_WORKSPACE="*) cache_suite="" ;; esac
  [ -z "$case_list" ] || name="$name (cases $case_list)"
  if [ -z "$post" ] && suite_cache_hit "$cache_suite"; then ok "$name (reused $s inputs $suite_hash)"; return; fi   # no duration: it did not run
  # a case subset keeps its suite name (SLOW-first scheduling) but publishes no PASS record: it proved only some cases
  local publish=$cache_suite
  if [ -n "$case_list" ]; then set -- "$@" --case "$case_list"; publish=""; fi
  if [ -z "$QD" ] || [ "$mode" = fg ]; then
    slot_progress "$name" running
    if [ -n "$post" ]; then
      t0=$(date +%s); out=$("$@" 2>&1 < /dev/null); rc=$?; t1=$(date +%s)
      [ -z "$timed" ] || timing_add "$timed" "$((t1 - t0))" "$rc" "$case_list"
      [ -z "$dur" ] || dur_mark; "$post" "$rc" "$out"; [ -z "$dur" ] || dur_add "$name" "$((t1 - t0))"; return
    fi
    t0=$(date +%s)
    if out=$("$@" 2>&1 < /dev/null); then rc=0; else rc=$?; fi; t1=$(date +%s)
    [ -z "$timed" ] || timing_add "$timed" "$((t1 - t0))" "$rc" "$case_list"
    [ -z "$dur" ] || dur_mark
    if [ "$rc" -eq 0 ]; then suite_cache_pass "$publish" "$out"; ok "$name [$((t1 - t0))s]"; retry_lines note "$out"; else bad "$name [$((t1 - t0))s]" "$out"; fi
    [ -z "$dur" ] || dur_add "$name" "$((t1 - t0))"
    return
  fi
  n=$qn; printf -v "QC[$n]" '%q ' "$@"; QK[n]=job; QM[n]=$name; QX[n]=$post; QS[n]=$cache_suite; QN[n]=$publish; QA[n]=$lane; QT[n]=$timed; QTC[n]=$case_list; QR[n]=$dur; PEND+=("$n"); qn=$((qn + 1))
  pump; flush
}
# Classify conservatively: existing bytes must stay intact, and insertions must be whole new sections.
gitcfg_classify() { # before after -> PASS|WARN|FAIL (unreadable files fail)
  python3 -B - "$1" "$2" <<'PY'
import difflib
import re
import sys
try:
    before, after = [open(p, 'rb').readlines() for p in sys.argv[1:]]
except OSError:
    print('FAIL')
    sys.exit(0)
if before == after:
    print('PASS')
    sys.exit(0)
header = re.compile(rb'^\s*\[([^\r\n]+)\]\s*(?:\r?\n)?$')
allowed = re.compile(rb'^(?:branch\s+"[^"\r\n]+"|worktree(?:\s+"[^"\r\n]+")?)$')
existing = {m[1] for line in before if (m := header.fullmatch(line))}
for tag, a, b, c, d in difflib.SequenceMatcher(None, before, after, autojunk=False).get_opcodes():
    if tag == 'equal':
        continue
    if tag != 'insert' or (a < len(before) and not header.fullmatch(before[a])):
        print('FAIL')
        break
    lines = after[c:d]
    if not lines or not header.fullmatch(lines[0]) or (a and not before[a-1].endswith(b'\n')):
        print('FAIL')
        break
    for line in lines:
        if line.lstrip().startswith(b'['):
            m = header.fullmatch(line)
            if not m or not allowed.fullmatch(m[1]) or m[1] in existing:
                print('FAIL')
                sys.exit(0)
            existing.add(m[1])
else:
    print('WARN')
PY
}
# Persistent state and reuse helpers are also exercised by the stand-in scheduler tests.
python_path_fast() {
  local py real
  py=$(command -v python3) || return 0
  case "$py" in *[Ww]indowsApps/*)
    real=$(python3 -c 'import sys,os; print(os.path.dirname(sys.executable))') || return 0
    real=${real%$'\r'}
    case "$real" in ''|*[Ww]indowsApps*) return 0 ;; esac
    if command -v cygpath >/dev/null 2>&1; then real=$(cygpath -u "$real") || return 0; fi
    [ -d "$real" ] || return 0
    PATH="$real:$PATH"; export PATH
    # The real directory has no python3.exe, so python3 still hits the alias. The Python install manager's alias runs
    # `python3 -B - <file>` as <file> through its shebang (a .sh file starts bash), so call python.exe directly.
    if [ ! -e "$real/python3.exe" ] && [ -x "$real/python.exe" ]; then
      RUNALL_REAL_PYTHON="$real/python.exe"; export RUNALL_REAL_PYTHON
      python3() { "$RUNALL_REAL_PYTHON" "$@"; }
      export -f python3
    fi
    echo "run-all: using real Python directory $real"
  esac
}
list_suites() { # file: every suite or gated script a run/runl/runp/run1 line or a gated guard in <file> names, as
  # suite_of returns it (first tests/, testlab/ or scripts/ argument of the command); syntax checks and paths built
  # from variables (the bash -n / py_compile loops) are not suites. For run-all's own run lines a listed path that is
  # absent from the tree (a suite behind an `if [ -f ... ]` line) is not listed: --list-suites must not print it and
  # --only-suites must reject it. A stand-in list (RUNALL_SUITES_FROM) names suites that do not exist: all are kept.
  local present=false; [ -n "${RUNALL_SUITES_FROM:-}" ] || present=true
  python3 -B - "$1" "$workspace_only" "$present" <<'PY'
import os, re, shlex, sys
text = re.sub(r'\\\r?\n', ' ', open(sys.argv[1], encoding='utf-8').read())
lead = {'if', 'elif', 'then', 'else', 'do', 'while', 'until', '!', '{'}
syntax = ('bash -n:', 'py_compile:', 'json:', 'jq compile:')
punct = lambda t: bool(t) and all(c in '();<>|&' for c in t)
seen = []
in_workspace = False
for line in text.splitlines():
    if line.strip() == '# workspace-list-begin':
        in_workspace = True
        continue
    if line.strip() == '# workspace-list-end':
        in_workspace = False
        continue
    if sys.argv[2] == 'true' and not in_workspace and '# workspace-list' not in line:
        continue
    if line.lstrip().startswith('#'):
        continue
    try:
        lx = shlex.shlex(line, posix=True, punctuation_chars=True)
        lx.whitespace_split = True
        toks = list(lx)
    except ValueError:
        continue
    for i, t in enumerate(toks):
        if t not in ('run', 'runl', 'runp', 'run1', 'gated') or not (i == 0 or punct(toks[i - 1]) or toks[i - 1] in lead):
            continue
        args = []
        for a in toks[i + 1:]:
            if punct(a):
                break
            args.append(a)
        if t == 'gated':
            cmd = args[:1]
        elif not args or args[0].startswith(syntax):
            continue
        else:
            cmd = args[2:] if t == 'runp' else args[1:]
        for a in cmd:
            if a.startswith(('tests/', 'testlab/', 'scripts/')):
                if '$' not in a and a not in seen and (sys.argv[3] != 'true' or os.path.exists(a)):
                    seen.append(a)
                break
sys.stdout.buffer.write(''.join(s + '\n' for s in seen).encode())   # LF on Windows too: callers compare lines
PY
}
release_only() { case " $RELEASE_ONLY " in *" $1 "*) return 0 ;; esac; return 1; }
list_runnable() { # file: list_suites without the release-only suites unless --release (what the current flags can run)
  local listed s
  listed=$(list_suites "$1") || return 1
  while IFS= read -r s; do
    s=${s%$'\r'}; [ -n "$s" ] || continue
    $release || ! release_only "$s" || continue
    printf '%s\n' "$s"
  done <<<"$listed"
}
# suite_registration <run-all file>: the suite registration inline check, from the current directory. Every
# tests/*.test.sh must be named on a run line of <file> (list_suites: one python3 pass, no process per file) or in
# $SUITE_EXEMPT; an exemption whose file is missing or that also has a run line fails too. One PASS line when all hold,
# one FAIL line per offender. run-all.sh checks itself; tests/run-all-parallel.test.sh calls it on a temp tree.
suite_registration() {
  local listed f e n=0 nbad=0 workspace_only=false RUNALL_SUITES_FROM=""
  listed=$(list_suites "$1") || { bad "suite registration: cannot list the run lines of $1"; return 0; }
  listed=$'\n'"${listed//$'\r'/}"$'\n'
  for f in tests/*.test.sh; do
    [ -e "$f" ] || continue
    n=$((n + 1))
    case "$listed" in *$'\n'"$f"$'\n'*) continue ;; esac
    case " $SUITE_EXEMPT " in *" $f "*) continue ;; esac
    nbad=$((nbad + 1)); bad "suite registration: $f has no run line in tests/run-all.sh and no SUITE_EXEMPT entry"
  done
  for e in $SUITE_EXEMPT; do
    if [ ! -e "$e" ]; then nbad=$((nbad + 1)); bad "suite registration: SUITE_EXEMPT entry $e does not exist"
    else case "$listed" in *$'\n'"$e"$'\n'*)
      nbad=$((nbad + 1)); bad "suite registration: SUITE_EXEMPT entry $e also has a run line in tests/run-all.sh (drop the exemption)" ;; esac
    fi
  done
  [ "$nbad" -gt 0 ] || ok "suite registration: $n tests/*.test.sh files each have a run line or a SUITE_EXEMPT entry"
}
# affected_select <suite...>: one affected.py `cases` call (the import graph is built once per run, before any job
# forks) answers suite_selected for every candidate - its lines are exactly the selected suites - and gives each
# one's cases; a name outside the candidates, or a failed call, asks per suite. It gets the base `changed` used, so the
# changed line ranges (symbol-level case reach) come from the same merge-base.
affected_select() {
  local picked suite cases
  picked=$(python3 -B "${RUNALL_AFFECTED_PY:-tests/affected.py}" cases ${base:+--base "$base"} "$AFF" "$@") || return 0
  AFF_ASKED=$'\n'"$(printf '%s\n' "$@")"$'\n'; AFF_PICKED=$'\n'
  while read -r suite cases; do
    suite=${suite%$'\r'}; cases=${cases%$'\r'}
    [ -n "$suite" ] || continue
    AFF_PICKED+="$suite"$'\n'
    [ -n "$cases" ] && [ "$cases" != ALL ] || continue
    CASE_SUITES+=("$suite"); CASE_LISTS+=("$cases")
  done <<<"$picked"
}
AFF_ASKED=""; AFF_PICKED=""
CASE_SUITES=(); CASE_LISTS=()
suite_cases_for() {
  local i; suite_cases=""
  $release && return 0
  # an explicit --only-suites name runs all its cases, or the --only-cases subset (one name, checked in runall_prepare)
  case ",$only_suites," in *",$1,"*) suite_cases=$only_cases; return 0 ;; esac
  for i in "${!CASE_SUITES[@]}"; do
    [ "${CASE_SUITES[i]}" = "$1" ] && { suite_cases=${CASE_LISTS[i]}; break; }
  done
  return 0
}
# only_cases_check <suite> <cases>: the suite has a case map and it names every case of the comma list (an empty list:
# every case). The map is read by tests/affected.py's own case_map() (the affected.py next to this script, its ROOT
# set to the current root), never a second parser; RUNALL_AFFECTED_PY stand-ins have no case map. One line on stderr.
only_cases_check() {
  python3 -B - "${RUNALL_SELF%/*}/affected.py" "$1" "$2" <<'PY'
import importlib.util, os, sys
path, suite, wanted = sys.argv[1:]
try:
    spec = importlib.util.spec_from_file_location("runall_affected", path)
    mod = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(mod)
except Exception as exc:   # one line, never a traceback: exit 2 like every other misuse
    print(f"run-all: --only-cases: cannot load the case-map parser {path}: {exc}", file=sys.stderr)
    sys.exit(2)
mod.ROOT = os.getcwd()
mapping = mod.case_map(suite)
if not mapping:
    print(f"run-all: --only-cases: suite '{suite}' has no case map (no '# case-map:' header lines)", file=sys.stderr)
    sys.exit(2)
unknown = [c for c in wanted.split(",") if c not in mapping] if wanted else []
if unknown:
    print(f"run-all: --only-cases: unknown case(s) {', '.join(repr(c) for c in unknown)} in '{suite}'"
          f" (its case map names: {', '.join(sorted(mapping))})", file=sys.stderr)
    sys.exit(2)
PY
}
# WITHIN_GUARDS: the repo-wide enforcement scripts a --within run also runs whenever the change reaches them. Each takes
# seconds and has EXTRA entries in tests/affected.py (['*'] for the first two; scripts/* and tests/* for the readers guard),
# so a change that reaches what they scan selects them; a scoped task QA that skipped them let placeholder user paths and
# non-English text through to the merged tree (plan test-flakes) and a README text break the workspace reader rules (plan
# pipeline-speed). Exactly these three, never a suite.
WITHIN_GUARDS=",scripts/checks/english-only.py,scripts/checks/portable-paths.py,scripts/checks/workspace-readers.sh,"
suite_selected() { # <suite or gated script> [syntax]: a syntax line is an inline check, never limited by --within
  local target=$1
  $release && return 0
  case ",$only_suites," in *",$target,"*) return 0 ;; esac
  if $within_given && [ "${2:-}" != syntax ]; then   # --within: exactly the named ones run, plus the WITHIN_GUARDS the change reaches
    case ",$within," in *",$target,"*) return 0 ;; esac
    case "$WITHIN_GUARDS" in *",$target,"*) ;; *) return 1 ;; esac   # a guard falls through to the affected selection below
  fi
  $inline_only && return 1   # an empty changed list: nothing is affected, affected.py is never asked
  if [ -n "$AFF" ]; then
    case "$AFF_ASKED" in *$'\n'"$target"$'\n'*)
      case "$AFF_PICKED" in *$'\n'"$target"$'\n'*) return 0 ;; esac; return 1 ;; esac
    python3 -B "${RUNALL_AFFECTED_PY:-tests/affected.py}" select "$AFF" "$target"; return
  fi
  [ -z "$only_suites$within" ]
}
# within_report: the suites and gated scripts the change selects outside the --within list, printed once before the checks
within_report() {
  local listed s left="" n=0
  if [ -z "$AFF" ]; then echo "left to CI: no base found, only the named suites run (all their cases)"; return 0; fi
  if [ -z "$AFF_ASKED" ]; then echo "left to CI: unknown (tests/affected.py selection failed), only the named suites run"; return 0; fi
  listed=$(list_runnable "${RUNALL_SUITES_FROM:-$RUNALL_SELF}") || listed=""
  while IFS= read -r s; do
    s=${s%$'\r'}; [ -n "$s" ] || continue
    case ",$within," in *",$s,"*) continue ;; esac
    case "$WITHIN_GUARDS" in *",$s,"*) continue ;; esac   # the guards run under --within: not left to CI
    case "$AFF_PICKED" in *$'\n'"$s"$'\n'*) left+="${left:+, }$s"; n=$((n + 1)) ;; esac
  done <<<"$listed"
  echo "left to CI: $n suites${left:+ ($left)}"
}
suite_hash_for() {
  local i; suite_hash=""
  for i in "${!HASH_SUITES[@]}"; do
    [ "${HASH_SUITES[i]}" = "$1" ] && { suite_hash=${HASHES[i]}; break; }
  done
  [[ "$suite_hash" =~ ^[a-fA-F0-9]{16,128}$ ]]
}
suite_cache_file() {
  local key
  suite_hash_for "$1" || return 1
  key=$(printf '%s' "$1" | sha1sum); key=${key%% *}
  cache_file="$STATE/run-all/suites/$key/$suite_hash"
}
suite_cache_hit() {
  $suite_reuse && ! $release && [ -n "$STATE" ] && [ -n "$1" ] || return 1
  suite_cache_file "$1" && [ -f "$cache_file" ] && grep -qx PASS "$cache_file"
}
suite_cache_pass() { # suite output
  # Defer publishing until the input snapshot is confirmed unchanged at the end.
  $suite_reuse && ! $release && [ -n "$STATE" ] && [ -n "$1" ] || return 0
  # A suite that skipped cases (a tool, repo or platform missing) passed only in part: once the tool appears its
  # inputs are the same, so a record would reuse the partial pass. Such a suite runs again next time.
  suite_partial "${2:-}" && return 0
  suite_cache_file "$1" || return 0
  CACHE_PATHS+=("$cache_file")
}
# Only result lines count: a SKIP or NOT_AVAILABLE line (a tool, repo or platform missing). The words inside a PASS
# line (a case named "orca missing: NOT_AVAILABLE") are a case name, not a partial pass.
suite_partial() { grep -Eqi '^[[:space:]]*(SKIP|NOT_AVAILABLE)([[:space:]:(]|$)' <<<"$1"; }
input_snapshot() {
  # Includes dirty and untracked bytes, not just status letters or mtimes.
  python3 -B - <<'PY'
import hashlib, subprocess
h = hashlib.sha256()
for cmd in (["git", "ls-files", "-co", "--exclude-standard", "-z"],):
    r = subprocess.run(cmd, capture_output=True)
    if r.returncode: raise SystemExit(1)
    for raw in sorted(set(r.stdout.split(b'\0')) - {b''}):
        h.update(raw + b'\0')
        try:
            with open(raw, 'rb') as f: h.update(f.read())
        except OSError: h.update(b'<missing>')
print(h.hexdigest())
PY
}
lock_alive() {
  local pid winpid
  pid=$(cat "$LOCK/pid" 2>/dev/null)
  [[ "$pid" =~ ^[0-9]+$ ]] && kill -0 "$pid" 2>/dev/null && return 0
  winpid=$(cat "$LOCK/winpid" 2>/dev/null)
  if [[ "$winpid" =~ ^[0-9]+$ ]] && command -v tasklist.exe >/dev/null 2>&1; then
    tasklist.exe //FI "PID eq $winpid" //NH 2>/dev/null | grep -Eq "[[:space:]]$winpid[[:space:]]" && return 0
  fi
  return 1
}
dir_age() { python3 -c 'import os,sys,time; print(int(time.time()-os.stat(sys.argv[1]).st_mtime))' "$1" 2>/dev/null; }
reclaim_stale() { # a takeover that died inside its reclaim guard must not wedge the lock: remove a guard whose holder
  # is dead, or one older than 10 s (a takeover holds it for milliseconds)
  local r="$LOCK/reclaim" rpid age
  [ -d "$r" ] || return 0
  rpid=$(cat "$r/pid" 2>/dev/null)
  if [[ "$rpid" =~ ^[0-9]+$ ]] && kill -0 "$rpid" 2>/dev/null; then
    age=$(dir_age "$r") && [ "$age" -ge 10 ] || return 0
  elif [ -z "$rpid" ]; then
    # the pid is written right after mkdir: give a live holder time to write it
    age=$(dir_age "$r") && [ "$age" -ge 2 ] || return 0
  fi
  echo "run-all: removing stale reclaim guard of ${1:-the full-run lock} (${rpid:-no pid})"
  rm -f "$r/pid"; rmdir "$r" 2>/dev/null || :
}
# identity of a directory: a fresh lock created at the same path differs (inode, and creation time where the platform
# has one; mtime is no use, the reclaim mkdir itself changes it)
dir_ident() { python3 -c 'import os,sys; st=os.stat(sys.argv[1]); b=getattr(st,"st_birthtime_ns",None)
print(st.st_dev, st.st_ino, b if b is not None else (st.st_ctime_ns if os.name=="nt" else ""))' "$1" 2>/dev/null; }
lock_still_stale() { # stale-pid stale-ident: under the reclaim guard, the lock is still the stale one this process
  # judged. Another takeover may have removed it and a new holder created a fresh lock (pid not yet written) that this
  # guard now sits in: removing that would let two full runs start.
  [ "$(cat "$LOCK/pid" 2>/dev/null)" = "$1" ] && [ -n "$2" ] && [ "$(dir_ident "$LOCK")" = "$2" ] && ! lock_alive
}
# One summary formatter for terminal output and persistent results, including interrupted runs.
runall_summary() {
  echo "run-all: $((pass + fail + skip)) checks, $pass passed, $fail failed, $skip skipped$( [ "$warn" -gt 0 ] && echo ", $warn warned")$( [ -n "$AFF$only_suites$within" ] && echo " ($naff not affected by the change)")"
}
result_init() { # the checkout's record directory; the start time and file name are set at admission (result_start)
  local key
  key=$(printf '%s' "$ROOT" | sha256sum); key=${key%% *}
  [ -z "$key" ] || RESULT_DIR="$STATE/run-all/results/${key:0:16}"
  RESULT_WINPID=$(cat "/proc/$$/winpid" 2>/dev/null) || RESULT_WINPID=""
}
result_start() { # at admission, after any lock or slot wait: the record's start time excludes the queue time
  RESULT_STARTED=$(date -u +%FT%TZ)
  [ -z "$RESULT_DIR" ] || RESULT="$RESULT_DIR/${RESULT_STARTED//[-:]/}-$$.json"
}
result_write() {
  [ -n "$RESULT" ] || return 0
  # The failure tails can be long: they go through a NUL-separated side file next to the record (never argv, never
  # the checkout). The writer reads and removes it; this function removes it too when the writer fails.
  local tails="$RESULT.tails" durs="$RESULT.durations" rc=0
  mkdir -p "$RESULT_DIR" && : > "$tails" && : > "$durs" || return 1
  [ ${#failure_tails[@]} -eq 0 ] || printf '%s\0' "${failure_tails[@]}" > "$tails" || { rm -f "$tails" "$durs"; return 1; }
  # the per-check durations (name, seconds, status per check) travel the same way
  [ ${#DURATIONS[@]} -eq 0 ] || printf '%s\0' "${DURATIONS[@]}" > "$durs" || { rm -f "$tails" "$durs"; return 1; }
  python3 -B - "$RESULT" "$ROOT" "$RESULT_STARTED" "$1" "$HEAD_SHA" "$$" "$RESULT_WINPID" "$pass" "$fail" "$skip" \
    "$warn" "$naff" "$(runall_summary)" "$tails" "$durs" "${#RUNALL_ARGV[@]}" "${RUNALL_ARGV[@]}" "${failures[@]}" <<'PY' || rc=$?
import datetime, json, os, sys, tempfile
path, checkout, started, status, head, pid, winpid = sys.argv[1:8]
counts = dict(zip(('pass', 'fail', 'skip', 'warn', 'not_affected'), map(int, sys.argv[8:13])))
summary, tails_path, durs_path, argc = sys.argv[13:17]
argc = int(argc)
failed = sys.argv[17 + argc:]
try:
    with open(tails_path, 'rb') as f:
        data = f.read().decode('utf-8', 'replace')
finally:
    os.unlink(tails_path)
try:
    with open(durs_path, 'rb') as f:
        flat = f.read().decode('utf-8', 'replace').split('\0')[:-1]
except OSError:
    flat = []
finally:
    try:
        os.unlink(durs_path)
    except OSError:
        pass
durations = []   # {name, seconds, status} per check, in run order
for k in range(0, len(flat) - 2, 3):
    try:
        durations.append(dict(name=flat[k], seconds=int(flat[k + 1]), status=flat[k + 2]))
    except ValueError:
        pass
tails = data.split('\0')[:-1] if data else []
tails += [''] * (len(failed) - len(tails))
failed_output = [dict(name=name, tail='\n'.join(line.rstrip('\r') for line in tail.split('\n')) if tail else '')
                 for name, tail in zip(failed, tails)]
r = dict(schema='rpg-factory.run-all-result/1', checkout=checkout, args=sys.argv[17:17 + argc],
         started=started, ended=datetime.datetime.now(datetime.timezone.utc).isoformat(timespec='seconds').replace('+00:00', 'Z'),
         counts=counts, summary=summary, failed=failed, failed_output=failed_output, durations=durations, head=head,
         pid=int(pid), winpid=int(winpid) if winpid else None, **{'exit': int(status)})
directory = os.path.dirname(path)
os.makedirs(directory, exist_ok=True)
fd, tmp = tempfile.mkstemp(prefix='.result-', suffix='.tmp', dir=directory)
try:
    with os.fdopen(fd, 'w', encoding='utf-8', newline='\n') as f:
        json.dump(r, f, indent=2)
        f.write('\n')
    os.replace(tmp, path)
finally:
    if os.path.exists(tmp):
        os.unlink(tmp)
# Concurrent writers may already have pruned a candidate: deletion is best effort.
records = []
for name in os.listdir(directory):
    if name.endswith('.json'):
        candidate = os.path.join(directory, name)
        try:
            records.append((os.stat(candidate).st_mtime_ns, name, candidate))
        except OSError:
            pass
for _, _, candidate in sorted(records, reverse=True)[20:]:
    try:
        os.unlink(candidate)
    except OSError:
        pass
PY
  rm -f "$tails" "$durs"
  return "$rc"
}
result_print() { # record path [attach]: normal inspection exits 0 even when the recorded run failed
  python3 -B - "$1" "${2:-}" <<'PY'
import json, shlex, sys
path, mode = sys.argv[1:]
try:
    with open(path, encoding='utf-8') as f:
        r = json.load(f)
    lines = [f'result: {path}', f"started: {r['started']}", f"ended: {r['ended']}",
             f"exit: {r['exit']}", 'args: ' + shlex.join(r['args']), r['summary']]
    outputs = r.get('failed_output')
    if not (isinstance(outputs, list) and len(outputs) == len(r['failed'])):
        outputs = [{}] * len(r['failed'])   # a record without failed_output: names only
    for name, out in zip(r['failed'], outputs):
        lines.append('FAILED ' + name)
        tail = out.get('tail') if isinstance(out, dict) else None
        if tail:
            lines.extend('      ' + line for line in tail.split('\n'))
    status = int(r['exit']) if mode == 'attach' else 0
except (OSError, ValueError, KeyError, TypeError):
    sys.stdout.buffer.write(f'run-all: no result record available: {path or "(no record path)"}\n'.encode())
    sys.exit(5 if mode == 'attach' else 1)
sys.stdout.buffer.write(('\n'.join(lines) + '\n').encode())   # LF in Git Bash too
sys.exit(status)
PY
}
result_last() {
  local checkout=${result_checkout:-$ROOT} LOCK holder record
  python_path_fast >/dev/null
  STATE=$(python3 -B -c 'import sys; sys.path.insert(0, sys.argv[1]); import fstate; print(fstate.persistent())' "${RUNALL_SELF%/tests/run-all.sh}/scripts/lib") || return 1
  STATE=$(fwd "${STATE%$'\r'}")
  if [ -d "$checkout" ]; then checkout=$(cd "$checkout" && { pwd -W 2>/dev/null || pwd; }); fi
  for LOCK in "$STATE/locks/run-all-full" "$STATE"/locks/run-all-slots/*; do
    [ "$(cat "$LOCK/checkout" 2>/dev/null)" = "$checkout" ] && lock_alive || continue
    holder="slot ${LOCK##*/}"; [ "$LOCK" != "$STATE/locks/run-all-full" ] || holder='full run'
    echo "running: $holder pid $(cat "$LOCK/pid" 2>/dev/null) (winpid $(cat "$LOCK/winpid" 2>/dev/null || echo unknown)) started $(cat "$LOCK/started" 2>/dev/null) args $(cat "$LOCK/args" 2>/dev/null)"
  done
  record=$(python3 -B - "$STATE" "$checkout" <<'PY'
import hashlib, os, sys
state, checkout = sys.argv[1:]
directory = os.path.join(state, 'run-all', 'results', hashlib.sha256(checkout.encode()).hexdigest()[:16])
records = []
try:
    for name in os.listdir(directory):
        if name.endswith('.json'):
            path = os.path.join(directory, name)
            try:
                records.append((os.stat(path).st_mtime_ns, name, path))
            except OSError:
                pass
except OSError:
    pass
if records:
    print(max(records)[2])
PY
  ) || return 1
  record=$(fwd "${record%$'\r'}")
  [ -n "$record" ] || { echo "run-all: no result record for checkout $checkout"; return 1; }
  result_print "$record"
}
lock_publish() {
  result_start
  LOCK_TOKEN="$$-$RANDOM-$(date +%s)"
  printf '%s\n' "$LOCK_TOKEN" > "$LOCK/owner"
  printf '%s\n' "$ROOT" > "$LOCK/checkout"
  printf '%s\n' "$RESULT_STARTED" > "$LOCK/started"
  printf '%s\n' "$RUNALL_ARGS" > "$LOCK/args"
  printf '%s\n' "$RESULT" > "$LOCK/record"
  # Other MSYS/Cygwin runtimes cannot resolve this runtime's shell PID.
  cat "/proc/$$/winpid" > "$LOCK/winpid" 2>/dev/null || rm -f "$LOCK/winpid"
  printf '%s\n' "$$" > "$LOCK/pid"   # readiness marker: the rest of the metadata is already published
}
full_lock() {
  local owner waited=false age stale_pid stale_ident
  LOCK="$STATE/locks/run-all-full"; mkdir -p "${LOCK%/*}" || return 1
  until mkdir "$LOCK" 2>/dev/null; do
    # mkdir and metadata publication are separate: give a new holder time to publish.
    if [ ! -f "$LOCK/pid" ]; then
      age=$(dir_age "$LOCK") || { sleep 0.2; continue; }   # gone (mkdir retries) or unreadable: never spin
      [ "$age" -ge 10 ] || { $no_wait && { echo "waiting for full run unknown in $LOCK"; return 3; }; sleep 0.2; continue; }
    fi
    reclaim_stale
    stale_pid=$(cat "$LOCK/pid" 2>/dev/null); stale_ident=$(dir_ident "$LOCK")
    # no identity (lock just removed, or stat failed): no takeover can be judged; back off like the other wait paths
    [ -n "$stale_ident" ] || { $no_wait && [ -d "$LOCK" ] && return 3; sleep 0.2; continue; }
    if ! lock_alive && mkdir "$LOCK/reclaim" 2>/dev/null; then
      printf '%s\n' "$$" > "$LOCK/reclaim/pid"
      if lock_still_stale "$stale_pid" "$stale_ident"; then
        echo "run-all: taking over stale full-run lock ($(cat "$LOCK/pid" 2>/dev/null))"
        rm -f "$LOCK/owner" "$LOCK/pid" "$LOCK/checkout" "$LOCK/started" "$LOCK/winpid" "$LOCK/args" "$LOCK/record"
        rm -f "$LOCK/reclaim/pid"; rmdir "$LOCK/reclaim" "$LOCK" 2>/dev/null || :
      else rm -f "$LOCK/reclaim/pid"; rmdir "$LOCK/reclaim" 2>/dev/null || :; fi
      continue
    fi
    if ! $waited; then echo "waiting for full run $(cat "$LOCK/pid" 2>/dev/null) in $(cat "$LOCK/checkout" 2>/dev/null)"; waited=true; fi
    $no_wait && return 3
    sleep 0.2
  done
  lock_publish
}
slot_duplicate() { # LOCK is a live slot; snapshot its owner before inspecting or attaching to it
  local token pid winpid started args record holder
  token=$(cat "$LOCK/owner" 2>/dev/null)
  [ -n "$token" ] && [ -f "$LOCK/pid" ] && [ -f "$LOCK/args" ] && lock_alive || return 1
  [ "$(cat "$LOCK/checkout" 2>/dev/null)" = "$ROOT" ] && [ "$(cat "$LOCK/args" 2>/dev/null)" = "$RUNALL_ARGS" ] || return 1
  pid=$(cat "$LOCK/pid" 2>/dev/null); winpid=$(cat "$LOCK/winpid" 2>/dev/null || echo unknown)
  started=$(cat "$LOCK/started" 2>/dev/null); args=$(cat "$LOCK/args" 2>/dev/null); record=$(cat "$LOCK/record" 2>/dev/null)
  [ "$(cat "$LOCK/owner" 2>/dev/null)" = "$token" ] || return 1
  holder="test slot ${LOCK##*/} (pid $pid, winpid $winpid, started $started, args $args)"
  if $attach; then
    echo "run-all: attaching to $holder"
    # A holder killed without its EXIT trap (SIGKILL, taskkill /F) keeps its owner file: stop once it is dead too.
    while [ "$(cat "$LOCK/owner" 2>/dev/null)" = "$token" ] && lock_alive; do sleep 1; done
    result_print "$record" attach; exit $?   # 5 when the holder left no record
  fi
  echo "run-all: the same run already holds $holder; read its result with tests/run-all.sh --last-result"
  return 0
}
test_slot() {
  # Dynamic locals let the full-run lock's liveness and reclaim helpers inspect this slot without changing LOCK.
  local LOCK="" LOCK_TOKEN="" cap=${RPG_FACTORY_TEST_SLOTS:-2} i age stale_pid stale_ident
  local waited=false holders count publishing
  [[ "$cap" =~ ^(0|[1-9][0-9]*)$ ]] || { echo "run-all: RPG_FACTORY_TEST_SLOTS needs a non-negative integer, got '$cap'" >&2; return 2; }
  [ "$cap" != 0 ] || return 0
  mkdir -p "$STATE/locks/run-all-slots" || return 1
  while :; do
    # Inspect every holder before claiming an empty lower-numbered slot, including slots above a lowered cap.
    # A publisher writes pid last: wait for fresh metadata rather than racing past it into a second slot.
    publishing=false
    for LOCK in "$STATE"/locks/run-all-slots/*; do
      [ -d "$LOCK" ] || continue
      slot_duplicate && return 4
      if [ ! -f "$LOCK/pid" ]; then
        age=$(dir_age "$LOCK") || continue
        [ "$age" -ge 10 ] || publishing=true
      fi
    done
    if $publishing; then
      sleep 0.2; continue
    fi
    holders=""; count=0
    for ((i=1; i<=cap; i++)); do
      LOCK="$STATE/locks/run-all-slots/$i"
      if ! mkdir "$LOCK" 2>/dev/null; then
        slot_duplicate && return 4
        if [ ! -f "$LOCK/pid" ]; then
          age=$(dir_age "$LOCK") || continue
          # Another contender just claimed this slot. Restart the complete scan once it publishes.
          if [ "$age" -lt 10 ]; then publishing=true; break; fi
        fi
        # A fresh directory without metadata may still be publishing its PID.
        age=0
        [ -f "$LOCK/pid" ] || age=$(dir_age "$LOCK") || age=0
        if [ -f "$LOCK/pid" ] || [ "$age" -ge 10 ]; then
          reclaim_stale "test slot $i"
          # dir_ident starts a python process: only for a holder that looks dead, not on every poll of a live one
          stale_pid=$(cat "$LOCK/pid" 2>/dev/null); stale_ident=""
          lock_alive || stale_ident=$(dir_ident "$LOCK")
          if [ -n "$stale_ident" ] && ! lock_alive && mkdir "$LOCK/reclaim" 2>/dev/null; then
            printf '%s\n' "$$" > "$LOCK/reclaim/pid"
            if lock_still_stale "$stale_pid" "$stale_ident"; then
              echo "run-all: taking over stale test slot $i ($stale_pid)" >&2
              rm -f "$LOCK/owner" "$LOCK/pid" "$LOCK/checkout" "$LOCK/started" "$LOCK/winpid" "$LOCK/args" "$LOCK/record" "$LOCK/progress" "$LOCK"/progress.tmp.*
              rm -f "$LOCK/reclaim/pid"; rmdir "$LOCK/reclaim" "$LOCK" 2>/dev/null || :
            else rm -f "$LOCK/reclaim/pid"; rmdir "$LOCK/reclaim" 2>/dev/null || :; fi
          fi
        fi
        if ! mkdir "$LOCK" 2>/dev/null; then
          slot_duplicate && return 4
          if [ ! -f "$LOCK/pid" ]; then
            age=$(dir_age "$LOCK") || continue
            if [ "$age" -lt 10 ]; then publishing=true; break; fi
          fi
          count=$((count + 1))
          holders+="${holders:+, }$(cat "$LOCK/pid" 2>/dev/null || echo unknown) in $(cat "$LOCK/checkout" 2>/dev/null || echo "$LOCK")"
          continue
        fi
      fi
      lock_publish || return 1
      SLOT=$LOCK; SLOT_TOKEN=$LOCK_TOKEN; return 0
    done
    if $publishing; then
      sleep 0.2; continue
    fi
    if ! $waited; then echo "run-all: waiting for a test slot ($count in use: $holders)"; waited=true; fi
    $no_wait && return 3
    sleep 1
  done
}
full_reuse() {
  $reuse && ! $release && $CLEAN_START && [ -n "$TREE" ] || return 1
  python3 -B - "$STATE/run-all/$TREE.json" "$TREE" "$use_ws" "$use_claude" <<'PY'
import json, sys
try:
    r = json.load(open(sys.argv[1], encoding='utf-8'))
    assert r['tree'] == sys.argv[2] and r['counts']['fail'] == 0 and r['counts']['pass'] > 0
    assert sys.argv[3] != 'true' or not r['flags']['no_workspace']
    assert sys.argv[4] != 'true' or not r['flags']['no_claude']
    print(f"reused full run at {r['head']} (tree {r['tree']}, {r['date']})")
except (OSError, ValueError, KeyError, TypeError, AssertionError):
    sys.exit(1)
PY
}
clean_tree() {
  local status
  status=$(git status --porcelain) || return 1
  [ -z "$status" ]
}
runall_prepare() {
  local suite hash candidate hash_output found; local -a suites=()
  if $last_result; then result_last || return $?; return 10; fi
  python_path_fast
  STATE=$(python3 -B -c 'import sys; sys.path.insert(0, "scripts/lib"); import fstate; print(fstate.persistent())') || return 1
  STATE=$(fwd "${STATE%$'\r'}")
  TREE=$(git rev-parse 'HEAD^{tree}' 2>/dev/null) || TREE=""
  HEAD_SHA=$(git rev-parse HEAD 2>/dev/null) || HEAD_SHA=""
  result_init >/dev/null 2>&1 || :
  [ -n "$TREE" ] && clean_tree && CLEAN_START=true
  full_run=false; if $release || { ! $workspace_only && ! $affected && [ -z "$only_suites" ]; }; then full_run=true; fi
  if $full_run; then
    full_reuse && return 10
    full_lock || return $?
    # Another checkout may have produced this record while we waited.
    full_reuse && return 10
  fi
  # All file-backed commands, including syntax checks, are valid suite_of units.
  while IFS= read -r suite; do suites+=("$suite"); done < <(find tests scripts testlab -type f 2>/dev/null | sort)
  if [ -n "$only_suites" ] || $within_given; then   # --within names are validated like --only-suites
    # only a name a run line runs (--list-suites): any other file would be accepted and silently never run
    local listed bad=false; local -a requested
    listed=$(list_suites "${RUNALL_SUITES_FROM:-$RUNALL_SELF}") || { echo "run-all: cannot list the suites" >&2; return 2; }
    IFS=, read -r -a requested <<<"$only_suites$within"
    for candidate in "${requested[@]}"; do
      found=false
      while IFS= read -r suite; do [ "${suite%$'\r'}" = "$candidate" ] && { found=true; break; }; done <<<"$listed"
      if $found && ! $release && release_only "$candidate"; then
        echo "run-all: release-only suite '$candidate' runs only with --release" >&2; bad=true; continue
      fi
      $found && continue
      echo "run-all: unknown suite '$candidate' (not a suite run-all runs; see --list-suites)" >&2; bad=true
    done
    $bad && return 2
    if $only_cases_given; then only_cases_check "$only_suites" "$only_cases" || return 2; fi
  fi
  # --workspace-only --base takes no slot, like --workspace-only (a targeted run otherwise)
  if ! $full_run && { { $affected && ! $ws_scoped; } || [ -n "$only_suites" ]; }; then test_slot || return $?; fi
  [ -n "$RESULT_STARTED" ] || result_start   # admitted without a lock or slot (workspace-only, RPG_FACTORY_TEST_SLOTS=0)
  RESULT_ADMITTED=true
  # one cases call answers every suite; the pseudo key claude-plugin-validate (the two `claude plugin validate` lines) joins it
  if [ -n "$AFF" ] && ! $inline_only; then
    if $ws_scoped; then affected_select "${suites[@]}" claude-plugin-validate; else affected_select "${suites[@]}"; fi
  fi
  ! $within_given || within_report
  if $suite_reuse && ! $release; then
    hash_output=$(python3 -B "${RUNALL_AFFECTED_PY:-tests/affected.py}" hashes "${suites[@]}" 2>/dev/null) || hash_output=""
    while read -r suite hash; do
      suite=${suite%$'\r'}; hash=${hash%$'\r'}
      [ -n "$suite" ] || continue
      HASH_SUITES+=("$suite"); HASHES+=("${hash:--}")
    done <<<"$hash_output"
    CACHE_BEFORE=$(input_snapshot) || CACHE_BEFORE=""
  fi
  # M4/P0: no test may rewrite the shared git config of the repo this runs in (checked at the end). Taken after every
  # early exit and once the full-run lock is held: what other sessions change while this run waits is not this run's.
  gitcfg_snapshot "$ROOT"
}
# timings_write: merge this run's suite timings into $STATE/run-all/timings.json (JSON Lines, one object per suite,
# sorted by suite; a suite run again replaces its line, an unreadable or malformed line is dropped). Estimates only:
# every error is swallowed and nothing is printed, so counts, lines, the exit code and reuse never depend on it.
# Two targeted runs (the two test slots) may finish together: the read, merge and replace hold the lock directory
# $STATE/locks/run-all-timings (os.mkdir, the holder's pid in its pid file), or the last writer would drop the other
# run's rows. A busy lock is retried every 0.1 s for at most 10 s, then the write is given up silently; a lock dir older
# than 60 s, or whose pid names a dead process, is stale and removed once before retrying; the holder always releases.
# Test hook RUNALL_TIMINGS_BARRIER=<dir>: the holder touches <dir>/read.<pid> after its read and waits (at most 60 s)
# for <dir>/go; a writer that finds the lock held touches <dir>/waiting.<pid> once (its lock wait is then 60 s).
timings_write() {
  [ -n "$STATE" ] && [ "${#TIMINGS[@]}" -gt 0 ] || return 0
  python3 -B - "$STATE" "$HEAD_SHA" "${TIMINGS[@]}" > /dev/null 2>&1 <<'PY' || :
import datetime, json, os, sys, time
state, head, *flat = sys.argv[1:]
p = os.path.join(state, 'run-all', 'timings.json')
lock = os.path.join(state, 'locks', 'run-all-timings')
lock_pid = os.path.join(lock, 'pid')
barrier = os.environ.get('RUNALL_TIMINGS_BARRIER', '')
me = str(os.getpid())

def touch(name):
    if barrier:
        try:
            open(os.path.join(barrier, f'{name}.{me}'), 'a').close()
        except OSError:
            pass

def holder():
    try:
        with open(lock_pid, encoding='utf-8') as f:
            return f.read().strip()
    except (OSError, UnicodeDecodeError):
        return ''

def alive(pid):
    if os.name == 'nt':   # never os.kill here: on Windows it terminates the process
        import ctypes
        from ctypes import wintypes
        k = ctypes.WinDLL('kernel32', use_last_error=True)
        k.OpenProcess.argtypes = [wintypes.DWORD, wintypes.BOOL, wintypes.DWORD]
        k.OpenProcess.restype = wintypes.HANDLE
        k.GetExitCodeProcess.argtypes = [wintypes.HANDLE, ctypes.POINTER(wintypes.DWORD)]
        k.CloseHandle.argtypes = [wintypes.HANDLE]
        h = k.OpenProcess(0x1000, False, pid)   # PROCESS_QUERY_LIMITED_INFORMATION
        if not h:
            return ctypes.get_last_error() != 87   # 87: no such process; any other error counts as alive
        try:
            code = wintypes.DWORD()
            return not k.GetExitCodeProcess(h, ctypes.byref(code)) or code.value == 259   # STILL_ACTIVE
        finally:
            k.CloseHandle(h)
    try:
        os.kill(pid, 0)
    except ProcessLookupError:
        return False
    except OSError:
        return True
    return True

def stale(pid):
    try:
        if time.time() - os.stat(lock).st_mtime > 60:
            return True
    except OSError:
        return False   # gone: the next mkdir takes it
    # no pid yet: the holder writes it right after its mkdir, so only the age can make it stale
    return pid.isdigit() and not alive(int(pid))

def acquire():
    deadline = time.monotonic() + (60 if barrier else 10)
    waiting = reclaimed = False
    while True:
        try:
            os.mkdir(lock)
        except FileExistsError:
            pass
        else:
            try:
                with open(lock_pid, 'w', encoding='utf-8', newline='\n') as f:
                    f.write(me + '\n')
            except OSError:
                release()
                raise
            return True
        if not waiting:
            touch('waiting')
            waiting = True
        if not reclaimed:
            pid = holder()
            if stale(pid):
                reclaimed = True
                if holder() == pid:   # still the holder judged stale, not a new one
                    try:
                        if pid:
                            os.remove(lock_pid)
                        os.rmdir(lock)
                    except OSError:
                        pass
                continue
        if time.monotonic() >= deadline:
            return False
        time.sleep(0.1)

def release():
    try:
        if holder() in (me, ''):   # never remove a lock another writer took over
            if os.path.exists(lock_pid):
                os.remove(lock_pid)
            os.rmdir(lock)
    except OSError:
        pass

os.makedirs(os.path.dirname(lock), exist_ok=True)
if not acquire():
    sys.exit(0)   # an estimate is not worth blocking a run: give up silently
try:
    rows = {}
    try:
        with open(p, encoding='utf-8') as f:
            for line in f:
                try:
                    r = json.loads(line)
                except ValueError:
                    continue
                if isinstance(r, dict) and isinstance(r.get('suite'), str) and r['suite']:
                    rows[r['suite']] = r
    except (OSError, UnicodeDecodeError):
        pass
    touch('read')
    if barrier:
        until = time.monotonic() + 60
        while not os.path.exists(os.path.join(barrier, 'go')) and time.monotonic() < until:
            time.sleep(0.05)
    date = datetime.datetime.now(datetime.timezone.utc).strftime('%Y-%m-%dT%H:%M:%SZ')
    for i in range(0, len(flat) - 3, 4):
        suite, secs, rc, cases = flat[i:i + 4]
        try:
            rows[suite] = dict(suite=suite, seconds=int(secs), rc=int(rc), cases=cases or None, head=head or None, date=date)
        except ValueError:
            continue
    os.makedirs(os.path.dirname(p), exist_ok=True)
    tmp = p + f'.{os.getpid()}.tmp'
    try:
        with open(tmp, 'w', encoding='utf-8', newline='\n') as f:
            for suite in sorted(rows):
                f.write(json.dumps(rows[suite], sort_keys=False) + '\n')
        os.replace(tmp, p)
    finally:
        if os.path.exists(tmp):
            os.remove(tmp)
finally:
    release()
PY
}
runall_finish() {
  local path after
  timings_write
  if [ -n "$CACHE_BEFORE" ]; then
    after=$(input_snapshot) || after=""
    if [ "$after" = "$CACHE_BEFORE" ]; then
      for path in "${CACHE_PATHS[@]}"; do
        mkdir -p "${path%/*}" && printf 'PASS\n' > "$path.$$.tmp" && mv "$path.$$.tmp" "$path"
      done
    else echo 'run-all: inputs changed; suite PASS records not published'; fi
  fi
  $full_run && $CLEAN_START && [ -n "$TREE" ] && clean_tree \
    && [ "$(git rev-parse 'HEAD^{tree}')" = "$TREE" ] || return 0
  python3 -B - "$STATE" "$TREE" "$HEAD_SHA" "$pass" "$fail" "$skip" "$t_start" "$jobs" "$use_ws" "$use_claude" "${failures[@]}" <<'PY'
import datetime, json, os, sys, time
state, tree, head, passed, failed, skipped, start, jobs, ws, claude, *names = sys.argv[1:]
r = dict(tree=tree, head=head, counts=dict(pass_=int(passed), fail=int(failed), skip=int(skipped)),
         failed_checks=names, wall_time=int(time.time())-int(start), date=datetime.datetime.now(datetime.timezone.utc).isoformat(),
         flags=dict(jobs=int(jobs), no_workspace=ws!='true', no_claude=claude!='true'))
r['counts']['pass'] = r['counts'].pop('pass_')
os.makedirs(os.path.join(state, 'run-all'), exist_ok=True)
p = os.path.join(state, 'run-all', tree+'.json'); tmp = p+f'.{os.getpid()}.tmp'
with open(tmp, 'w', encoding='utf-8') as f: json.dump(r, f)
os.replace(tmp, p)
PY
}

# sourced (tests/run-all-parallel.test.sh): scheduler and config classifier only, no checks
[ "${BASH_SOURCE[0]}" != "$0" ] && return 0
if $last_result; then result_last; exit $?; fi
if $list_only; then python_path_fast >/dev/null; list_runnable "${RUNALL_SUITES_FROM:-$RUNALL_SELF}"; exit; fi
runall_prepare; prep_rc=$?
[ "$prep_rc" -eq 10 ] && exit 0
[ "$prep_rc" -eq 0 ] || exit "$prep_rc"

if ! $workspace_only; then
# ---- syntax
# one jq process for every file (a job per file cost about 0.3 s each on Windows); on any error, one line per file
json_files=(); while IFS= read -r f; do json_files+=("$f"); done < <(find . -name '*.json' -not -path './.git/*' | sort)
json_count=${#json_files[@]}
if [ "$json_count" -gt 0 ] && jq empty "${json_files[@]}" >/dev/null 2>&1; then for f in "${json_files[@]}"; do ok "json: $f"; done
else for f in "${json_files[@]}"; do run "json: $f" jq empty "$f"; done; fi
[ "$json_count" -ge 4 ] && ok "json files found: $json_count" || bad "json files found: $json_count (expected >= 4)"
for f in scripts/*.sh scripts/checks/*.sh tests/*.sh; do run "bash -n: $f" bash -n "$f"; done
# the guard package is scripts/lib/guard/ or, once renamed, scripts/lib/rpgf_guard/: keep the existing files of either (a glob
# that matches nothing stays literal in bash and would be a failing check)
guard_py=(); for f in scripts/lib/guard/*.py scripts/lib/rpgf_guard/*.py; do [ -e "$f" ] && guard_py+=("$f"); done
for f in scripts/*.py scripts/checks/*.py scripts/lib/*.py ${guard_py[@]+"${guard_py[@]}"} testlab/*.py testlab/lab/*.py testlab/tests/*.py; do run "py_compile: $f" python3 -B -W error::SyntaxWarning -c "import ast,sys; ast.parse(open(sys.argv[1], encoding='utf-8').read(), sys.argv[1])" "$f"; done
run "jq compile: scripts/lib/resolve.jq" \
  jq -e --arg repo server --argjson files '[]' --argjson subst '{}' --argjson tools '{}' -f scripts/lib/resolve.jq registry.json
find scripts tests -name '__pycache__' -type d -exec rm -rf {} + 2>/dev/null

# ---- executable bits (as recorded in git when available, else filesystem)
exec_files=(scripts/factory-context.sh scripts/check-registry.sh scripts/git-guard.py scripts/checks/*.py scripts/checks/*.sh tests/*.sh)
declare -A git_mode=()   # one git call for every file
while IFS=$'\t' read -r meta f; do git_mode[$f]=${meta%% *}; done < <(git ls-files -s -- "${exec_files[@]}" 2>/dev/null)
for f in "${exec_files[@]}"; do
  mode=${git_mode[$f]:-}
  if [ "$mode" = "100755" ] || { [ -z "$mode" ] && [ -x "$f" ]; }; then ok "executable: $f"
  else bad "executable: $f" "git mode=${mode:-untracked}"; fi
done

# ---- suite registration (every tests/*.test.sh has a run line below or a SUITE_EXEMPT entry with its reason)
suite_registration "$RUNALL_SELF"

# ---- manifest consistency
name=$(jq -r .name .claude-plugin/plugin.json)
mname=$(jq -r '.plugins[0].name' .claude-plugin/marketplace.json)
msrc=$(jq -r '.plugins[0].source' .claude-plugin/marketplace.json)
[ "$name" = "rpg-factory" ] && [ "$mname" = "$name" ] && [ "$msrc" = "./" ] \
  && ok "manifest: plugin.json name == marketplace entry, source ./" \
  || bad "manifest consistency" "plugin=$name marketplace=$mname source=$msrc"
ver=$(jq -r .version .claude-plugin/plugin.json); mver=$(jq -r '.plugins[0].version // empty' .claude-plugin/marketplace.json)
fver=$(tr -d '[:space:]' < VERSION 2>/dev/null)
rver=$(sed -n 's/^Version \([0-9][0-9.]*\) (see `VERSION`).*/\1/p' README.md)
# Codex packaging, when present: .codex-plugin/plugin.json must carry the version; the Codex marketplace only if it has one
cver=$ver; [ -f .codex-plugin/plugin.json ] && cver=$(jq -r '.version // "none"' .codex-plugin/plugin.json 2>/dev/null || echo invalid)
cmver=""; [ -f .agents/plugins/marketplace.json ] && cmver=$(jq -r '[.version?, (.plugins[]? | select(.name == "rpg-factory") | .version?)]
  | map(select(. != null)) | unique | join(",")' .agents/plugins/marketplace.json 2>/dev/null || echo invalid)
{ [ "$ver" = "$fver" ] && [ -z "$mver" -o "$mver" = "$ver" ] && grep -q "^## \[$ver\]" CHANGELOG.md && [ "$rver" = "$ver" ] \
  && [ "$cver" = "$ver" ] && [ -z "$cmver" -o "$cmver" = "$ver" ]; } \
  && ok "version: VERSION == plugin.json == marketplace == CHANGELOG section == README == Codex manifest/marketplace when present ($ver)" \
  || bad "version consistency" "VERSION=$fver plugin=$ver marketplace=$mver README=${rver:-none} codex=$cver codex-marketplace=${cmver:-none} changelog section missing?"
# release policy wording: tags and releases are the lead's by default and the agent's only with explicit release
# authorization in the current task - no authoritative text may state the absolute "agents never tag" rule again
policy_files=(.claude/CLAUDE.md README.md docs/releasing.md registry.json skills/factory-core/SKILL.md skills/factory-core/references/git-safety.md
              skills/factory-core/references/skill-contract.md skills/unity-package/SKILL.md scripts/git-guard.py scripts/lib/gitguard.py ${guard_py[@]+"${guard_py[@]}"}
              scripts/lib/context.py scripts/lib/procrun.py scripts/lib/snapshot_render.py
              .claude-plugin/plugin.json .claude-plugin/marketplace.json)
absolute=$(grep -nE -i "agents never tag|never create the tag|tags are never (done|created) by agents|never tag, never publish|; never tag\b" "${policy_files[@]}" 2>/dev/null)
missing=$(for f in .claude/CLAUDE.md README.md registry.json skills/factory-core/references/git-safety.md skills/factory-core/references/skill-contract.md skills/unity-package/SKILL.md; do
  grep -qiE "explicit(ly)? (release authorization|authoriz)" "$f" || echo "$f"; done)
[ -z "$absolute$missing" ] && ok "release policy: default READY_TO_TAG, tag/release only with explicit authorization (${#policy_files[@]} files)" \
  || bad "release policy wording" "absolute 'never tag' text: ${absolute:-none}; no authorization rule in: ${missing:-none}"
# since 1.0.3 the hooks are advisory only: agent-facing text must not claim they deny, block or enforce
advisory_files=(.claude/CLAUDE.md README.md scripts/lib/context.py scripts/lib/snapshot_render.py scripts/factory-context.sh commands/*.md skills/*/SKILL.md skills/*/references/*.md)
blocking=$(grep -nE -i "denied by the guard|hooks enforce|\(deny\)|enforced by (both|the) (guards?|hooks)" "${advisory_files[@]}" 2>/dev/null)
[ -z "$blocking" ] && ok "advisory wording: no 'denied by the guard' / 'hooks enforce' / '(deny)' in agent-facing text (${#advisory_files[@]} files)" \
  || bad "advisory wording (hooks never block since 1.0.3)" "$blocking"
[ -f "skills/factory-core/SKILL.md" ] && head -5 skills/factory-core/SKILL.md | grep -q '^name: factory-core$' \
  && ok "skill: factory-core frontmatter name" || bad "skill: factory-core frontmatter name"
for ref in $(grep -o 'references/[a-z-]*\.md' skills/factory-core/SKILL.md | sort -u); do
  [ -f "skills/factory-core/$ref" ] && ok "skill reference exists: $ref" || bad "skill reference missing: $ref"
done
jq -e '(.hooks.PreToolUse[0].matcher == "Bash|PowerShell")
        and ([.hooks.PreToolUse[0].hooks[].command] | any(test("git-guard.py")))
        and ([.hooks.PreToolUse[] | select(.matcher == "Skill") | .hooks[].command] | any(test("factory_session.py\" --skill")))
        and ([.hooks.SessionStart[0].hooks[].command] | any(test("install-status.py\" --session")))
        and ([.. | .command? // empty] | all(test("tripwire") | not))
        and ([.. | .command? // empty] | length >= 4 and all(endswith("; exit 0")))' hooks/hooks.json >/dev/null \
  && ok "hooks: guard on Bash|PowerShell, skill order on Skill, session install check, no tripwire, every command fail-safe (; exit 0)" || bad "hooks wiring"
# exit 2 is Claude Code's blocking code (python exits 2 on a missing script): a missing or crashing hook script
# must exit 0 and its stdout must still reach Claude Code
HT=$(mktemp_win); mkdir -p "$HT/missing/scripts" "$HT/broken/scripts"
for f in $(jq -r '[.. | .command? // empty | capture("scripts/(?<f>[a-z_-]+\\.py)").f] | unique[]' hooks/hooks.json); do
  printf 'import sys\nprint("{\\"marker\\": \\"%s\\"}")\nsys.exit(2)\n' "$f" > "$HT/broken/scripts/$f"
done
hfail=""
while IFS= read -r h; do
  out=$(CLAUDE_PLUGIN_ROOT="$HT/missing" bash -c "$h" </dev/null 2>/dev/null); rc=$?
  [ $rc -eq 0 ] && [ -z "$out" ] || hfail+="missing script rc=$rc: $h"$'\n'
  out=$(CLAUDE_PLUGIN_ROOT="$HT/broken" bash -c "$h" </dev/null 2>/dev/null); rc=$?
  [ $rc -eq 0 ] && grep -q '"marker"' <<<"$out" || hfail+="exit-2 script rc=$rc stdout='$out': $h"$'\n'
done < <(jq -r '.. | .command? // empty' hooks/hooks.json)
rm -rf "$HT"
[ -z "$hfail" ] && ok "hooks: a missing or exit-2 script never blocks (exit 0, stdout passes through)" || bad "hooks fail-safe" "$hfail"

# ---- testlab (pure parts: scenarios, plan expansion, analysis checks; no stack, no Unity)
run "testlab: unit tests" python3 -B testlab/tests/test_lab.py
run "testlab: packet impairment (S18) unit tests" python3 -B testlab/tests/test_netem.py
run "testlab: native game server mode unit tests" python3 -B testlab/tests/test_native.py
run "testlab: failure-summary unit tests" python3 -B testlab/tests/test_failsum.py
run "testlab: harness defects H1-H7 (M4) unit tests" python3 -B testlab/tests/test_m4_harness.py
run "testlab: frame GC columns (UCF F-21) unit tests" python3 -B testlab/tests/test_framegc.py
run "testlab: external stack mode (SSH remote layer, wiring, host preflight) unit tests" python3 -B testlab/tests/test_external.py
run "testlab: G5 churn firewall cut unit tests" python3 -B testlab/tests/test_firewall.py
run "testlab: G5 churn family (schedule, copies, driver) unit tests" python3 -B testlab/tests/test_churn.py
run "testlab: G5 churn checks unit tests" python3 -B testlab/tests/test_churn_checks.py
run "testlab: G5 churn runner and dry run unit tests" python3 -B testlab/tests/test_churn_runner.py
run "testlab: scenarios load" python3 -B testlab/testlab.py list
find testlab -name '__pycache__' -type d -exec rm -rf {} + 2>/dev/null

# ---- registry
run "registry structure" scripts/check-registry.sh --structure-only
run "registry domain rules + optional repos" tests/check-registry.test.sh
fi
if $use_ws; then runl "registry paths exist in workspace" scripts/check-registry.sh # workspace-list
else skp "registry paths exist in workspace" "--no-workspace"; fi

if ! $workspace_only; then
# ---- git guard, skill contract lint, routing (task + historical replay)
run "cross-platform helpers + UTF-8 output (Linux, WSL, Windows git-bash)" env -u TMPDIR tests/compat.test.sh
run "git-guard unit tests" tests/git-guard.test.sh
run "skills lint (contract)" tests/skills-lint.sh
run "line budget (gitguard.py, context.py, run-checks.py under 500 lines; self-test at 499/500)" tests/line-budget.test.sh
run "English-only fixture cases" env -u TMPDIR tests/english-only.test.sh
run "English-only enforcement (report available)" python3 -B scripts/checks/english-only.py --enforce
run "Portable-paths fixture cases" env -u TMPDIR tests/portable-paths.test.sh
run "Portable-paths enforcement" python3 -B scripts/checks/portable-paths.py --enforce
run "Workspace readers guard (jq readers map paths, Python readers use the helper)" bash scripts/checks/workspace-readers.sh .
run "session state + tripwire removed (state paths, stale latch files inert)" env -u TMPDIR tests/session-state.test.sh
run "file guard (Write/Edit/MultiEdit/NotebookEdit/Read)" env -u TMPDIR tests/file-guard.test.sh
run "hook cost (no git guard on Read, bytecode in the state dir, gitlinks cache, python3 alias)" env -u TMPDIR tests/hook-perf.test.sh
run "slash commands (files, parsing, invocation)" env -u TMPDIR tests/commands.test.sh
run "UI component catalog + selection (UIToolkit git fixture, refs, NOT_AVAILABLE)" env -u TMPDIR tests/ui-catalog.test.sh
run "UI plan commands (intent, skills per verb, NOT_UI, NEEDS_CONTEXT, Figma URL)" env -u TMPDIR tests/ui-commands.test.sh
run "UI plan routing, golden matrix, component selection (fixture workspace)" env -u TMPDIR tests/ui-skill-routing.test.sh
run "UI skills content, docs, snapshot Next line for UI paths (fixture workspace)" env -u TMPDIR tests/ui-skills.test.sh
run "dev tools + services (probes, snapshot, doctor, no secrets, registry checks)" env -u TMPDIR tests/devtools.test.sh
run "Figma connector environment check (fixture Unity projects, no network)" env -u TMPDIR tests/ui-figma-env.test.sh
run "worktree-aware context" tests/worktree.test.sh
run "check runner state model" tests/run-checks.test.sh
run "artifact contract, lifecycle, trace and approval fixtures" tests/artifacts.test.sh
run "artifact quality checker (review identity, immutable reviews, --domain/--kind selection, trace rows)" env -u TMPDIR tests/artifact-quality.test.sh
run "authoring to engineering handoff end to end (lifecycle, invalidation)" env -u TMPDIR tests/handoff-e2e.test.sh
run "run-checks targets the invoking worktree, writes no pyc, guards the canonical checkout" tests/worktree-target.test.sh
run "candidate tree checks" tests/checks-candidate.test.sh
run "Unity csc project-local reference resolution (fixture projects, no Unity)" bash tests/unity-csc.test.sh
run "factory-status rollout / resume fixture" tests/factory-status.test.sh
run "install-status stale-install detection" tests/install-status.test.sh
run "release-check gate (throwaway repo, local bare origin)" env -u TMPDIR tests/release-check.test.sh
run "delivery pipeline (tier, plan, dispatch, verdicts, gate)" env -u TMPDIR tests/pipeline.test.sh
run "generic delivery (pipeline on a plain repo, no registry)" env -u TMPDIR tests/delivery-generic.test.sh
run "factory workflow (scripts/factory-workflow.py: plan, status, dispatch, report, Agent-tool runner pins)" env -u TMPDIR tests/workflow.test.sh
run "run-all --affected suite selection" tests/affected.test.sh
run "CI matrix plan (scripts/ci-plan.py: affected suites, fail-safe full, Windows list)" env -u TMPDIR tests/ci-plan.test.sh
run "run-all -j scheduler (order, counts, concurrency cap, live lane, run1 alone)" tests/run-all-parallel.test.sh
run "changelog fragments (changelog.d, scripts/changelog.py; [Unreleased] stays empty)" tests/changelog.test.sh
run "registry fragments (registry/ -> registry.json build, placement, merge)" tests/registry-fragments.test.sh
run "subagent policy (rule text per role and agent, check-registry scope)" python3 -B tests/subagent-policy.test.py
run "model policy (routes, resolve_step, overrides, routing file)" python3 -B tests/model-policy.test.py
# Codex packaging (.codex-plugin, .agents/plugins, hooks/codex-hooks.json, scripts/codex_hook.py)
codex_post() { # rc output
  local cxsum cxpass; cxsum=$(tail -1 <<<"$2"); cxpass=$(sed -n 's/.*, \([0-9]*\) passed,.*/\1/p' <<<"$cxsum")
  if [ "$1" -ne 0 ]; then _bad "Codex plugin: manifest, marketplace, hook config, adapter" "$2"
  elif [ "${cxpass:-0}" -eq 0 ]; then _skp "Codex plugin: manifest, marketplace, hook config, adapter" "${cxsum#codex-plugin tests: }: Codex packaging files absent"
  else _ok "Codex plugin: manifest, marketplace, hook config, adapter (${cxsum#codex-plugin tests: })"; fi
}
runp "Codex plugin" codex_post env -u TMPDIR tests/codex-plugin.test.sh
run "skill citation checker (fixture repos)" env -u TMPDIR tests/skill-citations.test.sh
run "engineering routing contract unchanged (golden, stand-in workspace)" env -u TMPDIR tests/routing-golden.test.sh
run "repos without a remote do not crash status or the git guard" env -u TMPDIR tests/registry-nulls.test.sh
  run "domain and artifact-kind routing (stand-in workspace)" env -u TMPDIR tests/domains-routing.test.sh
  run "Game Design domain: routing, feature-state ownership, standalone (no game-ai-workflows)" env -u TMPDIR tests/domains.test.sh
run "domain foundation (context --kind/--domain resolve each domain lead, plugin copy)" env -u TMPDIR tests/domains-foundation.test.sh
run "asset manifest checker (license, delivery path inside the repo)" env -u TMPDIR tests/asset-manifest.test.sh
run "Game Design production workflow" tests/design-workflow.test.sh
run "dogfood write grader (offline, recorded transcripts)" tests/dogfood-grader.test.sh
run "UI/UX production workflow" tests/ui-workflow.test.sh
run "2D Art production workflow" tests/art2d-workflow.test.sh
run "3D Art production workflow" tests/art3d-workflow.test.sh
run "VFX production workflow" tests/vfx-workflow.test.sh
run "VFX production helpers: vfx-style profile, lint, VFX Graph adapter (no network, no Unity)" env -u TMPDIR tests/vfx-production.test.sh
run "VFX production planner: eight-step lifecycle, evidence binding and owner gates (no network, no Unity)" env -u TMPDIR tests/vfx-plan.test.sh
run "asset-gen engine, core templates, image QA, gen-run quality plugin (temp authoring repo, no network)" env -u TMPDIR tests/assetgen.test.sh
run "Comfy Desktop setup script and the vendored 9router node (fake Desktop dir, ComfyUI and CLIs, no network)" env -u TMPDIR tests/comfy-desktop-setup.test.sh
run "netcode-headless server resolution (fixture repos)" env -u TMPDIR tests/netcode-headless.test.sh
run "skill scaffolder + touchpoints (throwaway plugin copy)" env -u TMPDIR tests/new-skill.test.sh
run "parallel-work policy lint bites (throwaway plugin copy)" env -u TMPDIR tests/parallel-policy.test.sh
run "workspace default by platform (shell + Python helper, stubbed uname)" env -u TMPDIR tests/workspace-default.test.sh
run "plugin registry loader (CLAUDE_PLUGIN_ROOT set and unset)" env -u TMPDIR tests/plugin-registry.test.sh
# plan paths (task checks-lows): skipped while the suite is absent; the run line stays visible to list_suites
if [ -f tests/plan-paths.test.sh ]; then run "plan paths (portable plan path validation)" env -u TMPDIR tests/plan-paths.test.sh; fi
fi
# workspace-list-begin
if ! $use_ws; then skp "orca commands cited in parallel-work.md" "--no-workspace"
elif ! command -v orca >/dev/null 2>&1; then skp "orca commands cited in parallel-work.md" "orca not on PATH"
else run "orca commands cited in parallel-work.md exist in orca --help" tests/orca-commands.test.sh; fi
# ---- live workspace (read-only): runl / block - with -j N in the background next to the fixture suites, one at a time
if $use_ws; then runl "routing properties over real history" python3 -B tests/routing-properties.test.py
else skp "routing properties over real history" "--no-workspace"; fi
if $use_ws; then runl "registry facts re-probed in the repos" tests/facts.test.sh
else skp "registry facts re-probed in the repos" "--no-workspace"; fi
live_citations() {  # MOVED (anchor unique elsewhere) is a warning here and a failure under --release
  local cit citrc l
  if $release; then run "skill line citations point at their symbols (integration branches, --strict)" python3 -B scripts/checks/skill-citations.py --strict
  else
    cit=$(python3 -B scripts/checks/skill-citations.py 2>&1); citrc=$?
    if [ $citrc -ne 0 ]; then bad "skill line citations point at their symbols (integration branches)" "$cit"
    else ok "skill line citations point at their symbols (integration branches)"
      # wrn counts a moved citation the same way at -j 1 (_wrn) and in a -j N block (replay counts its WARN line)
      while IFS= read -r l; do wrn "moved citation: ${l#MOVED }"; done < <(grep '^MOVED ' <<<"$cit")
      # the hint is a plain note (no WARN prefix, never counted)
      grep -q '^MOVED ' <<<"$cit" && note "      hint: rewrite moved citations with python3 -B scripts/checks/skill-citations.py --fix (fails under --release)"
    fi
  fi
}
if $use_ws; then gated scripts/checks/skill-citations.py && block live_citations
else skp "skill line citations against the repos" "--no-workspace"; fi
if $use_ws; then runl "routing + history replay" tests/routing.test.sh
else
  # task scenarios resolve --paths only, but factory-context still needs the workspace markers and a git
  # work tree per registry repo: a throwaway stand-in (empty repos), never the real workspace
  SW=$(mktemp_win)
  while IFS= read -r p; do
    git init -q "$SW/$p" && git -C "$SW/$p" -c user.email=t@t -c user.name=t commit -q --allow-empty -m init
  done < <(jq -r '.repos[].path' registry.json)
  while IFS= read -r m; do mkdir -p "$SW/$(dirname "$m")"; touch "$SW/$m"; done < <(jq -r '.workspace.root_markers[]' registry.json)
  run "routing (task scenarios only, stand-in workspace)" env RPG_FACTORY_WORKSPACE="$SW" tests/routing.test.sh --no-history
  cleanup+=("$SW")  # removed after the last suite ended (with -j N this one may still be running)
fi

# workspace-list-end
if ! $workspace_only; then
# ---- resolver behaviour (pure jq, no workspace needed)
resolve() { # repo files-json
  jq -c --arg repo "$1" --argjson files "$2" --argjson subst '{"{dotnet}":"dotnet.exe","{plugin_root}":"/p"}' \
    --argjson tools '{"go":"/usr/bin/go","dotnet":"/x/dotnet.exe","python3":"/usr/bin/python3","protoc":"/usr/bin/protoc","protoc-gen-go":"/x","jq":"/usr/bin/jq","docker":null}' \
    -f scripts/lib/resolve.jq registry.json
}
expect() { # name jq-predicate json
  if jq -e "$2" <<<"$3" >/dev/null 2>&1; then ok "resolve: $1"; else bad "resolve: $1" "$(jq -c '{touched,dependents,unmapped}' <<<"$3")"; fi
}
r=$(resolve server '[{"path":"backend/shared/proto/wire.proto","status":"--","source":"given"}]')
expect "wire.proto -> server.proto (longest prefix)" '.touched == ["server.proto"]' "$r"
expect "wire.proto dependents include C# server + integration" '(.dependents | index("server.gameserver-dotnet")) and (.dependents | index("server.integration-test"))' "$r"
expect "proto triggers proto-regen extended check" 'any(.checks[]; .id == "proto-regen" and .tier == "extended")' "$r"
r=$(resolve server '[{"path":"backend/gateway/internal/redirect.go","status":" M","source":"worktree"}]')
expect "gateway fast checks = vet+test+build" '[.checks[] | select(.tier=="fast" and .module=="server.gateway") | .id] == ["go-vet","go-test","go-build"]' "$r"
expect "gateway dependents = integration only" '.dependents == ["server.integration-test"]' "$r"
r=$(resolve server '[{"path":"backend/gameserver-dotnet/GameServer/Program.cs","status":" M","source":"worktree"}]')
expect "{dotnet} substituted" 'any(.checks[]; .run == "dotnet.exe build -c Release")' "$r"
r=$(resolve server '[{"path":"backend/gameserver-dotnet/GameServer/Net/Generated/Wire.cs","status":" M","source":"worktree"}]')
expect "generated path flagged" '.generated_hits | length == 1' "$r"
r=$(resolve client '[{"path":"Assets/Samples/Netcode/DOTS Sample/Scripts/A.cs","status":" M","source":"worktree"},{"path":"Assets/Samples/Cuvara UI Toolkit/","status":"??","source":"worktree"},{"path":"Packages/com.gdk.core","status":" M","source":"worktree"},{"path":"Packages/com.gdk.3rd","status":" M","source":"worktree"},{"path":"weird/file.txt","status":"??","source":"worktree"}]')
expect "DOTS Sample beats Assets/Samples" '.files[0].module == "client.dots-sample"' "$r"
expect "untracked sample dir -> samples-imported" '.files[1].module == "client.samples-imported"' "$r"
expect "removed GDK paths -> repo-level (client.root)" '.files[2:4] | all(.module == "client.root" and .fallback == true)' "$r"
expect "unknown path -> repo-level (client.root), not unmapped" '.files[4].module == "client.root" and .files[4].fallback == true and .unmapped == [] and .repo_level == ["Packages/com.gdk.core","Packages/com.gdk.3rd","weird/file.txt"]' "$r"
expect "removed GDK module is absent from registry" 'all(.modules[]; .id != "client.gdk-submodules")' "$(<registry.json)"
expect "{plugin_root} substituted in package-pins" 'any(.checks[]; .run == "python3 -B /p/scripts/checks/unity-package-pins.py .")' "$r"
r=$(resolve server '[]')
expect "no files -> no checks" '.checks == [] and .touched == []' "$r"

fi
# workspace-list-begin
# ---- live context script (read-only against the real workspace)
live_context() {
  local out out2 md
  # every registered repo is snapshotted, except optional repos that are absent on disk, which are reported
  if out=$(scripts/factory-context.sh --json 2>&1) && jq -e --slurpfile reg registry.json '
      ([.repos[].repo] + (.optional_repos_absent // [])) as $seen
      | ($seen | sort) == ($reg[0].repos | keys | sort)
        and all((.optional_repos_absent // [])[]; $reg[0].repos[.].optional == true)' <<<"$out" >/dev/null; then
    ok "factory-context --json: every registered repo (absent optional repos reported)"
    jq -e 'all(.repos[]; .error == null and (.branch | length) > 0)' <<<"$out" >/dev/null \
      && ok "factory-context: branch resolved for each repo" || bad "factory-context: branch per repo" "$out"
    out2=$(scripts/factory-context.sh --repo server --json --paths backend/gameserver-dotnet/GameServer/Program.cs 2>&1)
    jq -e 'any(.toolchain[]; .tool == "dotnet" and .resolved != null)' <<<"$out2" >/dev/null \
      && ok "factory-context: dotnet resolved lazily for a .NET change ($(jq -r '.toolchain[] | select(.tool=="dotnet") | .resolved' <<<"$out2"))" \
      || bad "factory-context: dotnet not resolved (dotnet / dotnet.exe)"
  else
    bad "factory-context --json" "$out"
  fi
  out=$(scripts/factory-context.sh --repo server --json --paths backend/gateway/x.go 2>&1)
  jq -e '.repos[0].touched == ["server.gateway"] and (.repos[0].files | length == 1)' <<<"$out" >/dev/null \
    && ok "factory-context --paths ignores working tree" || bad "factory-context --paths" "$out"
  scripts/factory-context.sh --paths x >/dev/null 2>&1; [ $? -eq 2 ] \
    && ok "factory-context --paths without --repo is rejected" || bad "factory-context --paths without --repo"
  md=$(scripts/factory-context.sh --repo client 2>&1)
  grep -q "^## client:" <<<"$md" && ok "factory-context markdown renders" || bad "factory-context markdown" "$md"
}
if $use_ws; then gated scripts/factory-context.sh && block live_context
else skp "factory-context live checks" "--no-workspace"; fi

# workspace-list-end
if ! $workspace_only; then
# ---- sgl-determinism (ADR-10) against fixtures: banned calls fail, comments/strings/allowed MathF pass
dt=$(mktemp_win)
printf '%s\n' 'class A {' '  float F(float x) => MathF.Sqrt(x) + MathF.Abs(x); // MathF.Sin(x) in a comment' \
  '  string S = "Math.Pow(1, 2)";' '}' > "$dt/Ok.cs"
out=$(python3 -B scripts/checks/sgl-determinism.py "$dt" 2>&1); rc=$?
[ $rc -eq 0 ] && grep -q "^OK: sgl-determinism files=1 banned=0" <<<"$out" \
  && ok "sgl-determinism: allowed MathF, comments and strings pass" || bad "sgl-determinism allowed fixture" "$out"
printf '%s\n' 'class B {' '  float G(float x) => MathF.Atan2(x, 1f);' '  double H(double y) => System.Math.Pow(y, 2);' '}' > "$dt/Bad.cs"
out=$(python3 -B scripts/checks/sgl-determinism.py "$dt" 2>&1); rc=$?
[ $rc -eq 1 ] && grep -q "Bad.cs:2: MathF.Atan2" <<<"$out" && grep -q "Bad.cs:3: Math.Pow" <<<"$out" \
  && ok "sgl-determinism: banned calls fail with path:line" || bad "sgl-determinism banned fixture" "$out"
rm -f "$dt"/*.cs
python3 -B scripts/checks/sgl-determinism.py "$dt" >/dev/null 2>&1; [ $? -eq 2 ] \
  && ok "sgl-determinism: empty directory is an error, not a pass" || bad "sgl-determinism empty dir"
rm -rf "$dt"

fi
# workspace-list-begin
# ---- Factory check scripts against the live workspace (read-only)
live_checks() {
  local wsr cl pin_files out hout ph r p rc
  wsr="$(rpgf_default_workspace)"
  run "sgl-determinism on Shared.GameLogic" python3 -B scripts/checks/sgl-determinism.py \
    "$wsr/rpg-mmo-server/backend/gameserver-dotnet/Shared.GameLogic"
  # pin-status reads the client's working tree. When the user has uncommitted pin files (the local file:
  # toggle is a human gate and their state), a live FAIL says nothing about this plugin: then verify the
  # committed HEAD through a read-only export and report SKIP with the reason - never PASS.
  cl="$wsr/IndieRPGMMOAdventure"
  pin_files=(Packages/manifest.json Packages/packages-lock.json "Assets/Samples/Netcode/DOTS Sample/.sample-source")
  if ! gated scripts/checks/pin-status.py; then :
  elif out=$(python3 -B scripts/checks/pin-status.py 2>&1); then ok "pin-status (client pins vs upstream tags)"
  elif [ -n "$(git -C "$cl" status --porcelain -- "${pin_files[@]}" 2>/dev/null)" ]; then
    ph=$(mktemp_win); mkdir -p "$ph/ws/IndieRPGMMOAdventure"
    git -C "$cl" archive HEAD -- "${pin_files[@]}" | tar -x -C "$ph/ws/IndieRPGMMOAdventure"
    for r in Netcode UnityDots UIToolkit rpg-mmo-server; do
      [ -d "$wsr/$r/.git" ] && git clone -q --shared --no-checkout "$wsr/$r" "$ph/ws/$r"; done
    if hout=$(python3 -B scripts/checks/pin-status.py --workspace "$ph/ws" 2>&1); then
      skp "pin-status on the live tree" "client pin files have uncommitted user changes; committed HEAD: $(tail -1 <<<"$hout")"
    else bad "pin-status (committed HEAD, live tree also has user changes)" "$hout"; fi
    rm -rf "$ph"
  else bad "pin-status (client pins vs upstream tags)" "$out"; fi
  run "wire-parity (Wire.cs bytes + protocol version)" bash scripts/checks/wire-parity.sh
  if gated scripts/checks/pin-plan.py; then
    out=$(python3 -B scripts/checks/pin-plan.py com.cuvara.netcode v0.45.0 --client-ref 17b7737^ 2>&1)
    grep -q "hash=2eb6ddbc4e0c62544fa860b3a4f7e64071918f0b" <<<"$out" && grep -q "DOTSNetworkBridge.cs" <<<"$out" \
      && ok "pin-plan replays 17b7737 (lock hash + DOTS Sample file)" || bad "pin-plan replay of 17b7737" "$out"
    out=$(python3 -B scripts/checks/pin-plan.py com.cuvara.dots v99.0.0 2>&1); rc=$?
    [ $rc -eq 1 ] && grep -q "BLOCKED: tag v99.0.0 not found" <<<"$out" && ok "pin-plan blocks on a missing tag" || bad "pin-plan missing-tag gate" "$out"
  else not_affected   # two pin-plan checks: gated counted the first
  fi
  for p in Netcode UnityDots UIToolkit; do
    gated scripts/checks/package-ready.py || continue
    out=$(python3 -B scripts/checks/package-ready.py "$wsr/$p" 2>&1); rc=$?
    { [ $rc -eq 0 ] && grep -q "READY to tag" <<<"$out"; } || { [ $rc -eq 1 ] && grep -q "NOT READY" <<<"$out"; } \
      && ok "package-ready $p -> $(grep -m1 -oE 'NOT READY|READY to tag v[0-9.]+' <<<"$out")" || bad "package-ready $p" "$out"
  done
  if ! gated scripts/checks/netcode-headless.sh; then :
  elif command -v dotnet >/dev/null 2>&1 || command -v dotnet.exe >/dev/null 2>&1; then
    out=$(bash scripts/checks/netcode-headless.sh 2>&1); rc=$?
    [ $rc -eq 0 ] && ok "netcode headless tests: $(sed -n 's/^headless tests: //p' <<<"$out")" || bad "netcode headless tests" "$(tail -5 <<<"$out")"
  else skp "netcode headless tests" "no dotnet/dotnet.exe"; fi
}
$use_ws && block live_checks

# ---- live derived status + install state
if $use_ws; then
  runl "factory-status on the real workspace (read-only)" python3 -B scripts/factory-status.py
fi
# workspace-list-end
if ! $workspace_only; then
ist=$(python3 -B scripts/install-status.py --json 2>/dev/null | jq -r .state)
if $release; then
  [ "$ist" = "CURRENT" ] && ok "installed plugin == source (release gate)" || bad "installed plugin == source (release gate)" "$(python3 -B scripts/install-status.py)"
  [ -z "$(git status --porcelain)" ] && ok "source is committed (release gate)" || bad "source is committed (release gate)" "uncommitted changes"
  run1 "safety through the installed hooks (disposable workspace)" env -u TMPDIR tests/installed-safety.sh
else
  skp "installed plugin == source" "install state $ist; required only with --release"
fi

# ---- package pins checker behaviour
T=$(mktemp_win); mkdir -p "$T/Packages"
echo '{"dependencies":{"a":"https://x/a.git#v1","b":"1.0.0"}}' > "$T/Packages/manifest.json"
echo '{"dependencies":{"a":{"version":"https://x/a.git#v1"}}}' > "$T/Packages/packages-lock.json"
python3 scripts/checks/unity-package-pins.py "$T" >/dev/null && ok "package-pins: agreeing pins pass" || bad "package-pins: agreeing pins pass"
echo '{"dependencies":{"a":{"version":"https://x/a.git#v0"}}}' > "$T/Packages/packages-lock.json"
python3 scripts/checks/unity-package-pins.py "$T" >/dev/null && bad "package-pins: mismatch must fail" || ok "package-pins: mismatch fails"
echo '{"dependencies":{"a":"file:/mnt/c/x"}}' > "$T/Packages/manifest.json"
python3 scripts/checks/unity-package-pins.py "$T" >/dev/null && bad "package-pins: file: must fail" || ok "package-pins: file: path fails"
echo '{"dependencies":{"b":"1.0.0"}}' > "$T/Packages/manifest.json"
python3 scripts/checks/unity-package-pins.py "$T" >/dev/null && bad "package-pins: empty selection must fail" || ok "package-pins: zero git deps fails"
rm -rf "$T"

# ---- package-ready: when git cannot read the tree, readiness is unknown (exit 2), never READY
T=$(mktemp_win)
printf '{"name":"com.cuvara.netcode","version":"9.9.9"}\n' > "$T/package.json"; printf '## [9.9.9] - 2026-01-01\n' > "$T/CHANGELOG.md"
out=$(GIT_CEILING_DIRECTORIES="$T" python3 -B scripts/checks/package-ready.py "$T" 2>&1); rc=$?
[ $rc -eq 2 ] && grep -q "readiness unknown" <<<"$out" && ! grep -q "READY to tag" <<<"$out" \
  && ok "package-ready: unreadable git tree is an error, not READY" || bad "package-ready on a non-repo (rc=$rc)" "$out"
rm -rf "$T"

# ---- alone (run1): the shared git config guard suite, then Claude Code's own validator
run1 "git environment isolation + shared-config guard (throwaway repos)" env -u TMPDIR tests/git-env-isolation.test.sh
fi
if $use_claude && command -v claude >/dev/null 2>&1; then
  # --workspace-only --base: the validator runs only when the change reaches the plugin's manifests or skills (key claude-plugin-validate)
  ws_gate claude-plugin-validate && run1 "claude plugin validate --strict . (marketplace)" claude plugin validate --strict .
  ws_gate claude-plugin-validate && run1 "claude plugin validate --strict .claude-plugin/plugin.json (plugin + skills)" claude plugin validate --strict .claude-plugin/plugin.json
else
  skp "claude plugin validate" "claude CLI unavailable or --no-claude"
fi

drain
[ -n "$QD" ] && rm -rf "$QD"
[ ${#cleanup[@]} -gt 0 ] && rm -rf "${cleanup[@]}"
find scripts tests testlab -name '__pycache__' -type d -exec rm -rf {} + 2>/dev/null

# ---- the shared git config (common dir) must be byte-identical to what it was when the run started
if ! $workspace_only && [ -n "${GITCFG_FILE:-}" ]; then
  if out=$(gitcfg_verify); then ok "shared git config unchanged during the run"
  elif [ -n "${GITCFG_COPY:-}" ] && [ "$(gitcfg_classify "$GITCFG_COPY" "$GITCFG_FILE")" = WARN ]; then
    # counted (summary line), exit code unaffected; the copy is removed by runall_cleanup (GITCFG_KEEP stays empty)
    wrn "shared git config: only other sessions' branch/worktree sections were added during the run" "$(diff -u "$GITCFG_COPY" "$GITCFG_FILE")"
  else GITCFG_KEEP=1; bad "shared git config changed during the run" "$out"; fi
elif ! $workspace_only; then skp "shared git config unchanged during the run" "not inside a git repository"; fi

runall_finish
echo "----"
echo "wall time: $(( $(date +%s) - t_start ))s (-j $jobs)"
runall_slowest
runall_summary
# An affected run with a base that reaches no check (every skip not affected) exits 6, NOT_RUN: nothing ran because
# nothing is reached, not because a check was lost, but that is no evidence either, so it is never a pass (exit 0).
# Any other run with 0 passes, or any failure, exits 1. The status reaches runall_cleanup (runall_rc), so the result
# record's exit matches (6); no suite ran, so no suite PASS record exists.
if [ -n "$AFF" ] && [ "$pass" -eq 0 ] && [ "$fail" -eq 0 ] && [ "$naff" -gt 0 ] && [ "$skip" -eq "$naff" ]; then
  echo "run-all: nothing the change reaches: no check ran (not affected: $naff)"
  echo "run-all: exit 6 = NOT_RUN: no evidence; run without --base (or with --only-suites) for a verdict"
  exit 6
fi
[ "$pass" -gt 0 ] && [ "$fail" -eq 0 ]
