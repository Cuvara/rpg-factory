#!/usr/bin/env bash
# run-checks.py state model, deterministically: a temp plugin copy whose registry gives the
# server.gateway module synthetic checks, run against a throwaway workspace.
set -uo pipefail
. "$(dirname "${BASH_SOURCE[0]}")/../scripts/lib/compat.sh"
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && { pwd -W 2>/dev/null || pwd; })"
TMP="$(mktemp_win)" || exit 1; [ -d "$TMP" ] || exit 1; trap 'rm -rf "$TMP"' EXIT
P="$TMP/plugin"; mkdir -p "$P"; cp -r "$ROOT/scripts" "$ROOT/.claude-plugin" "$P/"
RUNNER_SOURCE="${1:-${RUN_CHECKS_BASELINE:-}}"
if [ -n "$RUNNER_SOURCE" ]; then cp "$RUNNER_SOURCE" "$P/scripts/run-checks.py"; fi
WS="$TMP/work space"; S="$WS/rpg-mmo-server"; C="$WS/IndieRPGMMOAdventure"
mkdir -p "$S/backend/gateway" "$S/backend/shared" "$S/backend/deploy" "$C/ProjectSettings"; touch "$S/backend/TEAM.md" "$S/backend/gateway/x.go" "$S/backend/shared/s.go" "$S/backend/deploy/d.yaml" "$C/ProjectSettings/ProjectVersion.txt"
for r in "$S" "$C"; do git -C "$r" init -q -b develop; git -C "$r" -c user.email=t@t -c user.name=t add -A; git -C "$r" -c user.email=t@t -c user.name=t commit -qm init; done
jq --arg ws "$WS" '
  .workspace.root_default = $ws
  | .tools.nosuchtool = {candidates: ["no-such-tool-xyz"], version_args: "--version"}
  | (.modules[] | select(.id == "server.gateway")) |= (.tools = [] | .checks = {
      fast: [
        {id: "t-pass",     cwd: ".", run: "printf \"=== RUN TestA\\n--- PASS: TestA (0.00s)\\n--- PASS: TestB\\nok  x 0.1s\\n\"", parser: "go-test", evidence: "e"},
        {id: "t-zero",     cwd: ".", run: "echo \"ok  x [no test files]\"", parser: "go-test", evidence: "e"},
        {id: "t-fail",     cwd: ".", run: "echo \"--- FAIL: TestC\"; exit 1", parser: "go-test", evidence: "e"},
        {id: "t-skipall",  cwd: ".", run: "echo \"Passed!  - Failed:     0, Passed:     0, Skipped:     3, Total:     3\"", parser: "dotnet-test", evidence: "e"},
        {id: "t-dotnet",   cwd: ".", run: "echo \"Passed!  - Failed:     0, Passed:    12, Skipped:     1, Total:    13\"", parser: "dotnet-test", evidence: "e"},
        {id: "t-root",     cwd: ".", run: "test -f {plugin_root}/registry.json && echo \"OK: 1\"", parser: "regex:^OK: \\d+", evidence: "e"},
        {id: "t-needs",   cwd: ".", run: "echo should-not-run", evidence: "e", needs: ["t-fail"]},
        {id: "t-regex",    cwd: ".", run: "echo nothing-useful", parser: "regex:^OK: \\d+", evidence: "e"},
        {id: "t-elsewhere", cwd: "backend/deploy", run: "echo elsewhere", evidence: "e"},
        {id: "t-needs-ok", cwd: ".", run: "echo needs-ok", evidence: "e", needs: ["t-pass"]},
        {id: "t-needs-late", cwd: ".", run: "echo needs-late", evidence: "e", needs: ["t-late"]},
        {id: "t-late",     cwd: ".", run: "echo late-prereq", evidence: "e"},
        {id: "t-pollute",  cwd: ".", run: "touch leftover.txt", evidence: "e"},
        {id: "t-scoped",   cwd: "backend/gateway", run: "printf \"=== RUN TestS\\n--- PASS: TestS\\nok  s 0.1s\\n\"", parser: "go-test", evidence: "e"}
      ],
      extended: [
        {id: "t-ext", cwd: ".", run: "echo --- PASS: TestX", parser: "go-test", trigger: "always", evidence: "e"},
        {id: "t-isolated-pollute", cwd: ".", run: "touch isolated-leftover.txt", evidence: "e"},
        {id: "t-isolated-clean", cwd: ".", run: "echo clean", evidence: "e"},
        {id: "t-isolated-clean2", cwd: ".", run: "echo clean again", evidence: "e"},
        {id: "t-dirty-edit", cwd: ".", run: "echo edited >> backend/gateway/x.go", evidence: "e"},
        {id: "t-large-untracked", cwd: ".", run: "echo clean", evidence: "e"},
        {id: "t-timeout-tree", cwd: ".", run: "(sleep 60) & echo $! > child.pid; cat /proc/$!/winpid > child.winpid 2>/dev/null || true; date +%s%3N > child.spawned; wait", evidence: "e"},
        {id: "t-env", cwd: ".", run: "env | grep '^RPG_FACTORY_'; pwd", evidence: "e"}
      ],
      external: [{id: "t-ci", run: "CI job", evidence: "e"}]})
  | (.modules[] | select(.id == "server.gateway") | .checks.fast[0].run) as $tpass
  | (.modules[] | select(.id == "server.shared")) |= (.tools = [] | .checks = {
      fast: [{id: "t-dup", cwd: ".", run: $tpass, parser: "go-test", evidence: "other text, same command"}], extended: [], external: []})
  | (.modules[] | select(.id == "server.nakama")) |=(.tools = ["nosuchtool"] | .checks.fast = [{id: "t-tool", cwd: ".", run: "no-such-tool-xyz", evidence: "e"}])
' "$ROOT/registry.json" > "$P/registry.json"
export RPG_FACTORY_WORKSPACE="$WS" CLAUDE_PLUGIN_ROOT="$P" TMPDIR="$TMP" RPG_FACTORY_STATE_DIR="$TMP/state"
pass=0; fail=0
out=$(python3 -B "$P/scripts/run-checks.py" --repo server --paths backend/gateway/x.go --json); rc=$?
st() { jq -r --arg c "$1" '.results[] | select(.check == $c) | .state' <<<"$out" | head -1; }
expect() { local c="$1" e="$2" g; g=$(st "$c"); if [ "$g" = "$e" ]; then pass=$((pass + 1)); echo "PASS  $c -> $e"; else fail=$((fail + 1)); echo "FAIL  $c expected $e got ${g:-none}"; jq -c --arg c "$c" '.results[] | select(.check == $c) | {state,reason,counts}' <<<"$out"; fi; }
expect t-pass PASS
expect t-zero FAIL
expect t-fail FAIL
expect t-skipall FAIL
expect t-dotnet PASS
expect t-root PASS
if [ -n "$RPGF_WINDOWS" ]; then   # the plugin root as Windows reports it (C:\...): {plugin_root} must survive bash -c
  full="$out"
  out=$(CLAUDE_PLUGIN_ROOT="$(cygpath -w "$P")" python3 -B "$P/scripts/run-checks.py" --repo server --paths backend/gateway/x.go --only t-root --json)
  expect t-root PASS
  out="$full"
fi
expect t-needs BLOCKED
expect t-needs-ok PASS        # its prerequisite t-pass passed earlier in this run
expect t-needs-late BLOCKED   # its prerequisite t-late is listed after it: not PASS in this run yet
expect t-late PASS
expect t-regex FAIL
expect t-pollute FAIL
expect t-ext HUMAN_REQUIRED
expect t-ci HUMAN_REQUIRED
expect go-vet-integration BLOCKED   # dependent module dir absent: BLOCKED, never a crash
c=$(jq -r '.results[] | select(.check == "t-pass") | "\(.counts.passed)/\(.counts.discovered)"' <<<"$out")
[ "$c" = "2/2" ] && { pass=$((pass + 1)); echo "PASS  go-test counts 2/2"; } || { fail=$((fail + 1)); echo "FAIL  go-test counts $c"; }
c=$(jq -r '.results[] | select(.check == "t-dotnet") | "\(.counts.passed)/\(.counts.skipped)/\(.counts.total)"' <<<"$out")
[ "$c" = "12/1/13" ] && { pass=$((pass + 1)); echo "PASS  dotnet counts 12/1/13"; } || { fail=$((fail + 1)); echo "FAIL  dotnet counts $c"; }
jq -e '.results[] | select(.check == "t-pollute") | .reason | test("leftover.txt")' <<<"$out" >/dev/null && { pass=$((pass + 1)); echo "PASS  pollution names the leftover file"; } || { fail=$((fail + 1)); echo "FAIL  pollution reason"; }
[ $rc -eq 1 ] && { pass=$((pass + 1)); echo "PASS  exit 1 when a fast check fails"; } || { fail=$((fail + 1)); echo "FAIL  exit $rc"; }
ls "$TMP"/state/evidence/*/runs/server-*.json >/dev/null 2>&1 && { pass=$((pass + 1)); echo "PASS  run record written to the state root (outside the repo)"; } || { fail=$((fail + 1)); echo "FAIL  no run record"; }
lg=$(jq -r '.results[] | select(.check == "t-pass") | .log' <<<"$out")
grep -q -- "--- PASS: TestB" "$lg" 2>/dev/null && { pass=$((pass + 1)); echo "PASS  full log kept ($lg)"; } || { fail=$((fail + 1)); echo "FAIL  full log missing: $lg"; }
jq -e '.results[] | select(.check == "t-pass") | .identity.tree and .identity.head' <<<"$out" >/dev/null && { pass=$((pass + 1)); echo "PASS  result carries the tree identity"; } || { fail=$((fail + 1)); echo "FAIL  no identity"; }
okk() { pass=$((pass + 1)); echo "PASS  $1"; }; nok() { fail=$((fail + 1)); echo "FAIL  $1"; }
rm -f "$S/leftover.txt"
out=$(python3 -B "$P/scripts/run-checks.py" --repo server --paths backend/gateway/x.go --only t-isolated-pollute t-isolated-clean --approve t-isolated-pollute t-isolated-clean --json)
[ "$(jq -r '.results[] | select(.check == "t-isolated-pollute") | .state' <<<"$out")" = FAIL ] && okk "polluting check fails" || nok "polluting check state"
[ "$(jq -r '.results[] | select(.check == "t-isolated-clean") | .state' <<<"$out")" = PASS ] && okk "later clean check passes despite earlier leftover" || nok "later clean check was blamed"
rm -f "$S/isolated-leftover.txt"
out=$(python3 -B "$P/scripts/run-checks.py" --repo server --paths backend/gateway/x.go --only t-isolated-clean t-isolated-clean2 --approve t-isolated-clean t-isolated-clean2 --json)
[ "$(jq -r '[.results[] | select(.check | startswith("t-isolated-clean")) | .state] | all(. == "PASS")' <<<"$out")" = true ] && okk "sequential clean checks both pass" || nok "sequential clean checks failed"
cp "$S/backend/gateway/x.go" "$TMP/x.go.bak"
echo 'pre-existing dirty content' >> "$S/backend/gateway/x.go"
out=$(python3 -B "$P/scripts/run-checks.py" --repo server --paths backend/gateway/x.go --only t-dirty-edit --approve t-dirty-edit --json)
jq -e '.results[] | select(.check == "t-dirty-edit") | .state == "FAIL" and (.reason | test("backend/gateway/x.go"))' <<<"$out" >/dev/null && okk "edit to already-dirty path is detected" || nok "edit to already-dirty path missed"
cp "$TMP/x.go.bak" "$S/backend/gateway/x.go"
# A large untracked artifact is fingerprinted from one stat, without opening or hashing its contents.
dd if=/dev/zero of="$S/large-untracked.bin" bs=1M count=32 2>/dev/null
python3 -B - "$P/scripts/run-checks.py" "$S/large-untracked.bin" "$S" <<'PY'
import builtins, importlib.util, os, sys
runner, target, repo = sys.argv[1:]
spec = importlib.util.spec_from_file_location("runner_under_test", runner)
mod = importlib.util.module_from_spec(spec); spec.loader.exec_module(mod)
real_open = builtins.open
def guarded_open(file, *args, **kwargs):
    if os.path.normcase(os.path.abspath(os.fspath(file))) == os.path.normcase(os.path.abspath(target)):
        raise AssertionError("worktree_state read the large untracked file")
    return real_open(file, *args, **kwargs)
builtins.open = guarded_open
state = mod.worktree_state(repo)
assert "large-untracked.bin" in state
assert state["large-untracked.bin"].startswith("size=")
PY
[ $? -eq 0 ] && okk "large untracked file fingerprint does not read contents" || nok "large untracked file was read"
rm -f "$S/large-untracked.bin"
out=$(python3 -B "$P/scripts/run-checks.py" --repo server --paths backend/gateway/x.go --only t-env --approve t-env --json)
head=$(git -C "$S" rev-parse HEAD)
jq -e --arg ws "$WS" --arg repo "$S" --arg head "$head" '.results[] | select(.check == "t-env") | .state == "PASS" and (.output_tail | contains("work space") and contains("rpg-mmo-server") and contains("server") and contains($head))' <<<"$out" >/dev/null && okk "bash receives workspace, repo, repo key and head; cwd is correct" || { nok "environment contract"; jq -c '.results[] | select(.check == "t-env") | {state,reason,output_tail}' <<<"$out"; }
out=$(RPG_FACTORY_WORKSPACE="$TMP/missing workspace" python3 -B "$P/scripts/run-checks.py" --repo server --paths backend/gateway/x.go --only t-env --approve t-env --json)
jq -e '.results[] | select(.check == "t-env") | .state == "BLOCKED" and (.reason | contains("missing: workspace") and contains("bash="))' <<<"$out" >/dev/null && okk "missing workspace blocks the check and names what is missing" || nok "missing workspace did not block: $(jq -c '.results[] | select(.check == "t-env") | {state,reason}' <<<"$out")"
if [ -n "$RPGF_WINDOWS" ]; then
  python3 -B - "$P/scripts/run-checks.py" "$WS" "$(command -v bash)" <<'PY'
import importlib.util, sys, shutil
from unittest.mock import patch
spec = importlib.util.spec_from_file_location("runner_under_test", sys.argv[1])
mod = importlib.util.module_from_spec(spec); spec.loader.exec_module(mod)
real_which = shutil.which
shutil.which = lambda name: None if name == "cygpath" else real_which(name)
converted = mod.bash_env_path(sys.argv[2], sys.argv[3])
assert converted.startswith(sys.argv[2][:2] + "/") and "\\" not in converted, converted
with patch.object(mod.subprocess, "run", return_value=__import__("subprocess").CompletedProcess([], 0, "/mnt/c/Work Space", "")):
    assert mod.bash_env_path(r"C:\Work Space", "bash.exe", "wsl") == "/mnt/c/Work Space"
alias = __import__("os").path.join(__import__("os").environ.get("LOCALAPPDATA", ""), "Microsoft", "WindowsApps", "bash.exe")
mod._BASH_SELECTION = None
with patch.object(mod.os, "name", "nt"), patch.object(mod.shutil, "which", side_effect=lambda n: alias if n == "bash" else None), \
     patch.object(mod.os.path, "isfile", side_effect=lambda p: "WindowsApps" in str(p)), \
     patch.object(mod.subprocess, "run", return_value=__import__("subprocess").CompletedProcess([], 0, "Linux\n6.6-microsoft-standard-WSL2", "")):
    assert mod.select_bash() == (alias, "wsl")
env = mod.wsl_environment({"WSLENV": "EXISTING", "RPG_FACTORY_WORKSPACE": "/mnt/c/work space"})
assert all(n in env["WSLENV"].split(":") for n in ("RPG_FACTORY_WORKSPACE", "RPG_FACTORY_REPO_DIR", "RPG_FACTORY_REPO_KEY", "RPG_FACTORY_HEAD", "PYTHONDONTWRITEBYTECODE")), env
assert "/p" not in env["WSLENV"]
PY
  [ $? -eq 0 ] && okk "Git Bash and WSL path/environment probes pass" || nok "bash path/environment probe failed"
fi
# The Windows bash flavor probe is a process start like any other: one that fails to run under load must not turn
# the flavor into "unknown" (every check of the run would be BLOCKED); only repeated failures do, and they say why.
probe_out=$(python3 -B - "$P/scripts/run-checks.py" <<'PY' 2>&1
import importlib.util, subprocess, sys
from unittest.mock import patch
spec = importlib.util.spec_from_file_location("runner_under_test", sys.argv[1])
mod = importlib.util.module_from_spec(spec); spec.loader.exec_module(mod)
bash = mod.os.path.abspath("C:/Git/bin/bash.exe")
def probe(*answers):
    seq = list(answers)
    def run(*a, **k):
        x = seq.pop(0)
        if isinstance(x, BaseException): raise x
        return subprocess.CompletedProcess([], x[0], x[1], "")
    mod._BASH_SELECTION = None
    with patch.object(mod.os, "name", "nt"), patch.object(mod, "bash_candidates", return_value=[bash]), \
         patch.object(mod.os.path, "isfile", return_value=True), patch.object(mod.subprocess, "run", side_effect=run):
        return mod.select_bash(), mod.bash_diagnostics(), len(seq)
sel, diag, left = probe(subprocess.TimeoutExpired("bash", 10), (3221225794, ""), (0, "MINGW64_NT-10.0\n3.4.10"), (0, "unused"))
assert sel == (bash, "gitbash") and left == 1, (sel, diag, left)
sel, diag, left = probe(OSError("start failed"), (1, "fork: Resource temporarily unavailable"), (3221225794, ""), (0, "unused"))
assert sel == (bash, "unknown") and left == 1 and "start failed" in diag and "fork: Resource" in diag and "exit 3221225794" in diag, (sel, diag)
sel, diag, left = probe((0, "SomeOS\n1.0"), (0, "MINGW64"))
assert sel == (bash, "unknown") and left == 1, (sel, diag)  # a probe that ran is not retried: its answer stands
print("ok")
PY
)
[ "$probe_out" = ok ] && okk "bash flavor probe retries a failed start, keeps an answer that ran, and explains an unknown flavor" || nok "bash flavor probe: $probe_out"
# The timeout bound is graded on the runner's own record (spawn -> timeout -> tree verified gone),
# never on this script's wall clock: python start-up and git under machine load are not the property.
TIMEOUT_OK='.timeout | if type == "object" and .verified == true and ([.limit_s, .timed_out_after_s, .killed_after_s, .cleanup_grace_s] | all(type == "number"))
  then .timed_out_after_s >= .limit_s and .killed_after_s >= .timed_out_after_s and (.killed_after_s - .timed_out_after_s) <= .cleanup_grace_s else false end'
# Linux containers may have a PID 1 that never reaps orphans. Adopt and reap the
# fixture's killed descendants before the runner probes the group, so zombies
# cannot turn a successful kill into a false cleanup failure.
out=$(python3 -B - "$P/scripts/run-checks.py" --repo server --paths backend/gateway/x.go --only t-timeout-tree --approve t-timeout-tree --timeout 1 --json <<'PY'
import os, runpy, subprocess, sys, time
if sys.platform == "linux":
    import ctypes
    assert ctypes.CDLL(None, use_errno=True).prctl(36, 1, 0, 0, 0) == 0  # PR_SET_CHILD_SUBREAPER
    original_wait = subprocess.Popen.wait
    def reap_wait(self, *args, **kwargs):
        result = original_wait(self, *args, **kwargs)
        deadline = time.monotonic() + 1
        while time.monotonic() < deadline:
            try:
                pid, _ = os.waitpid(-self.pid, os.WNOHANG)
            except ChildProcessError:
                break
            if not pid:
                time.sleep(.01)
        return result
    subprocess.Popen.wait = reap_wait
sys.argv = sys.argv[1:]
runpy.run_path(sys.argv[0], run_name="__main__")
PY
)
trec=$(jq -c '.results[] | select(.check == "t-timeout-tree") | .timeout' <<<"$out")
# every t-timeout-tree failure prints what the runner returned: the graded result, else the raw output head
tdiag=$(jq -c '.results[] | select(.check == "t-timeout-tree") | {state, reason, exit, duration_s, timeout, output_tail}' <<<"$out" 2>/dev/null)
[ -n "$tdiag" ] || tdiag="no t-timeout-tree result; raw output: $(head -c 600 <<<"$out")"
jq -e '.results[] | select(.check == "t-timeout-tree") | '"$TIMEOUT_OK" <<<"$out" >/dev/null && okk "timeout tree killed after the limit and within the runner's cleanup grace ($trec)" || nok "timeout record outside limit/grace: $tdiag"
# Negative: a hung child the runner never manages to kill must not pass that bound (fake clock, no real wait).
neg=$(python3 -B - "$P/scripts/run-checks.py" <<'PY'
import importlib.util, json, subprocess, sys
from unittest.mock import patch
spec = importlib.util.spec_from_file_location("runner_under_test", sys.argv[1])
mod = importlib.util.module_from_spec(spec); spec.loader.exec_module(mod)
class Clock:
    now = 100.0
    def monotonic(self): return self.now
    def sleep(self, s): self.now += s
class Hung:
    pid = 4242; calls = 0
    def communicate(self, timeout=None):
        self.calls += 1
        if self.calls == 1:
            Clock.now += timeout
            raise subprocess.TimeoutExpired("bash", timeout)
        return "", None
    def wait(self, timeout=None): return 0
timing = {}
with patch.object(mod.procrun, "time", Clock()), patch.object(mod.os, "name", "posix"), \
     patch.object(mod.subprocess, "Popen", return_value=Hung()), \
     patch.object(mod.subprocess, "run", return_value=subprocess.CompletedProcess([], 1, "", "")), \
     patch.object(mod.procrun.signal, "SIGKILL", 9, create=True), \
     patch.object(mod.os, "killpg", side_effect=lambda pgid, sig: None, create=True):
    code, out, timed_out, cleanup = mod.procrun.run_check("sleep 60", ".", {}, 1, ("bash", "gitbash"), timing)
assert code == 124 and timed_out and cleanup.startswith("failed"), (code, timed_out, cleanup)
print(json.dumps({"timeout": mod.procrun.timeout_record(timing)}))
PY
)
if [ -n "$neg" ] && ! jq -e "$TIMEOUT_OK" <<<"$neg" >/dev/null; then okk "never-killed hung child fails the timeout bound ($neg)"; else nok "never-killed hung child passed the timeout bound: ${neg:-no record}"; fi
# Exercise the POSIX path on every host without starting real processes. The
# signal and verified record must survive every diagnostic-listing failure.
python3 -B - "$P/scripts/run-checks.py" <<'PY' && okk "POSIX timeout kill survives missing, slow, failing and malformed ps" || nok "POSIX timeout kill depended on ps"
import importlib.util, subprocess, sys
from unittest.mock import patch
spec = importlib.util.spec_from_file_location("runner_under_test", sys.argv[1])
mod = importlib.util.module_from_spec(spec); spec.loader.exec_module(mod)
class Hung:
    pid = 4242
    def __init__(self): self.calls = 0
    def communicate(self, timeout=None):
        self.calls += 1
        if self.calls == 1: raise subprocess.TimeoutExpired("bash", timeout)
        return "", None
    def wait(self, timeout=None): return 0
cases = [FileNotFoundError("ps"), subprocess.TimeoutExpired("ps", 3),
         subprocess.CompletedProcess([], 1, "", "failed"),
         subprocess.CompletedProcess([], 0, "malformed", ""),
         subprocess.CompletedProcess([], 0, "not-a-pid not-a-pgid", "")]
for listing in cases:
    for already_gone in (False, True):
        timing = {}
        effect = {"side_effect": listing} if isinstance(listing, Exception) else {"return_value": listing}
        signals = [ProcessLookupError(), ProcessLookupError()] if already_gone else [None, ProcessLookupError()]
        with patch.object(mod.os, "name", "posix"), \
             patch.object(mod.subprocess, "Popen", return_value=Hung()), \
             patch.object(mod.subprocess, "run", **effect), \
             patch.object(mod.procrun.signal, "SIGKILL", 9, create=True), \
             patch.object(mod.os, "killpg", side_effect=signals, create=True) as killpg:
            code, out, timed_out, cleanup = mod.procrun.run_check("sleep 60", ".", {}, 1, ("bash", "gitbash"), timing)
        assert code == 124 and timed_out and cleanup == "success" and timing["verified"], (listing, out)
        assert killpg.call_args_list[0].args == (4242, 9), killpg.call_args_list
        assert killpg.call_args_list[1].args == (4242, 0), killpg.call_args_list
PY
bad_records='{}
{"timeout":null}
{"timeout":{"limit_s":1,"timed_out_after_s":1.01,"killed_after_s":9.9,"cleanup_grace_s":3.5,"verified":true}}
{"timeout":{"limit_s":1,"timed_out_after_s":0.4,"killed_after_s":0.5,"cleanup_grace_s":3.5,"verified":true}}
{"timeout":{"limit_s":1,"timed_out_after_s":1.01,"killed_after_s":null,"cleanup_grace_s":3.5,"verified":false}}'
accepted=$(jq -c "select($TIMEOUT_OK)" <<<"$bad_records")
[ -z "$accepted" ] && okk "timeout bound rejects missing, late, early and unverified kill records" || nok "timeout bound accepted: $accepted"
[ "$(jq -r '.results[] | select(.check == "t-timeout-tree") | .state' <<<"$out")" = FAIL ] && jq -e '.results[] | select(.check == "t-timeout-tree") | .reason | test("(?i)timeout.*cleanup")' <<<"$out" >/dev/null && okk "timeout is a FAIL with cleanup diagnostics" || nok "timeout state/diagnostics: $tdiag"
# Under load bash can take longer than the 1 s limit to reach `echo $!`: the check is then killed before it writes
# child.pid and there is no grandchild pid to probe. That is a legitimate timeout as long as the runner's own record
# says the whole tree was verified gone; without a verified record a missing child.pid is a failure.
if [ -f "$S/child.pid" ]; then pid=$(cat "$S/child.pid"); kill -0 "$pid" 2>/dev/null && nok "timeout grandchild survived (pid $pid)" || okk "timeout grandchild was killed"
elif jq -e '.results[] | select(.check == "t-timeout-tree") | '"$TIMEOUT_OK" <<<"$out" >/dev/null; then okk "timeout check was killed before it wrote child.pid; the verified record covers its tree ($trec)"
else nok "timeout check did not create pid file: $tdiag"; fi
# Windows reuses PIDs fast under load, so a PID that is alive again is only our grandchild when its process
# started no later than the check's own timestamp taken after the spawn (child.spawned). A process at that PID that
# started later is a reuse: the grandchild had already died. No wall-clock bound; order only. Evidence on FAIL.
# One Win32_Process query decides, so a PID that exits between two observations cannot read as a survivor:
# gone (no process), unknown (query failed or no CreationDate) or the creation time in Unix ms. CreationDate is
# readable for every process; Get-Process StartTime is access denied for an elevated or other-user process.
winpid_state() { # <winpid>; prints gone | unknown | <creation epoch ms>
  local st
  st=$(powershell.exe -NoProfile -NonInteractive -Command "try { \$p = Get-CimInstance Win32_Process -Filter 'ProcessId=$1' -ErrorAction Stop; if (-not \$p) { 'gone' } elseif (\$p.CreationDate) { ([DateTimeOffset]\$p.CreationDate).ToUnixTimeMilliseconds() } else { 'unknown' } } catch { 'unknown' }" 2>/dev/null | tr -d '\r\n ')
  case "$st" in gone|unknown) echo "$st" ;; *[!0-9]*|'') echo unknown ;; *) echo "$st" ;; esac
}
winpid_survivor() { # <winpid> <spawned epoch ms>; 0 = the original process is still alive; prints the evidence
  local st; st=$(winpid_state "$1")
  echo "pid $1 state=$st; spawned_ms=$2"
  case "$st" in
    gone) return 1 ;;                  # no process at that PID: killed
    unknown) return 0 ;;               # cannot prove it is gone or reused, so it counts as a survivor
    *) [ "$st" -le "$2" ] ;;           # started no later than the spawn timestamp: the original; later: a reuse
  esac
}
if [ -s "$S/child.winpid" ]; then
  wpid=$(tr -d '\r\n ' < "$S/child.winpid"); spawned=$(tr -d '\r\n ' < "$S/child.spawned" 2>/dev/null)
  [ -n "$spawned" ] || spawned=$(date +%s%3N)   # check killed before its timestamp: anything started from now on is a reuse
  if ev=$(winpid_survivor "$wpid" "$spawned"); then nok "timeout Windows grandchild survived (pid $wpid): $ev"; else okk "timeout Windows grandchild was killed ($ev)"; fi
fi
if [ -e "/proc/$$/winpid" ]; then # Windows: the probe self-test runs even when the check was killed before child.winpid
  # the probe itself: a live process started before the timestamp is a survivor; one started after it is a PID reuse
  before=$(date +%s%3N); sleep 30 & bpid=$!; sleep 0.3; bw=$(tr -d '\r\n ' < "/proc/$bpid/winpid" 2>/dev/null); after=$(date +%s%3N)
  if [ -n "$bw" ]; then
    ev=$(winpid_survivor "$bw" "$after") && okk "pid probe flags a live grandchild ($ev)" || nok "pid probe missed a live grandchild: $ev"
    ev=$(winpid_survivor "$bw" "$((before - 1000))") && nok "pid probe took a reused pid for the grandchild: $ev" || okk "pid probe tells a reused pid from the grandchild ($ev)"
  else nok "pid probe self-test: no Windows pid for pid $bpid"; fi
  kill "$bpid" 2>/dev/null; wait "$bpid" 2>/dev/null
  # disappearance between observations: the process existed when its timestamp was taken and is gone at the query
  if [ -n "$bw" ]; then
    ev=$(winpid_survivor "$bw" "$after") && nok "pid probe took an exited process for a survivor: $ev" || okk "pid probe reads an exited process as killed ($ev)"
  fi
fi
# the decision on each probe state, with the CIM query stubbed (a PID that exits right before the query is 'gone')
probe_states=$(
  winpid_state() { echo "$STUB_STATE"; }
  for c in "gone 1000 1" "unknown 1000 0" "900 1000 0" "1000 1000 0" "1100 1000 1"; do
    set -- $c; STUB_STATE=$1
    ev=$(winpid_survivor 4242 "$2"); rc=$?
    [ "$rc" = "$3" ] && echo "ok $1" || echo "bad $1: rc=$rc want $3 ($ev)"
  done
)
grep -q '^bad' <<<"$probe_states" && nok "pid probe state decision: $(grep '^bad' <<<"$probe_states" | tr '\n' ';')" || okk "pid probe state decision: gone=killed, unknown=survivor, earlier/equal=survivor, later=reuse"
rm -f "$S/child.pid" "$S/child.winpid" "$S/child.spawned"
python3 -B "$ROOT/tests/fixtures/run-checks-cleanup-failure.py" "$P/scripts/run-checks.py" && okk "simulated timeout cleanup failure is reported" || nok "simulated cleanup failure was hidden"
out=$(python3 -B "$P/scripts/run-checks.py" --repo server --paths backend/gateway/x.go --only t-ext --approve t-ext --json)
expect t-ext PASS
out=$(python3 -B "$P/scripts/run-checks.py" --repo server --paths backend/nakama/main.go --json); rc=$?
expect t-tool NOT_AVAILABLE
out=$(python3 -B "$P/scripts/run-checks.py" --repo server --paths backend/gateway/x.go --only t-pass --json); rc=$?
[ $rc -eq 0 ] && { pass=$((pass + 1)); echo "PASS  exit 0 when every executed check passes"; } || { fail=$((fail + 1)); echo "FAIL  exit $rc with --only t-pass"; }

# ---- v0.4 evidence: --status grades stored evidence against the CURRENT tree, running nothing
sts() { python3 -B "$P/scripts/run-checks.py" --repo server --paths backend/gateway/x.go --status --json; }
sget() { jq -r --arg c "$1" '.checks[] | select(.check == $c) | .state' <<<"$sout" | head -1; }
sexp() { local g; g=$(sget "$1"); if [ "$g" = "$2" ]; then pass=$((pass + 1)); echo "PASS  status $1 -> $2 ($3)"; else fail=$((fail + 1)); echo "FAIL  status $1 expected $2 got ${g:-none} ($3)"; jq -c --arg c "$1" '.checks[] | select(.check == $c)' <<<"$sout"; fi; }
sout=$(sts); src=$?
sexp t-pass PASS "tree unchanged since the run"
sexp t-fail FAIL "a stored FAIL stays FAIL"
sexp t-needs NOT_RUN "declared, blocked, never executed"
sexp t-ci HUMAN_REQUIRED "external"
[ $src -eq 1 ] && { pass=$((pass + 1)); echo "PASS  --status exits 1 while a fast check is not PASS"; } || { fail=$((fail + 1)); echo "FAIL  --status exit $src"; }
[ -z "$(git -C "$S" status --porcelain)" ] && { pass=$((pass + 1)); echo "PASS  --status ran nothing in the repo"; } || { fail=$((fail + 1)); echo "FAIL  --status touched the repo"; }
echo "package x // edited" > "$S/backend/gateway/x.go"
sout=$(sts)
sexp t-pass STALE "tracked file edited after the PASS"
jq -e '.checks[] | select(.check == "t-pass") | .detail | test("working tree changed")' <<<"$sout" >/dev/null && { pass=$((pass + 1)); echo "PASS  STALE names the reason"; } || { fail=$((fail + 1)); echo "FAIL  STALE reason"; }
python3 -B "$P/scripts/run-checks.py" --repo server --paths backend/gateway/x.go --only t-pass --json >/dev/null
sout=$(sts); sexp t-pass PASS "re-run on the edited tree"
git -C "$S" -c user.email=t@t -c user.name=t commit -qam edit
sout=$(sts); sexp t-pass STALE "HEAD moved (commit) - identity includes HEAD"
touch "$S/new-untracked.txt"; python3 -B "$P/scripts/run-checks.py" --repo server --paths backend/gateway/x.go --only t-pass --json >/dev/null
rm -f "$S/new-untracked.txt"; sout=$(sts); sexp t-pass STALE "untracked file removed after the run"

# the identity covers the module's dependencies: gateway depends on shared -> a shared edit makes it STALE
python3 -B "$P/scripts/run-checks.py" --repo server --paths backend/gateway/x.go --only t-scoped --json >/dev/null
sout=$(sts); sexp t-scoped PASS "scoped check fresh"
echo "# unrelated" >> "$S/backend/deploy/d.yaml"; sout=$(sts); sexp t-scoped PASS "edit outside the check's dependency closure"
echo "package shared // dependency edit" > "$S/backend/shared/s.go"; sout=$(sts); sexp t-scoped STALE "edit in a module the check's module depends on"

# ---- 1.0.5 robustness
snap() { find "$TMP/state" -type f | sort; }
# --dry-run records nothing: no run record, no evidence, no log
before=$(snap); python3 -B "$P/scripts/run-checks.py" --repo server --paths backend/gateway/x.go --dry-run --json >/dev/null
[ "$before" = "$(snap)" ] && okk "--dry-run writes nothing to the state root" || nok "--dry-run wrote: $(diff <(echo "$before") <(snap) | head -5)"
# valid JSON of the wrong shape is no evidence: NOT_RUN, never a crash
EV=$(python3 -B -c "import sys; sys.path.insert(0, sys.argv[1]); import evidence; print(evidence.repo_dir_for(sys.argv[2], 'server', create=False))" "$P/scripts/lib" "$WS")
for bad in '{"identity":"x"}' '[1]' '{"identity":{"tree":"x"}}' '"str"' '{"identity":{},"state":7}'; do
  printf '%s' "$bad" > "$EV/server.gateway__t-pass.json"
  sout=$(sts 2>&1); src=$?
  if jq -e . >/dev/null 2>&1 <<<"$sout" && [ "$(sget t-pass)" = NOT_RUN ] && [ $src -le 1 ]; then okk "wrong-shape evidence $bad -> NOT_RUN, no crash"
  else nok "wrong-shape evidence $bad: rc=$src ${sout:0:200}"; fi
done
# a stored record is replaced atomically: a reader polling during 40 rewrites never sees a missing or half record
python3 -B "$ROOT/tests/fixtures/run-checks-evidence-race.py" "$P/scripts/lib" "$WS" && okk "evidence store vs concurrent reader: never a torn record" || nok "torn evidence record"
# log names are unique per run (same second, parallel) and only the newest 20 per check are kept
python3 -B "$ROOT/tests/fixtures/run-checks-log-prune.py" "$P/scripts/lib" "$WS" && okk "logs: unique per store, pruned to newest 20, latest log kept" || nok "log naming / pruning"
ls "$TMP"/state/evidence/*/runs/server-*-*-*.json >/dev/null 2>&1 && okk "run record names carry a unique suffix" || nok "run record name"
# the workspace key is the case-folded real path: C:/X and c:\x share evidence on Windows
if [ -n "$RPGF_WINDOWS" ]; then
  python3 -B - "$P/scripts/lib" "$WS" <<'PY'
import sys
sys.path.insert(0, sys.argv[1])
import fstate
w = sys.argv[2]
sys.exit(0 if fstate.workspace_key(w) == fstate.workspace_key(w.upper().replace('/', '\\')) else 1)
PY
  [ $? -eq 0 ] && okk "workspace key ignores case and slash style" || nok "workspace key is case-sensitive"
  sout=$(RPG_FACTORY_WORKSPACE="$(tr '[:lower:]' '[:upper:]' <<<"$WS")" sts); sexp t-scoped STALE "same evidence through an upper-cased RPG_FACTORY_WORKSPACE"
fi

# ---- truthful evidence (audit TC-EVIDENCE)
rc_of() { "$@" >"$TMP/rc.out" 2>&1; echo $?; }
# the scope covers the check's OWN module even when the check runs elsewhere (t-elsewhere: module gateway, cwd backend/deploy)
python3 -B "$P/scripts/run-checks.py" --repo server --paths backend/gateway/x.go --only t-elsewhere --json >/dev/null
sout=$(sts); sexp t-elsewhere PASS "check running outside its module, fresh"
echo "package x // own-module edit" > "$S/backend/gateway/x.go"; sout=$(sts)
sexp t-elsewhere STALE "edit in the check's own module path, outside its cwd"
# evidence recorded under an older (narrower) scope is STALE: the registry now gives the check another scope
EVF="$EV/server.gateway__t-elsewhere.json"
python3 -B "$P/scripts/run-checks.py" --repo server --paths backend/gateway/x.go --only t-elsewhere --json >/dev/null
jq '.scopes = ["backend/deploy"]' "$EVF" > "$EVF.tmp" && mv "$EVF.tmp" "$EVF"
sout=$(sts); sexp t-elsewhere STALE "record made with an older scope"
jq -e '.checks[] | select(.check == "t-elsewhere") | .detail | test("scope changed")' <<<"$sout" >/dev/null && okk "STALE names the scope change" || nok "scope-change reason"
# needs: a prerequisite skipped by --only does not count as passed
out=$(python3 -B "$P/scripts/run-checks.py" --repo server --paths backend/gateway/x.go --only t-needs-ok --json); rc=$?
expect t-needs-ok BLOCKED
jq -e '.results[] | select(.check == "t-needs-ok") | .reason | test("t-pass \\(SKIPPED\\)")' <<<"$out" >/dev/null && okk "BLOCKED names the prerequisite and its state" || nok "needs reason: $(jq -c '.results[] | select(.check == "t-needs-ok") | .reason' <<<"$out")"
[ $rc -eq 1 ] && okk "--only a check whose prerequisite was skipped: exit 1" || nok "--only t-needs-ok exit $rc"
out=$(python3 -B "$P/scripts/run-checks.py" --repo server --paths backend/gateway/x.go --only t-pass t-needs-ok --json)
expect t-needs-ok PASS
# two modules share one command (dedup): each gets a record for its OWN definition and identity
out=$(python3 -B "$P/scripts/run-checks.py" --repo server --paths backend/shared/s.go --only t-pass t-dup --json); rc=$?
expect t-pass PASS
expect t-dup PASS
[ $rc -eq 0 ] && okk "shared command: exit 0" || nok "shared command exit $rc"
sout=$(python3 -B "$P/scripts/run-checks.py" --repo server --paths backend/shared/s.go --status --json)
sexp t-pass PASS "first module of a shared command, right after the run"
sexp t-dup PASS "second module of a shared command (other evidence text), right after the run"
# a changed registry command: STALE in run-checks --status AND in factory-status
cp "$P/registry.json" "$TMP/registry.bak"
jq '(.modules[] | select(.id == "server.gateway") | .checks.fast[] | select(.id == "t-pass") | .run) += " # changed"' "$TMP/registry.bak" > "$P/registry.json"
sout=$(python3 -B "$P/scripts/run-checks.py" --repo server --paths backend/shared/s.go --status --json)
sexp t-pass STALE "registry changed the check command"
fs=$(python3 -B "$P/scripts/factory-status.py" --json 2>/dev/null)
jq -e '.evidence.server[] | select(.check == "server.gateway/t-pass") | .state == "STALE" and (.detail | test("definition changed"))' <<<"$fs" >/dev/null \
  && okk "factory-status: changed registry command -> STALE (same grade as run-checks --status)" || nok "factory-status grade: $(jq -c '.evidence.server[]? | select(.check == "server.gateway/t-pass")' <<<"$fs")"
jq -e '.evidence.server[] | select(.check == "server.shared/t-dup") | .state == "PASS"' <<<"$fs" >/dev/null \
  && okk "factory-status: unchanged check stays PASS" || nok "factory-status t-dup: $(jq -c '.evidence.server[]? | select(.check == "server.shared/t-dup")' <<<"$fs")"
cp "$TMP/registry.bak" "$P/registry.json"
# nothing verified is never a silent success: unknown names and outside paths are usage errors (exit 2)
RC="$P/scripts/run-checks.py"
# --paths of two domains (assetgen + vfx) in one call: exit 2 with a stderr message naming both domains and the split, never silent
A="$WS/game-authoring"; mkdir -p "$A/assetgen/runs" "$A/vfx/specs"; touch "$A/assetgen/runs/x.json" "$A/vfx/specs/y.json"
git -C "$A" init -q -b develop; git -C "$A" -c user.email=t@t -c user.name=t add -A; git -C "$A" -c user.email=t@t -c user.name=t commit -qm init
python3 -B "$RC" --repo authoring --paths assetgen/runs/x.json vfx/specs/y.json --dry-run >"$TMP/rc.out" 2>"$TMP/rc.err"; mrc=$?
[ "$mrc" = 2 ] && grep -q "assetgen" "$TMP/rc.err" && grep -q "vfx" "$TMP/rc.err" && grep -q "split the call" "$TMP/rc.err" \
  && okk "mixed assetgen + vfx --paths: exit 2 with a stderr message naming both domains" || nok "mixed domains: rc=$mrc $(tail -3 "$TMP/rc.err")"
python3 -B "$RC" --repo authoring --paths vfx/specs/y.json --dry-run >"$TMP/rc.out" 2>"$TMP/rc.err"; src=$?
[ "$src" != 2 ] && ! grep -q "more than one domain" "$TMP/rc.err" && okk "single-domain --paths is unchanged (no domain error)" || nok "single domain: rc=$src $(tail -3 "$TMP/rc.err")"
[ "$(rc_of python3 -B "$RC" --repo server --paths backend/gateway/x.go --tier bogus)" = 2 ] && grep -q "unknown --tier" "$TMP/rc.out" && okk "--tier bogus: exit 2" || nok "--tier bogus: $(cat "$TMP/rc.out" | tail -2)"
[ "$(rc_of python3 -B "$RC" --repo server --paths backend/gateway/x.go --only t-typo)" = 2 ] && grep -q "t-typo" "$TMP/rc.out" && okk "--only typo: exit 2" || nok "--only typo: $(tail -2 "$TMP/rc.out")"
[ "$(rc_of python3 -B "$RC" --repo server --paths backend/gateway/x.go --timeout abc)" = 2 ] && ! grep -q Traceback "$TMP/rc.out" && okk "--timeout abc: exit 2, no traceback" || nok "--timeout abc: $(tail -2 "$TMP/rc.out")"
mkdir -p "$TMP/elsewhere"; touch "$TMP/elsewhere/f.go"
for args in "--paths $TMP/elsewhere/f.go" "--paths $TMP/elsewhere/f.go --status" "--paths ../elsewhere/f.go"             "--paths backend/../../elsewhere/f.go" "--paths backend/gateway/x.go $TMP/elsewhere/f.go"; do
  # shellcheck disable=SC2086
  [ "$(rc_of python3 -B "$RC" --repo server $args)" = 2 ] && grep -q "outside the server checkout" "$TMP/rc.out" && okk "path outside the repo ($args): exit 2" || nok "outside path ($args): $(tail -2 "$TMP/rc.out")"
done
git -C "$S" worktree add -q "$TMP/wt-server" 2>/dev/null
# checks run in the checkout run-checks runs in: a file of another linked worktree is a usage error, not
# evidence from the wrong tree; from inside that worktree the same absolute path is fine
[ "$(rc_of python3 -B "$RC" --repo server --paths "$TMP/wt-server/backend/gateway/x.go" --dry-run)" = 2 ] && grep -q "another checkout of server" "$TMP/rc.out"   && okk "path in another linked worktree of the repo: exit 2, run from that worktree" || nok "worktree path from main checkout: $(tail -2 "$TMP/rc.out")"
out=$(cd "$TMP/wt-server" && python3 -B "$RC" --repo server --paths "$TMP/wt-server/backend/gateway/x.go" --dry-run --json); rc=$?
[ $rc -eq 0 ] && [ "$(st t-pass)" = SKIPPED ] && okk "path inside the worktree run-checks runs in routes like the repo path" || nok "worktree path from the worktree: rc=$rc t-pass=$(st t-pass)"
git -C "$S" worktree remove --force "$TMP/wt-server"
o=$(python3 -B "$RC" --repo server --paths backend/TEAM.md 2>&1); rc=$?
[ $rc -eq 0 ] && grep -q "none registered" <<<"$o" && okk "no check registered for the paths: says so (exit 0)" || nok "none registered: rc=$rc $o"
o=$(python3 -B "$RC" --repo server --paths backend/TEAM.md --status 2>&1)
grep -q "none registered" <<<"$o" && okk "--status: no check registered says so" || nok "--status none registered: $o"

python3 - "$ROOT/scripts/run-checks.py" <<'PY'
import importlib.util,sys
s=importlib.util.spec_from_file_location("runner",sys.argv[1]);m=importlib.util.module_from_spec(s);s.loader.exec_module(m)
cases=[
 ("FAIL FX-one-001 invalid schema\nPASS FX-two-001 valid schema\n", "FAIL"),
 ("HUMAN_REQUIRED FX-one-001 missing approval\n", "HUMAN_REQUIRED"),
 ("NOT_AVAILABLE FX-one-001 missing tool\n", "HUMAN_REQUIRED"),
 ("PASS FX-one-001 valid\nNOT_AVAILABLE FX-two-001 missing plugin\n", "HUMAN_REQUIRED"),
 ("PASS FX-one-001 valid\n", "PASS"),
 ("", "FAIL"),
]
for output,expected in cases:
 state,counts,reason=m.grade("artifact",0,output)
 assert state==expected,(output,state,expected)
 if "NOT_AVAILABLE" in output: assert "missing" in reason and counts["not_available"]==output.count("NOT_AVAILABLE")
print("PASS artifact result grading: fail dominance, human, unavailable, pass, and empty")
PY
if [ $? -eq 0 ]; then okk "artifact parser grades all result combinations"; else nok "artifact parser result grading"; fi
total=$((pass + fail)); echo "run-checks tests: $total run, $pass passed, $fail failed"
[ "$total" -gt 0 ] && [ "$fail" -eq 0 ]
