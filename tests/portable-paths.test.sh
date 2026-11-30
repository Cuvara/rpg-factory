#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TMP="$(mktemp -d "${RPG_FACTORY_STATE_DIR:-${TMPDIR:-/tmp}}/portable-paths.XXXXXX")"
trap 'rm -rf "$TMP"' EXIT
mkdir -p "$TMP/tests/fixtures" "$TMP/docs/plans" "$TMP/.github"
git -C "$TMP" init -q
CHECK="$ROOT/scripts/checks/portable-paths.py"
printf '{"workspace":{"root_default":"/home/workspaceowner/project"}}\n' > "$TMP/registry.json"
: > "$TMP/tests/fixtures/portable-paths-allow.txt"
python3 - "$TMP" <<'PY'
from pathlib import Path
import sys
root = Path(sys.argv[1])
s = '/'
b = chr(92)
home = 'Users'
name = 'alice'
bad = [
    'C:' + s + home + s + name + s + 'repo',
    'C:' + b + home + b + name + b + 'repo',
    'C:' + b*2 + home + b*2 + name + b*2 + 'repo',
    s + 'c' + s + home + s + name,
    s + 'mnt' + s + 'c' + s + home + s + name,
    s + 'home' + s + name,
    s + home + s + name,
    'C:' + s + home + s + name + s + 'AppData' + s + 'Local',
    'C:' + s + home + s + name + s + 'AppData' + s + 'Roaming',
    'C:' + s + home + s + name + s + 'AppData' + s + 'LocalLow',
    'C:' + s + 'tmp' + s + 'repo',
    'D:' + b + 'temp' + b + 'repo',
    'E:' + b*2 + 'tmp' + b*2 + 'repo',
]
good = ['%APPDATA%', '%USERPROFILE%', '$HOME', '${HOME}', '~', '$env:LOCALAPPDATA',
        'https://example.org/home/alice/repo', 'http://example.org/Users/alice',
        '/home/workspaceowner/project/child', '/home/', '/Users/']
good += ['C:' + s + home + s + n + s + 'repo' for n in
         ['person', 'example', 'user', 'username', 'name', 'me', 'you', 'someone',
          'x', '<name>', '<user>', '{user}', '$USER', '...']]
(root / 'bad.txt').write_text('\n'.join([bad[0] + ' # marker'] + bad[1:]) + '\n', encoding='utf-8')
runners = ['runner', 'runneradmin', 'RUNNER~1']
runner_paths = '\n'.join(s + 'home' + s + n + s + 'repo' for n in runners) + '\n'
(root / '.github/runner.txt').write_text(runner_paths, encoding='utf-8')
(root / 'runner.txt').write_text(runner_paths, encoding='utf-8')
(root / 'binary.dat').write_bytes(b'\0' + bad[0].encode('utf-8'))
(root / 'non-utf8.dat').write_bytes(b'\xff' + bad[0].encode('utf-8'))
(root / 'good.txt').write_text('\n'.join(good) + '\n', encoding='utf-8')
(root / 'docs/plans/skip.md').write_text(bad[0] + '\n', encoding='utf-8')
PY
git -C "$TMP" add .
report=$(python3 -B "$CHECK" --root "$TMP" --report)
for n in {1..13}; do
  [[ "$report" == *"bad.txt:$n: "* ]] || { echo "FAIL missing bad line $n: $report"; exit 1; }
done
[[ "$report" != *"good.txt:"* && "$report" != *"docs/plans/skip.md:"* ]] || { echo "FAIL allowed input: $report"; exit 1; }
for n in {1..3}; do
  [[ "$report" == *"runner.txt:$n: "* ]] || { echo "FAIL missing runner line $n: $report"; exit 1; }
done
[[ "$report" != *".github/runner.txt:"* && "$report" != *"binary.dat:"* && "$report" != *"non-utf8.dat:"* ]] || { echo "FAIL skipped or allowed input: $report"; exit 1; }
set +e
python3 -B "$CHECK" --root "$TMP" --enforce >/dev/null
rc=$?
set -e
[[ $rc -eq 1 ]] || { echo "FAIL enforce finding exit $rc"; exit 1; }
printf 'bad.txt # Fixture deliberately contains paths.\nrunner.txt # Fixture exercises runner names.\n' > "$TMP/tests/fixtures/portable-paths-allow.txt"
python3 -B "$CHECK" --root "$TMP" --enforce >/dev/null
printf 'bad.txt:AppData # Suppress only application data.\n' > "$TMP/tests/fixtures/portable-paths-allow.txt"
report=$(python3 -B "$CHECK" --root "$TMP")
[[ "$report" != *"bad.txt:8:"* && "$report" == *"bad.txt:1:"* ]] || { echo "FAIL regex allowlist: $report"; exit 1; }
printf 'bad.txt:repo # marker # Suppress a pattern containing a comment delimiter.\n' > "$TMP/tests/fixtures/portable-paths-allow.txt"
report=$(python3 -B "$CHECK" --root "$TMP")
[[ "$report" != *"bad.txt:1:"* && "$report" == *"bad.txt:2:"* ]] || { echo "FAIL regex containing delimiter: $report"; exit 1; }
printf 'bad.txt\n' > "$TMP/tests/fixtures/portable-paths-allow.txt"
set +e
python3 -B "$CHECK" --root "$TMP" >/dev/null 2>&1
rc=$?
set -e
[[ $rc -eq 2 ]] || { echo "FAIL invalid allowlist exit $rc"; exit 1; }
printf 'bad.txt # Fixture deliberately contains paths.\nrunner.txt # Fixture exercises runner names.\n' > "$TMP/tests/fixtures/portable-paths-allow.txt"
printf '{"workspace":{"root_default":"/home/anotherowner/project"}}\n' > "$TMP/registry.json"
set +e
report=$(python3 -B "$CHECK" --root "$TMP" --enforce)
rc=$?
set -e
[[ $rc -eq 1 && "$report" == *"good.txt:9:"* ]] || { echo "FAIL changed workspace: $report"; exit 1; }
# A drive-based registry default permits each platform spelling and descendants.
python3 - "$TMP" <<'PYCODE'
from pathlib import Path
import json, sys
root = Path(sys.argv[1])
slash = '/'
backslash = chr(92)
base = 'Users' + slash + 'workspaceowner' + slash + 'project'
(root / 'registry.json').write_text(json.dumps({'workspace': {'root_default': 'C:' + slash + base}}))
(root / 'good.txt').write_text('\n'.join(['C:' + slash + base + slash + 'child',
    'C:' + backslash + base.replace(slash, backslash) + backslash + 'child',
    slash + 'c' + slash + base + slash + 'child',
    slash + 'mnt' + slash + 'c' + slash + base + slash + 'child']) + '\n')
PYCODE
python3 -B "$CHECK" --root "$TMP" --enforce >/dev/null
# The workspace from RPG_FACTORY_WORKSPACE reaches native git in this platform's form: Windows Python started
# without Git Bash's conversion (PowerShell, Orca, MSYS_NO_PATHCONV=1) gets the Git Bash spelling literally.
# env and nt are explicit, so the case does not depend on the host OS, its tools or home directory.
python3 -B - "$ROOT/scripts/lib" <<'PYCODE'
import sys
sys.path.insert(0, sys.argv[1])
import workspace
cases = [('/c/ws', True, 'C:/ws'), ('/mnt/c/ws', True, 'C:/ws'), ('C:/ws', True, 'C:/ws'),
         ('/c/ws', False, '/c/ws'), ('/mnt/c/ws', False, '/mnt/c/ws'), ('C:/ws', False, 'C:/ws')]
for value, nt, want in cases:
    got = workspace.default_workspace(env={'RPG_FACTORY_WORKSPACE': value}, nt=nt)
    if got != want:
        sys.exit(f'FAIL default_workspace env {value!r} nt={nt}: {got!r}, want {want!r}')
PYCODE
echo 'PASS portable-paths fixture and workspace env cases'
