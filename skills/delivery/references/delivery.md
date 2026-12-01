# Delivery policy: lead, workers, worktrees, Orca

The single copy of the generic policy for splitting a task across agents in any repository. Other
files point here; none restates it. It adds no gate, prompt, tripwire, latch or confirmation step: what is missing is
reported and other work continues. The delivery pipeline (section 10) runs it end to end; its settings are the
registry `pipeline` block in a registered workspace, else `skills/delivery/pipeline-defaults.json`. A workspace with
its own rules (RPG: factory-core `references/parallel-work.md`) keeps only its additions and points here.

<!-- policy:speed-rule -->
Prefer many short, focused parallel sessions over one long session; every spec stays short: objective, owned paths, checks, report format.

## 1. Roles

**Lead/Integrator (run lead)** - the main session, always. It:
1. owns the run scope and splits it into plan tasks with disjoint file ownership;
2. records each task's base commit and integration target;
3. writes the task spec for every task (section 3);
4. gives each task one worktree and starts ONE task-lead session in it (section 4, section 10 step 3);
5. answers the task leads' questions and follows their progress (`factory-pipeline.py status`);
6. assigns shared exclusive resources, one task at a time;
7. reads every task's result and verify report (section 6);
8. decides when a contribution is ready and integrates it (section 7), then runs integration QA (section 6);
9. writes the final report with the parallel-work ledger and cleans up (section 8).
It does not start a task's sub-sessions (policy below).

<!-- policy:run-lead-never-implements -->
The run lead never edits task files, except in a tier XS task (section 10 step 1); an S-tier task is a one-task plan with its own task lead.

**Task lead** - one fresh session per plan task, in that task's worktree (section 4). It:
1. plans its task and splits it into subtasks with paths inside the task's owned paths; disjoint subtasks run in
   parallel, the others in order (`factory-pipeline.py subplan validate`, section 10 step 3);
2. starts one fresh Claude or Codex session per subtask in the same worktree (or its child, section 4);
3. reviews each sub-session's diff and commits that subtask itself with explicit paths (a child subtask: merges
   and removes the child, section 4);
4. with every subtask committed, starts ONE fresh verify session on that HEAD in the same worktree (sections 6 and
   10 step 4; tier S or prose-only: "QA tiers");
5. releases every session as soon as it reports (section 8, "Session lifecycle");
6. records the verify verdict (`verdict --phase verify`) and its report (`factory-pipeline.py report`), then sends the status message to the run lead (section 3).
In a worktree repo it runs `sync --send` after each new candidate (`docs/pipeline-cli.md`, "sync").
It never pushes, merges, tags or removes its worktree.

<!-- policy:task-lead-claude -->
The task lead is a Claude session (registry pipeline.lead_agent), whatever the task's implementer, and Codex only when Claude is unavailable; implementation, review and QA sessions keep the cross-model pairing.

**Implementation sub-session** - edits only its subtask's paths in the task worktree, runs no test suites ("QA tiers": only a
syntax check), and reports to the task lead. Commits: the policy below (a child worktree: section 4).

<!-- policy:only-task-lead-commits -->
Sub-sessions in the shared task worktree never commit, stage or stash; only the task lead commits there, with explicit paths.

**Verify worker** - one read-only session per task candidate (section 6): reviews the diff (architecture, scope,
safety rules, conventions, acceptance, test coverage, edge and failure cases), then runs the task tier command once.
**QA worker** and **Review worker** - the same checks as two read-only sessions, when only one is needed
(integration QA, a review without tests); a reviewer runs no suites, only a repro test when a finding needs one.

Task leads and their sessions never redefine the plan's scope, merge, or declare the run
done. A session reports out-of-scope work to its task lead, and the task lead to the run lead.

## 2. Before delegating

- Take the project snapshot (a registered workspace: `factory-context.sh`) and `git worktree list` per touched repo.
- With Orca, `orca worktree ps` and `orca orchestration run-list` show other coordinators' runs and worktrees: never
  bind to them, message their workers or edit their trees.
- Tasks and subtasks writing the same file, generated path or contract end run in sequence.
- **Owned paths cover the whole behaviour.** For every behaviour the objective changes, a task owns its producer,
  the check that grades it and that check's tests and fixtures. Reason: task flow needed four plan edits, the last
  one for `vfx_style.py` and the vfx check, because each missing path blocked the task lead mid-task.

## 3. Task spec (every dispatch)

Objective; in-scope paths; exclusions (paths, repos, actions); base branch and SHA; dependencies; required checks
(fast tier, plus extended or external when named); acceptance criteria; report format. A task lead's spec adds the
task-lead rules; a sub-session's narrows it to its paths. No step lists.

A spec and every session report are English, as are briefs and messages between sessions. Only the run lead's report
to the user follows the project's report language (the snapshot `Language:` line; unset means the user's language).

A sub-session reports changed paths; each check with exact counts and log path (or NOT_RUN with command and reason);
limitations; out-of-scope findings. The task lead's report adds outcome, worktree path, branch, base and HEAD SHA,
each subtask with its commit, and the verify verdict (state, SHA, model).

## 4. Worktrees

- One worktree per plan task, for its whole life, on the task branch `<topic>-<task id>` from the recorded base
  (plan `topic`: the `<type>/<area>/<topic>` integration branch). All the task's sessions run in it, except one
  placed in a child (below).
- Only the dispatching tool creates worktrees: the run lead's handoff ("Orca visibility" below), an Orca child, or a
  Claude Code agent with `isolation: "worktree"`; never a second clone or nested repository. A task lead's dispatch
  without a task worktree is an error.
- Never edit another task's worktree. One mutating command per worktree at a time: parallel sub-sessions edit
  disjoint files and run no git write.
- **No-worktree repos** (section 10; a root file in `no_worktree_markers`, of the pipeline settings or the plan's own,
  also marks one): the task lead runs on the plan `topic` branch; subtasks and verify run there one at a time,
  tasks in turn after each verify verdict.
- **Shared exclusive resources** (settings `exclusive_resources`: an editor or test runner, a container stack, a test
  lab, fixed ports) go to one task at a time; a task without one reports the check `NOT_RUN`.
- **Full test runs are shared:** one per machine (section 10 "QA tiers"); where the runner checks the shared
  `.git/config`, never create a worktree or branch while one runs.
- **Orca visibility: a plain git worktree has no Orca lineage.** Create a task worktree with
  `git worktree add --no-track -b <branch> <path> <base>`, never `orca worktree create` (it writes
  `branch.<name>.base` into the shared `.git/config`, breaking checks that hash it). Unregistered it is hidden in Orca
  (maintainer rule: never), so before `orca agent launch --worktree path:<path>` its creator runs exactly
  `orca worktree set --worktree path:<dir> --parent-worktree path:<parent> --display-name <topic>-<task> --workspace-status in-progress`
  (`<parent>`: the integration checkout, else - and for the integration checkout itself - the main checkout; a task
  lead's child: the task worktree). Every printed worktree creation chains it after
  `factory-pipeline.py orca-wait --worktree <dir> &&` (read-only; not the message waiter `scripts/orca-wait.sh`):
  Orca lists a foreign worktree late and an earlier set does nothing (exit 1: retry, or
  set it once `orca worktree list` shows it). If `orca repo list --json` shows
  `externalWorktreeVisibility` `hide`, first run `orca repo set --repo path:<repo> --external-worktree-visibility show`
  (printed too) before the worktree add: lineage alone leaves it hidden.

### Child worktrees

Either level may place a session in an Orca child worktree when that is faster or safer (a task worktree is not a child):

<!-- policy:placement-table -->
| Placement | When | How |
|---|---|---|
| shared (default) | small subtasks with disjoint files and narrow tests; review or QA while nothing else edits | the task worktree (run lead: the integration checkout); `placement: "shared"` |
| child | parallel subtasks that both run full suites or write generated or build output; risky or experimental work; QA that needs a clean frozen checkout while others still edit | `orca orchestration worker-start --worktree new-child` (a session) or `orca worktree create --parent-worktree <selector>` (a worktree); `placement: "child"` + `reason` |

- **Run lead.** `dispatch --phase lead` creates, registers and launches the task worktree ("Orca visibility").
  Integration QA (`--placement child`) or a quick fix may run in a child of the integration checkout.
- **Task lead.** Each subplan subtask records `placement` (`shared` or `child` + `reason`); `dispatch --subtask`
  prints the matching `--worktree` (`docs/pipeline-cli.md`, "dispatch").
- A child session commits on its own child branch (`<task branch>--<subtask or phase>`) with explicit paths. Review
  and QA children are named `<parent>--[<subtask>--]<phase>-<sha7>`.

<!-- policy:child-merge-remove -->
The owner merges a child's branch into its parent branch and removes the child at once (`orca worktree rm --worktree path:<child>`).

<!-- policy:child-no-run-all -->
Never create or remove a child worktree while a full tests/run-all.sh runs (the runner of a repo that has one): every checkout shares one .git/config.

- `orca worktree rm` also deletes the checked-out local branch when Orca can prove it is merged: remove a child
  only after its branch is merged.

### Stacked dependents

<!-- policy:stacked-dispatch -->
A dependent task with exactly one in-flight dependency starts from that dependency's tip as a sibling <topic>-<id> worktree, implements in parallel, never verifies before the dependency's review PASS SHA is in its HEAD, merges (never rebases) the dependency branch when told, and is integrated after the dependency.

- It stacks when `status` notes `stackable on <dep>@<sha>`; tier XS and no-worktree repos never stack.
- Sibling beside the integration checkout, never a child of the dependency's worktree.
- On a `sync:` note the lead runs `git merge <dep branch>`, never a rebase.
- Forms and notes: `docs/pipeline-cli.md` ("dispatch", "sync", "gate").

**Same-repo tasks that share owned paths.** The later task's commits in a shared file make the earlier task's review
STALE unless the later task's review covers them; `status` and `gate` name the later task. The remedy is a delta
review of the earlier task at the integration HEAD, whose verdict note names the later task.

## 5. Orca (preferred coordinator when available)

- Detect: `orca status --json`; usable when `result.runtime.reachable` is `true`. Before the first dispatch load
  the version-matched contract (`orca skills get orchestration`) and follow it.
- **No nested workers.** Orca allows one worker level (`nested_worker_depth_exceeded`); never route around it. The
  task lead is a handoff (section 4 "Orca visibility", then `orca agent launch`) that creates its own Run, starts its
  sessions as workers and reports with `--type status` to the run lead's Run (`docs/pipeline-cli.md`, "dispatch").
- The Orca commands this policy relies on: `docs/pipeline-cli.md`, "Orca commands".
- **Orca message traps:**
  - Only a dispatched Orca worker can send `--type escalation` or `worker_done` (else "No active Dispatch belongs to
    this message sender"): a task lead reports with `--type status` (asks with `--type question`).
  - `orca orchestration check --wait --types <types>` still returns heartbeats; the run lead's single waiter,
    `${CLAUDE_PLUGIN_ROOT}/scripts/orca-wait.sh --run <id>`, consumes them and keeps waiting (its default types
    include `status`: a filter without the sender's type drops its messages).
  - A multi-line `--prompt` through `cmd.exe` (Windows) is cut at the first newline: send a one-line prompt naming a
    spec file (`dispatch` does this).
  - After a start or launch with `--agent codex`, read its terminal (`orca orchestration worker-read`) until it shows
    the prompt being worked on; `input_accepted` alone is no proof.
  - A session with no progress a few minutes after launch may have an unsubmitted start prompt: run
    `factory-pipeline.py nudge plan.json`, then `--send` (`docs/pipeline-cli.md`, "nudge").
- **Codex, else Claude.** A Codex session that cannot start or never picks up its prompt is marked down
  (`agents --down codex`, "Which model") and its role redispatched on Claude; the report names it.
- Never use `orca orchestration gate-create` for routine work.
- **Orca first inside Orca.** In an Orca session (`ORCA_WORKTREE_ID` or `ORCA_AGENT_HOOK_ENDPOINT` set) with the
  runtime reachable, `factory-pipeline.py planner` and `dispatch` default to `--runner orca` and refuse
  `--runner agent` (exit 2, naming `--runner orca`) unless `--orca-unavailable <reason>` is given; the reason goes
  into the session prompt so its report names it (Agent-tool task leads with plain git worktrees
  are invisible in Orca).
- **Fallback:** outside Orca, or when it cannot do an operation, use Claude Code background agents (`--runner agent`,
  Claude only: a session planned for Codex counts as SAME_MODEL) and name the limitation; it never blocks progress.

## 6. Verify (review + QA, one session)

- Verify a **stable candidate commit** (its SHA recorded): the task lead's HEAD with every subtask committed, kept
  there while the session runs.
- One verify session per candidate, never a review and a QA session in parallel: the diff review, then the task tier
  command once ("QA tiers", re-verify included); it reports counts and log paths.
- The task lead starts the verify worker, fresh and read-only, in the task's own worktree
  (`orca orchestration worker-start --worktree path:<task worktree>`), or in a child at that SHA when the placement
  table (section 4) says child; never in any other new worktree. It first checks that `git rev-parse HEAD` is that
  SHA; a result from a changing tree or another HEAD is reported as not independent.
- Integration QA is the run lead's: in the existing checkout of the integration branch, or a child of it at the
  integration HEAD (section 4), never in a task worktree; with no such checkout the dispatch is an error and no
  worktree is created.
- **Time-box the tier run.** When the tier run prints no new result for 30 minutes, or runs over twice its expected
  time, the verify session stops the run by its own PID, frees its test slot and reports QA NOT_RUN. The report names
  the last output line, the PID and the wait time. Reason: one QA tier run stalled for 11 h and held a test slot with no
  progress. In task pipeline-fixes, a stall like this was a real defect: a test here-document above 64 KiB hung Git Bash.
- **The task lead runs the targeted cases after each code subtask.** Implementer sessions run no suites. After the task
  lead commits a code subtask, it runs only the cases of the changed behaviour (`<suite> --case <name>`), never the tier
  command. Reason: with no run between commits, stale fixtures piled up unseen. vfx-workflow stayed red for several
  commits until the fourth verify.
- A fix redoes only the old SHA's findings and results.
- Verdicts: PASS, FAIL, NOT_RUN or BLOCKED; NOT_RUN is never a pass.
- The leads read the verify report and do not re-run its checks; the run lead keeps only the integration QA on the
  integrated tree, with the suite the spec names (a registered workspace: also
  `python3 ${CLAUDE_PLUGIN_ROOT}/scripts/run-checks.py --repo <key> --paths <files> --status`).

## 7. Integration checklist (the run lead, per contribution)

- [ ] The task lead reported (section 3) and the task's review PASS is recorded on its HEAD.
- [ ] Diff reviewed by the lead: only the task's scope, the recorded base and target; required checks and QA
      passed; no open blocking finding.
- [ ] No baseline or user files touched; shared-package impact named; file ownership clear.
- [ ] Integrate in dependency order (the gate blocks the other order) with `git merge --no-ff` (section 10 step 5),
      then run the checks on the result.
- [ ] On a conflict or regression: stop that contribution, diagnose it and dispatch a scoped fix. Never discard
      work or resolve a conflict by blindly taking one side.

Merging task branches into the integration branch is the run lead's decision; merging into a protected or shared branch
(develop, main, staging, release-*) and pushing stay on the user's request.

## 8. Cleanup (mandatory when a task is done)

A task is done when integrated with its review and QA recorded; the run, when the PR is open (without
`deliver: pr`: at READY_FOR_PR). Then:

1. **Worktrees.** The run lead removes each task worktree its run created once the task is integrated and clean:
   `git worktree remove <path>` (never `--force`), or `orca worktree rm` (asynchronous: run
   `factory-pipeline.py orca-wait --gone --worktree <path>` and `git worktree prune` before `git branch -d`, which
   else fails 'used by worktree'). Unintegrated work is reported, not removed. Never remove the main
   checkout, the integration checkout before its PR is open, another coordinator's worktree, or one in use ("Session
   lifecycle" below).
2. **Task branches.** A task branch whose commits are in the integration branch goes with its worktree
   (`git branch -d`, never `-D`); the integration branch stays until its PR is merged.
3. **Agent sessions.** Released per "Session lifecycle" below; the run lead ends each task-lead session.
4. **Check.** `cleanup plan.json` must report CLEAN before the final report (`docs/pipeline-cli.md`, "status and
   cleanup"); the report's Cleanup column names what was removed or kept, and why.
5. **After the integration PR is merged into main**, the run lead removes the integration checkout, deletes the
   plan's branches that main contains locally and on origin (`git push origin --delete <branch>`), reports any other,
   releases every worker and starts the next plan from the updated main (`cleanup --after-merge`: CLEAN).

### Run report and plan edits

- **Run report.** At integration the run lead commits `docs/plans/<plan>/report.md`: sessions per task
  (role, model, Orca Run), verdicts (phase, SHA, model, result), checks with exact counts, limitations. Verdicts and
  specs stay per machine.
- **Cost ledger.** The run report's "Cost" table holds the `cost <plan>` rows (section 10 "Model choice"), else the
  runtime's figures (`/cost`, Codex usage line, Orca), else `NOT_AVAILABLE`. Never an estimate.
- **Learning loop.** In the integration commit, the report's limitations and follow-ups go to the project's backlog
  (one topic each) and every new operating lesson to the file its learning-loop rule names (for example
  `docs/plans/backlog.md`, `CLAUDE.md` Operating lessons).
- **Plan edits are atomic.** `plan-edit <plan> --from <copy> [--commit]` validates, then swaps.

### Session lifecycle

- **One task, one task lead; one subtask, one fresh session.** Every dispatch starts a new session, never reused for
  another task, subtask, phase, wave or candidate SHA: a fix is a new implementation session, a resumed task lead a
  fresh `--phase lead` session. Verify, review and QA never run in an implementation or lead session.
- **Release each session as soon as it reports**, in every repo: in the turn of its `worker_done`, final report
  or verdict it is released (`orca orchestration worker-release`, or the agent stopped); the worktree stays. A
  settled session never waits for a later wave; one with a superseded candidate is released at once.
- **Releasing a session does not stop its test processes** (Windows): a worker stops its own test process tree
  first; the lead stops leftovers whose cwd is the task worktree. A leftover `codex` CLI keeps the directory busy
  (`orca worktree rm`: "Delete failed"): remove only with no unreleased worker in the Run, no Orca terminal on the
  worktree and every released worker's CLI exited. Never kill a process the run did not start: name it (PID, command) to the user.
- **Few sessions:** memory pressure kills background shells and test runs. A lead keeps only its state (plan or
  subplan, branch, SHAs, verdicts).
- **The run lead polls, never trusts messages alone:** on each wake and timer it reads `factory-pipeline.py status <plan>`
  (per task: last lead report, READY_FOR_PR); a stalled new session gets `nudge` (section 5). Extra notes for a
  session go through `dispatch --note` or `--note-file`, never appended to `--prompt`.
- **Replacement lead resume.** A task lead records each subtask report as it goes:
  `factory-pipeline.py report <plan> --task <id> --subtask <sid> --sha <HEAD> --body-file <f>`. When a task lead's
  terminal dies, the run lead starts the replacement with `dispatch <plan> --task <id> --phase lead --resume`. The spec
  names the previous lead report, the newest subtask reports and the uncommitted paths of the task worktree. The
  replacement never resets, cleans, stashes or discards those paths: it attributes each path to a subtask, reviews it
  and commits it with explicit paths, or hands it to a fresh implementation session.
- **Task leads save context.** A task lead hands the reading of long diffs, logs and test output to its workers or
  read-only scouts and keeps only their conclusions. It records a report after each step (`report --subtask` after
  each subtask, `report` after each verdict). Reason: task leads module-library, flow and texgen reached the 200k
  context handoff within hours; a report after each step lets the replacement lead start at the last step.
- **Handoff.** After a wave, or when its `Context:` line shows HANDOFF, the run lead ends its session with the wave
  settled; the next resumes from `status plan.json`. Task leads: section 10.

### In-session subagents

<!-- policy:subagents-read-only -->
In-session subagents are read-only scouts; parallel writes are subtasks dispatched with --phase implement.

An in-session subagent (the Agent tool, Codex `multi_agent`) is not recorded: its edits get no paired
review and race the task lead's commits. Registry `pipeline.subagents` holds this table's values.

| Role | Access | When | Max parallel | Limits |
|---|---|---|---|---|
| run lead | read | scout the repository before the plan | 3 | - |
| planner | read | map paths and dependencies for the plan | 3 | - |
| task lead | read | scout before the subplan | 2 | never implements or commits through one |
| implement | read | find call sites and examples | 2 | owned paths only |
| review | read | read files for the reviewer | 3 | - |
| QA | none | - | 0 | QA reads and runs the checks itself |

Default model: `claude-sonnet-5-5` as the subagent type in registry `pipeline.subagents.models.claude.agent` (generic
default `Explore`; Codex: its codex model), inside `pipeline.models.scope`. Use one only when the answer needs many
files or an open search, with a brief of at most 200 words (objective, paths, return `path:line`). It never edits,
writes to git, uses Orca, dispatches, records a verdict or starts a subagent; its result is never a verdict. A
reviewer never uses the other model's subagent. The session report names the subagents used.

## 9. Not authorized by this policy

- Tags and releases: only with explicit release authorization from the user in the current task.
- Production deploys.
- Consequential workflow dispatch, secrets, shared infrastructure and production data (a workspace's human gates
  keep their rules).
- Repositories outside the task.
- Bypassing branch protection or required CI.

## 10. Delivery pipeline

`${CLAUDE_PLUGIN_ROOT}/scripts/factory-pipeline.py` turns sections 1-8 into commands; it only prints commands and
grades state. Plan format: `docs/schemas/pipeline-plan.schema.json`; command forms and flags: `docs/pipeline-cli.md`.

<!-- policy:no-worktree-repo -->
A no-worktree repo (registry `worktrees: false` or a configured no-worktree marker, for example a Unity project) never gets a worktree; its task lead and all its sessions run in its main checkout.

**Which model.** A session runs one step of settings `models.routes` on the first chain entry whose agent is
available and in scope. Its role picks the step; "Prefers" only moves an agent first (a plan task carries a
`kind`, a subtask an `implementer` or a `kind`). Per phase: `docs/pipeline-cli.md` "Model routing".

<!-- policy:which-model -->
| Role or kind | Step | Prefers |
|---|---|---|
| lead, plan | `lead`, `planner` | `lead_agent`, `agent_routing.plan` |
| implement, by grade | `mechanical`, `impl`, `impl-risk`; `ui-draft` | explicit `implementer`, else `agent_routing[kind]` |
| fix rounds | `fix-1`, `fix-2` (heavy: `-risk`) | as implement |
| review | `review`, `ui-review` | explicit `reviewer`; avoids the implementer's family |
| QA | `qa`, `qa-risk` (heavy) | avoids the implementer's family |
| explore | `explore` | - |

- **Token rule.** The task lead plans, dispatches and records and does not implement. An explicit `implementer`
  against `agent_routing` needs a `reason` (`validate` warns).
- **Availability never stops a task.** An agent needs its bin on PATH, Codex also one auth source (pipeline-cli.md
  "agents"; `RPG_FACTORY_AGENTS` overrides); a runtime MODEL_UNAVAILABLE holds for the run (`agents --down <agent>`).
  A step falls to its chain's next entry; review and QA avoid the implementer's family and run on it, as
  `SAME_MODEL (fallback: <model> unavailable)`, only when it alone is up; no command fails because a model is
  missing (step 4).
- **Recorded implementer.** Review, QA and the gate pair against the family `dispatch --phase implement` recorded,
  never current availability.

<!-- policy:single-verify -->
One verify session reviews the whole task diff: a prose subtask written by the verifier's model is covered, and a code subtask written by the verifier's model is listed by the gate as `SAME_MODEL (single verify)`, never blocking.

1. **Tier.** `factory-pipeline.py tier -- --repo <key> --paths <files>` prints XS, S, M or L.
   XS (every owned path prose, within `pipeline.tiers.XS`; `validate` refuses other XS tasks): a plan tier XS has
   one task, a task tier XS may sit in any plan. The run lead itself changes and commits only its owned paths (explicit paths)
   on the `topic` branch, runs `dispatch --phase review --sha <sha>` (implementer: its own model), then the QA tiers
   XS row; no task lead, task worktree or implement session; no dependent stacks on it.
   S: the run lead writes a one-task `plan.json` and dispatches its task lead (step 3); steps 4-8 follow.
   M: the run lead writes `plan.json`; L: a read-only planner worker (`planner --request <text>`).
2. **Plan.** `validate plan.json` must print OK.
3. **Task lead.** Per ready task the run lead runs
   `dispatch plan.json --task <id> --phase lead --report-to <run lead run id> --runner orca` (the section 5
   handoff). The task lead (section 1) gets `subplan validate` OK, records each subtask's `placement` (section 4,
   "Child worktrees"), dispatches each with `--phase implement --subtask <sid>`, then reviews and commits it.
4. **Verify (cross-model review, then QA, one session).** On the stable candidate the task lead runs
   `dispatch ... --phase verify --sha <sha>` once (section 6) and records `verdict --phase verify`; a FAIL gets a scoped fix in a fresh session and one fresh
   `--phase verify`. `--phase review` or `--phase qa` alone: integration QA (step 6), tier XS.
   `--phase implement` in the shared placement starts a sub-session that does not commit; with
   `--placement child` (or a `child` subtask) the session commits on its own child branch only. A fallback verify's
   `SAME_MODEL` line ("Which model") is recorded for the SHA and accepted by the gate (`docs/pipeline-cli.md`,
   "Fallback reviews"). Then the report (section 3).
5. **Integrate** (section 7) in wave order into the `topic` branch with `git merge --no-ff <task branch>`; a
   fast-forward or squash leaves earlier reviews STALE (`docs/pipeline-cli.md`, "gate").
6. **QA.** Once per repo on the integration HEAD
   (`dispatch ... --task integration:<repo> --phase qa --sha <head>`, "QA tiers" below); a no-worktree repo also per
   task. The worker fills `${CLAUDE_PLUGIN_ROOT}/templates/pipeline/qa-report.md`; the lead records the verdict.
7. **READY_FOR_PR.** `gate plan.json` is a read-only report (`docs/pipeline-cli.md`, "gate"); fix each blocker and
   re-run only the affected verify, review or QA. A person's signed gen-run approval made through `approve-record`
   (the run.md status line plus `approvals/AGEN-*/assetgen-approval-<rev>.json`, one signed commit, nothing else) is the
   gate's own step: it does not make a task review STALE and its files are not stray. Integration QA still reruns after it.
8. **PR.** With plan `deliver: "pr"` and READY_FOR_PR, the run lead pushes the integration branch
   and opens the PR with the gate's commands, body = the final report (an exception to "push only on
   request"); merging stays with the user.
9. **Cleanup.** Section 8.

**QA tiers.** No tree is tested twice and no task runs the whole suite: each role runs the one command
`dispatch --phase verify|qa` prints. Settings `qa_tiers` name only each tier's level (task `affected`). A
repo with `tests/run-all.sh` gets the table's commands; one without it its task checks (a registry repo: plus the
run-checks fast tier). Re-verify flags: `docs/pipeline-cli.md`, "verdict".

<!-- policy:qa-tiers -->
| When | Runs | Who | Typical time |
|---|---|---|---|
| Implementer | no test suites; only a syntax check of the files it edited (`bash -n`, `python -m py_compile`, a JSON parse) | the implementation session | seconds |
| Verify, once per candidate | the diff review first (a blocking finding is a FAIL and no test runs); then `tests/run-all.sh --affected --base <review base> --within <check suites> -j 1`: only the suites the task's checks name (those `--list-suites` lists), each limited to the cases the change reaches (all its cases when unsure); a named suite the change does not reach still runs; other suites it reaches are printed as left to CI. Other checks are extra commands; never a full run | one fresh verify session (section 6) | minutes |
| Re-verify after a FAIL | review of the fix delta only; then only the failed suites recorded with `verdict --phase verify --state FAIL --failed-at qa --failed-suites`, plus `--affected --base <previous FAIL candidate>` with the same `--within` scope; a review-only FAIL (`--failed-at review`) ran no test, so the original base and checks stay | one fresh verify session on the fix candidate | as verify |
| Tier S or prose-only task (every owned path a .md file, under changelog.d/ or a skills/ directory) | the task tier command, after the review PASS; no QA session | the task lead: `verdict --phase qa --state PASS --by <lead> --note 'tier S: lead ran task suites'`; a task lead's own QA verdict counts for tier S only | as verify |
| Tier XS (step 1) | the task tier command, after the cross-model review PASS; no QA session; replaces integration QA only in a one-task plan | the run lead: `verdict --phase qa --state PASS --by <lead model> --note 'tier XS: lead ran task suites'` | as verify |
| Integration QA, once per batch before the PR | `tests/run-all.sh --workspace-only --base <plan base>` (what CI cannot run: only the live-workspace suites and checks the change reaches; all of them without a base and in `--release`; suite reuse; exit 6, nothing the change reaches, is NOT_RUN, never a pass: then rerun it without `--base` and grade that run); after the PR opens, `gh pr checks <pr> --watch`: CI green (ci-ok) is the merge gate (pipeline settings `qa_tiers` integration `ci+workspace`) | the run lead's integration QA session | CI in the background; the next task starts |
| Release | `tests/run-all.sh --release` and `tests/dogfood.sh --installed` | the release session | release only |

- **Test-run slots.** A targeted run (`--affected`, `--within` or `--only-suites`) takes one of a few machine-wide slots,
  waiting while all are busy; a full run keeps its own lock (section 4). The slot belongs to the run, not the session: stop a QA worker's test run before abandoning it.
- **Pre-flight and cases.** Read the suite count and case list `dispatch` prints. Frozen suite
  copies go under a temp dir, never into its folder.
- **CI is the merge gate and the breadth gate.** CI runs every affected suite on Linux and Windows per PR
  (`scripts/ci-plan.py`, `--no-workspace`) and every suite through
  `workflow_dispatch` with `full=true`; `ci-ok`, the single required check, must be green before merging. The
  suites outside a task's checks are left to it. No full local run before a PR.
- **Tier S.** `dispatch` marks a task tier S when the plan or task says so or every owned path is prose
  (`docs/pipeline-cli.md`, "dispatch"). The gate accepts a lead's own QA verdict only for the tier its note starts
  with (`tier S`, `tier XS`), a fresh QA session's PASS for every tier.
- **Plans.** A task's `checks` name the suites that test the changed behaviour and run
  in the verify session, which may add a missing suite and reports it; no check or acceptance criterion requires a full run. `validate` warns on a full run or a check that makes an
  implementer run a suite (`docs/pipeline-cli.md`, "validate").
- This plugin repo's run-all lock, suite reuse and selection rules: `tests/README.md`.

### Model choice

Every session starts with an explicit model and effort, never the CLI default. Data: settings `models` (`routing
show` resolves each step); code: `scripts/lib/model_policy.py`; forms: `docs/pipeline-cli.md` "Model flags and
runners", "Fix rounds", "routing", "context and cost".

- **Scope.** `models.scope` lists per agent the models and efforts that may run; nothing outside it is dispatched.
  A plan may widen it for itself only with `model_scope_widen`: basis `owner-approved` (the owner's word recorded)
  or `necessary` (the reason recorded). Personal files (an override, a dev-flow routing file) may only narrow it
  and replace routes; never committed.
- **Grades.** `light`, `standard` or `heavy` per task or subtask, else the tier's; the lead grades subtasks by
  `models.rubric`, with the reason.
- **Fix rounds.** Implement runs `fix-1` after a task's first FAIL, `fix-2` after the second; a third FAIL is BLOCKED
  and goes to the run lead, who may continue with `--fix-round`.
- **Lead handoff.** A task lead runs `factory-pipeline.py context` after each subtask commit and verdict; at HANDOFF
  (`models.lead.handoff_at`) it writes its handoff state, records it with `report` and asks the run lead for a fresh
  lead.
- **Cost.** `cost <plan>` sums the plan's tokens per task and model, priced by `prices`, else weighted by
  `token_weights`, for the section 8 Cost ledger.
