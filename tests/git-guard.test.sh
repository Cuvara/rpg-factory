#!/usr/bin/env bash
# Unit tests for scripts/git-guard.py. Builds a throwaway fake workspace in a temp
# dir (never touches the real repos), feeds hook payloads, and checks the decision.
# Cases follow the `# ---- ` groups below; --case NAMES runs only those (tests/affected.py maps changed files to cases).
# case-map: skill-read skills/*/SKILL.md
# Selection: only a skills/<name>/SKILL.md change selects a case (skill-read); every other input runs ALL cases - the suite's own
# file, root files, registry.json, scripts/git-guard.py, scripts/lib/gitguard.py, scripts/lib/rpgf_guard/* (scripts/lib/guard/* before the rename), scripts/factory_session.py,
# scripts/factory-context.sh, scripts/lib/compat.sh and tests/affected.py. A guard module has no map line on purpose: every module
# is imported by another, up to runtime.py, which every case runs through, so no module change is narrower than ALL.
set -uo pipefail
CASES='retry-selftest skill-read process-kill policy wrappers commit-ops gh-api v2-misc worktrees latch modes tech-skills remote-mutations local-refs classification mode-switch language cli-selftest'
usage() {
  printf '%s\n' 'Usage: git-guard.test.sh [--case NAMES | --only NAMES] [--list-cases] [-h|--help]'     'NAMES is a comma-separated list; selectors may be repeated. No selector runs every case.'
}
SELECTED=; list_cases=0
add_cases() {
  local selected
  local -a tokens
  read -r -a tokens <<< "${1//,/ }"
  [ "${#tokens[@]}" -gt 0 ] || { printf 'Empty case selector\n' >&2; exit 2; }
  for selected in "${tokens[@]}"; do
    [[ " $CASES " == *" $selected "* ]] || { printf 'Unknown case: %s\n' "$selected" >&2; exit 2; }
    [[ " $SELECTED " == *" $selected "* ]] || SELECTED+=" $selected"
  done
}
while [ "$#" -gt 0 ]; do
  case "$1" in
    -h|--help) usage; exit 0 ;;
    --list-cases) list_cases=1; shift ;;
    --case|--only) [ "$#" -ge 2 ] || { usage >&2; exit 2; }; add_cases "$2"; shift 2 ;;
    --case=*|--only=*) add_cases "${1#*=}"; shift ;;
    *) printf 'Unknown argument: %s\n' "$1" >&2; usage >&2; exit 2 ;;
  esac
done
# Validate before the fixture workspace or any temp dir exists.
if [ "$list_cases" = 1 ]; then printf '%s\n' $CASES; exit 0; fi
all_cases=0; [ -n "$SELECTED" ] || { SELECTED="$CASES"; all_cases=1; }
has_case() { [[ " $SELECTED " == *" $1 "* ]]; }
. "$(dirname "${BASH_SOURCE[0]}")/../scripts/lib/compat.sh"

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && { pwd -W 2>/dev/null || pwd; })"
GUARD="$ROOT/scripts/git-guard.py"
TMP="$(mktemp_win)" || exit 1; [ -d "$TMP" ] || exit 1
trap 'rm -rf "$TMP"' EXIT
unset RPG_FACTORY_WORKSPACE   # the developer shell may point it at the real workspace; this test builds its own
export TMPDIR="$TMP" RPG_FACTORY_STATE_DIR="$TMP/state"   # mode state stays inside this test

WS="$TMP/ws"
OUT="$TMP/outside"
mkdir -p "$WS/rpg-mmo-server/backend" "$WS/IndieRPGMMOAdventure/ProjectSettings" "$OUT"
touch "$WS/rpg-mmo-server/backend/TEAM.md" "$WS/IndieRPGMMOAdventure/ProjectSettings/ProjectVersion.txt"
for r in "$WS/rpg-mmo-server" "$WS/IndieRPGMMOAdventure" "$OUT"; do
  git -C "$r" init -q -b develop
  git -C "$r" -c user.email=t@t -c user.name=t commit -q --allow-empty -m init
done
SERVER="$WS/rpg-mmo-server"
CLIENT="$WS/IndieRPGMMOAdventure"
FEATURE="$TMP/ws/feature-repo"
git init -q -b feat/gateway/x "$FEATURE"
LINKED="$TMP/linked-guard-wt"
git -C "$SERVER" worktree add -q -b feat/guard/linked-check "$LINKED" develop

pass=0; fail=0
guard_command() { CLAUDE_PLUGIN_ROOT="$ROOT" python3 "$GUARD"; }
# Keep the first twelve ordinary cases, every rcheck case (one or two per advisory
# class) and all explicit environment overrides on the real hook process. The
# standalone malformed-input, hook wiring, mode and crash-safety cases below also
# keep their original process boundaries. Env cases never use the real_checks
# budget; the end of the file asserts the exact real-hook count (12 + rchecks).
real_checks=12
real_hook_cases=0; rcheck_cases=0
coproc GUARD_BATCH {
  CLAUDE_PLUGIN_ROOT="$ROOT" python3 -B "$GUARD" --batch |
    command jq --unbuffered -r '
      . as $result | (try (.out | if length == 0 then {} else fromjson end |
        if .hookSpecificOutput.permissionDecision then "DECISION"
        else ((.hookSpecificOutput.additionalContext // "") |
          (capture("^rpg-factory advisory [(](?<l>[a-z]+)[)]") // {l:"allow"}) | .l) end)
        catch "invalid-json") as $level |
      [if $result.error then "invalid-json" else $level end, ($result | tojson)] | @tsv'
}
batch_pid=$GUARD_BATCH_PID
exec {batch_in}>&"${GUARD_BATCH[1]}" {batch_out}<&"${GUARD_BATCH[0]}"
# JSON quoting without launching jq for every case (commands include heredocs,
# backslashes, tabs and non-ASCII paths). Hook command strings never contain NUL.
json_quote() {
  local value="$1"
  value=${value//\\/\\\\}; value=${value//\"/\\\"}
  value=${value//$'\n'/\\n}; value=${value//$'\r'/\\r}
  value=${value//$'\t'/\\t}; value=${value//$'\b'/\\b}; value=${value//$'\f'/\\f}
  REPLY="\"$value\""
}
now_ms() { # NOW = milliseconds (EPOCHREALTIME when bash has it, else whole seconds)
  if [ -n "${EPOCHREALTIME:-}" ]; then local t=${EPOCHREALTIME/[.,]/}; NOW=$((10#$t / 1000)); else NOW=$((SECONDS * 1000)); fi
}
check() { # expected cwd command [env] [tool]
  local expected="$1" cwd="$2" cmd="$3" envset="${4:-}" tool="${5:-Bash}" payload out got rc
  if [ "$real_checks" -le 0 ] && [ -z "$envset" ]; then
    local qc qd qt response
    json_quote "$cmd"; qc=$REPLY
    json_quote "$cwd"; qd=$REPLY
    json_quote "$tool"; qt=$REPLY
    printf '{"hook_event_name":"PreToolUse","tool_name":%s,"tool_input":{"command":%s},"cwd":%s,"session_id":"guardtest"}\n' "$qt" "$qc" "$qd" >&"$batch_in"
    if IFS= read -r response <&"$batch_out"; then
      response=${response%$'\r'}; got=${response%%$'\t'*}; out=${response#*$'\t'}
    else got=invalid-json; out='batch process ended unexpectedly'; fi
    if [ "$got" = "$expected" ]; then pass=$((pass + 1))
    else fail=$((fail + 1)); printf 'FAIL expected=%s got=%s cwd=%s cmd=%q\n  out=%s\n' "$expected" "$got" "${cwd#$TMP/}" "$cmd" "$out"; fi
    return
  fi
  if [ -z "$envset" ]; then real_checks=$((real_checks - 1)); real_hook_cases=$((real_hook_cases + 1)); fi
  payload=$(jq -cn --arg c "$cmd" --arg d "$cwd" --arg t "$tool" '{hook_event_name:"PreToolUse", tool_name:$t, tool_input:{command:$c}, cwd:$d, session_id:"guardtest"}')
  # The hook fails open: an internal error can mean empty output, even with rc=0.
  # Mechanism shown (the nogit repro below): a git probe that fails returns "" (workspace.git_out has a 5 s timeout), so the
  # branch is unknown and the advisory that needed it is never produced. What triggers that under load is unproven: the
  # repro does not reproduce it. Retry only a missing expected advisory, never a wrong/nonempty decision. The RETRY line
  # records the first try's rc, elapsed time and stderr so a real occurrence shows its cause.
  now_ms; t0=$NOW
  if [ -n "$envset" ]; then out=$(env "$envset" CLAUDE_PLUGIN_ROOT="$ROOT" python3 "$GUARD" <<<"$payload" 2>"$TMP/guard-stderr"); rc=$?
  else out=$(guard_command <<<"$payload" 2>"$TMP/guard-stderr"); rc=$?; fi
  now_ms; elapsed=$((NOW - t0))
  if [ -z "$out" ] && [ "$expected" != allow ]; then
    errtxt=$(tr '\r\n' '  ' < "$TMP/guard-stderr" 2>/dev/null)
    errtxt=${errtxt%"${errtxt##*[![:space:]]}"}   # tr turned the final newline into a space: trim trailing whitespace (all-whitespace becomes empty)
    errtxt=${errtxt:0:300}; errtxt=${errtxt%"${errtxt##*[![:space:]]}"}
    printf 'RETRY %s: empty guard output (first try rc=%s, elapsed=%sms, stderr=%s)\n' "$cmd" "$rc" "$elapsed" "${errtxt:-<empty>}"
    if [ -n "$envset" ]; then out=$(env "$envset" CLAUDE_PLUGIN_ROOT="$ROOT" python3 "$GUARD" <<<"$payload")
    else out=$(guard_command <<<"$payload"); fi
  fi
  got=$(jq -r 'if .hookSpecificOutput.permissionDecision then "DECISION" else ((.hookSpecificOutput.additionalContext // "") | (capture("^rpg-factory advisory [(](?<l>[a-z]+)[)]") // {l: "allow"}) | .l) end' <<<"${out:-{\}}" 2>/dev/null || echo "invalid-json")
  if [ "$got" = "$expected" ]; then pass=$((pass + 1))
  else fail=$((fail + 1)); printf 'FAIL expected=%s got=%s cwd=%s cmd=%q\n  out=%s\n' "$expected" "$got" "${cwd#$TMP/}" "$cmd" "$out"; fi
}
rcheck() { real_checks=$((real_checks + 1)); rcheck_cases=$((rcheck_cases + 1)); check "$@"; }   # this case on the real hook process

CTX="$ROOT/scripts/factory-context.sh"; RC="$ROOT/scripts/run-checks.py"
# Exercise the real case runner with deterministic empty-output stand-ins. Run in
# subshells so intentionally failing cases cannot alter the suite's counters.
retry_selftest() (
  local mode="$1" count_file="$TMP/retry-$1" calls=0
  pass=0; fail=0
  real_checks=1
  guard_command() {
    local n=0
    [ ! -f "$count_file" ] || read -r n < "$count_file"
    n=$((n + 1)); printf '%s\n' "$n" > "$count_file"
    if [ "$mode" = recovered ] && [ "$n" -eq 2 ]; then
      printf '%s\n' '{"hookSpecificOutput":{"additionalContext":"rpg-factory advisory (warn): stub"}}'
    else printf '%s\n' 'stub probe timed out' >&2; return 7; fi
  }
  if [ "$mode" = allowed ]; then check allow "$SERVER" 'retry-selftest'
  else check warn "$SERVER" 'retry-selftest'; fi
  read -r calls < "$count_file"
  printf 'RESULT calls=%s pass=%s fail=%s\n' "$calls" "$pass" "$fail"
)
if has_case retry-selftest; then
for mode in recovered empty allowed; do
  result=$(retry_selftest "$mode")
  case "$mode" in
    recovered) want='RESULT calls=2 pass=1 fail=0';;
    empty) want='RESULT calls=2 pass=0 fail=1';;
    allowed) want='RESULT calls=1 pass=1 fail=0';;
  esac
  if [[ "$result" == *"$want" ]] && {
    # the RETRY line keeps its literal prefix (tests/run-all.sh matches it) and now carries the first try's evidence
    [ "$mode" = allowed ] || [[ "$result" =~ 'RETRY retry-selftest: empty guard output (first try rc=7, elapsed='[0-9]+'ms, stderr=stub probe timed out)' ]]
  }; then pass=$((pass + 1))
  else fail=$((fail + 1)); printf 'FAIL retry self-test %s: %s\n' "$mode" "$result"; fi
done
# Cause of the empty output, reproduced deterministically with the real guard: workspace.git_out returns "" when git fails,
# is missing or exceeds its 5 s timeout (the same except branch), so `git commit` on develop loses its only advisory
# ("commit on protected branch") and the hook prints nothing at rc 0. No git on PATH stands in for the timeout without waiting.
# The trigger under load (a probe really exceeding 5 s) is not reproduced here: the RETRY line records elapsed for that.
nogit_payload=$(jq -cn --arg d "$SERVER" '{hook_event_name:"PreToolUse", tool_name:"Bash", tool_input:{command:"git commit -m x"}, cwd:$d, session_id:"guardtest"}')
mkdir -p "$TMP/nogit-bin"
nogit_py=$(command -v python3)
with_git=$(guard_command <<<"$nogit_payload" 2>/dev/null)
nogit_out=$(env PATH="$TMP/nogit-bin" CLAUDE_PLUGIN_ROOT="$ROOT" "$nogit_py" -B "$GUARD" <<<"$nogit_payload" 2>/dev/null); nogit_rc=$?
if [[ "$with_git" == *'commit on protected branch'* ]] && [ -z "$nogit_out" ] && [ "$nogit_rc" -eq 0 ]; then pass=$((pass + 1))
else fail=$((fail + 1)); printf 'FAIL empty-output cause repro: with git=%s; without git rc=%s out=%s\n' "${with_git:0:120}" "$nogit_rc" "$nogit_out"; fi
fi

if has_case skill-read; then
# ---- a registered skill read as a file instead of loaded with the Skill tool: warn (dogfood found sessions doing it)
check warn  "$SERVER" "cat $ROOT/skills/game-design/SKILL.md"
check warn  "$SERVER" 'cd /tmp && sed -n 1,80p skills/ui-ux/SKILL.md; ls'
check warn  "$SERVER" 'Get-Content C:\plugins\rpg-factory\skills\vfx\SKILL.md' "" PowerShell
check allow "$SERVER" 'git add skills/ui-ux/SKILL.md'        # editing the plugin is not following a skill
check allow "$SERVER" 'grep -n Tools skills/vfx/SKILL.md'      # searching is not loading
check allow "$SERVER" 'cat skills/nosuch/SKILL.md'             # not a registered skill
check allow "$SERVER" 'echo "see skills/art-2d/SKILL.md"'      # quoted text is data

fi
if has_case process-kill; then
# ---- host-wide process termination advisories (regressions; never execute these commands)
check high "$SERVER" 'taskkill //F //IM powershell.exe >/dev/null 2>&1'
check high "$SERVER" 'taskkill //F //IM dotnet.exe'
check high "$SERVER" 'TASKKILL /T /im powershell.exe'
check high "$SERVER" 'taskkill /IM powershell.exe /F'
check high "$SERVER" 'Stop-Process -Name dotnet -Force' "" PowerShell
check high "$SERVER" 'Stop-Process -ProcessName powershell' "" PowerShell
check high "$SERVER" 'Get-Process dotnet | Stop-Process -Force' "" PowerShell
check high "$SERVER" 'Get-Process dotnet | % Kill' "" PowerShell
check high "$SERVER" 'Get-Process dotnet | ForEach-Object Kill' "" PowerShell
check high "$SERVER" 'Get-Process dotnet | ForEach-Object -MemberName Kill' "" PowerShell
check high "$SERVER" '(Get-Process dotnet).Kill()' "" PowerShell
check high "$SERVER" 'Get-CimInstance Win32_Process | Where-Object {$_.Name -eq "dotnet.exe"} | ForEach-Object {$_.Terminate()}' "" PowerShell
check high "$SERVER" 'Get-WmiObject Win32_Process -Filter "Name=dotnet.exe" | Invoke-CimMethod -MethodName Terminate' "" PowerShell
check high "$SERVER" 'Get-CimInstance Win32_Process -Filter "Name=dotnet.exe" | Where-Object {$_.CommandLine -like "*--filter*"} | % { Stop-Process -Id $_.ProcessId -Force }' "" PowerShell
check high "$SERVER" 'powershell -NoProfile -Command "Get-CimInstance Win32_Process -Filter \"Name='dotnet.exe'\" | Where-Object { $_.CommandLine -like '*--filter*' } | % { Stop-Process -Id $_.ProcessId -Force }"'
check high "$SERVER" 'pkill -f dotnet'
check high "$SERVER" 'pkill.exe dotnet'
check high "$SERVER" 'killall powershell'
check high "$SERVER" 'busybox killall dotnet'
check high "$SERVER" 'busybox pkill -f run.sh'
check high "$SERVER" 'killall5 -9'
check high "$SERVER" 'fuser -k 8080/tcp'
check high "$SERVER" 'kill $(lsof -t -i:8080)'
check high "$SERVER" 'kill -9 $(lsof -ti:8080)'
check high "$SERVER" 'kill $(pgrep run.sh)'
check high "$SERVER" 'kill $(pgrep -f dotnet)'
check high "$SERVER" 'pgrep -f dotnet | xargs kill'
check high "$SERVER" 'wmic process where "name like dotnet" delete'
check high "$SERVER" 'wmic process where "name like dotnet" call terminate'
check high "$SERVER" 'bash -c "taskkill //F //IM dotnet.exe"'
check high "$SERVER" 'cmd //c "taskkill /F /IM dotnet.exe"'
check high "$SERVER" 'cmd.exe //k "taskkill /F /IM dotnet.exe"'
check high "$SERVER" 'powershell -NoProfile -Command "Stop-Process -Name dotnet -Force"' "" PowerShell
check high "$SERVER" "bash <<'KILL_EOF'
taskkill /F /IM dotnet.exe
KILL_EOF"
kill_reason_has() { # command tool: the advisory names the rule and the PID-only remedy
  local r; r=$(jq -cn --arg c "$1" --arg d "$SERVER" --arg t "${2:-Bash}" '{hook_event_name:"PreToolUse",tool_name:$t,tool_input:{command:$c},cwd:$d,session_id:"guardtest"}' \
    | CLAUDE_PLUGIN_ROOT="$ROOT" python3 "$GUARD" | jq -r '.hookSpecificOutput.additionalContext // ""')
  case "$r" in *"kill-by-pattern"*"stop only the PID you started"*) pass=$((pass + 1));; *) fail=$((fail + 1)); echo "FAIL kill-by-pattern advisory missing for '$1': $r";; esac
}
kill_reason_has 'taskkill /IM x.exe'
kill_reason_has 'taskkill //IM x.exe'
kill_reason_has 'taskkill -IM x.exe'
kill_reason_has 'pkill dotnet'
kill_reason_has 'pkill -f run.sh'
kill_reason_has 'killall dotnet'
kill_reason_has 'Stop-Process -Name dotnet' PowerShell
kill_reason_has 'Get-Process dotnet | Stop-Process' PowerShell
check allow "$SERVER" 'taskkill /PID 1234'
check allow "$SERVER" 'taskkill //PID 1234'
check allow "$SERVER" 'taskkill //F //PID 1234'
check allow "$SERVER" 'kill -9 1234'
check allow "$SERVER" 'taskkill /T /PID 1234 /F'
check allow "$SERVER" 'Stop-Process -Id 1234' "" PowerShell
check allow "$SERVER" 'kill 1234'
check allow "$SERVER" 'kill $!'
check allow "$SERVER" 'kill %1'
check allow "$SERVER" './run.sh & pid=$!; pgrep -f run.sh; kill $pid'
check allow "$SERVER" './run.sh & pid=$!; pgrep -f run.sh; kill -9 $pid'
check allow "$SERVER" './run.sh & pid=$!; pgrep -f run.sh; kill -TERM $pid'
check allow "$SERVER" './run.sh & pid=$!; pgrep -f run.sh; kill -s TERM $pid'
check allow "$SERVER" './run.sh & pid=$!; pgrep -f run.sh; kill -n 9 $pid'
check allow "$SERVER" './run.sh & PID=$!; pgrep -f run.sh; kill ${PID}'
check allow "$SERVER" '$p = Start-Process dotnet -PassThru; Get-Process dotnet; Stop-Process -Id $p.Id' "" PowerShell
check allow "$SERVER" '$p = Start-Process dotnet -PassThru; Get-Process dotnet; Stop-Process -Id $p.Id -Force -PassThru -Confirm:$false -WhatIf' "" PowerShell
check allow "$SERVER" '$p = Start-Process dotnet -PassThru; Get-Process dotnet; $p | Stop-Process' "" PowerShell
check high "$SERVER" './run.sh & pid=$!; kill $(pgrep -f run.sh)'
check high "$SERVER" './run.sh & pid=$!; for pid in $(pgrep x); do kill $pid; done'
check high "$SERVER" './run.sh & pid=$!; pgrep x | while read pid; do kill $pid; done'
check high "$SERVER" './run.sh & pid=$!; select pid in $(pgrep x); do kill $pid; done'
check high "$SERVER" './run.sh & PID=$!; pgrep x; kill $pid'
check high "$SERVER" '$p = Start-Process x -PassThru; foreach ($p in Get-Process dotnet) { Stop-Process -Id $p.Id }' "" PowerShell
check high "$SERVER" '$p = Start-Process dotnet -PassThru; Get-Process dotnet | Stop-Process' "" PowerShell
# #158: a declaration builtin rebinding the PID variable to a non-own value voids the own-PID exemption
check high "$SERVER" './run.sh & pid=$!; export pid=$(pgrep -f dotnet); kill $pid'
check high "$SERVER" './run.sh & pid=$!; declare pid=$(pgrep -f dotnet); kill $pid'
check high "$SERVER" './run.sh & pid=$!; declare -x pid=$(pgrep -f dotnet); kill $pid'
check high "$SERVER" './run.sh & pid=$!; local pid=$(pgrep -f dotnet); kill $pid'
check high "$SERVER" './run.sh & pid=$!; typeset pid=$(pgrep -f dotnet); kill $pid'
check high "$SERVER" './run.sh & pid=$!; readonly pid=$(pgrep -f dotnet); kill $pid'
# Documented limitation: a rebinding inside a nested `bash -c` (pid=$!; bash -c "pid=...; kill \$pid") is not seen.
check allow "$SERVER" './run.sh & pid=$!; pgrep -f run.sh; kill -- $pid'
check allow "$SERVER" './run.sh & export pid=$!; pgrep -f run.sh; kill $pid'
check high "$SERVER" 'Get-Process dotnet | foreach Kill' "" PowerShell
check high "$SERVER" 'Get-Process dotnet | foreach -MemberName Kill' "" PowerShell
check allow "$SERVER" '$p = Start-Process dotnet -PassThru; Get-Process dotnet; $p.Kill()' "" PowerShell

# a query that selects processes by name/pattern + any terminator, whatever the separators (RV-B9 MAJOR-1)
check high "$SERVER" 'taskkill //F //PID $(powershell -NoProfile -Command "Get-CimInstance Win32_Process -Filter \"Name='"'"'bash.exe'"'"'\" | Where-Object { $_.CommandLine -like '"'"'*run.sh*'"'"' } | % { $_.ProcessId }") //T'
check high "$SERVER" 'for p in $(powershell -NoProfile -Command "(Get-CimInstance Win32_Process | Where-Object { $_.CommandLine -like '"'"'*run.sh*'"'"' }).ProcessId"); do taskkill //F //PID $p; done'
check high "$SERVER" 'Get-CimInstance Win32_Process | Where-Object { $_.CommandLine -like "*vstest*" } | ForEach-Object { taskkill /F /PID $_.ProcessId }' "" PowerShell
check high "$SERVER" '$ps = Get-CimInstance Win32_Process -Filter "Name='"'"'dotnet.exe'"'"'"; $ps | % { Stop-Process -Id $_.ProcessId -Force }' "" PowerShell
check high "$SERVER" 'foreach ($p in Get-CimInstance Win32_Process -Filter "Name='"'"'dotnet.exe'"'"'") { Stop-Process -Id $p.ProcessId -Force }' "" PowerShell
check high "$SERVER" 'Get-Process -Name dotnet | % { Stop-Process -Id $_.Id }' "" PowerShell
check high "$SERVER" 'Get-Process dotnet | ForEach-Object { $_.Kill() }' "" PowerShell
check high "$SERVER" '(Get-Process dotnet).Kill()' "" PowerShell
check high "$SERVER" 'Stop-Process -InputObject (Get-Process dotnet)' "" PowerShell
check high "$SERVER" 'gps dotnet | spps' "" PowerShell
check high "$SERVER" 'ps dotnet | kill' "" PowerShell
check high "$SERVER" 'gcim Win32_Process | Invoke-CimMethod -MethodName Terminate' "" PowerShell
check high "$SERVER" 'Invoke-CimMethod -Query "SELECT * FROM Win32_Process WHERE Name='"'"'dotnet.exe'"'"'" -MethodName Terminate' "" PowerShell
check high "$SERVER" 'kill -9 $(pgrep -f run.sh)'
check high "$SERVER" 'kill $(pidof dotnet)'
check high "$SERVER" 'kill `pgrep dotnet`'
check high "$SERVER" 'kill "$(pgrep dotnet)"'
check high "$SERVER" 'pgrep dotnet | while read p; do kill $p; done'
check high "$SERVER" "ps aux | grep run.sh | awk '{print \$2}' | xargs kill"
check high "$SERVER" "kill -9 \$(ps aux | grep '[r]un.sh' | awk '{print \$2}')"
check high "$SERVER" 'tasklist /FI "IMAGENAME eq dotnet.exe" | awk "{print \$2}" | xargs taskkill //F //PID'
check high "$SERVER" 'taskkill /F /FI "IMAGENAME eq dotnet.exe"'
check high "$SERVER" 'taskkill /FI "WINDOWTITLE eq build*" /F'
check high "$SERVER" 'taskkill -F -IM dotnet.exe'
check high "$SERVER" 'taskkill /IM:dotnet.exe'
check high "$SERVER" 'Stop-Process -N dotnet' "" PowerShell
check high "$SERVER" 'spps -Name dotnet' "" PowerShell
check high "$SERVER" 'kill -Name dotnet' "" PowerShell
check high "$SERVER" "Start-Process taskkill -ArgumentList '/F','/IM','dotnet.exe'" "" PowerShell
check high "$SERVER" 'exec /usr/bin/pkill dotnet'  # `exec`: git-bash must not rewrite the leading path
check high "$SERVER" 'pwsh -c "Get-Process dotnet | Stop-Process"'
check high "$SERVER" 'powershell.exe -NoProfile -Command "& {Stop-Process -Name dotnet}"'
check high "$SERVER" 'wsl -e pkill dotnet'
check high "$SERVER" 'wsl.exe --exec killall dotnet'
check high "$SERVER" 'kill -9 -1'
check high "$SERVER" 'wmic process dotnet.exe delete'
check high "$SERVER" 'wmic /node:localhost process where "name='"'"'dotnet.exe'"'"'" delete'
# host safety, not repo policy: the same advisory outside the workspace and without RPG_FACTORY_WORKSPACE
check high "$TMP" 'taskkill //F //IM dotnet.exe'
check high "$TMP" 'pkill -f dotnet'
check high "$TMP" 'kill -9 $(pgrep -f run.sh)'
# scoped kills and look-alikes stay quiet
check allow "$TMP" 'taskkill /F /PID 1234 /T'
check allow "$TMP" 'taskkill //F //PID $pid //T'
check allow "$TMP" 'kill -0 $pid'
check allow "$TMP" 'kill -9 1234'
check allow "$TMP" 'kill -1 1234'
check allow "$TMP" 'kill -n 9 1234'
check allow "$TMP" 'docker kill rpg-gameserver-1'
check allow "$TMP" 'tmux kill-server'
check allow "$TMP" 'pgrep dotnet'
check allow "$TMP" 'ps aux'
check allow "$TMP" 'Get-Process -Id 1234 | Stop-Process' "" PowerShell
check allow "$TMP" '$p | Stop-Process' "" PowerShell
check allow "$TMP" 'wmic process where processid=1234 delete'
check allow "$SERVER" "grep -E 'foo|pkill' file"
check allow "$SERVER" 'rg "taskkill|pkill|killall" scripts/'
check allow "$SERVER" "grep -rnE 'Stop-Process|taskkill /IM' ."
check allow "$SERVER" 'echo "step 1; pkill is forbidden"'
check allow "$SERVER" 'echo "do not run taskkill /F /IM dotnet.exe"'
check allow "$SERVER" 'echo "busybox killall and fuser -k"'
check allow "$SERVER" "grep -n 'ForEach-Object -MemberName Kill' f"
# #158: a quoted heredoc (<<'EOF', <<"EOF") is never expanded, so kill commands named in its body are data
hd_body='Never run `busybox killall|pkill` or `fuser -k` on the host.'
check allow "$SERVER" "cat > body.md <<'EOF'
$hd_body
EOF"
check allow "$SERVER" "cat <<'EOF' > body.md
$hd_body
EOF"
check allow "$SERVER" "cat > body.md <<\"EOF\"
$hd_body
EOF"
check allow "$SERVER" "tee body.md <<'EOF'
$hd_body
EOF"
check allow "$TMP" "gh pr create --title t --body-file - <<'EOF'
$hd_body
EOF"   # in \$TMP: gh pr create has its own human-gate advisory inside the workspace
# a heredoc fed to a shell is commands; an unquoted heredoc body expands \$(...) and backticks
check high "$SERVER" "cat <<'EOF' | sh
pkill -f dotnet
EOF"
check high "$SERVER" "bash <<'EOF'
pkill x
EOF"
check high "$SERVER" "cat > f <<EOF
\$(pgrep -f dotnet | xargs kill)
EOF"
check high "$SERVER" "cat > f <<EOF
pids: \`pgrep -f dotnet | xargs kill\`
EOF"
check allow "$FEATURE" 'git commit -m "fix: flag pkill.exe and killall5"'
check allow "$TMP" 'git commit -m "fix(guard): flag a; killall"'
check allow "$TMP" "jq -r '.a | killall' f"
check allow "$TMP" "python scripts/x.py --pattern 'a|killall'"
check allow "$TMP" 'git commit -m "docs: warn on
taskkill /IM and
pkill usage"'
check allow "$TMP" 'gh pr create --title x --body "Flags taskkill /IM.
pkill and killall too."'
check allow "$TMP" "git commit -F - <<'MSG_EOF'
fix: note
pkill dotnet
taskkill /IM x
MSG_EOF"

# Linked Orca worktrees outside the workspace inherit the main checkout's guard scope.
check high "$LINKED" 'taskkill //F //IM dotnet.exe'
check allow "$LINKED" 'taskkill /T /PID 1234 /F'

fi
if has_case policy; then
# read-only commands pass through
rcheck allow "$SERVER" "git status"
check allow "$SERVER" "git diff --stat"
check allow "$SERVER" "git log --oneline -5"
check allow "$SERVER" "git stash list"
check allow "$SERVER" "git tag -l"
check allow "$SERVER" "git tag --sort=-v:refname"           # listing with sort/format options is a read
check allow "$SERVER" "git tag --format='%(refname)' --sort=-creatordate -n1"
check high "$SERVER" "git tag --sort=-v:refname v9.9.9"     # a name after listing options still creates
check high "$SERVER" "git tag --sort -v:refname"            # separated value form is ambiguous: not a listing
check allow "$SERVER" "git add backend/gateway/main.go"
check allow "$SERVER" "git restore --staged backend/gateway/main.go"
check allow "$SERVER" 'echo "git reset --hard"'
# destructive
rcheck warn "$SERVER" "git reset --hard HEAD~1"
check warn "$SERVER" "git clean -fd"
check warn "$SERVER" "git checkout -- ."
check warn "$SERVER" "git restore backend/gateway/main.go"
check warn "$SERVER" "git stash"
check warn "$SERVER" "git stash drop"
check warn "$SERVER" "git branch -D feat/old"
rcheck warn "$SERVER" "git push --force origin feat/x"
check warn "$SERVER" "git push origin feat/x"
check warn "$SERVER" "git rebase develop"
# staging everything
check warn "$SERVER" "git add -A"
check warn "$SERVER" "git add ."
check warn "$SERVER" "git commit -am wip"
# protected branches
check warn "$SERVER" "git commit -m 'fix(gateway): x'"
rcheck warn "$WS" "git -C rpg-mmo-server commit -m x"
check warn "$WS" "cd IndieRPGMMOAdventure && git commit -m x"
check allow "$SERVER" "git checkout -b feat/gateway/y && git commit -m 'feat(gateway): y'"
check allow "$FEATURE" "git commit -m 'feat(gateway): x'"
check warn "$FEATURE" "git commit --amend --no-edit"
# tags + submodules
rcheck high "$SERVER" "git tag sgl-v0.7.0"
check high "$SERVER" "git tag -a v1.2.3 -m release"
rcheck high "$SERVER" "git tag -d v0.1.0"
rcheck high "$SERVER" "git push origin --tags"
check high "$SERVER" "git push origin v1.2.3"
check high "$SERVER" "git push origin refs/tags/core-baseline-v2"
check high "$SERVER" "git status && git tag v9.9.9"
check warn "$CLIENT" "git submodule update --init --recursive"
# registry human gates (ask) inside the workspace
check warn "$SERVER" "kubectl apply -f backend/deploy/k8s/app/50-fleet-map.yaml"
check warn "$SERVER" "helm upgrade x y"
check warn "$SERVER" "ssh deploy@vps.example"
check warn "$SERVER" "gh workflow run cd.yml --ref develop"
check warn "$SERVER" "gh pr create --fill"
check warn "$WS" "./toggle-packages.sh dev"
check warn "$SERVER" "cat backend/deploy/kubeconfig.local"
check warn "$SERVER" "make flow-up"
check warn "$CLIENT" "bash Tools/run-clients.sh 4"
check allow "$SERVER" "make flow-check"
check allow "$SERVER" "gh pr view 12"
check allow "$SERVER" "echo kubectl is gated"
check allow "$OUT" "kubectl get pods"
check warn "$SERVER" "sudo kubectl get pods -n rpg"
check warn "$SERVER" "KUBECONFIG=x kubectl apply -f a.yaml"
check warn "$SERVER" "bash backend/deploy/k8s/verify/verify.sh --target k8s-dev"
check warn "$SERVER" "bash backend/deploy/db/backup.sh"
check warn "$SERVER" "JWT_SECRET=x ./scripts/bench.sh 50 60s cluster out"
check warn "$CLIENT" "Unity.exe -batchmode -executeMethod PlayerBuilder.Build"
check warn "$CLIENT" "Unity.exe -batchmode -executeMethod PlayClientBuilder.Build"      # _SampleBuild entries (client.buildscripts)
check warn "$CLIENT" "Unity.exe -batchmode -executeMethod SampleBuilder.Build"
check warn "$CLIENT" "Unity.exe -batchmode -projectPath . -runTests -testPlatform EditMode -testResults r.xml"
check allow "$CLIENT" "grep -rn runTests unity-build-workflows/.github/workflows"       # mentioning the flag is not a run
# vfx-style-kind reworded unity-batch / unity-asset-edit (the UnityVFX Sandbox~ exemption is policy text, not a regex):
# unity-batch keeps its exact regex, unity-asset-edit stays without one, and the advisories fire as before
check warn "$CLIENT" "Unity.exe -batchmode -executeMethod SampleImporter.Import"
check warn "$CLIENT" "Unity.exe -batchmode -executeMethod StrippingProbeBuilder.Run"
check warn "$CLIENT" "Unity.exe -batchmode -executeMethod AddressableBuilder.Build"
check warn "$CLIENT" "Unity.exe -batchmode -quit -runTests -testPlatform PlayMode"
check allow "$CLIENT" "Unity.exe -batchmode -quit -executeMethod Cuvara.VFX.Editor.VfxCli.Run"   # not a gated method
jq -e --arg re '-executeMethod\s+(PlayerBuilder|PlayClientBuilder|SampleBuilder|SampleImporter|StrippingProbeBuilder|AddressableBuilder)\.|(^|\s)-runTests\b' \
  '[.human_gates[] | select(.id == "unity-batch") | .match == $re and (.rule | test("Sandbox~"))] == [true]
   and [.human_gates[] | select(.id == "unity-asset-edit") | .match == null and (.rule | test("Sandbox~"))] == [true]' \
  "$ROOT/registry.json" >/dev/null \
  && pass=$((pass + 1)) || { fail=$((fail + 1)); echo "FAIL unity-batch/unity-asset-edit: regex changed or Sandbox~ exemption missing"; }
check warn "$SERVER" "psql -c 'DELETE FROM schema_migrations'"
check allow "$SERVER" "cat backend/deploy/.env.example"
# 1.0.2: a read_only_exempt gate never asks for read-only inspection of the gated script; running it still asks
check allow "$CLIENT" "sed -n 300,340p $CLIENT/Tools/verify-multiclient.sh"
check allow "$CLIENT" "sed -n '1,\$p' Tools/run-clients.sh"
check allow "$CLIENT" "sed -n -e 10q Tools/run-clients.sh"
check allow "$CLIENT" "cat Tools/run-clients.sh | grep -n Unity"
check allow "$CLIENT" "grep -n 'players' Tools/verify-multiclient.sh"
check allow "$CLIENT" "head -40 Tools/verify-multiclient.sh && wc -l Tools/run-clients.sh"
check allow "$SERVER" "cat backend/deploy/db/backup.sh"
check allow "$SERVER" "sed -n 1,30p scripts/bench.sh"
check allow "$WS" "cat toggle-packages.sh"
check allow "$SERVER" "git log --oneline -5 -- backend/deploy/k8s/verify/verify.sh"
check warn   "$CLIENT" "bash Tools/verify-multiclient.sh"
check warn   "$CLIENT" "./Tools/run-clients.sh 2"
check warn   "$CLIENT" "sed -n 1,5p Tools/run-clients.sh; bash Tools/run-clients.sh 2"   # inspect, then run
check warn   "$CLIENT" "cat Tools/run-clients.sh | bash"                                  # piped into a shell
check warn   "$CLIENT" "sed -n 1,5p Tools/run-clients.sh | sh"
check warn   "$CLIENT" "sed -i s/4/8/ Tools/run-clients.sh"                               # edits the script
check warn   "$CLIENT" "sed -n '1e bash Tools/run-clients.sh' x.txt"                      # sed e runs a command
check warn   "$CLIENT" "sed -n 1w/tmp/x Tools/run-clients.sh"                             # sed w writes a file
check warn   "$CLIENT" "sed -f prog.sed Tools/run-clients.sh"                             # script file: unknown
check warn   "$CLIENT" "sed -n 1,5p Tools/run-clients.sh > copy.sh"                       # redirect: a write
check warn   "$CLIENT" "find Tools -name run-clients.sh -exec {} \\;"
check warn   "$CLIENT" "xargs -a list.txt Tools/run-clients.sh"
check warn   "$SERVER" "sed -n 1,5p backend/deploy/kubeconfig.local"                      # secrets is not exempt
check warn   "$SERVER" "head -3 backend/deploy/.env"
# every gate with a match: exempt from read-only inspection except secrets (reading is what it guards)
jq -e '[.human_gates[] | select(.match != null and .id != "secrets") | .read_only_exempt == true] | all' "$ROOT/registry.json" >/dev/null \
  && jq -e '.human_gates[] | select(.id == "secrets") | (.read_only_exempt // false) == false' "$ROOT/registry.json" >/dev/null \
  && pass=$((pass + 1)) || { fail=$((fail + 1)); echo "FAIL read_only_exempt: every matching gate except secrets"; }
# quoted / heredoc content is data, not commands
check allow "$FEATURE" "git commit -m \"\$(cat <<'EOF'
docs: explain why git reset --hard is guarded
EOF
)\""
check allow "$FEATURE" "git commit -F - <<'EOF'
chore: mention git push --force in docs
EOF"
check allow "$FEATURE" "git commit -m 'docs: explain that agents never git tag'"
# chained commands: one dangerous segment is enough
check warn "$SERVER" "git status && git clean -fdx"
# outside the workspace and opt-out
check allow "$OUT" "git reset --hard"
check allow "$SERVER" "git reset --hard" "RPG_FACTORY_GUARD=off"
# a broken registry regex must not disable git protection (fail-open regression)
BROKEN="$TMP/broken-plugin"; mkdir -p "$BROKEN/scripts"
jq '.human_gates[1].match = "(("' "$ROOT/registry.json" > "$BROKEN/registry.json"
payload=$(jq -cn --arg d "$SERVER" '{tool_name:"Bash", tool_input:{command:"git reset --hard"}, cwd:$d}')
got=$(CLAUDE_PLUGIN_ROOT="$BROKEN" python3 "$GUARD" <<<"$payload" | jq -r 'if .hookSpecificOutput.permissionDecision then "DECISION" else ((.hookSpecificOutput.additionalContext // "") | (capture("^rpg-factory advisory [(](?<l>[a-z]+)[)]") // {l: "allow"}) | .l) end')
if [ "$got" = "warn" ]; then pass=$((pass + 1)); else fail=$((fail + 1)); echo "FAIL broken regex disabled git protection (got $got)"; fi
fi
if has_case wrappers; then
# ---- v2: wrappers and nested shells (were ALLOW in the v0.2 audit)
check warn "$SERVER" 'bash -c "git reset --hard"'
check warn "$SERVER" "sh -c 'git push --force'"
check warn "$SERVER" 'bash -lc "cd backend && git clean -fdx"'
check allow "$SERVER" 'bash -lc "cd /tmp && git clean -fdx"'
check warn "$SERVER" 'eval "git reset --hard"'
check warn "$SERVER" "env git reset --hard"
check warn "$SERVER" "env -u X GIT_TRACE=1 git reset --hard"
check warn "$SERVER" "command git reset --hard"
check warn "$SERVER" "sudo git reset --hard"
check warn "$SERVER" "sudo -u root git clean -f"
check warn "$SERVER" "timeout 5 git push origin feat/x"
check warn "$SERVER" "timeout -s KILL 30 git stash"
check warn "$SERVER" "nohup git push &"
check warn "$SERVER" "nice -n 10 git gc --prune=now"
check warn "$SERVER" "xargs git reset --hard < /dev/null"
check high "$SERVER" "echo v9 | xargs git tag"              # xargs appends the tag name (found by installed-safety)
check high "$SERVER" "echo v9 | xargs -n1 git tag"
check high "$SERVER" "printf a | xargs -I{} git tag {}"
check warn "$SERVER" "echo develop | xargs git push origin"
check allow "$SERVER" "xargs git tag -l < /dev/null"
check allow "$SERVER" "echo f | xargs git log --oneline"
check warn "$SERVER" 'find . -name x -exec git checkout -- {} \;'
check warn "$SERVER" "cmd.exe /c git reset --hard"
check warn "$SERVER" 'cmd //c "git push --force origin main"'
check warn "$SERVER" 'powershell.exe -c "git reset --hard"'
check warn "$SERVER" "powershell.exe -EncodedCommand ZwBpAHQA"
check warn "$SERVER" 'G=git; $G reset --hard'
check warn "$SERVER" '$(which git) reset --hard'
check warn "$SERVER" '`which git` push'
check warn "$SERVER" 'git -c alias.nuke="reset --hard" nuke'
check warn "$SERVER" 'python3 -c "import os; os.system(\"git reset --hard\")"'
check warn "$SERVER" 'node -e "require(\"child_process\").execSync(\"git push\")"'
rcheck high "$SERVER" 'bash -c "git tag v1.0.0"'
check high "$SERVER" 'env GIT_DIR=.git git push origin --tags'
check high "$SERVER" "sudo git tag sgl-v9.9.9"
fi
if has_case commit-ops; then
# ---- v2: commit-creating / ref-destroying operations
check warn "$SERVER" "git merge feat/x"
check warn "$SERVER" "git merge --no-ff feat/x"
check warn "$SERVER" "git cherry-pick abc123"
check warn "$SERVER" "git revert HEAD"
check warn "$SERVER" "git am patch.mbox"
check warn "$SERVER" "git pull --rebase"
check warn "$SERVER" "git reset HEAD~3"
# #155: a path-only reset updates the index and never moves the protected branch; a revision reset does
mkdir -p "$SERVER/docs/plans" && touch "$SERVER/docs/plans/x.json"
check allow "$SERVER" "git reset -q docs/plans/x.json"
check allow "$SERVER" "git reset docs/plans/x.json"
check allow "$SERVER" "git reset -- docs/plans/x.json other.txt"
check allow "$SERVER" "git reset HEAD -- docs/plans/x.json"      # HEAD as the rev of a path reset moves nothing
check allow "$SERVER" "git reset -p docs/plans/x.json"
check allow "$SERVER" "git reset -q"
check allow "$SERVER" "git reset -q docs/plans/x.json" "" PowerShell
check warn "$SERVER" "git reset HEAD~1"
check warn "$SERVER" "git reset origin/main"
check warn "$SERVER" "git reset --soft HEAD~2"
check warn "$SERVER" "git reset --mixed abc1234"
check warn "$SERVER" "git reset @{u}"
check warn "$SERVER" "git reset --hard origin/main"
check warn "$SERVER" "git checkout -B develop origin/develop"
check warn "$SERVER" "git switch -C develop origin/develop"
check warn "$SERVER" "git branch -f develop HEAD~2"
check warn "$SERVER" "git update-ref -d refs/heads/x"
check high "$SERVER" "git update-ref refs/tags/v9 HEAD"
check warn "$SERVER" "git gc --prune=now"
check warn "$SERVER" "git reflog expire --expire=now --all"
check warn "$SERVER" "git prune"
rcheck high "$SERVER" "git push origin HEAD:refs/tags/v2.0.0"
check high "$SERVER" "git push --mirror origin"
check allow "$FEATURE" "git merge develop"
check allow "$FEATURE" "git cherry-pick abc123"
check warn "$SERVER" "git pull"                                # may merge into protected develop (v0.4)
check allow "$SERVER" "git pull --ff-only"
check allow "$SERVER" "git merge --ff-only origin/develop"          # a fast-forward creates no commit
check warn "$SERVER" "git merge origin/develop"
check allow "$SERVER" "git pull --rebase=false --ff-only"           # --rebase=false|no is not a rebase
check allow "$SERVER" "git pull --rebase=OFF --ff-only"           # --rebase=OFF|no is not a rebase
check allow "$SERVER" "git pull --rebase=no --ff-only"
check warn "$SERVER" "git pull --rebase=false"                      # still may merge
check warn "$SERVER" "git pull --rebase=merges"
check allow "$FEATURE" "git pull"
check allow "$SERVER" "git merge --abort"
check allow "$SERVER" "git fetch --prune"
fi
if has_case gh-api; then
# ---- v2: gh API / releases
rcheck high "$SERVER" "gh api -X POST repos/Cuvara/x/git/refs -f ref=refs/tags/v9 -f sha=abc"
rcheck high "$SERVER" "gh api repos/Cuvara/x/git/tags -f tag=v9"
rcheck high "$SERVER" "gh release create v1.0.0"
check high "$SERVER" "gh api -X POST repos/Cuvara/x/releases -f tag_name=v1"
check warn "$SERVER" "gh api -X POST repos/Cuvara/x/git/refs -f ref=refs/heads/x -f sha=abc"
check allow "$SERVER" "gh api repos/Cuvara/x/git/refs/tags"
check allow "$SERVER" "gh release list"
fi
if has_case v2-misc; then
# ---- v2: read-only wrapped commands stay allowed (no false positives)
check allow "$SERVER" 'bash -c "git status"'
check allow "$SERVER" "env git log --oneline -3"
check allow "$SERVER" "timeout 5 git fetch origin"
check allow "$SERVER" "find . -name '*.cs' -type f"
check allow "$SERVER" "sudo ls /root"
check allow "$SERVER" 'python3 -c "print(1)"'
check allow "$SERVER" 'echo $HOME && ls'
# ---- v2: PowerShell tool
rcheck high "$SERVER" "git tag v1.2.3" "" PowerShell
rcheck warn "$SERVER" "git reset --hard; Get-ChildItem" "" PowerShell
check warn "$SERVER" "& 'git.exe' push --force" "" PowerShell
check warn "$SERVER" "Set-Location ..\\IndieRPGMMOAdventure; git commit -m x" "" PowerShell
check warn "$SERVER" "git merge feat/x" "" PowerShell
check allow "$SERVER" "git status; git log -1" "" PowerShell
check warn "$SERVER" "kubectl apply -f x.yaml" "" PowerShell
# ---- v2: repo git aliases are expanded
git -C "$SERVER" config alias.wipe "reset --hard"
git -C "$SERVER" config alias.shwipe '!git reset --hard'
check warn "$SERVER" "git wipe"
check warn "$SERVER" "git shwipe"
fi
if has_case worktrees; then
# ---- v2: worktree of a protected repo keeps protected-branch rules via the main checkout
git -C "$SERVER" worktree add -q "$TMP/ws/srv-wt" -b feat/server/wt 2>/dev/null
check allow "$TMP/ws/srv-wt" "git commit -m 'feat(server): x'"
git -C "$TMP/ws/srv-wt" switch -q -c release-9 2>/dev/null
check warn "$TMP/ws/srv-wt" "git commit -m x"
# ---- linked worktrees OUTSIDE the workspace root (Orca worktrees, sibling dirs) are classified as their main
# checkout when it lies in the workspace (registry repo or not); a main checkout outside it stays silent
OWT="$TMP/orca/server-wt"; OPW="$TMP/orca/server-release"; OFW="$TMP/orca/rpgf-wt"; OXW="$TMP/orca/other-wt"
git -C "$SERVER" worktree add -q "$OWT" -b feat/server/outside 2>/dev/null
git -C "$SERVER" worktree add -q "$OPW" -b release-7 2>/dev/null
git -C "$WS" init -q -b main rpg-factory && git -C "$WS/rpg-factory" -c user.email=t@t -c user.name=t commit -q --allow-empty -m init
git -C "$WS/rpg-factory" worktree add -q "$OFW" -b feat/core/outside 2>/dev/null
git -C "$OUT" worktree add -q "$OXW" -b feat/other 2>/dev/null
check allow "$OWT" "git commit -m 'feat(server): x'"
check allow "$OWT" "git status"
check high "$OWT" "git tag -a v9.9.9 -m x"
check high "$OWT" "git push origin --tags"
check warn "$OWT" "git push --force origin main"
check warn "$OWT" "git reset --hard HEAD~3"
check high "$SERVER" "git -C $OWT tag -a v9.9.9 -m x"            # from inside the workspace via -C
check high "$OUT" "git -C $OWT push origin --tags"                # from outside the workspace via -C
check warn "$OUT" "git -C $OWT push --force origin feat/server/outside"
check warn "$OPW" "git commit -m x"                               # protected branch in the outside worktree
check warn "$OPW" "git merge feat/x"
check high "$OFW" "git tag -a v9.9.9 -m x"                        # non-registry repo whose main checkout is in the workspace
check warn "$OFW" "git push --force origin main"
check allow "$OFW" "git commit -m 'feat(core): x'"
check allow "$OXW" "git tag -a v9.9.9 -m x"                       # main checkout outside the workspace: no opinion
check allow "$OXW" "git push --force origin main"
check allow "$SERVER" "git -C $OXW tag v9.9.9"
check allow "$TMP/orca/missing" "git tag v9.9.9"                  # not a repo / missing dir: no opinion
fi
if has_case latch; then
# ---- 1.0.1: the tripwire latch is gone - state files left by older versions (a session LATCH, open workspace
# events, a legacy single-file latch) never block anything
mkdir -p "$TMP/rpg-factory/guardtest" && echo "test violation" > "$TMP/rpg-factory/guardtest/LATCH"
python3 -B - "$TMP/state" "$TMP/ws" <<'PY'
import hashlib, json, os, sys
key = hashlib.sha1(os.path.abspath(sys.argv[2]).encode()).hexdigest()[:12]
os.makedirs(os.path.join(sys.argv[1], "latch", key), exist_ok=True)
for p in (os.path.join(sys.argv[1], "latch", key, "20261014T000000Z-abc123.json"), os.path.join(sys.argv[1], "latch", key + ".json")):
    json.dump({"workspace": sys.argv[2], "session": "other", "message": "[client] pre-existing user file changed"}, open(p, "w"))
PY
rcheck allow "$SERVER" "git fetch --tags"
check allow "$SERVER" "git fetch origin --tags --prune"
check allow "$SERVER" "touch newfile"
check allow "$FEATURE" "git commit -m 'feat(gateway): x'"
check allow "$SERVER" "git switch -c feat/server/after-latch"
check allow "$SERVER" "python3 build.py"
check allow "$SERVER" "git status"
check warn   "$SERVER" "git stash drop"                       # the unrelated git safety rules still apply
rcheck high  "$SERVER" "git push origin --tags"
rm -rf "$TMP/rpg-factory/guardtest/LATCH" "$TMP/state/latch"
# non-Bash payloads are ignored
out=$(jq -cn '{tool_name:"Read", tool_input:{file_path:"x"}, cwd:"/"}' | CLAUDE_PLUGIN_ROOT="$ROOT" python3 "$GUARD")
if [ -z "$out" ]; then pass=$((pass + 1)); else fail=$((fail + 1)); echo "FAIL non-Bash payload produced output: $out"; fi
# malformed stdin never breaks the session
out=$(echo 'not json' | CLAUDE_PLUGIN_ROOT="$ROOT" python3 "$GUARD"; echo "exit=$?")
if [ "$out" = "exit=0" ]; then pass=$((pass + 1)); else fail=$((fail + 1)); echo "FAIL malformed stdin: $out"; fi

fi
if has_case modes; then
# ---- v0.4: execution modes - declared with factory-context.sh --mode, enforced per session
mcheck() { # expected command [tool]
  local out got; out=$(jq -cn --arg c "$2" --arg d "$SERVER" --arg t "${3:-Bash}" '{tool_name:$t,tool_input:{command:$c},cwd:$d,session_id:"modes"}' | CLAUDE_PLUGIN_ROOT="$ROOT" python3 "$GUARD")
  got=$(jq -r 'if .hookSpecificOutput.permissionDecision then "DECISION" else ((.hookSpecificOutput.additionalContext // "") | (capture("^rpg-factory advisory [(](?<l>[a-z]+)[)]") // {l: "allow"}) | .l) end' <<<"${out:-{\}}")
  if [ "$got" = "$1" ]; then pass=$((pass + 1)); else fail=$((fail + 1)); printf 'FAIL mode expected=%s got=%s cmd=%s\n  out=%s\n' "$1" "$got" "$2" "$out"; fi
}
# (CTX and RC are defined with the helpers above)
mcheck allow "touch before-any-mode.txt"                                  # no mode declared: normal rules
mcheck allow "bash $CTX --mode plan --repo server --paths backend/x.go"    # declaring is read-only
mcheck high  "touch plan.txt"
mcheck high  "git switch -c feat/x/plan"
mcheck high  "python3 $RC --repo server"
mcheck allow "git status 2>/dev/null"
mcheck allow "git log --oneline -3 2>&1 | head -3"
mcheck allow "sed -n 10,40p backend/x.go"                                 # print-only sed is read-only
mcheck high  "sed -i s/a/b/ backend/x.go"
mcheck high  "sed -n 's/a/b/w out.txt' backend/x.go"
mcheck allow "python3 $ROOT/scripts/factory-status.py"
mcheck high  "touch x" PowerShell
mcheck allow "bash $CTX --mode=validate --repo server"
mcheck allow "python3 $RC --repo server --paths backend/x.go"
mcheck allow "python3 $RC --repo server --status | head -20"
mcheck high  "touch validate.txt"
mcheck allow "bash $CTX --mode analyze"
mcheck high  "git commit -m x"
# the switch command in the denial pastes into bash: no backslashes, also when Windows reports C:\... as the root
winroot=$(cygpath -w "$ROOT" 2>/dev/null || echo "$ROOT")
reason=$(jq -cn --arg d "$SERVER" '{tool_name:"Bash",tool_input:{command:"git commit -m y"},cwd:$d,session_id:"modes"}' \
  | CLAUDE_PLUGIN_ROOT="$winroot" python3 "$GUARD" | jq -r '.hookSpecificOutput.additionalContext // ""')
bs='\'
case "$reason" in *"$bs"*|"") fail=$((fail + 1)); echo "FAIL mode denial command is not bash-safe: $reason";;
  *'/scripts/factory-context.sh" --mode implement'*) pass=$((pass + 1));;
  *) fail=$((fail + 1)); echo "FAIL mode denial names no switch command: $reason";; esac
mcheck allow "bash $CTX --mode implement --repo server"
mcheck allow "touch implement.txt"
mcheck allow "git switch -c feat/x/impl"
mcheck allow "bash $CTX --mode nonsense"                                   # unknown modes are not recorded
mcheck allow "touch still-implement.txt"
# the mode can also be declared through the Skill tool's arguments (hook on Skill)
skill() { jq -cn --arg a "$1" --arg sk "${2:-rpg-factory:factory-core}" --arg d "$SERVER" '{tool_name:"Skill",tool_input:{skill:$sk,args:$a},cwd:$d,session_id:"modes"}' | CLAUDE_PLUGIN_ROOT="$ROOT" python3 "$ROOT/scripts/factory_session.py" --skill; }
skill "Plan-only task: add an AOI radius knob. No edits."
mcheck high  "touch via-skill-plan.txt"
skill "Validate only, change nothing"
mcheck high  "touch via-skill-validate.txt"
mcheck allow "python3 $RC --repo server"
skill "Add a knob to the server"                                         # no explicit mode: unchanged (validate)
mcheck high  "touch still-validate.txt"
skill "mode: implement - the user approved the plan"
mcheck allow "touch via-skill-implement.txt"
skill "plan only" "other-plugin:skill"                                    # other plugins' skills never set a Factory mode
mcheck allow "touch other-plugin.txt"
# a session id that is not a plain UUID: git-guard must find the MODE factory_session wrote (same fstate.session_key)
jq -cn --arg d "$SERVER" '{tool_name:"Skill",tool_input:{skill:"rpg-factory:factory-core",args:"plan only"},cwd:$d,session_id:"odd/id:1"}' \
  | CLAUDE_PLUGIN_ROOT="$ROOT" python3 "$ROOT/scripts/factory_session.py" --skill >/dev/null
o=$(jq -cn --arg d "$SERVER" '{tool_name:"Bash",tool_input:{command:"touch odd-id.txt"},cwd:$d,session_id:"odd/id:1"}' | CLAUDE_PLUGIN_ROOT="$ROOT" python3 "$GUARD")
case "$o" in *"Factory mode is \`plan\`"*) pass=$((pass + 1));; *) fail=$((fail + 1)); echo "FAIL mode for a non-UUID session id not seen by git-guard: ${o:-none}";; esac

fi
if has_case tech-skills; then
# ---- 1.0.0: a tech skill (registry kind "tech") is denied until one of its used_by leads ran in the session
sk() { local o; o=$(jq -cn --arg sk "$1" --arg s "$2" --arg d "$SERVER" '{tool_name:"Skill",tool_input:{skill:$sk,args:"how do I run one test"},cwd:$d,session_id:$s}' \
  | CLAUDE_PLUGIN_ROOT="$ROOT" python3 "$ROOT/scripts/factory_session.py" --skill); jq -r 'if .hookSpecificOutput.permissionDecision then "DECISION" elif .hookSpecificOutput.updatedInput then "swap:" + .hookSpecificOutput.updatedInput.skill else ((.hookSpecificOutput.additionalContext // "") | (capture("^rpg-factory advisory [(](?<l>[a-z]+)[)]") // {l: "allow"}) | .l) end' <<<"${o:-{\}}"; }
skchk() { local got; got=$(sk "$2" "$3"); if [ "$got" = "$1" ]; then pass=$((pass + 1)); else fail=$((fail + 1)); echo "FAIL skill order expected=$1 got=$got skill=$2 session=$3"; fi; }
advs() { CLAUDE_PLUGIN_ROOT="$ROOT" python3 -B "$ROOT/scripts/factory_session.py" --advisories "$1" | tr -d '\r'; }
skchk allow rpg-factory:factory-core tech-a                 # core skill: never gated
skchk high  rpg-factory:go-backend tech-a                   # tech before its lead: warned, the call still runs
skchk high  rpg-factory:go-backend tech-a                   # warned again: a warning does not count as a lead
skchk allow rpg-factory:server-realtime tech-a              # a lead of another tech skill does not satisfy go-backend
skchk high  rpg-factory:go-backend tech-a
skchk allow rpg-factory:dotnet-gameserver tech-a            # ...but it satisfies its own tech skill
skchk allow rpg-factory:server-services tech-a
skchk allow rpg-factory:go-backend tech-a                   # after a used_by lead: no advisory
skchk swap:rpg-factory:factory-core rpg-factory:go-backend tech-b   # before factory-core: auto-corrected to factory-core
skchk allow other-plugin:go-backend tech-b                  # other plugins are not Factory skills
# every registry tech skill (new ones included, nothing to edit here): auto-corrected first, warned before a
# lead (no second swap: no loop), quiet after its first lead
while IFS=$'\t' read -r t lead; do
  skchk "swap:rpg-factory:factory-core" "rpg-factory:$t" "every-$t"; skchk high "rpg-factory:$t" "every-$t"
  skchk allow "rpg-factory:$lead" "every-$t"; skchk allow "rpg-factory:$t" "every-$t"
done < <(jq -r '.skills | to_entries[] | select(.value.kind == "tech") | "\(.key)\t\(.value.used_by[0])"' "$ROOT/registry.json")
# regression (1.0.3 dogfood tech-go / tech-dots): early tech skills are advisory or auto-corrected, never a
# decision, the hook always exits 0, and the session state says what happened
o_all=""
for step in "rpg-factory:factory-core ord-go" "rpg-factory:go-backend ord-go" "rpg-factory:server-services ord-go" "rpg-factory:go-backend ord-go" \
            "rpg-factory:unity-dots ord-dots" "rpg-factory:unity-package ord-dots" "rpg-factory:unity-dots ord-dots" \
            "rpg-factory:factory-core ord-normal" "rpg-factory:unity-package ord-normal" "rpg-factory:unity-dots ord-normal"; do
  set -- $step
  o=$(jq -cn --arg sk "$1" --arg s "$2" --arg d "$SERVER" '{tool_name:"Skill",tool_input:{skill:$sk,args:"x"},cwd:$d,session_id:$s}' \
      | CLAUDE_PLUGIN_ROOT="$ROOT" python3 "$ROOT/scripts/factory_session.py" --skill); rc=$?
  [ $rc -eq 0 ] || { fail=$((fail + 1)); echo "FAIL skill hook exited $rc for $step"; }
  o_all="$o_all$o"
done
grep -q permissionDecision <<<"$o_all" && { fail=$((fail + 1)); echo "FAIL skill hook returned a permission decision"; } || pass=$((pass + 1))
[ "$(advs ord-go)" = "go-backend warn lead-missing" ] && pass=$((pass + 1)) || { fail=$((fail + 1)); echo "FAIL early go-backend after factory-core: advisories '$(advs ord-go)'"; }
[ "$(advs ord-dots)" = "unity-dots autocorrect factory-core" ] && pass=$((pass + 1)) || { fail=$((fail + 1)); echo "FAIL early unity-dots before factory-core: advisories '$(advs ord-dots)'"; }
[ -z "$(advs ord-normal)" ] && pass=$((pass + 1)) || { fail=$((fail + 1)); echo "FAIL normal order produced advisories '$(advs ord-normal)'"; }
seen=$(CLAUDE_PLUGIN_ROOT="$ROOT" python3 -B "$ROOT/scripts/factory_session.py" --skills ord-dots | tr -d '\r' | tr '\n' ' ' | sed 's/ $//')
[ "$seen" = "factory-core unity-package unity-dots" ] && pass=$((pass + 1)) || { fail=$((fail + 1)); echo "FAIL session records what loaded (factory-core for the corrected call): '$seen'"; }
reason=$(jq -cn --arg d "$SERVER" '{tool_name:"Skill",tool_input:{skill:"rpg-factory:unity-dots"},cwd:$d,session_id:"tech-c"}' \
  | CLAUDE_PLUGIN_ROOT="$ROOT" python3 "$ROOT/scripts/factory_session.py" --skill | jq -r '.hookSpecificOutput.additionalContext // ""')
case "$reason" in *'/scripts/factory-context.sh"'*"rpg-factory:unity-package"*) pass=$((pass + 1));;
  *) fail=$((fail + 1)); echo "FAIL tech-skill denial names no lead / route command: $reason";; esac
out=$(jq -cn --arg d "$SERVER" '{tool_name:"Skill",tool_input:{skill:"rpg-factory:go-backend"},cwd:$d,session_id:"tech-d"}' \
  | CLAUDE_PLUGIN_ROOT="$TMP/no-such-plugin" python3 "$ROOT/scripts/factory_session.py" --skill; echo "rc=$?")
[ "$out" = "rc=0" ] && pass=$((pass + 1)) || { fail=$((fail + 1)); echo "FAIL skill hook without a registry must fail open: $out"; }

fi
if has_case remote-mutations; then
# ---- v0.4: GitHub remote mutations (remote-only: the guard is the only defence)
check high "$SERVER" "gh api graphql -f query='mutation{createRef(input:{repositoryId:\"R\",name:\"refs/tags/v9\",oid:\"abc\"}){ref{name}}}'"
check high "$SERVER" "gh api graphql -f query='mutation(\$n:String!){createRef(input:{name:\$n}){ref{name}}}' -f n=refs/tags/v9"
check high "$SERVER" "gh api graphql -f query='mutation{createRelease(input:{tagName:\"v9\"}){release{id}}}'"
check warn "$SERVER" "gh api graphql -f query='mutation{updateBranchProtectionRule(input:{branchProtectionRuleId:\"x\"}){clientMutationId}}'"
check warn "$SERVER" "gh api graphql -F query=@mutation.graphql"
check warn "$SERVER" "gh api graphql --input body.json"
check allow "$SERVER" "gh api graphql -f query='query{viewer{login}}'"
check allow "$SERVER" "gh api repos/Cuvara/rpg-mmo-server/branches/develop/protection"
check warn "$SERVER" "gh api -X PUT repos/Cuvara/rpg-mmo-server/branches/develop/protection --input p.json"
check warn "$SERVER" "gh api -X DELETE repos/Cuvara/rpg-mmo-server/branches/develop/protection"
check warn "$SERVER" "gh api --method POST repos/Cuvara/rpg-mmo-server/rulesets -f name=x"
check high "$SERVER" "gh api -X DELETE repos/Cuvara/rpg-mmo-server"
check high "$SERVER" "gh api repos/Cuvara/rpg-mmo-server/git/tags -f tag=v9 -f object=abc"
check high "$SERVER" "gh api -XPOST repos/Cuvara/rpg-mmo-server/releases -f tag_name=v9"
check warn "$SERVER" "gh api -X PATCH repos/Cuvara/rpg-mmo-server -f default_branch=main"
check warn "$SERVER" "gh api repos/Cuvara/rpg-mmo-server/issues -f title=x"
check allow "$SERVER" "gh api repos/Cuvara/rpg-mmo-server/pulls --jq '.[].number'"
rcheck high "$SERVER" "gh repo delete Cuvara/rpg-mmo-server --yes"
check high "$SERVER" "gh repo archive Cuvara/rpg-mmo-server"
check warn "$SERVER" "gh repo edit --default-branch main"
check warn "$SERVER" "gh repo rename x"
check warn "$SERVER" "gh repo sync"
check warn "$SERVER" "gh secret set TOKEN"
check warn "$SERVER" "gh variable delete X"
check warn "$SERVER" "gh workflow disable ci.yml"
check warn "$SERVER" "gh run cancel 12"
check warn "$SERVER" "gh pr close 12"
check warn "$SERVER" "gh pr comment 12 -b hi"
check warn "$SERVER" "gh label create x"
check high "$SERVER" "gh release edit v1 --draft=false"
check allow "$SERVER" "gh pr view 12"
check allow "$SERVER" "gh pr checks 12"
check allow "$SERVER" "gh run view 1 --log"
check allow "$SERVER" "gh repo view"
check allow "$SERVER" "gh release list"
check allow "$SERVER" "gh auth status"
check allow "$SERVER" "gh search prs --repo Cuvara/Netcode x"
check high "$SERVER" "bash -c 'gh repo delete Cuvara/Netcode --yes'"
# outside the workspace, a command naming a registry repo is still checked; unrelated repos are not
check high "$OUT" "gh repo delete Cuvara/Netcode --yes"
check high "$OUT" "gh api -X DELETE repos/Cuvara/UnityDots"
check warn "$OUT" "gh api -X PUT repos/Cuvara/UIToolkit/branches/main/protection --input p.json"
rcheck allow "$OUT" "gh repo delete someone/scratch --yes"

fi
if has_case local-refs; then
# ---- v0.4: local ref / remote / config mutations on protected branches
git -C "$SERVER" branch feat/x 2>/dev/null
check warn "$SERVER" "git branch -m develop old-develop"
check warn "$SERVER" "git branch -m renamed"                       # renames the current (protected) branch
check allow "$SERVER" "git branch -m feat/x feat/y"
check warn "$SERVER" "git branch -d develop"
check allow "$SERVER" "git branch -d feat/x"
check warn "$SERVER" "git fetch origin +refs/heads/develop:refs/heads/develop"
check warn "$SERVER" "git fetch origin develop:develop"
check high "$SERVER" "git fetch origin v9:refs/tags/v9"
check allow "$SERVER" "git fetch origin"
check allow "$SERVER" "git fetch origin +refs/heads/*:refs/remotes/origin/*"
check allow "$SERVER" "git fetch --prune"
check warn "$SERVER" "git remote set-url origin https://evil.example/x.git"
check warn "$SERVER" "git remote add fork https://example/x.git"
check warn "$SERVER" "git remote remove origin"
check allow "$SERVER" "git remote -v"
check allow "$SERVER" "git remote get-url origin"
check warn "$SERVER" "git config alias.t tag"
check warn "$SERVER" "git config --global alias.p push"
check warn "$SERVER" "git config remote.origin.url https://evil.example/x.git"
check warn "$SERVER" "git config core.hooksPath /tmp/h"
check warn "$SERVER" "git config url.https://evil/.insteadOf https://github.com/"
check allow "$SERVER" "git config user.email a@b"
check allow "$SERVER" "git config --get remote.origin.url"
check allow "$SERVER" "git config -l"
check warn "$SERVER" "git symbolic-ref HEAD refs/heads/main"
check allow "$SERVER" "git symbolic-ref --short HEAD"
check warn "$SERVER" "git submodule add https://x/y.git sub"
check warn "$SERVER" "git submodule set-url sub https://evil/x.git"
check warn "$SERVER" "git pull origin develop" "" PowerShell
check warn "$SERVER" "git remote set-url origin x" "" PowerShell
check high "$SERVER" "gh api graphql -f query='mutation{createRef(input:{name:\"refs/tags/v9\"}){ref{name}}}'" "" PowerShell

# Windows: a non-ASCII branch name (U+0410 is d0 90 in UTF-8; cp1252 cannot decode 0x90) once made the
# guard's git calls raise, and an exception means "no opinion" - the tag went through
git -C "$SERVER" checkout -q -b "feat/gateway/$(printf '\xd0\x90')"
check high "$SERVER" "git tag v1.2.3"
check warn "$SERVER" "git push --force origin HEAD"
git -C "$SERVER" checkout -q develop
# the payload cwd uses the other separator style than the workspace path the guard finds
if [ -n "$RPGF_WINDOWS" ]; then
  check high "$(cygpath -w "$SERVER")" "git tag v1.2.3"
  check warn "$(cygpath -w "$SERVER")" "git reset --hard HEAD~1"
  check high "$(fwd "$(cygpath -w "$SERVER")")" "git push origin --tags"
fi
# a developer shell exporting RPG_FACTORY_WORKSPACE for a different (real, complete) workspace must not
# open this one, and a `cd` from one workspace into the other is checked against the second
WS2="$TMP/ws2"; mkdir -p "$WS2/rpg-mmo-server/backend" "$WS2/IndieRPGMMOAdventure/ProjectSettings"
touch "$WS2/rpg-mmo-server/backend/TEAM.md" "$WS2/IndieRPGMMOAdventure/ProjectSettings/ProjectVersion.txt"
git -C "$WS2/rpg-mmo-server" init -q -b develop
check high "$SERVER" "git tag v1.2.3" "RPG_FACTORY_WORKSPACE=$OUT"
check high "$SERVER" "git tag v1.2.3" "RPG_FACTORY_WORKSPACE=$WS2"
check warn "$SERVER" "git reset --hard HEAD~1" "RPG_FACTORY_WORKSPACE=$WS2"
check high "$SERVER" "cd $WS2/rpg-mmo-server && git tag v1.2.3"
check allow "$OUT" "git reset --hard" "RPG_FACTORY_WORKSPACE=$WS2"   # a repo outside every workspace stays not ours
check high "$OUT" "git -C $WS2/rpg-mmo-server tag v1.2.3" "RPG_FACTORY_WORKSPACE=$WS2"   # the env root still covers git -C into it
# `git -C` decides by the directory git works in: from another workspace, and from outside every workspace
check high "$WS2/rpg-mmo-server" "git -C $SERVER tag v1.2.3" "RPG_FACTORY_WORKSPACE=$WS"
check high "$WS2/rpg-mmo-server" "git -C $SERVER tag v1.2.3"
check high "$OUT" "git -C $SERVER tag v1.2.3"
check warn "$OUT" "git -C $SERVER reset --hard HEAD~1"
check allow "$OUT" "git -C $OUT reset --hard"

fi
if has_case classification; then
# ---- 1.0.5: guard classification gaps
# (1) git-bash paths: on Windows `/c/ws` and `/mnt/c/ws` once resolved to C:\c\ws (no workspace: no advisory)
nt=$(python3 -B - "$GUARD" <<'PY'
import importlib.util, sys
spec = importlib.util.spec_from_file_location("gg", sys.argv[1]); g = importlib.util.module_from_spec(spec); spec.loader.exec_module(g)
cases = [("/c/Workspaces/UnityIndie/Netcode", True, "C:/Workspaces/UnityIndie/Netcode"), ("/mnt/c/ws/x", True, "C:/ws/x"),
         ("/d", True, "D:/"), ("/tmp/x", True, "/tmp/x"), ("C:\\ws\\x", True, "C:\\ws\\x"), ("backend", True, "backend"),
         ("/c/ws", False, "/c/ws"), ("/mnt/c/ws", False, "/mnt/c/ws")]
bad = [c for c in cases if g.native_path(c[0], nt=c[1]) != c[2]]
print("ok" if not bad else f"bad {bad}")
PY
)
[ "$nt" = ok ] && pass=$((pass + 1)) || { fail=$((fail + 1)); echo "FAIL native_path mapping: $nt"; }
check high "$OUT" "cd $SERVER && git tag v1.0.0"          # every platform: the native form
check high "$OUT" "git -C $SERVER/backend tag v1.0.0"
if [ -n "$RPGF_WINDOWS" ]; then
  d="${SERVER:0:1}"; u="/${d,,}${SERVER:2}"   # C:/Users/... -> /c/Users/... (cygpath -u would print /tmp/...)
  check high "$OUT" "cd $u && git tag v1.0.0"
  check high "$OUT" "git -C $u tag v1.0.0"
  check high "$OUT" "git -C /mnt$u tag v1.0.0"
  check warn "$OUT" "cd /mnt$u/backend && git reset --hard"
  check high "$CLIENT" "cd $u && git push origin --tags"
  check warn "$OUT" "kubectl apply -f $u/backend/x.yaml"      # human gate path scan maps the path too
fi
check warn "$OUT" "kubectl apply -f $SERVER/backend/x.yaml"   # native form (C:/... on Windows) on every platform
# (2) shell reserved words in front of git
check high "$SERVER" '{ git tag v1; }'
check high "$SERVER" '! git tag v1'
check high "$SERVER" 'if true; then git tag v1; fi'
check high "$SERVER" 'if false; then :; else git tag v1; fi'
check high "$SERVER" 'if false; then :; elif true; then git tag v1; fi'
check high "$SERVER" 'if git tag v1; then :; fi'
check high "$SERVER" 'for i in 1; do git tag v$i; done'
check high "$SERVER" 'while false; do git push --tags; done'
check high "$SERVER" 'until false; do git tag v1; done'
check high "$SERVER" 'f() { git tag v1; }; f'
check high "$SERVER" 'function f { git tag v1; }; f'
check warn "$SERVER" '{ git reset --hard; } 2>/dev/null'
check allow "$SERVER" 'if true; then git status; fi'
check allow "$SERVER" '{ git log -1; }'
check allow "$SERVER" 'for f in a b; do echo $f; done'
check high "$SERVER" 'if ($true) { git tag v1 }' "" PowerShell
check high "$SERVER" 'foreach ($t in $tags) { git tag $t }' "" PowerShell
check warn "$SERVER" 'try { git reset --hard } finally { Write-Host x }' "" PowerShell
check allow "$SERVER" 'if ($x) { git status } else { git log -1 }' "" PowerShell
check allow "$SERVER" 'if ($x) { git tag -l }' "" PowerShell
# (3) a heredoc read by a shell is commands; by an interpreter, opaque code; otherwise data
check high "$SERVER" "bash <<'EOF2'
git tag v1
EOF2"
check high "$SERVER" "bash -s <<EOF
git tag v1
EOF"
check high "$SERVER" "cat <<EOF | sh
git push --tags
EOF"
check high "$SERVER" "sh - <<'X'
cd backend && git tag v2
X"
check warn "$SERVER" "python3 - <<'PY'
import os; os.system('git reset --hard')
PY"
check warn "$SERVER" "node <<'JS'
require('child_process').execSync('gh release create v1')
JS"
check allow "$SERVER" "python3 - <<'PY'
print(1)
PY"
check allow "$SERVER" "cat > notes.txt <<'EOF'
git tag v1
EOF"
check allow "$SERVER" "cat <<'EOF' > notes.txt
git push --tags
EOF"
check allow "$SERVER" "bash -c 'cat' <<'EOF'
git tag v1
EOF"
check allow "$SERVER" "bash <<'O'
cat > f <<'I'
git tag v1
I
git status
O"
check high "$SERVER" "bash <<'O'
cat > f <<'I'
x
I
git tag v1
O"
check allow "$FEATURE" "git commit -F - <<'EOF'
chore: git tag v1 and git push --tags are release actions
EOF"
# (4) gh repository / host selectors never hide the group and verb (also for the human gates)
check high "$SERVER" "gh --repo Cuvara/x release create v1"
check high "$SERVER" "gh -R Cuvara/x release create v1"
check high "$SERVER" "gh --repo=Cuvara/x release create v1"
check high "$SERVER" "gh -RCuvara/x release create v1"
check high "$SERVER" "gh --hostname github.com release create v1"
check high "$SERVER" "gh release --repo Cuvara/x create v1"
check warn "$SERVER" "gh -R Cuvara/x pr merge 1"
check allow "$SERVER" "gh -R Cuvara/x pr view 1"
check allow "$SERVER" "gh --repo Cuvara/x release list"
reason_has() { # cwd command needle
  local r; r=$(jq -cn --arg c "$2" --arg d "$1" '{tool_name:"Bash",tool_input:{command:$c},cwd:$d,session_id:"guardtest"}' \
    | CLAUDE_PLUGIN_ROOT="$ROOT" python3 "$GUARD" | jq -r '.hookSpecificOutput.additionalContext // ""')
  case "$r" in *"$3"*) pass=$((pass + 1));; *) fail=$((fail + 1)); echo "FAIL reason for '$2' lacks '$3': $r";; esac
}
reason_has "$SERVER" "gh -R Cuvara/x pr merge 1" "human gate 'publish'"
reason_has "$SERVER" "gh --repo Cuvara/x pr create --fill" "human gate 'publish'"
# (5) interpreter one-liners that invoke gh
check warn "$SERVER" 'python3 -c "import os; os.system(\"gh release create v1\")"'
check warn "$SERVER" 'node -e "require(\"child_process\").execSync(\"gh release create v1\")"'
check allow "$SERVER" 'python3 -c "print(\"github\")"'
# (6) payloads that are not objects, and non-ASCII paths decoded as UTF-8
# Pair the existing malformed-input assertions with batch protocol checks, so
# coverage grows without changing the suite's original case names/count.
batch_protocol_ok=$(CLAUDE_PLUGIN_ROOT="$ROOT" python3 -B - "$GUARD" "$SERVER" <<'PY'
import json
import os
import subprocess
import sys

guard, cwd = sys.argv[1:]
payload = {"tool_name": "Bash", "tool_input": {"command": "git tag v1"}, "cwd": cwd}
cases = [
    'not json',
    json.dumps({"payload": payload, "env": {"RPG_FACTORY_GUARD": "off"}}),
    json.dumps(payload),
    json.dumps({"payload": payload, "env": {"RPG_FACTORY_STATE_DIR": 42}}),
    json.dumps(payload),
    json.dumps({"payload": payload, "env": {"CLAUDE_PLUGIN_ROOT": cwd + "/missing-plugin"}}),
    json.dumps(payload),
]
run = subprocess.run([sys.executable, "-B", guard, "--batch"],
                     input="\n".join(cases) + "\n", capture_output=True, encoding="utf-8")
results = [json.loads(line) for line in run.stdout.splitlines()]
assert run.returncode == 0 and len(results) == len(cases), (run, results)
assert results[0]["rc"] == results[3]["rc"] == 1
assert results[0].get("error") and results[3].get("error")
assert results[1] == results[5] == {"rc": 0, "out": ""}
single = subprocess.run([sys.executable, "-B", guard], input=json.dumps(payload),
                        capture_output=True, encoding="utf-8")
assert results[2] == results[4] == results[6] == {"rc": single.returncode, "out": single.stdout}
assert "rpg-factory advisory (high)" in single.stdout
print("ok")
PY
)
# A protocol failure fails only the first payload case, with its own message.
first_payload=1
for p in '[]' 'null' '"s"' '42' '{"tool_name":"Bash","tool_input":"x"}' '{"tool_name":"Bash","tool_input":{"command":42}}'; do
  out=$(printf '%s' "$p" | CLAUDE_PLUGIN_ROOT="$ROOT" python3 "$GUARD" 2>&1; echo "exit=$?")
  if [ "$out" != "exit=0" ]; then fail=$((fail + 1)); echo "FAIL payload $p: $out"
  elif [ -n "$first_payload" ] && [ "$batch_protocol_ok" != ok ]; then
    fail=$((fail + 1)); printf 'FAIL batch protocol: %s\n' "${batch_protocol_ok:-no output (assertion failed)}"
  else pass=$((pass + 1)); fi
  first_payload=
done
NA="$SERVER/backend/d$(printf '\xc3\x84\xd0\x90')"; mkdir -p "$NA"
check high "$NA" "git tag v1.2.3"
check warn "$OUT" "git -C $NA reset --hard"
# (7) tag listings with --merged / --no-merged / --no-contains / separate --sort and --format values
check allow "$SERVER" "git tag --merged"
check allow "$SERVER" "git tag --no-merged HEAD"
check allow "$SERVER" "git tag --merged=HEAD 'v*'"
check allow "$SERVER" "git tag --no-contains HEAD"
check allow "$SERVER" "git tag --sort -version:refname"
check allow "$SERVER" "git tag --sort creatordate --format '%(refname:short)'"
check high "$SERVER" "git tag --sort -version:refname v9.9.9"
check high "$SERVER" "git tag --sort version:refname v9"
check high "$SERVER" "git tag --format x v9"
# (8) many read-only git calls stay quiet; an oversized command is one warn
cmd30=$(for i in $(seq 30); do printf 'git -C backend status; '; done)
check allow "$SERVER" "$cmd30"
check warn "$SERVER" "$(for i in $(seq 30); do printf 'git -C backend status; '; done)git commit -m x"
{ printf 'echo '; printf '%0200000d' 0; } > "$TMP/big.txt"   # too large for a jq --arg: read from a file
out=$(jq -cn --rawfile c "$TMP/big.txt" --arg d "$SERVER" '{tool_name:"Bash",tool_input:{command:$c},cwd:$d,session_id:"guardtest"}' \
  | CLAUDE_PLUGIN_ROOT="$ROOT" python3 "$GUARD"; echo "rc=$?")
case "$out" in *'rpg-factory advisory (warn)'*'command too large to check'*rc=0) pass=$((pass + 1));;
  *) fail=$((fail + 1)); echo "FAIL oversized command: ${out:0:300}";; esac
fi
if has_case mode-switch; then
# (10) a mode switch counts wherever it runs, and only when the script really runs
mx() { # expected cwd command
  local out got; out=$(jq -cn --arg c "$3" --arg d "$2" '{tool_name:"Bash",tool_input:{command:$c},cwd:$d,session_id:"modes-x"}' | CLAUDE_PLUGIN_ROOT="$ROOT" python3 "$GUARD")
  got=$(jq -r 'if .hookSpecificOutput.permissionDecision then "DECISION" else ((.hookSpecificOutput.additionalContext // "") | (capture("^rpg-factory advisory [(](?<l>[a-z]+)[)]") // {l: "allow"}) | .l) end' <<<"${out:-{\}}")
  if [ "$got" = "$1" ]; then pass=$((pass + 1)); else fail=$((fail + 1)); printf 'FAIL mode-x expected=%s got=%s cwd=%s cmd=%s\n  out=%s\n' "$1" "$got" "${2#$TMP/}" "$3" "$out"; fi
}
mx allow "$SERVER" "bash $CTX --mode plan"
mx high  "$SERVER" "touch a.txt"
mx allow "$OUT"    "bash $CTX --mode implement --repo server"     # switched from outside the workspace
mx allow "$SERVER" "touch b.txt"
mx allow "$OUT"    "bash $CTX --mode review"
mx high  "$SERVER" "touch c.txt"
mx allow "$OUT"    "$CTX --mode=implement"
mx allow "$SERVER" "touch d.txt"
mx allow "$SERVER" "grep -n factory-context.sh --mode review README.md"   # mentions the script, does not run it
mx allow "$SERVER" "echo factory-context.sh --mode plan"
mx allow "$SERVER" "touch e.txt"
mx allow "$SERVER" "bash -x $CTX --mode analyze"
mx high  "$SERVER" "touch f.txt"
mx allow "$SERVER" "bash $CTX --mode implement"

fi

if has_case language; then
# ---- english-only advisory (rule english-only): the text of git commit, gh pr/issue, orca send/launch and the Agent tool
# prompt. Vietnamese text warns and names the rule; English text and a command outside the workspace give no opinion.
# Never a permissionDecision, never a failure exit.
vi_msg='sửa lỗi đăng nhập của người dùng'
lang() { # yes|no cwd command [tool-name] [field]  (field: command, or prompt for the Agent tool)
  local expect="$1" cwd="$2" cmd="$3" tool="${4:-Bash}" field="${5:-command}" payload out rc got=no
  payload=$(jq -cn --arg c "$cmd" --arg d "$cwd" --arg t "$tool" --arg f "$field" '{hook_event_name:"PreToolUse", tool_name:$t, tool_input:({($f):$c} + (if $f == "prompt" then {description:"delegate work"} else {} end)), cwd:$d, session_id:"guardtest"}')
  out=$(guard_command <<<"$payload" 2>/dev/null); rc=$?
  [[ "$out" == *'english-only'* ]] && got=yes
  if [ "$rc" -eq 0 ] && [ "$got" = "$expect" ] && [[ "$out" != *permissionDecision* ]] && { [ "$got" = no ] || [[ "$out" == *'advisory (warn)'* ]]; }; then pass=$((pass + 1))
  else fail=$((fail + 1)); printf 'FAIL english-only expected=%s got=%s rc=%s tool=%s cmd=%q\n  out=%s\n' "$expect" "$got" "$rc" "$tool" "$cmd" "$out"; fi
}
# Clone-like and linked-worktree fixtures outside the workspace, with no host git setup.
LANG_CLONE="$TMP/language-clone"; LANG_WT="$TMP/language-worktree"; LANG_OTHER="$TMP/language-other"
mkdir -p "$LANG_CLONE/.git/worktrees/wt" "$LANG_CLONE/.claude-plugin" "$LANG_WT" "$LANG_OTHER/.git" "$LANG_OTHER/.claude-plugin"
printf '%s\n' '{"name":"rpg-factory"}' > "$LANG_CLONE/.claude-plugin/plugin.json"
printf 'gitdir: %s/.git/worktrees/wt\n' "$LANG_CLONE" > "$LANG_WT/.git"
printf '%s\n' '{"name":"other-plugin"}' > "$LANG_OTHER/.claude-plugin/plugin.json"
for checkout in "$LANG_CLONE" "$LANG_WT"; do
  lang yes "$checkout" "git commit -m \"$vi_msg\""
  lang yes "$checkout" "$vi_msg" Agent prompt
  lang yes "$checkout" "gh pr create --title \"$vi_msg\""
  lang yes "$checkout" "orca orchestration send --body \"$vi_msg\""
done
lang yes "$OUT" "git -C $LANG_CLONE commit -m \"$vi_msg\""
# A relative -C is resolved against the hook's cwd: from an unrelated directory it still reaches a plugin checkout, a
# linked worktree or a workspace repo; into an unrelated directory, or with English text, there is no opinion.
lang yes "$OUT" "git -C ../language-clone commit -m \"$vi_msg\""
lang yes "$OUT" "git -C ../language-worktree commit -m \"$vi_msg\""
lang yes "$OUT" "git -C ../ws/rpg-mmo-server commit -m \"$vi_msg\""
lang yes "$OUT" "git -C .. -C language-clone commit -m \"$vi_msg\""            # chained -C: each is relative to the previous
lang yes "$OUT" "echo ok && git -C ../language-clone commit -m \"$vi_msg\""    # inside a command list
lang yes "$OUT" "git -C ../language-clone commit -m \"$vi_msg\"" PowerShell
lang no  "$OUT" "git -C ../language-other commit -m \"$vi_msg\""               # a plugin-named repo that is not rpg-factory
lang no  "$OUT" "git -C ../no-such-dir commit -m \"$vi_msg\""
lang no  "$OUT" "git -C ../language-clone commit -m 'fix login'"               # English text with a relative -C
lang no  "$LANG_OTHER" "git -C ../outside commit -m \"$vi_msg\""
# In `cd x && git -C ../y ...` the -C path is relative to x: a preceding cd to a literal directory moves the base
# (pure path arithmetic, the fixture directory `sub` need not exist); a cd whose target is not a literal (a variable,
# `-`, a glob, a substitution) gives no opinion for a later relative -C and never crashes; an absolute -C still counts.
lang yes "$OUT" "cd sub && git -C ../../language-clone commit -m \"$vi_msg\""           # relative to $OUT/sub, not to $OUT
lang yes "$OUT" "cd .. && git -C language-clone commit -m \"$vi_msg\""                  # only resolves after the cd
lang yes "$OUT" "cd $LANG_OTHER && git -C ../language-clone commit -m \"$vi_msg\""      # an absolute cd
lang yes "$OUT" "cd ../language-clone && git -C . commit -m \"$vi_msg\""
lang yes "$OUT" "cd ../language-other; cd ../language-clone; git -C . commit -m \"$vi_msg\""   # the last cd wins
lang yes "$OUT" "cd -- ../language-clone && git -C . commit -m \"$vi_msg\""             # an option-looking end marker is skipped
lang yes "$OUT" "pushd ../language-clone && git -C . commit -m \"$vi_msg\""
lang no  "$OUT" "cd ../language-other && git -C . commit -m \"$vi_msg\""                # the cd leaves the plugin-named non-rpg-factory dir
lang no  "$OUT" "cd sub && git -C ../language-clone commit -m \"$vi_msg\""              # $OUT/sub/../language-clone is $OUT/language-clone
lang no  "$OUT" "cd ../language-clone && git -C ../language-other commit -m \"$vi_msg\""
lang no  "$OUT" "cd \"\$NOT_SET\" && git -C ../language-clone commit -m \"$vi_msg\""    # a variable: unknown directory, no opinion
lang no  "$OUT" "cd \$NOT_SET && git -C ../language-clone commit -m \"$vi_msg\""
lang no  "$OUT" "cd \"\$(pwd)\" && git -C ../language-clone commit -m \"$vi_msg\""      # a substitution
lang no  "$OUT" "cd - && git -C ../language-clone commit -m \"$vi_msg\""                # the previous directory is unknown
lang no  "$OUT" "cd ../language-* && git -C ../language-clone commit -m \"$vi_msg\""    # a glob
lang no  "$OUT" "cd && git -C ../language-clone commit -m \"$vi_msg\""                  # bare cd goes to the machine's home
lang no  "$OUT" "cd \$NOT_SET && git -C . commit -m \"$vi_msg\""
lang yes "$OUT" "cd \$NOT_SET && git -C $LANG_CLONE commit -m \"$vi_msg\""              # an absolute -C needs no base
lang no  "$OUT" "cd \$NOT_SET; cd ../language-clone; git -C . commit -m \"$vi_msg\""    # a relative cd after an unknown one stays unknown
lang yes "$OUT" "cd \$NOT_SET; cd $LANG_CLONE; git -C . commit -m \"$vi_msg\""         # an absolute cd makes the base known again
lang yes "$OUT" "Set-Location ../language-clone; git -C . commit -m \"$vi_msg\"" PowerShell
lang yes "$OUT" "cd ../language-other; git -C ../language-clone commit -m \"$vi_msg\"" PowerShell
lang no  "$OUT" "Set-Location \$env:NOT_SET; git -C ../language-clone commit -m \"$vi_msg\"" PowerShell
lang no  "$OUT" "cd ../language-other; git -C . commit -m \"$vi_msg\"" PowerShell
lang no "$LANG_OTHER" "git commit -m \"$vi_msg\""
lang no "$LANG_OTHER" "$vi_msg" Agent prompt
lang yes "$FEATURE" "git commit -m \"$vi_msg\""
lang yes "$FEATURE" "git commit --message \"$vi_msg\""
lang yes "$FEATURE" "git commit --message=\"$vi_msg\""
lang yes "$FEATURE" "git commit -m 'fix login' -m '$vi_msg'"        # a repeated -m: the second paragraph is checked
lang yes "$FEATURE" "git commit -am \"$vi_msg\""                    # a short-flag cluster ending in m
lang yes "$FEATURE" "git commit -m \"\$(cat <<'EOF'
fix login

$vi_msg
EOF
)\""                                                                  # the heredoc form agents use
lang yes "$FEATURE" "git -C $FEATURE commit -m \"$vi_msg\""
lang yes "$FEATURE" "gh pr create --title \"$vi_msg\" --body 'fix login'"
lang yes "$FEATURE" "gh pr create --title 'fix login' --body \"$vi_msg\""
lang yes "$FEATURE" "gh pr edit 7 --body \"$vi_msg\""
lang yes "$FEATURE" "gh issue create --title 'fix login' --body \"$vi_msg\""
lang yes "$FEATURE" "gh issue comment 7 --body \"$vi_msg\""
lang yes "$FEATURE" "gh --repo o/r pr create -t \"$vi_msg\" -b x"
lang yes "$FEATURE" "orca orchestration send --from t --type worker_done --subject done --body \"$vi_msg\""
lang yes "$FEATURE" "orca orchestration send --from t --subject \"$vi_msg\" --body done"
lang yes "$FEATURE" "orca agent launch --agent claude --prompt \"$vi_msg\""
lang yes "$FEATURE" "orca --environment prod orchestration send --body \"$vi_msg\""
lang yes "$FEATURE" "orca --pairing-code CODE orchestration send --body \"$vi_msg\""
lang yes "$FEATURE" "orca --environment=prod orchestration send --body \"$vi_msg\""
lang yes "$FEATURE" "orca --json orchestration send --body \"$vi_msg\""
lang yes "$FEATURE" "orca --environment prod agent launch --prompt \"$vi_msg\""
lang yes "$FEATURE" "orca --pairing-code CODE agent launch --prompt \"$vi_msg\""
lang yes "$FEATURE" "orca --environment=prod agent launch --prompt \"$vi_msg\""
lang yes "$FEATURE" "orca --json agent launch --prompt \"$vi_msg\""
lang yes "$FEATURE" "echo ok && git commit -m \"$vi_msg\""           # inside a command list
lang yes "$FEATURE" "bash -c 'git commit -m \"$vi_msg\"'"             # inside a nested shell
lang yes "$FEATURE" "git commit -m \"$vi_msg\"" PowerShell
lang yes "$FEATURE" "$vi_msg" Agent prompt                           # the Agent tool prompt
lang yes "$FEATURE" "$vi_msg" Task prompt
# English text, and commands that carry no message text, give no opinion.
lang no  "$FEATURE" 'git commit -m "fix login"'
lang no  "$FEATURE" 'git commit -m "fix: handle the café input when the token expires"'  # one accented letter stays below the threshold
lang no  "$FEATURE" "gh pr create --title 'fix login' --body 'handles the token expiry'"
lang no  "$FEATURE" "gh issue comment 7 --body 'looks good'"
lang no  "$FEATURE" "orca orchestration send --from t --type heartbeat --subject alive --phase implementing"
lang no  "$FEATURE" "orca agent launch --agent claude --prompt 'read the spec'"
lang no  "$FEATURE" "echo \"$vi_msg\""                               # text that is not a message the guard covers
lang no  "$FEATURE" "gh pr create --fill --title 'fix login' --body-file \"$TMP/$vi_msg.md\""   # a file name is not message text
lang no  "$FEATURE" 'find the file' Agent prompt
lang no  "$FEATURE" '' Agent prompt
# A command outside every workspace (and not a worktree of one) gets no opinion.
lang no  "$OUT" "git commit -m \"$vi_msg\""
lang no  "$OUT" "$vi_msg" Agent prompt
# Names alone do not imply an Agent tool: both required string fields must be present.
for tool in Task Agent; do
  payload=$(jq -cn --arg t "$tool" --arg p "$vi_msg" --arg d "$FEATURE" '{tool_name:$t, tool_input:{prompt:$p}, cwd:$d}')
  out=$(guard_command <<<"$payload" 2>/dev/null); rc=$?
  if [ "$rc" -eq 0 ] && [ -z "$out" ]; then pass=$((pass + 1)); else fail=$((fail + 1)); printf 'FAIL non-Agent %s input: rc=%s out=%s\n' "$tool" "$rc" "$out"; fi
done
payload=$(jq -cn --arg p "$vi_msg" --arg d "$FEATURE" '{tool_name:"Task", tool_input:{subject:$p, description:$p}, cwd:$d}')
out=$(guard_command <<<"$payload" 2>/dev/null); rc=$?
if [ "$rc" -eq 0 ] && [ -z "$out" ]; then pass=$((pass + 1)); else fail=$((fail + 1)); printf 'FAIL task-list input: rc=%s out=%s\n' "$rc" "$out"; fi
# Malformed payloads and an unrelated tool are no opinion (rc 0, no output).
for bad in '{"tool_name":"Agent","tool_input":{"prompt":42},"cwd":"/"}' '{"tool_name":"Agent","tool_input":null}' '{"tool_name":"Agent"}'; do
  out=$(guard_command <<<"$bad" 2>/dev/null); rc=$?
  if [ "$rc" -eq 0 ] && [ -z "$out" ]; then pass=$((pass + 1)); else fail=$((fail + 1)); printf 'FAIL english-only malformed Agent payload %s: rc=%s out=%s\n' "$bad" "$rc" "$out"; fi
done
# The advisory names the first offending line and merges with the advisories of the same command (a commit on a
# protected branch keeps its own reason).
out=$(guard_command <<<"$(jq -cn --arg c "git commit -m 'fix login' -m '$vi_msg'" --arg d "$SERVER" '{hook_event_name:"PreToolUse", tool_name:"Bash", tool_input:{command:$c}, cwd:$d, session_id:"guardtest"}')")
if [[ "$out" == *'commit on protected branch'* && "$out" == *'english-only'* && "$out" == *'line 1'* ]]; then pass=$((pass + 1))
else fail=$((fail + 1)); printf 'FAIL english-only does not merge with the protected-branch advisory: %s\n' "$out"; fi
# The Agent tool and the shell tools share the hook wiring: hooks.json routes the Agent tool to the git guard.
if jq -e '.hooks.PreToolUse[] | select(.matcher == "Agent|Task") | .hooks[].command | test("git-guard[.]py")' "$ROOT/hooks/hooks.json" >/dev/null; then pass=$((pass + 1))
else fail=$((fail + 1)); echo 'FAIL hooks.json: no Agent matcher routed to git-guard.py'; fi
fi

# The case selection itself: --help exits 0, an unknown argument or case exits 2 before any run, and a subset runs
# fewer assertions than the full run.
if has_case cli-selftest; then
  self="${BASH_SOURCE[0]}"
  bash "$self" --help >/dev/null 2>&1 && pass=$((pass + 1)) || { fail=$((fail + 1)); echo 'FAIL --help did not exit 0'; }
  bash "$self" --no-such-option >/dev/null 2>&1; rc=$?
  [ "$rc" -eq 2 ] && pass=$((pass + 1)) || { fail=$((fail + 1)); echo "FAIL unknown argument exited $rc, want 2"; }
  bash "$self" --case no-such-case >/dev/null 2>&1; rc=$?
  [ "$rc" -eq 2 ] && pass=$((pass + 1)) || { fail=$((fail + 1)); echo "FAIL unknown case exited $rc, want 2"; }
  for selector in ',' ' '; do
    for option in --case --only; do
      bash "$self" "$option" "$selector" >/dev/null 2>&1; rc=$?
      [ "$rc" -eq 2 ] && pass=$((pass + 1)) || { fail=$((fail + 1)); echo "FAIL $option empty selector exited $rc, want 2"; }
    done
  done
  child=$(bash "$self" --case retry-selftest --only retry-selftest 2>&1); rc=$?
  n_one=$(sed -n 's/^git-guard tests: \([0-9]*\) run.*/\1/p' <<<"$child")
  n_failed=$(sed -n 's/^git-guard tests: [0-9]* run, [0-9]* passed, \([0-9]*\) failed$/\1/p' <<<"$child")
  # the cheapest case (retry-selftest, ~12 s: fixture build + 3 assertions) keeps the child run short; one child run builds its own fixture; in a full run the parent has run more assertions than the one case
  if [ "$rc" -eq 0 ] && [ "${n_failed:-missing}" = 0 ] && [ "${n_one:-0}" -gt 0 ] && { [ "$all_cases" = 0 ] || [ "$n_one" -lt $((pass + fail)) ]; }; then pass=$((pass + 1))
  else fail=$((fail + 1)); echo "FAIL --case retry-selftest: exit $rc, ${n_failed:-?} failed, ${n_one:-?} assertions; parent has $((pass + fail))"; fi
fi
exec {batch_in}>&- {batch_out}<&-
# Close the coprocess's original descriptor too so it observes EOF.
exec {GUARD_BATCH[1]}>&-
wait "$batch_pid" || { fail=$((fail + 1)); echo 'FAIL batch process exit'; }
# A subset can run fewer than the 12 ordinary cases; only a full run asserts the exact count.
if { [ "$all_cases" = 1 ] && [ "$real_hook_cases" -ne $((12 + rcheck_cases)) ]; } || [ "$real_hook_cases" -gt $((12 + rcheck_cases)) ]; then
  fail=$((fail + 1)); echo "FAIL real-hook cases: $real_hook_cases, want $((12 + rcheck_cases)) (12 + $rcheck_cases rchecks)"
fi
echo "git-guard real-hook cases: $real_hook_cases (12 + $rcheck_cases rchecks; env cases also on the real hook)"
total=$((pass + fail))
echo "git-guard tests: $total run, $pass passed, $fail failed"
[ "$total" -gt 0 ] && [ "$fail" -eq 0 ]
