# Delivery policy: lead, workers, worktrees, Orca

The single copy of the generic policy for splitting a task across agents in any repository. Other
files point here; none restates it. It adds no gate, prompt, tripwire, latch or confirmation step: what is missing is
reported and other work continues. The delivery pipeline (section 10) runs it end to end; its settings are the
registry `pipeline` block in a registered workspace, else `skills/delivery/pipeline-defaults.json`. A workspace with
its own rules (RPG: factory-core `references/parallel-work.md`) keeps only its additions and points here.

<!-- policy:speed-rule -->
Prefer many short, focused parallel sessions over one long session; every spec stays short: objective, owned paths, checks, report format.

## 1. Roles

<!-- policy:one-run-lead-per-plan -->
A session leads at most one plan: the owner's workspace session starts each plan's run lead with `dispatch <plan> --phase run-lead` and follows every plan with the read-only `factory-pipeline.py board`, never receiving task messages.

**Run lead** - the main session of one plan. It keeps only decisions and state. It:
1. owns the run scope and splits it into plan tasks with disjoint file ownership, records each task's base commit
   and integration target, and writes the task spec for every task (section 3);
2. gives each task one worktree and starts ONE task-lead session in it (section 4, section 10 step 3);
3. decides the escalations of the task leads and assigns shared exclusive resources, one task at a time;
4. polls `factory-pipeline.py status <plan> --brief` (section 8, "Session lifecycle");
5. once status shows every task integrated, dispatches the integrator session (section 10 steps 6-8);
6. cleans up (section 8) and writes the final report.
It does not start a task's sub-sessions, does not re-read task diffs (the verify session reviewed them), does not
merge task branches and does not run integration QA, the PR or the CI watch (policy below).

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
6. records the verify verdict (`verdict --phase verify`), then its report with `factory-pipeline.py report ... --send`,
   which tells the run lead in one line (section 3);
7. after the verify PASS and the report, integrates its own branch with `factory-pipeline.py integrate` (section 7).
In a worktree repo it runs `sync --send` after each new candidate (`docs/pipeline-cli.md`, "sync").

<!-- policy:task-lead-integrates -->
After its verify PASS and its report, the task lead integrates its own branch with `factory-pipeline.py integrate`; it never pushes, merges into a protected branch, tags or removes its worktree, and on a conflict it merges the topic into its task branch (never a rebase), runs a delta verify and integrates again.

**Decision boundary.**

<!-- policy:task-lead-decides -->
The task lead decides everything inside its owned paths, technical and artistic; it asks the run lead (`--type question`) only for a scope, owned-path or plan change, a shared exclusive resource, a human gate, or a BLOCKED third FAIL.

It states the choice it made in its report; the run lead does not review it.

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

**Integrator session** - one fresh session per plan and repo, started once every task is integrated (section 10
steps 6-8). It is read-write only on the integration checkout, never edits a task's files and is released after its
report.

Task leads and their sessions never redefine the plan's scope or declare the run done. A session reports
out-of-scope work to its task lead, and the task lead to the run lead.

## 2. Before delegating

- Take the project snapshot (a registered workspace: `factory-context.sh`) and `git worktree list` per touched repo.
- With Orca, `orca worktree ps` and `orca orchestration run-list` show other coordinators' runs and worktrees: never
  bind to them, message their workers or edit their trees.
- Tasks and subtasks writing the same file, generated path or contract end run in sequence.
- **Owned paths cover the whole behaviour:** a task owns the producer, the check that grades it and that check's
  tests and fixtures (a missing path blocks the task lead mid-task).

## 3. Task spec (every dispatch)

Objective; in-scope paths; exclusions (paths, repos, actions); base branch and SHA; dependencies; required checks
(fast tier, plus extended or external when named); acceptance criteria; report format. A task lead's spec adds the
task-lead rules; a sub-session's narrows it to its paths. No step lists.

Specs, session reports, briefs and messages between sessions are English; only the run lead's report to the user
follows the project's report language (snapshot `Language:` line; unset: the user's language).

A sub-session reports changed paths; each check with exact counts and log path (or NOT_RUN with command and reason);
limitations; out-of-scope findings. The task lead's report adds outcome, worktree path, branch, base and HEAD SHA,
each subtask with its commit, and the verify verdict (state, SHA, model).

<!-- policy:one-line-messages -->
A task lead reports with `factory-pipeline.py report ... --send`, which sends one line `<plan>/<task> <STATE> @<sha10>: <summary> (details: status)`; bodies stay in the durable report, and the run lead's waiter runs with `--brief`.

The task lead writes the full report to a file and records it with
`factory-pipeline.py report <plan> --task <id> --sha <HEAD> --body-file <f> --send`; it sends no raw
`orca orchestration send --body <report>`.

## 4. Worktrees

- One worktree per plan task, for its whole life, on the task branch `<topic>-<task id>` from the recorded base
  (plan `topic`: the `<type>/<area>/<topic>` integration branch). All the task's sessions run in it, except one
  placed in a child (below).
- Only the dispatching tool creates worktrees: the run lead's handoff ("Orca visibility" below), an Orca child, or a
  Claude Code agent with `isolation: "worktree"`; never a second clone or nested repository. A task lead's dispatch
  without a task worktree is an error.
- Never edit another task's worktree. One mutating command per worktree at a time: parallel sub-sessions edit
  disjoint files and run no git write.
- **No-worktree repos** (section 10; a root file in `no_worktree_markers` also marks one): the task lead runs on the
  plan `topic` branch; subtasks and verify run there one at a time, tasks in turn after each verify verdict.
- **Shared exclusive resources** (settings `exclusive_resources`: an editor or test runner, a container stack, a test
  lab, fixed ports) go to one task at a time; a task without one reports the check `NOT_RUN`.
- **Full test runs are shared:** one per machine (section 10 "QA tiers"); create no worktree or branch while one runs.
- **Orca visibility: a plain git worktree has no Orca lineage.** Create a task worktree with
  `git worktree add --no-track -b <branch> <path> <base>`, never `orca worktree create` (it writes
  `branch.<name>.base` into the shared `.git/config`, breaking checks that hash it). Unregistered it is hidden in Orca,
  so before `orca agent launch --worktree path:<path>` its creator runs exactly
  `orca worktree set --worktree path:<dir> --parent-worktree path:<parent> --display-name <topic>-<task> --workspace-status in-progress`
  (`<parent>`: the integration checkout, else - and for the integration checkout itself - the main checkout; a task
  lead's child: the task worktree). Each printed worktree creation chains it after
  `factory-pipeline.py orca-wait --worktree <dir> &&` (read-only; not the message waiter `scripts/orca-wait.sh`):
  Orca lists a foreign worktree late and an earlier set does nothing (exit 1: retry when `orca worktree list` shows
  it). If `orca repo list --json` shows `externalWorktreeVisibility` `hide`, first run
  `orca repo set --repo path:<repo> --external-worktree-visibility show`: lineage alone leaves it hidden.

### Child worktrees

Either level may place a session in an Orca child worktree (a task worktree is not a child):

<!-- policy:placement-table -->
| Placement | When | How |
|---|---|---|
| shared (default) | small subtasks with disjoint files and narrow tests; review or QA while nothing else edits | the task worktree (run lead: the integration checkout); `placement: "shared"` |
| child | parallel subtasks that both run full suites or write generated or build output; risky or experimental work; QA that needs a clean frozen checkout while others still edit | `orca orchestration worker-start --worktree new-child` (a session) or `orca worktree create --parent-worktree <selector>` (a worktree); `placement: "child"` + `reason` |

- **Run lead.** `dispatch --phase lead` creates, registers and launches the task worktree ("Orca visibility").
  The integrator session (`--placement child`) or a quick fix may run in a child of the integration checkout.
- **Task lead.** Each subplan subtask records `placement` (`shared` or `child` + `reason`); `dispatch --subtask`
  prints the matching `--worktree` (`docs/pipeline-cli.md`, "dispatch").
- A child session commits on its own child branch (`<task branch>--<subtask or phase>`) with explicit paths. Review
  and QA children are named `<parent>--[<subtask>--]<phase>-<sha7>`.

<!-- policy:child-merge-remove -->
The owner merges a child's branch into its parent branch and removes the child at once (`orca worktree rm --worktree path:<child>`).

<!-- policy:child-no-run-all -->
Never create or remove a child worktree while a full tests/run-all.sh runs (the runner of a repo that has one): every checkout shares one .git/config.

- `orca worktree rm` also deletes the checked-out local branch once merged: remove a child only after its merge.

### Stacked dependents

<!-- policy:stacked-dispatch -->
A dependent task with exactly one in-flight dependency starts from that dependency's tip as a sibling <topic>-<id> worktree, implements in parallel, never verifies before the dependency's review PASS SHA is in its HEAD, merges (never rebases) the dependency branch when told, and is integrated after the dependency.

- It stacks when `status` notes `stackable on <dep>@<sha>`; tier XS and no-worktree repos never stack.
- On a `sync:` note the lead runs `git merge <dep branch>`, never a rebase.
- Forms and notes: `docs/pipeline-cli.md` ("dispatch", "sync", "gate").

**Same-repo tasks that share owned paths.** The later task's commits in a shared file make the earlier task's review
STALE unless the later task's review covers them; `status` and `gate` name the later task. The remedy is a delta
review of the earlier task at the integration HEAD, whose verdict note names the later task.

## 5. Orca (preferred coordinator when available)

- Detect: `orca status --json`; usable when `result.runtime.reachable` is `true`. Before the first dispatch load the
  contract (`orca skills get orchestration`) and follow it.
- **No nested workers.** Orca allows one worker level (`nested_worker_depth_exceeded`); never route around it. The
  task lead is a handoff (section 4 "Orca visibility", then `orca agent launch`) that creates its own Run, starts its
  sessions as workers and reports with `--type status` to the run lead's Run (`docs/pipeline-cli.md`, "dispatch").
- Orca commands this policy uses: `docs/pipeline-cli.md`, "Orca commands".
- **Orca message traps** (who may send `escalation` or `worker_done`, heartbeats, `cmd.exe` prompts, `input_accepted`, `nudge`):
  factory-core `references/parallel-work.md`, "RPG Orca notes". A task lead reports with `--type status`, asks with
  `--type question`.
- **Codex, else Claude.** A Codex session that cannot start or never picks up its prompt, or a Codex worker with a
  quota, usage-limit, 401 or 429 line, or frozen (only the timer changes, no command running) for 10 minutes, is
  down at once: the task lead releases it (`worker-release`), runs `agents --down codex`, redispatches the same step
  on Claude, records the fallback as SAME_MODEL and names it in the report; it never waits longer.
  It keeps the waiter's worker poll on (never `--stall-poll-ms 0`) while Codex workers run.
- Never use `orca orchestration gate-create` routinely.
- **Orca first inside Orca.** In an Orca session (`ORCA_WORKTREE_ID` or `ORCA_AGENT_HOOK_ENDPOINT` set) with the
  runtime reachable, `planner` and `dispatch` default to `--runner orca` and refuse
  `--runner agent` (exit 2, naming `--runner orca`) unless `--orca-unavailable <reason>` is given; the reason goes into
  the session prompt (Agent-tool task leads with plain git worktrees are invisible in Orca).
- **Fallback:** outside Orca, or when it cannot do an operation, use Claude Code background agents (`--runner agent`,
  Claude only: a session planned for Codex counts as SAME_MODEL) and name the limitation.

## 6. Verify (review + QA, one session)

- Verify a **stable candidate commit** (SHA recorded): the task lead's HEAD with every subtask committed, kept there
  while the session runs.
- One verify session per candidate, never a review and a QA session in parallel: the diff review, then the task tier
  command once ("QA tiers", re-verify included); it reports counts and log paths.
- The task lead starts the verify worker, fresh and read-only, in the task's own worktree
  (`orca orchestration worker-start --worktree path:<task worktree>`), or in a child at that SHA when the placement
  table (section 4) says child; never in any other new worktree. It first checks that `git rev-parse HEAD` is that
  SHA; a result from a changing tree or another HEAD is reported as not independent.
- Integration QA belongs to the integrator session (section 10 steps 6-8): in the existing checkout of the integration
  branch, or a child of it at the integration HEAD (section 4), never in a task worktree; with no such checkout the
  dispatch is an error and no worktree is created.
- **Time-box the tier run.** The signal is the run's last result line (a runner progress file where the repo has one:
  parallel-work.md) against the expected time the spec states. With no new result for 30 minutes, or past twice the
  expected time, the verify session stops the run by its own PID, frees its slot and reports QA NOT_RUN with the
  last output line, the PID and the wait time (a run once stalled 11 h holding a slot).
- A fix redoes only the old SHA's findings and results.
- Verdicts: PASS, FAIL, NOT_RUN or BLOCKED; NOT_RUN is never a pass.
- The leads read the verify report and do not re-run its checks; only the integrator session runs the integration QA
  on the integrated tree, with the suite the spec names (a registered workspace: also `run-checks.py --repo <key>
  --paths <files> --status`).

## 7. Integrate preconditions (`factory-pipeline.py integrate`)

The task lead runs `integrate <plan> --task <id>` after its verify PASS and report (section 10 step 5). The verb checks:

- [ ] A current verify PASS (review and QA) and a lead report are recorded at the task's HEAD.
- [ ] Every dependency is already integrated: tasks integrate in dependency order.
- [ ] The task worktree is clean.
- [ ] The integration checkout exists, has the topic checked out and is clean.
- [ ] The topic is not protected: develop, main, master, staging and release-* are refused.
- [ ] It holds the integrate lock of the repo (one per repo, mkdir-atomic). A stale holder is taken over; a busy lock
      waits, or `--no-wait` exits 4.
- [ ] It merges with `git merge --no-ff <task branch>`; a fast-forward or squash leaves earlier reviews STALE.

On a conflict the verb aborts the merge and exits 3. The task lead merges the topic into its task branch (never a
rebase), resolves inside its owned paths, runs a delta verify and integrates again. A tier XS task and a no-worktree
repo are already on the topic: integrate is a no-op.

The run lead does not re-read task diffs: the verify session reviewed them. Merging into a protected or shared branch
(develop, main, staging, release-*) and pushing stay on the user's request, except the integrator's PR push with
`deliver: pr` (section 10 step 8).

## 8. Cleanup (mandatory when a task is done)

A task is done when integrated with its review and QA recorded; the run, when the PR is open (without
`deliver: pr`: at READY_FOR_PR). Then:

1. **Worktrees.** The run lead removes each task worktree its run created once the task is integrated and clean:
   `git worktree remove <path>` (never `--force`), or `orca worktree rm` (asynchronous: run
   `factory-pipeline.py orca-wait --gone --worktree <path>` and `git worktree prune` before `git branch -d`, which
   else fails 'used by worktree'). Unintegrated work is reported, not removed. Never remove the main checkout, the
   integration checkout before its PR is open, another coordinator's worktree, or one in use.
2. **Task branches.** A task branch whose commits are in the integration branch goes with its worktree
   (`git branch -d`, never `-D`); the integration branch stays until its PR is merged.
3. **Agent sessions.** Released per "Session lifecycle" below; the run lead ends each task-lead session, and the
   integrator session is released after its report.
4. **Check.** `cleanup plan.json` must report CLEAN before the final report (`docs/pipeline-cli.md`, "status and
   cleanup"); the report's Cleanup column names what was removed or kept.
5. **After the integration PR is merged into main**, the run lead removes the integration checkout, deletes the
   plan's branches that main contains locally and on origin (`git push origin --delete <branch>`), reports any other,
   releases every worker and starts the next plan from the updated main (`cleanup --after-merge`: CLEAN).

### Run report and plan edits

- **Run report.** At integration the integrator session commits `docs/plans/<plan>/report.md` under the integrate
  lock: sessions per task (role, model, Orca Run), verdicts (phase, SHA, model, result), checks with exact counts,
  limitations. Verdicts stay per machine.
- **Cost ledger.** The report's "Cost" table holds the `cost <plan>` rows (section 10 "Model choice"), else the
  runtime's figures, else `NOT_AVAILABLE`; never an estimate.
- **Learning loop.** In the integration commit, the report's limitations and follow-ups go to the project's backlog
  (one topic each) and every new operating lesson to the file its learning-loop rule names.
- **Plan edits are atomic.** `plan-edit <plan> --from <copy> [--commit]` validates, then swaps.

### Session lifecycle

- **One task, one task lead; one subtask, one fresh session.** Every dispatch starts a new session, never reused for
  another task, subtask, phase, wave or candidate SHA: a fix is a new implementation session, a resumed task lead a
  fresh `--phase lead` session. Verify, review and QA never run in an implementation or lead session.
- **Release each session as soon as it reports**, in every repo: in the turn of its `worker_done`, final report
  or verdict it is released (`orca orchestration worker-release`, or the agent stopped); the worktree stays. A
  session with a superseded candidate is released at once.
- **Releasing a session does not stop its test processes** (Windows): a worker stops its own test process tree
  first; the lead stops leftovers whose cwd is the task worktree. Never kill a process the run did not start: name it
  to the user. A leftover `codex` CLI keeps the directory busy (`orca worktree rm`: "Delete failed"): remove it only
  with no unreleased worker in the Run, no Orca terminal on the worktree and every released CLI exited.
- **Few sessions:** memory pressure kills background shells and test runs; a lead keeps only its state.
- **The run lead polls, never trusts messages alone:** on each wake and timer it reads
  `factory-pipeline.py status <plan> --brief` (per task: last lead report, integrated, READY_FOR_PR) and runs
  `factory-pipeline.py context`; its Orca waiter runs with `--brief`. A stalled new session gets `nudge` (section 5).
  Extra notes for a session go through `dispatch --note` or `--note-file`, never appended to `--prompt`.
- **Replacement lead resume.** A task lead records each subtask report as it goes:
  `factory-pipeline.py report <plan> --task <id> --subtask <sid> --sha <HEAD> --body-file <f>`, and a `report` after
  each verdict. When its terminal dies, the run lead starts the replacement with
  `dispatch <plan> --task <id> --phase lead --resume`. The spec names the previous lead report, the newest subtask
  reports and the uncommitted paths of the task worktree. It never resets, cleans, stashes or discards those
  paths: it attributes each to a subtask, reviews and commits it with explicit paths, or hands it to a fresh
  implementation session.
- **Task leads save context.** A task lead hands the reading of long diffs, logs and test output to workers or
  read-only scouts and keeps only their conclusions (leads reached the 200k handoff within hours).
- **Handoff.** At HANDOFF in its `Context:` line, the run lead records `report --task run-lead` with its state and is
  relaunched with `dispatch <plan> --phase run-lead --resume`; the next session resumes from that report and
  `status plan.json` (task leads: section 10).

### In-session subagents

<!-- policy:subagents-read-only -->
In-session subagents are read-only scouts; parallel writes are subtasks dispatched with --phase implement.

An in-session subagent (the Agent tool, Codex `multi_agent`) is not recorded: its edits get no paired
review and race the task lead's commits.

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
available and in scope. Its role picks the step; "Prefers" only moves an agent first (a task carries a `kind`, a
subtask an `implementer` or a `kind`). Per phase: `docs/pipeline-cli.md` "Model routing".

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
   one task, a task tier XS may sit in any plan. The run lead itself commits only its owned paths (explicit paths)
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
5. **Integrate.** The task lead runs `factory-pipeline.py integrate` after its verify PASS and report (section 7);
   the verb merges with `git merge --no-ff` into the `topic` branch in dependency order.
Steps 6-8 belong to the integrator session, in this order:

<!-- policy:integrator-session -->
Once status shows every task integrated, the run lead dispatches ONE fresh integrator session (`dispatch <plan> --phase integrate`) in the integration checkout; it runs integration QA, the gate, the run report commit, the PR and the CI watch, records `report --task integration:<repo> --send` and is released.

The session is a child of the integration checkout (`--placement child`) when the placement table (section 4) says so.

6. **QA.** Once per repo on the integration HEAD, with the tier command of "QA tiers" below (a no-worktree repo also
   per task). The integrator fills `${CLAUDE_PLUGIN_ROOT}/templates/pipeline/qa-report.md` and records the verdict
   (`dispatch ... --task integration:<repo> --phase qa --sha <head>` prints the form).
7. **READY_FOR_PR.** The integrator runs `gate plan.json`, a read-only report (`docs/pipeline-cli.md`, "gate"). A
   person's signed approval commit (shape: factory-core parallel-work.md) is the gate's own step: no task review goes
   STALE, its files are not stray; integration QA reruns. It then commits `docs/plans/<plan>/report.md` under the
   integrate lock (section 8, "Run report").
8. **PR.** With plan `deliver: "pr"` and READY_FOR_PR, the integrator pushes the topic, opens the PR with the gate's
   commands, body = the final report (an exception to "push only on request"), and watches
   `gh pr checks <pr> --watch`; merging stays with the user. It records `report --task integration:<repo> --send` and
   is released. On any FAIL it stops and reports the failing suite or blocker; the run lead dispatches a scoped fix
   (a fresh task lead or fix session), then a fresh integrator.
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
| Integration QA, once per batch before the PR | `tests/run-all.sh --workspace-only --base <plan base>` (what CI cannot run: only the live-workspace suites and checks the change reaches; all of them without a base and in `--release`; suite reuse; exit 6, nothing the change reaches, is NOT_RUN, never a pass: then rerun it without `--base` and grade that run); after the PR opens, `gh pr checks <pr> --watch`: CI green (ci-ok) is the merge gate (pipeline settings `qa_tiers` integration `ci+workspace`) | the integrator session (section 10 steps 6-8) | CI in the background; the next task starts |
| Release | `tests/run-all.sh --release` and `tests/dogfood.sh --installed` | the release session | release only |

- **Test-run slots.** A targeted run waits for one of a few machine-wide slots; a full run keeps its own lock
  (section 4). The slot belongs to the run: stop a QA worker's run before abandoning it.
- **CI is the merge gate and the breadth gate:** it runs every affected suite per PR; `ci-ok`, the single required
  check, must be green before merging. The suites outside a task's checks are left to it. No full local run before a PR.
- **Tier S.** The gate accepts a lead's own QA verdict only for the tier its note starts with (`tier S`, `tier XS`),
  a fresh QA session's PASS for every tier (`docs/pipeline-cli.md`, "dispatch").
- **Plans.** A task's `checks` name the suites that test the changed behaviour and run in the verify session, which
  may add a missing suite and reports it; no check or acceptance criterion requires a full run. `validate` warns on a
  full run or a check that makes an implementer run a suite (`docs/pipeline-cli.md`, "validate").

### Model choice

Every session starts with an explicit model and effort, never the CLI default. Data: settings `models` (`routing
show` resolves each step); forms: `docs/pipeline-cli.md` "Model flags and runners", "Fix rounds", "routing",
"context and cost".

- **Scope.** `models.scope` lists per agent the models and efforts that may run; nothing outside it is dispatched.
  A plan may widen it only with `model_scope_widen`: basis `owner-approved` (the owner's word recorded) or `necessary`
  (the reason recorded). Personal files (an override, a routing file) may only narrow it and replace routes; never
  committed.
- **Grades.** `light`, `standard` or `heavy` per task or subtask, else the tier's; the lead grades subtasks by
  `models.rubric`, with the reason.
- **Fix rounds.** Implement runs `fix-1` after a task's first FAIL, `fix-2` after the second; a third FAIL is BLOCKED
  and goes to the run lead (`--fix-round` continues).
- **Lead handoff.** A task lead runs `factory-pipeline.py context` after each subtask commit and verdict; at HANDOFF
  (`models.lead.handoff_at`) it writes its handoff state, records it with `report` and asks the run lead for a fresh
  lead.
- **Cost.** `cost <plan>` sums the plan's tokens per task and model, priced by `prices`, else weighted by
  `token_weights`, for the section 8 Cost ledger.
