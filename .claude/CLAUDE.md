# CLAUDE.md - rpg-factory

Claude Code plugin providing Factory Core for the UnityIndie RPG MMO workspace. See README.md.
Architecture and layout: `docs/architecture/overview.md`. Release procedure: `docs/releasing.md`. Script index and full command list: `scripts/README.md`.

## Rules for changing this repo

- `registry.json` is the source of truth for module knowledge. Never hard-code module paths, commands or rules in
  `SKILL.md` or the references; put them in the registry. It is generated: edit the fragments under `registry/`
  (placement rule: `scripts/lib/registry_src.py`), then `python3 -B scripts/build-registry.py`. run-all fails when
  `registry.json` is not the build (`--check`). After a merge, rebuild if `registry.json` conflicted.
- `factory-context.sh`, `factory-status.py` and `scripts/checks/` stay read-only: no fetch (except opt-in `--remote`
  ls-remote), no writes into repos. State is derived from git. The only Factory files are per-session mode state and
  check evidence, resolved through `scripts/lib/fstate.py` (never `$TMPDIR` directly, never relative); tests set
  `RPG_FACTORY_STATE_DIR` and `TMPDIR` to a temp dir. On purpose in the persistent state dir: run-all's lock, tree
  records and suite PASS records (`run-all/`, `locks/`), and the routing replay cache (`routing-replay/`, pruned on write).
- `run-checks.py` never runs a check in place when it would write into a product repo; pollution is FAIL.
- Hooks stay fast (one guard process per command, no repository scan) and never crash a session. No hook snapshots
  repository state, latches a session or needs an acknowledgement (the tripwire was removed on purpose; do not bring
  back a post-command lock under another name).
- No hook asks the user or blocks the agent: hooks emit only `additionalContext` advisories
  (`rpg-factory advisory (high|warn): ...`), never a `permissionDecision` (removed in 1.0.3; do not bring back
  ask/deny). Guard errors mean "no opinion". `high` marks tag creation/deletion/pushes (incl. `gh api` tag refs,
  `gh release create`) and repo deletion. Every new bypass gets a case in `tests/git-guard.test.sh` (new classes also
  `tests/installed-safety.sh`). File-tool rules live in `scripts/file-guard.py`. Each human gate regex and the git
  evaluation must fail independently.
- Every behaviour change gets a test in `tests/` and a fragment `changelog.d/<topic>.md` (`### Added|Changed|Fixed|...`;
  `changelog.d/README.md`). Never edit `CHANGELOG.md` `[Unreleased]`: it stays empty (run-all checks it).
- QA: task QA runs only the task's check suites, limited to the cases the change reaches
  (`tests/run-all.sh --affected --base <base> --within <check suites> -j 1`); a task never runs the full suite and
  leaves every other suite to CI. A task's `checks` name the suites that test the changed behaviour. Implementers run
  no suites (syntax check only); one verify session per task runs review, then that command once. CI is the breadth
  gate: every affected suite per PR on Linux and Windows (`scripts/ci-plan.py`, one matrix job per suite,
  `--no-workspace --no-claude`; every suite through `workflow_dispatch` with `full=true`); `ci-ok` is the single
  required check and must be green (`gh pr checks <pr> --watch`) before merging; start the next task meanwhile.
  Before a PR, integration QA runs `tests/run-all.sh --workspace-only --base <plan base>` with 0 failed; its exit 6
  ("nothing the change reaches") is NOT_RUN, never a pass, and integration QA then runs and grades
  `tests/run-all.sh --workspace-only` without a base. Full `--release` and `tests/dogfood.sh --installed` run only for
  releases. Report the pass count. Tiers: `delivery.md` section 10 "QA tiers"; tier S and docs-only tasks get lead QA.
- English only for everything written: code, comments, docs, changelog fragments, commit messages, PR and issue text,
  plan files (including the harness plan-mode file), briefs and specs for agents, messages between sessions, artifacts and
  memory files. Only the report to the owner (chat replies, status, questions, the final report) uses the registry
  `workspace.report_language`. Advisories from `scripts/file-guard.py` and the git guard flag a breach
  (`scripts/lib/english.py`). Conventional Commits (`feat(core): ...`, `fix(guard): ...`, `docs(registry): ...`).
- Skills follow `skills/factory-core/references/skill-contract.md` (`tests/skills-lint.sh` enforces the mechanical
  part). Routing changes need a scenario in `tests/routing.test.sh`. New skills start from `scripts/new-skill.py` and
  are done when `scripts/skill-touchpoints.py <s>` is OK (`.claude/skills/skill-author`).
- A skill's `path:line` citation names the symbol it shows (anchor) and must pass `scripts/checks/skill-citations.py`
  against the integration branches; cite docs by section, not line. A citation whose anchor moved to a unique line is
  MOVED (warning; FAIL under `--strict` / `run-all --release`): `--fix` rewrites it.
- Parallel plugin work follows `skills/delivery/references/delivery.md` (generic policy) and
  `skills/factory-core/references/parallel-work.md` (RPG specifics): one worktree and one task-lead session per task,
  never a second clone; the run lead integrates. Those two files are the only copies of the policy
  (`tests/skills-lint.sh`, `tests/parallel-policy.test.sh`).
- **Developing this plugin:** every plugin task runs through `factory-pipeline.py` with a `plan.json` whose `repos` entry
  names this checkout (`"plugin": {"path": "<this checkout>"}`), small tasks with disjoint owned paths and cross-model review.
  Steps: `skills/factory-core/SKILL.md` step 6; policy: `skills/delivery/references/delivery.md`.
- **Releases:** bump versions and gather fragments with `scripts/changelog.py release`. Without
  explicit release authorization from the user in the current task, stop at READY_TO_TAG: the maintainer tags and publishes.
  With it, never move, delete or reuse a tag and never bypass a failing check. Procedure and order: `docs/releasing.md`.
- Point-in-time values go in registry `facts[]` with a probe, never in skill prose.
- Registry facts must be verified against the product repos (paths, CI workflows, run logs), not copied from stale docs.

## Operating lessons

Each lesson names its reason. Delivery-flow lessons (Orca, Codex, sessions, load limits) live in
`skills/factory-core/references/parallel-work.md`, dogfood practice in `docs/dogfood.md`.

- **No worktree or branch creation while `tests/run-all.sh` runs:** every checkout shares one `.git/config`, and run-all's shared-config check fails when a new worktree or tracking branch writes to it.
- **Create branches with `git switch --no-track -c <branch>`:** a tracking branch writes `branch.<name>.*` into the shared `.git/config` and races with other sessions' runs.
- **Git Bash, never WSL, on Windows:** a WSL git run once wrote `core.worktree=/mnt/c/...` into the shared config and broke every checkout.
- **Fix citation drift right before a release gate** (`python3 -B scripts/checks/skill-citations.py --fix`): client and Netcode `develop` merge refactors every 30-60 minutes and drifted four times in 1.3.0; check their open PRs first.
- **One full run per machine (the run-all lock):** a second full `tests/run-all.sh` waits (`--no-wait` exits 3); four parallel full runs made every suite 2-4x slower and timed some out. Other sessions use the tier command.
- **Targeted runs take a test slot** (`RPG_FACTORY_TEST_SLOTS`, default 2, machine-wide): a busy machine waits instead of slowing every suite 2-4x. The slot belongs to the run, not the session: stop a QA worker's background run before abandoning it (an abort once held a slot 45 min). Frozen suite copies go under a temp dir, never into `tests/`.
- **Task worktrees must be visible in Orca** (maintainer, 2026-11-09): a `git worktree add --no-track` worktree has no Orca lineage and lands in the hidden section. Run `orca worktree set --worktree path:<dir> --parent-worktree path:<parent> --display-name <topic>-<task> --workspace-status in-progress` before `orca agent launch` (`delivery.md` section 4 "Orca visibility"). Never `orca worktree create` for lineage: it writes `branch.<name>.base` into the shared `.git/config`. When `orca repo list --json` shows `externalWorktreeVisibility` `hide` for the repo (the default here; maintainer, 2026-11-10: worktrees landed in "Hidden worktrees" even with lineage set), first run `orca repo set --repo path:<repo> --external-worktree-visibility show`, before the worktree add (`dispatch --phase lead` prints it).
- **Completion must be visible in `factory-pipeline.py status`, not only in messages:** a waiter filter that omits the sender's type silently drops its messages (plugin-flow-4: both task-lead "task done" reports went unseen for ~7 h while the run lead sat idle). A task lead records `factory-pipeline.py report` before it sends the status message, and the run lead polls `status <plan>` (`delivery.md` section 8 "Session lifecycle").
- **Branch protection requires only `ci-ok`:** the suite matrix is built per change by `scripts/ci-plan.py`, so its job names (`suite <path> (<os>)`) differ per run and a skipped matrix reports no check; a required check must exist on every run, and only `ci-ok` does (it fails on any failed or cancelled job). The old `run-all (no workspace, <os>)` checks no longer exist.
- **On Windows `chmod +x` does not set git's executable bit:** use `git update-index --chmod=+x <file>`, or the script is committed as 100644 and fails on Linux CI.
- **Quote shell examples in messages in single quotes, or put them in a file:** backticks inside a double-quoted argument (an `orca orchestration send --body`) are command substitution and the message loses the example.
- **Never stop a process by pattern (`pkill -f <name>`):** a worker that did so to stop its own duplicate skills-lint run may have killed other sessions' runs; stop only the PID you started.
- **The language policy needs an advisory, not only prose:** sessions wrote plans, briefs and inter-agent messages in the owner's language because the rule was English-only prose with no signal at write time, and a long session drifts to the language it is spoken to in. Text the owner never reads is English; `workspace.report_language` covers only the report to the owner. `file-guard.py` and the git guard now warn (rule `english-only`) on a write or command that carries non-English text; tests in `tests/file-guard.test.sh` and `tests/git-guard.test.sh`.
- **Low memory: -j 1 and one task QA at a time:** verify sessions in plans policy-followups, path-audit, flow-lows and run-lows lost their tier run many times when Claude Code stopped background shells under low memory; a task lead reports NOT_RUN after one retry instead of looping (`parallel-work.md`).
- **Cap background output, check free disk, stop a hung batchmode run, lock parallel Unity runs:** on 2026-12-02 runaway `python.exe -` error loops wrote four background-task output files (3 x 25.6 GB, 1 x 3.5 GB) that filled C: and stopped a worker mid-edit, and a Unity 6000.6.9f1 batchmode run hung at exit for 6 h after its work was done. Rules and the machine lock dir for parallel pilots: `parallel-work.md` "Machine lock for parallel Unity runs" and "Machine resource rules".
- **A run that checked nothing is NOT_RUN, never a pass:** an affected run (`--affected`, `--workspace-only --base`) whose change reached no check used to exit 0 and report success (PR #150), which would have let a QA session record PASS with no evidence. Such a run now exits 6 = NOT_RUN; integration QA then runs `tests/run-all.sh --workspace-only` without a base and grades that run (`tests/run-all-parallel.test.sh`, `tests/pipeline.test.sh`).
- **Factory-core is mandatory for plugin tasks:** the craft-knowledge sessions of plan vfx-showcase-effects never invoked it and skipped its routing, baseline and report steps; every session on this repo, task lead or sub-session, invokes `rpg-factory:factory-core` first.
- **Automated checks passed on effects the owner rejected:** both showcase effects had lint 19 PASS and review/QA PASS, and the owner still rejected them in Play mode (capture hid a missing contact bolt, torn distortion, stacked shakes). The owner's Play-mode eye is the real gate, so the loop has an independent critic (a fresh session, never the builder) and golden anchors; a green lint never replaces the review.
- **One run lead per plan, integration off the run lead** (owner, 2026-12-15): one run lead for several lanes received every task message, diff, PR body and CI wait and became the bottleneck. Integration moved to task leads (`factory-pipeline.py integrate`) and a short-lived integrator session (`dispatch --phase integrate`), messages became one line (`report --send`), and each plan has its own run lead (`--phase run-lead`) with the owner on the read-only `board`. Policy: `delivery.md` sections 1, 7, 8 and 10.
- **Finished sessions and stale followers hold memory machine-wide; `sweep` finds them** (owner, 2026-12-25): the PC reached 80% memory (the orca-terminal-host tree about 16 GB: 44 `claude.exe`, 61 `node.exe`, 106 `bash.exe`) with about 12 plans in parallel. Two task-lead sessions of plan s15-mvp-gaps stayed alive 19 h after their tasks were integrated and every PR merged, a run-lead session sat idle 6 h after READY_FOR_PR, and 13 `tail -f` followers 12-20 h old still followed logs of finished plans. `cleanup <plan>` covers one plan, needs git and the plan file, takes over a minute per plan under load and never acts. `factory-pipeline.py sweep` reads `orca terminal list`, `orca diagnostics memory`, the process table and the state dir once, reports each leftover with its evidence, and `sweep --apply` closes or stops only the proven ones (a terminal that maps to no Factory session is never touched). Tests: `tests/pipeline-sweep.test.sh`.
- **Learning loop:** a new lesson goes here or into its policy file (`parallel-work.md`, `docs/dogfood.md`, `git-safety.md`) with its reason and a test when possible. Private agent memory only points here: Codex, other machines and new sessions never see it.

## Commands

```bash
tests/run-all.sh --affected --base <base> --within <suites> -j 1   # task QA: the task's check suites, affected cases only
tests/run-all.sh --only-suites a,b               # only the named suites (--list-suites prints names)
tests/run-all.sh --workspace-only --base <base>  # integration QA: workspace checks the change reaches; exit 6 = NOT_RUN (never a pass): rerun without --base
tests/run-all.sh --release                       # full release gate (releases only, under the lock)
tests/git-guard.test.sh                          # also: skills-lint.sh, routing.test.sh, pipeline.test.sh, new-skill.test.sh
python3 -B scripts/build-registry.py [--check]   # registry.json from registry/
python3 -B scripts/changelog.py check|preview    # changelog fragments (release X.Y.Z: docs/releasing.md)
```

The workspace default depends on the platform: `/c/Workspaces/UnityIndie` on Git Bash (drive form; Python on Windows
uses `C:/Workspaces/UnityIndie`), `/mnt/c/Workspaces/UnityIndie` elsewhere (WSL form); `RPG_FACTORY_WORKSPACE`
overrides it. Run Python with `-B`.
Every other command and single suite: `scripts/README.md` "Commands".
