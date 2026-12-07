#!/usr/bin/env bash
# release-check.py on a throwaway plugin repo with a local bare "origin" (no network): the pre-tag gate and
# --verify-tag. Never touches this checkout's tags or remotes.
set -uo pipefail
. "$(dirname "${BASH_SOURCE[0]}")/../scripts/lib/compat.sh"
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && { pwd -W 2>/dev/null || pwd; })"
RC="$ROOT/scripts/release-check.py"
TMP="$(mktemp_win)" || exit 1; [ -d "$TMP" ] || exit 1; trap 'rm -rf "$TMP"' EXIT
R="$TMP/repo"; O="$TMP/origin.git"
gc() { git -C "$R" -c user.email=t@t -c user.name=t "$@"; }
sync() { gc add -A; gc commit -qm "$1"; gc push -q origin main 2>/dev/null; gc fetch -q origin; }
pass=0; fail=0
# expect <name> <rc> <grep-regex|-> <args...>: exit code and (optionally) a line of the combined output
expect() {
  local name="$1" want="$2" pat="$3"; shift 3
  local out rc; out=$(python3 -B "$RC" --repo "$R" "$@" 2>&1); rc=$?
  if [ "$rc" = "$want" ] && { [ "$pat" = - ] || grep -qE -- "$pat" <<<"$out"; }; then pass=$((pass + 1)); echo "PASS  $name"
  else fail=$((fail + 1)); echo "FAIL  $name (rc=$rc, want $want, pattern '$pat')"; sed 's/^/      /' <<<"$out"; fi
}

mkdir -p "$R/.claude-plugin"
echo "2.1.0" > "$R/VERSION"
echo '{"name":"rpg-factory","version":"2.1.0"}' > "$R/.claude-plugin/plugin.json"
echo '{"name":"rpg-factory","plugins":[{"name":"rpg-factory","source":"./","version":"2.1.0"}]}' > "$R/.claude-plugin/marketplace.json"
printf '# rpg-factory\n\nVersion 2.1.0 (see `VERSION`). Tags and releases ...\n' > "$R/README.md"
printf '# Changelog\n\n## [Unreleased]\n\n## [2.1.0] - 2026-10-22\n\n### Fixed\n- **Thing.** Fixed it.\n\n## [2.0.0] - 2026-10-01\n\n- Old.\n' > "$R/CHANGELOG.md"
git init -q -b main "$R"; gc add -A; gc commit -qm "chore(release): 2.1.0"
git init -q --bare "$O"; gc remote add origin "$O"; gc push -q origin main 2>/dev/null; gc fetch -q origin

echo "-- before tagging"
expect "ready: merge commit on main == origin/main, clean, no tag (offline)" 0 "release-check v2.1.0: PASS" --no-remote
expect "ready: also against origin (local bare remote, ls-remote)" 0 "OK +HEAD == main on origin"
notes=$(python3 -B "$RC" --repo "$R" --no-remote --notes 2>/dev/null); rc=$?
if [ $rc -eq 0 ] && [ "$(head -1 <<<"$notes")" = "### Fixed" ] && grep -q '^- \*\*Thing.\*\* Fixed it.$' <<<"$notes" && ! grep -qE '^(OK|FAIL|release-check)|2\.0\.0|Old' <<<"$notes"; then
  pass=$((pass + 1)); echo "PASS  --notes prints only the 2.1.0 section body on stdout"
else fail=$((fail + 1)); echo "FAIL  --notes (rc=$rc): $notes"; fi

echo "-- release notes over GitHub's body limit"
# notes_run <tag> <args...>: release-check --notes, stdout to $TMP/<tag>.out and stderr to $TMP/<tag>.err
# (CR stripped: Python on Windows writes CRLF to a redirected stdout); exit code in $nrc.
notes_run() {
  local t="$1"; shift
  python3 -B "$RC" --repo "$R" "$@" >"$TMP/$t.raw" 2>"$TMP/$t.errraw"; nrc=$?
  tr -d '\r' <"$TMP/$t.raw" >"$TMP/$t.out"; tr -d '\r' <"$TMP/$t.errraw" >"$TMP/$t.err"
}
# verdict <name> <condition-status> <tag>: count it; on FAIL show the head of stdout and stderr
verdict() {
  if [ "$2" = 0 ]; then pass=$((pass + 1)); echo "PASS  $1"
  else fail=$((fail + 1)); echo "FAIL  $1 (rc=$nrc)"; head -c 2000 "$TMP/$3.out" | sed 's/^/      out: /'; sed 's/^/      err: /' "$TMP/$3.err"; fi
}
nchars() { python3 -B -c 'import sys; print(len(open(sys.argv[1], encoding="utf-8").read()))' "$1" | tr -d '\r'; }
# big_changelog <summary|""> [entries]: a 2.1.0 section (summary paragraph, then ### Added with <entries> lines,
# default 1500: over 125000 characters; 1040: between 120000 and 125000), 2.0.0 after it
big_changelog() {
  python3 -B -c '
import sys
summary, path, count = sys.argv[1], sys.argv[2], int(sys.argv[3])
lines = ["# Changelog", "", "## [Unreleased]", "", "## [2.1.0] - 2026-10-22", ""]
if summary:
    lines += [summary, ""]
lines += ["### Added"] + ["- **Entry %d.** %s" % (i, "x" * 100) for i in range(count)]
lines += ["", "## [2.0.0] - 2026-10-01", "", "- Old.", ""]
open(path, "w", encoding="utf-8", newline="\n").write("\n".join(lines))
' "$1" "$R/CHANGELOG.md" "${2:-1500}"
}
FORM_SHORT='^notes: short body [(]section [0-9]+ characters, limit 125000, budget 120000[)]'
NOLINK='Full release notes: the `## [2.1.0]` section of CHANGELOG.md at tag v2.1.0 and the attached file `rpg-factory-2.1.0-notes.md`'
LINK='Full release notes: the [2.1.0] section of [CHANGELOG.md at v2.1.0](https://github.com/Acme/demo-plugin/blob/v2.1.0/CHANGELOG.md) and the attached file `rpg-factory-2.1.0-notes.md`'
# short_ok <tag> <pointer-prefix>: rc 0, stdout <= 120000 characters, summary / blank / pointer, no ### Added, stderr form line
short_ok() {
  local n; n=$(nchars "$TMP/$1.out")
  [ "$nrc" = 0 ] && [ "$n" -le 120000 ] && [ "$(wc -l <"$TMP/$1.out" | tr -d ' ')" = 3 ] \
    && [ "$(sed -n 1p "$TMP/$1.out")" = "Big release summary." ] && [ -z "$(sed -n 2p "$TMP/$1.out")" ] \
    && sed -n 3p "$TMP/$1.out" | grep -qF -- "$2" && ! grep -q '^### Added' "$TMP/$1.out" \
    && grep -qE -- "$FORM_SHORT" "$TMP/$1.err" \
    && [ "$(grep -oE 'section [0-9]+ characters' "$TMP/$1.err" | grep -oE '[0-9]+')" -gt 120000 ]
}
cp "$R/CHANGELOG.md" "$TMP/changelog.small"

notes_run small --no-remote --notes
[ "$nrc" = 0 ] && [ "$(cat "$TMP/small.out")" = "$(printf '### Fixed\n- **Thing.** Fixed it.')" ] \
  && grep -qE '^notes: full section [(][0-9]+ characters[)]$' "$TMP/small.err" && ! grep -q '^notes: short body' "$TMP/small.err"
verdict "a section under the limit prints unchanged; stderr says full section" $? small

big_changelog "Big release summary."; sync big-notes
notes_run local --no-remote --notes
short_ok local "$NOLINK" && ! grep -q 'https://' "$TMP/local.out" \
  && sed -n 3p "$TMP/local.out" | grep -qF "over GitHub's 125000-character release body limit"
verdict "over the limit, origin not GitHub: summary + the section named without a link + the attached file" $? local

gc remote set-url origin https://github.com/Acme/demo-plugin.git
notes_run https --no-remote --notes; short_ok https "$LINK"
verdict "over the limit, https origin: github.com blob link at the tag" $? https
gc remote set-url origin git@github.com:Acme/demo-plugin.git
notes_run ssh --no-remote --notes; short_ok ssh "$LINK"
verdict "over the limit, ssh origin: the same github.com blob link" $? ssh
gc remote set-url origin "$O"

notes_run file --no-remote --notes --notes-file "$TMP/full-notes.md"
python3 -B -c '
import sys
cl = open(sys.argv[1], encoding="utf-8", newline="").read().split("\n")
start = next(i for i, l in enumerate(cl) if l.startswith("## [2.1.0]")) + 1
end = next(i for i in range(start, len(cl)) if cl[i].startswith("## "))
want = "\n".join(cl[start:end]).strip("\n") + "\n"
got = open(sys.argv[2], encoding="utf-8", newline="").read()
sys.exit(0 if got == want and "### Added" in got else 1)
' "$R/CHANGELOG.md" "$TMP/full-notes.md" \
  && [ "$nrc" = 0 ] && sed -n 3p "$TMP/file.out" | grep -qF 'and the attached file `full-notes.md`' \
  && grep -qE -- "$FORM_SHORT" "$TMP/file.err" && grep -qE 'full notes written to .*full-notes\.md$' "$TMP/file.err"
verdict "--notes-file writes the full section; the pointer and stderr name that file" $? file

big_changelog ""; sync big-notes-nosummary
notes_run nosum --no-remote --notes
[ "$nrc" = 0 ] && [ "$(wc -l <"$TMP/nosum.out" | tr -d ' ')" = 1 ] && grep -qF -- "$NOLINK" "$TMP/nosum.out" \
  && grep -qE -- "$FORM_SHORT" "$TMP/nosum.err"
verdict "over the limit, no summary paragraph: stdout is only the pointer line" $? nosum

# section length from the stderr form line; stdout length without print()'s final newline
secchars() { grep -oE 'section [0-9]+ characters' "$TMP/$1.err" | grep -oE '[0-9]+'; }
bodychars() { python3 -B -c 'import sys; print(len(open(sys.argv[1], encoding="utf-8").read().rstrip("\n")))' "$1" | tr -d '\r'; }

big_changelog "Big release summary." 1040; sync big-notes-budget
notes_run budget --no-remote --notes
s=$(secchars budget)
short_ok budget "$NOLINK" && [ "$s" -gt 120000 ] && [ "$s" -le 125000 ] \
  && ! grep -qF "over GitHub's" "$TMP/budget.out" \
  && sed -n 3p "$TMP/budget.out" | grep -qF "over the 120000-character release body budget, below GitHub's 125000-character limit"
verdict "over the budget, under the limit: the pointer names the budget, not GitHub's limit" $? budget

python3 -B -c '
import sys
lines = ["# Changelog", "", "## [Unreleased]", "", "## [2.1.0] - 2026-10-22", "", ("word " * 26000).strip(), "",
         "## [2.0.0] - 2026-10-01", "", "- Old.", ""]
open(sys.argv[1], "w", encoding="utf-8", newline="\n").write("\n".join(lines))
' "$R/CHANGELOG.md"; sync big-notes-summarycut
notes_run cut --no-remote --notes
[ "$nrc" = 0 ] && [ "$(bodychars "$TMP/cut.out")" -le 120000 ] && [ "$(wc -l <"$TMP/cut.out" | tr -d ' ')" = 3 ] \
  && sed -n 1p "$TMP/cut.out" | grep -qE '^word word .* [.][.][.]$' && [ -z "$(sed -n 2p "$TMP/cut.out")" ] \
  && tail -n 1 "$TMP/cut.out" | grep -qF -- "$NOLINK" \
  && tail -n 1 "$TMP/cut.out" | grep -qF "over GitHub's 125000-character release body limit" \
  && grep -qE -- "$FORM_SHORT" "$TMP/cut.err" && [ "$(secchars cut)" -gt 125000 ]
verdict "no ### heading, summary over the budget: the summary is cut, stdout fits and ends with the pointer" $? cut

cp "$TMP/changelog.small" "$R/CHANGELOG.md"; sync small-notes
gc checkout -q --detach; expect "detached at the merge commit is main" 0 - --no-remote; gc checkout -q main

cp "$R/README.md" "$TMP/readme"; sed -i 's/^Version 2.1.0/Version 2.0.9/' "$R/README.md"; gc commit -qam readme; gc push -q origin main 2>/dev/null; gc fetch -q origin
expect "README version differs" 1 "FAIL +version 2.1.0: .*README=2.0.9" --no-remote
cp "$TMP/readme" "$R/README.md"; echo '{"name":"rpg-factory","version":"2.1.1"}' > "$R/.claude-plugin/plugin.json"; gc commit -qam pj; gc push -q origin main 2>/dev/null; gc fetch -q origin
expect "plugin.json version differs" 1 "plugin.json=2.1.1" --no-remote
echo '{"name":"rpg-factory","version":"2.1.0"}' > "$R/.claude-plugin/plugin.json"
sed -i 's/^## \[Unreleased\]$/## [Unreleased]\n\n### Added\n- pending/' "$R/CHANGELOG.md"; gc commit -qam cl; gc push -q origin main 2>/dev/null; gc fetch -q origin
expect "Unreleased is not empty" 1 "FAIL +CHANGELOG ## \[Unreleased\] is present and empty" --no-remote
sed -i '/^### Added$/d; /^- pending$/d' "$R/CHANGELOG.md"; sed -i 's/^## \[2.1.0\]/## [2.0.5]/' "$R/CHANGELOG.md"; gc commit -qam cl2; gc push -q origin main 2>/dev/null; gc fetch -q origin
expect "no ## [2.1.0] section" 1 "FAIL +CHANGELOG has a non-empty ## \[2.1.0\] section" --no-remote
sed -i 's/^## \[2.0.5\]/## [2.1.0]/' "$R/CHANGELOG.md"; gc commit -qam cl3; gc push -q origin main 2>/dev/null; gc fetch -q origin
expect "fixed again" 0 - --no-remote
mkdir -p "$R/changelog.d"; printf '# fragments\n' > "$R/changelog.d/README.md"; gc add -A; gc commit -qm frd; gc push -q origin main 2>/dev/null; gc fetch -q origin
expect "changelog.d with only its README is fine" 0 "OK +changelog.d/ holds no unreleased fragment" --no-remote
printf '### Fixed\n\n- pending\n' > "$R/changelog.d/pending-fix.md"; gc add -A; gc commit -qm fr; gc push -q origin main 2>/dev/null; gc fetch -q origin
expect "an unreleased fragment fails" 1 "FAIL +changelog.d/ holds no unreleased fragment.*pending-fix.md" --no-remote
gc rm -q "changelog.d/pending-fix.md"; gc commit -qm fr2; gc push -q origin main 2>/dev/null; gc fetch -q origin

echo "-- Codex packaging (only when present)"
expect "no Codex files: not part of the version check" 0 "OK +version 2.1.0: VERSION == plugin.json == marketplace.json == README$" --no-remote
mkdir -p "$R/.codex-plugin" "$R/.agents/plugins"
echo '{"name":"rpg-factory","version":"2.1.0","skills":"./skills/"}' > "$R/.codex-plugin/plugin.json"; sync codex
expect "Codex manifest agrees: named in the version check" 0 "OK +version 2.1.0: .*README == codex plugin.json$" --no-remote
echo '{"name":"rpg-factory","version":"2.0.9","skills":"./skills/"}' > "$R/.codex-plugin/plugin.json"; sync codex2
expect "Codex manifest version differs" 1 "FAIL +version 2.1.0: .*codex plugin.json=2.0.9" --no-remote
echo '{"name":"rpg-factory","skills":"./skills/"}' > "$R/.codex-plugin/plugin.json"; sync codex3
expect "Codex manifest without a version" 1 "FAIL +version 2.1.0: .*codex plugin.json=None" --no-remote
echo '{"name":"rpg-factory",' > "$R/.codex-plugin/plugin.json"; sync codex4
expect "Codex manifest is not JSON" 1 "FAIL +version 2.1.0: .*codex plugin.json=None" --no-remote
echo '{"name":"rpg-factory","version":"2.1.0","skills":"./skills/"}' > "$R/.codex-plugin/plugin.json"
echo '{"name":"rpg-factory","plugins":[{"name":"rpg-factory","source":{"source":"local","path":"./"}}]}' > "$R/.agents/plugins/marketplace.json"; sync codex5
expect "Codex marketplace without a version: not part of the check" 0 "OK +version 2.1.0: .*README == codex plugin.json$" --no-remote
echo '{"name":"rpg-factory","plugins":[{"name":"rpg-factory","source":{"source":"local","path":"./"},"version":"2.0.0"}]}' > "$R/.agents/plugins/marketplace.json"; sync codex6
expect "Codex marketplace entry version differs" 1 "FAIL +version 2.1.0: .*codex marketplace.json=2.0.0" --no-remote
echo '{"name":"rpg-factory","version":"2.1.0","plugins":[{"name":"rpg-factory","source":{"source":"local","path":"./"},"version":"2.1.0"}]}' > "$R/.agents/plugins/marketplace.json"; sync codex7
expect "Codex manifest + marketplace agree" 0 "OK +version 2.1.0: .*codex plugin.json == codex marketplace.json$" --no-remote
echo '{"name":"rpg-factory","version":"2.0.0","plugins":[{"name":"rpg-factory","source":{"source":"local","path":"./"},"version":"2.1.0"}]}' > "$R/.agents/plugins/marketplace.json"; sync codex8
expect "Codex marketplace top-level version differs from its entry" 1 "FAIL +version 2.1.0: .*codex marketplace.json=2.0.0,2.1.0" --no-remote
echo '{"name":"rpg-factory","plugins":[{"name":"rpg-factory","source":{"source":"local","path":"./"},"version":"2.1.0"}]}' > "$R/.agents/plugins/marketplace.json"; sync codex9
expect "Codex packaging agrees again" 0 "release-check v2.1.0: PASS" --no-remote

echo x > "$R/stray.txt"; expect "untracked file: tree not clean" 1 "FAIL +working tree clean" --no-remote; rm "$R/stray.txt"
echo y >> "$R/README.md"; expect "modified file: tree not clean" 1 "FAIL +working tree clean" --no-remote; gc checkout -q -- README.md
gc checkout -q -b feat/x; expect "feature branch is not main" 1 "FAIL +HEAD is main" --no-remote; gc checkout -q main; gc branch -q -D feat/x
gc commit -q --allow-empty -m local; expect "HEAD ahead of origin/main" 1 "FAIL +HEAD == origin/main" --no-remote; gc reset -q --hard origin/main

gc tag v2.1.0; expect "tag exists locally" 1 "FAIL +tag v2.1.0 does not exist locally" --no-remote
gc push -q origin v2.1.0 2>/dev/null; gc tag -d v2.1.0 >/dev/null
expect "tag only on origin: caught by the remote check" 1 "FAIL +tag v2.1.0 does not exist on origin"
expect "tag only on origin: offline check cannot see it" 0 - --no-remote
git -C "$O" tag -d v2.1.0 >/dev/null
gc remote remove origin; expect "remote checks without an origin fail (use --no-remote)" 1 "FAIL +remote checks need a remote named origin"
gc remote add origin "$O"; gc fetch -q origin

echo "-- after tagging (--verify-tag)"
expect "no tag yet" 1 "FAIL +tag v2.1.0 exists locally" --verify-tag --no-remote
gc tag v2.1.0; expect "lightweight tag is not annotated" 1 "FAIL +tag v2.1.0 is annotated" --verify-tag --no-remote; gc tag -d v2.1.0 >/dev/null
gc tag -a v2.1.0 -m "release 2.1.0"; expect "wrong tag message" 1 "FAIL +tag message is 'rpg-factory 2.1.0'" --verify-tag --no-remote; gc tag -d v2.1.0 >/dev/null
gc tag -a v2.1.0 -m "rpg-factory 2.1.0"
expect "annotated, right message, at HEAD (not pushed yet: a note)" 0 "note +tag v2.1.0 is not on origin yet" --verify-tag
gc push -q origin v2.1.0 2>/dev/null; expect "pushed: same tag object on origin" 0 "OK +origin has the same tag object" --verify-tag
gc commit -q --allow-empty -m after; expect "tag does not point to HEAD" 1 "FAIL +tag v2.1.0 points to HEAD" --verify-tag --no-remote; gc reset -q --hard v2.1.0

total=$((pass + fail)); echo "release-check tests: $total run, $pass passed, $fail failed"
[ "$total" -gt 0 ] && [ "$fail" -eq 0 ]
