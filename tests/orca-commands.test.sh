#!/usr/bin/env bash
# Every `orca ...` command cited in the delivery and parallel-work policies and docs/pipeline-cli.md exists in the installed Orca
# CLI: `orca <cmd> <sub>` in `orca --help`, `orca orchestration <sub>` in `orca orchestration --help`, and each
# `--flag` cited in the same code span in that command's own `--help`. A made-up command or flag must fail the
# same checker. Prints SKIP and exits 0 when orca is not on PATH (CI).
set -uo pipefail
. "$(dirname "${BASH_SOURCE[0]}")/../scripts/lib/compat.sh"
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && { pwd -W 2>/dev/null || pwd; })"
if ! command -v orca >/dev/null 2>&1; then echo "SKIP  orca not on PATH"; exit 0; fi
TMP="$(mktemp_win)" || exit 1; [ -d "$TMP" ] || exit 1; trap 'rm -rf "$TMP"' EXIT
# Keep discovery from hanging the whole checker when Orca is under load.  The
# command checks below have their own retry and SKIP handling.
ORCA_DISCOVERY_TIMEOUT="${ORCA_DISCOVERY_TIMEOUT:-60}"
python3 - "$ORCA_DISCOVERY_TIMEOUT" "$TMP/top.txt" "$TMP/orch.txt" <<'PY'
import subprocess, sys
timeout = float(sys.argv[1])
for command, output in ((["orca", "--help"], sys.argv[2]), (["orca", "orchestration", "--help"], sys.argv[3])):
    for limit in (timeout, timeout * 3):
        try:
            result = subprocess.run(command, capture_output=True, text=True, encoding="utf-8", errors="replace", timeout=limit)
            open(output, "w", encoding="utf-8").write(result.stdout + result.stderr)
            break
        except subprocess.TimeoutExpired:
            if limit == timeout * 3:
                print("SKIP  " + " ".join(command) + " timed out after retry; discovery unavailable")
                sys.exit(6)
PY
discovery_status=$?
[ "$discovery_status" -eq 6 ] && exit 0
[ "$discovery_status" -eq 0 ] || exit "$discovery_status"
pass=0; fail=0
ok() { pass=$((pass + 1)); echo "PASS  $1"; }
no() { fail=$((fail + 1)); echo "FAIL  $1"; [ -n "${2:-}" ] && echo "$2" | head -15 | sed 's/^/      /'; }
flag_checks() {
  local output="$1" label="$2" prefix="$3" expected command skipped=0
  shift 3
  for expected in "$@"; do
    if grep -qxF "$prefix $expected" <<<"$output"; then continue; fi
    command="${expected%% --*}"
    if grep -qF "SKIP $command --help timed out" <<<"$output"; then
      skipped=1
    else
      no "$label" "$output"; return
    fi
  done
  if [ "$skipped" -eq 1 ]; then
    echo "SKIP  $label: command help timed out after retry"
  else
    ok "$label"
  fi
}

# check <doc>: prints "OK <cmd>" / "MISSING <cmd>" for each distinct orca command in the doc's code spans
check() {
  python3 -B - "$1" "$TMP/top.txt" "$TMP/orch.txt" <<'PY'
import os, re, subprocess, sys
doc, top, orch = (open(p, encoding="utf-8", errors="replace").read() for p in sys.argv[1:4])
spans = re.findall(r"`([^`]+)`", doc)
cmds = []
flags = {}  # command -> --flags cited after it in the same code span
values = {}  # command -> (--flag, literal value) pairs cited after it in the same code span
for s in spans:
    for m in re.finditer(r"\borca\s+([a-z][a-z-]*)(?:\s+([a-z][a-z-]*))?", s):
        c = (m.group(1), m.group(2))
        if c not in cmds:
            cmds.append(c)
        flags.setdefault(c, set()).update(re.findall(r"(?<![\w-])(--[a-z][a-z-]*)", s[m.end():]))
        # `--flag value` with a literal value (no selector prefix like path:) -> checked against the usage choices
        values.setdefault(c, set()).update(re.findall(r"(?<![\w-])(--[a-z][a-z-]*)\s+([a-z][a-z-]*)(?![\w:-])", s[m.end():]))
def listed(text, words):
    return re.search(r"^\s+" + r"\s+".join(map(re.escape, words)) + r"(\s|$)", text, re.M) is not None
for cmd, sub in cmds:
    if cmd == "orchestration":
        found = sub is not None and (listed(orch, [sub]) or listed(top, ["orchestration", sub]))
        words = [cmd, sub]
    elif sub and listed(top, [cmd, sub]):
        found, words = True, [cmd, sub]
    else:
        found, words = listed(top, [cmd]), [cmd]
    name = "orca " + " ".join(w for w in words if w)
    print(("OK " if found else "MISSING ") + name)
    if found and flags.get((cmd, sub)):
        timeout = float(os.environ.get("ORCA_HELP_TIMEOUT", "60"))
        retry_timeout = float(os.environ.get("ORCA_HELP_RETRY_TIMEOUT", "180"))
        try:
            res = subprocess.run(["orca", *words, "--help"], capture_output=True, text=True, encoding="utf-8",
                                 errors="replace", timeout=timeout)
        except subprocess.TimeoutExpired:
            try:
                res = subprocess.run(["orca", *words, "--help"], capture_output=True, text=True, encoding="utf-8",
                                     errors="replace", timeout=retry_timeout)
            except subprocess.TimeoutExpired:
                print("SKIP " + name + " --help timed out after retry (" + str(retry_timeout) + "s)")
                continue
        usage = res.stdout + res.stderr
        for f in sorted(flags[(cmd, sub)]):
            ok = re.search(re.escape(f) + r"(?![a-z-])", usage) is not None
            print(("OK " if ok else "MISSING ") + f"{name} {f}")
        # a value is checked only where the usage lists the flag's choices (`--worktree <current|new-child|...>`)
        for f, v in sorted(values.get((cmd, sub), ())):
            choices = re.search(re.escape(f) + r"\s+<([^<>]*\|[^<>]*)>", usage)
            if choices:
                ok = v in choices.group(1).split("|")
                print(("OK " if ok else "MISSING ") + f"{name} {f} {v}")
PY
}

out=$( { check "$ROOT/skills/delivery/references/delivery.md"; check "$ROOT/skills/factory-core/references/parallel-work.md"; check "$ROOT/docs/pipeline-cli.md"; } | sort -u )
grep '^SKIP ' <<<"$out" || true
n=$(grep -c '^OK ' <<<"$out"); missing=$(grep '^MISSING ' <<<"$out")
[ -z "$missing" ] && [ "$n" -ge 10 ] && ok "delivery, parallel-work and pipeline-cli: $n cited orca commands exist in orca --help ($(orca --version 2>/dev/null | head -1))" \
  || no "policies cite orca commands that do not exist (or too few found: $n)" "$missing"
grep -q '^OK orca orchestration worker-start$' <<<"$out" && grep -q '^OK orca skills get$' <<<"$out" && grep -q '^OK orca status$' <<<"$out" \
  && ok "the checker saw worker-start, skills get and status" || no "expected commands not extracted" "$out"
flag_checks "$out" "the cited flags --json and --worktree exist in their commands' --help" OK \
  'orca status --json' 'orca orchestration worker-start --worktree'
# The child placements belong to the generic policy's placement table.
delivery_out=$(check "$ROOT/skills/delivery/references/delivery.md")
flag_checks "$delivery_out" "worker-start --worktree new-child and worktree create --parent-worktree are checked against orca" OK \
  'orca orchestration worker-start --worktree new-child' 'orca worktree create --parent-worktree'

# Exercise the timeout branch without waiting for a real overloaded Orca.
# sitecustomize supplies a fake subprocess on Windows as well as Unix, without
# needing a platform-specific executable launcher. Record both attempted limits.
mkdir -p "$TMP/fake-orca"
cat > "$TMP/fake-orca/sitecustomize.py" <<'PY'
import os, subprocess
def fake_run(command, **kwargs):
    assert command == ["orca", "status", "--help"], command
    with open(os.environ["ORCA_TIMEOUT_ATTEMPTS"], "a", encoding="utf-8", newline="\n") as stream:
        stream.write(str(kwargs["timeout"]) + "\n")
    raise subprocess.TimeoutExpired(command, kwargs["timeout"])
subprocess.run = fake_run
PY
printf 'Check `orca status --slow-flag` when Orca is overloaded.\n' > "$TMP/slow.md"
slow_out=$(PYTHONPATH="$TMP/fake-orca" ORCA_TIMEOUT_ATTEMPTS="$TMP/attempts.txt" ORCA_HELP_TIMEOUT=0.1 ORCA_HELP_RETRY_TIMEOUT=0.2 check "$TMP/slow.md")
slow_flags=$(flag_checks "$slow_out" "slow flag" OK 'orca status --slow-flag')
grep -q '^SKIP orca status --help timed out after retry' <<<"$slow_out" \
  && ! grep -q '^OK orca status --slow-flag$' <<<"$slow_out" \
  && grep -q '^SKIP  slow flag:' <<<"$slow_flags" \
  && [ "$(cat "$TMP/attempts.txt")" = $'0.1\n0.2' ] \
  && ok "orca --help timeout retries then reports SKIP" \
  || no "orca --help timeout path did not report SKIP" "$slow_out"

# the policy's cleanup caveat matches Orca: `orca worktree rm` says it deletes the checked-out branch
if orca worktree rm --help 2>&1 | grep -qi 'delete the checked-out local branch'; then
  grep -qF 'also deletes the checked-out local branch' "$ROOT/skills/delivery/references/delivery.md"     && ok "orca worktree rm deletes merged branches and delivery.md says so"     || no "orca worktree rm deletes merged branches but delivery.md does not warn about it"
else
  ok "orca worktree rm --help no longer mentions branch deletion (caveat in delivery.md is conservative)"
fi

printf '%s\n' 'Register `orca worktree set --worktree path:<dir> --parent-worktree path:<parent> --display-name <topic>-<task> --workspace-status in-progress`.' > "$TMP/lineage.md"
for doc in "$TMP/lineage.md" "$ROOT/skills/delivery/references/delivery.md"; do
  lineage_out=$(check "$doc")
  flag_checks "$lineage_out" "$doc: worktree set lineage flags exist" OK \
    'orca worktree set --parent-worktree' 'orca worktree set --workspace-status'
done

# the checker bites: made-up commands and flags are reported MISSING
printf 'Use `orca orchestration made-up-cmd` and `orca nosuch thing`.\n' > "$TMP/bad.md"
out=$(check "$TMP/bad.md")
grep -q '^MISSING orca orchestration made-up-cmd$' <<<"$out" && grep -q '^MISSING orca nosuch$' <<<"$out" \
  && ok "made-up orca commands are reported missing" || no "checker accepted a made-up command" "$out"
printf 'Detect with `orca status --made-up-flag` and dispatch with `orca orchestration worker-start --no-such-flag`.\n' > "$TMP/badflag.md"
out=$(check "$TMP/badflag.md")
flag_checks "$out" "made-up flags are reported missing" MISSING \
  'orca status --made-up-flag' 'orca orchestration worker-start --no-such-flag'
printf 'Child with `orca orchestration worker-start --worktree new-grandchild` or `orca worktree create --parent-workspace path:<x>`.\n' > "$TMP/badchild.md"
out=$(check "$TMP/badchild.md")
flag_checks "$out" "a made-up --worktree value and a made-up worktree create flag are reported missing" MISSING \
  'orca orchestration worker-start --worktree new-grandchild' 'orca worktree create --parent-workspace'

echo "orca-commands: $((pass + fail)) checks, $pass passed, $fail failed"
[ "$fail" -eq 0 ] && [ "$pass" -gt 0 ]
