#!/usr/bin/env python3
"""Delivery pipeline for one Factory task: tier, plan validation, dispatch commands, review/QA verdicts, PR gate.

Policy: skills/delivery/references/delivery.md (generic), skills/factory-core/references/parallel-work.md (RPG specifics). Settings: registry.json `pipeline` (tiers, agents,
cross-model review pairing, exclusive resources) and `repos.<key>.worktrees`. Settings fall back to
skills/delivery/pipeline-defaults.json with `--registry none`, RPG_FACTORY_PIPELINE_REGISTRY=none or a missing registry
file (the installed plugin always ships registry.json, so there the flag or the variable selects them); every command the
script prints for a next session then carries `--registry none`. A plan may set `no_worktree_markers`
and `known_failing` ([{check, reason}]: checks that already fail at the base; specs name them, QA reports FAIL_AT_BASE).
`model_scope_widen` records plan-specific model scope additions and their basis. `worktree_waivers` records an owner's
decision that a no-worktree repo uses ONE linked worktree ({repo, path, owner, date, reason}; the gate then notes it
instead of blocking). Plan format: docs/schemas/pipeline-plan.schema.json.

  tier [--json] [--context-json FILE] [-- <factory-context.sh args>]
        XS | S | M | L from the routing snapshot (repos, modules, files, contracts, generated paths). XS (registry
        pipeline.tiers.XS): every file prose (*.md, changelog.d/, skills/ directories), within max_files and
        max_changed_lines; `above XS:` names why not. The changed lines are those of the snapshot's files in each repo
        with a checkout: `git diff --numstat` against the merge-base with HEAD of the repo's branch_diff_base (the
        branch scan), else of the `--base` of the args (`--paths` leaves branch_diff_base null), else against HEAD,
        plus the lines of untracked ones; without a checkout they are not measured (count 0). `changed lines:`
        (--json: facts lines_basis, and changed_lines when measured) says what was measured.
  tier --plan <plan.json> --repo KEY --paths FILE... [--json]
        the same for a plan repo key; a plan.repos entry the registry does not know (the plugin repo) is tiered
        from the paths alone: modules are skills/<name>, scripts/lib or the top-level directory, no contracts. With a
        checkout, the changed lines are `git diff --numstat HEAD` of the paths plus the lines of untracked ones.
  agents <plan.json> [--down AGENT [--reason TEXT] | --up AGENT] [--json]
        per-run MODEL_UNAVAILABLE marks in <state dir>/pipeline/<plan id>/agents.json, then the availability table.
        When codex is a pipeline agent, one warning line per plan checkout that has hooks/codex-hooks.json:
        `codex hooks: RECORDED|UNTRUSTED|UNKNOWN in <checkout>: <note>` (UNTRUSTED names the one-time trust step);
        --json puts the same rows in codex.codex_hooks_trust. Hook trust never changes availability; the check only
        reads the Codex config (never writes it, never prints a hash).
  validate <plan.json> [--json]
        disjoint path ownership, dependency cycles, waves, the no-worktree rule (Unity projects: tasks one
        after another in the main checkout, never two in one wave), cross-model review pairing, and shared
        exclusive resources (one Unity test run at a time). Exit 1 on an error. WARN (no error) when a task's
        checks hold a full tests/run-all.sh or its acceptance requires one: full runs belong to integration QA.
        Model policy (registry
        pipeline.models, lib/model_policy.py; references/delivery.md section 10 "Model choice"): a task `grade` other
        than light|standard|heavy, a task `step` other than ui-draft|ui-review, a broken policy, override or routing
        file and a step it cannot resolve are errors; prints the step route (agent, model, effort, step) of the task
        lead and, per task, its grade (the plan's, else derived from the tier of its owned paths alone: XS and S light,
        M standard, L or a contract or generated path heavy) and its implement, review and QA sessions, with the agents
        available now (review and QA avoid the implementer's family). Tier XS (plan or task tier): every owned path
        prose, at most max_files
        paths, else an error naming the reason; a tier XS plan has exactly one task, a task-level tier XS task may sit in
        a plan of any size when its owned paths overlap no other task's of its checkout (deps or not); its implementer
        is the run lead (pipeline.lead_agent).
  plan-edit <plan.json> --from <edited copy> [--commit [--message TEXT]]
        the atomic plan edit: validates the copy exactly like `validate` (same registry; the copy is read as if it were at
        the plan's path, so relative `repos.*.path` resolve the same) and only with no error replaces the plan (temp file
        in the plan's directory, then os.replace). With --commit it stages only the plan file and commits only that path in
        the plan's checkout (default message `docs(plans): edit plan <id>`; never `git add -A`, never pushes). Prints the
        task-level change (added, removed, changed paths/acceptance/deps) and, for changed paths or acceptance, that
        recorded verdicts of those tasks go STALE. Exit 0 OK, 1 validation errors (plan, HEAD and index untouched),
        2 usage: a missing or unreadable copy, a copy whose `id` differs from the plan's, --commit outside a git checkout.
  subplan validate <subplan.json> [--plan PATH] [--json]
        a task lead's split of ONE plan task (docs/schemas/pipeline-subplan.schema.json; `plan` is the plan file,
        relative to the subplan, or --plan; `task` the task id): an unknown task, a subtask path outside the task's owned
        paths or inside its exclusions, overlapping paths of subtasks not ordered by deps, unknown deps or a cycle, an
        implementer that is no pipeline agent, a reviewer of the implementer's model (registry
        pipeline.review_pairing), a `placement` other than shared|child, child without a `reason` and child in a
        no-worktree repo are errors; so are absolute or `..` paths and malformed subtasks (not an object, a
        non-string id, paths or deps that are not lists of strings). Prints the waves: one subtask per wave in a
        no-worktree repo (Unity project). A subtask `grade` other than light|standard|heavy and a step the policy cannot
        resolve are errors; prints each subtask's grade (its own, else the task's) and the step route (agent, model,
        effort, step) of its implement and review sessions. Exit 0 OK, 1 errors, 2 usage.
  planner --request TEXT [--runner orca|agent|print] [--orca-unavailable REASON] [--agent ID]
          [--grade light|standard|heavy] [--model ID] [--effort LEVEL]
        the planner dispatch: read-only, in the lead's checkout (no worktree), writes plan.json.
        Every Orca dispatch stores the full spec under <state dir>/pipeline/<plan id>/specs/ (planner: _planner, a reserved plan id)
        and passes a one-line prompt pointing to that absolute file, so cmd.exe cannot truncate the spec or misread
        parentheses and quotes. The one-line prompt carries only the pointer ('Read your task spec at <path> and
        follow it.'): the planner's request (the spec's own "Request:" line) and every dispatch note ("Session note"
        lines and sections) live in the spec, which the file name's digest covers (two dispatches differing only in a
        note write two spec files).
  dispatch ... [--note TEXT]... [--note-file FILE]...
        Every valid dispatch atomically records the absolute plan path under
        <state dir>/pipeline/<plan id>/plan-path for the read-only board.
        --note TEXT (whitespace collapsed) and RPG_FACTORY_SESSION_NOTE become "Session note:" lines of the spec;
        --note-file FILE (repeatable) adds the file's text verbatim as its own "Session note file <path>:" section
        (nothing collapsed, so parentheses, quotes, & | and newlines survive). A missing, unreadable or blank file
        exits 2 before anything is written or printed. A lead forwards both to every session it dispatches.
  dispatch <plan.json> --task ID --phase lead --resume
        replacement lead: append the branch tip, previous lead report, newest five subtask reports, recorded subtask
        implementers and uncommitted paths to the lead spec. Requires an existing task worktree (main checkout in a
        no-worktree repo). Verdicts and fix round carry over. Other phases: exit 2; missing worktree: exit 1.
  dispatch <plan.json> --phase run-lead [--resume] [--report-to OWNER_RUN] [--runner orca|agent|print]
        launch a fresh run lead in the existing integration checkout; no --task or task placement options.
        --resume includes the last run-lead report; --report-to records its owner destination.
  board [--json] [--all]
        read-only board of recorded plan paths: run, phase counts, next action/owner, blockers, PR/CI and report age.
        Plans whose after-merge cleanup is CLEAN are hidden unless --all. No network commands.
  status <plan.json> --brief
        one line per task: id, phase, next owner and shortened action, then Context; excludes --json.
  dispatch ... [--grade light|standard|heavy] [--model ID] [--effort LEVEL] [--agent ID]   (every phase, and planner)
        every session resolves through the step routes (registry pipeline.models.routes plus the personal routing file
        and override, lib/model_policy.py resolve_step) over the agents available now: the first chain entry whose
        agent is available and in scope. Steps: planner; lead (prefers pipeline.lead_agent; --agent is ignored);
        implement: the grade's step (light mechanical, standard impl, heavy impl-risk; the subtask's grade, else the
        task's), a fix round's step (below) or the task's `step` ui-draft, preferring the task's or subtask's
        implementer, else agent_routing of its kind; review and verify: review (a task `step`: ui-review), avoiding the
        implementer's family (the recorded implementer, else the planned one) and preferring an explicit reviewer;
        per-task qa: qa (heavy: qa-risk), avoiding the implementer's family; integration qa: qa-risk when a task of the
        repo is heavy, else qa, avoiding the implementers' family when they share one. Only the implementer's family
        left: SAME_MODEL, as before (the review prompt starts with it and the reviewer record keeps the unavailable
        agent as `fallback`). Each dispatch prints on stderr one line per role it resolves: `model: <task> <role> ->
        <agent> <model> <effort> (step <step>: <why>)` (a subtask `<task>/<subtask>`, integration QA
        `integration:<repo>`; why names the skipped entries, else "first entry"). --grade changes the grade the step
        derives from. --agent ID restricts the chain to that agent; when the step has no in-scope entry for it, --model
        and --effort are both required (else exit 2). --model / --effort replace the resolved entry's; outside the
        scope (registry plus the personal files, plus the plan's model_scope_widen) they are a usage error (exit 2) and
        nothing is dispatched. A broken policy or a step it cannot resolve exits 1. Orca commands (worker-start, agent
        launch) end with `--model ID --effort LEVEL --json`; the print runner's header names them; the Agent-tool
        runner re-resolves the same step over Claude only, passes the model alias (agent_tool_alias), opens the prompt
        with `Model: <model> (step <step>)` and says on stderr and in that line that the Agent tool cannot set an
        effort.
  dispatch ... --step mechanical|impl|impl-risk|ui-draft|review|ui-review|qa|qa-risk
        the session's step instead of the derived one: implement takes mechanical|impl|impl-risk|ui-draft, review and
        verify review|ui-review, qa qa|qa-risk; another phase or a step that does not fit is a usage error (exit 2).
        The task field `step` (ui-draft: implement ui-draft and review/verify ui-review; ui-review: only review and
        verify) is the default; --step wins over it and over a fix round's step.
  dispatch ... --phase implement [--fix-round N]
        fix rounds: the task's FAIL count (a subtask: its own verdicts plus the task's) is the number of distinct
        candidate SHAs with a FAIL among its review and qa candidate verdict files (<task>__<phase>__<sha12>__<by>.json;
        verify records land there). 0: the grade's implement step; 1: fix-1; 2: fix-2 (heavy: fix-1-risk,
        fix-2-risk); 3 or more and no PASS recorded at or after the latest FAIL: refused, exit 1, `BLOCKED: task <id>
        has <n> FAIL verdicts (two fix rounds spent): report to the run lead`, nothing dispatched or recorded (3 or more
        with such a later PASS: fix-2). The implement prompt names its fix round. --fix-round N (0, 1 or 2; else exit 2)
        replaces the count, also the refusal. `status` shows the same BLOCKED note (text and --json notes, no next
        command) on a blocked task, and on a blocked subtask that has verdict records (status reads no subplan).
  routing check [--file F]
        without --file: the registry routes plus the personal routing file ($RPG_FACTORY_ROUTING or <persistent state
        dir>/routing.json) and override ($RPG_FACTORY_MODEL_POLICY or <persistent state dir>/model-policy.json); with
        --file: that one dev-flow routing file over the registry alone. `routing: OK (<source>)` exit 0, else one
        `routing: ERROR <problem>` line per problem and exit 1.
  routing show [--plan P] [--file F]
        the source, one line per agent with its availability and reason (P: the plan's availability marks and
        model_scope_widen), then per step `<step>: <agent> <model> <effort> (<why: the skipped entries>)` or
        `<step>: UNRESOLVED (<error>)`. Exit 0; 1 only when the policy itself does not load.
  dispatch <plan.json> --task ID --phase lead [--report-to RUN_ID|run:RUN_ID] [--runner orca|agent|print]
          [--orca-unavailable REASON] [--agent ID]
        the run lead starts ONE task-lead session per task, always a registry pipeline.lead_agent (Claude) session
        whatever the task's implementer (--agent another model: warning, ignored). In a worktree repo it gets the task
        worktree: created here
        from the base on the task branch <topic>-<id> (a task with deps: from <topic> when that integration branch
        exists, it carries the earlier waves; status still compares against the base; stacked: when exactly one
        dependency in the same repo is candidate or reviewed and not yet merged into <topic>, and every other one is
        integrated, from that dependency's branch tip, recorded by SHA in <task>__stack.json (not part of the task
        fingerprint; a dependency whose branch tip is already on <topic> counts as settled, so a task whose
        dependencies are all merged starts from <topic> and gets no stack record); its review
        and QA base is then the newest dependency SHA in HEAD, and status names the merge when the dependency moves;
        tier XS and a no-worktree repo never stack, nor does a task on a tier XS dependency: it starts from <topic>
        once that dependency's review PASS integrates it), or resumed when that branch is already checked out; in a no-worktree
        repo the main checkout, never a worktree. The prompt is the task spec plus the task-lead rules: its
        own Orca Run, split into subtasks with disjoint paths (`subplan validate`), one fresh session per subtask in the
        same worktree, sub-sessions do not commit, the task lead commits per subtask, cross-model review and QA sessions
        there, release each session, record `report --send` with branch and HEAD, then `integrate --task ID` after
        verify PASS and report INTEGRATED. --report-to stores tasks.ID and run_lead in report-to.json (run: is
        normalized); without it the stored run lead address is used. The lead decides inside owned paths and asks
        only for scope/path/plan changes, shared exclusive resources, human gates or a BLOCKED third FAIL. Never
        push, tag, merge except through `integrate`, or remove the worktree. Orca forbids
        nested workers, so --runner orca prints a handoff, not a worker-start:
        `git worktree add --no-track -b <branch> <path> <base>` for a new task worktree, followed by
        `<pipeline> orca-wait --worktree <path> && orca worktree set ...` with its parent (Orca lists a worktree it did
        not create only after a while, and a set before that changes nothing), then
        `orca agent launch --worktree path:<dir> --prompt ...`; existing worktrees use only the launch command.
        A stacked task's handoff is the same three lines: the worktree
        add cuts <topic>-<id> from the dependency's full tip SHA, the new worktree is a sibling beside the integration
        checkout (never a child of the dependency's worktree, never a `<dep branch>--*` name) and `orca worktree set`
        names the integration checkout as parent, else the main checkout; its lead prompt says to implement now, in
        parallel with the dependency's verify, and to run no verify, review or QA dispatch before `status` clears it.
        A fresh dispatch (no task branch yet) removes a leftover <task>__stack.json and <task>__sync.json first.
        A task branch that exists and was cut from (or merged) <topic> ahead of the base starts at <topic>: its review
        and QA base is the newest <topic> commit in its HEAD, so the tier command and the review see only its own
        delta. A stack record whose dependency was integrated into <topic> before the task branch was cut is ignored
        by status, verify/review/qa dispatch and the gate (no `stacked on` note, no `integrated before its
        dependency` blocker).
        A tier XS task starts no task lead: it prints the run lead's own steps (edit on plan.topic, commit with explicit
        paths, `dispatch --phase review --sha <sha>`, the task tier command, the `tier XS: lead ran task suites` QA
        verdict, gate; in a multi-task plan status instead of the gate); `--phase implement` on it is a usage error.
        Its review and QA read the topic checkout. Its review diff starts at the base; in a multi-task plan it is
        limited to the owned paths (the topic carries other tasks' merges), with the `git log --full-diff` of its own
        commits for scope.
  orca-wait --worktree PATH [--gone] [--timeout SECONDS] [--interval SECONDS]
        polls the read-only `orca worktree list --json` every --interval seconds (default 2) until PATH is listed
        (with --gone: no longer listed); exit 0 once it holds. Exit 1 after --timeout seconds (default 60) with what to
        do (the worktree stays hidden in Orca, or its branch is still in use: retry, or run the next command by hand once
        `orca worktree list` shows, or no longer shows, the path), and exit 1 when orca is not on PATH or the list
        fails. The lead handoff chains it before `orca worktree set`; cleanup prints it before `git branch -d`.
        Each time it returns once the worktree holds or the timeout ends, it also prints `Context: <context line>` (stdout)
        for the current directory.
  context [--cwd D] [--transcript F]
        the context tokens of a session's last turn (input + cache read + cache write, lib/context_usage.py) against
        registry pipeline.models.lead.handoff_at: `context: N tokens / handoff_at M`, plus `  HANDOFF` when N >= M, else
        `context: UNKNOWN / handoff_at M (<why>)` without a usable transcript. The transcript: --transcript F, else the
        newest Claude Code JSONL of the project directory of D (default: the current directory) under CLAUDE_CONFIG_DIR
        (else the home .claude), else the newest Codex rollout under CODEX_HOME whose recorded cwd is D. Exit 0;
        read-only; no message text is ever printed. `status` (text form only) and `orca-wait` print the same line
        as `Context: <line>` for the current directory (the run lead's checkout); a task lead runs it at each boundary
        and hands off to a fresh lead session once it says HANDOFF.
  cost <plan.json> [--json]
        token usage (in, cached, write, out) per task and model, summed over the transcripts (Claude Code JSONL and Codex
        rollouts, each file counted once) of the plan's checkouts: the run lead's checkout (the git toplevel of the plan
        file's directory) and every task, child and integration worktree of the plan (as status finds them). A checkout
        belongs to the task whose branch, or child prefix `<task branch>--`, it carries, else to `run lead` or
        `integration`. Only records stamped at or after the plan file's first commit count (`since <iso>` in the
        header; `since: all transcripts (plan file not committed)` without one). A header names prices.as_of;
        `-> $X.XX` where pipeline.models.prices has the model, else `-> W weighted tokens (no price)` by
        token_weights; then per-model totals and `cost: total $X.XX + W weighted tokens`. No transcript: `cost: no transcripts for the plan's checkouts`. Exit 0; 1 on a broken model policy.
  dispatch <plan.json> --task ID --phase lead --placement shared|child ...
        Both placements create a task worktree beside the integration checkout (or the repo checkout if absent).
  dispatch <plan.json> --task ID --phase implement [--paths P...] [--runner ...] [--agent ID]
  dispatch <plan.json> --task ID --phase review|qa --sha SHA [--runner ...] [--agent ID] [--suite-warn N]
        implement records the agent, model, effort, step and fix round it started per task/subtask
        (<task>[@<subtask>]__implementer.model.json); review and QA avoid its family (else the planned implementer's),
        never current availability. review records its reviewer and any SAME_MODEL fallback per candidate SHA: the
        main source `verdict` stamps a fallback from (the other is the plan-routing fallback: a same-model review is
        recorded as a fallback when plan routing has the paired reviewer unavailable and no review dispatch exists at
        that SHA).
        --runner print is a preview that writes no implementer or reviewer record. A print dispatch (the default
        outside Orca) leaves verdict nothing to pair against or stamp a SAME_MODEL fallback from: dispatch
        with --runner orca or --runner agent for a recorded session.
  ... [--orca-run RUN_ID]
        the printed `orca orchestration worker-start` carries `--run RUN_ID`: --orca-run, else the task's recorded
        `orca_run` (the task lead's Run; not for --phase lead); no Run known: no --run.
        review, QA and verify diff `<base>...<sha>`: a task branch cut from the base that merged <topic> (another
        integrated task) diffs from the newest <topic> commit in it, so the foreign files are no scope findings.
  ... [--subplan FILE --subtask ID] [--placement shared|child]
        --subplan/--subtask (a valid subplan of the task) default --paths to the subtask's paths, --agent to its
        implementer (implement) or reviewer (review), and --placement to its placement. --placement child runs the
        session in an Orca child of the task worktree (`worker-start --worktree new-child --name <task branch>--<subtask
        or phase> --base-branch <task branch | --sha>`, run from the task worktree): a child implement session commits
        on its child branch, the task lead merges it into the task branch and removes the child at once. Every child
        command (stderr) and spec says: never create or remove a child while a full tests/run-all.sh runs. Child in a
        no-worktree repo is a usage error (nothing printed).
        a session started by the task lead. In a worktree repo it joins the task's EXISTING worktree (found by the task
        branch in `git worktree list`, `--worktree path:<it>`), never a new one: no such worktree is an error (exit 1;
        run `--phase lead` first). implement: a sub-session that edits only the owned paths, or the subtask's --paths
        (inside them; it may then name its model with --agent), and does not commit. review/qa need --sha, the frozen
        candidate the task lead keeps at HEAD, and are read-only. A stacked task's verify, review and qa dispatch exit 2
        (nothing printed, recorded or launched) until its dependency has a current review PASS whose SHA is an ancestor
        of --sha; the reason names the merge (git merge <dependency branch>, never rebase). The reviewer is the implementer's pair (another
        model) unless --agent overrides it; a reviewer runs no suites. Per-task qa runs in the task worktree (a
        no-worktree repo: main checkout); its spec names ONE tier command (registry pipeline.qa_tiers), never a full
        run: `tests/run-all.sh --affected --base <review base> --within <the checks' suites> -j 1`: only the suites
        the task checks name run, each with its affected cases; the other affected suites are left to CI. Without
        check suites the safe form `tests/run-all.sh --affected --base <review base> -j 1` runs the whole affected
        closure and the spec says to name the suites in the task checks to scope it; without a base only the check
        suites run (`--only-suites`), else NONE. A check
        is folded into it only when it is one standalone suite or run-all command and its suite is one
        `tests/run-all.sh --list-suites` prints in the task checkout (no such flag: none is; a release-only suite
        never is); other checks, compound commands included, are extra commands, each suite once. Re-QA after a QA
        FAIL that recorded --failed-suites: --base <that FAIL's candidate>, --within only those suites plus the task
        check suites the fix delta reaches. The WITHIN_GUARDS scripts --within runs are never left to CI. A tier-S task (plan or
        task tier S, or only *.md, changelog.d/ and skills/ directory paths) needs no QA session: the task lead may
        run the command after the review PASS.
        verify and qa print on stderr `selected N of M suites (tests/affected.py; K affected suites left to CI)` (N:
        the suites the tier command runs, the check suites under --within, else the whole affected closure; M:
        `--list-suites`; K: the affected suites outside the checks, omitted without check suites; `selected suites:
        not computed (<reason>)` when there is no selection) and, when N > --suite-warn N (default 40), a warning to
        narrow the task paths or its checks. Advisory: the prompt and the exit code are unchanged; --suite-warn
        below 1 is a usage error (exit 2).
        The verify spec ends with VERIFY_RUN_STOP: before any verdict or report the session stops every
        tests/run-all.sh run it started by that PID (`kill <pid>`; Windows Git Bash `taskkill //PID <winpid> //T //F`),
        never by pattern, then confirms no slot under `<persistent state dir>/locks/run-all-slots/` (the resolved path
        is printed) names its checkout, or `status <plan>` prints no `Slots:` line for it; a slot still held is QA
        NOT_RUN or BLOCKED with the slot and PID, never PASS.
        A no-worktree repo: implement is always a sub-session in the main checkout that does not commit (with or
        without --paths); only the task lead commits. --paths overlapping the task's exclusions is a usage error.
  dispatch <plan.json> --task integration:<repo> --phase qa --sha SHA [--runner ...] [--agent ID]
        QA of the integrated tree, in the existing checkout of the integration branch (plan.topic, found in `git
        worktree list`); none is an error (exit 1, no worktree created). A no-worktree repo: the main checkout.
        --placement child: an Orca child of that checkout (`worker-start --worktree new-child --base-branch <SHA>`).
        --runner agent is the Claude Code Agent-tool fallback (Claude only): a session planned for codex starts a
        fresh Claude session whose prompt and report say SAME_MODEL. Orca first (references/delivery.md
        section 5): inside an Orca session (ORCA_WORKTREE_ID or ORCA_AGENT_HOOK_ENDPOINT set) whose runtime is
        reachable (`orca status --json`), the default runner is orca (elsewhere print) and planner/dispatch --runner
        agent exit 2 unless --orca-unavailable REASON is given; the reason opens the session's prompt so its report
        names it. --orca-unavailable goes with --runner agent only. The integration QA spec names
        `tests/run-all.sh --workspace-only --base <plan base>` (the workspace checks the change reaches; without a
        known base `--workspace-only`); exit 6 from that command means no workspace check was reached: NOT_RUN,
        never PASS; then run `tests/run-all.sh --workspace-only` without --base and grade that run. After the PR
        opens, CI runs the affected suites and ci-ok must be green before merging (every suite through
        workflow_dispatch with full=true).
  dispatch <plan.json> [--task integration:<repo>] --phase integrate [--runner orca|agent|print]
          [--placement shared|child] [--report-to RUN_ID|run:RUN_ID] [--orca-unavailable REASON] [--agent ID]
        ONE fresh integrator session, routed on step integrate, in the existing integration checkout (none: exit 1,
        no worktree created), or an Orca child of it. A no-worktree repo uses its main checkout (child: exit 2).
        --task is optional with exactly one repo containing tasks; otherwise exit 2 naming the repo keys. A plain
        task id is invalid. Until every task of that repo is integrated (or tier XS done), exit 2 names each missing
        task and its phase. The spec reuses integration QA's tier command, records its verdict, requires gate READY,
        drafts <plans dir>/<plan>/report.md (docs/plans, Documentation~/plans in a Unity package repo whose root
        package.json has a 'unity' field) from templates/pipeline/integrator-report.md and commits it under the
        integrate lock. With deliver: pr it pushes, opens the PR with the gate's commands and watches CI; otherwise
        skips delivery and says so. Finally `report --task integration:<repo> --send`; any FAIL stops and records
        BLOCKED naming the suite or blocker. Never merge the PR, tag, force-push or remove a worktree. --report-to
        merges run_lead in <state dir>/pipeline/<plan>/report-to.json; without it reports use the stored address.
  verdict <plan.json> --task ID --phase review|qa|verify --sha SHA --by AGENT --state PASS|FAIL|NOT_RUN|BLOCKED [--report FILE] [--note TEXT] [--implementer AGENT]
          [--subtask ID [--subplan FILE]] [--fallback 'AGENT unavailable' --note TEXT] [--failed-suites LIST]
          [--failed-at review|qa] [--model ID] [--effort LEVEL]
        records a review or QA verdict (<state dir>/pipeline/<plan id>/, lib/fstate.py).
        --model ID / --effort LEVEL record the session model and effort as run. A per-task
        qa verdict of a worktree repo is the task lead's record; the gate still needs QA on the integration HEAD.
        --phase verify (per plan task, never integration:<repo>) records what one verify session ran, review and QA
        at the same SHA: the review record first (it takes --implementer and --fallback), then the QA record with the
        same --state. A FAIL needs --failed-at: review (the review blocked the candidate, no test ran: only the review
        FAIL is written, no QA record, so the next verify keeps the previous QA base and the task checks; never with
        --failed-suites) or qa (the review passed and a test failed: review PASS and QA FAIL; --failed-suites alone
        implies it). --failed-at goes with --state FAIL only.
        --subtask records to the subtask's own file, never the task review the gate reads; it is optional (one task
        review covers every subtask), and a current subtask review or QA that is not PASS blocks the task and the
        gate until a PASS on a commit containing it. Every verdict is also kept
        per candidate (<task>__<phase>__<sha12>__<by>.json). A task review by a model other than the task's paired
        reviewer never replaces the pair's record for the same SHA (stderr note). A subtask review pairs against the
        subtask's recorded implementer, else the one its review dispatch named, else the subtask's routing (--subplan).
        --fallback 'AGENT unavailable' (review only) records a retrospective SAME_MODEL fallback with a required
        --note explaining the outage. AGENT is the paired reviewer that was unavailable, never the replacement that
        reviewed: --fallback 'codex unavailable' --by claude when codex (the paired reviewer) was down and claude
        reviewed instead. Legacy --fallback AGENT (no "unavailable") also requires that agent to be unavailable now.
        Plan routing: with no review dispatch at this SHA, no --fallback and no earlier review fallback, a review by the
        implementer's model is recorded as a SAME_MODEL fallback when the plan's routing has the paired reviewer
        unavailable (agents --down, RPG_FACTORY_AGENTS, a missing binary); a review dispatch at the SHA decides alone.
        --failed-suites (qa FAIL only): comma-separated suites (names run-all --list-suites prints, or (tests|testlab|
        scripts)/ .sh or .py paths; never tests/run-all.sh), the next QA dispatch reruns them.
        Tier S lead QA: `--phase qa --state PASS --by <lead model> --note 'tier S: lead ran task suites'`.
        A stacked task: a review or QA PASS (task or --subtask; verify through its review and QA) on a SHA that lacks
        its dependency's current review PASS is refused (exit 2, nothing written); FAIL and the other states are recorded.
  gate <plan.json> [--allow-same-model] [--no-run-checks] [--json]
        READY_FOR_PR when every task is integrated, reviewed PASS by its paired model on a commit whose task
        paths did not change since (a path with the same content as at the reviewed commit, and the side commits of
        a merge of the default branch, never make a review STALE). A signed approve-record commit is the gate's
        own approval step: task review and task QA stay current, and its approval records are never stray.
        Integration QA still reruns after approval commits so the checks grade the approval (qa_covers_head is
        unchanged). QA is PASS on each integration HEAD, the
        integration trees are clean, fast checks are PASS and not STALE, every change sits in some task's owned
        paths (the plan file, its report.md (Documentation~/plans/<id>/report.md in a Unity package repo) and the backlog
        beside it, docs/plans/backlog.md, belong to the run lead
        and are never stray, nor is a file a merge of the default branch brought in), verdicts match the current
        plan (fingerprint), and no worktree of a no-worktree repo was created for the plan.
        One task review covers every subtask: a code subtask implemented by the task reviewer's own model is a note
        (`subtask <id> SAME_MODEL (single verify)`), never a blocker, and a subtask needs no review of its own; a
        current subtask review or QA that is not PASS on the integration HEAD (or an ancestor of it) is a blocker.
        A per-task
        QA PASS with a note starting 'tier S' (the lead's own run, no QA session) counts only for a tier-S task, one
        starting 'tier XS' only for a tier-XS task. A tier XS task: its lead QA on plan.topic stands in for the
        integration QA only when it is the only task of its checkout (else it is its task QA and the repo needs its
        integration QA), and a committed diff (start...reviewed SHA; in a multi-task plan its owned paths from the base,
        plus any file its own commits change outside them) above pipeline.tiers.XS is a blocker. A stacked
        task whose review PASS lacks its dependency's review PASS, or that was integrated before or together with its
        dependency (the order is: git merge --no-ff the dependency, then the task), is a blocker; both checks use the
        newest review PASS of the dependency (current or kept per candidate) that the dependent contains, so a later
        delta review of the dependency at the integration HEAD does not report it integrated first (that PASS counts
        only when it is the dependency's current one or the current one contains the dependent's reviewed commit); a
        clean merge of the dependency into the dependent is a sync merge and never makes the dependency's review
        STALE. A task review recorded at a later SHA of an already reviewed task (a delta review, `verdict --phase
        review`) keeps the fallback that dispatch recorded for the earlier review by the same model, so SAME_MODEL
        stays an accepted note; a task never reviewed before still needs its dispatch record or the plan-routing fallback
        (a same-model review is recorded as a fallback when plan routing has the paired reviewer unavailable and no review
        dispatch exists at that SHA). With
        --no-run-checks the state is UNVERIFIED (no delivery commands).
        Then prints the push, `gh pr create`, and `gh pr checks <pr> --watch` commands (run them only when the user authorized
        `deliver: pr` in this task; merging stays with the user). Exit 0 READY, 1 not ready.

  report <plan.json> --task ID|integration:<repo>|run-lead [--subtask SID] --sha SHA (--body TEXT | --body-file FILE)
          [--state PASS|FAIL|NOT_RUN|BLOCKED|INTEGRATED] [--send] [--to RUN_ID|run:RUN_ID]
        Durable <state dir>/pipeline/<plan id>/<safe task>__lead-report.json (plan, task, at, sha, summary = first
        non-empty body line capped at 200 characters, full body, plus state when given). Integration targets use
        that repo's checkout to check --sha; run-lead uses the first plan repo. With --subtask (plan tasks only),
        writes <task>@<sid>__report.json with the same fields plus subtask; SID matches ^[A-Za-z0-9][A-Za-z0-9_.-]*$.
        --send records first, then sends exactly one line `<plan>/<task> <STATE> @<sha10>: <summary> (details: status)`
        capped at 200 characters, shortening the summary and keeping the suffix, through `orca orchestration send
        --type status`. STATE: --state, else the task's verify verdict state at that SHA, else NOT_RUN. --to overrides
        report-to.json: tasks.<task> then run_lead for a plan task; run_lead for integration; owner for run-lead.
        No Orca or no address prints the full command and exits 0. Failed send exits 1 after the record is written;
        success prints `sent: <line>`. Exit 2 for a bad target, --sha, empty body, --subtask on a special target, or
        --to without --send. Record each subtask report as it arrives for a replacement lead.
  integrate <plan.json> --task ID [--dry-run] [--no-wait] [--timeout SECONDS] [--send]
        Merge a current verified/reported task into the checked-out topic under its per-plan/repo lock;
        --dry-run checks without merging. Exit 1 blockers, 2 usage/protected topic, 3 conflict (aborted), 4 busy lock,
        5 merge failed without a conflict (topic unchanged). The lock is keyed by the resolved integration checkout;
        failure to remove it warns without changing a successful merge's result.
  integrate <plan.json> --lock-only --repo KEY [--holder NAME] [--no-wait] [--timeout SECONDS] -- <command ...>
        Run a command without a shell in the integration checkout under the same lock (e.g. run-lead commits).
  sync <plan.json> --task ID [--send]
        after task ID moved (its task branch tip, else its review PASS), per stacked dependent whose HEAD lacks that SHA:
        prints the `git merge` it needs and records <dependent>__sync.json, which status shows until the dependent's
        HEAD contains the SHA (a message is only a nudge). --send also runs `orca orchestration send --type status` to
        the dependent's lead (task orca_run, else its Orca worktree). Exit 0, 1 when a send failed, 2 usage.
  nudge <plan.json> [--task ID] [--idle SECONDS] [--stall SECONDS] [--orca-run RUN_ID]... [--send]
        finds start prompts that stayed unsubmitted in a task session's terminal. Per task with a task worktree it lists
        the Orca terminals of that worktree (`orca terminal list --json`, read-only) and reads each screen (`orca
        terminal read --screen --json`). A terminal is STUCK only when its screen still shows `Read your task spec at
        <a spec file of this plan>` on a composer line, alone or after a composer marker (`>`, `|` and the like; an
        echoed command that carries the pointer is no pointer; a wrapped pointer is joined). When horizontal rules are
        present, the pointer must start in the composer region; activity after it indicates submission. Its last output is older
        than --idle seconds (default 120) and the task made no progress since the spec file was written (no new commit
        on the task branch, no new lead report, no new review or QA verdict). An implement spec
        (`<task>-implement-<digest>.md`) counts only its own subtask's progress (a review or QA verdict of the subtask
        whose implementer record names that spec, or a commit on its child branch); an unmapped one counts none.
        One row per terminal: task, handle, idle seconds, ok or STUCK, reason, and for a STUCK one the exact send
        command. --send runs `orca terminal send --terminal H --text <CR>` once per STUCK terminal and writes <task>__nudge.json (handle, time, spec path); a spec that was already nudged is never
        sent again: `nudged, still stuck: relaunch the session`. Without --send nothing is written. Orca missing or
        unreachable: a note, exit 0. Exit 1 when a send failed, 2 usage. status shows a `stuck?:` note on a task whose
        last nudge record shows it still stuck and which made no progress since.
        It then checks the Orca workers of the task leads' Runs (task `orca_run` of the listed tasks, plus --orca-run,
        repeatable; none: `nudge: no Orca Run named ...: stalled workers not checked`) for STALLED sessions, read-only.
        Per Run `orca orchestration worker-list --full`; a settled or released worker is skipped. Per running worker
        `orca orchestration worker-show --dispatch <id> --full --json` and the last output of its agent terminal
        (agentTerminalHandle in `orca terminal list` of its worktree). A worker whose observation.agentWait is set is
        `ok  waiting on a human`; a terminal silent for less than --stall seconds (default 900) is `ok  active`; missing
        data is `ok ... (no opinion)`. Otherwise one row `<run>  <dispatch>  idle <n>s  STALLED  <reason>`: `no turn
        start` (the last dispatch_input effect is `turn_unobserved`, or the worker has no dispatch_input effect at all
        and lastError says the turn start was not observed) or `turn ended without worker_done`, then a `re-dispatch:` line (read the terminal, `worker-stop`, dispatch a
        fresh session with the same phase, `worker-release`). --send never sends anything for a STALLED row and nothing
        is written for it; a STALLED row does not change the exit code.
  status <plan.json> [--orca-run RUN_ID]... [--json]
        how far each task got (pending, implementing, candidate, reviewed, integrated, qa), derived from git and
        the recorded verdicts, with the next command per task and the ready wave: how a new lead session resumes a
        run. Schema docs/schemas/pipeline-status.schema.json. Exit 1 when the plan is invalid. A signed, status-only
        approve-record commit never makes a task review or task QA STALE; integration QA still reruns at the HEAD after
        it, so its checks grade the signed approval. Each task row lists its leftover Orca child worktrees (`children`: branch or directory `<task branch>--*`) with a note: merge, then
        `orca worktree rm --worktree path:<child>`.
        A tier XS task, as the gate sees it: its branch is plan.topic (the run lead's edits and commit), a candidate
        names `--phase review`, after the review PASS the run lead's task tier command and QA record at the topic
        HEAD, and that QA PASS stands in for the integration QA (only for the only task of its checkout; in a
        multi-task plan it is the task's QA and the integration QA follows once every task of the repo has its QA).
        Once every task of a repo is integrated and integration QA is due, next names `dispatch --task
        integration:<repo> --phase integrate --runner orca`; the one-task tier XS path keeps its lead QA command.
        With a task lead's Orca Run (task `orca_run` in the plan, or --orca-run, repeatable) it also lists the Run's
        settled workers that are not released (`orca orchestration worker-list --run <id> --json`, read-only) and puts
        their `orca orchestration worker-release --dispatch <id>` first in `next`; a running worker is no finding;
        no orca or a failing call is a NOT_AVAILABLE line, never an error. With --json the "Workers:" lines go to
        stderr (stdout stays the status schema). The worker-list call asks for --full rows (the concise row lacks the
        resource); on an unknown --full flag it retries without it for the remaining pages. Concise rows use only
        terminalState for release and state for settledness (a row released through terminalState needs no state);
        missing fields are noted as checks that could not run.
        Full rows also use resource release/ownership state, releaseCompletedAt, and projection resource state.
        Lineage-only children must have the topic or a <topic>-* branch (also with an Orca prefix);
        foreign and detached siblings are excluded.
        Per task notes: `lead report: <at> @<sha10> <summary>` from the `report` record
        (plus `(stale: task HEAD is <sha10>)` when the task HEAD moved on), and once the task has commits
        `READY_FOR_PR: yes` (lead report, PASS review and PASS QA at the task HEAD) or `READY_FOR_PR: no (<first
        missing thing>)`. With --json each task row also carries them as fields, computed with the notes:
        `lead_report` ({at, sha, summary, current}, null without a record) and `ready_for_pr` ({ready, missing}, null
        when no READY_FOR_PR note applies); the top-level `model_scope_widen` lists the plan's valid model scope
        widenings (the entry fields plus `text`, [] when none) whose `model scope widening:` lines go to stderr.
        Each integration report is a note on every task row of its repo: `integration report: <at> @<sha10> <STATE>
        <summary>`; --json also has integration_reports ({repo: {at, sha, state, summary}}). A run-lead report prints
        `Run lead: <at> @<sha10> <summary>` after the task table; --json has run_lead_report ({at, sha, summary} or null).
        With an Orca Run (read-only `orca orchestration check --run R --all --json`, never marks a
        message read; any failure is no opinion) a `task done: <id>` message is shown as a note when no durable record
        exists. Test slots held by a run in one of the plan's checkouts (`<state dir>/locks/run-all-slots/<n>/`, written
        by tests/run-all.sh) print as `Slots: slot <n> held by PID <pid> in <checkout> since <start>` with whether the
        PID is alive and the slot's last progress (stderr with --json, where `slots` also carries them: slot, pid,
        winpid, alive, checkout, started and progress, null before the first one, the same entries as cleanup --json);
        status never stops the process. It prints a stop command only for a slot left by a verify dispatch: a slot
        whose holder is alive (or cannot be checked) in a task worktree of the plan (the task branch's worktree or one
        of its children) where, at or after the slot's start, that task's verify reported (a `qa` verdict or a
        `review` FAIL of the task or a subtask) or a verify worker of the task's Orca Run in that checkout was released
        (releaseCompletedAt, else releaseRequestedAt of a released row). Only verify workers count: a worker whose
        Orca task title (one read-only `orca orchestration task-list --run <run> --json` per Run with a released
        worker, only while a slot is held) is `verify <plan>/<task>[/<subtask>]`; an implement or fix worker, or one
        whose title is unknown, flags nothing. It prints `Slots: LEFT BY VERIFY slot <n>
        held by PID <pid> ... in <checkout> since <start>: task <id>: <what reported or was released, when> ...; stop
        that PID only: <command>` (`kill <pid>`, or `taskkill //PID <winpid> //T //F` when the slot has a Windows PID;
        stderr with --json, a text line only: the schema's slot entries take no extra field), a note on the task row
        and the command first in `next`; status never runs it.
        Stacked siblings (a dependency D and the tasks stacked on it, while one of their branches exists and one of
        them is not integrated) get the note `stacked siblings <ids> on D: sibling worktrees, not children of D's
        worktree; merge order <D branch>, then <dependent branch> ... into <topic> (dependency first, git merge
        --no-ff); git branch -d a branch only after its merge` on D's and each dependent's row (a branch already merged
        or gone is marked so). A `sync:` note shows only for the task's current dependency.
        Last, `Context: <context line>` (see `context`) for the current directory, the run lead's checkout (the text
        form only: nothing with --json, on stdout or stderr).

  cleanup <plan.json> [--after-merge] [--orca-run RUN_ID]... [--json]
        CLEAN when the run left no worktree or task branch (<topic>-*) and no settled worker of a named Orca Run
        (as in status) is unreleased; with --after-merge, also lists removal of its integration worktree and
        lists local and origin branch deletion for plan branches contained in origin/<base> (the repo's base; one
        `git fetch --quiet origin <base>` per repo first, a failed fetch is a KEPT note; the local <base> only when
        origin/<base> does not exist). Otherwise prints removal commands and
        `orca orchestration worker-release --dispatch <id>` per unreleased worker, names each leftover child worktree
        as "child of <task>" (`orca worktree rm` once merged), names the rest, and reminds to
        release every worker session. `orca worktree rm` removes asynchronously: before the first `git branch -d` of a
        repo it prints one `<pipeline> orca-wait --gone --worktree <path>` per path it removes through
        `orca worktree rm` (a branch is deleted only once its worktree record is gone). The same concise worker
        fallback and plan-branch lineage filter as status apply.
        Orca unavailable: NOT_AVAILABLE, the state is unchanged. Exit 0 CLEAN, 1 LEFTOVER.
        A task worktree git lists as prunable (its directory is gone), a leftover task directory (empty or not, named
        <topic>-<id> with / as -, no longer a git worktree) and an Orca record of such a removed worktree are
        LEFTOVER, never CLEAN: `git -C <repo> worktree prune`, then `orca worktree rm --worktree path:<dir>` once the
        directory is free (a process holds a directory Windows reports busy: the user decides, cleanup names no PID it
        cannot see and never stops a process). Before a task worktree is removed it names the Orca terminals bound to it
        (read-only `orca terminal list`) and tells the task lead to confirm each released worker's CLI exited.
        For such a leftover directory it lists `BUSY?` candidates from a read-only process listing (Windows: PowerShell
        Get-CimInstance Win32_Process, 20 s timeout; elsewhere `ps`): processes whose command line names the directory and
        an orphaned `wsl.exe ... sleep infinity` (its parent is gone), with PID, command and start time; the user decides,
        no kill command is ever printed, and a failing probe names nothing. It also prints `SLOT` lines for held test
        slots in the plan's checkouts, as status does (`slots` in --json).
        Stacked siblings print as `STACK <repo>: stacked siblings ... merge order ...` after the KEPT lines (`stacked`
        in --json: repo, dep, dependents, order, states merged|not merged|gone, text); they never change the state. A
        stacked dependent's worktree is a task worktree, never "child of <dependency>".

Read-only against the repos except integrate and plan-edit --commit (other mutations are printed commands).
Never fetches, pushes or creates worktrees. Exit 2 = usage error.
"""
import argparse
import bisect
import contextlib
import glob
import hashlib
import io
import json
import os
import re
import shlex
import shutil
import subprocess
import sys
import tempfile
import time
from datetime import datetime, timezone
from types import SimpleNamespace

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
sys.path.append(os.path.join(HERE, "lib"))
import fstate  # noqa: E402
import pipeline_board  # noqa: E402
import pipeline_route as pr  # noqa: E402
import model_policy  # noqa: E402
import subagent_policy  # noqa: E402
import orca_cmd  # noqa: E402
import plan_paths  # noqa: E402
import pipeline_integrate  # noqa: E402
from shells import find_bash  # noqa: E402

SCHEMA = "rpg-factory.pipeline-plan/1"
# task and subtask ids: the schemas' pattern (pipeline-plan, pipeline-subplan); validate, subplan validate, dispatch and
# verdict share it, and verdict file names use the id as is
ID_PATTERN = "^[A-Za-z0-9][A-Za-z0-9_.-]*$"
ID_RULE = "letters, digits, - _ ., starting with a letter or digit"


def id_ok(x):
    return isinstance(x, str) and re.fullmatch(ID_PATTERN[1:-1], x) is not None


def die(msg, code=2):
    print(f"factory-pipeline: {msg}", file=sys.stderr)
    raise SystemExit(code)


def load_registry(path):
    defaults = path == "none" or not os.path.isfile(path)
    if defaults:
        if path != "none":
            print(f"factory-pipeline: registry {path} not found: using skills/delivery/pipeline-defaults.json",
                  file=sys.stderr)
        path = os.path.join(ROOT, "skills", "delivery", "pipeline-defaults.json")
    with open(path, encoding="utf-8") as fh:
        reg = json.load(fh)
    if defaults:
        reg["_defaults"] = True  # private mark: pipeline_argv adds `--registry none` to the commands printed for a next session
    return reg


def pipeline_argv(reg):
    """The command prefix printed for a next session: python3 -B <this script>, plus `--registry none` when the defaults are
    in effect (the next session would otherwise load the RPG registry); with a registry nothing is added."""
    argv = ["python3", "-B", os.path.abspath(__file__)]
    return argv + ["--registry", "none"] if reg.get("_defaults") else argv


def settings(reg):
    p = reg.get("pipeline")
    if not p:
        die("registry has no `pipeline` block")
    return p


# One verb run, one answer: `rev-parse` and `worktree list` repeat across the status/gate/dispatch/verdict helpers, so
# main() keeps their results for the duration of the verb (never in a file, never across processes). The memo is off
# by default: a caller that imports this module (a test, a library user) changes git between calls and always gets a
# fresh answer. Every git call that can move a ref or a worktree (anything outside GIT_READ_VERBS: add, commit, ...)
# drops the memo, so a later read sees the write.
GIT_MEMO_VERBS = (("rev-parse",), ("worktree", "list"))
GIT_READ_VERBS = {"rev-parse", "rev-list", "diff", "merge-base", "status", "show", "diff-tree", "for-each-ref",
                  "remote", "ls-tree", "ls-files", "log", "cat-file", "hash-object"}
_GIT_MEMO = {}
_GIT_MEMO_ON = False


def git(repo, *args):
    memo_key = None
    if _GIT_MEMO_ON and any(args[:len(v)] == v for v in GIT_MEMO_VERBS):
        memo_key = (os.path.normcase(os.path.normpath(repo)), args)
        if memo_key in _GIT_MEMO:
            return _GIT_MEMO[memo_key]
    elif _GIT_MEMO_ON and args[:1] and args[0] not in GIT_READ_VERBS:
        _GIT_MEMO.clear()  # a possible write: no cached ref or worktree list survives it
    try:
        r = subprocess.run(["git", "-c", "core.quotePath=false", "-C", repo, *args], capture_output=True,
                           text=True, timeout=60, encoding="utf-8", errors="replace", stdin=subprocess.DEVNULL)
    except (OSError, subprocess.SubprocessError):
        return None, 1  # a failed launch or a timeout is not an answer: never kept
    # ASCII whitespace only: str.strip() also drops Unicode spaces (U+00A0), which a raw path name may end in
    out = (r.stdout.strip(" \t\r\n\f\v"), r.returncode)
    if memo_key is not None:
        _GIT_MEMO[memo_key] = out
    return out


def git_blob(repo, head, path):
    """`git show <head>:<path>` unstripped (line numbers must match the file), or None when it cannot be read."""
    try:
        r = subprocess.run(["git", "-C", repo, "show", f"{head}:{path}"], capture_output=True, text=True, timeout=60,
                           encoding="utf-8", errors="replace", stdin=subprocess.DEVNULL)
    except (OSError, subprocess.SubprocessError):
        return None
    return r.stdout if r.returncode == 0 else None


# ---------------------------------------------------------------- tier

def tier_of(ctx, pipe, lines=None):
    """lines: the changed-line count of the change when the caller measured it (tier --plan with a checkout, and a plain
    tier whose judged repos have a checkout: snapshot_lines), else None (counts as 0)."""
    repos = tier_repos(ctx)
    modules = sorted({m for r in repos for m in r.get("touched", [])})
    files = sum(1 for r in repos for f in r.get("files", []) if f.get("source") in ("given", "branch"))
    # XS judges every file of the change, uncommitted ones included: one path that is not prose is above XS
    paths = sorted({f.get("path", "") for r in repos for f in r.get("files", [])})
    contracts = sorted({c["id"] for r in repos for c in r.get("contracts", [])})
    generated = sorted({h if isinstance(h, str) else h.get("path", "?") for r in repos for h in r.get("generated_hits", [])})
    facts = {"repos": [r["repo"] for r in repos], "modules": modules, "files": files, "contracts": contracts, "generated": generated}
    if lines is not None:
        facts["changed_lines"] = lines

    def fits(t):
        rule = pipe["tiers"][t]
        why = []
        if "max_repos" in rule and len(repos) > rule["max_repos"]:
            why.append(f"{len(repos)} repos > {rule['max_repos']}")
        if "max_modules" in rule and len(modules) > rule["max_modules"]:
            why.append(f"{len(modules)} modules > {rule['max_modules']}")
        if "max_files" in rule and files > rule["max_files"]:
            why.append(f"{files} files > {rule['max_files']}")
        if rule.get("contracts") is False and contracts:
            why.append("contract " + ", ".join(contracts))
        if rule.get("generated") is False and generated:
            why.append("generated path " + ", ".join(generated))
        return why

    reasons = {}
    if "XS" in pipe["tiers"]:  # XS first: prose only, within its file and changed-line thresholds
        why = fits("XS") + ([] if paths else ["no changed files"])
        reasons["XS"] = why + [w for w in pr.above_xs(pipe["tiers"]["XS"], paths, lines or 0) if w not in why]
        if not reasons["XS"]:
            return {"tier": "XS", "facts": facts, "above": reasons, "flow": pipe["tiers"]["XS"].get("flow", "")}
    for t in ("S", "M"):
        reasons[t] = fits(t)
        if not reasons[t]:
            return {"tier": t, "facts": facts, "above": reasons, "flow": pipe["tiers"][t].get("flow", "")}
    return {"tier": "L", "facts": facts, "above": reasons, "flow": pipe["tiers"]["L"].get("flow", "")}


PLAIN_MODULE_DIRS = ("scripts/lib", "scripts", "tests", "registry", "docs", "hooks", "commands")


def plain_module(p):
    """Module of a path in a repo the registry does not map (the plugin repo): skills/<name>, one of PLAIN_MODULE_DIRS,
    or `other` for anything else (root files, .claude, evals, changelog.d, ...)."""
    path = "/".join(x for x in str(p).replace("\\", "/").split("/") if x not in ("", "."))
    parts = path.split("/")
    if parts[0] == "skills" and len(parts) > 2:
        return "skills/" + parts[1]
    for d in PLAIN_MODULE_DIRS:
        if path.startswith(d + "/"):
            return d
    return "other"


def plain_context(key, paths):
    """A routing snapshot built from the paths alone: one repo, no contracts, no generated paths."""
    files = sorted(set(paths))
    return {"repos": [{"repo": key, "touched": sorted({plain_module(p) for p in files}),
                       "files": [{"path": p, "source": "given"} for p in files], "contracts": [], "generated_hits": []}]}


def cmd_tier(a, reg):
    pipe = settings(reg)
    lines = basis = None  # tier --plan: the changed lines of the given paths against HEAD (None without a checkout)
    if a.plan:
        if not a.repo or not a.paths:
            die("tier --plan needs --repo <plan repo key> and --paths <files>")
        plan = read_plan(a.plan, reg)
        plan["_path"] = a.plan
        info = repo_info(plan, reg, a.repo)
        checkout = bool(info["path"]) and os.path.isdir(info["path"])
        lines = changed_lines(info["path"], a.paths) if checkout else None  # nothing measured: no changed_lines fact
        basis = lines_basis(["HEAD"] if checkout else None, len(set(a.paths)))
        if not info["registry"]:
            if not info["path"]:
                die(f"repo `{a.repo}` is neither a registry repo nor in plan.repos with a path")
            out = tier_of(plain_context(a.repo, a.paths), pipe, lines)
            out["basis"] = "paths (repo not in the registry)"
            out["facts"]["lines_basis"] = basis
            return print_tier(a, out)
        a.rest = ["--repo", info["registry"], "--paths", *a.paths, *a.rest]
    elif a.repo or a.paths:
        die("--repo/--paths go with --plan; for a registry repo pass them after `--` to factory-context.sh")
    if a.context_json:
        with open(a.context_json, encoding="utf-8") as fh:
            ctx = json.load(fh)
    else:
        argv = [find_bash() or "bash", os.path.join(HERE, "factory-context.sh"), *a.rest, "--json"]
        r = subprocess.run(argv, capture_output=True, text=True, encoding="utf-8", errors="replace")
        if r.returncode != 0:
            die("factory-context.sh failed: " + (r.stderr or r.stdout).strip()[:400], 1)
        ctx = json.loads(r.stdout)
    if basis is None:  # the plain form: the changed lines of the snapshot's files in each repo checkout
        lines, basis = snapshot_lines(ctx, rest_base(a.rest))
    out = tier_of(ctx, pipe, lines)
    out["facts"]["lines_basis"] = basis
    return print_tier(a, out)


def numstat_lines(out):
    """Added plus removed lines of `git diff --numstat` output (a binary file counts 0)."""
    n = 0
    for line in (out or "").splitlines():
        added, removed = (line.split("\t") + ["", ""])[:2]
        n += int(added) + int(removed) if added.isdigit() and removed.isdigit() else 0
    return n


def diff_lines(repo_path, paths, ref="HEAD"):
    """Changed lines of `paths` in a checkout: `git diff --numstat <ref>` (the working tree against `ref`) plus the lines
    of the untracked ones. 0 when unknown (no checkout, git fails)."""
    if not repo_path or not paths or not os.path.isdir(repo_path):
        return 0
    n = 0
    for i in range(0, len(paths), 200):  # chunks keep the command line short
        chunk = list(paths[i:i + 200])
        out, rc = git(repo_path, "diff", "--numstat", "--no-renames", ref, "--", *chunk)
        n += numstat_lines(out) if rc == 0 else 0
        untracked, rc = git(repo_path, "ls-files", "--others", "--exclude-standard", "--", *chunk)
        for f in (untracked or "").splitlines() if rc == 0 else []:
            try:
                with open(os.path.join(repo_path, f), encoding="utf-8", errors="replace") as fh:
                    n += sum(1 for _ in fh)
            except OSError:
                pass
    return n


def changed_lines(repo_path, paths):
    """Changed lines of a working change in `paths` (tier --plan): diff_lines against HEAD."""
    return diff_lines(repo_path, paths, "HEAD")


def lines_basis(refs, nfiles):
    """What a tier measured as changed lines: the diff refs and the number of files, or `not measured` (refs None)."""
    if refs is None:
        return "not measured (no checkout)"
    return f"git diff --numstat {', '.join(refs)} plus untracked, {nfiles} file(s)"


def tier_repos(ctx):
    """The repo entries of a routing snapshot that tier_of judges: touched ones and those with given files."""
    return [r for r in ctx.get("repos", []) if r.get("touched") or any(f.get("source") == "given" for f in r.get("files", []))]


def rest_base(rest):
    """The `--base B` or `--base=B` of the factory-context.sh args (the last one), or None."""
    base = None
    for i, x in enumerate(rest or []):
        if x == "--base" and i + 1 < len(rest):
            base = rest[i + 1]
        elif x.startswith("--base="):
            base = x.split("=", 1)[1]
    return base or None


def snapshot_lines(ctx, given_base=None):
    """(lines, basis) of a routing snapshot (plain tier): for every judged repo with a checkout (`path` is a directory),
    the changed lines of its files against the merge-base of a base and HEAD, plus untracked ones. The base is the
    repo's `branch_diff_base` (the branch scan of factory-context.sh), else `given_base` (the `--base` of the args:
    with --paths factory-context.sh leaves branch_diff_base null), else none: against HEAD. When `git merge-base` fails
    the repo is measured against HEAD and the basis says so (`HEAD (merge-base <base> HEAD failed)`); `--end-of-options`
    keeps a base starting with '-' from reaching git as an option. lines is None when no repo has a checkout."""
    total, refs, nfiles = None, [], 0
    for r in tier_repos(ctx):
        path = r.get("path")
        files = sorted({f.get("path") for f in r.get("files", []) if f.get("path")})
        if not path or not os.path.isdir(path):
            continue
        ref, label = "HEAD", "HEAD"
        base = r.get("branch_diff_base") or given_base
        if base:
            mb, rc = git(path, "merge-base", "--end-of-options", base, "HEAD")
            if rc == 0 and mb:
                ref, label = mb.split()[0], f"$(git merge-base {base} HEAD)"
            else:
                label = f"HEAD (merge-base {base} HEAD failed)"
        total = (total or 0) + diff_lines(path, files, ref)
        nfiles += len(files)
        if label not in refs:
            refs.append(label)
    return total, lines_basis(refs if total is not None else None, nfiles)


def print_tier(a, out):
    if a.json:
        print(json.dumps(out, indent=2))
    else:
        f = out["facts"]
        print(f"Tier: {out['tier']}  ({len(f['repos'])} repo(s), {len(f['modules'])} module(s), {f['files']} file(s), "
              + (f"{f['changed_lines']} changed line(s), " if "changed_lines" in f else "")
              + f"contracts: {', '.join(f['contracts']) or 'none'}, generated: {', '.join(f['generated']) or 'none'})")
        if out.get("basis"):
            print(f"  basis: {out['basis']}; modules: {', '.join(f['modules'])}")
        if f.get("lines_basis"):
            measured = f"{f['changed_lines']} (" if "changed_lines" in f and not f["lines_basis"].startswith("not ") else ""
            print(f"  changed lines: {measured}{f['lines_basis']}{')' if measured else ''}")
        for t, why in out["above"].items():
            if why:
                print(f"  above {t}: " + "; ".join(why))
        print("Flow: " + out["flow"])
    return 0


# ---------------------------------------------------------------- model grades

TIER_GRADE = {"XS": "light", "S": "light", "M": "standard", "L": "heavy"}
TIERS = tuple(TIER_GRADE)
ICASE = os.name == "nt"  # the file system folds case: owned paths compare case-insensitively (tests force it on Linux)


def route_path(p):
    """A path as the routing engine sees it: forward slashes, no empty or `.` segments (a trailing slash stays, it marks
    a directory), so ./a//b and a/b grade alike. The repo root (`.`, `./`) is the empty path."""
    s = str(p).replace("\\", "/")
    segs = [x for x in s.split("/") if x not in ("", ".")]
    return ("/" if s.startswith("/") else "") + "/".join(segs) + ("/" if segs and s.endswith("/") else "")


def registry_spellings(reg, key):
    """Every path the registry names in repo `key` (module paths, plain generated paths, contract ends), globs left out."""
    out = set()
    for m in reg.get("modules") or []:
        if m.get("repo") == key:
            out.update(x for x in (m.get("paths") or []) + (m.get("generated") or []) if not x.startswith("**/"))
    for c in reg.get("contracts") or []:
        out.update(e["path"] for e in [c.get("source") or {}] + (c.get("copies") or [])
                   if e.get("repo") == key and e.get("path") and not e["path"].startswith("**/"))
    return out


def registry_case(reg, key, p):
    """`p` with its leading segments in the registry's spelling where the file system folds case (ICASE), so the
    case-sensitive routing engine sees BACKEND/SHARED/PROTO/WIRE.PROTO as backend/shared/proto/wire.proto. The longest
    registry path that `p` lies in, or that lies in `p`, supplies the spelling; the rest of `p` keeps its own case."""
    if not ICASE or not p:
        return p
    segs = p.rstrip("/").split("/")
    low = [x.lower() for x in segs]
    best = []
    for e in registry_spellings(reg, key):
        es = e.rstrip("/").split("/")
        k = 0
        while k < min(len(es), len(segs)) and es[k].lower() == low[k]:
            k += 1
        if (k == len(es) or k == len(segs)) and k > len(best):
            best = es[:k]
    return "/".join(best + segs[len(best):]) + ("/" if p.endswith("/") else "")


def is_dir_path(p, repo_path):
    """An owned path names a directory: the repo root, a trailing slash, a directory on disk in the checkout (read only),
    or, absent from disk, a last segment without an extension. So Editor/Codegen/Generated and
    Editor/Codegen/Generated/ grade alike."""
    if p == "" or p.endswith("/"):
        return True
    if repo_path:
        full = os.path.join(repo_path, p)
        if os.path.isdir(full):
            return True
        if os.path.exists(full):
            return False
    return "." not in p.rsplit("/", 1)[-1].lstrip(".")


def grade_paths(reg, key, paths, repo_path):
    """Owned paths in the one spelling grading compares: route_path, the registry's case where the file system folds
    case, and a trailing slash on every directory. The root stays the empty path."""
    out = []
    for p in paths:
        q = registry_case(reg, key, route_path(p)) if key else route_path(p)
        out.append(q + "/" if q and not q.endswith("/") and is_dir_path(q, repo_path) else q)
    return out


def static_resolve(reg, key, paths):
    """resolve.jq over the given paths alone (no git state, so the result never drifts with the branch), or None with
    the reason when jq is missing or fails."""
    files = [{"path": p, "status": "M", "source": "given"} for p in paths]
    try:
        r = subprocess.run(["jq", "-c", "--arg", "repo", key, "--argjson", "files", json.dumps(files), "--argjson", "subst",
                            "{}", "--argjson", "tools", "{}", "-f", os.path.join(HERE, "lib", "resolve.jq")],
                           input=json.dumps(reg), capture_output=True, text=True, timeout=60, encoding="utf-8",
                           errors="replace")
    except (OSError, subprocess.SubprocessError) as e:
        return None, f"jq unavailable ({e.__class__.__name__})"
    if r.returncode != 0:
        return None, "routing engine failed: " + (r.stderr or "").strip()[:200]
    try:
        return json.loads(r.stdout), None
    except ValueError:
        return None, "routing engine printed no JSON"


def lead_domains(reg, res):
    """Sorted domains of the lead skills of a resolve.jq result, mapped as factory-context.sh does (the skill's registry
    `domain`, engineering when it names none)."""
    skills = reg.get("skills") or {}
    return tuple(sorted({(skills.get(s.get("skill")) or {}).get("domain", "engineering")
                         for s in res.get("suggested_skills") or [] if s.get("role") == "lead"}))


def paths_by_domain(reg, key, paths):
    """[(label, paths)]: the task paths of registry repo `key` grouped by the routing domain of their lead skills, in order
    of first appearance. run-checks.py refuses the paths of several domains in one call (factory-context.sh exits 3,
    AMBIGUOUS), so the gate calls it once per group. One group (label "") is the single call of every path: all paths
    share one domain key, or routing is unavailable (jq missing), or the rest cannot be told apart. A path whose key is
    empty (no lead) joins the first group. A path routing as several domains keeps its own group, which run-checks
    then rejects by name."""
    paths = list(paths)
    whole = [("", paths)]
    spelled = [registry_case(reg, key, route_path(p)) for p in paths]
    res, _ = static_resolve(reg, key, spelled)
    if res is None or len(lead_domains(reg, res)) <= 1:
        return whole  # the paths together are not ambiguous: no behaviour change
    groups, loose = {}, []
    for p, q in zip(paths, spelled):
        one, _ = static_resolve(reg, key, [q])
        if one is None:
            return whole
        d = lead_domains(reg, one)
        if d:
            groups.setdefault(d, []).append(p)
        else:
            loose.append(p)
    if len(groups) <= 1:
        return whole
    first = next(iter(groups))
    groups[first] = [p for p in paths if p in groups[first] or p in loose]
    return [("/".join(d), ps) for d, ps in groups.items()]


def fold(p):
    return p.lower() if ICASE else p


def covers(a, b):
    """Path `a` (a file, or a directory with or without its trailing slash; the empty path is the repo root) is `b` or
    contains it: resolve.jq's path_matches, used both ways for owned paths. Case-insensitive where the file system is."""
    a, b = fold(a).rstrip("/"), fold(b).rstrip("/")
    return a == "" or b == a or b.startswith(a + "/")


def overlaps_entry(entry, p, roots=()):
    """A registry contract end or generated path `entry` and an owned path `p` (grade_paths: a directory ends with `/`,
    the root is empty) overlap when either contains the other. A `**/*<suffix>` glob matches a file with that suffix,
    and any owned directory that contains a root (`roots`: the paths of the module the glob belongs to) or lies inside
    one; with no roots (a contract glob) any owned directory may hold a match."""
    if entry.startswith("**/*"):
        if fold(p).endswith(fold(entry[4:])):
            return True
        if not (p == "" or p.endswith("/")):
            return False
        return not roots or any(covers(p, r) or covers(r, p) for r in roots)
    return covers(entry, p) or covers(p, entry)


def owned_overlap(reg, key, owned):
    """Contracts and generated paths of registry repo `key` an owned path (grade_paths spelling) overlaps either way.
    resolve.jq maps a file to what contains it; an owned directory must also count what it contains
    (backend/shared/proto/ holds wire.proto). A handoff contract counts only with its source end, as in resolve.jq."""
    contracts = []
    for c in reg.get("contracts") or []:
        ends = [(e, e is c.get("source")) for e in [c.get("source") or {}] + (c.get("copies") or [])
                if e.get("repo") == key and e.get("path")]
        hits = [src for e, src in ends if any(overlaps_entry(e["path"], p) for p in owned)]
        if hits and (c.get("kind") != "handoff" or any(hits)):
            contracts.append(c["id"])
    generated = []
    for m in reg.get("modules") or []:
        if m.get("repo") != key:
            continue
        for g in m.get("generated") or []:
            generated += [{"path": p or ".", "generated_by": g} for p in owned if overlaps_entry(g, p, m.get("paths") or [])]
    return contracts, generated


def task_context(plan, reg, task):
    """(routing snapshot of the task's owned paths alone, or None, reason). Each task resolves on its own: a batch
    would let one task's paths change another's result (a handoff copy counts only next to its source). A repo the
    registry does not know is resolved from the paths (plain_context)."""
    info = repo_info(plan, reg, task["repo"])
    if not info["registry"]:
        return plain_context(task["repo"], task["paths"]), None
    key = info["registry"]
    owned = sorted(set(grade_paths(reg, key, task["paths"], info["path"])))
    res, why = static_resolve(reg, key, owned)
    if res is None:
        return None, why
    contracts, generated = owned_overlap(reg, key, owned)
    contracts = sorted({c["id"] for c in res.get("contracts", [])} | set(contracts))
    files = res.get("files", [])
    return {"repos": [{
        "repo": key, "touched": sorted({f["module"] for f in files if f.get("module")}),
        "files": [{"path": f["path"], "source": "given"} for f in files],
        "contracts": [{"id": c} for c in contracts],
        "generated_hits": res.get("generated_hits", []) + generated}]}, None


def task_grades(plan, reg, policy, tasks):
    """task id -> {grade, source}: the plan's `grade`, else derived from the tier of the task's owned paths (S light, M
    standard, L or a contract or generated path heavy), else the policy's default_grade."""
    out, todo = {}, []
    for t in tasks:
        if t.get("grade") in model_policy.GRADES:
            out[t["id"]] = {"grade": t["grade"], "source": "plan"}
        else:
            todo.append(t)
    for t in todo:
        ctx, why = task_context(plan, reg, t)
        if ctx is None:
            out[t["id"]] = {"grade": policy["default_grade"], "source": f"default_grade (tier unknown: {why})"}
            continue
        tier = tier_of(ctx, settings(reg))
        heavy = tier["facts"]["contracts"] or tier["facts"]["generated"]
        grade = "heavy" if heavy else TIER_GRADE[tier["tier"]]
        out[t["id"]] = {"grade": grade, "source": f"tier {tier['tier']} of the owned paths"
                        + (", contract or generated path" if heavy else "")}
    return out


def load_policy(reg):
    """The model policy (registry pipeline.models plus the personal override file); a broken one exits 1."""
    try:
        return model_policy.load(reg)
    except model_policy.PolicyError as e:
        die(str(e), 1)


# --step per dispatch phase (verify is a review session that also runs the QA); a task's optional `step` field
DISPATCH_STEPS = {"implement": ("mechanical", "impl", "impl-risk", "ui-draft"), "review": ("review", "ui-review"),
                  "verify": ("review", "ui-review"), "qa": ("qa", "qa-risk"), "integrate": ("integrate",)}
TASK_STEPS = ("ui-draft", "ui-review")
FIX_ROUNDS = 2  # fix-1, fix-2; the next FAIL blocks the task (report to the run lead)


def available_agents(pipe, plan):
    """The pipeline agents available now (pr.available: per-run marks, RPG_FACTORY_AGENTS, PATH)."""
    return [k for k, v in pr.available(pipe, plan).items() if v["available"]]


def route_session(policy, pipe, plan, step, avoid=None, prefer=None, agent=None, avail=None):
    """model_policy.resolve_step over the available agents: {agent, model, effort, step, why, same_model} plus avoid
    and prefer (so --runner agent can re-resolve the same step). agent: an explicit --agent, the only agent the chain
    may pick (an unavailable one is still dispatched as an explicit override, with one stderr warning; pipe None:
    no check). avail: the available agents (default: available_agents); none at all: every pipeline agent counts and
    the why starts with a WARNING. PolicyError when no chain entry fits."""
    note = None
    if agent:
        if pipe is not None:
            state = pr.available(pipe, plan).get(agent) or {"available": False, "why": "not a pipeline agent"}
            if not state["available"]:
                print(f"factory-pipeline: --agent {agent} is unavailable ({state['why']}): dispatching it as an "
                      "explicit override", file=sys.stderr)
        avail = [agent]
    else:
        if avail is None:
            avail = available_agents(pipe, plan)
        if not avail:
            avail, note = list(pipe["agents"]), "WARNING no agents available"
    r = model_policy.resolve_step(policy, step, avail, avoid=avoid, prefer=prefer)
    if note:
        r["why"] = f"{note}; {r['why']}"
    if agent:  # the chain was narrowed to the agent: the other entries were not "unavailable", nor is this a fallback
        r["why"] = f"explicit --agent {agent}" + ("; the implementer's family (SAME_MODEL)" if agent == avoid else "")
        r["same_model"] = None
    return dict(r, avoid=avoid, prefer=prefer)


def route_text(r):
    """`<agent> <model> <effort> (step <step>: <why>)` of a route."""
    return f"{r['agent']} {r['model']} {r['effort']} (step {r['step']}: {r['why']})"


def same_model_fallback(policy, r):
    """The unavailable agent a SAME_MODEL route stands in for: the first chain entry agent of its step other than
    the avoided (implementer's) agent."""
    chain = ((policy.get("routes") or {}).get(r["step"]) or {}).get("chain") or []
    return next((e.get("agent") for e in chain if isinstance(e, dict) and e.get("agent") != r.get("avoid")), None)


def planned_implementer(pipe, item):
    """The agent an implement route prefers: the task's or subtask's `implementer`, else agent_routing of its kind
    (pr.route with every agent counted available, as implementer_of plans it)."""
    return pr.planned(pipe, item)[0]


def explicit_reviewer(task, sub=None):
    """The reviewer a review route prefers: the subtask's, else the task's explicit `reviewer`, else None."""
    return (sub or {}).get("reviewer") or task.get("reviewer") or None


def forecast_routes(policy, pipe, plan, task, grade, avail, sub=None, impl=None):
    """The routes of a task's (or subtask's) sessions with the agents available now: implement (the task's `step`
    ui-draft, else the grade's implement step; prefer the planned implementer), review (ui-review for a task `step`,
    else review; avoid the implementer, prefer the explicit reviewer) and qa (the grade's qa step; avoid the
    implementer). impl: the agent review and qa avoid when it is known (tier XS: the run lead), else the implement
    route's agent. A value is a route dict, or {"error": text} when the policy cannot resolve the step."""
    def one(step, **kw):
        try:
            return route_session(policy, pipe, plan, step, avail=avail, **kw)
        except model_policy.PolicyError as e:
            return {"error": str(e), "step": step}
    tstep = task.get("step")
    out = {"implement": one("ui-draft" if tstep == "ui-draft" else model_policy.step_for("implement", grade),
                            prefer=impl or planned_implementer(pipe, sub or task))}
    avoid = impl or out["implement"].get("agent")
    out["review"] = one("ui-review" if tstep in TASK_STEPS else "review", avoid=avoid,
                        prefer=explicit_reviewer(task, sub))
    out["qa"] = one(model_policy.step_for("qa", grade), avoid=avoid)
    return out


def route_fields(r):
    """The printed and JSON fields of a forecast route (agent, model, effort, step, why), or None for an error."""
    return None if not r or "error" in r else {k: r[k] for k in ("agent", "model", "effort", "step", "why")}


def dispatch_route(a, pipe, plan, step, label, role, avoid=None, prefer=None, explicit=True):
    """The route of the session this dispatch starts (route_session), with `label` (the task, `<task>/<subtask>` or
    integration:<repo>) and `role` for its `model:` line. An explicit --agent (explicit=False ignores it) is the only
    agent the chain may pick; when the step has no in-scope entry for it, --model and --effort are both required (else
    usage error, exit 2). A policy that cannot resolve the step exits 1."""
    agent = a.agent if explicit else None
    try:
        r = route_session(a.policy, pipe, plan, step, avoid, prefer, agent=agent)
    except model_policy.PolicyError as e:
        if not agent:
            die(f"model policy: {e}. Nothing was dispatched.", 1)
        if not (getattr(a, "model", None) and getattr(a, "effort", None)):
            die(f"--agent {agent}: {e}; pass both --model and --effort for it. Nothing was dispatched.")
        r = {"agent": agent, "model": a.model, "effort": a.effort, "step": step, "same_model": None,
             "why": f"explicit --agent {agent} --model --effort (step {step} has no in-scope {agent} entry)",
             "avoid": avoid, "prefer": prefer}
    r["label"], r["role"] = label, role
    return r


def blocked_text(label, count):
    return (f"BLOCKED: task {label} has {count} FAIL verdicts (two fix rounds spent): report to the run lead")


def fail_rounds(plan, task_id, subtask=None):
    """{count, blocked}: count = the distinct candidate SHAs with a FAIL among the task's review and qa candidate
    verdict files (<task>__<phase>__<sha12>__<by>.json, where verify records land too; a subtask: its own
    <task>@<subtask>__... files plus the task's). blocked: count above FIX_ROUNDS and no PASS, recorded at or after
    the latest FAIL, on a candidate without a FAIL."""
    owners = [safe_name(task_id)] + ([f"{safe_name(task_id)}{SUB_SEP}{safe_name(subtask)}"] if subtask else [])
    prefixes = tuple(f"{o}__{phase}__" for o in owners for phase in ("review", "qa"))
    vdir = verdict_dir(plan)
    try:
        names = [n for n in os.listdir(vdir) if n.startswith(prefixes) and n.endswith(".json")]
    except OSError:
        names = []
    fails, passes = {}, {}
    for n in names:
        rec = fstate.read_json(os.path.join(vdir, n))
        if not isinstance(rec, dict) or rec.get("task") != task_id or not isinstance(rec.get("sha"), str):
            continue
        sha, ts = rec["sha"][:12], str(rec.get("timestamp") or "")
        if rec.get("state") == "FAIL":
            fails[sha] = max(fails.get(sha, ""), ts)
        elif rec.get("state") == "PASS":
            passes[sha] = max(passes.get(sha, ""), ts)
    last_fail = max(fails.values(), default="")
    later_pass = any(ts >= last_fail for sha, ts in passes.items() if sha not in fails)
    return {"count": len(fails), "blocked": len(fails) > FIX_ROUNDS and not later_pass}


def verdict_subtasks(plan, task_id):
    """The subtask ids that have review or qa candidate verdict files of the task (<task>@<subtask>__<phase>__...):
    status reads no subplan, so the verdict records name the subtasks whose fix rounds it checks."""
    pre = f"{safe_name(task_id)}{SUB_SEP}"
    vdir = verdict_dir(plan)
    try:
        names = sorted(n for n in os.listdir(vdir) if n.startswith(pre) and n.endswith(".json"))
    except OSError:
        return []
    out = []
    for n in names:
        if n.count("__") < 3:
            continue  # the current <task>@<subtask>__<phase>.json: its candidate file has the same record
        rec = fstate.read_json(os.path.join(vdir, n))
        sid = rec.get("subtask") if isinstance(rec, dict) and rec.get("task") == task_id else None
        if (isinstance(sid, str) and rec.get("phase") in ("review", "qa") and sid not in out
                and n.startswith(f"{pre}{safe_name(sid)}__")):
            out.append(sid)
    return out


def session_agent(a, agent):
    """The agent that actually runs a session: --runner agent starts Claude only (AGENT_FALLBACK), else the planned one."""
    return AGENT_FALLBACK if a.runner == "agent" else agent


def subagent_rule(a, reg, role, agent):
    """The one-sentence subagent rule (registry pipeline.subagents) of `role` for the agent that runs the session;
    a missing or malformed policy exits 1 with nothing dispatched."""
    try:
        return subagent_policy.rule(reg, role, session_agent(a, agent))
    except subagent_policy.SubagentPolicyError as e:
        die(f"subagent policy: {e}. Nothing was dispatched.", 1)


def session_model(a, r):
    """{agent, model, effort, step} of one dispatched session from its route r (dispatch_route): --runner agent
    re-resolves the step over Claude only (AGENT_FALLBACK); --model / --effort are explicit overrides that must stay
    inside the scope (else usage error, exit 2: nothing dispatched). Prints the session's `model: <label> <role> ->
    <agent> <model> <effort> (step <step>: <why>)` line to stderr."""
    policy = a.policy
    agent, model, effort, why = r["agent"], r["model"], r["effort"], r["why"]
    if a.runner == "agent" and agent != AGENT_FALLBACK:
        try:
            rr = route_session(policy, None, None, r["step"], r.get("avoid"), agent=AGENT_FALLBACK)
            model, effort = rr["model"], rr["effort"]
        except model_policy.PolicyError as e:
            if not (getattr(a, "model", None) and getattr(a, "effort", None)):
                die(f"--runner agent runs {AGENT_FALLBACK} only: {e}; pass --model and --effort. Nothing was dispatched.")
        agent, why = AGENT_FALLBACK, f"{why}; --runner agent runs {AGENT_FALLBACK} only"
    if (getattr(a, "model", None) or model) != model or (getattr(a, "effort", None) or effort) != effort:
        why += "; explicit --model/--effort"
    model, effort = getattr(a, "model", None) or model, getattr(a, "effort", None) or effort
    if not model_policy.in_scope(policy, agent, model, effort):
        allowed = "; ".join(f"{m}: {', '.join(e)}" for m, e in (policy["scope"].get(agent) or {}).items()) or "none"
        die(f"--model/--effort: {agent} {model} / {effort} is outside the model scope (registry pipeline.models.scope "
            f"plus override; {agent}: {allowed}). Nothing was dispatched.")
    entry = model_policy.widening_for(getattr(a, "base_policy", policy), getattr(a, "widen_entries", None),
                                      agent, model, effort)
    if entry:
        print(f"model scope widened by plan {a.plan_id}: {model_policy.widening_text(entry)}")
    print(f"model: {r.get('label', '?')} {r.get('role', '?')} -> "
          + route_text({"agent": agent, "model": model, "effort": effort, "step": r["step"], "why": why}),
          file=sys.stderr)
    return {"agent": agent, "model": model, "effort": effort, "step": r["step"], "why": why}


# ---------------------------------------------------------------- plan

def read_json_file(path, what, raw=False):
    """A JSON object from a file; utf-8-sig, since PowerShell's `Out-File`/`Set-Content` write a UTF-8 BOM. With
    raw=True, (object, the bytes read): a caller that writes the file elsewhere writes exactly what it parsed."""
    try:
        with open(path, "rb") as fh:
            data = fh.read()
        doc = json.loads(data.decode("utf-8-sig"))
    except (OSError, ValueError) as e:
        die(f"cannot read {what} {path}: {e}")
    if not isinstance(doc, dict):
        die(f"{what} must be a JSON object")
    return (doc, data) if raw else doc


def read_plan(path, reg, what="plan", raw=False):
    """A plan (read_json_file) whose no_worktree_markers replace the registry's for this run; `what` names the file in
    a read error (plan-edit: "edited copy")."""
    got = read_json_file(path, what, raw)
    plan = got[0] if raw else got
    markers = plan.get("no_worktree_markers")
    if isinstance(markers, list) and all(isinstance(m, str) for m in markers):
        reg["pipeline"] = {**reg["pipeline"], "no_worktree_markers": list(markers)}
    return got


def repo_info(plan, reg, key):
    """{key, path, base, registry} for a task repo: a registry key, or an entry of plan.repos (unregistered)."""
    own = (plan.get("repos") or {}).get(key) or {}
    rreg = reg.get("repos", {}).get(own.get("registry", key))
    path = own.get("path") or (orca_cmd.repo_checkout(reg, own.get("registry", key)) if rreg else None)
    path, path_reason = plan_paths.resolve_repo_path(path, plan.get("_path", os.path.join(os.getcwd(), "plan.json")), reg)
    if path_reason:
        die(path_reason)
    base = own.get("base") or (rreg or {}).get("default_branch")
    allowed, reason = orca_cmd.allows_worktree(reg, own.get("registry", key) if rreg else None, path)
    reason = reason.rstrip(". ") if reason else reason  # printed as "No worktree: <reason>." (no double period)
    ident = os.path.normcase(os.path.realpath(path)) if path else f"?{key}"
    return {"key": key, "registry": own.get("registry", key) if rreg else None, "path": path, "base": base,
            "base_sha": own.get("base_sha"), "worktrees": allowed, "reason": reason, "identity": ident}


def same_repo(plan, reg, x, y):
    """Two plan repo keys name one checkout (a registry key and a plan.repos alias of the same path)."""
    return x == y or repo_info(plan, reg, x)["identity"] == repo_info(plan, reg, y)["identity"]


def serial_key(plan, reg, key):
    """What tasks that run one after another share: a no-worktree checkout's identity (every plan alias of it, as in
    serialize()), else the repo key."""
    info = repo_info(plan, reg, key)
    return key if info["worktrees"] else info["identity"]


def serial_count(plan, reg, key):
    """How many tasks of the plan run in the serial group of repo `key` (per-task QA when a no-worktree group has >1)."""
    me = serial_key(plan, reg, key)
    return sum(1 for t in plan.get("tasks", []) if t.get("repo") and serial_key(plan, reg, t["repo"]) == me)


def norm_path(p):
    """Repo-relative owned path in one spelling: forward slashes, no `.` or empty segments (a trailing / is kept),
    case-folded where the file system is. `..` is not resolved here: path_problem() rejects it before any comparison."""
    s = str(p).replace("\\", "/")
    p = "/".join(x for x in s.split("/") if x not in ("", "."))
    if p and s.endswith("/"):
        p += "/"
    return p.lower() if ICASE else p  # not normcase: it turns / into \ on Windows


def specs(paths):
    """Git pathspecs for owned paths, matched the way norm_path() compares them: case-insensitive where the file system
    is (Windows), so a plan path in another case finds the same changes the owned-path check accepts."""
    return [f":(icase){p}" for p in paths] if ICASE else list(paths)


def path_problem(p):
    """Why an owned path cannot be compared by prefix (absolute, or a `..` segment that leaves its directory), or None.
    Containment, exclusion and overlap checks compare spellings, so `Assets/../../x` must never reach them."""
    if not isinstance(p, str) or not p.strip():
        return "is not a non-empty string"
    s = p.replace("\\", "/")
    if s.startswith("/") or (len(s) > 1 and s[1] == ":") or s.startswith("~"):
        return "is absolute; owned paths are repo-relative"
    if ".." in s.split("/"):
        return "has a `..` segment; owned paths are repo-relative without `..`"
    return None


def task_fingerprint(task, pipe):
    """What a verdict vouches for: a changed objective, owned paths, acceptance, checks or agents invalidate it."""
    keys = {k: task.get(k) for k in ("repo", "objective", "paths", "exclusions", "acceptance", "checks", "reviewer")}
    keys["implementer"] = pr.route(pipe, task, {a: {"available": True} for a in pipe["agents"]})[0]
    if "kind" in task:
        keys["kind"] = task["kind"]
    return hashlib.sha256(json.dumps(keys, sort_keys=True).encode()).hexdigest()[:16]


def overlaps(p, q):
    a, b = norm_path(p).rstrip("/"), norm_path(q).rstrip("/")
    return a == b or a.startswith(b + "/") or b.startswith(a + "/") or a in ("", ".") or b in ("", ".")


def waves_of(tasks):
    ids = [t["id"] for t in tasks]
    deps = {t["id"]: [d for d in t.get("deps", []) if d in ids] for t in tasks}
    done, waves = set(), []
    while len(done) < len(ids):
        ready = [i for i in ids if i not in done and all(d in done for d in deps[i])]
        if not ready:
            return waves, [i for i in ids if i not in done]
        waves.append(ready)
        done.update(ready)
    return waves, []


def depends(by_id, x, y):
    """x depends on y, directly or transitively (by_id: id -> item with `deps`)."""
    seen, todo = set(), [x]
    while todo:
        for d in by_id.get(todo.pop(), {}).get("deps", []):
            if d == y:
                return True
            if d not in seen:
                seen.add(d)
                todo.append(d)
    return False


def ordered(by_id, x, y):
    """One of x, y depends on the other: they never run at once, so they may touch the same files."""
    return depends(by_id, x, y) or depends(by_id, y, x)


def serialize(waves, tasks, reg, plan):
    """Split waves so a no-worktree repo never has two tasks in one wave (they run one after another)."""
    by_id = {t["id"]: t for t in tasks}
    out = []
    for wave in waves:
        rest = list(wave)
        while rest:
            taken, used, nxt = [], set(), []
            for tid in rest:
                info = repo_info(plan, reg, by_id[tid]["repo"])
                if not info["worktrees"] and info["identity"] in used:
                    nxt.append(tid)
                    continue
                if not info["worktrees"]:
                    used.add(info["identity"])
                taken.append(tid)
            out.append(taken)
            rest = nxt
    return out


def task_qa_warnings(task):
    """pr.qa_warnings without the verify tier command: a scoped run-all check is what the verify session runs, not a
    suite an implementer would run; a suite named next to it still warns. Whether the checks name a test suite is
    read from every check, the scoped run-all ones included (they are what names the suites task QA runs)."""
    def tier_only(c):
        rest = re.sub(r"(?:\./)?tests/run-all\.sh", "", c)
        # the suites a scoped run-all names are its scope
        rest = re.sub(r"--(?:only-suites|within)(?:=|\s+)\S+", "", rest)
        return pr.mentions_runall(c) and not pr.full_run(c) and not pr.SUITE_CHECK.search(rest)
    return pr.qa_warnings(dict(task, checks=[c for c in task.get("checks", []) if not tier_only(c)]),
                          names_suite=pr.names_test_suite(task.get("checks", [])))


def xs_implementer(pipe):
    """Who implements a tier XS task: the run lead itself (registry pipeline.lead_agent); its review is the pair."""
    return pipe.get("lead_agent") or "claude"


def xs_heavy(plan, reg, rule, repo, paths):
    """Why `paths` of plan repo `repo` are above tier XS by registry pipeline.tiers.XS `contracts: false` /
    `generated: false`: the contracts and generated paths their routing snapshot names, as tier_of reports them.
    Empty when they fit or the snapshot is unknown (jq missing)."""
    if not paths or (rule.get("contracts") is not False and rule.get("generated") is not False):
        return []
    ctx, _ = task_context(plan, reg, {"repo": repo, "paths": list(paths)})
    if ctx is None:
        return []
    repos = ctx.get("repos", [])
    contracts = sorted({c["id"] for r in repos for c in r.get("contracts", [])})
    generated = sorted({h if isinstance(h, str) else h.get("path", "?") for r in repos for h in r.get("generated_hits", [])})
    why = []
    if rule.get("contracts") is False and contracts:
        why.append("contract " + ", ".join(contracts))
    if rule.get("generated") is False and generated:
        why.append("generated path " + ", ".join(generated))
    return why


def xs_shared(plan, reg, task):
    """A tier XS task in a multi-task plan that shares its checkout with another plan task (same_repo): plan.topic there
    also carries the other tasks' merges, so the XS task's own change is the diff of its owned paths from the repo base
    (validate keeps them disjoint from every other task's) and its lead QA is its task QA, never the integration QA.
    False for the one-task form (a tier XS plan, or the only task of its checkout)."""
    return pr.xs_plan(plan, task) and bool(task.get("repo")) and any(
        t is not task and t.get("repo") and same_repo(plan, reg, t["repo"], task["repo"]) for t in plan.get("tasks", []))


def xs_plan_errors(plan, reg, pipe, tasks):
    """Why a plan or task marked tier XS is not one: a tier XS plan has exactly one task; a task-level tier XS task may
    sit in a plan of any size. Either way its owned paths are all prose, at most pipeline.tiers.XS max_files and touch
    no contract or generated path when the rule forbids them (its changed lines are judged on the committed diff by the
    gate); in a multi-task plan they overlap no other task's of the same checkout, deps or not (xs_shared)."""
    xs = [t for t in tasks if pr.xs_plan(plan, t)]
    if not xs:
        return []
    rule = pipe["tiers"].get("XS")
    if not rule:
        return ["tier XS: the registry has no pipeline.tiers.XS rule"]
    errors = []
    if plan.get("tier") == "XS" and len(tasks) != 1:
        errors.append(f"tier XS: a tier XS plan has exactly one task, this one has {len(tasks)} (use tier S or M, or "
                      "mark the prose task tier XS)")
    for t in xs:
        why = pr.above_xs(rule, t.get("paths") or [])
        if t.get("repo"):
            why += xs_heavy(plan, reg, rule, t["repo"], t.get("paths") or [])
        if why:
            errors.append(f"task {t.get('id', '?')}: tier XS, but its owned paths are above XS: " + "; ".join(why))
        if plan.get("tier") == "XS" or not t.get("repo"):
            continue
        for u in tasks:
            if u is t or not u.get("repo") or not same_repo(plan, reg, t["repo"], u["repo"]):
                continue
            hit = [f"{p} ~ {q}" for p in t.get("paths") or [] for q in u.get("paths") or []
                   if isinstance(p, str) and isinstance(q, str) and overlaps(p, q)]
            if hit:
                errors.append(f"task {t.get('id', '?')}: tier XS in a multi-task plan, but task {u.get('id', '?')} owns "
                              f"overlapping paths ({'; '.join(hit)}): its diff is its owned paths, so they stay "
                              "disjoint even with deps (plan it as tier S or M)")
    return errors


WAIVER_KEYS = ("repo", "path", "owner", "date", "reason")


def worktree_waivers(plan, reg):
    """The plan's `worktree_waivers` (an owner's recorded decision that a no-worktree repo uses ONE linked worktree):
    ({repo key: entry with `canon`, the waived path as _canon spells it}, errors). Only well-formed entries of a repo
    that really takes no worktree are returned; every other entry is an error."""
    raw = plan.get("worktree_waivers")
    if raw is None and "worktree_waivers" not in plan:
        return {}, []
    if not isinstance(raw, list):
        return {}, ["worktree_waivers must be an array of {repo, path, owner, date, reason} objects"]
    out, errors = {}, []
    for i, e in enumerate(raw):
        where = f"worktree_waivers[{i}]"
        if not isinstance(e, dict):
            errors.append(f"{where}: must be an object with repo, path, owner, date and reason")
            continue
        for k in sorted(set(e) - set(WAIVER_KEYS)):
            errors.append(f"{where}: unknown key {k}")
        empty = [k for k in WAIVER_KEYS if not (isinstance(e.get(k), str) and e[k].strip())]
        if empty:
            errors.append(f"{where}: needs a non-empty string {', '.join(empty)}")
            continue
        if not re.fullmatch(r"[0-9]{4}-[0-9]{2}-[0-9]{2}", e["date"]):
            errors.append(f"{where}: date {json.dumps(e['date'])} is not YYYY-MM-DD")
            continue
        try:
            datetime.strptime(e["date"], "%Y-%m-%d")
        except ValueError:
            errors.append(f"{where}: date {json.dumps(e['date'])} is not a calendar date")
            continue
        key = e["repo"]
        if key not in (plan.get("repos") or {}) and key not in reg.get("repos", {}):
            errors.append(f"{where}: unknown repo `{key}` (neither a registry repo nor in plan.repos)")
            continue
        if key in out:
            errors.append(f"{where}: repo `{key}` is already waived (one linked worktree per repo)")
            continue
        info = repo_info(plan, reg, key)
        if info["worktrees"]:
            errors.append(f"{where}: repo `{key}` takes worktrees; a waiver is only for a no-worktree repo")
            continue
        path, why = plan_paths.resolve_repo_path(e["path"], plan.get("_path", os.path.join(os.getcwd(), "plan.json")), reg)
        if why or not path:
            errors.append(f"{where}: path {json.dumps(e['path'])}: {why or 'does not resolve'}")
            continue
        out[key] = {**e, "canon": _canon(path)}
    return out, errors


def validate(plan, reg):
    pipe = settings(reg)
    errors, warnings = [], pr.warnings(pipe, plan.get("tasks") or [])
    notes = []
    if "model_scope_widen" in plan and plan["model_scope_widen"] is None:
        errors.append("model_scope_widen: must be an array")  # the schema requires an array: null is no 'absent'
    elif "model_scope_widen" in plan:
        try:
            base_policy = model_policy.load(reg)
            widen_errors, notes = model_policy.widen_problems(base_policy, plan["model_scope_widen"])
            errors.extend(widen_errors)
        except model_policy.PolicyError as e:
            errors.append(str(e))
    if plan.get("schema") != SCHEMA:
        errors.append(f"schema must be {SCHEMA}")
    for k in ("id", "title", "topic", "tasks"):
        if not plan.get(k):
            errors.append(f"missing `{k}`")
    if plan.get("id") and plan_dir_name(plan["id"]) == PLANNER_DIR:
        errors.append(f"plan id `{plan['id']}` is reserved: its state directory `{PLANNER_DIR}` holds the planner's specs")
    if plan.get("tier") and plan["tier"] not in TIERS:
        errors.append("tier must be XS, S, M or L")
    if plan.get("deliver", "none") not in ("pr", "none"):
        errors.append("deliver must be pr or none")
    if "no_worktree_markers" in plan and (not isinstance(plan["no_worktree_markers"], list) or
            not all(isinstance(m, str) for m in plan["no_worktree_markers"])):
        errors.append("no_worktree_markers must be an array of strings")
    if "known_failing" in plan:
        kf = plan["known_failing"]
        if not isinstance(kf, list):
            errors.append("known_failing must be an array of {check, reason} objects")
        else:
            for i, e in enumerate(kf):
                if not (isinstance(e, dict) and all(isinstance(e.get(k), str) and e[k].strip() for k in ("check", "reason"))):
                    errors.append(f"known_failing[{i}]: needs non-empty string check and reason")
                    continue
                unknown = sorted(set(e) - {"check", "reason"})
                for k in unknown:
                    errors.append(f"known_failing[{i}]: unknown key {k}")
                if not unknown:  # an entry in error gets the error only, not also the known-failing warning
                    warnings.append(f"known failing at base: {e['check']} - {e['reason']}")
    errors.extend(worktree_waivers(plan, reg)[1])
    tasks = plan.get("tasks") or []
    ids = [t.get("id") for t in tasks]
    for dup in sorted({i for i in ids if ids.count(i) > 1}):
        errors.append(f"duplicate task id {dup}")
    if "integration" in ids or any(str(i).startswith("integration:") for i in ids):
        errors.append("task id `integration` is reserved for QA on the integration branch")
    if "run-lead" in ids:
        errors.append("task id `run-lead` is reserved: the run lead keeps its reports under that name")
    for i in ids:
        if i and not str(i).startswith("integration:") and not id_ok(i):
            errors.append(f"task id {json.dumps(i)} is not an id ({ID_RULE})")
    # Integration verdicts and reports share safe_name; reports also accept plan repos with no task.
    integration_names = {safe_name(f"integration:{key}"): key
                         for key in set(plan.get("repos") or {}) | {t.get("repo") for t in tasks}}
    clash = sorted({i for i in ids if isinstance(i, str)} & integration_names.keys())
    for i in clash:
        errors.append(f"task id `{i}` is reserved: the integration QA of repo {integration_names[i]} keeps its "
                      "verdicts and reports under that name")
    agents = pipe["agents"]
    for t in tasks:
        tid = t.get("id", "?")
        warnings.extend(task_qa_warnings(t))
        if t.get("kind") is not None and t["kind"] not in pr.KINDS:
            errors.append(f"task {tid}: unknown kind {t['kind']}")
        if t.get("implementer") and t["implementer"] not in agents:
            errors.append(f"task {tid}: unknown implementer {t['implementer']}")
        for k in ("id", "repo", "objective", "paths", "acceptance"):
            if not t.get(k):
                errors.append(f"task {tid}: missing `{k}`")
        info = repo_info(plan, reg, t.get("repo"))
        if not info["path"]:
            errors.append(f"task {tid}: repo `{t.get('repo')}` is neither a registry repo nor in plan.repos with a path")
        if "tier" in t and t["tier"] not in TIERS:
            errors.append(f"task {tid}: tier must be XS, S, M or L")
        impl = (xs_implementer(pipe) if pr.xs_plan(plan, t) else
                pr.route(pipe, t, {a: {"available": True} for a in agents})[0])
        if impl not in agents:
            errors.append(f"task {tid}: implementer `{impl}` is not a pipeline agent ({', '.join(agents)})")
        reviewer = t.get("reviewer") or pipe["review_pairing"].get(impl)
        if reviewer == impl:
            errors.append(f"task {tid}: reviewer `{reviewer}` is the implementer's model; cross-model review needs the pair "
                          f"({pipe['review_pairing'].get(impl)})")
        if not info["worktrees"] and t.get("worktree") is True:
            errors.append(f"task {tid}: repo `{t.get('repo')}` takes no worktree ({info['reason']}); drop `worktree: true`")
        if "orca_run" in t and not (isinstance(t["orca_run"], str) and t["orca_run"].strip()):
            errors.append(f"task {tid}: `orca_run` must be the task lead's Orca Run id (a non-empty string)")
        if "grade" in t and t["grade"] not in model_policy.GRADES:
            errors.append(f"task {tid}: grade {json.dumps(t['grade'])} is not one of {', '.join(model_policy.GRADES)}")
        if "grade_reason" in t and not isinstance(t["grade_reason"], str):
            errors.append(f"task {tid}: `grade_reason` must be a string")
        if "step" in t and t["step"] not in TASK_STEPS:
            errors.append(f"task {tid}: step {json.dumps(t['step'])} is not one of {', '.join(TASK_STEPS)} (ui-draft: "
                          "implement runs ui-draft and review ui-review; ui-review: only review runs ui-review)")
        for d in t.get("deps", []):
            if d not in ids:
                errors.append(f"task {tid}: unknown dependency {d}")
        for k in ("paths", "exclusions"):
            for p in t.get(k) or []:
                why = path_problem(p)
                if why:
                    errors.append(f"task {tid}: {k[:-1]} {p} {why}")
    errors += xs_plan_errors(plan, reg, pipe, tasks)
    by_id = {t["id"]: t for t in tasks if t.get("id")}
    for i, t in enumerate(tasks):
        for u in tasks[i + 1:]:
            if not (t.get("repo") and u.get("repo") and same_repo(plan, reg, t["repo"], u["repo"])) or ordered(by_id, t.get("id"), u.get("id")):
                continue  # tasks ordered by a dependency may touch the same files: they never run at once
            hit = [f"{p} ~ {q}" for p in t.get("paths", []) for q in u.get("paths", []) if overlaps(p, q)]
            if hit:
                errors.append(f"tasks {t.get('id')} and {u.get('id')} own overlapping paths ({'; '.join(hit)}): merge them or "
                              f"make one depend on the other")
    waves, cycle = waves_of(list(by_id.values()))
    if cycle:
        errors.append("dependency cycle among " + ", ".join(cycle))
    order = {tid: n for n, w in enumerate(waves) for tid in w}
    planned = serialize(waves, list(by_id.values()), reg, plan) if not cycle else waves
    for n, w in enumerate(planned):
        for res in pipe.get("exclusive_resources", []):
            users = [tid for tid in w for t in tasks if t.get("id") == tid and
                     (res["id"] in t.get("resources", []) or t.get("repo") in res["repos"] or
                      (plan.get("repos") or {}).get(t.get("repo"), {}).get("registry") in res["repos"])]
            if len(users) > 1:
                warnings.append(f"wave {n + 1}: {', '.join(users)} share `{res['id']}` - {res['rule']}")
    no_wt = sorted({t["repo"] for t in tasks if t.get("repo") and not repo_info(plan, reg, t["repo"])["worktrees"]})
    return {"errors": errors, "warnings": warnings, "notes": notes, "waves": planned, "order": order,
            "no_worktree_repos": no_wt}


def gradable(task):
    """A task the model preview can grade: validation's errors already name anything else (paths that are not
    non-empty repo-relative strings, an unknown grade), so the preview skips it instead of crashing."""
    return (isinstance(task, dict) and isinstance(task.get("repo"), str) and task["repo"]
            and isinstance(task.get("paths"), list) and task["paths"]
            and all(path_problem(p) is None for p in task["paths"])
            and (task.get("grade") is None or task.get("grade") in model_policy.GRADES))


def plan_models(plan, reg, errors):
    """What every session of the plan runs with (lead, and per task its grade, implement, review and QA: the step
    route's agent, model, effort, step and why with the agents available now), so the run lead sees the cost before
    any dispatch. A broken policy or a step it cannot resolve is an error."""
    pipe = settings(reg)
    try:
        policy = model_policy.load_for_plan(reg, plan)
    except model_policy.PolicyError as e:
        # a malformed model_scope_widen entry is already an error of validate() (PolicyError joins those with "; ")
        if str(e) not in errors and not all(part in errors for part in str(e).split("; ")):
            errors.append(str(e))
        return None
    out = {"lead": None, "tasks": {}}

    def pick(r, who):
        if "error" in r:
            errors.append(f"{who}: model policy: {r['error']}")
        return route_fields(r)
    avail = available_agents(pipe, plan)
    try:
        lead = route_session(policy, pipe, plan, "lead", prefer=pipe.get("lead_agent"), avail=avail)
    except model_policy.PolicyError as e:
        lead = {"error": str(e)}
    out["lead"] = pick(lead, "task lead")
    tasks = [t for t in plan.get("tasks") or [] if gradable(t) and id_ok(t.get("id"))
             and repo_info(plan, reg, t["repo"])["path"]]
    grades = task_grades(plan, reg, policy, tasks)
    for t in tasks:
        if any(t.get(k) is not None and (not isinstance(t[k], str) or t[k] not in pipe["agents"])
               for k in ("implementer", "reviewer")):
            continue  # validation already reports malformed agent fields
        g = grades[t["id"]]
        who = f"task {t['id']} ({g['grade']})"
        routes = forecast_routes(policy, pipe, plan, t, g["grade"], avail,
                                 impl=xs_implementer(pipe) if pr.xs_plan(plan, t) else None)
        out["tasks"][t["id"]] = dict(g, **{phase: pick(routes[phase], who) for phase in ("implement", "review", "qa")})
    return out


def model_text(m):
    return f"{m['agent']} {m['model']} {m['effort']} (step {m['step']})" if m else "unresolved"


def valid_widenings(plan, reg):
    """Entries safe to display even when the plan or personal policy is invalid."""
    entries = plan.get("model_scope_widen")
    if not isinstance(entries, list):
        return []
    try:
        policy = model_policy.load(reg)
    except model_policy.PolicyError:
        return []
    return [entry for entry in entries if not model_policy.widen_problems(policy, [entry])[0]]


def cmd_validate(a, reg):
    plan = read_plan(a.plan, reg)
    plan["_path"] = a.plan
    out = validate(plan, reg)
    out.pop("order")
    out["models"] = plan_models(plan, reg, out["errors"])
    out["model_scope_widen"] = plan.get("model_scope_widen", [])
    if not out["errors"]:
        out["notes"].extend(stale_verdict_notes(plan, reg))
    if a.json:
        print(json.dumps(out, indent=2))
    else:
        for e in out["errors"]:
            print("ERROR " + e)
        for w in out.get("warnings", []):
            print("WARN  " + w)
        for note in out["notes"]:
            print("NOTE  " + note)
        for entry in valid_widenings(plan, reg):
            print("Model scope widening: " + model_policy.widening_text(entry))
        for n, w in enumerate(out["waves"], 1):
            print(f"Wave {n}: {', '.join(w)}")
        if out["no_worktree_repos"]:
            print("No worktree (main checkout, one task at a time): " + ", ".join(out["no_worktree_repos"]))
        if out["models"]:
            print(f"Model: task lead {model_text(out['models']['lead'])}")
            for tid, m in out["models"]["tasks"].items():
                print(f"Model: task {tid} grade {m['grade']} ({m['source']}): implement {model_text(m['implement'])}, "
                      f"review {model_text(m['review'])}, qa {model_text(m['qa'])}")
        print("OK" if not out["errors"] else f"INVALID ({len(out['errors'])} error(s))")
    return 1 if out["errors"] else 0


def stale_verdict_notes(plan, reg):
    """One note per recorded review or QA verdict (a task's, or integration:<repo> QA) whose fingerprint no longer
    matches the plan: its objective, paths, acceptance, checks or agents changed since. Read-only; no record, none."""
    tasks = [t for t in plan.get("tasks") or [] if isinstance(t, dict) and isinstance(t.get("id"), str)]
    phases = [(t["id"], phase) for t in tasks for phase in ("review", "qa")]
    repos = dict.fromkeys(t.get("repo") for t in tasks if isinstance(t.get("repo"), str))
    phases += [(f"integration:{key}", "qa") for key in repos]
    notes = []
    for tid, phase in phases:
        if verdict_of(plan, reg, tid, phase)[1]:
            notes.append(f"recorded {phase} verdict of {tid} is stale: the task's objective, paths, acceptance, checks "
                         "or agents changed since it was recorded; re-run review/QA (status shows it)")
    return notes


def plan_task_changes(old, new):
    """Task-level difference of two plans: (added ids, removed ids, {id: [changed keys among paths/acceptance/deps]})."""
    def by_id(plan):
        return {t["id"]: t for t in plan.get("tasks") or [] if isinstance(t, dict) and isinstance(t.get("id"), str)}
    before, after = by_id(old), by_id(new)
    added = [i for i in after if i not in before]
    removed = [i for i in before if i not in after]
    changed = {}
    for tid in after:
        if tid in before:
            keys = [k for k in ("paths", "acceptance", "deps") if before[tid].get(k) != after[tid].get(k)]
            if keys:
                changed[tid] = keys
    return added, removed, changed


def cmd_plan_edit(a, reg):
    """Replace a plan by an edited copy, only when the copy validates with no error (delivery.md section 8)."""
    plan_path = a.plan
    plan_old = read_json_file(plan_path, "plan")
    copy_path = a.from_file
    # exit 2: missing, unreadable, not JSON. Read once: the bytes validated are the bytes written to the plan
    plan, data = read_plan(copy_path, reg, "edited copy", raw=True)
    if plan.get("id") != plan_old.get("id"):
        die(f"the edited copy has id {json.dumps(plan.get('id'))} but the plan has id {json.dumps(plan_old.get('id'))}: "
            "a plan edit never changes the plan id")
    if a.message is not None and not a.commit:
        die("--message needs --commit")
    plan_dir = os.path.dirname(os.path.abspath(plan_path))
    top = None
    if a.commit:  # decided before anything is replaced
        top, rc = git(plan_dir, "rev-parse", "--show-toplevel")
        if rc != 0 or not top:
            die(f"--commit: {plan_path} is not inside a git checkout")
    plan["_path"] = plan_path  # the copy is read as if it were the plan: relative repos.*.path resolve the same
    out = validate(plan, reg)
    out.pop("order", None)
    plan_models(plan, reg, out["errors"])
    for e in out["errors"]:
        print("ERROR " + e)
    for w in out.get("warnings", []):
        print("WARN  " + w)
    for note in out["notes"]:
        print("NOTE  " + note)
    if out["errors"]:
        print(f"INVALID ({len(out['errors'])} error(s)): {plan_path} not replaced" + (", nothing committed" if a.commit else ""))
        return 1
    fd, tmp = tempfile.mkstemp(prefix=".plan-edit-", suffix=".tmp", dir=plan_dir)
    try:
        with os.fdopen(fd, "wb") as fh:
            fh.write(data)
        shutil.copymode(plan_path, tmp)  # mkstemp creates 0600; keep the plan's mode
        os.replace(tmp, plan_path)
    except OSError as e:
        try:
            os.unlink(tmp)
        except OSError:
            pass
        die(f"cannot replace {plan_path}: {e}")
    added, removed, changed = plan_task_changes(plan_old, plan)
    for tid in added:
        print(f"Task added: {tid}")
    for tid in removed:
        print(f"Task removed: {tid}")
    for tid, keys in changed.items():
        print(f"Task changed: {tid} ({', '.join(keys)})")
    if not (added or removed or changed):
        print("No task-level change (paths, acceptance, deps)")
    stale = [tid for tid, keys in changed.items() if "paths" in keys or "acceptance" in keys]
    if stale:
        print(f"NOTE  changed paths or acceptance make recorded verdicts of {', '.join(stale)} stale: re-run `status` "
              "after the plan edit")
    if a.commit:
        rel = os.path.relpath(os.path.abspath(plan_path), top).replace("\\", "/")
        message = a.message or f"docs(plans): edit plan {plan.get('id')}"
        _, rc = git(top, "add", "--", rel)
        if rc != 0:
            die(f"git add {rel} failed in {top}", 1)
        _, unchanged = git(top, "diff", "--quiet", "HEAD", "--", rel)
        if unchanged == 0:
            print(f"Nothing to commit: {rel} equals HEAD")
            print("OK: plan replaced")
            return 0
        out_text, rc = git(top, "commit", "-m", message, "--", rel)  # only this path, whatever else is staged
        if rc != 0:
            print(f"ERROR git commit failed in {top}: {out_text}")
            return 1
        head, _ = git(top, "rev-parse", "--short", "HEAD")
        print(f"Committed {rel} in {top} at {head}")
    print("OK: plan replaced")
    return 0


# ---------------------------------------------------------------- subplan

SUBPLAN_SCHEMA = "rpg-factory.pipeline-subplan/1"
PLACEMENTS = ("shared", "child")  # a subtask's session: the shared task worktree (default) or an Orca child of it
SUBPLAN_KEYS = ("schema", "plan", "task", "subtasks")  # the schema's additionalProperties: false, here and per subtask
SUBTASK_KEYS = ("id", "task", "objective", "paths", "deps", "implementer", "reviewer", "placement", "reason", "checks",
                "acceptance", "kind", "grade", "grade_reason")


def validate_subplan(sub, plan, reg):
    """A task lead's split of one plan task into subtasks: same task, disjoint paths inside its owned paths (unless
    ordered by deps), known acyclic deps, waves, a pipeline agent per subtask and a reviewer of the other model."""
    pipe = settings(reg)
    agents, pairing = pipe["agents"], pipe["review_pairing"]
    errors = []
    if sub.get("schema") != SUBPLAN_SCHEMA:
        errors.append(f"schema must be {SUBPLAN_SCHEMA}")
    for k in sorted(set(sub) - set(SUBPLAN_KEYS)):
        errors.append(f"unknown key `{k}` (a subplan has {', '.join(SUBPLAN_KEYS)})")
    tid = sub.get("task")
    if tid is not None and not isinstance(tid, str):
        errors.append(f"`task` must be a string, got {json.dumps(tid)}")
        tid = None
    task = next((t for t in plan.get("tasks", []) if t.get("id") == tid), None) if tid else None
    if not tid:
        errors.append("missing `task`")
    elif task is None:
        errors.append(f"unknown task {tid}: plan {plan.get('id', '?')} has "
                      f"{', '.join(str(t.get('id')) for t in plan.get('tasks', [])) or 'no task'}")
    owned = (task or {}).get("paths") or []
    excluded = (task or {}).get("exclusions") or []
    raw = sub.get("subtasks")
    if not isinstance(raw, list) or not raw:
        errors.append("missing `subtasks`" if raw is None else "`subtasks` must be a non-empty list of objects")
        raw = []
    subs = []
    for n, s in enumerate(raw, 1):  # a malformed item is an error, never silently dropped
        if not isinstance(s, dict):
            errors.append(f"subtask #{n}: must be an object, got {json.dumps(s)}")
            continue
        sid = s.get("id") if isinstance(s.get("id"), str) and s.get("id") else f"#{n}"
        clean = dict(s)
        for k in sorted(set(s) - set(SUBTASK_KEYS)):
            errors.append(f"subtask {sid}: unknown key `{k}` (a subtask has {', '.join(SUBTASK_KEYS)})")
        if isinstance(s.get("id"), str) and s["id"] and not id_ok(s["id"]):
            errors.append(f"subtask {json.dumps(s['id'])}: id is not an id ({ID_RULE})")
        for k in ("id", "task", "objective", "implementer", "reviewer", "placement", "reason", "grade", "grade_reason"):
            if k in s and not isinstance(s[k], str):
                errors.append(f"subtask {sid}: `{k}` must be a string, got {json.dumps(s[k])}")
                clean.pop(k)
        for k in ("paths", "deps", "checks", "acceptance"):
            if k in s and not (isinstance(s[k], list) and all(isinstance(x, str) for x in s[k])):
                errors.append(f"subtask {sid}: `{k}` must be a list of strings, got {json.dumps(s[k])}")
                clean[k] = []
        subs.append(clean)
    ids = [s.get("id") for s in subs]
    for dup in sorted({str(i) for i in ids if i is not None and ids.count(i) > 1}):
        errors.append(f"duplicate subtask id {dup}")
    info = repo_info(plan, reg, task["repo"]) if task is not None and task.get("repo") else None
    for s in subs:
        sid = s.get("id", "?")
        place = s.get("placement", "shared")
        if place not in PLACEMENTS:
            errors.append(f"subtask {sid}: placement `{place}` is not one of {', '.join(PLACEMENTS)}")
        elif place == "child":
            if not (s.get("reason") or "").strip():
                errors.append(f"subtask {sid}: placement child needs a `reason` (why isolation is faster or safer)")
            if info is not None and not info["worktrees"]:
                errors.append(f"subtask {sid}: placement child in repo `{task['repo']}`, which takes no worktree "
                              f"({info['reason']}): use shared")
        for k in ("id", "objective", "paths"):
            if not s.get(k):
                errors.append(f"subtask {sid}: missing `{k}`")
        if s.get("task") not in (None, tid):
            errors.append(f"subtask {sid}: belongs to task {s['task']}, not {tid}: one subplan splits one task")
        if "grade" in s and s["grade"] not in model_policy.GRADES:
            errors.append(f"subtask {sid}: grade {s['grade']} is not one of {', '.join(model_policy.GRADES)}")
        bad = [p for p in s.get("paths") or [] if path_problem(p)]
        for p in bad:
            errors.append(f"subtask {sid}: path {p} {path_problem(p)}")
        s["paths"] = [p for p in s.get("paths") or [] if p not in bad]  # overlap and waves see only safe paths
        if task is not None:
            for p in s["paths"]:
                if not inside_owned(p, owned):
                    errors.append(f"subtask {sid}: path {p} is outside the owned paths of task {tid} ({', '.join(owned)})")
                elif excluded_by(p, excluded):
                    errors.append(f"subtask {sid}: path {p} overlaps an exclusion of task {tid}")
        if s.get("kind") is not None and s["kind"] not in pr.KINDS:
            errors.append(f"subtask {sid}: unknown kind {s['kind']}")
        if not s.get("implementer") and not s.get("kind"):
            errors.append(f"subtask {sid}: missing implementer (or kind)")
        if s.get("implementer") and s["implementer"] not in agents:
            errors.append(f"subtask {sid}: implementer `{s['implementer']}` is not a pipeline agent ({', '.join(agents)})")
        impl = pr.route(pipe, s, {a: {"available": True} for a in agents})[0]
        if impl and impl not in agents:
            errors.append(f"subtask {sid}: implementer `{impl}` is not a pipeline agent ({', '.join(agents)})")
        reviewer = s.get("reviewer") or pairing.get(impl)
        if impl in agents and reviewer == impl:
            errors.append(f"subtask {sid}: reviewer `{reviewer}` is the implementer's model; cross-model review needs the "
                          f"pair ({pairing.get(impl)})")
        elif impl in agents and reviewer not in agents:
            errors.append(f"subtask {sid}: reviewer `{reviewer}` is not a pipeline agent ({', '.join(agents)})")
        for d in s.get("deps", []):
            if d not in ids:
                errors.append(f"subtask {sid}: unknown dependency {d}")
    by_id = {s["id"]: s for s in subs if s.get("id")}
    for i, s in enumerate(subs):
        for u in subs[i + 1:]:
            if ordered(by_id, s.get("id"), u.get("id")):
                continue
            hit = [f"{p} ~ {q}" for p in s.get("paths") or [] for q in u.get("paths") or [] if overlaps(p, q)]
            if hit:
                errors.append(f"subtasks {s.get('id')} and {u.get('id')} own overlapping paths ({'; '.join(hit)}): merge "
                              "them or make one depend on the other")
    waves, cycle = waves_of(list(by_id.values()))
    if cycle:
        errors.append("dependency cycle among " + ", ".join(cycle))
    serial = None
    if info is not None:
        if not info["worktrees"]:  # Unity project: never two sub-sessions editing or importing it at once
            serial = info["reason"]
            waves = [[sid] for w in waves for sid in w]
    return {"plan": plan.get("_path"), "task": tid, "errors": errors, "warnings": pr.warnings(pipe, subs), "waves": waves, "serial": serial}


def subplan_plan_path(sub, sub_path, override=None):
    """The plan a subplan splits: --plan, or its `plan` (relative to the subplan file)."""
    path = override or sub.get("plan")
    if not path:
        die("the subplan names no `plan` and no --plan was given")
    if not override and not os.path.isabs(path):
        path = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(sub_path)), path))
    return path


def cmd_subplan(a, reg):
    sub = read_json_file(a.subplan, "subplan")
    path = subplan_plan_path(sub, a.subplan, a.plan)
    plan = read_plan(path, reg)
    plan["_path"] = path
    out = validate_subplan(sub, plan, reg)
    out["models"] = subplan_models(sub, plan, reg, out["errors"])
    if a.json:
        print(json.dumps(out, indent=2))
    else:
        for e in out["errors"]:
            print("ERROR " + e)
        for w in out.get("warnings", []):
            print("WARN  " + w)
        for n, w in enumerate(out["waves"], 1):
            print(f"Wave {n}: {', '.join(w)}")
        if out["serial"]:
            print(f"One subtask at a time (no worktree: {out['serial']})")
        if out["models"]:
            for sid, m in out["models"]["subtasks"].items():
                print(f"Model: subtask {sid} grade {m['grade']} ({m['source']}): implement {model_text(m['implement'])}, "
                      f"review {model_text(m['review'])}")
        print("OK" if not out["errors"] else f"INVALID ({len(out['errors'])} error(s))")
    return 1 if out["errors"] else 0


def subplan_models(sub, plan, reg, errors):
    """Per subtask: its grade (its own, else the task's) and the route (agent, model, effort, step, why) of its
    implement and review sessions (forecast_routes with the agents available now). A broken policy or a step it cannot
    resolve is an error. None when the task is unknown."""
    pipe = settings(reg)
    task = next((t for t in plan.get("tasks") or [] if isinstance(t, dict) and t.get("id") == sub.get("task")), None)
    if task is None or not isinstance(task.get("repo"), str) or not isinstance(task.get("paths"), list)             or not task["paths"] or any(path_problem(p) for p in task["paths"]):
        return None  # validation names what is wrong with the parent task
    try:
        policy = model_policy.load_for_plan(reg, plan)
    except model_policy.PolicyError as e:
        errors.append(str(e))
        return None
    if task.get("grade", "standard") not in model_policy.GRADES:  # the subtasks' inherited grade would be a guess
        errors.append(f"task {task['id']}: grade {json.dumps(task['grade'])} is not one of {', '.join(model_policy.GRADES)}")
        return None
    tg = task_grades(plan, reg, policy, [task])[task["id"]]
    out = {"task": tg, "subtasks": {}}
    avail = available_agents(pipe, plan)
    raw = sub.get("subtasks")  # validate_subplan already rejected anything but a list of objects
    for s in raw if isinstance(raw, list) else []:
        if not isinstance(s, dict) or not id_ok(s.get("id")):
            continue
        if any(s.get(k) is not None and (not isinstance(s[k], str) or s[k] not in pipe["agents"])
               for k in ("implementer", "reviewer")):
            continue  # validation already reports malformed agent fields
        own = s.get("grade") in model_policy.GRADES
        if "grade" in s and not own:
            continue  # validate_subplan already named the bad grade
        grade = s["grade"] if own else tg["grade"]
        row = {"grade": grade, "source": "subplan" if own else f"task grade: {tg['source']}"}
        routes = forecast_routes(policy, pipe, plan, task, grade, avail, sub=s)
        for phase in ("implement", "review"):
            if "error" in routes[phase]:
                errors.append(f"subtask {s['id']} ({grade}): model policy: {routes[phase]['error']}")
            row[phase] = route_fields(routes[phase])
        out["subtasks"][s["id"]] = row
    return out


# ---------------------------------------------------------------- dispatch

def find_task(plan, tid):
    for t in plan.get("tasks", []):
        if t.get("id") == tid:
            return t
    die(f"unknown task {tid}")


def task_branch(plan, info, task):
    return plan["topic"] if not info["worktrees"] else f"{plan['topic']}-{task['id']}"


def start_base(plan, info, task, reg=None):
    """Where a task branch starts: a later-wave task (deps) of a worktree repo starts from the integration branch
    plan.topic when it exists (it carries the earlier waves); otherwise the base. repos.<key>.base stays the
    comparison base of `status` and the gate.

    A task branch that exists and whose fork point with the topic is not in the base (cut from or merged into the
    topic ahead of the base) also starts at the topic, with or without deps: its own delta is what the topic does not
    have before it. A fresh dispatch (no task branch yet) of a no-deps task keeps the base.

    Stacked (a worktree repo, not tier XS): once the task branch exists, a live stack record (<task>__stack.json; see
    stack_record_live: not one whose dependency was integrated before the branch was cut) means it was cut from that
    dependency SHA. Before it exists and with `reg`, a task that is stackable() starts from the tip of its one
    in-flight dependency (`dispatch --phase lead` records it).

    A tier XS task has no task branch (the run lead commits on plan.topic): it starts at the base, deps or not; its
    commits on the topic are read through its owned paths (own_start, xs_diff_base)."""
    if pr.xs_plan(plan, task):
        return info["base_sha"] or info["base"]

    def unstacked():
        topic_ok = (info["worktrees"] and info["path"]
                    and bool(git(info["path"], "rev-parse", "--verify", "--quiet", f"refs/heads/{plan['topic']}")[0]))
        if topic_ok and task.get("deps"):
            return plan["topic"]
        if topic_ok and cut_from_topic():
            return plan["topic"]
        return info["base_sha"] or info["base"]

    def cut_from_topic():
        # the task branch exists and its fork point with the topic is ahead of the base
        path, base = info["path"], info["base_sha"] or info["base"]
        if not base or not git(path, "rev-parse", "--verify", "--quiet", f"{base}^{{commit}}")[0]:
            return False
        tip = git(path, "rev-parse", "--verify", "--quiet", f"refs/heads/{task_branch(plan, info, task)}")[0]
        if not tip:
            return False
        mb, rc = git(path, "merge-base", f"refs/heads/{plan['topic']}", tip)
        return rc == 0 and bool(mb) and not is_ancestor(path, mb, base)
    if not info["worktrees"] or not info["path"]:
        return unstacked()
    if git(info["path"], "rev-parse", "--verify", "--quiet", f"refs/heads/{task_branch(plan, info, task)}")[0]:
        rec = stack_record_live(plan, info, task)
        return rec["sha"] if rec else unstacked()
    if reg is not None:
        stk = stackable(plan, reg, info, task)
        if stk:
            return stk["sha"]
    return unstacked()


# ---------------------------------------------------------------- stacked dispatch

STACK_PHASES = ("candidate", "reviewed")  # a dependency a task may stack on: committed, not yet integrated
SETTLED_PHASES = ("integrated", "qa")


def stack_file(plan, task_id):
    """The stack record of a task: <task>__stack.json beside its verdicts. It names the dependency SHA the task branch
    was cut from (never a branch name as the base) and is not part of task_fingerprint, so verdicts stay valid."""
    return os.path.join(verdict_dir(plan), f"{safe_name(task_id)}__stack.json")


def stack_record(plan, task_id):
    """{dep, branch, sha, at} of a stacked task, or None."""
    rec = fstate.read_json(stack_file(plan, task_id))
    return rec if isinstance(rec, dict) and isinstance(rec.get("sha"), str) and rec["sha"] else None


def stack_record_live(plan, info, task, head=None):
    """stack_record() unless it is stale: its dependency was already integrated into plan.topic before the task branch
    was cut (a leftover of an earlier dispatch). `head` is the task's commit (default: the task branch tip; none to
    judge by: the record stays). fork = the first commit of head's first-parent history that is on the topic's
    first-parent chain; the record is stale when its SHA is an ancestor of fork. True stacking is unaffected: the
    first-parent history of a task stacked on an in-flight dependency runs through the dependency's own commits (not on
    the topic's chain) down to a topic commit older than the dependency's merge. A head on the topic chain itself
    cannot be judged: the record stays."""
    rec = stack_record(plan, task["id"])
    path = info["path"]
    if not rec or not info["worktrees"] or not path:
        return rec
    topic = f"refs/heads/{plan['topic']}"
    if not git(path, "rev-parse", "--verify", "--quiet", topic)[0]:
        return rec
    head = head or f"refs/heads/{task_branch(plan, info, task)}"
    full = git(path, "rev-parse", "--verify", "--quiet", f"{head}^{{commit}}")[0]
    if not full:
        return rec
    chain = set((git(path, "rev-list", "--first-parent", topic)[0] or "").split())
    if full in chain:
        return rec
    fork = next((c for c in (git(path, "rev-list", "--first-parent", full)[0] or "").split() if c in chain), None)
    if fork and is_ancestor(path, rec["sha"], fork):
        return None
    return rec


def sync_file(plan, task_id):
    """The sync record of a stacked dependent: <task>__sync.json beside its verdicts, written by `sync` when its
    dependency moved past the dependent's HEAD. It is the durable signal (an Orca message is only a nudge); status
    shows it until the dependent's HEAD contains the SHA."""
    return os.path.join(verdict_dir(plan), f"{safe_name(task_id)}__sync.json")


def sync_record(plan, task_id):
    """{plan, task, dep, ref, sha, command, to, sent, at} of a dependent told to merge its dependency, or None."""
    rec = fstate.read_json(sync_file(plan, task_id))
    return rec if isinstance(rec, dict) and isinstance(rec.get("sha"), str) and rec["sha"] else None


def nudge_file(plan, task_id):
    """The nudge record of a task: <task>__nudge.json beside its verdicts, written only by `nudge --send` (one entry per
    spec file whose unsubmitted start prompt got a carriage return). status reads it for the `stuck?` note."""
    return os.path.join(verdict_dir(plan), f"{safe_name(task_id)}__nudge.json")


def stacked_dependents(plan, reg, dep_id):
    """The plan tasks stacked on dep_id, in plan order: their stack record names it, same repo key, not tier XS, a
    worktree repo with a checkout, and their task branch exists. A stale record (stack_record_live) names no one."""
    dep = find_task(plan, dep_id)
    out = []
    for t in plan.get("tasks", []):
        rec = stack_record(plan, t.get("id"))
        if not rec or rec.get("dep") != dep_id or t.get("repo") != dep.get("repo") or pr.xs_plan(plan, t):
            continue
        info = repo_info(plan, reg, t["repo"])
        if not info["worktrees"] or not info["path"]:
            continue
        if git(info["path"], "rev-parse", "--verify", "--quiet", f"refs/heads/{task_branch(plan, info, t)}")[0]:
            if stack_record_live(plan, info, t):
                out.append(t)
    return out


def stack_groups(plan, reg):
    """The stacked siblings of the plan, in plan order of their dependency: [{repo, dep, dependents, order, states,
    text}] per plan task D with at least one dependent t (stack record naming D, same repo key, t not tier XS, a
    worktree repo with a checkout). `order` is the merge order into plan.topic: D's task branch, then each
    dependent's (plan order); `states` per branch: gone (no refs/heads/<branch>), merged (in refs/heads/<topic>) or
    not merged. A group is listed only while one of its branches exists. Read-only (git only)."""
    tasks = plan.get("tasks", [])
    by_id = {t.get("id"): t for t in tasks}
    on = {}
    for t in tasks:
        rec = stack_record(plan, t.get("id"))
        d = by_id.get(rec.get("dep")) if rec else None
        if not d or d is t or d.get("repo") != t.get("repo") or pr.xs_plan(plan, t):
            continue
        tinfo = repo_info(plan, reg, t["repo"])
        if tinfo["worktrees"] and tinfo["path"] and not stack_record_live(plan, tinfo, t):
            continue  # stale: its dependency was integrated before the task branch was cut
        on.setdefault(d["id"], []).append(t["id"])
    out, topic = [], plan["topic"]
    for d in tasks:
        dependents = on.get(d.get("id"))
        if not dependents:
            continue
        info = repo_info(plan, reg, d["repo"])
        path = info["path"]
        if not info["worktrees"] or not path:
            continue
        order = [task_branch(plan, info, by_id[x]) for x in [d["id"], *dependents]]
        heads = {b: git(path, "rev-parse", "--verify", "--quiet", f"refs/heads/{b}")[0] for b in order}
        if not any(heads.values()):
            continue
        has_topic = bool(git(path, "rev-parse", "--verify", "--quiet", f"refs/heads/{topic}")[0])
        states = {b: "gone" if not heads[b] else
                  "merged" if has_topic and is_ancestor(path, f"refs/heads/{b}", f"refs/heads/{topic}") else
                  "not merged" for b in order}
        items = ", then ".join(b + ("" if states[b] == "not merged" else f" ({states[b]})") for b in order)
        text = (f"stacked siblings {', '.join(dependents)} on {d['id']}: sibling worktrees, not children of "
                f"{d['id']}'s worktree; merge order {items} into {topic} (dependency first, git merge --no-ff); "
                "git branch -d a branch only after its merge")
        out.append({"repo": d["repo"], "dep": d["id"], "dependents": dependents, "order": order, "states": states,
                    "text": text})
    return out


def plan_has_task(plan, task_id):
    return any(t.get("id") == task_id for t in plan.get("tasks", []))


def stackable(plan, reg, info, task, phases=None):
    """{dep, branch, sha} when the task may start from the tip of one dependency, else None: a worktree repo, not tier
    XS, the task has deps, exactly one dependency D in the same repo key is candidate or reviewed with its task branch
    present (sha: its full tip), and every other dependency is integrated or qa. Two in-flight dependencies, or a
    pending or implementing one, keep the task waiting. A candidate or reviewed dependency whose task branch tip is
    already on plan.topic was merged (its verdicts may be STALE after the plan changed): it counts as settled, so a task
    whose dependencies are all merged is not stackable and starts from the topic. `phases` (id -> phase, e.g. status
    rows) spares task_status."""
    deps = task.get("deps") or []
    if not deps or not info["worktrees"] or not info["path"] or pr.xs_plan(plan, task):
        return None
    inflight = []
    topic = f"refs/heads/{plan['topic']}"
    for did in deps:
        d = find_task(plan, did)
        if phases is not None and did in phases:
            phase = phases[did]
        else:
            phase = task_status(plan, reg, d, serial_count(plan, reg, d["repo"]))[0]["phase"]
        if phase in STACK_PHASES:
            if d["repo"] == task["repo"] and not pr.xs_plan(plan, d):
                dtip = git(info["path"], "rev-parse", "--verify", "--quiet",
                           f"refs/heads/{task_branch(plan, info, d)}")[0]
                if dtip and is_ancestor(info["path"], dtip, topic):
                    continue  # merged into the topic: settled
            inflight.append(did)
        elif phase not in SETTLED_PHASES:
            return None
    if len(inflight) != 1:
        return None
    dep = find_task(plan, inflight[0])
    if dep["repo"] != task["repo"] or pr.xs_plan(plan, dep):
        return None
    branch = task_branch(plan, info, dep)
    sha = git(info["path"], "rev-parse", "--verify", "--quiet", f"refs/heads/{branch}")[0]
    return {"dep": dep["id"], "branch": branch, "sha": sha} if sha else None


def stack_base(plan, reg, info, task, sha):
    """(base, note) of a stacked task's own delta at `sha`, or None when the task is not stacked (no live record - none,
    or one whose dependency was integrated before the branch was cut -, no task branch, tier XS or a no-worktree repo).
    Once the recorded dependency SHA is on plan.topic, the task is a later wave
    cut from the topic: review_base. Before, the base is the newest dependency SHA contained in `sha`: the dependency's
    current review PASS, the merge-base with its branch, or the record (the PASS SHA when it is the same commit); with
    none contained, the record's SHA and a note."""
    path = info["path"]
    if pr.xs_plan(plan, task) or not info["worktrees"] or not path:
        return None
    if not git(path, "rev-parse", "--verify", "--quiet", f"refs/heads/{task_branch(plan, info, task)}")[0]:
        return None
    rec = stack_record_live(plan, info, task)
    if not rec:
        return None
    full = git(path, "rev-parse", "--verify", "--quiet", f"{sha}^{{commit}}")[0] or sha
    topic = plan["topic"]
    if is_ancestor(path, rec["sha"], f"refs/heads/{topic}"):
        return review_base(info, topic, topic, full)
    cands = []
    if plan_has_task(plan, rec.get("dep")):
        rv = verdict_of(plan, reg, rec["dep"], "review")[0]
        if rv and rv.get("state") == "PASS":
            cands.append(rv["sha"])
    dbranch = rec.get("branch")
    if dbranch and git(path, "rev-parse", "--verify", "--quiet", f"refs/heads/{dbranch}")[0]:
        mb, rc = git(path, "merge-base", full, f"refs/heads/{dbranch}")
        if rc == 0 and mb:
            cands.append(mb)
    cands.append(rec["sha"])
    kept = [c for c in cands if is_ancestor(path, c, full)]
    if not kept:
        return rec["sha"], f"stack base {rec['sha'][:10]} is not in {full[:10]}"
    # the newest: every other kept SHA is its ancestor (the first wins a tie, so the PASS SHA for the same commit)
    return max(kept, key=lambda c: sum(1 for o in kept if is_ancestor(path, o, c))), None


def stack_notes(plan, reg, info, task, row):
    """status of a stacked task (record and branch) at its HEAD: 'stacked on D@X', and when D moved past HEAD (its
    branch tip, else its review PASS) a note and the merge command as next."""
    sb = stack_base(plan, reg, info, task, row["sha"])
    if sb is None:
        return
    path, rec = info["path"], stack_record_live(plan, info, task)
    if not rec:
        return
    x = sb[0]
    if not re.fullmatch(r"[0-9a-f]{40}", str(x)):  # review_base may answer plan.topic: name its fork point
        x = git(path, "merge-base", x, row["sha"])[0] or x
    row["notes"].append(f"stacked on {rec['dep']}@{x[:10]}")
    target = rec.get("branch")
    y = git(path, "rev-parse", "--verify", "--quiet", f"refs/heads/{target}")[0] if target else None
    if not y and plan_has_task(plan, rec.get("dep")):
        rv = verdict_of(plan, reg, rec["dep"], "review")[0]
        if rv and rv.get("state") == "PASS":
            y = target = rv["sha"]
    if y and not is_ancestor(path, y, row["sha"]):
        row["notes"].append(f"{rec['dep']} now at {y[:10]} not in HEAD: merge it (never rebase), then continue")
        row["next"] = orca_cmd.quote(["git", "-C", row["worktree"], "merge", target] if row["worktree"]
                                     else ["git", "merge", target])


def stack_gate(plan, reg, info, task, sha):
    """Why a stacked task may not be verified (or pass) at `sha`, or None: {dep, reason, merge}. A stacked task's
    verify, review and QA dispatch and its review/QA PASS wait until its dependency D has a current review PASS whose
    SHA X is an ancestor of `sha`; `merge` is what to merge to get there (D's branch when it contains X, else X), None
    while D has no PASS. Not stacked (tier XS, a no-worktree repo, no stack record, a stale one - its dependency was
    integrated into the topic before the commit's branch was cut, stack_record_live -, or a record whose dependency is no
    plan task): None. The task branch need not exist (the gate runs after it may be deleted)."""
    path = info["path"]
    if pr.xs_plan(plan, task) or not info["worktrees"] or not path:
        return None
    rec = stack_record_live(plan, info, task, sha)
    if not rec or not plan_has_task(plan, rec.get("dep")):
        return None
    dep = rec["dep"]
    full = git(path, "rev-parse", "--verify", "--quiet", f"{sha}^{{commit}}")[0] or sha
    rv = verdict_of(plan, reg, dep, "review")[0]
    if not rv or rv.get("state") != "PASS":
        return {"dep": dep, "merge": None,
                "reason": f"stacked on {dep}: {dep} has no current review PASS; verify waits until it passes and its "
                          "PASS SHA is merged in"}
    x = rv["sha"]
    if is_ancestor(path, x, full):
        return None
    branch = rec.get("branch")
    target = (branch if branch and git(path, "rev-parse", "--verify", "--quiet", f"refs/heads/{branch}")[0]
              and is_ancestor(path, x, f"refs/heads/{branch}") else x)
    return {"dep": dep, "merge": target,
            "reason": f"stacked on {dep}: {dep}'s review PASS {x[:10]} is not in {full[:10]}: merge it "
                      f"(git merge {target}, never rebase), then verify"}


AGENT_FALLBACK = "claude"  # the Claude Code Agent tool starts Claude sessions only


def orca_prompt(a, prompt, plan=None, note=None):
    """Keep cmd.exe arguments on one line; the full, immutable spec lives in persistent state.
    `note` goes into the spec file as a 'Run lead notes:' section (text unchanged), before the digest is computed, so
    the file name covers it; the command line carries only the pointer (cmd.exe misreads parentheses and quotes)."""
    root = os.path.join(fstate.persistent(), "pipeline", PLANNER_DIR) if plan is None else verdict_dir(plan)
    task = fstate.session_key(getattr(a, "task", None) or "planner")
    phase = getattr(a, "phase", None) or "plan"
    if note:
        prompt = prompt + ("" if prompt.endswith("\n") else "\n") + "Run lead notes:\n" + note + "\n"
    digest = hashlib.sha256(prompt.encode("utf-8")).hexdigest()[:16]
    path = os.path.abspath(os.path.join(root, "specs", f"{task}-{phase}-{digest}.md"))
    fstate.write_text(path, prompt)
    a._spec_path = path  # dispatch --phase implement records it, so nudge maps the spec to its subtask
    return f"Read your task spec at {path} and follow it."


def resolve_runner(a):
    """Orca first (references/delivery.md section 5): settle a.runner before any output. Orca is here when the
    session runs inside Orca and its runtime is reachable; the default runner is then orca (elsewhere print), and
    --runner agent there needs --orca-unavailable REASON."""
    reason = " ".join((a.orca_unavailable or "").split())
    if a.orca_unavailable is not None and a.runner != "agent":
        die("--orca-unavailable REASON goes with --runner agent only")
    if a.orca_unavailable is not None and not reason:
        die("--orca-unavailable needs a REASON")
    a.orca_unavailable = reason or None
    if a.runner not in (None, "agent"):
        return
    env = orca_cmd.in_orca_session()
    here = bool(env) and orca_cmd.orca_reachable()
    if a.runner is None:
        a.runner = "orca" if here else "print"
    elif here and not a.orca_unavailable:
        die(f"this session runs inside Orca ({env} is set) and the Orca runtime is reachable: use --runner orca "
            "(references/delivery.md section 5, Orca first). --runner agent here needs --orca-unavailable REASON, "
            "naming why Orca cannot run this session")


def run_id(value):
    """An Orca Run id without the `run:` address prefix; '' for a non-string or blank value."""
    v = value.strip() if isinstance(value, str) else ""
    return v[len("run:"):].strip() if v.startswith("run:") else v


def report_addresses(plan):
    """Durable report destinations, preserving keys written by other dispatch phases."""
    rec = fstate.read_json(os.path.join(verdict_dir(plan), "report-to.json"))
    out = dict(rec) if isinstance(rec, dict) else {}
    out.setdefault("run_lead", None)
    out.setdefault("owner", None)
    out["tasks"] = dict(out["tasks"]) if isinstance(out.get("tasks"), dict) else {}
    return out


def record_report_to(plan, value, task=None):
    """Merge the run lead's address into plan state, then atomically replace the file."""
    dest = run_id(value)
    if not dest:
        die("--report-to needs a non-empty Orca run id")
    rec = report_addresses(plan)
    rec["run_lead"] = dest
    if task:
        rec["tasks"][task] = dest
    fstate.write_json(os.path.join(verdict_dir(plan), "report-to.json"), rec, indent=2)


def dispatch_run(a, plan):
    """The Orca Run a dispatched worker's `worker-start` joins: dispatch --orca-run, else the task's recorded `orca_run`
    (the task lead's Run, for its implement, review, QA and verify sessions; never for --phase lead, whose session
    starts that Run); None when no Run is known."""
    explicit = run_id(getattr(a, "orca_run", None))
    if explicit:
        return explicit
    tid = getattr(a, "task", None)
    if not plan or not tid or getattr(a, "phase", None) == "lead":
        return None
    task = next((t for t in plan.get("tasks") or [] if isinstance(t, dict) and t.get("id") == tid), None)
    return run_id((task or {}).get("orca_run")) or None


def emit(a, reg, r, prompt, place, title, plan=None, note=None):
    """Print the session's dispatch: Orca worker-start, Agent-tool call or the plain prompt. `r` is the session's step
    route (dispatch_route): session_model settles agent, model and effort before anything is printed or written.
    Returns the agent that runs the session; a._model keeps its {agent, model, effort, step, why}."""
    pipe = settings(reg)
    agent = r["agent"]
    m = session_model(a, r)
    a._model = m
    if a.runner == "orca":
        argv = orca_cmd.worker_start(orca_prompt(a, prompt, plan, note), pipe["agents"][agent]["orca_agent"], place,
                                     title=title, model=m["model"], effort=m["effort"])
        run = dispatch_run(a, plan)
        if run:  # the worker joins that Run (a task lead's sub-session), not a fresh one the lead adds by hand
            argv[-1:-1] = ["--run", run]  # before the trailing --json
        if place.get("new"):  # worker-start creates the worktree: a hidden repo would list it under "Hidden worktrees"
            show = place_show_line(place)
            if show:
                print(show)
        print(orca_cmd.quote(argv))
    elif a.runner == "agent":
        alias = model_policy.alias(a.policy, m["model"])
        if not alias:
            die(f"--runner agent: {m['model']} has no Agent-tool model alias (registry pipeline.models.agent_tool_alias: "
                "opus, sonnet or haiku); the Agent tool would run its default model, possibly outside the model scope. "
                "Nothing was dispatched. Use --runner orca or print, or add the alias.")
        prompt = (f"Model: {m['model']} (step {m['step']}), planned effort {m['effort']}. The Claude Code Agent tool "
                  f"takes the model alias {alias} but cannot set an effort: this session runs at its default effort.\n" + prompt)
        print(f"factory-pipeline: --runner agent: model {alias or 'not settable'} ({m['model']}); effort {m['effort']} "
              "cannot be set through the Agent tool (the session runs at its default effort)", file=sys.stderr)
        # the Agent-tool fallback (no Orca) is Claude only: a fresh Claude session, whatever model the plan names;
        # a session planned for another model says so, and its review counts as SAME_MODEL
        if agent != AGENT_FALLBACK:
            prompt = (f"SAME_MODEL: this session was planned for {agent}; the Agent-tool fallback runs Claude only. Name "
                      f"SAME_MODEL in your report (a review verdict is recorded with --by {AGENT_FALLBACK} and counts as "
                      "SAME_MODEL).\n" + prompt)
            print(f"factory-pipeline: --runner agent starts a fresh Claude session for this {agent} session: SAME_MODEL",
                  file=sys.stderr)
            agent = AGENT_FALLBACK
        if a.orca_unavailable:
            prompt = (f"Orca unavailable: {a.orca_unavailable}. This session runs through the Claude Code Agent-tool "
                      "fallback (references/delivery.md section 5): name this reason in your report, and pass "
                      "--orca-unavailable with it to every factory-pipeline.py planner or dispatch you run with "
                      "--runner agent.\n" + prompt)
            print(f"factory-pipeline: --runner agent with Orca unavailable ({a.orca_unavailable}): the prompt names the "
                  "reason", file=sys.stderr)
        print(json.dumps(orca_cmd.agent_task(reg, agent, prompt, place, title, model=alias), indent=2))
    else:
        print(f"# agent: {agent}   model: {m['model']}   effort: {m['effort']}   worktree: {place['worktree']}"
              + (f"   base: {place.get('base')}" if place.get("base") else "")
              + (f"   ({place['reason']})" if place.get("reason") else ""))
        print(prompt)
    if not shutil.which(pipe["agents"][agent]["bin"]):
        print(f"factory-pipeline: `{pipe['agents'][agent]['bin']}` is not on PATH here: the {agent} worker may be "
              f"unavailable (fallback: references/delivery.md, report the review as SAME_MODEL)", file=sys.stderr)
    return agent


def implementer_of(pipe, plan, task, subtask=None, item=None):
    """(agent, why) a review or QA pairs against: the model `dispatch --phase implement` recorded for this task or
    subtask, else the planned routing with every agent available; never the current availability."""
    rec = pr.recorded(plan, task["id"], subtask, "implementer")
    if rec:
        return rec["agent"], "recorded implementer" + (f": {rec['why']}" if rec.get("why") else "")
    if not subtask:
        models = set(subtask_implementers(plan, task["id"]).values())
        if len(models) == 1:
            return models.pop(), "subtask implementers"
        if pr.xs_plan(plan, task):
            return xs_implementer(pipe), "tier XS: the run lead implements"
    agent, why = pr.planned(pipe, item or task)
    return agent, "planned implementer: " + why


def now_utc():
    return datetime.now(timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ")


def rubric_lines(policy, indent):
    """The registry rubric, one `- grade: sentence` line per grade."""
    return "".join(f"\n{indent}- {g}: {t}" for g, t in model_policy.rubric(policy).items())


def cmd_planner(a, reg):
    resolve_runner(a)
    pipe = settings(reg)
    a.policy = load_policy(reg)
    if a.grade:
        print(f"factory-pipeline: --grade {a.grade} does not change the planner step (step planner)", file=sys.stderr)
    r = dispatch_route(a, pipe, None, "planner", "plan", "planner", prefer=planned_implementer(pipe, {"kind": "plan"}))
    agent = r["agent"]
    prompt = ("You are the planner of a Factory delivery pipeline. Read-only: change no file except the plan file.\n"
              f"{subagent_rule(a, reg, 'planner', agent)}\n"
              f"Request: {a.request}\n"
              "1. Run the Factory route for the files the request will write and read the routed lead skill.\n"
              "2. Break the work into small tasks with disjoint owned paths; order dependent tasks with `deps`.\n"
              "   A repo with `worktrees: false` (Unity project) runs its tasks one after another: give each the full\n"
              "   implement -> review -> QA cycle before the next.\n"
              "   Grade each task light|standard|heavy with the rubric (registry pipeline.models.rubric) and write `grade`\n"
              "   and `grade_reason` (one line) per task; the grade picks the step routes (agent, model, effort) of its\n"
              "   sessions (`routing show` prints each step's entry); a UI task may set `step` ui-draft or ui-review:"
              + rubric_lines(a.policy, "   ") + "\n"
              f"3. Write plan.json ({SCHEMA}, docs/schemas/pipeline-plan.schema.json) and run\n"
              f"   `python3 -B ${{CLAUDE_PLUGIN_ROOT}}/scripts/factory-pipeline.py{' --registry none' if reg.get('_defaults') else ''} validate plan.json` until it prints OK.\n"
              "4. Report the plan path, waves, the models validate prints and any open question. Do not implement.\n"
              + language_line(reg))
    place = {"worktree": "current", "new": False, "reason": "planning is read-only: no worktree"}
    emit(a, reg, r, prompt, place, "pipeline planner")
    return 0


def serial_predecessor(plan, reg, task):
    """The task that runs before `task` in the same no-worktree checkout (wave order, every plan alias of it), or None."""
    by_id = {t["id"]: t for t in plan["tasks"]}
    me = serial_key(plan, reg, task["repo"])
    seq = [tid for w in validate(plan, reg)["waves"] for tid in w if serial_key(plan, reg, by_id[tid]["repo"]) == me]
    i = seq.index(task["id"]) if task["id"] in seq else 0
    return seq[i - 1] if i > 0 else None


def task_worktree(plan, info, task, branch):
    """The existing worktree that has the task branch checked out. Implement, review and per-task QA sessions of a
    worktree repo join the task lead's worktree; they never create one, so a missing one is an error."""
    home = worktree_for(info["path"], branch)[0] if info["path"] else None
    if not home:
        die(f"task {task['id']}: no worktree of {info['path']} has the task branch {branch} checked out. Start the task "
            f"lead first: `dispatch {plan['_path']} --task {task['id']} --phase lead` creates the task worktree. "
            "No worktree was created.", 1)
    return home


def inside_owned(path, owned):
    p = norm_path(path).rstrip("/")
    return any(o in ("", ".") or p == o or p.startswith(o + "/") for o in (norm_path(x).rstrip("/") for x in owned))


def excluded_by(path, exclusions):
    """A path overlaps an exclusion when either contains the other (subplan validate and dispatch --paths)."""
    return any(inside_owned(path, [x]) or inside_owned(x, [path]) for x in exclusions)


def orca_repo_visibility_hidden(repo):
    """True only when the read-only `orca repo list --json` shows externalWorktreeVisibility `hide` for the repo whose
    path is `repo`. Orca hides the worktrees it did not create (a `git worktree add`) from its sidebar in that case, even
    with lineage set. Show, inherit, absent, an unlisted repo or any orca failure: False (no opinion, never an error)."""
    exe = shutil.which("orca")
    if not exe or not repo:
        return False
    try:
        r = subprocess.run([exe, "repo", "list", "--json"], capture_output=True, text=True, timeout=30,
                           encoding="utf-8", errors="replace", stdin=subprocess.DEVNULL)
        rows = json.loads(r.stdout or "")["result"]["repos"] if r.returncode == 0 else None
    except (OSError, subprocess.SubprocessError, ValueError, KeyError, TypeError):
        return False
    return isinstance(rows, list) and any(
        isinstance(x, dict) and norm_wt(x.get("path")) == norm_wt(repo) and x.get("externalWorktreeVisibility") == "hide"
        for x in rows)


def orca_repo_show_line(repo):
    """The `orca repo set ... --external-worktree-visibility show` line to print before a worktree add, or None."""
    if not orca_repo_visibility_hidden(repo):
        return None
    return orca_cmd.quote(["orca", "repo", "set", "--repo", f"path:{repo}", "--external-worktree-visibility", "show"])


def main_checkout(path):
    """The main checkout of the repo that holds `path` (first `git worktree list` record), else `path`."""
    trees, rc = git(path, "worktree", "list", "--porcelain")
    return trees.splitlines()[0][len("worktree "):] if not rc and trees and trees.startswith("worktree ") else path


def place_show_line(place):
    """The visibility line for a placement that creates a worktree (worker-start): the repo is `place['repo']` or the
    parent of a child placement. `orca repo list` holds the main checkout, so a repo path that is a linked worktree maps
    to its main checkout (as emit_lead_handoff does); an unknown repo gives None."""
    repo = str(place.get("repo") or "").removeprefix("path:")
    parent = str(place.get("child_of") or "").removeprefix("path:")
    return orca_repo_show_line(main_checkout(repo or parent) if (repo or parent) else None)


def emit_lead_handoff(reg, agent, prompt, place, branch, m):
    """Launch in an existing checkout or print a no-track git worktree creation first: the task
    lead is not an Orca worker of the run lead (Orca forbids nested workers, max depth 1). `m`: its model and effort."""
    entry = settings(reg)["agents"][agent]
    flags = orca_cmd.model_flags(m["model"], m["effort"])
    if place.get("new"):
        checkout = place["repo"][len("path:"):]
        path = os.path.join(os.path.dirname(place.get("parent") or checkout), branch.replace("/", "-"))
        main = main_checkout(checkout)
        show = orca_repo_show_line(main)
        if show:  # Orca hides a worktree it did not create when the repo's external worktree visibility is hide
            print(show)
        print(orca_cmd.quote(["git", "-C", checkout, "worktree", "add", "--no-track", "-b", branch, path, place["base"]]))
        # Orca lists a worktree it did not create only after a while; a set before that changes nothing
        print(orca_wait_command(reg, path) + " && "
              + orca_cmd.quote(["orca", "worktree", "set", "--worktree", f"path:{path}", "--parent-worktree",
                                f"path:{place.get('parent') or main}", "--display-name", branch.replace("/", "-"),
                                "--workspace-status", "in-progress"]))
        place = {"worktree": f"path:{path}"}
    argv = ["orca", "agent", "launch", "--agent", entry["orca_agent"], "--worktree", place["worktree"], "--prompt", prompt,
            *flags, "--json"]
    print(orca_cmd.quote(argv))
    if not shutil.which(entry["bin"]):
        print(f"factory-pipeline: `{entry['bin']}` is not on PATH here: the {agent} task lead may be unavailable",
              file=sys.stderr)


def spec_json(spec):
    """The task spec as JSON with one key per line (short specs: a list stays on its key's line)."""
    return "{\n" + ",\n".join(f"  {json.dumps(k)}: {json.dumps(v)}" for k, v in spec.items()) + "\n}"


def known_failing_text(plan):
    """The plan's `known_failing` block for a lead or QA prompt; '' when the plan lists none."""
    kf = [e for e in plan.get("known_failing") or [] if isinstance(e, dict)]
    if not kf:
        return ""
    return ("Known failing at base (plan known_failing):\n"
            + "\n".join(f"- {e.get('check')}: {e.get('reason')}" for e in kf)
            + "\nA failure of a listed check that also fails at the task base is FAIL_AT_BASE: name it on the QA report's "
              "'Failing at base' line, not as a task FAIL. A listed check that now passes is reported as fixed.")


def known_failing_block(plan):
    """known_failing_text(plan) on a line of its own for the end of a prompt (computed once); '' when the plan lists
    none."""
    text = known_failing_text(plan)
    return "\n" + text if text else ""


def test_env_line():
    """The implement, verify and QA specs' test environment line when the run lead's environment sets
    RPG_FACTORY_WORKSPACE (a worker session may not inherit it); '' when it is unset or empty."""
    ws = os.environ.get("RPG_FACTORY_WORKSPACE")
    return (f"Test environment: set RPG_FACTORY_WORKSPACE={shlex.quote(ws)} for every test run (the run lead's "
            "environment sets it; a worker session may not inherit it).") if ws else ""


def with_test_env(prompt):
    """`prompt` with test_env_line() appended on its own line; unchanged when the line is empty."""
    line = test_env_line()
    if not line:
        return prompt
    return prompt + ("" if prompt.endswith("\n") else "\n") + line + ("\n" if prompt.endswith("\n") else "")


def session_notes(a):
    """Normalize and deduplicate dispatch notes in their original order."""
    notes = []
    for raw in a.note:
        note = " ".join(raw.split())
        if not note:
            die("--note needs a TEXT")
        if note not in notes:
            notes.append(note)
    env_note = " ".join(os.environ.get("RPG_FACTORY_SESSION_NOTE", "").split())
    if env_note and env_note not in notes:
        notes.append(env_note)
    return notes


def session_note_files(a):
    """Read the --note-file files: [(abs_path, text)] in argument order, deduplicated by absolute path. A missing,
    unreadable or blank file exits 2 before anything is written or printed. The text is kept verbatim. Read once per
    dispatch: the result is cached on `a` (cmd_dispatch validates first)."""
    cached = getattr(a, "_note_files", None)
    if cached is not None:
        return cached
    files, seen = [], set()
    for raw in getattr(a, "note_file", None) or []:
        path = os.path.abspath(raw)
        if path in seen:
            continue
        seen.add(path)
        try:
            with open(path, encoding="utf-8") as fh:
                text = fh.read()
        except FileNotFoundError:
            die(f"--note-file {raw}: not found")
        except (OSError, UnicodeDecodeError) as e:
            die(f"--note-file {raw}: unreadable: {e}")
        if not text.strip():
            die(f"--note-file {raw}: is blank")
        files.append((path, text))
    a._note_files = files
    return files


def python_alias_line(platform=None, which=None, exe=None, probe=None):
    """Describe the Windows Store python3 alias on PATH or in WindowsApps."""
    platform = sys.platform if platform is None else platform
    if platform != "win32":
        return ""
    which = shutil.which if which is None else which
    exe = sys.executable if exe is None else exe
    path = which("python3")
    if not path or not any(part.lower() == "windowsapps" for part in re.split(r"[/\\]", path)[:-1]):
        if probe is None:
            local = os.environ.get("LOCALAPPDATA") or os.path.join(os.path.expanduser("~"), "AppData", "Local")
            probe = os.path.join(local, "Microsoft", "WindowsApps", "python3.exe")
        if not os.path.isfile(probe):
            return ""
        path = probe
    return (f"Python: python3 here is likely the Microsoft Store alias ({path}), which may not run: run Python as "
            f"{shlex.quote(exe)} (the interpreter that runs dispatch) or put a python3 shim to it first on PATH.")


def language_line(reg):
    """The Language line of every spec: everything written is English; only the run lead's report to the owner uses the
    report language (registry or pipeline-defaults workspace.report_language; absent: the user's own language)."""
    ws = (reg or {}).get("workspace")
    lang = ws.get("report_language") if isinstance(ws, dict) else None
    lang = lang.strip() if isinstance(lang, str) and lang.strip() else "the user's language"
    return ("Language: write everything in English (files, plans, briefs, messages, commits, PR text). Reports between "
            f"sessions are English; only the run lead reports to the owner in {lang}.")


def spec_session_lines(a, reg=None):
    """Return the lines to append to a dispatch spec."""
    lines = [language_line(reg)] + [f"Session note: {note}" for note in session_notes(a)]
    for path, text in session_note_files(a):  # verbatim, not whitespace-collapsed; one trailing newline dropped
        lines.append(f"Session note file {path}:\n" + (text[:-1] if text.endswith("\n") else text))
    alias = python_alias_line()
    return lines + ([alias] if alias else [])


def with_session_lines(a, prompt, reg=None):
    """Append session lines, preserving the prompt's trailing newline."""
    lines = spec_session_lines(a, reg)
    return prompt + ("" if prompt.endswith("\n") else "\n") + "\n".join(lines) + ("\n" if prompt.endswith("\n") else "")


def base_health_cmd(info, spec):
    """The base health command (`gh run list --branch <base> --limit 1`), or None: only for a repo with a GitHub remote
    (local git, never a network command) and a base branch name (a SHA base falls back to the repo's base branch)."""
    if not info.get("path"):
        return None
    out, rc = git(info["path"], "remote", "-v")
    if rc or "github.com" not in (out or ""):
        return None
    sha = re.compile(r"^[0-9a-fA-F]{7,40}$")
    branch = next((b for b in (spec.get("base"), info.get("base")) if b and not sha.match(b)), None)
    return f"gh run list --branch {branch} --limit 1" if branch else None


def base_health_hint(info, spec):
    """The lead dispatch's one-line base health hint (stderr), or None (see base_health_cmd)."""
    cmd = base_health_cmd(info, spec)
    return f"factory-pipeline: base health: run `{cmd}` before starting" if cmd else None


def base_health_line(info, spec):
    """The lead spec's base health line (the stderr hint never reaches the task lead); '' when there is none."""
    cmd = base_health_cmd(info, spec)
    return (f"\nBase health: run `{cmd}` before starting (print only; a red base is known_failing, not this task's "
            "failure).") if cmd else ""


def lead_prompt(plan, task, spec, info, impl, reviewer, where, report_to=None, policy=None, reg=None, subagents=None, notes=None,
                note_files=None):
    """The task-lead spec: the task spec plus the short rules of the second level (references/delivery.md)."""
    me = orca_cmd.quote(pipeline_argv(reg or {}))
    pf = orca_cmd.quote([os.path.abspath(plan["_path"])])
    d = "<dispatch>"  # spelled out once, in the rules' first line
    # one token --note=<value>: a note starting with "-" would be read as an option after a bare --note
    note_args = "".join(f" {orca_cmd.quote([f'--note={note}'])}" for note in (notes or []))
    note_args += "".join(f" {orca_cmd.quote([f'--note-file={path}'])}" for path in (note_files or []))
    child = ("placement child (an Orca child worktree): it commits on its child branch; merge that branch into "
             f"{spec['branch']} and remove the child at once (`orca worktree rm --worktree path:<child>`); "
             f"{orca_cmd.CHILD_RULE.split(';')[0]}." if info["worktrees"] else
             "placement is always shared here (no worktree).")
    # a stacked task (fresh: spec.stacked_on; resumed: its stack record, read only once the task branch exists, so a
    # leftover record of a removed branch never stacks a fresh dispatch) merges its moved dependency at subtask
    # boundaries; every worktree-repo lead tells its own stacked dependents after each candidate
    stacked = None
    if info["worktrees"]:
        stacked = spec.get("stacked_on") or (
            stack_record_live(plan, info, task) if info["path"] and git(info["path"], "rev-parse", "--verify", "--quiet",
                                                                         f"refs/heads/{spec['branch']}")[0] else None)
    sync_in = (f" Stacked on {stacked.get('dep')}: at each subtask boundary run `<pipeline> status <plan>`; when it shows "
               f"`sync: {stacked.get('dep')} moved to <sha>`, run `git merge {stacked.get('branch')}` (never rebase), "
               "resolve conflicts inside your owned paths, then continue." if stacked else "")
    stack_rule = ""
    if stacked:  # the implement-now rule: verify, review and QA wait for the dependency's PASS (stack_gate)
        sdep, ssha = stacked.get("dep"), str(stacked.get("sha") or "")[:10]
        stack_rule = (f"Stacked on {sdep}: your worktree is a sibling cut from {sdep}@{ssha}, not a child of its "
                      f"worktree. Implement now, in parallel with {sdep}'s verify; run no verify, review or QA dispatch "
                      "before `<pipeline> status <plan>` clears it (no `verify waits:` note on this task: "
                      f"{sdep}'s review PASS SHA must be in your HEAD; until then those dispatches exit 2). ")
    sync_out = (f" After each new candidate (a fix included), run `<pipeline> sync <plan> --task {task['id']} --send`: it "
                "tells stacked dependents to merge it (no-op without them)." if info["worktrees"] else "")
    widenings = valid_widenings(plan, reg)  # loads the policy once
    rules = [
        f"<pipeline> = `{me}`; <plan> = `{pf}`; <dispatch> = `<pipeline> dispatch <plan> --task {task['id']}{note_args}`.",
        f"1. Orca: create your OWN Run (`orca orchestration run-create --objective \"task {task['id']}\"`); every session "
        "below is its worker (Orca allows no nested workers). Outside an Orca session: --runner agent; inside Orca with "
        "the runtime unreachable: --runner agent --orca-unavailable REASON.",
        "2. Split into short subtasks with disjoint paths inside owned_paths (many short parallel sessions beat one long "
        f"one); write subplan.json (docs/schemas/pipeline-subplan.schema.json; `plan` is {os.path.abspath(plan['_path'])}, "
        f"`task` is {task['id']}) and run `<pipeline> subplan validate <subplan.json>` until it prints OK. Grade each "
        "subtask light|standard|heavy with the rubric below (registry pipeline.models.rubric) and write `grade` + "
        f"`grade_reason` per subtask (none: the task's grade, {spec.get('grade', 'standard')}); validate prints the agent, "
        "model, effort and step each session runs with. Dispatch resolves every session through the step routes "
        "(`<pipeline> routing show --plan <plan>` prints each step's entry and why); review and QA avoid the "
        "implementer's family (only that family up: SAME_MODEL). Never pass --model/--effort outside the scope (exit 2).",
        f"3. Per subtask ONE fresh session in {where}: `{d} --phase implement --subplan <subplan.json> --subtask <id> "
        "--runner orca`. placement shared (default): it edits only its paths and does NOT commit (one shared index); "
        f"you commit it with explicit paths (`git add -- <paths>`, Conventional Commits). {child}{sync_in}",
        f"4. {stack_rule}Candidate = HEAD with every subtask committed. Start one verify session `{d} --phase verify --sha <HEAD> "
        f"--runner orca` ({reviewer} for {impl}). Keep HEAD at the candidate. Record both results with "
        "`verdict --phase verify` (a FAIL names `--failed-at review`: no test ran, the next verify keeps the original "
        "tests; or `--failed-at qa [--failed-suites ...]`). On FAIL start a fresh fix session (`--phase implement`), then a "
        "fresh verify on the new HEAD. Fix rounds: after the first FAIL implement runs step fix-1, after the second "
        "fix-2 (heavy: the -risk steps); after the third FAIL dispatch refuses with BLOCKED: report to the run lead. "
        "For tier S and docs-only tasks, the lead runs the tier command after the review and records QA." + sync_out,
        "5. Release each session the moment it reports, its candidate is superseded or it stops - not at task end: "
        f"first record each subtask report as it arrives with `<pipeline> report <plan> --task {task['id']} "
        "--subtask <id> --sha <HEAD> --body-file <file>`. Then release it with "
        "`orca orchestration worker-release --dispatch <id>`; `<pipeline> status <plan> --orca-run <your run id>` lists the "
        "unreleased ones. At each boundary (after each subtask commit and each verdict) run `<pipeline> context`; once it "
        "prints HANDOFF, write the handoff state (subtasks, SHAs, open sessions, next step) to your report file, record it "
        f"with `<pipeline> report <plan> --task {task['id']} --sha <HEAD> --body-file <file>` and ask the run lead for a "
        "fresh lead session instead of continuing.",
        f"6. Record verdicts with `<pipeline> verdict <plan> ...` and each subtask report with `report --subtask` as "
        "you go. Write your lead report to a file and record it with "
        f"`<pipeline> report <plan> --task {task['id']} --sha <HEAD> --body-file <file> --send` (the run lead's `status` "
        "shows it and READY_FOR_PR, and --send sends the one-line status to the run lead"
        + (f" at run:{run_id(report_to)}" if run_id(report_to) else "") + "). Include branch "
        f"{spec['branch']}, HEAD SHA, your Orca Run id, subtasks with commits, review and QA verdicts (state, SHA, model), "
        "checks with exact counts (or NOT_RUN with reason), limitations, out-of-scope findings"
        + (", the plan's model scope widenings (" + "; ".join(model_policy.widening_text(e) for e in widenings) + ")"
           if widenings else "") + ". After verify PASS and the report, run "
        f"`<pipeline> integrate <plan> --task {task['id']}`. Exit 3 (conflict): merge the topic into the task branch "
        "(never rebase), resolve inside the owned paths, delta verify, then integrate again. Exit 1: fix the listed "
        "blockers; exit 4: retry later; exit 5: fix the reported merge failure before retrying. After integration, "
        f"record `<pipeline> report <plan> --task {task['id']} --sha <HEAD> --body-file <file> --state INTEGRATED --send`.",
        f"7. {subagents}" if subagents else None,
        ("8. Never push, tag, merge anywhere except through `integrate`, or remove the task worktree; the run lead "
         "cleans up." if info["worktrees"] else
         "8. Never push, merge anywhere except through `integrate`, or tag; the main checkout is never removed."),
        "9. Session notes: <dispatch> carries the session notes below as --note / --note-file; keep them on every session you dispatch." if (notes or note_files) else None,
        "Decide everything inside the owned paths yourself (technical and artistic). Ask the run lead "
        "(`orca orchestration send --type question`) only for a scope or owned-path change or a plan edit, a shared "
        "exclusive resource, a human gate, or a BLOCKED third FAIL.",
    ]
    return (f"Task lead for task {task['id']} of plan {plan['id']} ({plan['title']}), references/delivery.md. You own "
            f"this task and {where}; you integrate it with `integrate`; the run lead owns the plan, the integrator "
            "phase and cleanup.\n"
            + spec_json(spec) + "\nRules:\n" + "\n".join(r for r in rules if r)
            + base_health_line(info, spec)
            + known_failing_block(plan)
            + ("\nGrade rubric:" + rubric_lines(policy, "") if policy else "")
            + (f"\nNo worktree: {info['reason']}. Work in {info['path']} on branch {spec['branch']}; never create a "
               "worktree. Start after the previous task of this repo has its QA verdict. Subtasks, review and QA run "
               "one after another in this checkout; a Unity test run is an exclusive resource."
               if not info["worktrees"] else ""))


def runall_suites(path):
    """The suites `tests/run-all.sh --list-suites` prints in the checkout; None when run-all lacks that flag (an
    older run-all ignores unknown flags and would start a full run, so the flag must appear in the script first) or
    fails; False when the checkout has no tests/run-all.sh at all (a product repo: QA keeps its own checks)."""
    script = os.path.join(path or ".", "tests", "run-all.sh")
    if not os.path.isfile(script):
        return False
    try:
        with open(script, encoding="utf-8", errors="replace") as f:
            if "--list-suites" not in f.read():
                return None
        # Git Bash, never the System32 WSL launcher a bare "bash" resolves to on Windows
        r = subprocess.run([find_bash() or "bash", "tests/run-all.sh", "--list-suites"], cwd=path or ".",
                           capture_output=True, text=True, timeout=60, encoding="utf-8", errors="replace",
                           stdin=subprocess.DEVNULL)
    except (OSError, subprocess.SubprocessError):
        return None
    if r.returncode != 0:
        return None
    return {line.strip() for line in r.stdout.splitlines() if line.strip()}


QA_TIERS = {"task": "affected", "integration": "ci+workspace"}  # fallback when the registry has no pipeline.qa_tiers


def within_guards(path):
    """The repo-wide guard scripts `tests/run-all.sh --within` also runs whenever the change reaches them
    (WITHIN_GUARDS in the checkout's run-all.sh, the one copy): they are never left to CI. Empty when the checkout's
    run-all has no such line (an older run-all runs only the named suites)."""
    try:
        with open(os.path.join(path, "tests", "run-all.sh"), encoding="utf-8", errors="replace") as f:
            m = re.search(r'^WITHIN_GUARDS="([^"]*)"', f.read(), re.M)
    except OSError:
        return set()
    return {x.strip() for x in m.group(1).split(",") if x.strip()} if m else set()


def affected_selection(path, base, sha, suites):
    """(selected, None) with selected = {suite: cases} for the suites tests/affected.py says the change reaches, or
    (None, 'Affected cases: not computed (<reason>)'); never a dispatch failure. affected.py gets `--base <base>`: its
    per-symbol reach applies only when the file list equals the changed set from that base (else every file is
    file-level), so without it the reach held only when `base` matched affected.py's default base."""
    script = os.path.join(path, "tests", "affected.py")
    if not os.path.isfile(script):
        return None, "Affected cases: not computed (tests/affected.py missing)"
    changed, rc = git(path, "diff", "--name-only", f"{base}...{sha}")
    if rc:
        return None, "Affected cases: not computed (git diff failed)"
    if suites is None or suites is False:
        return None, "Affected cases: not computed (suite list unavailable)"
    try:
        with tempfile.TemporaryDirectory() as tmp:
            names = os.path.join(tmp, "changed.txt")
            with open(names, "w", encoding="utf-8", newline="\n") as f:
                f.write(changed + "\n" if changed else "")
            r = subprocess.run([sys.executable, "-B", script, "cases", "--base", base, names, *sorted(suites)],
                               cwd=path, capture_output=True, text=True, encoding="utf-8", errors="replace", timeout=60)
        if r.returncode:
            return None, "Affected cases: not computed (tests/affected.py cases failed)"
        selected = {}
        for line in r.stdout.splitlines():
            suite, cases = line.split("\t", 1)
            selected[suite] = cases
        return selected, None
    except (OSError, subprocess.SubprocessError, ValueError):
        return None, "Affected cases: not computed (tests/affected.py cases failed)"


def affected_case_lines(path, base, sha, suites, explicit, selection=None):
    """Report the checkout's own case selection; failure is advisory, never a dispatch failure.
    Returns (text, counts): counts is (N selected suites, M suites run-all lists, K affected suites left to CI), None
    when not computed. With explicit (the check suites the tier command passes to --within) only those suites run, each
    with its affected cases (ALL when the change does not reach it): N is their count and K the affected suites outside
    them, the WITHIN_GUARDS scripts excepted (--within runs those); without explicit N is the whole affected closure
    and K is 0. selection: the (selected, error) of affected_selection when the caller already has it."""
    selected, err = selection if selection is not None else affected_selection(path, base, sha, suites)
    if selected is None:
        return err, None
    left = []
    if explicit:  # --within: only the named suites run; a named suite the change does not reach runs all its cases
        left = sorted(set(selected) - set(explicit) - within_guards(path))
        selected = {suite: selected.get(suite, "ALL") for suite in explicit}
    lines = [f"{suite} {'ALL' if cases == 'ALL' else '--case ' + cases}"
             for suite, cases in sorted(selected.items())]
    text = "Affected cases (tests/affected.py cases):\n" + "\n".join(lines)
    if left:
        text += f"\nLeft to CI ({len(left)} affected suites outside the task checks): " + ", ".join(left)
    return text, (len(selected), len(suites), len(left))


SUITE_WARN = 40  # dispatch --suite-warn default: a task QA selecting more suites than this is wide (slow)


def suite_warn_arg(value):
    """argparse type of dispatch --suite-warn: a positive int (else exit 2, argparse style)."""
    try:
        n = int(value)
    except ValueError:
        raise argparse.ArgumentTypeError(f"invalid positive int value: {value!r}")
    if n < 1:
        raise argparse.ArgumentTypeError(f"must be at least 1, got {n}")
    return n


def selection_preflight(cases, counts, threshold):
    """Verify/QA dispatch: how wide the case selection is, on stderr, before it costs an hour. Advisory only: the
    prompt and the exit code do not change. N is what the tier command runs (the check suites under --within, else the
    whole affected closure), compared with the threshold; K the affected suites it leaves to CI."""
    if counts is None:
        reason = cases.split("not computed (", 1)[1].rstrip(")") if "not computed (" in cases else "unknown"
        print(f"factory-pipeline: selected suites: not computed ({reason})", file=sys.stderr)
        return
    n, m, k = counts
    scope = f"; {k} affected suites left to CI" if k else ""
    print(f"factory-pipeline: selected {n} of {m} suites (tests/affected.py{scope})", file=sys.stderr)
    if n > threshold:
        print(f"factory-pipeline: warning: {n} of {m} suites selected (threshold {threshold}): narrow the task paths "
              "or its checks before QA", file=sys.stderr)


def tier_command(level, base, suites, task=False, plan_base=None):
    """The run-all command of a registry pipeline.qa_tiers level.
    Task QA never gets a full run, whatever the level. With a base and check suites it is the scoped form: only the
    check suites run (--within), each with its affected cases, and the other affected suites are left to CI. With a
    base and no check suites it keeps the whole affected closure (the safe form; the spec says why). Without a base it
    runs only the check suites, else NONE. Integration QA (ci+workspace) with the plan's base runs only the workspace
    checks the change reaches (plan_base: the plan's base branch)."""
    if task or level == "affected":
        if base and suites:
            return ("tests/run-all.sh --affected --base " + shlex.quote(base)
                    + " --within " + shlex.quote(','.join(suites)) + " -j 1")
        if base:
            return "tests/run-all.sh --affected --base " + shlex.quote(base) + " -j 1"
        return ("tests/run-all.sh --only-suites " + shlex.quote(','.join(suites)) + " -j 1" if suites else
                "NONE: the review base is missing; the task lead must give one "
                "(tests/run-all.sh --affected --base <base> --within <check suites> -j 1). Never a full run.")
    if level == "ci+workspace":
        return "tests/run-all.sh --workspace-only" + (" --base " + shlex.quote(plan_base) if plan_base else "")
    return "tests/run-all.sh --reuse -j 4"


# an unattended QA worker stalls on the permission prompt of an `rm` whose variable may be empty (`rm -f $S/*.log`
# would expand to /*.log): cleanup names a literal path or a guarded variable
QA_CLEANUP = ("Cleanup: remove only the files you created, by a literal path or a guarded variable "
              "(`rm -f -- \"${S:?}\"/*.log`), never by a variable that may be empty or unset.")


def qa_body(sha, tasks, at_head=None, base=None, integration=False, failed_suites=None, small=False, runall=None,
            tiers=None, subagents=None, plan_base=None):
    head = ((at_head or f"Candidate SHA: {sha}. First check `git rev-parse HEAD` equals it; otherwise report NOT_INDEPENDENT.")
            + "\nRead-only unless a check writes its own build output. Check each acceptance criterion against the tree, ")
    tail = ("regressions, edge and failure cases. A Unity test run waits for the `unity-test` resource; never a second "
            "Editor.\n" + QA_CLEANUP + "\nReport: templates/pipeline/qa-report.md, ending `VERDICT: PASS|FAIL|NOT_RUN|BLOCKED`.\nAcceptance:\n"
            + "\n".join(f"- [{t['id']}] {c}" for t in tasks for c in t.get("acceptance", [])))
    if runall is False:  # no tests/run-all.sh (a product repo): the task checks and the registry fast tier
        return (head + "run the checks (run-checks.py fast tier for registry repos), " + tail
                + "\nChecks:\n" + "\n".join(f"- [{t['id']}] {c}" for t in tasks for c in t.get("checks", []))
                + ("\nPreviously failed suites:\n" + "\n".join(f"- {s}" for s in failed_suites) if failed_suites else "")
                + (f"\n{subagents}" if subagents else ""))
    suites, extra, dropped = pr.qa_checks(tasks, runall, failed_suites)
    key = "integration" if integration else "task"
    command = tier_command((tiers or {}).get(key) or QA_TIERS[key], None if integration else base, suites,
                           task=not integration, plan_base=plan_base if integration else None)
    policy = ("Integration QA: run the workspace checks the change reaches (--workspace-only --base <plan base>) before "
              "the PR. Exit 6 from the tier command means no workspace check was reached: that is NOT_RUN, never PASS; "
              "then run `tests/run-all.sh --workspace-only` without --base and grade that run. After the PR opens, CI "
              "runs the affected suites and ci-ok must be green before merging (every suite through workflow_dispatch "
              "with full=true)."
              if integration and ((tiers or {}).get(key) or QA_TIERS[key]) == "ci+workspace" else
              "Integration QA: one full run per batch under the run-all lock; reuse a PASS record of the same clean tree."
              if integration else
              "Task QA: never a full tests/run-all.sh run; CI runs the affected suites per change and ci-ok must be "
              "green before merging. "
              + ("The command runs only the suites the task checks name (--within), each with its affected cases; the "
                 "other affected suites are left to CI. " if base and suites else
                 "No check suites: the whole affected closure runs; name the suites that test the changed behaviour "
                 "in the task checks to scope it (--within). " if base else "")
              + "Run each selected suite once: affected suites and explicit check suites are deduplicated.")
    if small:
        policy += (" Tier S: no separate QA session is needed. The task lead may run this command after review PASS "
                   "and record verdict --phase qa --state PASS --by <lead model> --note 'tier S: lead ran task suites'.")
    if dropped and not integration:
        policy += " A full run-all check was dropped and folded into the tier command."
    return (head + "run the tier command and extra commands below, " + tail
            + "\n" + policy + "\nQA tier command:\n" + command
            + ("\nExtra commands:\n" + "\n".join(extra) if extra else "")
            + (f"\n{subagents}" if subagents else ""))


def child_at_head(sha, parent):
    return (f"Candidate SHA: {sha}. You run in an Orca child worktree of {parent} created at it: first check `git rev-parse "
            "HEAD` equals it; otherwise report NOT_INDEPENDENT and stop. Commit nothing; the owner removes the child "
            f"({orca_cmd.CHILD_RULE.split(';')[0]}).")


def load_subtask(a, plan, reg, task):
    """The subtask --subtask of the subplan --subplan (a valid subplan of this task), or None without them."""
    if not (a.subplan or a.subtask):
        return None
    if not (a.subplan and a.subtask):
        die("--subplan and --subtask go together")
    if a.phase == "lead" or a.task.startswith("integration:"):
        die("--subplan/--subtask go with --phase implement|review|qa of a plan task")
    sub = read_json_file(a.subplan, "subplan")
    path = subplan_plan_path(sub, a.subplan)
    if os.path.normcase(os.path.realpath(path)) != os.path.normcase(os.path.realpath(plan["_path"])):
        die(f"subplan {a.subplan} splits plan {path}, not {plan['_path']}")
    out = validate_subplan(sub, plan, reg)
    if out["task"] != task["id"]:
        die(f"subplan {a.subplan} splits task {out['task']}, not {task['id']}")
    if out["errors"]:
        die(f"subplan is invalid; run `subplan validate {a.subplan}`: {out['errors'][0]}", 1)
    s = next((x for x in sub["subtasks"] if x.get("id") == a.subtask), None)
    if s is None:
        die(f"unknown subtask {a.subtask}: subplan has {', '.join(x['id'] for x in sub['subtasks'])}")
    return s


def xs_task_tier(pipe, plan, task, info, base):
    """(checkout, task tier command, runs run-all) of a tier XS task: the run lead runs it in its plan.topic checkout
    (else the repo checkout); a product repo without tests/run-all.sh gets its task checks and the fast tier instead."""
    path = info["path"] or "<repo checkout>"
    where = (worktree_for(info["path"], plan["topic"])[0] if info["path"] else None) or path
    suites = runall_suites(where) if os.path.isdir(where) else None
    if suites is False:  # a product repo: its task checks and the fast tier
        return where, ("the task checks (run-checks.py fast tier for registry repos): "
                       + ("; ".join(task.get("checks") or []) or "none listed")), False
    return where, tier_command((pipe.get("qa_tiers") or {}).get("task") or QA_TIERS["task"], base,
                               pr.qa_checks([task], suites)[0], task=True), True


def xs_qa_record(cmd, pf, task, lead, sha):
    """The run lead's QA record of a tier XS task (the gate takes it as the integration QA at plan.topic's HEAD in the
    one-task form, else as the task's task QA)."""
    return (f"{cmd} verdict {pf} --task {task['id']} --phase qa --sha {sha} --state PASS --by {lead} "
            "--note \"tier XS: lead ran task suites\"")


def xs_lead_steps(a, reg, pipe, plan, task, info, base):
    """What `dispatch --phase lead` prints for a tier XS task instead of starting a task lead: the run lead's own steps."""
    lead = xs_implementer(pipe)
    cmd = orca_cmd.quote(pipeline_argv(reg))
    pf, tid, topic = shlex.quote(a.plan), task["id"], plan["topic"]
    where, tier, _ = xs_task_tier(pipe, plan, task, info, base)
    paths = " ".join(shlex.quote(p) for p in task["paths"])
    return "\n".join([
        f"Tier XS: task {tid} starts no task lead, task worktree or implement session; the run lead ({lead}) edits it.",
        f"1. In {where} on the plan topic branch {topic} (new: `git switch --no-track -c {topic} {base}`), edit only "
        f"the owned paths: {', '.join(task['paths'])}.",
        f"2. Commit with explicit paths: `git add -- {paths}`, then `git commit -m '<type>(<scope>): ...'`; that "
        "commit is <sha>.",
        f"3. One cross-model review (implementer: {lead}): {cmd} dispatch {pf} --task {tid} --phase review --sha <sha>",
        f"4. After the review PASS, run the task tier command in {where}: {tier}",
        f"5. Record the QA: {xs_qa_record(cmd, pf, task, lead, '<sha>')}",
        (f"6. It is this task's task QA in a multi-task plan: {cmd} status {pf} names the next step (the other tasks, "
         "then the integration QA, then the gate)" if xs_shared(plan, reg, task) else f"6. {cmd} gate {pf}"),
    ])


SPEC_COMPLETE = ("Your spec is complete: read skills/delivery/references/delivery.md only when blocked by something "
                 "the spec does not cover.")
# a released verify session left its tests/run-all.sh alive and held a machine-wide test slot for hours (plans
# owner-policy, plan-edit): the verify spec ends with this rule; {slots} is the resolved slot directory, {status} the
# status command of the plan
VERIFY_RUN_STOP = ("Before you record any verdict or report, stop every tests/run-all.sh run you started, by the PID "
                   "you started it with: `kill <pid>` (Windows Git Bash: `taskkill //PID <winpid> //T //F` with the "
                   "run's Windows PID); never by pattern (no `pkill -f`, no `taskkill /IM`): other sessions' runs "
                   "share this machine. Then confirm your test slot is free: no directory under {slots} whose "
                   "`checkout` file names this checkout, or `{status}` prints no `Slots:` line for this checkout. A "
                   "slot still held means QA NOT_RUN or BLOCKED naming the slot and its PID, never PASS.")


def verify_run_stop(reg, plan_path):
    """The VERIFY_RUN_STOP rule with the resolved test slot directory and this plan's status command."""
    return VERIFY_RUN_STOP.format(
        slots=os.path.join(fstate.persistent(), "locks", "run-all-slots"),
        status=orca_cmd.quote(pipeline_argv(reg) + ["status", os.path.abspath(plan_path)]))


def dispatch_integrator(a, reg, plan, pipe):
    """One integrator session in the existing topic checkout, only after that repo's tasks are integrated."""
    keys = sorted({t["repo"] for t in plan["tasks"]})
    if not a.task:
        if len(keys) != 1:
            die("--phase integrate needs --task integration:<repo>; repo keys: " + ", ".join(keys))
        a.task = f"integration:{keys[0]}"
    if not a.task.startswith("integration:"):
        die("--phase integrate needs --task integration:<repo>, not a plan task id")
    if a.subplan or a.subtask:
        die("--subplan/--subtask go with --phase implement|review|qa of a plan task")
    key = a.task.split(":", 1)[1]
    tasks = [t for t in plan["tasks"] if t["repo"] == key]
    if not tasks:
        die(f"no task of the plan is in repo {key}; repo keys: " + ", ".join(keys))
    count = serial_count(plan, reg, key)
    missing = []
    for task in tasks:
        row, _ = task_status(plan, reg, task, count)
        if row["phase"] not in ("integrated", "qa"):
            missing.append((task["id"], row["phase"]))
    if missing:
        for tid, phase in missing:
            print(f"integrate phase: {tid} is {phase}, not integrated (run integrate --task {tid})", file=sys.stderr)
        die(f"dispatch --phase integrate refused: {len(missing)} task(s) of {key} not integrated")
    info = repo_info(plan, reg, key)
    if a.placement == "child" and not info["worktrees"]:
        die(f"--placement child: repo {key} takes no worktree ({info['reason']}); nothing was printed")
    if not info["worktrees"]:
        # Every alias shares this checkout: wait for each task's current QA, as status does, before using it.
        serial = serial_key(plan, reg, key)
        group = [t for t in plan["tasks"] if serial_key(plan, reg, t["repo"]) == serial]
        open_ = [t["id"] for t in group if len(group) > 1
                 and task_status(plan, reg, t, count)[0]["phase"] != "qa"]
        if open_:
            die(f"{key} takes one task at a time: task {', '.join(open_)} has no QA PASS yet; "
                "start the integrator after it")
    home = (worktree_for(info["path"], plan["topic"])[0] if info["path"] else None) if info["worktrees"] else info["path"]
    if not home or not os.path.isdir(home):
        die(f"integrate phase: no worktree of {info['path']} has the integration branch {plan['topic']} checked out. "
            "Check it out where the run lead integrates, then dispatch again. No worktree was created.", 1)
    sha, rc = git(home, "rev-parse", "--verify", "--quiet", f"refs/heads/{plan['topic']}")
    if rc or not sha:
        die(f"integrate phase: cannot read the integration HEAD in {home}", 1)
    if not info["worktrees"]:
        # Status offers only the first alias whose integration QA is due; explicit dispatch keeps that order too.
        for alias in sorted({t["repo"] for t in group}):
            if alias == key:
                break
            iq, _ = verdict_of(plan, reg, f"integration:{alias}", "qa")
            if not (iq and iq.get("state") == "PASS"
                    and qa_covers_head(plan, repo_info(plan, reg, alias), iq.get("sha"), sha)):
                die(f"{key} takes one task at a time: integration QA of {alias} runs first in this checkout; "
                    "wait for its verdict")
    impls = {implementer_of(pipe, plan, t)[0] for t in tasks}
    r = dispatch_route(a, pipe, plan, "integrate", a.task, "integrate",
                       avoid=next(iter(impls)) if len(impls) == 1 else None)
    if a.placement == "child":
        place = orca_cmd.child_placement(child_branch(plan["topic"], None, "integrate", sha), sha, home)
        at_head = child_at_head(sha, home)
    else:
        place = {"worktree": f"path:{home}", "new": False, "reason": "the integration checkout"}
        at_head = f"Candidate SHA: {sha}. First check `git rev-parse HEAD` equals it; otherwise report NOT_INDEPENDENT and stop."
    me = orca_cmd.quote(pipeline_argv(reg))
    pf = orca_cmd.quote([os.path.abspath(plan["_path"])])
    report = run_report_path(plan, home)
    lock = f"{me} integrate {pf} --lock-only --repo {key} --holder integrator -- "
    add = lock + orca_cmd.quote(["git", "add", "--", report])
    commit = lock + orca_cmd.quote(["git", "commit", "-m", f"docs(plans): add run report for {plan['id']}", "--", report])
    report_path = os.path.join(home, report).replace("\\", "/")
    record = f"{me} report {pf} --task {a.task} --sha <HEAD> --body-file {shlex.quote(report_path)}"
    qa = qa_body(sha, tasks, at_head, integration=True, runall=runall_suites(home), tiers=pipe.get("qa_tiers"),
                 subagents=subagent_rule(a, reg, "qa", r["agent"]), plan_base=info["base_sha"] or info["base"])
    prompt = (f"Integrator for plan {plan['id']} ({plan['title']}), repo {key}, branch {plan['topic']}\n"
              + SPEC_COMPLETE + "\nWork in this one fresh integrator session; perform these steps in order.\n"
              f"Integration checkout: {home}. Keep its branch {plan['topic']}; never switch branches.\n"
              "1. Run the integration QA below (its read-only rule applies to this step), grade the evidence with exact "
              "counts, and record the verdict before continuing:\n" + qa + "\n"
              f"`{me} verdict {pf} --task {a.task} --phase qa --sha {sha} --by {session_agent(a, r['agent'])} "
              "--state <PASS|FAIL|NOT_RUN|BLOCKED> --report <qa-report-file>`. Only PASS continues.\n"
              f"2. In {home}, run `{me} gate {pf}`. READY (Gate: READY_FOR_PR, exit 0) is required to continue.\n"
              f"3. Draft {report} from templates/pipeline/integrator-report.md (QA sections plus gate, PR, CI and cost). "
              "Commit only this report in the integration checkout, holding the integrate lock for staging and commit:\n"
              f"`{add}`\n`{commit}`\n"
              "These lock-only commands run in the integration checkout. Never stage or commit unrelated paths. "
              "If placed in a child, write the report in the integration checkout and run all later steps there; "
              "commit nothing in the child. The run lead removes the integrator's child worktree after the report "
              "(status lists it); the integrator never removes it. Re-read the integration HEAD after the report commit.\n")
    if plan.get("deliver") == "pr":
        prompt += (f"4. deliver: pr authorizes pushing the topic: `git push -u origin {plan['topic']}`. Open the PR "
                   f"with the gate's commands, using `gh pr create ... --body-file {report}`; then run "
                   "`gh pr checks <pr> --watch` until CI settles. Include the PR URL and every CI result in your "
                   "final report.\n")
    else:
        prompt += "4. deliver is not pr: skip push, PR creation and CI watch and say so in the report.\n"
    prompt += (f"5. Record and send `{record} --state PASS --send` using the current integration HEAD for <HEAD>. "
               "First fill the report's first line with the final PASS outcome: the PR URL and CI state, or why "
               "push, PR and CI were skipped.\n"
               "6. On any FAIL (QA, gate NOT READY, CI red, push/PR error), stop immediately; do not continue to later "
               f"steps. Write the blocker report to {report} (create it even if step 3 was not reached), then record "
               f"and send `{record} --state BLOCKED --send`, naming the failing suite or blocker. "
               "Fill the report's first line with BLOCKED and the failing suite or blocker before sending. "
               "NOT_RUN, BLOCKED or a changed candidate also stops; never claim PASS without evidence.\n"
               "Never merge the PR, tag, force-push or remove a worktree. Write everything in English.\n"
               + verify_run_stop(reg, plan["_path"]) + known_failing_block(plan))
    prompt = with_session_lines(a, with_test_env(prompt), reg)
    if a.report_to is not None:
        record_report_to(plan, a.report_to)
    emit(a, reg, r, prompt, place, f"integrate {plan['id']} {key}", plan)
    child_note(place)
    return 0


def cmd_dispatch(a, reg):
    if a.resume and a.phase not in ("lead", "run-lead"):
        die("--resume goes only with --phase lead or run-lead")
    session_notes(a)  # reject empty --note even when no spec is written
    session_note_files(a)  # reject a missing, unreadable or blank --note-file before anything is written or printed
    resolve_runner(a)
    plan = read_plan(a.plan, reg)
    pipe = settings(reg)
    a.base_policy = load_policy(reg)
    plan["_path"] = a.plan
    v = validate(plan, reg)
    if v["errors"]:
        die("plan is invalid; run `validate` first: " + v["errors"][0], 1)
    pipeline_board.record_plan_path(plan, SimpleNamespace(verdict_dir=verdict_dir))
    try:
        a.policy = model_policy.load_for_plan(reg, plan)
    except model_policy.PolicyError as e:
        die(str(e), 1)
    a.widen_entries = plan.get("model_scope_widen")
    a.plan_id = plan.get("id")
    if a.paths and a.phase != "implement":
        die("--paths (the subtask's paths) goes with --phase implement")
    if a.report_to is not None and a.phase not in ("lead", "integrate", "run-lead"):
        die("--report-to goes with --phase lead, integrate or run-lead")
    if a.report_to is not None and not run_id(a.report_to):
        die("--report-to needs a non-empty Orca run id")
    if a.step is not None and a.step not in DISPATCH_STEPS.get(a.phase, ()):
        die(f"--step {a.step} does not fit --phase {a.phase} (implement: {', '.join(DISPATCH_STEPS['implement'])}; "
            f"review and verify: {', '.join(DISPATCH_STEPS['review'])}; qa: {', '.join(DISPATCH_STEPS['qa'])}; "
            "integrate: integrate)")
    if a.fix_round is not None and (a.phase != "implement" or a.fix_round not in range(FIX_ROUNDS + 1)):
        die(f"--fix-round N goes with --phase implement, N 0 to {FIX_ROUNDS}")
    if a.phase == "run-lead":
        helpers = SimpleNamespace(repo_info=repo_info, worktree_for=worktree_for, git=git, die=die,
                                  dispatch_route=dispatch_route, plan_report_summary=plan_report_summary,
                                  pipeline_argv=pipeline_argv, with_session_lines=with_session_lines,
                                  emit_lead_handoff=emit_lead_handoff, orca_prompt=orca_prompt,
                                  session_model=session_model, emit=emit, verdict_dir=verdict_dir)
        return pipeline_board.dispatch_run_lead(a, reg, plan, pipe, helpers)
    if a.phase == "integrate":
        return dispatch_integrator(a, reg, plan, pipe)
    if not a.task:
        die(f"--phase {a.phase} needs --task <id>")
    if a.phase == "qa" and a.task.startswith("integration:"):
        if a.subplan or a.subtask:
            die("--subplan/--subtask go with --phase implement|review|qa of a plan task")
        key = a.task.split(":", 1)[1]
        tasks = [t for t in plan["tasks"] if t["repo"] == key]
        if not tasks:
            die(f"no task of the plan is in repo {key}")
        info = repo_info(plan, reg, key)
        if a.placement == "child" and not info["worktrees"]:
            die(f"--placement child: repo {key} takes no worktree ({info['reason']}); nothing was printed")
        if not a.sha:
            die("qa needs --sha <candidate commit>")
        impls = {implementer_of(pipe, plan, t)[0] for t in tasks}
        # qa-risk when a task of the repo is heavy (--grade replaces the tasks' grades); avoid the implementers'
        # family when they all share one
        grades = ([a.grade] if a.grade else
                  [g["grade"] for g in task_grades(plan, reg, a.policy, tasks).values()])
        step = a.step or ("qa-risk" if "heavy" in grades else "qa")
        r = dispatch_route(a, pipe, plan, step, a.task, "qa", avoid=next(iter(impls)) if len(impls) == 1 else None)
        agent = r["agent"]
        at_head, home = None, None
        if info["worktrees"]:
            # the integrated tree is the checkout of plan.topic (where the run lead merges): QA joins it or a child of it
            home = worktree_for(info["path"], plan["topic"])[0] if info["path"] else None
            if not home:
                die(f"integration QA: no worktree of {info['path']} has the integration branch {plan['topic']} checked out. "
                    "Check it out where the run lead integrates, then dispatch the QA again. No worktree was created.", 1)
            if a.placement == "child":
                place = orca_cmd.child_placement(child_branch(plan["topic"], None, "qa", a.sha), a.sha, home)
                at_head = child_at_head(a.sha, home)
            else:
                place = {"worktree": f"path:{home}", "new": False, "reason": "the integration checkout"}
                at_head = (f"Candidate SHA: {a.sha}. You share the integration checkout {home} with the run lead: first "
                           "check `git rev-parse HEAD` equals it; otherwise report NOT_INDEPENDENT and stop. Never check "
                           "out, stage, commit or stash.")
        else:
            place = orca_cmd.placement(reg, info["registry"], info["path"], a.sha, f"{plan['topic']}-qa")
            # one checkout, every plan alias of it: integration QA waits for each task's own QA (as status does)
            me = serial_key(plan, reg, key)
            group = [t["id"] for t in plan["tasks"] if serial_key(plan, reg, t["repo"]) == me]
            open_ = [tid for tid in group if len(group) > 1
                     and (verdict_of(plan, reg, tid, "qa")[0] or {}).get("state") != "PASS"]
            if open_:
                print(f"factory-pipeline: {key} takes one task at a time: task {', '.join(open_)} has no QA PASS yet; "
                      "start the integration QA after it", file=sys.stderr)
        prompt = (f"QA worker for plan {plan['id']} ({plan['title']}), repo {key}, branch {plan['topic']}, integrated tree.\n"
                  + SPEC_COMPLETE + "\n"
                  + qa_body(a.sha, tasks, at_head, integration=True, runall=runall_suites(home or info["path"]),
                            tiers=pipe.get("qa_tiers"), subagents=subagent_rule(a, reg, "qa", agent),
                            plan_base=info["base_sha"] or info["base"])
                  + (f"\nNo worktree: {info['reason']}. Work in {info['path']} on {plan['topic']}." if not info["worktrees"] else "")
                  + known_failing_block(plan))
        prompt = with_session_lines(a, with_test_env(prompt), reg)
        emit(a, reg, r, prompt, place, f"qa {plan['id']} {key}", plan)
        child_note(place)
        return 0
    task = find_task(plan, a.task)
    info = repo_info(plan, reg, task["repo"])
    sub = load_subtask(a, plan, reg, task)
    sid = sub["id"] if sub else None
    label = task["id"] + (f"/{sid}" if sid else "")  # the `model:` lines' task
    xs = pr.xs_plan(plan, task)  # tier XS: the run lead edits on plan.topic; no task lead, task worktree or implement
    # review, verify and QA avoid the recorded (else planned) implementer's family; implement prefers the planned one
    # (tier XS: the run lead is the implementer in every phase)
    impl = (implementer_of(pipe, plan, task, sid, sub)[0] if a.phase in ("review", "qa", "verify") or xs
            else planned_implementer(pipe, sub or task))
    # fix rounds: the FAIL verdicts of the task (a subtask: its own plus the task's) pick fix-1, fix-2, then BLOCKED;
    # --fix-round N overrides the count (also the refusal). The refusal is fail_rounds' `blocked`, the same test status
    # uses: 3+ FAILs with a later PASS are not blocked and run at most fix-2. Nothing is printed or recorded before it.
    fix_n = None
    if a.phase == "implement" and not xs:
        fix_n = a.fix_round
        if fix_n is None:
            fr = fail_rounds(plan, task["id"], sid)
            if fr["blocked"]:
                die(blocked_text(label, fr["count"]) + ". Nothing was dispatched.", 1)
            fix_n = min(fr["count"], FIX_ROUNDS)
    placement = a.placement or (sub or {}).get("placement") or "shared"
    if placement == "child" and not info["worktrees"]:
        die(f"--placement child: repo {task['repo']} takes no worktree ({info['reason']}); nothing was printed")
    branch = plan["topic"] if xs else task_branch(plan, info, task)
    resume = resume_lead_block(plan, task, info, branch) if a.resume else ""
    # a new task lead (worktree repo, not XS, no task branch yet) may stack on its one in-flight dependency: decided
    # once here, recorded below; an existing task branch keeps its record (start_base reads it)
    fresh = (a.phase == "lead" and not xs and info["worktrees"] and bool(info["path"])
             and not git(info["path"], "rev-parse", "--verify", "--quiet", f"refs/heads/{branch}")[0])
    stk = stackable(plan, reg, info, task) if fresh else None
    spec = {"plan": plan["id"], "task": task["id"], "repo": task["repo"], "objective": task["objective"],
            "owned_paths": task["paths"], "exclusions": task.get("exclusions", []), "deps": task.get("deps", []),
            "checks": task.get("checks", []), "acceptance": task["acceptance"], "branch": branch,
            "base": stk["sha"] if stk else start_base(plan, info, task, None if fresh else reg)}
    if stk:
        spec["stacked_on"] = {"dep": stk["dep"], "branch": stk["branch"], "sha": stk["sha"]}
    # the task's grade (plan, else derived from its tier) and the grade of this session's work (a subtask's own grade
    # wins): implement and qa derive their step from it (--grade replaces it for the step); review runs step review
    grade = task_grades(plan, reg, a.policy, [task])[task["id"]]["grade"]
    if a.phase != "lead" and (sub or {}).get("grade"):
        grade = sub["grade"]
    if a.phase in ("lead", "implement", "review", "verify"):
        spec["grade"] = grade
        if a.phase == "lead" and task.get("grade_reason"):
            spec["grade_reason"] = task["grade_reason"]
    step_grade = a.grade or grade
    tstep = task.get("step")
    if a.phase in ("lead", "implement") and not info["worktrees"]:
        prev = serial_predecessor(plan, reg, task)
        if prev and (verdict_of(plan, reg, prev, "qa")[0] or {}).get("state") != "PASS":
            print(f"factory-pipeline: {task['repo']} takes one task at a time: task {prev} has no QA PASS yet; "
                  f"start {task['id']} after it", file=sys.stderr)
    if a.phase == "lead" and xs:
        if a.report_to is not None:
            record_report_to(plan, a.report_to, task["id"])
        print(xs_lead_steps(a, reg, pipe, plan, task, info, spec["base"]))
        return 0
    if a.phase == "implement" and xs:
        die(f"task {task['id']} is tier XS: no implement session; the run lead edits the owned paths itself on "
            f"{plan['topic']} (`dispatch --phase lead` prints the steps)")
    if a.phase == "lead":
        hint = base_health_hint(info, spec)
        if hint:
            print(hint, file=sys.stderr)
        # the lead session's route (--agent is ignored: the lead step prefers pipeline.lead_agent), and the forecast
        # of the implement and review routes its prompt names
        lead_r = dispatch_route(a, pipe, plan, "lead", label, "lead", prefer=pipe.get("lead_agent"), explicit=False)
        forecast = forecast_routes(a.policy, pipe, plan, task, step_grade, available_agents(pipe, plan))
        for role in ("implement", "review"):
            fr = forecast[role]
            print(f"model: {label} {role} -> " + (f"UNRESOLVED ({fr['error']})" if "error" in fr else route_text(fr)),
                  file=sys.stderr)
        impl = forecast["implement"].get("agent") or impl
        reviewer = forecast["review"].get("agent") or explicit_reviewer(task) or "the other family"
        if not info["worktrees"]:
            place = orca_cmd.placement(reg, info["registry"], info["path"], spec["base"], branch)
            where = f"the main checkout {info['path']}"
        else:
            # the task worktree is created here on the task branch, from the base (a later wave: from plan.topic, which
            # carries the earlier waves); a later lead resumes in it
            home = worktree_for(info["path"], branch)[0]
            place = ({"worktree": f"path:{home}", "new": False, "reason": "task worktree exists: resume in it"} if home
                     else orca_cmd.placement(reg, info["registry"], info["path"], spec["base"], branch))
            if not home:
                # Place the new checkout beside the integration checkout, when present.
                parent = worktree_for(info["path"], plan["topic"])[0]
                if parent:
                    place["parent"] = parent
                    place["reason"] = f"beside the integration checkout {parent}"
                else:
                    print(f"factory-pipeline: Orca parent: no checkout has the topic branch {plan['topic']} checked "
                          f"out, so the Orca parent of the new task worktree falls back to the main checkout "
                          f"{info['path']}; set plan.topic to your own integration branch (or check "
                          f"{plan['topic']} out) before dispatching", file=sys.stderr)
                if stk:  # a sibling of the dependency's worktree, never its child
                    place["reason"] = (f"stacked on {stk['dep']}@{stk['sha'][:10]}: a sibling beside "
                                       f"{parent or main_checkout(info['path'])}")
            where = "this task worktree"
        lead = lead_r["agent"]
        report_to = a.report_to if a.report_to is not None else report_addresses(plan).get("run_lead")
        prompt = lead_prompt(plan, task, spec, info, impl, reviewer, where, report_to, a.policy, reg,
                             subagent_rule(a, reg, "lead", lead), notes=session_notes(a),
                             note_files=[p for p, _ in session_note_files(a)])
        if resume:
            prompt += "\n" + resume
        prompt = with_session_lines(a, prompt, reg)
        if a.agent and a.agent != lead:
            print(f"factory-pipeline: the task lead is {lead} (step lead: {lead_r['why']}); --agent {a.agent} "
                  f"is ignored for --phase lead (implement, review and QA keep their routes)", file=sys.stderr)
        if fresh:  # any runner: the task branch is cut from spec base, which the record names by SHA
            try:
                os.remove(sync_file(plan, task["id"]))  # a leftover of an earlier, removed task branch
            except FileNotFoundError:
                pass
            if stk:
                fstate.write_json(stack_file(plan, task["id"]), {"dep": stk["dep"], "branch": stk["branch"],
                                                                "sha": stk["sha"], "at": now_utc()}, indent=2)
                print(f"factory-pipeline: task {task['id']} stacks on {stk['dep']}@{stk['sha'][:10]} "
                      f"({stk['branch']}): a sibling worktree beside the integration checkout, not a child of "
                      f"{stk['dep']}'s worktree; merge its later commits, never rebase", file=sys.stderr)
            else:
                try:
                    os.remove(stack_file(plan, task["id"]))  # a leftover of an earlier, removed task branch
                except FileNotFoundError:
                    pass
        if a.report_to is not None:
            record_report_to(plan, a.report_to, task["id"])
        if a.runner == "orca":  # Orca has no nested workers: the task lead is a handoff with its own Run, not a worker
            # resolved before orca_prompt writes the spec: outside the scope, nothing is written
            m = session_model(a, lead_r)
            emit_lead_handoff(reg, lead, orca_prompt(a, prompt, plan), place, branch, m)
        else:
            emit(a, reg, lead_r, prompt, place, f"lead {plan['id']}/{task['id']}")
        child_note(place)
        return 0
    if a.phase != "implement" and not a.sha:
        die(f"{a.phase} needs --sha <candidate commit>")
    if a.phase in ("verify", "review", "qa"):
        # a stacked task is verified only once its dependency's review PASS is in the candidate: nothing unverified
        # reaches a PASS through the dependent
        g = stack_gate(plan, reg, info, task, a.sha)
        if g:
            die(f"{a.phase} of {task['id']} at {a.sha[:10]}: {g['reason']}")
    routed = None  # the implement route without --agent: what the plan's routing starts
    if a.phase == "implement":
        # --step wins, then the fix round's step, then the task's ui-draft step, then the grade's implement step
        impl_step = (a.step or (model_policy.step_for("fix", step_grade, fix_n) if fix_n else None)
                     or ("ui-draft" if tstep == "ui-draft" else model_policy.step_for("implement", step_grade)))
        routed = dispatch_route(a, pipe, plan, impl_step, label, "implement", prefer=impl, explicit=False)
    paths = a.paths or ((sub or {}).get("paths") if sub else None)
    if paths:
        bad = [f"{p} {path_problem(p)}" for p in paths if path_problem(p)]
        if bad:
            die("--paths " + "; ".join(bad))
        outside = [p for p in paths if not inside_owned(p, task["paths"])]
        if outside:
            die(f"--paths {', '.join(outside)} outside the owned paths of task {task['id']}: {', '.join(task['paths'])}")
        excluded = [p for p in paths if excluded_by(p, task.get("exclusions") or [])]
        if excluded:
            die(f"--paths {', '.join(excluded)} overlap the exclusions of task {task['id']}: "
                f"{', '.join(task.get('exclusions') or [])}")
        spec["subtask_paths"] = paths
    elif a.phase == "implement" and a.agent and a.agent != routed["agent"]:
        die(f"task {task['id']} is planned for {routed['agent']} (step {routed['step']}); set `implementer: {a.agent}` "
            "in the plan (review and QA avoid it) instead of --agent (a subtask session with --paths may name its own "
            "model)")
    if sub:
        spec["subtask"] = sub["id"]
        spec["subtask_objective"] = sub.get("objective")
        for k in ("checks", "acceptance"):
            if sub.get(k):
                spec[f"subtask_{k}"] = sub[k]
        if placement == "child":
            spec["placement_reason"] = sub.get("reason")
    # implement, review and per-task QA join the task lead's worktree or an Orca child of it (a no-worktree repo: its
    # main checkout)
    home_reason = "the task lead's worktree"
    if xs:  # review and QA read the run lead's topic checkout (else the repo checkout): there is no task worktree
        topic_home = worktree_for(info["path"], plan["topic"])[0] if info["path"] else None
        home = topic_home or info["path"]
        home_reason = (f"tier XS: the run lead's checkout of {plan['topic']}" if topic_home
                       else "tier XS: the repo checkout (no task worktree)")
    else:
        home = task_worktree(plan, info, task, branch) if info["worktrees"] else None
    child_name = child_branch(branch, sub["id"] if sub else None, a.phase, a.sha)
    if placement == "child":
        joined = orca_cmd.child_placement(child_name, branch if a.phase == "implement" else a.sha, home)
    else:
        joined = {"worktree": f"path:{home}", "new": False, "reason": home_reason} if home else None
    if a.phase == "implement":
        spec.pop("checks", None)
        spec.pop("subtask_checks", None)
        r = dispatch_route(a, pipe, plan, impl_step, label, "implement", prefer=impl) if a.agent else routed
        agent = r["agent"]
        place = joined or orca_cmd.placement(reg, info["registry"], info["path"], spec["base"], branch)
        edit = "the subtask_paths" if paths else "the owned paths"
        report = ("Report to the task lead: changed paths, each check with exact counts (or NOT_RUN with command and "
                  "reason), limitations, out-of-scope findings. Never merge or push.")
        checks = ("Run no test suites; only a syntax check of the files you edited (bash -n, python3 -m py_compile, "
                  "JSON parse). The task's verify session runs the tests once.\n")
        if placement == "child":
            # a child has its own index: the sub-session commits there and the task lead merges the child branch
            prompt = (f"Implementation sub-session of task {task['id']} in an Orca child "
                      f"worktree of {home}, on its own branch {child_name} from {branch}. Edit only {edit}. Commit on "
                      "your child branch with explicit paths (`git add -- <paths>`, Conventional Commits); the task lead "
                      f"merges it into {branch} and removes the child at once. {orca_cmd.CHILD_RULE.split(';')[0]}.\n"
                      f"{report} Name your child branch and HEAD SHA.\n{subagent_rule(a, reg, 'implement', agent)}\n"
                      + spec_json(spec))
        else:
            # a non-committing sub-session of the task lead, also in a no-worktree repo without --paths: only the task
            # lead commits (one shared index); there is no committing implementation worker in a shared checkout
            prompt = (f"Implementation sub-session of task {task['id']}. Work in "
                      f"{home or info['path']} on branch {branch}: never switch branches or create a worktree. Edit only "
                      f"{edit}. Do NOT commit, stage or stash: one shared index; the task lead commits.\n{report}\n"
                      f"{subagent_rule(a, reg, 'implement', agent)}\n" + spec_json(spec)
                      + (f"\nNo worktree: {info['reason']}. Never two sessions editing or importing the project at once."
                         if not info["worktrees"] else ""))
        fix_line = (f"Fix round {fix_n} of {FIX_ROUNDS} (step {r['step']}): the candidate failed review or QA; fix the "
                    "findings of the latest FAIL verdict inside your paths. After the last fix round the next FAIL "
                    "blocks the task (BLOCKED: report to the run lead).\n" if fix_n else
                    f"Fix round 0 (step {r['step']}): the first implementation, no FAIL verdict yet.\n")
        prompt = with_session_lines(a, with_test_env(prompt + "\n" + fix_line + SPEC_COMPLETE + "\n" + checks), reg)
        why = f"step {r['step']}: {r['why']}"  # an explicit --agent says so in the route's why
        start = git(home or info["path"], "rev-parse", "--verify", "HEAD")[0]
        started = emit(a, reg, r, prompt, place, f"implement {plan['id']}/{task['id']}" + (f"/{sub['id']}" if sub else ""), plan)
        # an ad hoc --paths session of its own model (no subtask id) is a slice: the task's record keeps its implementer
        if a.runner != "print" and (sub or not (a.paths and a.agent)):
            m = a._model
            rec = {"agent": started, "why": why if started == agent else f"--runner agent runs {started}",
                   "model": m["model"], "effort": m["effort"], "step": m["step"], "fix_round": fix_n,
                   "paths": paths or task["paths"],
                   "start": start,
                   "timestamp": now_utc()}
            if a.runner == "orca" and getattr(a, "_spec_path", None):
                rec["spec"] = a._spec_path  # the implement spec this session got: nudge maps it to the subtask
            pr.record(plan, task["id"], sid, "implementer", rec)
        child_note(place)
        return 0
    if placement == "child":
        at_head = child_at_head(a.sha, home)
    elif xs:
        at_head = (f"Candidate SHA: {a.sha}. Tier XS: the run lead committed it on {plan['topic']}; you read its checkout "
                   f"{home}: first check `git rev-parse HEAD` equals it; otherwise report NOT_INDEPENDENT and stop. Never "
                   "check out, stage, commit or stash." if topic_home else None)
    else:
        at_head = (f"Candidate SHA: {a.sha}. You share the task worktree {home} with the task lead, who keeps HEAD at "
                   "the candidate: first check `git rev-parse HEAD` equals it; otherwise report NOT_INDEPENDENT and stop. "
                   "Never check out, stage, commit or stash." if home else None)
    sub_impl = impl  # the recorded (else planned) implementer: review and QA avoid its family
    if a.phase == "qa":
        step = a.step or model_policy.step_for("qa", step_grade)
        prefer = None
    else:
        step = a.step or ("ui-review" if tstep in TASK_STEPS else "review")
        prefer = explicit_reviewer(task, sub)
    # routed: the plan's routing without --agent; its SAME_MODEL alone stamps a reviewer fallback (an explicit --agent
    # of the implementer's family while the other family is up is no fallback)
    routed = dispatch_route(a, pipe, plan, step, label, a.phase, avoid=sub_impl, prefer=prefer, explicit=False)
    r = dispatch_route(a, pipe, plan, step, label, a.phase, avoid=sub_impl, prefer=prefer) if a.agent else routed
    agent = r["agent"]
    place = joined or {"worktree": f"path:{info['path']}", "new": False, "reason": info["reason"]}
    title = f"{a.phase} {plan['id']}/{task['id']}" + (f"/{sub['id']}" if sub else "")
    if a.phase == "qa":  # per-task QA: in the task worktree (or a child of it), or the main checkout of a no-worktree repo
        stacked = stack_base(plan, reg, info, task, a.sha)  # a stacked task: only its own delta past the dependency
        base, _ = stacked if stacked is not None else review_base(info, plan["topic"], spec["base"], a.sha)
        previous = fstate.read_json(verdict_file(plan, task["id"], "qa", sid))
        stale = previous and previous.get("fingerprint") != scope_fingerprint(plan, reg, task["id"])
        failed = []
        if (previous and not stale and previous.get("state") == "FAIL" and previous.get("failed_suites")
                and previous.get("sha") != git(info["path"], "rev-parse", a.sha)[0]):
            base, failed = previous["sha"], previous["failed_suites"]
        suites = runall_suites(home or info["path"])
        qa_task, selection = task, None
        if failed:  # a re-QA: only the failed suites plus the task check suites the fix delta reaches
            qa_task, selection = re_qa_task(task, suites, home or info["path"], base, a.sha)
        explicit, _, _ = pr.qa_checks([qa_task], suites, failed)
        cases, counts = affected_case_lines(home or info["path"], base, a.sha, suites, explicit, selection)
        selection_preflight(cases, counts, a.suite_warn)
        prompt = (f"QA worker for plan {plan['id']} ({plan['title']}), repo {task['repo']}, branch {branch}, task {task['id']}"
                  + (f", subtask {sub['id']}" if sub else "") + ".\n" + SPEC_COMPLETE + "\n"
                  + qa_body(a.sha, [qa_task], at_head, base=base, failed_suites=failed, small=pr.small_task(plan, task),
                            runall=suites, tiers=pipe.get("qa_tiers"), subagents=subagent_rule(a, reg, "qa", agent))
                  + "\n" + cases + ("\nThe tier command already passes these cases: run-all gives affected-only suites with a case map --case."
                                      if cases.startswith("Affected cases (tests/affected.py cases):") else "")
                  + ("\nSubtask: " + spec_json({k: v for k, v in spec.items() if k.startswith("subtask")}) if sub else "")
                  + (f"\nNo worktree: {info['reason']}. Work in {info['path']} on {branch}." if not info["worktrees"] else "")
                  + known_failing_block(plan))
        prompt = with_session_lines(a, with_test_env(prompt), reg)
        emit(a, reg, r, prompt, place, title, plan)
        child_note(place)
        return 0
    if agent == sub_impl:
        print(f"factory-pipeline: reviewer {agent} is the implementer's model: the verdict counts as SAME_MODEL", file=sys.stderr)
    stacked = stack_base(plan, reg, info, task, a.sha)  # a stacked task: only its own delta past the dependency
    base, base_note = stacked if stacked is not None else review_base(info, plan["topic"], spec["base"], a.sha)
    xs_specs = []
    if xs:  # tier XS: its own diff (in a multi-task plan: its owned paths, the topic carries other tasks' merges)
        base, xs_specs, base_note = xs_diff_base(plan, reg, info, task, a.sha)
    plugin_repo = task["repo"] == "plugin" or (info["path"] and os.path.isfile(
        os.path.join(info["path"], ".claude-plugin", "plugin.json")))
    checklist = ("skills/factory-core/references/plugin-review.md" if plugin_repo
                 else "the routed lead skill's review checklist")
    failed, retry = [], False
    if a.phase == "verify":
        previous = fstate.read_json(verdict_file(plan, task["id"], "qa", sid))
        if (previous and previous.get("fingerprint") == scope_fingerprint(plan, reg, task["id"])
                and previous.get("state") == "FAIL"
                and previous.get("sha") != git(info["path"], "rev-parse", a.sha)[0]):
            base, failed, retry, base_note = previous["sha"], previous.get("failed_suites", []), True, "fix delta since previous candidate"
    prompt = (f"Review worker ({agent}) for code written by {sub_impl}"
              + (f" (subtask {sub['id']}; record with `verdict --subtask {sub['id']}`)" if sub else "")
              + (". Read-only: edit nothing, commit nothing. Review before running tests.\n" if a.phase == "verify"
                 else ". Read-only: edit nothing, commit nothing. Run no suites; only a minimal repro when needed.\n")
              + SPEC_COMPLETE + "\n" + subagent_rule(a, reg, "review", agent) + "\n"
              + (at_head + "\n" if at_head else f"Candidate SHA: {a.sha}. ")
              + (f"Review the whole diff `git diff {base}...{a.sha}` (not only the owned paths)" if not xs_specs else
                 f"Review the diff `git diff {base}...{a.sha} -- {' '.join(shlex.quote(p) for p in task['paths'])}`; "
                 f"`git log --no-merges --full-diff --name-only {base}..{a.sha} -- "
                 f"{' '.join(shlex.quote(p) for p in task['paths'])}` lists every file its own commits change")
              + (f" ({base_note})" if base_note else "")
              + " against the spec: scope (a change outside the owned paths is a finding), correctness, safety rules, "
              + checklist + ", tests per behaviour change, conventions.\n"
              + spec_json(spec)
              + "\nReport: `path:line severity problem fix` per finding, then `VERDICT: PASS|FAIL`."
              + (f"\nNo worktree: {info['reason']}. Read the commits from {info['path']}; do not check out anything." if not info["worktrees"] else ""))
    if a.phase == "verify":
        suites = runall_suites(home or info["path"])
        selected_task, selection = task, None
        if retry:  # a re-verify: only the failed suites plus the task check suites the fix delta reaches
            selected_task, selection = re_qa_task(task, suites, home or info["path"], base, a.sha)
        explicit, _, _ = pr.qa_checks([selected_task], suites, failed)
        cases, counts = affected_case_lines(home or info["path"], base, a.sha, suites, explicit, selection)
        selection_preflight(cases, counts, a.suite_warn)
        prompt += ("\nReview first. If any blocking finding exists, report FAIL and run no tests. "
                   "Otherwise run the following QA once.\n"
                   + qa_body(a.sha, [selected_task], at_head, base=base,
                             failed_suites=failed, small=pr.small_task(plan, task), runall=suites,
                             tiers=pipe.get("qa_tiers")) + "\n" + cases
                   + known_failing_block(plan))
        prompt += ("" if prompt.endswith("\n") else "\n") + verify_run_stop(reg, a.plan)
        prompt = with_test_env(prompt)
    fallback = bool(routed["same_model"]) and agent == routed["agent"]
    if fallback:
        prompt = routed["same_model"] + "\n" + prompt
    prompt = with_session_lines(a, prompt, reg)
    started = emit(a, reg, r, prompt, place, title, plan)
    full, rc = git(info["path"] or ".", "rev-parse", "--verify", "--quiet", a.sha + "^{commit}")
    sha = full if rc == 0 and full else a.sha
    # what verdict reads: a fallback is stamped only for this reviewer on this candidate, never from availability later
    if a.runner != "print":
        pr.record(plan, task["id"], sid, "reviewer",
                  {"agent": started, "sha": sha, "implementer": sub_impl,
                   "paths": paths or task["paths"],
                   "fallback": same_model_fallback(a.policy, routed) if fallback and started == agent else None,
                   "timestamp": now_utc()}, sha)
    child_note(place)
    return 0


def retry_checks(task, runall=None):
    """The task checks a re-verify keeps. A repo with tests/run-all.sh: the run-all commands and the suites are
    dropped, the failed suites plus `--affected --base <previous candidate>` replace them; any other command
    (`python3 -B scripts/build-registry.py --check`) stays. A repo without it (a product repo): its check commands
    (`dotnet test ...`) all stay, because a failed_suites list cannot name them."""
    return [c for c in task.get("checks", [])
            if not pr.mentions_runall(c) and not (runall and pr.SUITE_CHECK.search(c))]


def re_qa_task(task, suites, path, base, sha):
    """(task, selection) of a re-QA or re-verify after a QA FAIL that recorded --failed-suites: the task's checks are
    retry_checks (its other commands stay) plus, as one `--only-suites` check, the task check suites the fix delta
    reaches (tests/affected.py reaches them: base is the failed candidate). The failed suites join through
    qa_checks(failed_suites), so the tier command is `--within` the failed suites plus those reached task suites, never
    all the task check suites. selection is affected_selection's result, handed on to affected_case_lines."""
    selection = affected_selection(path, base, sha, suites)
    checks = retry_checks(task, suites)
    if isinstance(suites, set):
        if selection[0] is None:
            # the selection was not computed (affected.py missing or failing, git diff failing): the safe side keeps
            # every task check suite
            checks.extend(c for c in task.get("checks", []) if pr.mentions_runall(c) or pr.SUITE_CHECK.search(c))
            return dict(task, checks=checks), selection
        reached = [s for s in pr.qa_checks([task], suites)[0] if s in selection[0]]
        if reached:
            checks.append("tests/run-all.sh --only-suites " + ",".join(reached))
    return dict(task, checks=checks), selection


def child_branch(parent, sid, phase, sha=None):
    """An Orca child's name (and branch) under `parent`: `<parent>--<subtask>` for an implement session (the task lead
    merges that branch), `<parent>--[<subtask>--]<phase>-<sha7>` for review and QA, so the review and the QA of one
    candidate, or of a subtask whose implement child still exists, never collide in Orca."""
    if phase == "implement":
        return f"{parent}--{sid or phase}"
    return f"{parent}--" + (f"{sid}--" if sid else "") + f"{phase}-{str(sha)[:7]}"


def child_note(place):
    """A child worktree command also says the rule on stderr (stdout carries only the commands to run: the repo visibility line when Orca hides it, then the one launch command)."""
    if place.get("worktree") == "new-child":
        where = (f"run the command from {place['child_of']} (Orca makes the child of the worktree it runs in); "
                 if place.get("child_of") else "")
        print(f"factory-pipeline: child worktree ({place.get('reason')}): {where}{orca_cmd.CHILD_RULE} "
              "(`orca worktree rm --worktree path:<child>`)", file=sys.stderr)


# ---------------------------------------------------------------- verdicts

PLANNER_DIR = "_planner"  # the planner's specs: reserved, `validate` rejects a plan id that maps to it


def plan_dir_name(plan_id):
    return "".join(c if c.isalnum() or c in "-_." else "_" for c in str(plan_id))


def verdict_dir(plan):
    return os.path.join(fstate.persistent(), "pipeline", plan_dir_name(plan["id"]))


def safe_name(x):
    return "".join(c if c.isalnum() or c in "-_." else "_" for c in str(x))


SUB_SEP = "@"  # <task>@<subtask>: no task id contains it (ID_RULE), so no task's file name collides with a subtask's
LEGACY_SUB = "__sub-"  # older records: <task>__sub-<subtask>, which task id "<task>__sub-<subtask>" also produced


def verdict_file(plan, task, phase, subtask=None):
    """The current verdict of a task phase: <task>__<phase>.json; a subtask's own review or QA (--subtask) lives apart
    from the task's: <task>@<subtask>__<phase>.json."""
    sub = f"{SUB_SEP}{safe_name(subtask)}" if subtask else ""
    return os.path.join(verdict_dir(plan), f"{safe_name(task)}{sub}__{phase}.json")


def candidate_file(plan, task, phase, sha, by, subtask=None):
    """Every verdict is also kept per candidate: <task>__<phase>__<sha12>__<by>.json (a subtask: <task>@<id>__...)."""
    sub = f"{SUB_SEP}{safe_name(subtask)}" if subtask else ""
    return os.path.join(verdict_dir(plan), f"{safe_name(task)}{sub}__{phase}__{sha[:12]}__{safe_name(by)}.json")


def scope_fingerprint(plan, reg, task_id):
    """A task's fingerprint, or for integration:<repo> the fingerprints of every task of that repo."""
    pipe = settings(reg)
    if task_id.startswith("integration:"):
        key = task_id.split(":", 1)[1]
        parts = sorted(task_fingerprint(t, pipe) for t in plan.get("tasks", []) if t.get("repo") == key)
        return hashlib.sha256("".join(parts).encode()).hexdigest()[:16]
    return task_fingerprint(find_task(plan, task_id), pipe)


def read_verdict(plan, reg, task_id, phase, blockers):
    """The recorded verdict, or None with a blocker when it is missing or was recorded for another version of the plan."""
    rec = fstate.read_json(verdict_file(plan, task_id, phase))
    if not isinstance(rec, dict) or not rec.get("sha"):
        blockers.append(f"{task_id}: no {phase} verdict")
        return None
    if rec.get("fingerprint") != scope_fingerprint(plan, reg, task_id):
        blockers.append(f"{task_id}: {phase} verdict is STALE - the plan's objective, paths, acceptance, checks or agents changed since")
        return None
    return rec


def subtask_failures(plan, reg, task_id, target):
    """The subtask review/QA verdicts of a task that are not PASS on the target (the commit being graded: the
    integration HEAD in the gate, the task candidate in status): each blocks the gate and status. Every record of this
    version of the plan counts (the current file and the per-candidate archives; STALE records are ignored), but only
    when its commit is the target or an ancestor of it: a PASS on a fix left on an unmerged child branch never resolves
    a FAIL. Per subtask and phase, a candidate's own verdict is its current record (else its latest archive, a tie keeps
    the non-PASS) and only applicable candidates that no other applicable one contains decide: a PASS on a newer commit
    resolves an older FAIL, a late PASS on an older candidate never resolves a newer FAIL. New-style records supersede
    legacy records for the same subtask and phase."""
    vdir = verdict_dir(plan)
    # legacy <task>__sub-<id> records count only when their own task and subtask fields name this task's subtask: task
    # "<task>__sub-<id>" wrote the same names
    pres = (f"{safe_name(task_id)}{SUB_SEP}", f"{safe_name(task_id)}{LEGACY_SUB}")
    names = sorted(os.listdir(vdir)) if os.path.isdir(vdir) else []
    fp, groups = None, {}
    for n in names:
        pre = next((x for x in pres if n.startswith(x)), None)
        if not pre or not n.endswith(".json"):
            continue
        rec = fstate.read_json(os.path.join(vdir, n))
        if (not isinstance(rec, dict) or rec.get("task") != task_id or not rec.get("subtask")
                or rec.get("phase") not in ("review", "qa") or not rec.get("sha")
                or not n.startswith(f"{pre}{safe_name(rec['subtask'])}__")):
            continue
        modern = f"{pres[0]}{safe_name(rec['subtask'])}__{rec['phase']}"
        fp = fp or scope_fingerprint(plan, reg, task_id)
        if pre == pres[1]:
            archive = re.compile(re.escape(modern) + r"__[0-9a-f]{12}__[^/]+\.json$")
            superseded = False
            for name in names:
                if name != modern + ".json" and not archive.fullmatch(name):
                    continue
                newer = fstate.read_json(os.path.join(vdir, name))
                if (isinstance(newer, dict) and newer.get("fingerprint") == fp
                        and newer.get("task") == task_id and newer.get("subtask") == rec["subtask"]
                        and newer.get("phase") == rec["phase"]):
                    superseded = True
                    break
            if superseded:
                continue
        if rec.get("fingerprint") != fp:
            continue
        current = n == f"{pre}{safe_name(rec['subtask'])}__{rec['phase']}.json"
        groups.setdefault((rec["subtask"], rec["phase"]), []).append((current, rec))
    if not groups:
        return []
    path = repo_info(plan, reg, find_task(plan, task_id)["repo"])["path"] or "."
    out = []
    for (sid, phase), recs in sorted(groups.items()):
        by_sha = {}
        for current, rec in recs:
            by_sha.setdefault(rec["sha"], []).append((current, rec))
        eff = {}
        for sha, rs in by_sha.items():
            if target and sha != target and not is_ancestor(path, sha, target):
                continue
            cur = [r for c, r in rs if c]
            eff[sha] = cur[0] if cur else max((r for _, r in rs),
                                              key=lambda r: (str(r.get("timestamp", "")), r.get("state") != "PASS"))
        tips = [sha for sha in eff if not any(o != sha and is_ancestor(path, sha, o) for o in eff)]
        for sha in sorted(tips):
            rec = eff[sha]
            if rec.get("state") != "PASS":
                out.append(f"subtask {sid} {phase} {rec.get('state')} at {sha[:10]} by {rec.get('by')} (fix it, then "
                           f"record `verdict --subtask {sid}` PASS on a commit that contains {sha[:10]})")
    return out


IMPL_TAIL = "__implementer.model.json"


def subtask_implementers(plan, task_id):
    """{subtask id: recorded implementer agent} from `dispatch --phase implement --subtask` records of a task."""
    vdir = verdict_dir(plan)
    pre = f"{safe_name(task_id)}{SUB_SEP}"
    out = {}
    for n in sorted(os.listdir(vdir)) if os.path.isdir(vdir) else []:
        if n.startswith(pre) and n.endswith(IMPL_TAIL) and len(n) > len(pre) + len(IMPL_TAIL):
            rec = fstate.read_json(os.path.join(vdir, n))
            if isinstance(rec, dict) and rec.get("agent"):
                out[n[len(pre):-len(IMPL_TAIL)]] = rec["agent"]
    return out


def subtask_reviews(plan, reg, task_id, sid, target, stale=None, cache=None, checking=(), after=None):
    """PASS reviews on the target or an ancestor whose reviewed paths are unchanged."""
    vdir = verdict_dir(plan)
    pre = f"{safe_name(task_id)}{SUB_SEP}{safe_name(sid)}__review"
    path = repo_info(plan, reg, find_task(plan, task_id)["repo"])["path"] or "."
    fp, out = scope_fingerprint(plan, reg, task_id), []
    for n in sorted(os.listdir(vdir)) if os.path.isdir(vdir) else []:
        if not (n == pre + ".json" or (n.startswith(pre + "__") and n.endswith(".json") and not n.endswith(".model.json"))):
            continue
        rec = fstate.read_json(os.path.join(vdir, n))
        if (isinstance(rec, dict) and rec.get("task") == task_id and rec.get("subtask") == sid
                and rec.get("phase") == "review" and rec.get("state") == "PASS" and rec.get("fingerprint") == fp
                and rec.get("sha") and (rec["sha"] == target or is_ancestor(path, rec["sha"], target))):
            if after and (rec["sha"] == after or not is_ancestor(path, after, rec["sha"])):
                continue
            paths = rec.get("paths") or recorded_subtask_paths(plan, task_id, sid) or find_task(plan, task_id)["paths"]
            scope = dict(find_task(plan, task_id), paths=paths, _subtasks=tuple(sorted((*checking, sid))))
            changed = uncovered_changes(plan, reg, scope, rec["sha"], target, cache=cache)
            if changed:
                if stale is not None:
                    stale.update(changed)
                continue
            out.append(rec)
    return out


def recorded_subtask_paths(plan, task_id, sid):
    """Recover legacy review scope from dispatch provenance or durable task subplans.

    Multiple definitions are unioned conservatively, never narrowed by choosing one.
    Unknown legacy scope retains the whole-task fallback in the caller.
    """
    provenance = pr.recorded(plan, task_id, sid, "implementer") or {}
    if provenance.get("paths"):
        return provenance["paths"]
    folder = os.path.join(verdict_dir(plan), safe_name(task_id))
    paths = set()
    task = find_task(plan, task_id)
    for name in sorted(os.listdir(folder)) if os.path.isdir(folder) else []:
        if not (name.startswith("subplan") and name.endswith(".json")):
            continue
        doc = fstate.read_json(os.path.join(folder, name), {})
        if not isinstance(doc, dict) or doc.get("task") != task_id:
            continue
        for sub in doc.get("subtasks", []):
            if not isinstance(sub, dict) or sub.get("id") != sid:
                continue
            scope = sub.get("paths")
            if (isinstance(scope, list) and scope and all(isinstance(p, str) and not path_problem(p)
                    and inside_owned(p, task["paths"]) and not excluded_by(p, task.get("exclusions", [])) for p in scope)):
                paths.update(scope)
    return sorted(paths)


def review_implementer(pipe, plan, task, subtask=None, item=None, disp=None):
    """Resolve actual execution provenance before falling back to planned routing."""
    rec = pr.recorded(plan, task["id"], subtask, "implementer")
    if rec:
        return rec["agent"], "task dispatch" if not subtask else "subtask dispatch"
    models = set(subtask_implementers(plan, task["id"]).values()) if not subtask else set()
    if len(models) == 1:
        return models.pop(), "subtask implementers"
    if disp and disp.get("implementer") in pipe["agents"]:
        return disp["implementer"], "review dispatch"
    if not subtask and pr.xs_plan(plan, task):
        return xs_implementer(pipe), "tier XS: the run lead implements"
    return pr.planned(pipe, item or task)[0], "planned routing"


def uncovered_pair(plan, reg, task, sha, target, checking=(), cache=None):
    """(files, failed) of _uncovered_changes, memoized only within this evaluation (verdicts may change before the
    next gate); the one memo that uncovered_changes and lead_files_only share."""
    cache = {} if cache is None else cache
    # Only checked descendants can exclude a later covering task. Earlier ancestors
    # cannot affect this result; retaining them would repeat every path through a DAG.
    by_id = {t["id"]: t for t in plan["tasks"]}
    blocked = tuple(sorted(tid for tid in checking if depends(by_id, tid, task["id"])))
    key = (task["id"], task["repo"], tuple(task["paths"]), sha, target, blocked, task.get("_subtasks", ()))
    if key not in cache:
        cache[key] = _uncovered_changes(plan, reg, task, sha, target, checking, cache)
    files, failed = cache[key]
    return list(files), failed


def uncovered_changes(plan, reg, task, sha, target, checking=(), cache=None):
    """Owned files changed since sha that no later task covers and that are not run lead files of the plan.

    A run lead file (run_lead_files: the plan file, its report.md and backlog.md, docs/plans/backlog.md) is never task
    work: the run lead commits it on the integration branch, so a change to only those files never makes a task review
    or QA STALE, the way qa_covers_head already treats the integration QA. Any other owned path keeps the verdict STALE,
    and so does a git error (_uncovered_changes fell back to the owned paths): nothing is dropped then (fail safe).
    Every gate and status check goes through this function, so they cannot disagree."""
    files, failed = uncovered_pair(plan, reg, task, sha, target, checking, cache)
    if failed or not files:
        return files
    lead = run_lead_files(plan, repo_info(plan, reg, task["repo"])["path"])
    return [f for f in files if norm_path(f) not in lead]


def lead_files_only(plan, reg, task, sha, target, cache=None):
    """Sorted run lead files that uncovered_changes dropped for this task since sha, when that is the only change
    (the verdict stays valid only because of them); [] when git failed, when nothing was dropped or when another
    file remains. The gate and status print it as a NOTE, so a kept verdict is never silent."""
    files, failed = uncovered_pair(plan, reg, task, sha, target, cache=cache)
    if failed or not files:
        return []
    lead = run_lead_files(plan, repo_info(plan, reg, task["repo"])["path"])
    if any(norm_path(f) not in lead for f in files):
        return []
    return sorted(files)


def lead_files_note(plan, reg, task, label, sha, target, cache=None):
    """The NOTE `<label> at <sha10> covers HEAD: only run lead files changed since (<files>)`, or None."""
    dropped = lead_files_only(plan, reg, task, sha, target, cache=cache)
    if not dropped:
        return None
    return f"{label} at {sha[:10]} covers HEAD: only run lead files changed since ({', '.join(dropped)})"


def stale_review_details(plan, reg, task, sha, target, changed):
    """Explain existing stale paths using later owners; never change coverage decisions."""
    path = repo_info(plan, reg, task["repo"])["path"]
    by_id = {t["id"]: t for t in plan["tasks"]}
    later = []
    for t in plan["tasks"]:
        if not depends(by_id, t["id"], task["id"]) or not same_repo(plan, reg, t["repo"], task["repo"]):
            continue
        rv = verdict_of(plan, reg, t["id"], "review")[0]
        branch = task_branch(plan, repo_info(plan, reg, t["repo"]), t)
        tip, _ = git(path, "rev-parse", "--verify", "--quiet", f"refs/heads/{branch}")
        tips = [s for s in (rv.get("sha") if rv else None, tip) if s]
        later.append((t, tips))
    details, owners = [], set()
    for filename in changed:
        commits, rc = git(path, "log", "--format=%H", f"{sha}..{target}", "--", *specs([filename]))
        names = []
        for t, tips in later:
            if (rc == 0 and inside_owned(filename, t["paths"])
                    and not excluded_by(filename, t.get("exclusions", []))
                    and any(is_ancestor(path, c, tip) for c in commits.splitlines() for tip in tips)):
                names.append(t["id"])
                owners.add(t["id"])
        details.append(filename + (" (changed by later task " + ", ".join(names) + ")" if names else ""))
    remedy = ""
    if owners:
        note = "delta after " + ", ".join(sorted(owners))
        remedy = (f"; delta review of {task['id']} at the integration HEAD: "
                  f"`dispatch <plan> --task {task['id']} --phase review --sha {target}` then "
                  f"`verdict <plan> --task {task['id']} --phase review --sha {target} --by <reviewer> --state PASS --note '{note}'`")
    return ", ".join(details) + remedy, bool(owners)


def _uncovered_changes(plan, reg, task, sha, target, checking, cache):
    """(files, failed): owned files changed since sha without current later-task review/QA coverage.

    failed is True when a git error made it fall back to owned paths (fail safe: the whole owned path set, or a
    changed-files set widened to it); uncovered_changes then drops nothing. Run lead files are not filtered here.
    A first-parent topic merge attributes only its introduced side commits. Direct
    topic edits and conflict resolutions changed against every parent have no owner.
    A merge's own changes are files whose combined diff keeps a hunk, so a clean merge
    of a file changed by both sides is not a resolution.
    Recursion checks the covering review itself, so a post-review edit cannot hide
    behind an earlier task's review. Serial checkouts use their QA-delimited starts.
    Path names are read raw (git runs with core.quotePath=false); a name git still quotes
    (a tab, newline, double quote or backslash) stays quoted, is owned by no later task and so
    makes the review STALE (fail safe).
    A path whose content at target equals its content at sha is never changed, and the
    side commits of a merge of the repo's default branch (origin/<b>, else <b>, for b the
    plan base unless it is a SHA, the registry default_branch, then main) are nobody's
    task work: only that merge's own conflict resolutions count. A commit counts as
    default-branch work only when such a merge brought it in (a side commit not already
    in the merge's first parent); a first-parent topic commit made after the review stays
    task work even when it reached the default branch later through another PR (so a
    fast-forward of the topic to the default branch is STALE: fails safe).
    A task branch can sync the topic into itself (a merge whose non-first parents are all on
    the target's first-parent chain). What such a sync merge brings in is topic work the
    first-parent walk attributes on its own (direct topic commits and task merges), so
    counting it again on the task branch double-attributes it: only the sync merge's own
    conflict resolutions count, and a later task that owns them and depends on the task covers them.
    The same holds for a merge from a dependency inside a task merge (a stacked task merging its dependency's branch):
    a merge whose non-first parents are all ancestors of the walked topic merge's first parent brings in only what was
    on the target before this task merge, so a clean merge of the dependency into the dependent never makes the
    dependency's review STALE; a conflict resolution in the dependency's files still does.
    """
    info = repo_info(plan, reg, task["repo"])
    path = info["path"]
    failed = []
    def fail():
        return list(task["paths"]), True
    def fallback():
        failed.append(True)
        return set(task["paths"])
    if not is_ancestor(path, sha, target):
        return fail()
    if sha == target:
        return [], False
    by_id = {t["id"]: t for t in plan["tasks"]}
    def files(a, b):
        out, rc = git(path, "diff", "--name-only", a, b, "--", *specs(task["paths"]))
        return set(out.splitlines()) if rc == 0 else fallback()
    def resolutions(c):
        out, rc = git(path, "diff-tree", "--cc", "-p", "--no-commit-id", "-r", c, "--", *specs(task["paths"]))
        if rc != 0:
            return None
        result = set()
        for line in (out or "").splitlines():
            if line.startswith("diff --cc "):
                # kept exactly as git prints it: a name git still C-quotes stays quoted, matches the
                # same quoted form in `git diff --name-only` (net) and no later task owns it (fail safe)
                result.add(line[len("diff --cc "):])
        return result
    def owns(t, f):
        return any(norm_path(p).rstrip("/") in ("", ".") or norm_path(f) == norm_path(p).rstrip("/")
                   or norm_path(f).startswith(norm_path(p).rstrip("/") + "/") for p in t["paths"])
    later = []
    for t in plan["tasks"]:
        if t["id"] in checking or not depends(by_id, t["id"], task["id"]) or not same_repo(plan, reg, t["repo"], task["repo"]):
            continue
        rv = verdict_of(plan, reg, t["id"], "review")[0]
        if not rv or rv.get("state") != "PASS" or not is_ancestor(path, rv["sha"], target):
            continue
        if uncovered_changes(plan, reg, t, rv["sha"], target, checking + (task["id"],), cache):
            continue
        qa = None
        if not info["worktrees"] and serial_count(plan, reg, task["repo"]) > 1:
            qa = verdict_of(plan, reg, t["id"], "qa")[0]
            if not qa or qa.get("state") != "PASS" or not is_ancestor(path, rv["sha"], qa["sha"]) or not is_ancestor(path, qa["sha"], target):
                continue
            if uncovered_changes(plan, reg, t, qa["sha"], target, checking + (task["id"],), cache):
                continue
        later.append((t, rv, own_start(plan, reg, info, t, rv["sha"])))
    # A sibling can supersede an earlier slice without a task merge. Require its
    # own current paired PASS, and credit only commits contained in that review.
    siblings = []
    if task.get("_subtasks"):
        pipe = settings(reg)
        for sid, impl in subtask_implementers(plan, task["id"]).items():
            if sid in task["_subtasks"]:
                continue
            start = (pr.recorded(plan, task["id"], sid, "implementer") or {}).get("start")
            if not start or not is_ancestor(path, start, target):
                continue
            want = pr.paired(pipe, find_task(plan, task["id"]), impl)
            for rec in subtask_reviews(plan, reg, task["id"], sid, target, cache=cache,
                                       checking=task["_subtasks"], after=sha):
                if rec.get("by") == want or (rec.get("by") == impl and fallback_matches(rec, want)):
                    paths = rec.get("paths") or recorded_subtask_paths(plan, task["id"], sid)
                    if paths:
                        siblings.append((dict(paths=paths), rec, start))
    bad = set()
    net_out, net_rc = git(path, "diff", "--name-only", sha, target, "--", *specs(task["paths"]))
    if net_rc == 0 and not (net_out or "").strip():
        return [], False
    net = set(net_out.splitlines()) if net_rc == 0 else None
    branches = default_branch_names(reg, info, task["repo"])
    default_tip = next((t for b in branches for r in ("remotes/origin", "heads")
                        for t in [git(path, "rev-parse", "--verify", "--quiet", f"refs/{r}/{b}")[0]] if t), None)
    def merges_default(c):
        """c is a merge and all its parents but the first are on the default branch."""
        ps = (git(path, "show", "-s", "--format=%P", c)[0] or "").split()
        return len(ps) > 1 and all(is_ancestor(path, q, default_tip) for q in ps[1:])
    default_side = set()
    if default_tip:
        for m in (git(path, "rev-list", "--merges", f"{sha}..{target}")[0] or "").splitlines():
            ps = (git(path, "show", "-s", "--format=%P", m)[0] or "").split()
            if len(ps) > 1 and merges_default(m) and not is_ancestor(path, m, default_tip):  # not a PR merge on the default branch
                default_side.update((git(path, "rev-list", *ps[1:], "--not", ps[0])[0] or "").splitlines())
    def from_default(c):
        """c came in from the default branch: it is a commit a merge of the default branch brought in, or such a merge itself.
        A first-parent topic commit is task work even when it reached the default branch later through another PR."""
        return bool(default_tip) and (c in default_side or merges_default(c))
    chain, rc = git(path, "rev-list", "--first-parent", f"{sha}..{target}")
    if rc != 0:
        return fail()
    topic_text, topic_rc = git(path, "rev-list", "--first-parent", target)
    if topic_rc != 0:
        return fail()
    topic_chain = set((topic_text or "").splitlines())
    for merge in (chain or "").splitlines():
        if is_ancestor(path, merge, sha):
            continue
        parent_text, rc = git(path, "show", "-s", "--format=%P", merge)
        parents = (parent_text or "").split()
        if rc != 0 or not parents:
            return fail()
        if len(parents) > 1:
            evil = resolutions(merge)
            if evil is None:
                return fail()
            bad.update(evil)
            introduced, rc = git(path, "rev-list", *parents[1:], "--not", parents[0])
            if rc != 0:
                return fail()
            commits = [] if from_default(merge) else (introduced or "").splitlines()
        else:
            commits = [merge]
        for commit in commits:
            if is_ancestor(path, commit, sha):
                continue
            if is_approval_commit(path, commit):
                continue
            parent_text, rc = git(path, "show", "-s", "--format=%P", commit)
            if rc != 0:
                return fail()
            ps = (parent_text or "").split()
            if from_default(commit):
                if is_ancestor(path, commit, default_tip):
                    continue
                cc = resolutions(commit)
                touched = cc if cc is not None else fallback()
            elif len(ps) > 1 and (all(q in topic_chain for q in ps[1:])
                                  or (len(parents) > 1 and all(is_ancestor(path, q, parents[0]) for q in ps[1:]))):
                cc = resolutions(commit)
                touched = cc if cc is not None else fallback()
            else:
                touched = files(ps[0], commit) if ps else fallback()
            for f in touched:
                covered = any(owns(s, f) and is_ancestor(path, start, commit)
                              and not is_ancestor(path, commit, start)
                              and is_ancestor(path, commit, r["sha"]) for s, r, start in siblings)
                if covered:
                    continue
                for t, rv, start in later:
                    if not start or not owns(t, f) or not is_ancestor(path, commit, rv["sha"]) or is_ancestor(path, commit, start):
                        continue
                    if len(parents) > 1:
                        branch = task_branch(plan, info, t)
                        tip = git(path, "rev-parse", "--verify", "--quiet", f"refs/heads/{branch}")[0]
                        if not any(p in (tip, rv["sha"]) or is_ancestor(path, p, rv["sha"]) for p in parents[1:]):
                            continue
                    elif info["worktrees"]:
                        continue
                    covered = True
                    break
                if not covered:
                    bad.add(f)
    return sorted(bad if net is None else {f for f in bad if f in net}), bool(failed) or net is None


def fallback_matches(rec, agent):
    """Accept dispatch/legacy agent IDs and explicit retrospective outage reasons."""
    return rec.get("fallback") in (agent, f"{agent} unavailable")


def fallback_note(rec, agent):
    return f"SAME_MODEL (fallback: {agent} unavailable)" + (f"; note: {rec['note']}" if rec.get("note") else "")


def subtask_coverage(plan, reg, pipe, t, rv, impl, target, allow_same_model, cache=None):
    """Note code subtasks written by the verifier; one task review covers every subtask."""
    blockers, notes = [], []
    implementers = dict(rv.get("implementers", {}))
    implementers.update(subtask_implementers(plan, t["id"]))
    for sid, x in sorted(implementers.items()):
        if x == rv.get("by"):
            recorded = pr.recorded(plan, t["id"], sid, "implementer") or {}
            paths = recorded.get("paths") or t.get("paths", [])
            if not paths or not all(pr.prose_path(p) for p in paths):
                notes.append(f"{t['id']}: subtask {sid} SAME_MODEL (single verify)")
    return blockers, notes


def kept_task_reviews(plan, task_id):
    """The kept per-candidate review records of a task (<task>__review__<sha12>__<agent>.json; never a subtask's
    <task>@<id>__... file): dicts that are the task's own review records with a string sha, newest first."""
    prefix = f"{safe_name(task_id)}__review__"
    vdir = verdict_dir(plan)
    try:
        names = sorted(n for n in os.listdir(vdir) if n.startswith(prefix) and n.endswith(".json"))
    except OSError:
        return []
    recs = []
    for n in names:
        rec = fstate.read_json(os.path.join(vdir, n))
        if (isinstance(rec, dict) and rec.get("task") == task_id and not rec.get("subtask")
                and rec.get("phase") == "review" and isinstance(rec.get("sha"), str) and rec["sha"]):
            recs.append(rec)
    return sorted(recs, key=lambda r: str(r.get("timestamp") or ""), reverse=True)


def earlier_review_fallback(plan, reg, task, by, fingerprint, full):
    """(fallback, sha) a delta review of `task` at `full` keeps, or None: the fallback of the reviewer dispatch recorded
    for the newest earlier review (a kept record of this task, this reviewer and this version of the plan, on an
    ancestor of `full`) whose dispatch started this reviewer with a recorded fallback. Any git error: None."""
    path = repo_info(plan, reg, task["repo"])["path"]
    if not path:
        return None
    for old in kept_task_reviews(plan, task["id"]):
        sha = old["sha"]
        if sha == full or old.get("by") != by or old.get("fingerprint") != fingerprint or not is_ancestor(path, sha, full):
            continue
        d = pr.recorded(plan, task["id"], None, "reviewer", sha)
        if d and d.get("fallback") and d.get("agent") == by and sha.startswith(str(d.get("sha"))):
            return d["fallback"], sha
    return None


def cmd_verdict(a, reg):
    if a.phase == "verify":
        if a.task.startswith("integration:"):
            die("verify verdicts are per task: --task <id>")
        from argparse import Namespace
        if a.failed_at and a.state != "FAIL":
            die("--failed-at goes with --phase verify --state FAIL")
        if a.state == "FAIL" and not a.failed_at:
            a.failed_at = "qa" if a.failed_suites is not None else None
            if not a.failed_at:
                die("verify --state FAIL needs --failed-at review (the review blocked, no test ran) or qa "
                    "(a test failed; add --failed-suites for suites)")
        if a.failed_at == "review" and a.failed_suites is not None:
            die("--failed-at review ran no tests: --failed-suites goes with a QA failure")
        if a.failed_suites is not None and a.state != "FAIL":
            die("--failed-suites goes with --phase qa --state FAIL")
        qa = Namespace(**vars(a))
        qa.phase, qa.implementer, qa.fallback = "qa", None, None
        review = Namespace(**vars(a))
        review.phase, review.failed_suites = "review", None
        if a.failed_at == "qa":
            review.state = "PASS"  # QA only ran after the review passed
        # review first: its arguments (--implementer, --fallback) are the ones that can still die
        result = cmd_verdict(review, reg)
        if result or a.failed_at == "review":
            # a review that blocked the candidate ran no tests: write no QA record, so the previous QA FAIL (its failed
            # suites and base) or the original base and checks still decide what the next verify runs
            if a.failed_at == "review" and not result:
                print("factory-pipeline: review FAIL ran no tests: QA stays NOT_RUN (no QA record written); the next "
                      "verify keeps the previous QA base and the task checks", file=sys.stderr)
            return result
        return cmd_verdict(qa, reg)
    plan = read_plan(a.plan, reg)
    pipe = settings(reg)
    if a.report and not os.path.isfile(a.report):
        die("--report must name an existing file; use --note TEXT for free text")
    if a.implementer and (a.phase != "review" or a.implementer not in pipe["agents"]):
        die("--implementer must name a pipeline agent and goes with --phase review")
    if a.state not in pipe["verdict_states"]:
        die(f"--state must be one of {', '.join(pipe['verdict_states'])}")
    if a.by not in pipe["agents"]:
        die(f"--by must be one of {', '.join(pipe['agents'])}")
    plan["_path"] = a.plan
    task = None
    if a.subtask and (a.task.startswith("integration:") or not id_ok(a.subtask)):
        die(f"--subtask is the id of a subtask of a plan task ({ID_RULE})")
    if not a.task.startswith("integration:"):
        task = find_task(plan, a.task)
        key = task["repo"]
    elif a.phase == "review":
        die("review verdicts are per task: --task <id>")
    else:
        key = a.task.split(":", 1)[1]
        if not any(t.get("repo") == key for t in plan.get("tasks", [])):
            die(f"no task of the plan is in repo {key}")
    if len(a.sha) < 7 or any(c not in "0123456789abcdef" for c in a.sha.lower()):
        die("--sha must be a commit id")
    full, rc = git(repo_info(plan, reg, key)["path"] or ".", "rev-parse", "--verify", "--quiet", a.sha + "^{commit}")
    if rc != 0 or not full:
        die(f"--sha {a.sha} is not a commit of repo {key}")
    if task is not None and a.phase in ("review", "qa") and a.state == "PASS":
        # a stacked task: no PASS on a candidate without its dependency's review PASS (FAIL and the rest are recorded)
        g = stack_gate(plan, reg, repo_info(plan, reg, key), task, full)
        if g:
            die(f"refused: {a.phase} PASS of {a.task} at {a.sha[:10]}: {g['reason']}")
    rec = {"plan": plan.get("id"), "task": a.task, "phase": a.phase, "sha": full, "by": a.by, "state": a.state,
           "fingerprint": scope_fingerprint(plan, reg, a.task),
           "report": os.path.abspath(a.report) if a.report else None,
           "timestamp": now_utc()}
    if a.note is not None:
        rec["note"] = a.note
    if a.failed_suites is not None:
        if a.phase != "qa" or a.state != "FAIL":
            die("--failed-suites goes with --phase qa --state FAIL")
        failed = sorted({s.strip() for s in a.failed_suites.split(',') if s.strip()})
        listed = None  # run-all's --list-suites, read only when a name is outside the (tests|testlab|scripts)/ form
        if any(pr.mentions_runall(s) for s in failed):
            die("--failed-suites never names tests/run-all.sh: a re-QA reruns failed suites, never a full run")

        def suite_ok(s):
            nonlocal listed
            if pr.failed_suite_ok(s):
                return True
            if listed is None:
                listed = runall_suites(repo_info(plan, reg, key)["path"]) or set()
            return s in listed
        if not failed or not all(suite_ok(s) for s in failed):
            die("--failed-suites needs comma-separated suites: names `tests/run-all.sh --list-suites` prints, "
                "or (tests|testlab|scripts)/ paths ending .sh or .py")
        rec["failed_suites"] = failed
    if a.subtask:
        rec["subtask"] = a.subtask
    if a.fallback is not None:
        if a.phase != "review":
            die("--fallback (the unavailable paired reviewer) goes with --phase review")
        unavailable = a.fallback.removesuffix(" unavailable")
        retrospective = a.fallback == f"{unavailable} unavailable"
        if unavailable not in pipe["agents"]:
            die(f"--fallback must be one of {', '.join(pipe['agents'])}")
        if retrospective and not a.subtask:
            die("retrospective --fallback requires --subtask; task reviews use dispatch-recorded fallback or current availability")
        if not retrospective and pr.available(pipe, plan).get(unavailable, {}).get("available"):
            others = [x for x in pipe["agents"] if x != unavailable]
            die(f"--fallback names the paired reviewer that is unavailable, but {unavailable} is available now, so it "
                "cannot be claimed as unavailable"
                + (f" (did you mean the other agent: --fallback '{others[0]} unavailable'?)" if len(others) == 1 else "")
                + f". Example: --fallback 'codex unavailable' --by claude --note TEXT when codex, the paired reviewer, was "
                "down and claude reviewed instead")
        if not (a.note and a.note.strip()):
            die("--fallback requires --note explaining the fallback")
        rec["fallback"] = f"{unavailable} unavailable"
    sub_item = load_subtask(a, plan, reg, task) if a.subplan else None
    if a.subtask:
        provenance = pr.recorded(plan, a.task, a.subtask, "implementer") or {}
        dispatched = pr.recorded(plan, a.task, a.subtask, "reviewer", full) or {}
        previous = fstate.read_json(verdict_file(plan, a.task, a.phase, a.subtask), {})
        if not isinstance(previous, dict) or previous.get("fingerprint") != rec["fingerprint"]:
            previous = {}
        rec["paths"] = ((sub_item or {}).get("paths") or dispatched.get("paths") or provenance.get("paths")
                        or previous.get("paths") or task["paths"])
    if task is not None and a.phase == "review":
        # a fallback only when this candidate's review dispatch was one and started this reviewer
        disp = pr.recorded(plan, a.task, a.subtask, "reviewer", full)
        # the implementer: the recorded one, else what this candidate's review dispatch paired against (routed over
        # the subtask), else the planned routing of the subtask (--subplan) or the task
        impl, source = review_implementer(pipe, plan, task, a.subtask, sub_item, disp)
        if a.implementer:
            recorded = pr.recorded(plan, a.task, a.subtask, "implementer")
            if recorded and recorded.get("agent") != a.implementer:
                die(f"--implementer {a.implementer} conflicts with recorded implementer {recorded.get('agent')} "
                    f"for {a.task}" + (f" subtask {a.subtask}" if a.subtask else ""))
            if not recorded and not a.subtask:
                # no task-level record: review_implementer takes the subtask records when they are unanimous
                models = set(subtask_implementers(plan, a.task).values())
                if len(models) == 1 and a.implementer not in models:
                    die(f"--implementer {a.implementer} conflicts with the recorded subtask implementer {next(iter(models))} "
                        f"for {a.task}: a task review pairs against it (record a task-level implement dispatch for "
                        f"{a.implementer}, or drop --implementer)")
            impl, source = a.implementer, "explicit"
        rec["implementer"] = impl
        rec["implementer_source"] = source
        rec["implementers"] = subtask_implementers(plan, a.task)
        if a.fallback is not None:
            # Gate subtask coverage pairs against the task too, including when
            # the supplied subplan declares its own reviewer.
            want = pr.paired(pipe, task, impl)
            if a.by != impl or not fallback_matches(rec, want):
                die(f"--fallback requires a SAME_MODEL review by implementer {impl} with fallback '{want} unavailable'")
        if (a.fallback is None and disp and disp.get("fallback") and disp["agent"] == a.by == impl
                and full.startswith(str(disp.get("sha")))):
            rec["fallback"] = disp["fallback"]
        if "fallback" not in rec and a.fallback is None and not a.subtask and a.by == impl and not disp:
            # a delta review (a later SHA of an already reviewed task) has no dispatch of its own: it keeps the fallback
            # that dispatch recorded for the task's earlier review by this model. A review dispatch at this SHA (even
            # one that was not a fallback, e.g. codex available again) decides it alone: no inheritance. A task never
            # reviewed before has no earlier record, so it still needs its own dispatch record.
            earlier = earlier_review_fallback(plan, reg, task, a.by, rec["fingerprint"], full)
            if earlier:
                rec["fallback"], rec["fallback_from"] = earlier
                print(f"factory-pipeline: delta review of {a.task} at {full[:10]} keeps the dispatch-recorded fallback of "
                      f"its review at {earlier[1][:10]}", file=sys.stderr)
        if "fallback" not in rec and a.fallback is None and a.by == impl and not disp:
            # no dispatch, --fallback or earlier review recorded a fallback: the plan's own routing still knows when the
            # paired reviewer cannot run (agents --down, RPG_FACTORY_AGENTS, a missing binary). Record that, so a same-model
            # review by the implementer is not a blocker only because the task lead left --fallback out. A review dispatch
            # at this SHA (even one that was not a fallback) decides alone: plan routing never overrides it.
            want = pr.paired(pipe, task, impl)
            state = pr.available(pipe, plan).get(want) if want != impl else None
            if state is not None and not state.get("available"):
                why = f"{want} unavailable per plan routing ({state.get('why') or 'no reason recorded'})"
                rec["fallback"] = f"{want} unavailable"
                rec["fallback_source"] = "plan routing"
                rec["note"] = f"{rec['note']}; {why}" if rec.get("note") else why
                print(f"factory-pipeline: review of {a.task} by {a.by} recorded as a fallback: {why}", file=sys.stderr)
    for k in ("model", "effort"):  # what the session ran with (optional), so reports show it
        if getattr(a, k, None):
            rec[k] = getattr(a, k)
    kept = candidate_file(plan, a.task, a.phase, full, a.by, a.subtask)
    fstate.write_json(kept, rec, indent=2)
    path = verdict_file(plan, a.task, a.phase, a.subtask)
    if task is not None and a.phase == "review" and not a.subtask:
        # the task review the gate reads: a review by another model (a paired review of a Codex subtask recorded
        # without --subtask) never replaces the paired reviewer's record for the same candidate
        old = fstate.read_json(path)
        old_impl = (old.get("implementer") or review_implementer(pipe, plan, task)[0]) if isinstance(old, dict) else impl
        want = pr.paired(pipe, task, a.implementer or old_impl)
        new_pair = pr.paired(pipe, task, rec["implementer"])
        new_paired = a.by == new_pair or (a.by == rec["implementer"] and fallback_matches(rec, new_pair))
        if (not new_paired and isinstance(old, dict) and old.get("by") == want and old.get("sha") == full
                and old.get("fingerprint") == rec["fingerprint"]):
            print(f"factory-pipeline: kept the {want} review of {a.task} at {a.sha[:10]} (the task's paired reviewer); "
                  f"this {a.by} review is kept per candidate only: {kept}. A subtask review takes --subtask <id>.",
                  file=sys.stderr)
            return 0
    fstate.write_json(path, rec, indent=2)
    print(f"recorded {a.phase} {a.state} for {a.task}" + (f" subtask {a.subtask}" if a.subtask else "")
          + f" at {a.sha[:10]} by {a.by}" + "".join(f" {rec[k]}" for k in ("model", "effort") if k in rec) + f": {path}")
    return 0


# ---------------------------------------------------------------- gate

def worktree_records(path):
    """Every `git worktree list --porcelain` record of the repo (main checkout first): path, branch, prunable (the
    directory is gone but git still keeps the record)."""
    out, rc = git(path, "worktree", "list", "--porcelain")
    if rc != 0 or out is None:
        return []
    trees, cur = [], {}
    for line in out.splitlines() + [""]:
        if not line:
            if cur:
                trees.append(cur)
            cur = {}
        elif line.startswith("worktree "):
            cur["path"] = line[9:]
        elif line.startswith("branch "):
            cur["branch"] = line[7:].replace("refs/heads/", "", 1)
        elif line == "prunable" or line.startswith("prunable "):
            cur["prunable"] = True
    return trees


def worktree_for(path, branch):
    trees = worktree_records(path)
    if not trees:
        return None, []
    home = next((t["path"] for t in trees if t.get("branch") == branch), None)
    return home, trees[1:]


def default_branch_names(reg, info, key):
    """Branch names of the repo's default branch, most specific first: the plan base unless it is a SHA, the registry
    default_branch, then main."""
    rreg = (reg.get("repos") or {}).get(info["registry"] or key) or {}
    return list(dict.fromkeys(b for b in (info["base"], rreg.get("default_branch"), "main")
                              if b and not re.fullmatch(r"[0-9a-f]{7,40}", b)))


def is_approval_commit(repo_path, sha):
    """Recognize only signed approve-record changes; artifact-trace owns signature trust.

    Read bytes without newline conversion: apart from the two status values, every
    byte of a modified manifest must be unchanged. Immutable commit IDs cache the result.
    """
    cache = is_approval_commit.__dict__.setdefault("cache", {})
    key = (os.path.normcase(os.path.realpath(repo_path)), sha)
    if key in cache:
        return cache[key]
    cache[key] = False

    def raw(*args):
        r = subprocess.run(["git", "-C", repo_path, *args], capture_output=True,
                           timeout=60, stdin=subprocess.DEVNULL)
        if r.returncode:
            raise ValueError("git read failed")
        return r.stdout

    def manifest(data, approved=False):
        text = data.decode("utf-8")
        front = re.match(r"\A---json[ \t]*\r?\n(.*?)\r?\n---(?:[ \t]*\r?\n|\Z)", text, re.S)
        if not front:
            raise ValueError("missing JSON front matter")
        source = front[1]
        obj = json.loads(source)
        if not isinstance(obj, dict) or not isinstance(obj.get("status"), str):
            raise ValueError("missing status")
        if approved and obj["status"] != "approved":
            raise ValueError("not approved")
        # Locate only the top-level status token, preserving formatting and every other byte.
        decoder = json.JSONDecoder()
        pos, spans = source.index("{") + 1, []
        while True:
            pos = re.match(r"\s*", source[pos:]).end() + pos
            if source[pos] == "}":
                break
            name, pos = decoder.raw_decode(source, pos)
            pos += re.match(r"\s*:\s*", source[pos:]).end()
            start = pos
            _, pos = decoder.raw_decode(source, pos)
            if name == "status":
                spans.append((start, pos))
            pos += re.match(r"\s*", source[pos:]).end()
            if source[pos] == ",":
                pos += 1
        if len(spans) != 1:
            raise ValueError("ambiguous status")
        start, end = spans[0]
        body = text[front.end():]
        lines = list(re.finditer(r"^- Status: ([^\s]+)(?=\r?$)", body, re.M))
        if len(lines) != 1 or (approved and lines[0][1] != "approved"):
            raise ValueError("missing approved body status")
        line = lines[0]
        body = body[:line.start(1)] + "STATUS" + body[line.end(1):]
        return text[:front.start(1)] + source[:start] + '"STATUS"' + source[end:] + text[front.end(1):front.end()] + body

    try:
        header = raw("cat-file", "commit", sha).split(b"\n\n", 1)[0]
        parents = re.findall(rb"^parent ([0-9a-f]+)$", header, re.M)
        if len(parents) != 1 or not re.search(rb"^gpgsig(?:-sha256)? ", header, re.M):
            return False
        entries = raw("diff-tree", "--no-commit-id", "--name-status", "-r", "-z", "--no-renames",
                      parents[0].decode("ascii"), sha).decode("utf-8").split("\0")
        if entries[-1] != "" or len(entries) % 2 != 1:
            return False
        records, runs = set(), {}
        for status, path in zip(entries[0:-1:2], entries[1:-1:2]):
            approval = re.fullmatch(r"(.*?)(?:approvals/AGEN-)([a-z0-9][a-z0-9-]*-[0-9]{3})/assetgen-approval-([0-9a-f]{40}|[0-9a-f]{64})\.json", path)
            run = re.fullmatch(r"(.*?)assetgen/runs/([a-z0-9][a-z0-9-]*-[0-9]{3})/run\.md", path)
            if status == "A" and approval:
                prefix, rid, rev = approval.groups()
                if prefix and not prefix.endswith("/"):
                    return False
                record = json.loads(raw("show", f"{sha}:{path}"))
                blob = raw("rev-parse", f"{sha}:{prefix}assetgen/runs/{rid}/run.md").strip().decode("ascii")
                if not isinstance(record, dict) or (record.get("gate"), record.get("artifact"), record.get("rev")) != ("assetgen-approval", "AGEN-" + rid, rev) or blob != rev:
                    return False
                records.add((prefix, rid))
            elif status == "M" and run:
                prefix, rid = run.groups()
                if prefix and not prefix.endswith("/"):
                    return False
                runs[(prefix, rid)] = path
            else:
                return False
        if not records:
            return False
        # An already-approved run may add a new record without modifying run.md.
        for prefix, rid in records:
            path = f"{prefix}assetgen/runs/{rid}/run.md"
            current = manifest(raw("show", f"{sha}:{path}"), approved=True)
            if (prefix, rid) in runs and current != manifest(raw("show", f"{parents[0].decode('ascii')}:{path}")):
                return False
        if not set(runs) <= records:
            return False
        cache[key] = True
    except (OSError, subprocess.SubprocessError, ValueError, IndexError, AttributeError, TypeError):
        pass
    return cache[key]


def approval_stray(repo_path, base, head, stray):
    """Drop a path only when every non-merge commit touching it is an approval step."""
    kept = []
    for path in stray:
        commits, rc = git(repo_path, "log", "--no-merges", "--format=%H", f"{base}..{head}", "--", path)
        if rc != 0 or not commits or not all(is_approval_commit(repo_path, c) for c in commits.splitlines()):
            kept.append(path)
    return kept


def default_merge_stray(info, key, reg, head, stray):
    """The files of `stray` (changed between the plan base and head) that a merge of the default branch did not bring
    in. A file is credited when head has the content of the merge-base of head and a default branch ref (origin/<b> or
    <b>, every name of default_branch_names): that change is on the default branch, the topic only merged it. A conflict
    resolution or a later topic edit leaves the file different from every such merge-base, so it stays stray. A ref
    that is missing or a git error credits nothing."""
    path = info["path"]
    tips = [t for b in default_branch_names(reg, info, key) for r in ("remotes/origin", "heads")
            for t in [git(path, "rev-parse", "--verify", "--quiet", f"refs/{r}/{b}")[0]] if t]
    for tip in dict.fromkeys(tips):
        if not stray:
            break
        mb, rc = git(path, "merge-base", tip, head)
        if rc != 0 or not mb:
            continue
        out, rc = git(path, "diff", "--name-only", mb, head)
        if rc != 0 or out is None:
            continue
        differs = set(out.splitlines())
        stray = [f for f in stray if f in differs]
    return stray


UNITY_PLANS_DIR = "Documentation~/plans"


def is_unity_package(repo_path):
    """True when the repo root holds a package.json that parses as a JSON object with a 'unity' field (a Unity package).
    Anything unreadable or malformed is a non-Unity repo."""
    if not repo_path:
        return False
    try:
        with open(os.path.join(repo_path, "package.json"), encoding="utf-8-sig") as fh:
            data = json.load(fh)
    except (OSError, ValueError):
        return False
    return isinstance(data, dict) and "unity" in data


def plans_dir(repo_path):
    """Repo-relative directory of the run report and backlog: Documentation~/plans in a Unity package (Unity ignores
    folders ending in ~, so no .meta files are needed), docs/plans in every other repo."""
    return UNITY_PLANS_DIR if is_unity_package(repo_path) else "docs/plans"


def run_report_path(plan, repo_path):
    """Repo-relative path of the plan's run report: <plans_dir>/<plan id>/report.md."""
    return f"{plans_dir(repo_path)}/{plan['id']}/report.md"


def run_lead_files(plan, repo_path):
    """Repo-relative files the run lead owns on the integration branch: the plan file (its own path when it sits inside
    the repo, else docs/plans/<id>.json), its report, the backlog.md beside it and docs/plans/backlog.md (follow-ups,
    wherever the plan file lives); never task work and never stray. A Unity package repo (is_unity_package) also owns
    its report and backlog under Documentation~/plans (run_report_path)."""
    names = {f"docs/plans/{plan.get('id')}.json"} if plan.get("id") else set()
    own = plan.get("_path")
    if own and repo_path:
        try:
            rel = os.path.relpath(os.path.realpath(own), os.path.realpath(repo_path)).replace("\\", "/")
        except ValueError:  # another drive
            rel = ".."
        if not rel.startswith("../") and rel != ".." and not os.path.isabs(rel):
            names.add(rel)
    names |= ({os.path.splitext(n)[0] + "/report.md" for n in names}
              | {n.rpartition("/")[0] + "/backlog.md" if "/" in n else "backlog.md" for n in names}
              | {"docs/plans/backlog.md"})
    if plan.get("id") and is_unity_package(repo_path):
        names |= {run_report_path(plan, repo_path), f"{UNITY_PLANS_DIR}/backlog.md"}
    return {norm_path(n) for n in names}


ENGLISH_ALLOWLIST = "tests/fixtures/english-allow.txt"


class _GitBlob:
    """A file of a commit shaped like the Path scripts/lib/english.allowlist reads (exists, read_text, str)."""

    def __init__(self, repo, head, path):
        self.text = git_blob(repo, head, path)
        self.label = f"{head[:10]}:{path}"

    def exists(self):
        return self.text is not None

    def read_text(self, encoding="utf-8"):
        return self.text or ""

    def __str__(self):
        return self.label


def first_english_breach(english, path, content, allowed):
    """(line number, reasons) of the first line of a run lead file that is not English and is not allowlisted the way
    scripts/checks/english-only.py honours `path:line` and `path:*` entries, or None."""
    if f"{path}:*" in allowed or english.first_offending_line(content) is None:
        return None
    for number, line in enumerate(content.splitlines(), 1):
        reasons = english.classify(line)
        if reasons and f"{path}:{number}" not in allowed:
            return number, reasons
    return None


def run_lead_file_blockers(plan, info, key, head):
    """Blockers of the run lead files on the integration HEAD: unreadable, machine-specific path text, and a line that is
    not English (rule english-only, allowlist read from the same HEAD). At most one machine-path and one English blocker
    per file; `status` shows the same blockers as `gate`."""
    blockers = []
    entries, rc = git(info["path"], "ls-tree", "-r", "--name-only", "-z", head)
    if rc != 0 or entries is None:
        blockers.append(f"{key}: cannot list the integration HEAD tree to check run lead files")
    lead_files = run_lead_files(plan, info["path"])
    paths = sorted(p for p in (entries or "").split("\0") if p and norm_path(p) in lead_files)
    english, allowed, allow_error = None, {}, None
    for path in paths:
        content = git_blob(info["path"], head, path)
        if content is None:
            blockers.append(f"{key}: cannot read run lead file {path} on integration HEAD")
            continue
        hit = plan_paths.machine_path_hit(content)
        if hit:
            blockers.append(f"{key}: run lead file {path} has machine-specific path text `{hit}`: "
                            "write it portable (repo-relative path, ${RPG_FACTORY_WORKSPACE} or ../..)")
        if english is None:  # lazy: the first run lead file loads scripts/lib/english.py and the allowlist once
            import english as english_lib
            english = english_lib
            try:
                allowed = english.allowlist(_GitBlob(info["path"], head, ENGLISH_ALLOWLIST))
            except ValueError as exc:
                allow_error = f"{key}: english-only allowlist {ENGLISH_ALLOWLIST} on integration HEAD is invalid: {exc}"
                blockers.append(allow_error)
        if allow_error:
            continue
        # the exact tree path, like scripts/checks/english-only.py: norm_path folds case on Windows (membership only)
        breach = first_english_breach(english, path, content, allowed)
        if breach:
            number, reasons = breach
            blockers.append(f"{key}: run lead file {path} line {number} is not English ({'; '.join(reasons)}): rule "
                            f"english-only (scripts/lib/english.py); write it in English or allowlist it in {ENGLISH_ALLOWLIST}")
    return blockers


def qa_covers_head(plan, info, qa_sha, head):
    """QA covers later commits only when their entire diff consists of run lead files."""
    if not qa_sha or not head:
        return False
    if qa_sha == head:
        return True
    _, rc = git(info["path"], "merge-base", "--is-ancestor", qa_sha, head)
    if rc != 0:
        return False
    changed, rc = git(info["path"], "diff", "--name-only", "--no-renames", qa_sha, head)
    if rc != 0 or changed is None:
        return False
    lead_files = run_lead_files(plan, info["path"])
    return all(norm_path(path) in lead_files for path in changed.splitlines())


def xs_diff_base(plan, reg, info, task, sha):
    """(base, pathspecs, note) of a tier XS task's own diff `git diff <base>...<sha> [-- <pathspecs>]`. The one-task
    form: review_base from start_base, the whole diff (nothing else is on plan.topic). A multi-task plan (xs_shared):
    plan.topic also carries the other tasks' merges, so the diff is its owned paths from the repo base (validate keeps
    them disjoint from every other task's)."""
    if not xs_shared(plan, reg, task):
        base, note = review_base(info, plan["topic"], start_base(plan, info, task), sha)
        return base, [], note
    return (info["base_sha"] or info["base"], specs(task["paths"]),
            f"tier XS in a multi-task plan: its owned paths only, which no other task owns; plan.topic also carries "
            "the other tasks' merges")


def xs_foreign_files(plan, info, task, base, sha):
    """Files outside the owned paths that the XS task's own commits change (non-merge commits in base..sha touching its
    owned paths, `git log --full-diff`), the run lead's plan files left out; None when git fails."""
    out, rc = git(info["path"], "log", "--no-merges", "--full-diff", "--name-only", "--format=", f"{base}..{sha}",
                  "--", *specs(task["paths"]))
    if rc != 0 or out is None:
        return None
    owned = [norm_path(p).rstrip("/") for p in task["paths"]]
    lead_files = run_lead_files(plan, info["path"])
    return sorted({f for f in out.splitlines() if f.strip() and norm_path(f) not in lead_files
                   and not any(norm_path(f) == o or norm_path(f).startswith(o + "/") for o in owned)})


def xs_diff_above(plan, reg, pipe, task, info, sha):
    """Why the committed diff of a tier XS task (xs_diff_base: `git diff <start>...<sha>`, in a multi-task plan limited
    to its owned paths; the run lead's plan files left out) is above registry pipeline.tiers.XS: a path that is not
    prose, too many files or changed lines, a contract or generated path; in a multi-task plan also a file outside the
    owned paths that its own commits change. Empty when it fits."""
    base, pathspecs, _ = xs_diff_base(plan, reg, info, task, sha)
    out, rc = git(info["path"], "diff", "--numstat", "--no-renames", f"{base}...{sha}", *(["--", *pathspecs] if pathspecs else []))
    if rc != 0 or out is None:
        return [f"`git diff {base}...{sha[:10]}` failed"]
    lead_files = run_lead_files(plan, info["path"])
    rows = [r for r in out.splitlines() if r.count("\t") >= 2 and norm_path(r.split("\t", 2)[2]) not in lead_files]
    rule = pipe["tiers"].get("XS") or {}
    paths = [r.split("\t", 2)[2] for r in rows]
    foreign = xs_foreign_files(plan, info, task, base, sha) if pathspecs else []
    # the files its own commits change outside the owned paths count as its files (prose, max_files) too
    why = (pr.above_xs(rule, paths + (foreign or []), numstat_lines("\n".join(rows)))
           + xs_heavy(plan, reg, rule, task["repo"], paths))
    if foreign is None:
        why.append(f"`git log {base}..{sha[:10]}` failed")
    elif foreign:
        why.append("its commits change paths outside its owned paths: " + ", ".join(foreign[:5])
                   + (" ..." if len(foreign) > 5 else ""))
    return why


def dep_review_pass(plan, reg, path, dep_id, sha):
    """(pass_sha, current_sha) for a stacked task whose reviewed commit is `sha`. current_sha is the dependency's
    current review PASS SHA (None when missing, STALE or not PASS). pass_sha is the SHA of the newest review PASS of the
    dependency that `sha` contains (the current record or a kept per-candidate one of this version of the plan), else
    None. It is returned only when it is the current PASS, or when the current PASS is a delta review on a tree that
    already contains `sha` (e.g. the integration HEAD); otherwise a newer PASS the dependent never merged would hide a
    missing merge, so pass_sha is None. A git error makes is_ancestor false: the blocker stays."""
    cur, _ = verdict_of(plan, reg, dep_id, "review")
    current_sha = cur["sha"] if cur and cur.get("state") == "PASS" else None
    fingerprint = scope_fingerprint(plan, reg, dep_id)
    current_file = verdict_file(plan, dep_id, "review")
    candidates = [(fstate.read_json(current_file), 1)] + [(r, 0) for r in kept_task_reviews(plan, dep_id)]
    best = None
    for rec, is_current in candidates:
        if (not isinstance(rec, dict) or rec.get("task") != dep_id or rec.get("subtask") or rec.get("phase") != "review"
                or rec.get("state") != "PASS" or not isinstance(rec.get("sha"), str) or not rec["sha"]
                or rec.get("fingerprint") != fingerprint or not is_ancestor(path, rec["sha"], sha)):
            continue
        key = (str(rec.get("timestamp") or ""), is_current)
        if best is None or key > best[0]:
            best = (key, rec["sha"])
    pass_sha = best[1] if best else None
    if pass_sha and pass_sha != current_sha and not (current_sha and is_ancestor(path, sha, current_sha)):
        pass_sha = None
    return pass_sha, current_sha


def merged_into_base_note(plan, reg, key, info):
    """The gate note for a repo whose work already merged into refs/remotes/origin/<base> (a post-merge cleanup may
    have removed its integration worktree and local topic branch while the plan stayed open), else None. Reads the
    existing remote-tracking ref (no fetch). A fresh topic with no work never counts: every task of the repo needs a
    current review PASS whose sha is an ancestor of origin/<base>, and the local topic, when it exists, must be one too;
    an existing origin/<topic> must also be in origin/<base> (a pushed topic with a commit the base lacks is not merged)."""
    path, base = info["path"], info["base"] or "main"
    tip, rc = git(path, "rev-parse", "--verify", "--quiet", f"refs/remotes/origin/{base}^{{commit}}")
    if rc != 0 or not tip:
        return None
    local, rc = git(path, "rev-parse", "--verify", "--quiet", f"refs/heads/{plan['topic']}")
    if rc == 0 and local and not is_ancestor(path, local, tip):
        return None
    remote, rc = git(path, "rev-parse", "--verify", "--quiet", f"refs/remotes/origin/{plan['topic']}^{{commit}}")
    if rc == 0 and remote and not is_ancestor(path, remote, tip):
        return None  # the pushed topic has commits origin/<base> lacks (local branch deleted): not merged
    tasks = [t for t in plan.get("tasks", []) if t.get("repo") == key]
    if not tasks:
        return None
    for t in tasks:
        rv, _ = verdict_of(plan, reg, t["id"], "review")
        if not rv or rv.get("state") != "PASS" or not is_ancestor(path, rv["sha"], tip):
            return None
    return f"{key}: {plan['topic']} already merged into origin/{base} ({tip[:10]}): done"


def gate(plan, reg, allow_same_model=False, run_checks=True):
    coverage_cache = {}
    pipe = settings(reg)
    v = validate(plan, reg)
    blockers, notes, commands, unverified = list(v["errors"]), [], [], []
    notes.extend("model scope widened by the plan: " + model_policy.widening_text(entry)
                 for entry in valid_widenings(plan, reg))
    repos = sorted({t["repo"] for t in plan.get("tasks", []) if t.get("repo")})
    heads, merged = {}, set()
    for key in repos:
        info = repo_info(plan, reg, key)
        if not info["path"] or not os.path.isdir(info["path"]):
            blockers.append(f"{key}: checkout {info['path']} missing")
            continue
        done = merged_into_base_note(plan, reg, key, info)
        if done:  # already on origin/<base>: no worktree, checks, base diff or QA left to grade for this repo
            notes.append(done)
            merged.add(key)
            continue
        head, rc = git(info["path"], "rev-parse", "--verify", "--quiet", f"refs/heads/{plan['topic']}")
        if rc != 0 or not head:
            blockers.append(f"{key}: integration branch {plan['topic']} does not exist")
            continue
        heads[key] = head
        blockers.extend(run_lead_file_blockers(plan, info, key, head))
        home, extra = worktree_for(info["path"], plan["topic"])
        if not info["worktrees"]:
            mine = [t["path"] for t in extra if str(t.get("branch", "")).startswith(plan["topic"])]
            waiver = worktree_waivers(plan, reg)[0].get(key)  # the owner's recorded decision: ONE linked worktree
            for p in [p for p in mine if waiver and _canon(p) == waiver["canon"]]:
                mine.remove(p)
                notes.append(f"{key}: worktree {p} waived by {waiver['owner']} on {waiver['date']}: {waiver['reason']}")
            if mine:
                blockers.append(f"{key}: no-worktree repo has pipeline worktrees {', '.join(mine)} ({info['reason']})")
        if not home:
            blockers.append(f"{key}: {plan['topic']} is not checked out in any worktree; the integrated tree cannot be checked")
        else:
            dirty, rc = git(home, "status", "--porcelain", "--untracked-files=normal")
            if rc != 0 or dirty is None:
                blockers.append(f"{key}: `git status` failed in {home}")
            elif dirty:
                blockers.append(f"{key}: integration tree {home} has uncommitted changes")
            if not run_checks and info["registry"]:
                unverified.append(key)
            if run_checks and info["registry"]:
                paths = [p for t in plan["tasks"] if t["repo"] == key for p in t["paths"]]
                rows = []  # one run-checks call per routing domain: it refuses the paths of several domains
                for label, group in paths_by_domain(reg, info["registry"], paths):
                    r = subprocess.run([sys.executable, "-B", os.path.join(HERE, "run-checks.py"), "--repo", info["registry"],
                                        "--repo-path", home, "--status", "--json", "--paths", *group],
                                       capture_output=True, text=True, encoding="utf-8", errors="replace")
                    try:
                        rows += json.loads(r.stdout).get("checks", [])
                    except ValueError:
                        blockers.append(f"{key}: run-checks --status failed" + (f" ({label})" if label else "")
                                        + f": {(r.stderr or r.stdout).strip()[:200]}")
                        rows = None
                        break
                if rows is not None:
                    # one list entry per check and state: a check both domains reach is reported once
                    bad = list(dict.fromkeys(f"{x['check']} {x['state']}" for x in rows
                                             if x["tier"] == "fast" and x["state"] != "PASS"))
                    if bad:
                        blockers.append(f"{key}: fast checks not PASS on the integrated tree: {', '.join(bad)}")
                    open_ = list(dict.fromkeys(f"{x['check']} {x['state']}" for x in rows
                                               if x["tier"] != "fast" and x["state"] != "PASS"))
                    if open_:
                        notes.append(f"{key}: open (report them): {', '.join(open_)}")
        base = info["base_sha"] or info["base"]
        mb, rc = git(info["path"], "merge-base", base, head) if base else (None, 1)
        if rc != 0 or not mb:
            blockers.append(f"{key}: base {base} not found; cannot prove every change belongs to a task")
        else:
            changed, rc = git(info["path"], "diff", "--name-only", mb, head)
            # every plan alias of this checkout shares the integration branch: their tasks' changes are not stray
            owned = [norm_path(p).rstrip("/") for t in plan["tasks"] if same_repo(plan, reg, t["repo"], key) for p in t["paths"]]
            lead_files = run_lead_files(plan, info["path"])
            stray = [f for f in (changed or "").splitlines() if norm_path(f) not in lead_files
                     and not any(o in ("", ".") or norm_path(f) == o or norm_path(f).startswith(o + "/") for o in owned)]
            if rc == 0 and stray:  # what a merge of the default branch brought in is nobody's task work
                stray = default_merge_stray(info, key, reg, head, stray)
                stray = approval_stray(info["path"], mb, head, stray)
            if rc != 0 or stray:
                blockers.append(f"{key}: changes outside every task's owned paths: {', '.join(stray[:5]) or 'git diff failed'}")
        xs_task = next((t for t in plan["tasks"] if t.get("repo") == key and pr.xs_plan(plan, t)
                        and not xs_shared(plan, reg, t)), None)
        if xs_task and not (fstate.read_json(verdict_file(plan, f"integration:{key}", "qa")) or {}).get("sha"):
            # tier XS, one-task form: the run lead's own task QA on plan.topic is the QA of the integrated tree (in a
            # multi-task plan it is that task's task QA; the repo needs its integration QA)
            qa = read_verdict(plan, reg, xs_task["id"], "qa", blockers)
        else:
            qa = read_verdict(plan, reg, f"integration:{key}", "qa", blockers)
        if not qa:
            pass
        elif qa.get("state") != "PASS":
            blockers.append(f"{key}: QA {qa.get('state')} at {qa.get('sha', '')[:10]}")
        elif not qa_covers_head(plan, info, qa.get("sha"), head):
            blockers.append(f"{key}: QA is STALE (ran on {qa.get('sha', '')[:10]}, integration HEAD is {head[:10]})")
        elif head != qa.get("sha"):
            notes.append(f"{key}: QA at {qa['sha'][:10]} covers HEAD {head[:10]}: only run lead files changed since")
    by_id = {t.get("id"): t for t in plan.get("tasks", [])}
    chains = {}  # repo key -> the integration head's first-parent chain, oldest first

    def merged_at(key, path, c):
        """Position on the first-parent chain of the integration head of the oldest commit that contains c: containment
        is monotonic along that chain, so a binary search finds it."""
        if key not in chains:
            chains[key] = (git(path, "rev-list", "--first-parent", "--reverse", heads[key])[0] or "").splitlines()
        chain = chains[key]
        lo, hi = 0, len(chain) - 1
        while lo < hi:
            mid = (lo + hi) // 2
            if is_ancestor(path, c, chain[mid]):
                hi = mid
            else:
                lo = mid + 1
        return lo

    def on_chain(key, path, c):
        """True when c is itself a commit of the integration head's first-parent chain (an integration commit, e.g. a
        delta review's SHA at the integration HEAD): it is never a task's own merge point."""
        pos = merged_at(key, path, c)
        return bool(chains[key]) and chains[key][pos] == c
    for t in plan.get("tasks", []):
        key = t.get("repo")
        if key not in heads:
            continue
        info = repo_info(plan, reg, key)
        blockers += [f"{t['id']}: {f}" for f in subtask_failures(plan, reg, t["id"], heads[key])]
        rv = read_verdict(plan, reg, t["id"], "review", blockers)
        if not rv:
            continue
        impl = rv.get("implementer") or review_implementer(pipe, plan, t, disp=pr.recorded(plan, t["id"], None, "reviewer", rv["sha"]))[0]
        want = pr.paired(pipe, t, impl)
        if rv.get("state") != "PASS":
            blockers.append(f"{t['id']}: review {rv.get('state')} at {rv.get('sha', '')[:10]}")
            continue
        if rv.get("by") != want:
            if rv.get("by") == impl and fallback_matches(rv, want):
                notes.append(f"{t['id']}: {fallback_note(rv, want)}")
            elif rv.get("by") == impl and allow_same_model:
                notes.append(f"{t['id']}: review SAME_MODEL ({impl}) accepted by --allow-same-model")
            else:
                blockers.append(f"{t['id']}: reviewed by {rv.get('by')}, cross-model review needs {want}"
                                + (" (or --allow-same-model when it is unavailable)" if rv.get("by") == impl else ""))
                continue
        if pr.xs_plan(plan, t):
            above = xs_diff_above(plan, reg, pipe, t, info, rv["sha"])
            if above:
                blockers.append(f"{t['id']}: tier XS, but the committed diff is above XS: " + "; ".join(above)
                                + " (plan it as tier S or M)")
        sub_blockers, sub_notes = subtask_coverage(plan, reg, pipe, t, rv, impl, heads[key], allow_same_model, coverage_cache)
        blockers += sub_blockers
        notes += sub_notes
        tq, tq_stale = verdict_of(plan, reg, t["id"], "qa")
        # QA eligibility is unchanged; only a tier S lead QA (no QA session) is limited to tier S tasks
        if tq and not tq_stale and tq.get("state") == "PASS" and (tq.get("note") or "").startswith("tier XS"):
            if pr.xs_plan(plan, t):
                notes.append(f"{t['id']}: tier XS lead ran task suites")
            else:
                blockers.append(f"{t['id']}: QA recorded as tier XS lead QA, but the task is not tier XS; "
                                "an S/M/L task gets its QA from its task lead or a QA session")
        if tq and not tq_stale and tq.get("state") == "PASS" and (tq.get("note") or "").startswith("tier S"):
            if pr.small_task(plan, t):
                notes.append(f"{t['id']}: tier S lead ran task suites")
            else:
                blockers.append(f"{t['id']}: QA recorded as tier S lead QA, but the task is not tier S; "
                                "an M/L task needs a QA session (dispatch --phase qa)")
        if not info["worktrees"] and serial_count(plan, reg, key) > 1:
            tq = read_verdict(plan, reg, t["id"], "qa", blockers)  # missing: "<id>: no qa verdict"
            if tq and tq.get("state") != "PASS":
                blockers.append(f"{t['id']}: QA {tq.get('state')} at {tq['sha'][:10]}")
            elif tq:
                _, rc = git(info["path"], "merge-base", "--is-ancestor", rv["sha"], tq["sha"])
                moved = uncovered_changes(plan, reg, t, tq["sha"], heads[key], cache=coverage_cache)
                if rc != 0:
                    blockers.append(f"{t['id']}: QA ran on {tq['sha'][:10]}, which does not contain the reviewed commit {rv['sha'][:10]}")
                elif moved:
                    blockers.append(f"{t['id']}: QA is STALE - owned paths changed after {tq['sha'][:10]}")
                else:
                    kept = lead_files_note(plan, reg, t, "QA", tq["sha"], heads[key], cache=coverage_cache)
                    if kept:
                        notes.append(f"{t['id']}: {kept}")
        # a stacked task (record of a dependency D in the same repo): its PASS must contain D's review PASS, and D is
        # integrated first (git merge --no-ff D, then the task)
        # (a record whose dependency was integrated before the task branch was cut is ignored: head = the task branch
        # tip, else the reviewed SHA)
        stk = None
        if info["worktrees"] and info["path"] and not pr.xs_plan(plan, t):
            tip = git(info["path"], "rev-parse", "--verify", "--quiet", f"refs/heads/{task_branch(plan, info, t)}")[0]
            stk = stack_record_live(plan, info, t, tip or rv["sha"])
        dep = by_id.get(stk.get("dep")) if stk else None
        if dep is not None and dep.get("repo") != key:
            dep = None
        dep_pass = None
        stack_ok = False
        if dep is not None:
            # the dependency's review PASS this task contains (a later delta review of the dependency does not hide it)
            dep_pass, dep_current = dep_review_pass(plan, reg, info["path"], dep["id"], rv["sha"])
            # a delta review of the task itself (its current review sha is e.g. the integration HEAD) is also judged
            # by its earlier PASS records contained in it: one that contains a dependency PASS merged strictly earlier
            # clears both checks (only for an integrated review; any git error keeps the blockers)
            if is_ancestor(info["path"], rv["sha"], heads[key]):
                own_fp = scope_fingerprint(plan, reg, t["id"])
                cands = [rv["sha"]] + [r["sha"] for r in kept_task_reviews(plan, t["id"])
                                       if r.get("state") == "PASS" and r.get("fingerprint") == own_fp
                                       and r["sha"] != rv["sha"] and is_ancestor(info["path"], r["sha"], rv["sha"])]
                for s in cands:
                    if on_chain(key, info["path"], s):
                        continue  # an integration commit does not stand for the task's own merge point
                    d_pass, _ = dep_review_pass(plan, reg, info["path"], dep["id"], s)
                    if (d_pass and is_ancestor(info["path"], d_pass, s) and is_ancestor(info["path"], d_pass, heads[key])
                            and merged_at(key, info["path"], d_pass) < merged_at(key, info["path"], s)):
                        stack_ok = True
                        break
            if not stack_ok and (not dep_pass or not is_ancestor(info["path"], dep_pass, rv["sha"])):
                shown = dep_pass or dep_current
                blockers.append(f"{t['id']}: stacked on {dep['id']}: review {rv['sha'][:10]} lacks {dep['id']}'s review "
                                f"PASS {shown[:10] if shown else 'none'}: merge {task_branch(plan, info, dep)} into "
                                f"{task_branch(plan, info, t)}, then verify again")
        _, rc = git(info["path"], "merge-base", "--is-ancestor", rv["sha"], heads[key])
        if rc != 0:
            blockers.append(f"{t['id']}: reviewed commit {rv['sha'][:10]} is not integrated into {plan['topic']}")
            continue
        if dep is not None and not stack_ok and (
                not dep_pass or not is_ancestor(info["path"], dep_pass, heads[key])
                or on_chain(key, info["path"], rv["sha"])
                or merged_at(key, info["path"], dep_pass) >= merged_at(key, info["path"], rv["sha"])):
            blockers.append(f"{t['id']}: integrated before its dependency {dep['id']}: integrate {dep['id']} first "
                            f"(git merge --no-ff {task_branch(plan, info, dep)}), then {t['id']}")
        changed = uncovered_changes(plan, reg, t, rv["sha"], heads[key], cache=coverage_cache)
        if changed:
            details, _ = stale_review_details(plan, reg, t, rv["sha"], heads[key], changed[:5])
            blockers.append(f"{t['id']}: review is STALE - owned paths changed after {rv['sha'][:10]}: "
                            + details)
        else:
            kept = lead_files_note(plan, reg, t, "review", rv["sha"], heads[key], cache=coverage_cache)
            if kept:
                notes.append(f"{t['id']}: {kept}")
    if unverified and not blockers:
        notes.append("fast checks were not graded (--no-run-checks) for " + ", ".join(unverified) + ": no delivery")
    ready = not blockers and not unverified
    if ready and plan.get("deliver") == "pr":
        for key in repos:
            if key in merged:
                continue
            info = repo_info(plan, reg, key)
            commands.append(orca_cmd.quote(["git", "-C", info["path"], "push", "-u", "origin", plan["topic"]]))
            commands.append(orca_cmd.quote(["gh", "pr", "create", "--base", info["base"] or "main", "--head", plan["topic"],
                                            "--title", plan["title"], "--body-file", "<final report.md>"])
                            + f"   # run in {info['path']}")
            commands.append("gh pr checks <pr> --watch   # CI green before merge; while CI runs, start the next task")
    state = "READY_FOR_PR" if ready else ("UNVERIFIED" if not blockers else "NOT_READY")
    return {"state": state, "deliver": plan.get("deliver", "none"),
            "blockers": blockers, "notes": notes, "heads": heads, "commands": commands}


def cmd_gate(a, reg):
    plan = read_plan(a.plan, reg)
    plan["_path"] = a.plan
    out = gate(plan, reg, a.allow_same_model, not a.no_run_checks)
    if a.json:
        print(json.dumps(out, indent=2))
    else:
        print(f"Gate: {out['state']}  (deliver: {out['deliver']})")
        for b in out["blockers"]:
            print("  BLOCKER " + b)
        for n in out["notes"]:
            print("  NOTE    " + n)
        if out["commands"]:
            print("Delivery (only with the user's `deliver: pr` authorization in this task; merging stays with the user):")
            for c in out["commands"]:
                print("  " + c)
        elif out["state"] == "READY_FOR_PR" and out["deliver"] != "pr":
            print("deliver is not `pr`: stop here and report; push and PR only when the user asks.")
    return 0 if out["state"] == "READY_FOR_PR" else 1


# Orca worker accounting (`orca orchestration worker-list --json`): a worker whose dispatch settled still owns its
# terminal until it is released; terminal state `released` is done, any other state of a settled worker is a finding.
SETTLED_STATES = {"succeeded", "failed", "completed", "cancelled", "canceled", "stopped", "superseded", "abandoned",
                  "timed_out", "expired", "exited", "crashed"}


def orca_runs(plan, extra=None):
    """The task leads' Orca Run ids: each task's `orca_run` plus --orca-run, in order, without duplicates."""
    runs = [t.get("orca_run") for t in plan.get("tasks", []) if isinstance(t, dict)] + list(extra or [])
    return list(dict.fromkeys(r for r in map(run_id, runs) if r))


def orca_workers(run):
    """(workers, why, concise) from worker-list, falling back to concise rows if --full is unknown.
    --full: the concise row has only state/liveness/terminal/terminalState; the full row adds the resource (release
    state, ownership, release time), the projection and workerState/dispatchStatus."""
    exe = shutil.which("orca")
    if not exe:
        return None, "orca is not on PATH", False
    workers, cursor, concise, pages = [], None, False, 0
    while pages < 50:
        argv = [exe, "orchestration", "worker-list", "--run", run, "--limit", "100"]
        if not concise:
            argv.append("--full")
        argv.append("--json")
        if cursor:
            argv += ["--cursor", cursor]
        try:
            r = subprocess.run(argv, capture_output=True, text=True, timeout=60, encoding="utf-8", errors="replace",
                               stdin=subprocess.DEVNULL)
        except (OSError, subprocess.SubprocessError) as e:
            return None, f"orca worker-list failed: {e}", concise
        try:
            doc = json.loads(r.stdout or "")
        except ValueError:
            doc = None
        if r.returncode != 0 or not isinstance(doc, dict) or doc.get("ok") is False or not isinstance(doc.get("result"), dict):
            error = " ".join(((r.stderr or "") + " " + (r.stdout or "")).split())
            if not concise and re.search(r"unknown\s+(?:option|flag).*?--full\b", error, re.I):
                concise = True
                continue  # retry the same cursor in concise form, including later pages
            why = error[:200]
            return None, f"orca worker-list exited {r.returncode}" + (f": {why}" if why else ""), concise
        res = doc["result"]
        pages += 1
        workers += [w for w in res.get("workers") or [] if isinstance(w, dict)]
        page = res.get("page") if isinstance(res.get("page"), dict) else {}
        cursor = page.get("nextCursor") if page.get("hasMore") else None
        if not cursor:
            return workers, None, concise
    return workers, None, concise


def worker_settled(w):
    """The worker's dispatch settled. Full rows: projection.stage.detail, workerState, dispatchStatus; a concise row
    (no --full) carries only `state`."""
    stage = ((w.get("projection") or {}).get("stage") or {}) if isinstance(w.get("projection"), dict) else {}
    return (stage.get("detail") == "settled" or str(w.get("workerState", "")).lower() in SETTLED_STATES
            or str(w.get("dispatchStatus", "")).lower() in SETTLED_STATES
            or str(w.get("state", "")).lower() in SETTLED_STATES)


def worker_released(w):
    """The worker's terminal was released: the concise terminalState, the full resource (releaseState or ownershipState
    `released`, a releaseCompletedAt), or the projection's resource state."""
    res = w.get("resource") if isinstance(w.get("resource"), dict) else {}
    proj = (w.get("projection") or {}).get("resource") if isinstance(w.get("projection"), dict) else None
    return (w.get("terminalState") == "released" or res.get("releaseState") == "released"
            or res.get("ownershipState") == "released" or bool(res.get("releaseCompletedAt"))
            or (isinstance(proj, dict) and proj.get("state") == "released"))


def worker_no_terminal(w):
    """The worker owns no terminal: the full row's projection.resource.state is `absent` (reason not_materialized, or a
    failed terminal_create; resource, terminalState and the terminal handle are null). There is nothing to release."""
    proj = (w.get("projection") or {}).get("resource") if isinstance(w.get("projection"), dict) else None
    return isinstance(proj, dict) and proj.get("state") == "absent"


def orca_sessions(runs, rows=None):
    """Per Run: settled workers that are not released, with the release command; NOT_AVAILABLE when orca cannot say.
    Read-only: worker-list only; a running worker is no finding, and an orca failure is never a failure here. `rows`
    (a dict), when given, receives each listed Run's worker rows ({run: [row]}) so a caller needs no second call."""
    out = []
    for run in runs:
        workers, why, concise = orca_workers(run)
        if rows is not None and workers is not None:
            rows[run] = workers
        if workers is None:
            out.append({"run": run, "state": "NOT_AVAILABLE", "reason": why, "unreleased": [], "released": 0, "running": 0})
            continue
        unreleased, released, running = [], 0, 0
        missing_release = missing_state = 0
        for w in workers:
            if concise:
                missing_release += not bool(w.get("terminalState"))
                # a row released through terminalState is released whatever its state: no settledness to check
                missing_state += not w.get("state") and w.get("terminalState") != "released"
                if not w.get("terminalState") or (w.get("terminalState") != "released" and not w.get("state")):
                    continue
            res = w.get("resource") if isinstance(w.get("resource"), dict) else {}
            term = w.get("terminalState") or res.get("releaseState") or "unknown"
            if (w.get("terminalState") == "released" if concise else worker_released(w)):
                released += 1
            elif not (str(w.get("state", "")).lower() in SETTLED_STATES if concise else worker_settled(w)):
                running += 1
            elif not concise and worker_no_terminal(w):
                continue    # settled without ever owning a terminal (terminal_create failed or never materialized): nothing to release
            else:
                did = str(w.get("dispatchId") or "?")
                note = res.get("retainedReason") or (f"release requested at {res['releaseRequestedAt']}"
                                                     if res.get("releaseRequestedAt") else None)
                unreleased.append({"dispatch": did, "worker": w.get("workerState") or w.get("state"), "terminal": term, "note": note,
                                   "command": orca_cmd.quote(["orca", "orchestration", "worker-release", "--dispatch", did])})
        out.append({"run": run, "state": "UNRELEASED" if unreleased else "OK", "reason": None, "unreleased": unreleased,
                    "released": released, "running": running, "concise": concise,
                    "missing_release": missing_release, "missing_state": missing_state})
    return out


def session_lines(sessions):
    """Text lines for cleanup and status: one per Run, one per unreleased worker."""
    lines = []
    for s in sessions:
        if s["state"] == "NOT_AVAILABLE":
            lines.append(f"NOT_AVAILABLE  run {s['run']}: {s['reason']} (worker release not checked)")
            continue
        note = ""
        if s.get("concise"):
            checks = []
            if s["missing_release"]:
                checks.append(f"{s['missing_release']} worker(s) without terminalState, release not checked")
            if s["missing_state"]:
                checks.append(f"{s['missing_state']} worker(s) without state, settledness not checked")
            note = " (concise rows (orca has no --full)" + (": " + "; ".join(checks) if checks else "") + ")"
        lines.append(f"{s['state']}  run {s['run']}: {len(s['unreleased'])} settled worker(s) not released, "
                     f"{s['released']} released, {s['running']} running{note}")
        for u in s["unreleased"]:
            lines.append(f"  UNRELEASED {u['dispatch']} ({u['worker']}, terminal {u['terminal']}"
                         + (f", {u['note']}" if u["note"] else "") + f"): {u['command']}")
    return lines


def orca_worktree_paths():
    """Normalised paths of every record in the read-only `orca worktree list --json`; None when orca cannot say
    (not on PATH, failing: no opinion, never an error)."""
    exe = shutil.which("orca")
    if not exe:
        return None
    try:
        r = subprocess.run([exe, "worktree", "list", "--limit", "10000", "--json"], capture_output=True, text=True,
                           timeout=60, encoding="utf-8", errors="replace", stdin=subprocess.DEVNULL)
        rows = json.loads(r.stdout or "")["result"]["worktrees"] if r.returncode == 0 else None
    except (OSError, subprocess.SubprocessError, ValueError, KeyError, TypeError):
        return None
    if not isinstance(rows, list):
        return None
    return {norm_wt(w["path"]) for w in rows if isinstance(w, dict) and w.get("path")}


def orca_wait_command(reg, path, gone=False):
    """The printed `<pipeline> orca-wait [--gone] --worktree <path>` command (pipeline_argv keeps `--registry none`)."""
    return orca_cmd.quote(pipeline_argv(reg) + ["orca-wait"] + (["--gone"] if gone else []) + ["--worktree", path])


def cmd_orca_wait(a, reg):
    """Poll the read-only `orca worktree list --json` until the worktree is listed (--gone: no longer listed). Exit 0
    once it holds, 1 after the timeout or when orca is not on PATH or the list fails; nothing is written."""
    if a.timeout < 0 or a.interval < 0:
        die("--timeout and --interval must be 0 or more seconds")
    path = a.worktree[len("path:"):] if a.worktree.startswith("path:") else a.worktree
    want = norm_wt(path)
    deadline = time.monotonic() + a.timeout
    while True:
        paths = orca_worktree_paths()
        if paths is None:
            why = ("orca is not on PATH" if not shutil.which("orca")
                   else "`orca worktree list --json` failed or printed no worktree list")
            print(f"factory-pipeline: orca-wait: {why}: cannot tell whether Orca lists {path}; run the next command by "
                  "hand once `orca worktree list` " + ("no longer shows" if a.gone else "shows") + " the path",
                  file=sys.stderr)
            return 1
        if (want in paths) != a.gone:
            print(f"orca-wait: {path} is " + ("no longer listed" if a.gone else "listed") + " by Orca")
            print("Context: " + context_line(reg))
            return 0
        if time.monotonic() >= deadline:
            if a.gone:
                print(f"factory-pipeline: orca-wait: Orca still lists {path} after {a.timeout:g} s: its branch is still "
                      "in use by the worktree (`git branch -d` would fail with 'used by worktree'); retry this command, "
                      "or delete the branch by hand once `orca worktree list` no longer shows the path", file=sys.stderr)
            else:
                print(f"factory-pipeline: orca-wait: Orca does not list {path} after {a.timeout:g} s: the worktree stays "
                      "hidden in Orca (an `orca worktree set` now changes nothing); retry this command, or run "
                      "`orca worktree set` by hand once `orca worktree list` shows the path", file=sys.stderr)
            print("Context: " + context_line(reg))
            return 1
        time.sleep(min(a.interval, max(0.0, deadline - time.monotonic())))


def orca_worktree_ids():
    """{normalised path: Orca worktree id} from the read-only `orca worktree list --json`; None when orca cannot say
    (not on PATH, failing: no opinion, never an error)."""
    exe = shutil.which("orca")
    if not exe:
        return None
    try:
        r = subprocess.run([exe, "worktree", "list", "--limit", "10000", "--json"], capture_output=True, text=True,
                           timeout=60, encoding="utf-8", errors="replace", stdin=subprocess.DEVNULL)
        rows = json.loads(r.stdout or "")["result"]["worktrees"] if r.returncode == 0 else None
    except (OSError, subprocess.SubprocessError, ValueError, KeyError, TypeError):
        return None
    if not isinstance(rows, list):
        return None
    return {norm_wt(w["path"]): str(w["id"]) for w in rows if isinstance(w, dict) and w.get("path") and w.get("id")}


def orca_terminals(path):
    """(handle, title) of the live Orca terminals bound to the worktree at `path` (read-only `orca terminal list`);
    [] when orca cannot say (no opinion)."""
    exe = shutil.which("orca")
    if not exe:
        return []
    try:
        r = subprocess.run([exe, "terminal", "list", "--worktree", f"path:{path}", "--limit", "100", "--json"],
                           capture_output=True, text=True, timeout=60, encoding="utf-8", errors="replace",
                           stdin=subprocess.DEVNULL)
        rows = json.loads(r.stdout or "")["result"]["terminals"] if r.returncode == 0 else []
    except (OSError, subprocess.SubprocessError, ValueError, KeyError, TypeError):
        return []
    if not isinstance(rows, list):
        return []
    return [(str(t.get("handle") or "?"), str(t.get("title") or "")) for t in rows if isinstance(t, dict)]


# Processes and test slots: read-only. The run names what it sees (PID, command, start) and the user decides; nothing
# here stops a process or prints a command that would.
PS_LIST = ("Get-CimInstance Win32_Process | ForEach-Object { [pscustomobject]@{ pid = [int]$_.ProcessId; "
           "ppid = [int]$_.ParentProcessId; name = $_.Name; command = $_.CommandLine; "
           "started = $(if ($_.CreationDate) { $_.CreationDate.ToString('s') } else { '' }) } } | ConvertTo-Json -Compress")
PS_LINE = re.compile(r"^\s*(\d+)\s+(\d+)\s+(\w{3} \w{3}\s+\d+ [\d:]{8} \d{4})\s+(.*)$")


def process_table():
    """[{pid, ppid, name, command, started}] of the machine's processes, or None when it cannot be read (no opinion).
    RPG_FACTORY_PROCESS_TABLE=<json file> replaces the probe (tests): a list of such rows; `none` = cannot be read.
    Windows: PowerShell Get-CimInstance Win32_Process (20 s timeout); elsewhere `ps`."""
    fixture = os.environ.get("RPG_FACTORY_PROCESS_TABLE")
    if fixture:
        doc = fstate.read_json(fixture) if fixture != "none" else None
        return [r for r in doc if isinstance(r, dict)] if isinstance(doc, list) else None
    try:
        if os.name == "nt":
            exe = shutil.which("powershell") or shutil.which("pwsh")
            if not exe:
                return None
            r = subprocess.run([exe, "-NoProfile", "-NonInteractive", "-Command", PS_LIST], capture_output=True,
                               text=True, timeout=20, encoding="utf-8", errors="replace", stdin=subprocess.DEVNULL)
            doc = json.loads(r.stdout or "") if r.returncode == 0 else None
            rows = [doc] if isinstance(doc, dict) else doc
            return [{"pid": d.get("pid"), "ppid": d.get("ppid"), "name": d.get("name") or "",
                     "command": d.get("command") or "", "started": d.get("started") or ""}
                    for d in rows if isinstance(d, dict)] if isinstance(rows, list) else None
        r = subprocess.run(["ps", "-eo", "pid=,ppid=,lstart=,args="], capture_output=True, text=True, timeout=20,
                           encoding="utf-8", errors="replace", stdin=subprocess.DEVNULL)
        if r.returncode != 0:
            return None
        out = []
        for line in r.stdout.splitlines():
            m = PS_LINE.match(line)
            if m:
                cmd = m.group(4)
                out.append({"pid": int(m.group(1)), "ppid": int(m.group(2)),
                            "name": cmd.split(" ", 1)[0].rsplit("/", 1)[-1], "command": cmd, "started": m.group(3)})
        return out
    except (OSError, subprocess.SubprocessError, ValueError, TypeError, AttributeError):
        return None


def _canon(p):
    """A path in one spelling for matching: forward slashes, case-folded, and an MSYS (/c/x) or WSL (/mnt/c/x) drive
    path as c:/x (a run-all lock records the checkout as its shell sees it)."""
    p = str(p or "").replace("\\", "/").rstrip("/")
    m = re.match(r"^(?:/mnt)?/([A-Za-z])(/.*)?$", p)
    if m:
        p = f"{m.group(1)}:{m.group(2) or ''}"
    return p.casefold()


def plan_checkouts(plan, reg):
    """The checkouts of the plan's worktrees (task worktrees and the integration checkout: branch <topic> or <topic>-*;
    their Orca children, as `children_of` and `status` find them: a branch or directory `<task branch>--*` with any
    Orca prefix, or a plan-owned child by Orca's lineage in any directory), plus the main checkout of a no-worktree repo.
    {canonical path: path}. Read-only; Orca's lineage is read (once) only when a worktree is not named by the rule."""
    out, topic = {}, plan["topic"]
    tasks = [t for t in plan.get("tasks", []) if isinstance(t, dict) and t.get("repo")]
    lineage = None
    for key in sorted({t["repo"] for t in tasks}):
        info = repo_info(plan, reg, key)
        if not info["path"] or not os.path.isdir(info["path"]):
            continue
        if not info["worktrees"]:
            out[_canon(info["path"])] = info["path"]
        trees = worktree_records(info["path"])
        rest = []
        for wt in trees:
            br = str(wt.get("branch", ""))
            if br == topic or br.startswith(topic + "-"):
                out[_canon(wt["path"])] = wt["path"]
            elif trees and wt is not trees[0]:  # the repo's main checkout is no child
                rest.append(wt)
        if not info["worktrees"] or not rest:
            continue
        lineage = lineage or Lineage([topic] + [task_branch(plan, info, t) for t in tasks if t["repo"] == key], topic)
        for parent in [topic] + [task_branch(plan, info, t) for t in tasks if t["repo"] == key]:
            home = next((t["path"] for t in trees if t.get("branch") == parent), None)
            for wt in rest:
                if norm_wt(wt.get("path")) != norm_wt(home) and is_child(wt, parent, home, lineage):
                    out[_canon(wt["path"])] = wt["path"]
    return out


def read_slots():
    """[{slot, pid, winpid, checkout, started, progress}] of the held test slots `tests/run-all.sh` publishes under
    <persistent state>/locks/run-all-slots/<n>/{pid,checkout,started,winpid,progress}; [] when none. `progress` is
    parse_slot_progress of the slot's progress file (None without a usable one)."""
    root = os.path.join(fstate.persistent(), "locks", "run-all-slots")
    try:
        names = sorted(os.listdir(root), key=lambda n: (not n.isdigit(), int(n) if n.isdigit() else 0, n))
    except OSError:
        return []

    def get(d, f):
        try:
            with open(os.path.join(d, f), encoding="utf-8", errors="replace") as fh:
                return fh.read().strip()
        except OSError:
            return ""
    out = []
    for n in names:
        d = os.path.join(root, n)
        if os.path.isdir(d) and get(d, "pid"):
            out.append({"slot": n, "pid": get(d, "pid"), "winpid": get(d, "winpid"), "checkout": get(d, "checkout"),
                        "started": get(d, "started"), "progress": parse_slot_progress(get(d, "progress"))})
    return out


def parse_slot_progress(text):
    """The `progress` file of a test slot (one key=value per line: updated, check, result, passed, failed) as {check,
    result, passed, failed, updated, age_seconds}; None when the text is empty or has no check. A partial or malformed
    file never raises: a missing field is "" (counts None), an unparsable `updated` gives age_seconds None."""
    fields = {}
    for line in (text or "").splitlines():
        key, sep, value = line.partition("=")
        if sep:
            fields[key.strip()] = value.strip()
    if not fields.get("check"):
        return None

    def count(key):
        try:
            return int(fields.get(key, ""))
        except ValueError:
            return None
    updated = fields.get("updated", "")
    try:
        age = max(0, int((datetime.now(timezone.utc) - datetime.strptime(updated, "%Y-%m-%dT%H:%M:%SZ").replace(
            tzinfo=timezone.utc)).total_seconds()))
    except ValueError:
        age = None
    return {"check": fields["check"], "result": fields.get("result", ""), "passed": count("passed"),
            "failed": count("failed"), "updated": updated, "age_seconds": age}


def _age_text(seconds):
    if seconds is None:
        return "an unknown time"
    if seconds < 120:
        return f"{seconds}s"
    if seconds < 7200:
        return f"{seconds // 60}m"
    return f"{seconds // 3600}h"


def slot_holders(plan, reg):
    """Test slots held by a run in one of the plan's checkouts: {slot, pid, winpid, checkout, started, alive} with alive True,
    False or None (cannot say). On Windows the slot's shell PID is an MSYS PID: the liveness check uses its winpid and
    is None without one. Read-only, never stops anything."""
    mine = plan_checkouts(plan, reg)
    held = [h for h in read_slots() if any(_canon(h["checkout"]) == c or _canon(h["checkout"]).startswith(c + "/")
                                           for c in mine)]
    if not held:
        return []
    table = process_table()
    for h in held:
        pid = h["winpid"] or (h["pid"] if os.name != "nt" else "")
        h["alive"] = None if table is None or not pid.isdigit() else any(str(r.get("pid")) == pid for r in table)
    return held


def slot_progress_text(progress):
    """What the slot's run last reported, with the age of that report: a live run keeps updating it, an orphan does not."""
    if not progress:
        return ", no progress yet"
    counts = ", ".join(f"{progress[k]} {k}" for k in ("passed", "failed") if progress[k] is not None)
    return (f", last check {progress['check']} {progress['result'] or '?'}" + (f" ({counts})" if counts else "")
            + f" updated {_age_text(progress['age_seconds'])} ago")


def slot_lines(holders):
    return [f"slot {h['slot']} held by PID {h['pid']}"
            + (f" (Windows PID {h['winpid']})" if h["winpid"] and h["winpid"] != h["pid"] else "")
            + f" in {h['checkout']} since {h['started'] or '?'}"
            + {True: " (alive)", False: " (not running)", None: " (liveness unknown)"}[h["alive"]]
            + slot_progress_text(h.get("progress"))
            + ": the user decides, the run never stops it" for h in holders]


def _utc_time(value):
    """A timestamp as an aware UTC datetime, or None: an ISO form with `T` or a space, with or without `Z`, an offset or
    fractional seconds (a naive one is UTC, as Orca's releaseCompletedAt `2026-11-26 06:07:45` is), or epoch ms."""
    if value is None or isinstance(value, bool):
        return None
    text = str(value).strip()
    if re.fullmatch(r"\d{12,14}", text):  # epoch milliseconds (Orca's observedAt form)
        try:
            return datetime.fromtimestamp(int(text) / 1000, timezone.utc)
        except (OverflowError, OSError, ValueError):
            return None
    text = text.replace(" ", "T", 1)
    if text[-1:] in ("Z", "z"):
        text = text[:-1] + "+00:00"
    try:
        when = datetime.fromisoformat(text)
    except ValueError:
        return None
    return when.replace(tzinfo=timezone.utc) if when.tzinfo is None else when.astimezone(timezone.utc)


def _worker_checkout(w):
    """The checkout an Orca worker ran in: the path part (after `::`) of resource.worktreeId or projection.workspace.id."""
    res = w.get("resource") if isinstance(w.get("resource"), dict) else {}
    proj = w.get("projection") if isinstance(w.get("projection"), dict) else {}
    ws = proj.get("workspace") if isinstance(proj.get("workspace"), dict) else {}
    wid = str(res.get("worktreeId") or ws.get("id") or "")
    return wid.partition("::")[2] if "::" in wid else wid


def slot_stop_command(h):
    """The command that stops only this slot's holder: `taskkill //PID <winpid> //T //F` (Windows Git Bash) when the slot
    has a Windows PID, else `kill <pid>`; None without a usable PID. Printed for the user, never run."""
    if str(h.get("winpid") or "").isdigit():
        return orca_cmd.quote(["taskkill", "//PID", h["winpid"], "//T", "//F"])
    if str(h.get("pid") or "").isdigit():
        return orca_cmd.quote(["kill", h["pid"]])
    return None


def verify_reports(plan, task_id):
    """[(at, text)] of the records that say a task's verify session reported: the current `qa` verdict of the task or of
    one of its subtasks (<task>@<id>__qa.json), and such a `review` verdict that is FAIL; `at` is the record's
    timestamp (an aware datetime). Read-only."""
    files = [verdict_file(plan, task_id, "qa"), verdict_file(plan, task_id, "review")]
    prefix = safe_name(task_id) + SUB_SEP
    try:
        files += sorted(os.path.join(verdict_dir(plan), n) for n in os.listdir(verdict_dir(plan))
                        if n.startswith(prefix) and n.endswith(("__qa.json", "__review.json")))
    except OSError:
        pass
    out = []
    for f in files:
        rec = fstate.read_json(f)
        if not isinstance(rec, dict) or rec.get("task") != task_id or rec.get("phase") not in ("qa", "review"):
            continue
        if rec["phase"] == "review" and rec.get("state") != "FAIL":
            continue
        at = _utc_time(rec.get("timestamp"))
        if at:
            sub = f" (subtask {rec['subtask']})" if rec.get("subtask") else ""
            out.append((at, f"verify reported {rec['phase']} {rec.get('state')}{sub} at "
                            f"{str(rec.get('sha') or '?')[:10]} ({rec.get('timestamp')})"))
    return out


def orca_task_titles(runs):
    """{run: {Orca task id: title}} from one read-only `orca orchestration task-list --run <run> --json` per Run
    (result.tasks[]: id, status, title). A Run whose call fails or lists no tasks is left out: the titles of its workers'
    tasks are unknown (no opinion). Never raises."""
    out = {}
    for run in runs:
        res, _ = orca_json(["orca", "orchestration", "task-list", "--run", run, "--json"])
        tasks = res.get("tasks") if isinstance(res, dict) else None
        if isinstance(tasks, list):
            out[run] = {str(t["id"]): str(t.get("title") or "") for t in tasks if isinstance(t, dict) and t.get("id")}
    return out


def _worker_task_id(w):
    """The Orca task id of a worker-list row: taskId, else projection.taskId; '' when neither is set."""
    proj = w.get("projection") if isinstance(w.get("projection"), dict) else {}
    return str(w.get("taskId") or proj.get("taskId") or "")


def _verify_title(title, plan_id, task_id):
    """Whether an Orca task title is the one dispatch gives a verify worker of this task: `verify <plan>/<task>`, with
    an optional `/<subtask>`."""
    head = f"verify {plan_id}/{task_id}"
    return isinstance(title, str) and (title == head or title.startswith(head + "/"))


def verify_slot_leftovers(plan, rows, slots, run_rows, extra_runs=None, titles=None):
    """Held test slots a verify dispatch left behind. A slot whose holder is alive (True) or cannot be checked (None) in a
    task worktree of the plan (the task branch's worktree or one of its children, as the status rows name them; tier XS
    has none) is left by verify when, at or after the slot's `started`, that task's verify reported (verify_reports) or
    a verify worker of an Orca Run of the task (its orca_run, or extra_runs) running in that checkout had its terminal
    released (releaseCompletedAt, else releaseRequestedAt of a released row; one without a time flags nothing). A
    verify worker is one whose Orca task title (`titles`: orca_task_titles, {run: {task id: title}}) is the dispatch
    title `verify <plan>/<task>[/<subtask>]`; an implement or fix worker, or one whose title is unknown (no task-list
    row, the call failed), flags nothing through that leg (no opinion). `run_rows` are the worker rows orca_sessions
    already listed: no orca call here. A slot without a parsable start or a usable PID is never flagged.
    [{slot, task, reason, at, stop}] (slot: the slot_holders entry). Read-only: never stops anything."""
    titles = titles or {}
    out = []
    for h in slots:
        start, stop = _utc_time(h.get("started")), slot_stop_command(h)
        if h.get("alive") is False or not start or not stop:
            continue
        where = _canon(h.get("checkout"))
        for t in plan.get("tasks", []):
            row = rows.get(t.get("id")) if isinstance(t, dict) else None
            if not row or pr.xs_plan(plan, t):
                continue
            homes = [_canon(p) for p in [row.get("worktree")] + [c.get("path") for c in row.get("children") or []] if p]
            if not any(where == p or where.startswith(p + "/") for p in homes):
                continue
            events = [e for e in verify_reports(plan, t["id"]) if e[0] >= start]
            for run in dict.fromkeys(r for r in map(run_id, [t.get("orca_run")] + list(extra_runs or [])) if r):
                for w in run_rows.get(run) or []:
                    res = w.get("resource") if isinstance(w.get("resource"), dict) else {}
                    at = _utc_time(res.get("releaseCompletedAt") or res.get("releaseRequestedAt"))
                    path = _canon(_worker_checkout(w))
                    if not _verify_title((titles.get(run) or {}).get(_worker_task_id(w)), plan.get("id"), t["id"]):
                        continue  # not a verify dispatch, or its title is unknown: no opinion
                    if worker_released(w) and at and at >= start and path and (where == path or where.startswith(path + "/")):
                        events.append((at, f"its Orca worker {w.get('dispatchId') or '?'} was released "
                                           f"({res.get('releaseCompletedAt') or res.get('releaseRequestedAt')})"))
            if events:
                at, reason = min(events, key=lambda e: e[0])
                out.append({"slot": h, "task": t["id"], "reason": reason,
                            "at": at.strftime("%Y-%m-%dT%H:%M:%SZ"), "stop": stop})
            break  # a checkout belongs to one task
    return out


def left_slot_lines(left):
    """The `Slots: LEFT BY VERIFY ...` text of verify_slot_leftovers, with the stop command for that PID only."""
    return [f"LEFT BY VERIFY slot {e['slot']['slot']} held by PID {e['slot']['pid']}"
            + (f" (Windows PID {e['slot']['winpid']})" if e["slot"]["winpid"] and e["slot"]["winpid"] != e["slot"]["pid"]
               else "")
            + f" in {e['slot']['checkout']} since {e['slot']['started']}"
            + {True: " (alive)", None: " (liveness unknown)"}.get(e["slot"]["alive"], "")
            + f": task {e['task']}: {e['reason']} after the run started; stop that PID only: {e['stop']}"
            + " (status never runs it)" for e in left]


def _names_dir(cmd, form):
    """`form` (a canonical directory spelling) occurs in `cmd` followed by a path boundary, so x-gw does not name x-gw2."""
    text = cmd.replace("\\", "/").casefold()
    at = text.find(form)
    while at >= 0:
        end = at + len(form)
        if end >= len(text) or not (text[end].isalnum() or text[end] in "-_.+@~"):
            return True
        at = text.find(form, at + 1)
    return False


def busy_processes(directory):
    """Processes that may keep `directory` busy: their command line mentions it, and an orphaned `wsl.exe ... sleep
    infinity` (its parent process is gone). [{pid, name, command, started, why}]; [] when none or when the process
    table cannot be read (no opinion). Never stops anything."""
    table = process_table()
    if not table:
        return []
    want, pids, found = _canon(directory), {str(r.get("pid")) for r in table}, []
    forms = {want} | ({f"/mnt/{want[0]}{want[2:]}", f"/{want[0]}{want[2:]}"} if want[1:3] == ":/" else set())
    for r in table:
        cmd = str(r.get("command") or "")
        if str(r.get("pid")) == str(os.getpid()):
            continue
        if want and any(_names_dir(cmd, f) for f in forms):
            why = "its command line names the directory"
        elif (str(r.get("name") or "").casefold().startswith("wsl") and "sleep infinity" in cmd.casefold()
              and str(r.get("ppid")) not in pids):
            why = "orphaned wsl.exe sleep infinity (its parent process is gone)"
        else:
            continue
        found.append({"pid": r.get("pid"), "name": r.get("name") or "", "command": cmd[:300],
                      "started": r.get("started") or "", "why": why})
    return found


def busy_lines(directory, procs):
    return [f"process {p['pid']} ({p['name'] or '?'}) started {p['started'] or '?'}: {p['command'] or '?'} - {p['why']}; "
            f"it may keep {directory} busy: the user decides, the run never stops it" for p in procs]


BEFORE_REMOVAL = ("before a task worktree is removed no session may still use it: the task lead confirms that each "
                  "released worker's CLI exited (a released Codex worker: its codex process is gone); a process the "
                  "run did not start is named to the user (PID, command) and left to the user's decision, never "
                  "stopped by the run")
BUSY_NOTE = ("if `orca worktree rm` reports the directory busy (Windows: 'being used by another process'), a process "
             "holds it: name its PID and command to the user and leave the decision to them (cleanup lists the "
             "candidates it sees as BUSY? lines: PID, command, start time)")


def cleanup(plan, reg, orca_run=None, after_merge=False, fetch=False):
    """Worktrees and task branches the run left (the plan's own: Lineage.owns, as in status; never every <topic>-*),
    with the commands that remove them, and settled
    Orca workers of the task leads' Runs that are not released. `stacked`: the stacked siblings (stack_groups) with
    their merge order, information only (no effect on state, left, commands or kept). A stacked dependent's worktree
    is a sibling task worktree, never "child of <dependency>": is_child and Lineage skip the plan's own task branches.
    With `after_merge` the plan's branches are compared with origin/<base> (the repo's base, `main` when unset).
    `fetch` (only `cmd_cleanup --after-merge`; the board stays free of network commands) first runs one
    `git fetch --quiet origin <base>` per repo; a failed fetch is a kept note, never fatal."""
    left, commands, kept, leftovers, users = [], [], [], [], []
    orca_paths = []  # the Orca records, read once and only when a task worktree path is no git worktree any more
    for key in sorted({t["repo"] for t in plan.get("tasks", []) if t.get("repo")}):
        # paths this repo removes through `orca worktree rm`, which deletes asynchronously: their branches are deleted
        # only after an orca-wait --gone per path (printed once, before the repo's first `git branch -d`)
        orca_removed = []
        info = repo_info(plan, reg, key)
        if not info["path"] or not os.path.isdir(info["path"]):
            left.append(info["path"] or key)
            kept.append(f"{key}: repo path {info['path']} is missing - point repos.{key}.path at the main checkout")
            continue
        topic = plan["topic"]
        integrated = git(info["path"], "rev-parse", "--verify", "--quiet", f"refs/heads/{topic}")[0]
        remote_topic = git(info["path"], "rev-parse", "--verify", "--quiet", f"refs/remotes/origin/{topic}")[0]
        base_name = info["base"] or "main"
        if after_merge and fetch:
            _, frc = git(info["path"], "fetch", "--quiet", "origin", base_name)
            if frc != 0:
                kept.append(f"{key}: git fetch origin {base_name} failed: compared with the last fetched origin/{base_name}")
        main = git(info["path"], "rev-parse", "--verify", "--quiet", f"refs/remotes/origin/{base_name}")[0]
        if not main:
            main = git(info["path"], "rev-parse", "--verify", "--quiet", f"refs/heads/{base_name}")[0]
            if after_merge and main:
                kept.append(f"{key}: origin/{base_name} does not exist: compared with the local {base_name}")
        topic_head = integrated or remote_topic
        merged = bool(after_merge and main and topic_head and is_ancestor(info["path"], topic_head, main))
        _, trees = worktree_for(info["path"], topic)
        tree_list, _ = git(info["path"], "worktree", "list", "--porcelain")
        first = (tree_list or "").splitlines()
        command_repo = first[0][9:] if first and first[0].startswith("worktree ") else info["path"]
        # an Orca child of a task worktree (or of the integration checkout): named after its parent branch, or
        # Orca's lineage names that worktree as its parent; only children of this run's worktrees
        parents = [(t["id"], task_branch(plan, info, t)) for t in plan["tasks"] if t.get("repo") == key]
        parents.append((f"integration:{key}", topic))
        parents = [(tid, pb, worktree_for(info["path"], pb)[0]) for tid, pb in parents]
        lineage = Lineage((pb for _, pb, _ in parents), topic)
        own_extra = lambda b: b != topic and lineage.owns(b)  # a branch of this plan other than the integration branch
        prune = orca_cmd.quote(["git", "-C", command_repo, "worktree", "prune"])
        for wt in trees:
            if wt.get("prunable") and own_extra(str(wt.get("branch", ""))):
                # the directory is gone but git keeps the record: `git branch -d` of its branch fails ('used by worktree')
                left.append(wt["path"])
                leftovers.append({"kind": "prunable", "path": wt["path"], "commands": [prune]})
                kept.append(f"{key}: LEFTOVER worktree record {wt['path']} ({wt['branch']}) is prunable (its directory "
                            "is gone): prune it before deleting the branch")
                if prune not in commands:
                    commands.append(prune)
                continue
            owner = next(((tid, pb, pp) for tid, pb, pp in parents
                          if info["worktrees"] and norm_wt(wt["path"]) != norm_wt(pp) and is_child(wt, pb, pp, lineage)), None)
            if owner:
                c = children_of(info["path"], [wt], owner[1], owner[2], lineage)[0]
                left.append(wt["path"])
                dirty, rc = git(wt["path"], "status", "--porcelain")
                if rc != 0 or dirty is None:
                    kept.append(f"{key}: child of {owner[0]}: `git status` failed in {wt['path']} - not removed, report it")
                elif dirty:
                    kept.append(f"{key}: child of {owner[0]}: {wt['path']} has uncommitted changes - not removed, report it")
                else:
                    kept.append(f"{key}: child of {owner[0]}: {child_note_text(c, owner[1])}")
                    if c["merged"]:
                        commands.append(orca_cmd.quote(["orca", "worktree", "rm", "--worktree", f"path:{wt['path']}"]))
                        orca_removed.append(wt["path"])
                continue
            branch = str(wt.get("branch", ""))
            if not own_extra(branch) and not (merged and branch == topic):
                continue
            dirty, rc = git(wt["path"], "status", "--porcelain")
            if rc != 0 or dirty:
                kept.append(f"{key}: worktree {wt['path']} has uncommitted changes - not removed, report it")
                left.append(wt["path"])
                continue
            left.append(wt["path"])
            commands.append(orca_cmd.quote(["git", "-C", command_repo, "worktree", "remove", wt["path"]]))
            for handle, title in orca_terminals(wt["path"]):
                users.append({"path": wt["path"], "terminal": handle, "title": title})
                kept.append(f"{key}: worktree {wt['path']} is still bound to Orca terminal {handle}"
                            + (f" ({title})" if title else "") + ": release or close it before the removal")
            if f"{key}: {BEFORE_REMOVAL}" not in kept:
                kept.append(f"{key}: {BEFORE_REMOVAL}")
        if info["worktrees"]:
            # a task worktree directory (<topic>-<id>, beside the integration or repo checkout) that is no git worktree
            # any more, and an Orca record of it: git prunes it, Orca removes it once no process holds the directory
            registered = {norm_wt(t["path"]) for t in worktree_records(info["path"])}
            parent = worktree_for(info["path"], topic)[0]
            beside = list(dict.fromkeys(os.path.dirname(p.rstrip("/\\")) for p in (parent, info["path"], command_repo) if p))
            for t in (t for t in plan["tasks"] if t.get("repo") == key):
                name = task_branch(plan, info, t).replace("/", "-")
                # one directory reached through two spellings (forward and back slashes) is listed once
                seen = set()
                for d in (os.path.join(b, name) for b in beside):
                    if norm_wt(d) in registered or norm_wt(d) in seen:
                        continue
                    seen.add(norm_wt(d))
                    if not orca_paths:
                        orca_paths.append(orca_worktree_paths() or set())
                    on_disk, record = os.path.exists(d), norm_wt(d) in orca_paths[0]
                    if not on_disk and not record:
                        continue
                    left.append(d)
                    rm = orca_cmd.quote(["orca", "worktree", "rm", "--worktree", f"path:{d}"])
                    leftovers.append({"kind": "directory" if on_disk else "orca_record", "path": d,
                                      "orca_record": record, "commands": [prune, rm]})
                    what = (f"directory {d} (no git worktree any more" + (", with an Orca record" if record else "") + ")"
                            if on_disk else f"Orca record of the removed task worktree {d}")
                    kept.append(f"{key}: LEFTOVER {what}: `git worktree prune`, then `orca worktree rm` once the "
                                f"directory is free (check it is the old task worktree first); its branch is deleted only "
                                f"once the worktree record is gone (`orca-wait --gone`); {BUSY_NOTE}")
                    if rm not in commands:
                        orca_removed.append(d)
                    commands.extend(c for c in (prune, rm) if c not in commands)
                    # a directory the removal may fail on: name the processes that may hold it (read-only; the user decides)
                    procs = busy_processes(d)
                    leftovers[-1]["processes"] = procs
                    kept.extend(f"{key}: BUSY? {line}" for line in busy_lines(d, procs))
        refs, _ = git(info["path"], "for-each-ref", "--format=%(refname:short)", f"refs/heads/{topic}-*",
                      f"refs/heads/*/{topic}-*")
        refs = "\n".join(r for r in (refs or "").splitlines() if own_extra(r))
        if after_merge and integrated:
            refs = refs + "\n" + topic
        for br in refs.splitlines():
            target = main if after_merge else integrated
            _, rc = git(info["path"], "merge-base", "--is-ancestor", br, target) if target else (None, 1)
            if rc == 0:
                left.append(br)
                home, _ = worktree_for(info["path"], br)
                if home and all(norm_wt(home) != norm_wt(t["path"]) for t in trees):
                    kept.append(f"{key}: branch {br} is checked out in the main checkout {home} - not deleted")
                else:
                    commands.extend(orca_wait_command(reg, p, gone=True) for p in orca_removed)
                    orca_removed = []  # waited for once, before this repo's first branch deletion
                    commands.append(orca_cmd.quote(["git", "-C", command_repo, "branch", "-d", br]))
            else:
                left.append(br)
                kept.append(f"{key}: branch {br} is not in {('origin/' + base_name) if after_merge else topic} - not deleted (integrate it or name it in the report)")
        if after_merge:
            remote_refs, _ = git(info["path"], "for-each-ref", "--format=%(refname)",
                                 f"refs/remotes/origin/{topic}", f"refs/remotes/origin/{topic}-*",
                                 f"refs/remotes/origin/*/{topic}-*")
            for ref in sorted((remote_refs or "").splitlines(), key=lambda r: r == f"refs/remotes/origin/{topic}"):
                br = ref.removeprefix("refs/remotes/origin/")
                if br != topic and not own_extra(br):
                    continue
                left.append(ref)
                if main and is_ancestor(info["path"], ref, main):
                    commands.append(orca_cmd.quote(["git", "-C", command_repo, "push", "origin", "--delete", br]))
                else:
                    kept.append(f"{key}: remote branch {br} is not in origin/{base_name} - not deleted")
        elif not topic_head:
            remote_refs, _ = git(info["path"], "for-each-ref", "--format=%(refname)",
                                 f"refs/remotes/origin/{topic}-*", f"refs/remotes/origin/*/{topic}-*")
            for ref in (remote_refs or "").splitlines():
                if not own_extra(ref.removeprefix("refs/remotes/origin/")):
                    continue
                left.append(ref)
                kept.append(f"{key}: {ref} remains but the integration branch is absent - verify the merge before deletion")
    specs_dir = os.path.join(verdict_dir(plan), "specs")
    n_specs = len([f for f in os.listdir(specs_dir) if f.endswith(".md")]) if os.path.isdir(specs_dir) else 0
    specs_kept = [f"{n_specs} spec file(s) in {specs_dir} (dispatch specs, kept as the run's record; delete by hand)"] if n_specs else []
    workers = orca_sessions(orca_runs(plan, orca_run))
    for s in workers:
        for u in s["unreleased"]:
            left.append(f"orca:{u['dispatch']}")
            commands.append(u["command"])
    stacked = [{k: g[k] for k in ("repo", "dep", "dependents", "order", "states", "text")}
               for g in stack_groups(plan, reg)]
    return {"state": "CLEAN" if not left else "LEFTOVER", "left": left, "commands": commands, "kept": kept,
            "stacked": stacked, "state_kept": specs_kept,
            "leftovers": leftovers, "terminals": users, "workers": workers, "slots": slot_holders(plan, reg),
            "sessions": "release every settled worker: `orca orchestration worker-list` then "
                        "`orca orchestration worker-release --dispatch <id>`; stop background Agent workers"
                        + ("" if workers else "; name the task leads' Runs (task `orca_run` or --orca-run) to check them")}


def cmd_cleanup(a, reg):
    plan = read_plan(a.plan, reg)
    plan["_path"] = a.plan
    out = cleanup(plan, reg, a.orca_run, a.after_merge, fetch=a.after_merge)
    if a.json:
        print(json.dumps(out, indent=2))
    else:
        print(f"Cleanup: {out['state']}")
        for c in out["commands"]:
            print("  " + c)
        for k in out["kept"]:
            print("  KEPT  " + k)
        for g in out["stacked"]:
            print(f"  STACK {g['repo']}: {g['text']}")
        for k in out["state_kept"]:
            print("  STATE " + k)
        for line in session_lines(out["workers"]):
            print("  WORKERS " + line)
        for line in slot_lines(out["slots"]):
            print("  SLOT " + line)
        print("Sessions: " + out["sessions"])
        if out["state"] == "CLEAN":
            print("Next: start the next plan from main")
    return 0 if out["state"] == "CLEAN" else 1


# ---------------------------------------------------------------- status

STATUS_SCHEMA = "rpg-factory.pipeline-status/1"
PHASES = ("pending", "implementing", "candidate", "reviewed", "integrated", "qa")


def verdict_of(plan, reg, task_id, phase):
    """(record, stale): the recorded verdict for this version of the plan, or None; stale when it vouches for another."""
    rec = fstate.read_json(verdict_file(plan, task_id, phase))
    if not isinstance(rec, dict) or not rec.get("sha"):
        return None, False
    if rec.get("fingerprint") != scope_fingerprint(plan, reg, task_id):
        return None, True
    return rec, False


def is_ancestor(path, a, b):
    return bool(a and b) and git(path, "merge-base", "--is-ancestor", a, b)[1] == 0


def review_base(info, topic, start, sha):
    """Base of a review diff `git diff <base>...<sha>`: the task's own fork point, the same before and after integration.

    `start` is where the task branch was cut (plan.topic for a later wave, else repos.<key>.base). While `sha` is not on
    the topic, `start` is that fork point. Once the topic merged it, topic...sha is empty and repos.<key>.base would add
    the earlier waves' files, so the base is merge-base(M^1, sha) for the oldest first-parent topic commit M containing
    sha. Returns (base, note); the note says when no such merge is found and the diff may include earlier waves.

    A branch cut from the base (start != topic) that merged the topic (another integrated task) before it was
    integrated: start...sha would show that task's files as its own, so the base is the newest topic commit in sha,
    merge-base(topic, sha), when it is ahead of start."""
    path = info["path"]
    on_topic = is_ancestor(path, sha, topic)
    if start != topic and not on_topic:
        mb, rc = git(path, "merge-base", f"refs/heads/{topic}", sha)
        if rc == 0 and mb and not is_ancestor(path, mb, start):
            return mb, f"diff starts at merge-base({topic}, sha) {mb[:10]}: only changes since"
        return start, None
    if start != topic or not on_topic:
        return start, None
    chain = (git(path, "rev-list", "--first-parent", topic)[0] or "").split()  # newest first
    lo, hi, found = 0, len(chain) - 1, None  # containment is monotonic along the chain: binary search the oldest
    while lo <= hi:
        mid = (lo + hi) // 2
        if is_ancestor(path, sha, chain[mid]):
            found, lo = chain[mid], mid + 1
        else:
            hi = mid - 1
    full = git(path, "rev-parse", "--verify", "-q", f"{sha}^{{commit}}")[0]
    if found and found != full:  # found == sha: a fast-forward, no merge commit marks the task's start
        fork, rc = git(path, "merge-base", f"{found}^1", sha)
        if rc == 0 and fork:
            return fork, None
    base = info["base_sha"] or info["base"]
    return base, (f"{sha} is on {topic} without a merge commit that brought it in: this diff against {base} "
                  "may include earlier waves' changes; judge scope by the task's own commits")


def norm_wt(p):
    p = str(p or "").replace("\\", "/").rstrip("/")
    return p.casefold() if os.name == "nt" or p[1:3] == ":/" else p


class Lineage:
    """Orca's parent of each worktree (child path -> parent path), from the read-only `orca worktree list --json`,
    read once and only when a worktree is not already a child by name. Orca unavailable or failing: empty (the
    naming rule alone), never an error."""

    def __init__(self, own_branches=(), topic=None):
        self._map, self._own, self.topic = None, set(own_branches), topic

    def owns(self, branch):
        """Whether `branch` belongs to this plan: the topic itself, a task branch or `<task branch>-...`, each with an
        optional Orca prefix (`codex/<branch>`), and an Orca child `<own>--...` of the topic too (the integration
        QA child `<topic>--qa-<sha7>`). `<topic>-...` alone is not enough: a plan whose topic extends this one
        (`<topic>-v2`) or a helper of another plan in the same repo is not this plan's."""
        for own in self._own | ({self.topic} if self.topic else set()):
            if branch == own or branch.endswith("/" + own):
                return True
            sep = own + "--" if own == self.topic else own + "-"  # the topic's own `-` extensions are other plans'
            if branch.startswith(sep) or ("/" + sep) in branch:
                return True
        return False

    def parent(self, wt):
        if wt.get("branch") in self._own:  # a task worktree or the integration checkout is no child: no orca call
            return None
        if self._map is None:
            self._map = self._read()
        return self._map.get(norm_wt(wt.get("path")))

    @staticmethod
    def _read():
        exe = shutil.which("orca")
        if not exe:
            return {}
        try:
            r = subprocess.run([exe, "worktree", "list", "--limit", "10000", "--json"], capture_output=True, text=True,
                               timeout=60, encoding="utf-8", errors="replace", stdin=subprocess.DEVNULL)
            rows = json.loads(r.stdout or "")["result"]["worktrees"] if r.returncode == 0 else []
        except (OSError, subprocess.SubprocessError, ValueError, KeyError, TypeError):
            return {}
        rows = [w for w in rows if isinstance(w, dict)] if isinstance(rows, list) else []
        path_of = {w.get("id"): w.get("path") for w in rows if w.get("id") and w.get("path")}
        out = {}
        for w in rows:
            lin = w.get("lineage") if isinstance(w.get("lineage"), dict) else {}
            pid = w.get("parentWorktreeId") or lin.get("parentWorktreeId")
            if pid in path_of and w.get("path"):
                out[norm_wt(w["path"])] = norm_wt(path_of[pid])
        for w in rows:  # a parent's childWorktreeIds also name its children
            kids = w.get("childWorktreeIds") if isinstance(w.get("childWorktreeIds"), list) else []
            for cid in kids:
                if cid in path_of and w.get("path"):
                    out.setdefault(norm_wt(path_of[cid]), norm_wt(w["path"]))
        return out


def is_child(wt, parent_branch, parent_path=None, lineage=None):
    """An Orca child of the worktree on `parent_branch`: its branch (Orca may add a prefix) or directory name starts
    with `<parent branch>--` (dispatch names children `<task branch>--...`, child_branch()), or Orca's lineage names
    the worktree at `parent_path` as its parent and the branch is the plan's own (Lineage.owns)."""
    mark = parent_branch + "--"
    br = str(wt.get("branch") or "")
    base = os.path.basename(str(wt.get("path") or "").replace("\\", "/").rstrip("/"))
    if br.startswith(mark) or ("/" + mark) in br or base.startswith(mark.replace("/", "-")):
        return True
    return bool(parent_path and lineage and br and lineage.owns(br)
                and lineage.parent(wt) == norm_wt(parent_path))


def children_of(repo, trees, parent_branch, parent_path=None, lineage=None):
    """[{path, branch, merged}] of the child worktrees of `parent_branch` (merged: its HEAD is in the parent branch)."""
    out = []
    for wt in trees:
        if norm_wt(wt.get("path")) != norm_wt(parent_path) and is_child(wt, parent_branch, parent_path, lineage):
            br = wt.get("branch")
            out.append({"path": wt["path"], "branch": br,
                        "merged": bool(br) and is_ancestor(repo, f"refs/heads/{br}", f"refs/heads/{parent_branch}")})
    return out


def child_note_text(c, parent_branch):
    return (f"leftover child worktree {c['path']} ({c['branch'] or 'detached'}): "
            + ("merged" if c["merged"] else f"merge it into {parent_branch}") + ", then remove it at once: "
            + orca_cmd.quote(["orca", "worktree", "rm", "--worktree", f"path:{c['path']}"])
            + "; its branch is deleted only once the worktree record is gone (`orca-wait --gone`)")


def changed_since(path, sha, head, paths):
    out, rc = git(path, "diff", "--name-only", sha, head, "--", *specs(paths))
    return rc != 0 or bool(out)


def commit_rank(path, sha):
    """Number of commits reachable from `sha`: grows strictly along ancestry, so it orders commits of one history."""
    out = git(path, "rev-list", "--count", sha)[0]
    return int(out) if str(out).isdigit() else -1


def serial_start(plan, reg, info, task, prev, head):
    """Start of a no-worktree task's own commits after its serial predecessor `prev`, or None while it has not started.

    A delta re-QA of earlier tasks at a later HEAD moves the predecessor's CURRENT QA PASS to that HEAD, so every later
    task of the chain would have no commit of its own. The start is therefore the newest predecessor QA PASS (the
    current verdict and every per-candidate record of this version of the plan) that is an ancestor of `head` and a
    strict ancestor of the task's EARLIEST evidence on head: its review and QA records (current and per candidate,
    any state or plan version: they only show when it started) and its lead report. Without such a PASS, or without
    own evidence, the rule is the predecessor's current QA PASS on an ancestor of head (else None): a task that
    never started stays pending. When the earliest evidence is only a lead report (no review or QA record at that
    sha), a predecessor PASS equal to it also counts: the report may precede the task's first commit."""
    path = info["path"]
    cur = verdict_of(plan, reg, prev, "qa")[0]
    current = cur["sha"] if cur and cur.get("state") == "PASS" and is_ancestor(path, cur["sha"], head) else None
    vdir = glob.escape(verdict_dir(plan))

    def records(task_id, phase):
        found = [fstate.read_json(verdict_file(plan, task_id, phase))]
        pattern = os.path.join(vdir, glob.escape(f"{safe_name(task_id)}__{phase}__") + "*.json")
        return found + [fstate.read_json(p) for p in glob.glob(pattern)]

    def on_head(shas):
        return {s for s in shas if isinstance(s, str) and s and is_ancestor(path, s, head)}

    judged = on_head(r.get("sha") for phase in ("review", "qa") for r in records(task["id"], phase)
                     if isinstance(r, dict))
    lead = fstate.read_json(lead_report_file(plan, task["id"]))
    reported = on_head([lead.get("sha")] if isinstance(lead, dict) else [])
    own = judged | reported
    if not own:
        return current
    earliest = min(own, key=lambda s: commit_rank(path, s))
    full = git(path, "rev-parse", "--verify", "-q", f"{earliest}^{{commit}}")[0]
    # A review or QA record is made after the task's own commit, so a predecessor PASS at that sha is not the task's
    # start (strict). A lead report alone may sit at the predecessor's PASS before the task committed anything: a PASS
    # equal to it ends the range (non-strict), so the predecessor's fix commit is not the task's own.
    strict = any(git(path, "rev-parse", "--verify", "-q", f"{s}^{{commit}}")[0] == full for s in judged)
    fingerprint = scope_fingerprint(plan, reg, prev)
    passes = {r["sha"] for r in records(prev, "qa")
              if isinstance(r, dict) and r.get("state") == "PASS" and r.get("sha") and r.get("fingerprint") == fingerprint}
    before = [s for s in passes if is_ancestor(path, s, head) and is_ancestor(path, s, earliest)
              and (not strict or git(path, "rev-parse", "--verify", "-q", f"{s}^{{commit}}")[0] != full)]
    return max(before, key=lambda s: commit_rank(path, s)) if before else current


def own_start(plan, reg, info, task, head):
    """Where the task's own commits start on `head`, or None when it has none yet. Dependent tasks may own the same
    paths, so the repo base is not enough: a branch cut from plan.topic (a later wave, or a no-deps task whose branch
    forks from the topic ahead of the base: start_base) starts at its fork point (none while it is still
    on the topic's first-parent chain: cut there, nothing of its own), and a no-worktree task, which shares the topic,
    starts only after its serial predecessor's QA PASS on an ancestor of head (otherwise it has not started, and the
    predecessor's commits are not its own): serial_start takes the newest such PASS before the task's own earliest
    evidence, so a delta re-QA of the predecessor at a later HEAD does not swallow the task's commits. A stacked task
    starts at stack_base: the newest dependency SHA in head (None when none is)."""
    base = info["base_sha"] or info["base"]
    if not info["worktrees"]:
        prev = serial_predecessor(plan, reg, task)
        return serial_start(plan, reg, info, task, prev, head) if prev else base
    stacked = stack_base(plan, reg, info, task, head)
    if stacked is not None:
        return None if stacked[1] else stacked[0]
    # not stacked: with its branch, start_base(reg) is the unstacked base; without it (removed after integration) its
    # commits are on the topic, and stackable() would re-enter task_status from uncovered_changes: no reg
    start = start_base(plan, info, task)
    if start != plan["topic"]:
        return base
    fork, note = review_base(info, plan["topic"], start, head)
    if note:  # no merge commit marks its start: a no-deps task (topic only by start_base's fork rule) keeps the base
        return None if task.get("deps") else base
    return fork


def task_status(plan, reg, task, n_in_repo, lineage=None):
    """Phase a task reached, derived from git and the recorded verdicts (no context of the session that ran it)."""
    info = repo_info(plan, reg, task["repo"])
    path, topic, paths = info["path"], plan["topic"], task["paths"]
    xs = pr.xs_plan(plan, task)  # tier XS: the run lead commits on plan.topic itself, there is no task branch
    branch = topic if xs else task_branch(plan, info, task)
    base = info["base_sha"] or info["base"]
    row = {"id": task["id"], "repo": task["repo"], "branch": branch, "worktree": None, "sha": None,
           "phase": "pending", "review": None, "qa": None, "children": [], "notes": [],
           "stale": {}}  # kind -> why: the one currency test below, which lead_report_state reuses for READY_FOR_PR
    if not path or not os.path.isdir(path):
        row["notes"].append(f"checkout {path} missing")
        return row, info
    head = git(path, "rev-parse", "--verify", "--quiet", f"refs/heads/{branch}")[0] or None
    topic_head = git(path, "rev-parse", "--verify", "--quiet", f"refs/heads/{topic}")[0] or None
    row["worktree"], trees = worktree_for(path, branch)
    if info["worktrees"] and not xs:  # the topic checkout's children are the integration children
        row["children"] = children_of(path, trees, branch, row["worktree"], lineage)
        row["notes"] += [child_note_text(c, branch) for c in row["children"]]
    rv, rv_stale = verdict_of(plan, reg, task["id"], "review")
    per_task_qa = not info["worktrees"] and n_in_repo > 1
    qa, qa_stale = verdict_of(plan, reg, task["id"], "qa")
    integration_qa, integration_stale = verdict_of(plan, reg, f"integration:{task['repo']}", "qa")
    if integration_stale:
        row["notes"].append(f"integration QA for {task['repo']} is STALE: the plan changed since it was recorded")
    if not qa and not qa_stale and not per_task_qa:
        qa = integration_qa
    for kind, rec, stale in (("review", rv, rv_stale), ("qa", qa, qa_stale)):
        if rec:
            row[kind] = {"state": rec.get("state"), "sha": rec["sha"], "by": rec.get("by"), "task": rec.get("task")}
        elif stale:
            row["notes"].append(f"{kind} verdict is STALE: the plan's task changed since it was recorded")
    if head:
        row["sha"] = head
        # only the task's own commits that touch its own paths: a task branch cut from the integration branch, and
        # the shared integration branch of a no-worktree repo, also carry other tasks' commits (dependent tasks may
        # own the same paths)
        start = own_start(plan, reg, info, task, head) if base else None
        ahead = None
        if base:
            ahead = "0" if start is None else git(path, "rev-list", "--count", f"{start}..{head}", "--", *specs(paths))[0]
        if ahead is None or not str(ahead).isdigit():
            row["notes"].append(f"base {base} not found")
            ahead = "0"
        if int(ahead) > 0:
            row["phase"] = "candidate"
        elif (info["worktrees"] and not xs) or ((start is not None or not base) and row["worktree"]
                                   and git(row["worktree"], "status", "--porcelain", "--", *specs(paths))[0]):
            # a no-worktree task before its serial predecessor's QA PASS has not started: uncommitted work in the
            # paths they share is the predecessor's; a tier XS task has started when the run lead edits its paths
            row["phase"] = "implementing"
    elif (rv or rv_stale) and topic_head and base and git(path, "rev-list", "--count", f"{base}..{topic_head}", "--", *specs(paths))[0] not in (None, "", "0"):
        # A prior review identifies a task whose branch was removed after integration. Without it, commits on
        # the integration branch may belong to earlier tasks with the same owned paths: this task is pending.
        ok = rv and rv.get("state") == "PASS" and is_ancestor(path, rv["sha"], topic_head)
        row["sha"] = rv["sha"] if ok else topic_head
        row["phase"] = "candidate"
    elif not rv and not rv_stale and topic_head and base and git(path, "rev-list", "--count", f"{base}..{topic_head}", "--", *specs(paths))[0] not in (None, "", "0"):
        row["notes"].append(f"commits in owned paths on {topic} but no review record: integrated earlier? check before "
                            "dispatching again")
    if row["phase"] != "candidate" or not rv:
        return row, info
    review_target = topic_head if is_ancestor(path, rv["sha"], topic_head) else row["sha"]
    cache = {}  # one walk per (verdict sha, target): uncovered_changes and lead_files_note share it
    changed = uncovered_changes(plan, reg, task, rv["sha"], review_target, cache=cache)
    if row["sha"] != review_target and not is_ancestor(path, row["sha"], rv["sha"]):
        changed = sorted(set(changed) | set(uncovered_changes(plan, reg, task, rv["sha"], row["sha"], cache=cache)))
    if changed:
        details, attributed = stale_review_details(plan, reg, task, rv["sha"], review_target, changed[:5])
        message = f"review at {rv['sha'][:10]} is STALE: owned paths changed since"
        row["notes"].append(message + ": " + details)
        row["stale"]["review"] = message + (": " + details if attributed else "")
        return row, info
    row["phase"] = "reviewed"
    kept = lead_files_note(plan, reg, task, "review", rv["sha"], review_target, cache=cache)
    if kept:
        row["notes"].append(kept)
    if rv.get("state") != "PASS" or not is_ancestor(path, rv["sha"], topic_head):
        return row, info
    row["phase"] = "integrated"
    # Keep the lead's QA visible above, but current integration QA also proves
    # completion in repos where the gate does not require per-task QA.
    if (not per_task_qa and integration_qa and integration_qa.get("state") == "PASS"
            and qa_covers_head(plan, info, integration_qa.get("sha"), topic_head)):
        qa = integration_qa
    if qa and qa.get("state") == "PASS" and is_ancestor(path, rv["sha"], qa["sha"]):
        row["phase"] = "qa"
        if topic_head != qa["sha"] and uncovered_changes(plan, reg, task, qa["sha"], topic_head, cache=cache):
            row["phase"] = "integrated"
            row["notes"].append(f"QA at {qa['sha'][:10]} is STALE: owned paths changed on {topic} since")
            row["stale"]["qa"] = f"QA at {qa['sha'][:10]} is STALE: owned paths changed on {topic} since"
        elif topic_head != qa["sha"]:
            kept = lead_files_note(plan, reg, task, "QA", qa["sha"], topic_head, cache=cache)
            if kept:
                row["notes"].append(kept)
    return row, info


def xs_qa_next(reg, plan, task, info, row, topic_head, me, pf):
    """A tier XS task's next step after its review PASS: the run lead runs the task tier command in its topic checkout
    and records its QA at plan.topic's HEAD (no QA session), which the gate takes as the integration QA in the one-task
    form; in a multi-task plan (xs_shared) it is the task's task QA and the integration QA follows."""
    pipe = settings(reg)
    where, tier, runall = xs_task_tier(pipe, plan, task, info, start_base(plan, info, task))
    record = xs_qa_record(me, pf, task, xs_implementer(pipe), topic_head)
    row["notes"].append(f"tier XS: the run lead runs the task tier command in {where}"
                        + ("" if runall else f" ({tier})") + f", then records its QA at {(topic_head or '?')[:10]}")
    row["next"] = (orca_cmd.quote(["cd", where]) + f" && {tier} && {record}") if runall else record


def _integration_qa_row(plan, reg, tasks, rows, infos, key, first, me, pf):
    """Mark repo `key`'s tasks integrated with the integrator dispatch next when integration QA is not PASS at the
    integration HEAD. `first` is the alias of the same no-worktree checkout whose integration QA was offered already:
    this one waits for it. Returns the alias offered (or still `first`). A tier XS task's lead QA stands in for the
    integration QA, as in the gate, while no integration QA is recorded, only in the one-task form (not xs_shared)."""
    mine = [t["id"] for t in tasks if t["repo"] == key]
    info = infos[mine[0]]
    topic_head = git(info["path"], "rev-parse", "--verify", "--quiet", f"refs/heads/{plan['topic']}")[0]
    xs_task = next((t for t in tasks if t["repo"] == key and pr.xs_plan(plan, t) and not xs_shared(plan, reg, t)), None)
    if xs_task and not (fstate.read_json(verdict_file(plan, f"integration:{key}", "qa")) or {}).get("sha"):
        xq, _ = verdict_of(plan, reg, xs_task["id"], "qa")
        if xq and xq.get("state") == "PASS" and qa_covers_head(plan, info, xq.get("sha"), topic_head):
            return first
        row = rows[xs_task["id"]]
        row["phase"] = "integrated"
        row["notes"].append(f"tier XS lead QA at {(xq or {}).get('sha', '?')[:10]} does not cover the integration HEAD "
                            f"{(topic_head or '?')[:10]}: the gate needs it there")
        xs_qa_next(reg, plan, xs_task, info, row, topic_head, me, pf)
        return first
    iq, iq_stale = verdict_of(plan, reg, f"integration:{key}", "qa")
    if iq and iq.get("state") == "PASS" and qa_covers_head(plan, info, iq.get("sha"), topic_head):
        return first
    if iq and iq.get("state") != "PASS":
        why = f"integration QA {iq.get('state')} at {iq['sha'][:10]}"
    elif iq:
        why = f"integration QA at {iq['sha'][:10]} is STALE: the integration HEAD is {(topic_head or '?')[:10]}"
    else:
        why = "no integration QA" + (" (its verdict is STALE: the plan changed)" if iq_stale else "")
    for tid in mine:
        rows[tid]["phase"] = "integrated"
        if not iq_stale:  # task_status already notes a plan-stale integration verdict on every row
            rows[tid]["notes"].append(why + f" for {key}: the gate needs it at the integration HEAD")
        if first:
            rows[tid]["notes"].append(f"integration QA of {first} runs first in this checkout: wait for its verdict")
            rows[tid]["next"] = None
        else:
            rows[tid]["next"] = f"{me} dispatch {pf} --task integration:{key} --phase integrate --runner orca"
    return first or key


LEAD_REPORT_SUMMARY = 200
READY_PHASES = ("candidate", "reviewed", "integrated", "qa")


def lead_report_file(plan, task):
    """The task lead's durable report: <task>__lead-report.json beside the verdicts (`report` writes it, status reads it)."""
    return os.path.join(verdict_dir(plan), f"{safe_name(task)}__lead-report.json")


def subtask_report_file(plan, task, subtask):
    """Durable latest report of a subtask, separate from the task lead's report."""
    return os.path.join(verdict_dir(plan), f"{safe_name(task)}@{subtask}__report.json")


def plan_report_summary(plan, target, state=False):
    """The durable integration/run-lead report's status fields, or None when no usable record exists."""
    if not plan.get("id"):
        return None
    rec = fstate.read_json(lead_report_file(plan, target))
    if not isinstance(rec, dict) or not isinstance(rec.get("sha"), str) or not rec["sha"]:
        return None
    out = {"at": rec.get("at") if isinstance(rec.get("at"), str) else None,
           "sha": rec["sha"], "summary": str(rec.get("summary", ""))}
    if state:
        out["state"] = str(rec.get("state") or "NOT_RUN")
    return out


def resume_lead_block(plan, task, info, branch):
    """Read-only recovery context; never create a worktree or modify reports/verdicts."""
    home = (worktree_for(info["path"], branch)[0] if info["path"] else None) if info["worktrees"] else info["path"]
    if not home or not os.path.isdir(home):
        die(f"task {task['id']}: no task worktree to resume; run `dispatch {plan['_path']} "
            f"--task {task['id']} --phase lead` without --resume first", 1)
    tip, rc = git(home, "rev-parse", "--verify", f"refs/heads/{branch}")
    if rc or not tip:
        die(f"task {task['id']}: no task branch tip to resume; run `dispatch --phase lead` without --resume first", 1)
    # NUL-delimited porcelain retains spaces, quoted names and both sides of renames. Do not use git(), whose
    # whitespace stripping loses the first status column. -z also expands every untracked path, including directories.
    try:
        status = subprocess.run(["git", "-C", home, "status", "--porcelain", "--untracked-files=all", "-z"],
                                capture_output=True, text=True, encoding="utf-8", errors="replace", timeout=60,
                                stdin=subprocess.DEVNULL)
    except (OSError, subprocess.SubprocessError) as e:
        die(f"cannot read uncommitted paths in {home}: {e}", 1)
    if status.returncode:
        die(f"cannot read uncommitted paths in {home}: {status.stderr.strip()}", 1)
    paths = set()
    entries = iter(status.stdout.split("\0"))
    for entry in entries:
        if not entry:
            continue
        paths.add(entry[3:])
        if "R" in entry[:2] or "C" in entry[:2]:
            paths.add(next(entries, ""))
    if not info["worktrees"]:
        paths = {p for p in paths if inside_owned(p, task["paths"]) and not excluded_by(p, task.get("exclusions", []))}
    lead = fstate.read_json(lead_report_file(plan, task["id"]), {})
    reports = []
    pattern = os.path.join(glob.escape(verdict_dir(plan)), glob.escape(safe_name(task["id"])) + "@*__report.json")
    for path in glob.glob(pattern):
        rec = fstate.read_json(path, {})
        if isinstance(rec, dict) and rec.get("subtask"):
            reports.append({k: rec.get(k) for k in ("subtask", "at", "sha", "summary")})
    reports.sort(key=lambda r: (str(r.get("at") or ""), str(r["subtask"])), reverse=True)
    implementers = []
    for sid, agent in subtask_implementers(plan, task["id"]).items():
        rec = pr.recorded(plan, task["id"], sid, "implementer") or {}
        implementers.append({"subtask": sid, "agent": agent, "at": rec.get("at")})
    context = {"task_branch": branch, "task_branch_tip": tip,
               "previous_lead_report": ({k: lead.get(k) for k in ("at", "sha", "summary")}
                                        if isinstance(lead, dict) and lead else None),
               "newest_subtask_reports": reports[:5], "subtask_implementers": implementers,
               "uncommitted_paths": sorted(p for p in paths if p)}
    return ("Resume (replacement task lead)\n" + spec_json(context)
            + "\nNever reset, clean, stash or discard those paths; attribute each to a subtask from the reports, "
              "review the diff, then commit it with explicit paths or hand it to a fresh implement session. "
              "The task's verdicts and fix round carry over.")


def task_progress_since(plan, reg, task, ts):
    """The first kind of progress the task made after epoch seconds `ts`, or None: `commit` (the task branch tip's
    committer time), `report` (the lead report file) or `verdict` (a review or QA verdict file of the task or one of its
    subtasks). Read-only; a missing branch or file is no progress."""
    info = repo_info(plan, reg, task["repo"])
    if info["path"]:
        out, rc = git(info["path"], "log", "-1", "--format=%ct", f"refs/heads/{task_branch(plan, info, task)}")
        try:
            if rc == 0 and out and int(out) > ts:
                return "commit"
        except ValueError:
            pass
    try:
        if os.path.getmtime(lead_report_file(plan, task["id"])) > ts:
            return "report"
    except OSError:
        pass
    me = glob.escape(safe_name(task["id"]))
    # verdict files only: `<task>[@<subtask>]__review.json|__qa.json` and their `__<suffix>` forms. The implementer and
    # reviewer model records (`*.model.json`) are written by dispatch together with the spec: not progress.
    patterns = []
    for stem in (me, f"{me}@*"):
        for kind in ("review", "qa"):
            patterns += [f"{stem}__{kind}.json", f"{stem}__{kind}__*.json"]
    for pattern in patterns:
        for path in glob.glob(os.path.join(glob.escape(verdict_dir(plan)), pattern)):
            if path.endswith(".model.json"):
                continue
            try:
                if os.path.getmtime(path) > ts:
                    return "verdict"
            except OSError:
                continue
    return None


def implement_spec_name(task_id):
    """The basename of an implement spec of task `task_id`, as orca_prompt writes it for --phase implement."""
    return re.compile(re.escape(fstate.session_key(task_id)) + r"-implement-[0-9a-f]{16}[.]md")


def implement_progress_since(plan, reg, task, spec, ts):
    """The progress of the one subtask whose implement spec is `spec` after epoch seconds `ts`, or None: `subtask <sid>
    verdict` (a review or QA verdict file of that subtask) or `subtask <sid> commit` (its child branch tip's committer
    time). The subtask is the one whose `<task>@<sid>__implementer.model.json` record names `spec`; an implement spec
    that maps to no subtask has no progress of its own (task commits, the lead report and sibling verdicts never count:
    the lead commits subtask work and sibling implementers report). Read-only; a garbled or missing record maps nothing."""
    vdir = verdict_dir(plan)
    want = os.path.normcase(os.path.realpath(spec))
    pre = f"{safe_name(task['id'])}{SUB_SEP}"
    sid = None
    for n in sorted(os.listdir(vdir)) if os.path.isdir(vdir) else []:
        if not (n.startswith(pre) and n.endswith(IMPL_TAIL) and len(n) > len(pre) + len(IMPL_TAIL)):
            continue
        rec = fstate.read_json(os.path.join(vdir, n))
        got = rec.get("spec") if isinstance(rec, dict) else None
        if isinstance(got, str) and got and os.path.normcase(os.path.realpath(got)) == want:
            sid = n[len(pre):-len(IMPL_TAIL)]
            break
    if sid is None:
        return None
    stem = glob.escape(f"{safe_name(task['id'])}{SUB_SEP}{sid}")
    for kind in ("review", "qa"):
        for pattern in (f"{stem}__{kind}.json", f"{stem}__{kind}__*.json"):
            for path in glob.glob(os.path.join(glob.escape(vdir), pattern)):
                if path.endswith(".model.json"):
                    continue
                try:
                    if os.path.getmtime(path) > ts:
                        return f"subtask {sid} verdict"
                except OSError:
                    continue
    info = repo_info(plan, reg, task["repo"])
    if info["path"]:
        child = child_branch(task_branch(plan, info, task), sid, "implement")
        out, rc = git(info["path"], "log", "-1", "--format=%ct", f"refs/heads/{child}")
        try:
            if rc == 0 and out and int(out) > ts:
                return f"subtask {sid} commit"
        except ValueError:
            pass
    return None


def nudge_notes(plan, reg, task):
    """The `stuck?:` note of a task whose latest nudge record entry still shows the unsubmitted start prompt and which
    made no progress since that check; [] otherwise. A missing or garbled record is no opinion, never an error."""
    try:
        rec = fstate.read_json(nudge_file(plan, task["id"]))
        entries = [e for e in rec.get("nudges", []) if isinstance(e, dict)] if isinstance(rec, dict) else []
        if not entries:
            return []
        last = max(entries, key=lambda e: str(e.get("checked_at") or ""))
        if last.get("still_stuck") is not True:
            return []
        checked = datetime.strptime(str(last.get("checked_at")), "%Y-%m-%dT%H:%M:%SZ").replace(
            tzinfo=timezone.utc).timestamp()
        if task_progress_since(plan, reg, task, checked) is not None:
            return []
        return [f"stuck?: session {last.get('handle', '?')} still shows its start prompt after a nudge at "
                f"{last.get('at', '?')}: relaunch the session"]
    except Exception:  # a note must never break status
        return []


def lead_report_summary(body):
    first = next((ln.strip() for ln in str(body).splitlines() if ln.strip()), "")
    return first if len(first) <= LEAD_REPORT_SUMMARY else first[:LEAD_REPORT_SUMMARY - 3].rstrip() + "..."


def lead_report_state(plan, row, task, orca_done, path=None, no_worktree=False, blockers=()):
    """The `lead report:` and `READY_FOR_PR:` notes of a task row and the same facts as `status --json` fields, computed
    once so the note and the field never disagree (read-only): {notes, lead_report, ready_for_pr}. `lead_report`:
    {at, sha, summary, current} of the durable `report` record (current: it counts for the task HEAD), None without
    one. `ready_for_pr`: {ready, missing} (missing: the first missing reason the note prints, None when ready), None
    when no READY_FOR_PR note applies (a tier XS plan, a phase outside READY_PHASES). `orca_done`: task ids whose
    'task done: <id>'
    message the run's Orca inbox shows; only used when no durable record exists (an older lead that sent a message only).
    `path`: the task's repo checkout. In a no-worktree repo the task HEAD is plan.topic and moves when the next task
    commits, so in the integrated and qa phases a report at an ancestor of the HEAD still counts (as review and QA do).
    `no_worktree`: the repo has no task worktrees; only there does a QA PASS at an ancestor of the HEAD count in the
    integrated phase (every task of the repo is marked integrated while the integration QA is still due).
    `blockers`: what blocks the task in `status` (its current subtask review/QA FAILs, computed once there): the task
    is not ready while any exists. `row["stale"]` (set by task_status, the one review/QA currency test the phase and
    `next` use) also keeps it not ready: a review or QA that is not current is never READY_FOR_PR."""
    rec = fstate.read_json(lead_report_file(plan, task["id"]))
    rec = rec if isinstance(rec, dict) and isinstance(rec.get("sha"), str) and rec["sha"] else None
    head, notes = row["sha"], []
    report_current = bool(rec) and (rec["sha"] == head or (
        no_worktree and row["phase"] in ("integrated", "qa") and bool(path) and is_ancestor(path, rec["sha"], head)))
    out = {"notes": notes, "ready_for_pr": None, "lead_report": None if not rec else {
        "at": rec["at"] if isinstance(rec.get("at"), str) else None, "sha": rec["sha"],
        "summary": str(rec.get("summary", "")), "current": report_current}}
    if rec:
        stale = f" (stale: task HEAD is {head[:10]})" if head and not report_current else ""
        notes.append(f"lead report: {rec.get('at', '?')} @{rec['sha'][:10]} {rec.get('summary', '')}{stale}")
    elif task["id"] in orca_done:
        notes.append(f"lead report: task done: {task['id']} (an Orca message only: no durable record, ask the lead to run "
                     "`report`)")
    if pr.xs_plan(plan, task):
        return out
    stale = row.get("stale") or {}
    if row["phase"] not in READY_PHASES:
        return out
    rv, qa, phase = row["review"], row["qa"], row["phase"]
    missing = None
    if not rec:
        missing = "no lead report"
    elif not report_current:
        missing = f"lead report is for {rec['sha'][:10]}, task HEAD is {head[:10]}"
    elif stale.get("review"):  # the phase's own currency test: the review no longer covers the owned paths
        missing = stale["review"]
    elif not rv:
        missing = "no review"
    elif rv["state"] != "PASS":
        missing = f"review {rv['state']}"
    elif rv["sha"] != head and phase not in ("integrated", "qa"):
        missing = f"review is at {rv['sha'][:10]}, task HEAD is {head[:10]}"
    elif not qa:
        missing = "no QA"
    elif qa["state"] != "PASS":
        missing = f"QA {qa['state']}"
    elif qa["sha"] != head and phase != "qa" and not (
            no_worktree and phase == "integrated" and bool(path) and is_ancestor(path, qa["sha"], head)):
        missing = f"QA is at {qa['sha'][:10]}, task HEAD is {head[:10]}"
    elif stale.get("qa"):
        missing = stale["qa"]
    elif blockers:
        missing = blockers[0] + (f" (+{len(blockers) - 1} more)" if len(blockers) > 1 else "")
    notes.append("READY_FOR_PR: yes" if missing is None else f"READY_FOR_PR: no ({missing})")
    out["ready_for_pr"] = {"ready": missing is None, "missing": missing}
    return out


def orca_done_tasks(runs):
    """Task ids named by a 'task done: <id>' message in the Runs' Orca inbox (`orca orchestration check --run R --all
    --json`: read-only, never marks a message read). Any orca failure (not on PATH, a caller not bound to the Run:
    consumer_fenced, bad JSON) is no opinion: nothing is shown."""
    exe = shutil.which("orca")
    done = set()
    for run in runs if exe else []:
        try:
            r = subprocess.run([exe, "orchestration", "check", "--run", run, "--all", "--json"], capture_output=True,
                               text=True, timeout=30, encoding="utf-8", errors="replace", stdin=subprocess.DEVNULL)
            doc = json.loads(r.stdout or "") if r.returncode == 0 else None
        except (OSError, subprocess.SubprocessError, ValueError):
            continue
        res = doc.get("result") if isinstance(doc, dict) and doc.get("ok") is not False else None
        msgs = res.get("messages") if isinstance(res, dict) else res
        for m in msgs if isinstance(msgs, list) else []:
            subject = str(m.get("subject") or "") if isinstance(m, dict) else ""
            if subject.lower().startswith("task done:"):
                done.add(subject.split(":", 1)[1].strip())
    return done


def status(plan, reg, orca_run=None):
    v = validate(plan, reg)
    me = orca_cmd.quote(pipeline_argv(reg))
    pf = orca_cmd.quote([os.path.abspath(plan["_path"])])
    tasks = plan.get("tasks", [])
    run_lead_report = plan_report_summary(plan, "run-lead")
    if v["errors"]:
        return {"schema": STATUS_SCHEMA, "plan": plan.get("id"), "topic": plan.get("topic"), "valid": False,
                "errors": v["errors"], "waves": v["waves"], "tasks": [], "integration_children": [], "ready_wave": None,
                "ready": [], "next": [f"{me} validate {pf}"], "integration_reports": {},
                "run_lead_report": run_lead_report}
    keys = sorted({t["repo"] for t in tasks})
    integration_reports = {key: rec for key in sorted(set(keys) | set(plan.get("repos") or {}))
                           if (rec := plan_report_summary(plan, f"integration:{key}", state=True)) is not None}
    count = {k: serial_count(plan, reg, k) for k in keys}  # a no-worktree checkout counts every plan alias of it
    rows, infos = {}, {}
    own = [task_branch(plan, repo_info(plan, reg, t["repo"]), t) for t in tasks] + [plan["topic"]]
    lineage = Lineage(own, plan["topic"])  # one read-only `orca worktree list` for every task, only when needed
    for t in tasks:
        rows[t["id"]], infos[t["id"]] = task_status(plan, reg, t, count[t["repo"]], lineage)
    # children of the integration checkout (integration QA or a helper in `<topic>--*`, or any name by Orca's
    # lineage with a plan-owned branch), once per repo
    int_children = []
    for key in keys:
        info = repo_info(plan, reg, key)
        if not info["worktrees"] or not info["path"] or not os.path.isdir(info["path"]):
            continue
        home, trees = worktree_for(info["path"], plan["topic"])
        for c in children_of(info["path"], trees, plan["topic"], home, lineage):
            int_children.append({"repo": key, **c, "note": child_note_text(c, plan["topic"])})
    wave_of = {tid: n for n, w in enumerate(v["waves"], 1) for tid in w}
    done = ("integrated", "qa")
    ready = []
    for t in tasks:
        row, info, tid = rows[t["id"]], infos[t["id"]], t["id"]
        row["wave"] = wave_of.get(tid)
        row["next"] = None
        dispatch = f"{me} dispatch {pf} --task {tid}"
        if row["phase"] == "pending":
            waiting = [d for d in t.get("deps", []) if rows.get(d, {}).get("phase") not in done]
            prev = serial_predecessor(plan, reg, t) if not info["worktrees"] else None
            if prev and rows[prev]["phase"] != "qa" and prev not in waiting:
                waiting.append(prev)
            stk = (stackable(plan, reg, info, t, {u: r["phase"] for u, r in rows.items()})
                   if waiting and not prev else None)
            if stk:  # one dependency in flight, the others integrated: start from its tip instead of waiting
                row["notes"].append(f"stackable on {stk['dep']}@{stk['sha'][:10]}: dispatch --phase lead starts it "
                                    "from that tip")
                ready.append(tid)
                row["next"] = f"{dispatch} --phase lead --runner orca"
            elif waiting:
                row["notes"].append("waits for " + ", ".join(waiting))
            else:
                ready.append(tid)  # a worktree repo starts the task lead, which creates the task worktree
                # every task starts its task lead: a worktree repo gets the task worktree, a no-worktree repo the
                # main checkout; the lead runs the subplan, review and QA in either case
                row["next"] = f"{dispatch} --phase lead --runner orca"
        elif row["phase"] == "implementing" and pr.xs_plan(plan, t):
            row["notes"].append(f"tier XS: the run lead edits the owned paths on {row['branch']}"
                                + (f" in {row['worktree']}" if row["worktree"] else "")
                                + ": commit them with explicit paths, then dispatch the review of that commit")
        elif row["phase"] == "implementing":
            row["notes"].append(f"implementation worker on {row['branch']}"
                                + (f" in {row['worktree']}" if row["worktree"] else "") + ": wait for its report")
        elif row["phase"] == "candidate" and pr.xs_plan(plan, t):
            # tier XS: no task lead verifies it; the run lead dispatches the one cross-model review itself
            row["next"] = f"{dispatch} --phase review --sha {row['sha']} --runner orca"
        elif row["phase"] == "candidate":
            row["next"] = f"{dispatch} --phase verify --sha {row['sha']} --runner orca"
        elif row["phase"] == "reviewed" and row["review"]["state"] != "PASS":
            row["notes"].append(f"review {row['review']['state']} at {row['review']['sha'][:10]}: fix the findings on "
                                f"{row['branch']}, then review the new HEAD")
            # only the task lead commits: it resumes (task worktree, or the main checkout of a no-worktree repo) and
            # starts a fresh fix session, then review and QA on the new HEAD
            row["next"] = f"{dispatch} --phase lead --runner orca"
        elif row["phase"] == "reviewed" and (row["qa"] or {}).get("state") == "FAIL" and (row["qa"] or {}).get("sha") in (
                row["review"]["sha"], row["sha"]):
            # review PASS but the task QA failed on this candidate: merging it would integrate a failing commit
            row["notes"].append(f"QA FAIL at {row['qa']['sha'][:10]} on the reviewed candidate: no merge; fix it on "
                                f"{row['branch']} (fix session), then a fresh verify")
            row["next"] = f"{dispatch} --phase lead --runner orca"
        elif row["phase"] == "reviewed":
            home = worktree_for(info["path"], plan["topic"])[0]
            if home:
                row["next"] = orca_cmd.quote(["git", "-C", home, "merge", "--no-ff", row["branch"]])
            elif git(info["path"], "rev-parse", "--verify", "--quiet", f"refs/heads/{plan['topic']}")[0]:
                row["notes"].append(f"integration branch {plan['topic']} exists but is not checked out: check it out "
                                    f"where the lead integrates, then merge {row['branch']}")
            else:
                row["notes"].append(f"integration branch {plan['topic']} is not checked out: create it from the base, "
                                    f"check it out where the lead integrates, then merge {row['branch']}")
                row["next"] = orca_cmd.quote(["git", "-C", info["path"], "branch", plan["topic"],
                                              info["base_sha"] or info["base"] or "main"])
        elif row["phase"] == "integrated":
            topic_head = git(info["path"], "rev-parse", "--verify", "--quiet", f"refs/heads/{plan['topic']}")[0]
            if pr.xs_plan(plan, t):
                xs_qa_next(reg, plan, t, info, row, topic_head, me, pf)
            elif not info["worktrees"] and count[t["repo"]] > 1:
                row["next"] = f"{dispatch} --phase qa --sha {topic_head} --runner orca"
            else:
                others = [u["id"] for u in tasks if u["repo"] == t["repo"] and rows[u["id"]]["phase"] not in done]
                if others:
                    row["notes"].append("QA runs once all tasks of the repo are integrated: waits for " + ", ".join(others))
                else:
                    row["next"] = f"{me} dispatch {pf} --task integration:{t['repo']} --phase integrate --runner orca"
        if row["phase"] in ("implementing", "candidate", "reviewed") and row["sha"]:
            before = row["next"]
            stack_notes(plan, reg, info, t, row)  # stacked on D@X; D moved past HEAD: merge it as next
            if info["worktrees"] and info["path"] and not pr.xs_plan(plan, t):
                # the durable `sync` record; read-only here: the note goes once HEAD contains the SHA (file kept)
                # only for the task's current dependency: a leftover record of another dependency shows nothing
                syn, cur = sync_record(plan, t["id"]), stack_record_live(plan, info, t, row["sha"])
                if (syn and cur and syn.get("dep") == cur.get("dep") and plan_has_task(plan, syn.get("dep"))
                        and not is_ancestor(info["path"], syn["sha"], row["sha"])):
                    row["notes"].append(f"sync: {syn['dep']} moved to {syn['sha'][:10]} ({syn.get('at')}): at the next "
                                        f"subtask boundary run {syn.get('command')} (never rebase), resolve conflicts "
                                        "inside the owned paths, then continue")
            if row["phase"] == "candidate" and not pr.xs_plan(plan, t):
                g = stack_gate(plan, reg, info, t, row["sha"])
                if g:  # verify would exit 2: merge the dependency's PASS first, or wait for it
                    row["notes"].append(f"verify waits: {g['reason']}")
                    row["next"] = (orca_cmd.quote(["git", "-C", row["worktree"], "merge", g["merge"]] if row["worktree"]
                                                  else ["git", "merge", g["merge"]]) if g["merge"] else None)
            elif row["phase"] == "reviewed" and (row["review"] or {}).get("state") == "PASS":
                stk = (stack_record_live(plan, info, t, row["sha"])
                       if info["worktrees"] and info["path"] and not pr.xs_plan(plan, t) else None)
                dep = stk.get("dep") if stk else None
                if dep in rows and rows[dep]["phase"] not in done:
                    row["notes"].append(f"integrate {dep} first (dependency first), then merge {row['branch']} with "
                                        "git merge --no-ff")
                    if row["next"] == before:  # keep a dependency merge stack_notes named; never the topic merge
                        row["next"] = None
    # stacked siblings while one of them is not integrated: sibling worktrees and the merge order (next unchanged)
    for sg in stack_groups(plan, reg):
        ids = [sg["dep"], *sg["dependents"]]
        if any(rows[i]["phase"] not in done for i in ids if i in rows):
            for i in ids:
                if i in rows and sg["text"] not in rows[i]["notes"]:
                    rows[i]["notes"].append(sg["text"])
    # the gate needs the repo's integration QA PASS at the integration HEAD (also after per-task QA of a no-worktree
    # repo): until then the repo's tasks stay integrated and the next command dispatches the integrator. A no-worktree
    # checkout is one serial group across every plan alias of it: its integration QA waits until every task of the checkout
    # passed per-task QA (a task lead may still edit it), and the aliases' integration QAs run one at a time
    groups = {}
    for key in keys:
        groups.setdefault(serial_key(plan, reg, key), []).append(key)
    for gkeys in groups.values():
        if not all(rows[t["id"]]["phase"] == "qa" for t in tasks if t["repo"] in gkeys):
            continue
        first = None
        for key in gkeys:
            first = _integration_qa_row(plan, reg, tasks, rows, infos, key, first, me, pf)
    # a current subtask review/QA FAIL blocks the task like a task review FAIL: the task lead fixes it (no gate)
    blocked, task_fails = False, {}  # computed once per task: the READY_FOR_PR note below reuses it
    for t in tasks:
        fails = subtask_failures(plan, reg, t["id"], rows[t["id"]]["sha"]) if rows[t["id"]]["phase"] in ("reviewed", "integrated", "qa") else []
        task_fails[t["id"]] = fails
        if fails:
            blocked = True
            rows[t["id"]]["notes"] += fails
            rows[t["id"]]["next"] = f"{me} dispatch {pf} --task {t['id']} --phase lead --runner orca"
    # two fix rounds spent: a third FAIL without a later PASS blocks the task (dispatch --phase implement refuses); a
    # subtask (its own FAILs plus the task's, found through its verdict records) gets its own note when the task is not
    # blocked itself
    for t in tasks:
        fr = fail_rounds(plan, t["id"])
        blocked_labels = ([(t["id"], fr["count"])] if fr["blocked"] else
                          [(f"{t['id']}/{sid}", sfr["count"]) for sid in verdict_subtasks(plan, t["id"])
                           for sfr in [fail_rounds(plan, t["id"], sid)] if sfr["blocked"]])
        for lbl, count in blocked_labels:
            rows[t["id"]]["notes"].append(blocked_text(lbl, count))
            rows[t["id"]]["next"] = None
    open_waves =[n for n, w in enumerate(v["waves"], 1) if any(rows[tid]["phase"] not in done for tid in w)]
    nxt = [f"{me} gate {pf}"] if tasks and not blocked and all(r["phase"] == "qa" for r in rows.values()) else []
    # settled Orca workers of the task leads' Runs that still own a terminal: release them now, not at task end
    run_rows = {}
    workers = orca_sessions(orca_runs(plan, orca_run), run_rows)
    nxt = [u["command"] for s in workers for u in s["unreleased"]] + nxt
    # a test slot still held after the task's verify reported or its session was released: the run outlived the
    # session; name the stop command for that PID only, first in `next` (status never runs it)
    slots = slot_holders(plan, reg)
    # the Orca task titles tell a verify worker from an implement or fix worker: one read-only task-list per Run that
    # has a released worker, only when a slot is held
    titles = orca_task_titles([r for r, ws in run_rows.items() if any(worker_released(w) for w in ws)]) if slots else {}
    left = verify_slot_leftovers(plan, rows, slots, run_rows, orca_run, titles)
    for e in left:
        rows[e["task"]]["notes"].append(f"test slot {e['slot']['slot']} (PID {e['slot']['pid']}) in "
                                        f"{e['slot']['checkout']} left by the verify session ({e['reason']}): stop "
                                        f"that PID only: {e['stop']}")
    nxt = list(dict.fromkeys(e["stop"] for e in left)) + nxt
    # what each task lead reported (a durable `report` record), and whether the work is ready for the PR gate: a run lead
    # polling status sees completion without messages; --orca-run adds the 'task done' messages of older leads
    runs = orca_runs(plan, orca_run)
    orca_done = orca_done_tasks(runs) if runs else set()
    for t in tasks:
        rinfo = repo_info(plan, reg, t["repo"])
        lr = lead_report_state(plan, rows[t["id"]], t, orca_done, rinfo["path"], no_worktree=not rinfo["worktrees"],
                               blockers=task_fails[t["id"]])
        rows[t["id"]]["notes"] += lr["notes"]
        rows[t["id"]]["lead_report"], rows[t["id"]]["ready_for_pr"] = lr["lead_report"], lr["ready_for_pr"]
        rows[t["id"]]["notes"] += nudge_notes(plan, reg, t)
        ir = integration_reports.get(t["repo"])
        if ir:
            rows[t["id"]]["notes"].append(f"integration report: {ir['at'] or '?'} @{ir['sha'][:10]} "
                                           f"{ir['state']} {ir['summary']}")
    for key in keys:  # the run lead file blockers of `gate`, once per repo, on that repo's first task (plan order)
        info = repo_info(plan, reg, key)
        if not info["path"] or not os.path.isdir(info["path"]):
            continue
        head, rc = git(info["path"], "rev-parse", "--verify", "--quiet", f"refs/heads/{plan['topic']}")
        if rc != 0 or not head:
            continue
        first = next(t for t in tasks if t["repo"] == key)
        rows[first["id"]]["notes"] += [f"gate blocker: {b}" for b in run_lead_file_blockers(plan, info, key, head)]
    out_rows = []
    for t in tasks:
        r = rows[t["id"]]
        out_rows.append({k: r[k] for k in ("id", "repo", "wave", "phase", "branch", "worktree", "sha", "review", "qa",
                                           "children", "next", "notes", "lead_report", "ready_for_pr")})
    return {"schema": STATUS_SCHEMA, "plan": plan.get("id"), "topic": plan.get("topic"), "valid": True, "errors": [],
            "waves": v["waves"], "tasks": out_rows, "integration_children": int_children, "ready_wave": open_waves[0] if open_waves else None,
            "ready": ready, "next": nxt, "integration_reports": integration_reports, "run_lead_report": run_lead_report,
            "_workers": workers, "_slots": slots, "_left": left}


def status_models(plan, reg, pipe, tasks):
    """task id -> role (implement, lead, review, qa) -> {agent, why}: the step routes with the agents available now;
    why = `<model> <effort> (step <step>: <why>)`. Review and QA avoid the recorded implementer, else the implement
    route's agent. A policy that does not load prints one stderr line and gives {}; a step it cannot resolve gives
    agent `unresolved`."""
    try:
        policy = model_policy.load_for_plan(reg, plan)
    except model_policy.PolicyError as e:
        print(f"model: policy error: {e}", file=sys.stderr)
        return {}
    avail = available_agents(pipe, plan)
    ok = [t for t in tasks if gradable(t) and id_ok(t.get("id")) and repo_info(plan, reg, t["repo"])["path"]]
    grades = task_grades(plan, reg, policy, ok)  # a task validate rejects takes the policy's default_grade

    def entry(r):
        if "error" in r:
            return {"agent": "unresolved", "why": r["error"]}
        return {"agent": r["agent"], "why": f"{r['model']} {r['effort']} (step {r['step']}: {r['why']})"}
    try:
        lead = route_session(policy, pipe, plan, "lead", prefer=pipe.get("lead_agent"), avail=avail)
    except model_policy.PolicyError as e:
        lead = {"error": str(e)}
    out = {}
    for task in tasks:
        tid = task.get("id")
        grade = (grades.get(tid) or {}).get("grade") or policy.get("default_grade")
        impl = (implementer_of(pipe, plan, task)[0] if isinstance(tid, str)
                and pr.recorded(plan, tid, None, "implementer") else None)
        try:
            routes = forecast_routes(policy, pipe, plan, task, grade, avail, impl=impl)
        except model_policy.PolicyError as e:  # an unknown grade
            routes = {k: {"error": str(e)} for k in ("implement", "review", "qa")}
        out[str(tid if tid is not None else "?")] = {"implement": entry(routes["implement"]), "lead": entry(lead),
                                                     "review": entry(routes["review"]), "qa": entry(routes["qa"])}
    return out


POLICY_PREFIX = re.compile(r"model policy(?: \([^)]*\))?: ")


def policy_problems(e):
    """The problems of a PolicyError, one per item: check()'s `; ` list without its `model policy (...): ` prefix."""
    text = str(e)
    m = POLICY_PREFIX.match(text)
    if not m:  # a personal file's own error (unknown key, not JSON, outside the registry scope): one problem
        return [text]
    return [p for p in text[m.end():].split("; ") if p]


def routing_load(reg, a, plan=None):
    """(policy, source) for `routing`: --file F = that dev-flow routing file over the registry alone (no override
    file); else the registry plus the personal routing and override files. plan: its marks and model_scope_widen."""
    if a.file:
        override, routing, source = False, a.file, f"registry plus routing file {a.file}"
    else:
        override = routing = None
        files = [f"routing file {model_policy.routing_path()}" if os.path.isfile(model_policy.routing_path()) else None,
                 f"override {model_policy.override_path()}" if os.path.isfile(model_policy.override_path()) else None]
        source = " plus ".join(["registry"] + [f for f in files if f])
    if plan is not None:
        return model_policy.load_for_plan(reg, plan, override, routing), source + f" for plan {plan.get('id')}"
    return model_policy.load(reg, override, routing), source


def cmd_routing(a, reg):
    """routing check [--file F]: exit 0 `routing: OK (<source>)`, else one line per problem and exit 1.
    routing show [--plan P] [--file F]: each agent's availability, then each step's resolved entry and why (skipped
    entries) or UNRESOLVED; exit 1 only when the policy itself does not load."""
    if a.action == "check" and a.plan:
        die("--plan goes with `routing show`")
    pipe = settings(reg)
    plan = None
    if a.plan:
        plan = read_plan(a.plan, reg)
        plan["_path"] = a.plan
    try:
        policy, source = routing_load(reg, a, plan)
    except model_policy.PolicyError as e:
        for problem in policy_problems(e):
            print(f"routing: ERROR {problem}")
        return 1
    if a.action == "check":
        print(f"routing: OK ({source})")
        return 0
    print(f"routing: {source}")
    state = pr.available(pipe, plan)
    for agent, st in state.items():
        print(f"agent {agent}: {'available' if st['available'] else 'unavailable'} ({st['why']})")
    avail = [k for k, v in state.items() if v["available"]]
    for step in model_policy.STEPS:
        try:
            r = route_session(policy, pipe, plan, step, avail=avail)
            print(f"{step}: {r['agent']} {r['model']} {r['effort']} ({r['why']})")
        except model_policy.PolicyError as e:
            print(f"{step}: UNRESOLVED ({e})")
    return 0


def cmd_board(a, reg):
    helpers = SimpleNamespace(read_plan=read_plan, validate=validate, status=status, cleanup=cleanup,
                              verdict_dir=verdict_dir, report_addresses=report_addresses)
    return pipeline_board.print_board(reg, helpers, a.json, a.all)


def cmd_status(a, reg):
    if a.brief and a.json:
        die("--brief and --json are mutually exclusive")
    plan = read_plan(a.plan, reg)
    plan["_path"] = a.plan
    pipe = settings(reg)
    tasks = plan.get("tasks") if isinstance(plan.get("tasks"), list) else []
    # a task without an id (an INVALID plan) is still shown: status reports the error, never a traceback
    models = status_models(plan, reg, pipe, [t for t in tasks if isinstance(t, dict)]) if not a.brief else {}
    if not a.json and not a.brief:
        for tid, roles in models.items():
            for role, model in roles.items():
                print(f"model: {tid} {role} -> {model['agent']} {model['why']}")
    widenings = valid_widenings(plan, reg)
    for entry in widenings if not a.brief else []:
        print("model scope widening: " + model_policy.widening_text(entry), file=sys.stderr if a.json else sys.stdout)
    out = status(plan, reg, a.orca_run)
    if a.json:
        out["models"] = models
        # the plan entry's fields plus the text the stderr line prints: only valid entries, so the schema holds
        out["model_scope_widen"] = [{**{k: e[k] for k in model_policy.WIDEN_KEYS},
                                     "text": model_policy.widening_text(e)} for e in widenings]
    workers = out.pop("_workers", [])
    slots = out.pop("_slots", [])
    # the schema's slot entries allow no extra field: a slot left by a verify dispatch is a text line only
    left = out.pop("_left", [])
    if a.json:
        out["slots"] = slots  # the held test slots with their progress, as cleanup --json has them (read-only)
        print(json.dumps(out, indent=2))
        # the status schema has no workers field: those lines (NOT_AVAILABLE, UNRELEASED) go to stderr, and the held
        # slots keep their text lines there too
        for line in session_lines(workers):
            print("Workers: " + line, file=sys.stderr)
        for line in slot_lines(slots) + left_slot_lines(left):
            print("Slots: " + line, file=sys.stderr)
        # no Context line with --json (stdout or stderr): callers capture `status --json 2>&1` and parse it
        return 0 if out["valid"] else 1
    if a.brief:
        if not out["valid"]:
            print("INVALID " + out["errors"][0])
        for row in out["tasks"]:
            owner, action = pipeline_board.next_action(row)
            print(f"{row['id']} {row['phase']} {owner} {action}")
        print("Context: " + context_line(reg))
        return 0 if out["valid"] else 1
    print(f"Pipeline {out['plan']} on {out['topic']}" + ("" if out["valid"] else "  INVALID"))
    for e in out["errors"]:
        print("  ERROR " + e)
    for r in out["tasks"]:
        verdict = "".join(f"  {k} {r[k]['state']}@{r[k]['sha'][:10]}" for k in ("review", "qa") if r[k])
        print(f"  [{r['id']}] wave {r['wave']}  {r['phase']}" + (f"  {r['sha'][:10]}" if r["sha"] else "") + verdict)
        for n in r["notes"]:
            print("      note: " + n)
        if r["next"]:
            print("      next: " + r["next"])
    if out["run_lead_report"]:
        rr = out["run_lead_report"]
        print(f"Run lead: {rr['at'] or '?'} @{rr['sha'][:10]} {rr['summary']}")
    for c in out["integration_children"]:
        print(f"  [integration:{c['repo']}] child: {c['note']}")
    if out["ready_wave"]:
        print(f"Ready wave: {out['ready_wave']}" + (f"  (dispatch: {', '.join(out['ready'])})" if out["ready"] else ""))
    elif out["valid"] and out["tasks"]:
        print("Every wave is integrated.")
    for line in session_lines(workers):
        print("Workers: " + line)
    for line in slot_lines(slots) + left_slot_lines(left):
        print("Slots: " + line)
    for c in out["next"]:
        print("Next: " + c)
    print("Context: " + context_line(reg))  # the run lead's own context: its checkout is the current directory
    return 0 if out["valid"] else 1


# ---------------------------------------------------------------- context and cost

def context_line(reg, cwd=None, transcript=None):
    """`context: N tokens / handoff_at M` (plus `  HANDOFF` when N >= M) for the session of cwd (default: the current
    directory) or the given transcript; `context: UNKNOWN / handoff_at M (<why>)` without a usable transcript. Read-only;
    no exception escapes (any error is the UNKNOWN form) and no message text of a transcript is ever printed."""
    limit = "?"
    try:
        limit = model_policy.load(reg)["lead"]["handoff_at"]
    except Exception as e:  # noqa: BLE001 - a broken policy still gets a line
        policy_error = f"model policy: {e}"
    else:
        policy_error = None
    try:
        import context_usage  # noqa: E402 - scripts/lib is on sys.path
        r = context_usage.context(cwd=cwd or os.getcwd(), transcript=transcript)
        tokens = r.get("tokens")
        if not isinstance(tokens, int) or isinstance(tokens, bool):
            why = r.get("why") or "no transcript found"
            return f"context: UNKNOWN / handoff_at {limit} ({why})"
    except Exception as e:  # noqa: BLE001 - status and orca-wait never fail on the context line
        return f"context: UNKNOWN / handoff_at {limit} (cannot read the transcript: {type(e).__name__})"
    if policy_error:
        return f"context: {tokens} tokens / handoff_at {limit} ({policy_error})"
    return f"context: {tokens} tokens / handoff_at {limit}" + ("  HANDOFF" if tokens >= limit else "")


def cmd_context(a, reg):
    """context [--cwd D] [--transcript F]: the context line of one session (a read-only report, exit 0)."""
    print(context_line(reg, a.cwd, a.transcript))
    return 0


COST_KEYS = ("in", "cached", "write", "out")


def checkout_branch(path):
    """The branch checked out in path, or None (detached, not a checkout)."""
    out, rc = git(path, "symbolic-ref", "--short", "-q", "HEAD")
    return out if rc == 0 and out else None


def cost_label(plan, reg, path, branch, lead_canon):
    """Whose checkout path is: a task (its branch, or a child `<task branch>--*` by branch or directory name, any Orca
    prefix), else `run lead` (the plan file's checkout) or `integration` (the topic and its other children)."""
    if _canon(path) == lead_canon:
        return "run lead"
    name = os.path.basename(str(path).replace("\\", "/").rstrip("/"))
    for t in plan.get("tasks", []):
        if not isinstance(t, dict) or not t.get("repo") or not id_ok(t.get("id")):
            continue
        info = repo_info(plan, reg, t["repo"])
        if not info["worktrees"]:
            continue  # a no-worktree repo: every task is on the topic branch (counted as integration)
        tb = task_branch(plan, info, t)
        if branch and (branch == tb or branch.endswith("/" + tb) or tb + "--" in branch):
            return t["id"]
        if tb.replace("/", "-") + "--" in name:
            return t["id"]
    return "integration"


def cost_add(into, counts):
    for k in COST_KEYS:
        into[k] = into.get(k, 0) + int(counts.get(k) or 0)


def cost_value(model, counts, prices, weights):
    """(usd, weighted): usd when prices has the model, else weighted tokens by token_weights."""
    import context_usage  # noqa: E402
    price = prices.get(model) if model != "as_of" else None
    if isinstance(price, dict):
        return context_usage.usd(counts, price), None
    return None, context_usage.weighted(counts, weights or {})


def cost_text(counts, usd, weighted):
    tokens = " ".join(f"{k}={counts.get(k, 0)}" for k in COST_KEYS)
    return tokens + (f" -> ${usd:.2f}" if usd is not None else f" -> {round(weighted)} weighted tokens (no price)")


def plan_since(plan_path):
    """(datetime, iso) of the plan file's first commit (`git log --diff-filter=A`, oldest line) in its repo, else
    (None, None): the run lead's checkout also hosts sessions of earlier plans, which cost must not count."""
    import context_usage  # noqa: E402
    d = os.path.dirname(os.path.abspath(plan_path))
    out, rc = git(d, "log", "--diff-filter=A", "--format=%cI", "--", os.path.basename(plan_path))
    if rc != 0 or not out:
        return None, None
    iso = out.splitlines()[-1].strip()
    t = context_usage.parse_time(iso)
    return (t, iso) if t else (None, None)


def cmd_cost(a, reg):
    """cost <plan> [--json]: token usage per task and model over the transcripts of the plan's checkouts (the run lead's
    checkout plus plan_checkouts), USD where pipeline.models.prices has the model, else weighted tokens. Read-only."""
    import context_usage  # noqa: E402
    plan = read_plan(a.plan, reg)
    plan["_path"] = a.plan
    try:
        policy = model_policy.load_for_plan(reg, plan)
    except model_policy.PolicyError as e:
        die(str(e), 1)
    prices = policy.get("prices") or {}
    weights = policy.get("token_weights") or {}
    as_of = prices.get("as_of") if isinstance(prices.get("as_of"), str) else None
    plan_dir = os.path.dirname(os.path.abspath(a.plan))
    top, rc = git(plan_dir, "rev-parse", "--show-toplevel")
    lead = top if rc == 0 and top else plan_dir
    since, since_iso = plan_since(a.plan)
    checkouts = {_canon(lead): lead}
    for k, v in plan_checkouts(plan, reg).items():
        checkouts.setdefault(k, v)
    labels = ["run lead"] + [t["id"] for t in plan.get("tasks", []) if isinstance(t, dict) and id_ok(t.get("id"))]
    labels.append("integration")
    seen, rows, per_checkout = set(), {}, []
    for key in sorted(checkouts):
        path = checkouts[key]
        label = cost_label(plan, reg, path, checkout_branch(path), _canon(lead))
        files = []
        for f in list(context_usage.claude_transcripts(path)) + list(context_usage.codex_rollouts(path)):
            c = context_usage.canon(f)
            if c in seen:
                continue
            seen.add(c)
            files.append(f)
            for model, counts in (context_usage.usage(f, since) or {}).items():
                cost_add(rows.setdefault(label, {}).setdefault(model, {}), counts)
        per_checkout.append({"path": path, "label": label, "transcripts": len(files)})
    window = f"since {since_iso}" if since_iso else "since: all transcripts (plan file not committed)"
    note = window + "; " + ("prices as of " + as_of if as_of else "no price date") + \
        "; models without a price are shown as weighted tokens by token_weights (" + \
        " ".join(f"{k}={weights.get(k)}" for k in COST_KEYS if k in weights) + ")"
    tasks, models, total_usd, total_w = {}, {}, 0.0, 0.0
    for label in labels + sorted(set(rows) - set(labels)):
        for model in sorted(rows.get(label, {})):
            counts = rows[label][model]
            usd, w = cost_value(model, counts, prices, weights)
            tasks.setdefault(label, {})[model] = {**counts, "usd": usd, "weighted": w}
            cost_add(models.setdefault(model, {}), counts)
    for model, counts in models.items():
        usd, w = cost_value(model, counts, prices, weights)
        models[model] = {**counts, "usd": usd, "weighted": w}
        total_usd += usd or 0.0
        total_w += w or 0.0
    if a.json:
        print(json.dumps({"plan": plan.get("id"), "since": since_iso, "as_of": as_of, "token_weights": weights,
                          "note": note,
                          "checkouts": per_checkout, "tasks": tasks, "models": models,
                          "total": {"usd": round(total_usd, 6), "weighted": total_w}}, indent=2))
        return 0
    if not seen:
        print("cost: no transcripts for the plan's checkouts")
        return 0
    print(f"cost: plan {plan.get('id')}: {note}")
    for label, by_model in tasks.items():
        for model, v in by_model.items():
            print(f"cost: {label} {model} " + cost_text(v, v["usd"], v["weighted"]))
    for model in sorted(models):
        v = models[model]
        print(f"cost: total {model} " + cost_text(v, v["usd"], v["weighted"]))
    print(f"cost: total ${total_usd:.2f} + {round(total_w)} weighted tokens")
    return 0


def report_verdict_state(plan, reg, task, sha):
    """Verify's review and QA states at this exact SHA; reports never infer a PASS from another commit."""
    states = []
    fingerprint = scope_fingerprint(plan, reg, task)
    def matches(rec):
        return isinstance(rec, dict) and rec.get("sha") == sha and rec.get("fingerprint") == fingerprint
    for phase in ("review", "qa"):
        rec = fstate.read_json(verdict_file(plan, task, phase))
        if not matches(rec):
            pattern = glob.escape(candidate_file(plan, task, phase, sha, ""))[:-len(".json")] + "*.json"
            kept = [v for p in glob.glob(pattern) if matches(v := fstate.read_json(p))]
            rec = max(kept, key=lambda v: (str(v.get("timestamp") or ""),
                                          v.get("state") in ("FAIL", "BLOCKED")), default=None)
        if rec:
            states.append(rec.get("state"))
    if "FAIL" in states:
        return "FAIL"
    if "BLOCKED" in states or fail_rounds(plan, task)["blocked"]:
        return "BLOCKED"
    return "PASS" if states == ["PASS", "PASS"] else "NOT_RUN"


def report_status_line(plan, task, state, sha, body):
    """One line, at most 200 characters; reserve the suffix before shortening its summary."""
    prefix, suffix = f"{plan['id']}/{task} {state} @{sha[:10]}: ", " (details: status)"
    room = LEAD_REPORT_SUMMARY - len(prefix) - len(suffix)
    if room < 0:  # exceptionally long ids: keep the state, SHA and details suffix within the same hard cap
        tail = f" {state} @{sha[:10]}: "
        prefix = f"{plan['id']}/{task}"[:max(0, LEAD_REPORT_SUMMARY - len(tail) - len(suffix))] + tail
        room = 0
    summary = next((ln.strip() for ln in str(body).splitlines() if ln.strip()), "")
    if len(summary) > room:
        summary = summary[:room - 3].rstrip() + "..." if room >= 3 else summary[:room]
    return prefix + summary + suffix


def send_report(plan, task, state, sha, body, explicit=None):
    """The durable report is already written. Send exactly one bounded status line, or print the fallback command."""
    addresses = report_addresses(plan)
    if explicit is not None:
        dest = run_id(explicit)
    elif task == "run-lead":
        dest = run_id(addresses.get("owner"))
    elif task.startswith("integration:"):
        dest = run_id(addresses.get("run_lead"))
    else:
        dest = run_id(addresses["tasks"].get(task)) or run_id(addresses.get("run_lead"))
    line = report_status_line(plan, task, state, sha, body)
    argv = orca_cmd.send_message(f"run:{dest or '<run id>'}", f"{plan['id']}/{task} {state}", line)
    if not dest or not shutil.which("orca"):
        why = "no Orca run address" if not dest else "orca is not on PATH"
        print(f"report: not sent ({why}): {orca_cmd.quote(argv)}")
        return 0
    ok, why = send_orca(argv)
    if not ok:
        print(f"report: send failed: {why}")
        return 1
    print(f"sent: {line}")
    return 0


def cmd_report(a, reg):
    """Record a task, integration, run-lead or subtask report before optionally sending its one-line status."""
    plan = read_plan(a.plan, reg)
    plan["_path"] = a.plan
    if a.to is not None and not a.send:
        die("--to goes with --send")
    if a.to is not None and not run_id(a.to):
        die("--to needs a non-empty Orca run id")
    task = None
    if a.task.startswith("integration:"):
        key = a.task.split(":", 1)[1]
        if key not in (plan.get("repos") or {}) and not any(t.get("repo") == key for t in plan.get("tasks", [])):
            die(f"no repo {key} in the plan")
    elif a.task == "run-lead":
        key = next(iter(plan.get("repos") or {}), None)
        if key is None:
            key = next((t.get("repo") for t in plan.get("tasks", []) if t.get("repo")), None)
        if key is None:
            die("run-lead report needs a plan repo")
    else:
        task = find_task(plan, a.task)
        key = task["repo"]
    if a.subtask is not None and task is None:
        die("--subtask goes only with a plan task")
    if a.subtask is not None and not re.fullmatch(r"[A-Za-z0-9][A-Za-z0-9_.-]*", a.subtask):
        die("--subtask must match ^[A-Za-z0-9][A-Za-z0-9_.-]*$")
    if a.body is not None:
        body = a.body
    else:
        try:
            with open(a.body_file, encoding="utf-8", errors="replace") as fh:
                body = fh.read()
        except OSError as e:
            die(f"--body-file {a.body_file}: {e.strerror or e}")
    if not body.strip():
        die("the report body is empty")
    if len(a.sha) < 7 or any(c not in "0123456789abcdef" for c in a.sha.lower()):
        die("--sha must be a commit id")
    full, rc = git(repo_info(plan, reg, key)["path"] or ".", "rev-parse", "--verify", "--quiet", a.sha + "^{commit}")
    if rc != 0 or not full:
        die(f"--sha {a.sha} is not a commit of repo {key}")
    rec = {"plan": plan.get("id"), "task": a.task, "sha": full, "at": now_utc(), "summary": lead_report_summary(body),
           "body": body}
    if a.subtask:
        rec["subtask"] = a.subtask
    if a.state:
        rec["state"] = a.state
    path = subtask_report_file(plan, a.task, a.subtask) if a.subtask else lead_report_file(plan, a.task)
    fstate.write_json(path, rec, indent=2)
    label = f"subtask report for {a.task}/{a.subtask}" if a.subtask else f"lead report for {a.task}"
    print(f"recorded {label} at {full[:10]}: {path}")
    if not a.send:
        return 0
    state = a.state or (report_verdict_state(plan, reg, a.task, full) if task else "NOT_RUN")
    return send_report(plan, a.task, state, full, body, a.to)


def send_orca(argv):
    """Run one `orca orchestration send` argv: (ok, one-line why). Never raises."""
    exe = shutil.which("orca")
    if not exe:
        return False, "orca is not on PATH"
    try:
        r = subprocess.run([exe] + list(argv[1:]), capture_output=True, text=True, timeout=60, encoding="utf-8",
                           errors="replace", stdin=subprocess.DEVNULL)
    except (OSError, subprocess.SubprocessError) as e:
        why = str(e)
    else:
        try:
            data = json.loads(r.stdout or "")
        except ValueError:
            data = None
        if r.returncode == 0 and data is not None and not (isinstance(data, dict) and data.get("ok") is False):
            return True, ""
        if r.returncode != 0:
            why = f"exit {r.returncode}: " + ((r.stderr or "").strip() or (r.stdout or "").strip() or "no output")
        elif data is None:
            why = "stdout is not JSON: " + ((r.stdout or "").strip() or "empty")
        else:
            err = data.get("error")
            why = "ok false: " + (json.dumps(err) if err is not None else (r.stdout or "").strip())
    return False, " ".join(why.split())[:200]


def cmd_sync(a, reg):
    """Tell each stacked dependent of a task that its dependency moved: print the merge command, record
    <dependent>__sync.json (status shows it until the dependent's HEAD contains the SHA) and with --send nudge its lead
    through Orca. Exit 0, 1 when a send failed, 2 usage."""
    plan = read_plan(a.plan, reg)
    plan["_path"] = a.plan
    return sync_dependents(plan, reg, a.task, a.send)


def cmd_integrate(a, reg):
    plan = read_plan(a.plan, reg)
    plan["_path"] = a.plan
    helpers = SimpleNamespace(git=git, repo_info=repo_info, find_task=find_task, task_branch=task_branch,
                              task_status=task_status, serial_count=serial_count, verdict_of=verdict_of,
                              verdict_dir=verdict_dir, safe_name=safe_name, lead_report_file=lead_report_file,
                              subtask_failures=subtask_failures, worktree_for=worktree_for, is_ancestor=is_ancestor,
                              now_utc=now_utc, sync_dependents=sync_dependents, xs_plan=pr.xs_plan, die=die)
    return pipeline_integrate.run(a, plan, reg, helpers)


def sync_dependents(plan, reg, dep_id, send):
    """The sync verb's shared body: print and record stacked-dependent updates, optionally send them."""
    if dep_id.startswith("integration:"):
        die("sync is per plan task: --task <id>")
    dep = find_task(plan, dep_id)
    did = dep["id"]
    info = repo_info(plan, reg, dep["repo"])
    path = info["path"]
    dbranch = task_branch(plan, info, dep)
    sha = git(path, "rev-parse", "--verify", "--quiet", f"refs/heads/{dbranch}")[0] if path else None
    ref = dbranch
    if not sha:
        rv = verdict_of(plan, reg, did, "review")[0]
        if rv and rv.get("state") == "PASS":
            ref = sha = rv["sha"]
    if not sha:
        print(f"sync: {did} has no task branch and no review PASS: nothing to sync")
        return 0
    print(f"sync: {did} at {sha[:10]} ({ref})")
    deps = stacked_dependents(plan, reg, did)
    if not deps:
        print(f"sync: no stacked dependent of {did}")
        return 0
    rc, ids = 0, False  # ids: the Orca worktree ids, read once and only when a dependent has no orca_run
    for t in deps:
        tid = t["id"]
        tinfo = repo_info(plan, reg, t["repo"])
        tpath = tinfo["path"]
        tbranch = task_branch(plan, tinfo, t)
        head = git(tpath, "rev-parse", "--verify", "--quiet", f"refs/heads/{tbranch}")[0] or ""
        wt = worktree_for(tpath, tbranch)[0]
        if is_ancestor(tpath, sha, head):
            print(f"{tid}: up to date (HEAD {head[:10]} contains {did}@{sha[:10]})")
            if os.path.exists(sync_file(plan, tid)):
                try:
                    os.remove(sync_file(plan, tid))
                except OSError as e:
                    print(f"factory-pipeline: could not remove {sync_file(plan, tid)}: {e.strerror or e}", file=sys.stderr)
            continue
        cmd = orca_cmd.quote(["git", "-C", wt, "merge", ref] if wt else ["git", "merge", ref])
        run = t.get("orca_run").strip() if isinstance(t.get("orca_run"), str) else ""
        run = run[len("run:"):].strip() if run.startswith("run:") else run
        to = f"run:{run}" if run else None
        if not to and wt:
            if ids is False:
                ids = orca_worktree_ids()
            if ids and ids.get(norm_wt(wt)):
                to = f"@worktree:{ids[norm_wt(wt)]}"
        subject = f"sync: {did} moved to {sha[:10]}"
        print(f"{tid}: {did} moved to {sha[:10]}, not in HEAD {head[:10]}: {cmd}")
        argv = orca_cmd.send_message(to, subject, cmd) if to else None
        if argv:
            print(f"  send: {orca_cmd.quote(argv)}")
        else:
            print(f"  no Orca address for {tid} (no task orca_run, no Orca worktree record): pass the command to its lead")
        sent = False
        if send and argv:
            if shutil.which("orca") is None:
                print("  not sent: orca is not on PATH")
            else:
                sent, why = send_orca(argv)
                if sent:
                    print(f"  sent to {to}")
                else:
                    print(f"  send FAILED ({to}): {why}")
                    rc = 1
        # the durable signal, with or without --send: a message is only a nudge
        fstate.write_json(sync_file(plan, tid), {"plan": plan.get("id"), "task": tid, "dep": did, "ref": ref, "sha": sha,
                                                 "command": cmd, "to": to, "sent": sent, "at": now_utc()}, indent=2)
    return rc


NUDGE_POINTER = re.compile(r"Read your task spec at\s+(\S.*?\.md)")
NUDGE_POINTER_JOINED = re.compile(r"Read your task spec at\s*(\S.*?\.md)")  # the "".join text has no space after "at"
# what a composer line may show before the prompt besides whitespace: > and | and the Unicode prompt and box marks
# U+203A, U+276F, U+00BB, U+2502, U+2503
NUDGE_COMPOSER_MARKERS = ">›❯»│┃|"
NUDGE_RULE_CHARS = "─━═"
NUDGE_ACTIVITY = re.compile(r"^[●✻⎿]|Ran \d+ shell command|Read \d+ file")


def nudge_rule_line(line):
    """Whether a stripped screen line is a horizontal composer rule."""
    return len(line) >= 20 and all(c in NUDGE_RULE_CHARS for c in line)


def nudge_spec(plan, tail):
    """The spec file of this plan that a terminal screen's start-prompt pointer names, or None. `tail` is the screen's
    lines; each is stripped (Orca indents a wrapped line). The pointer is searched in the lines joined by newline and by a
    space (it wraps after `at`) and, for a path that itself wraps, joined with nothing. A match counts only on a composer
    line: the text before `Read your task spec at` on the screen line where the match starts is empty or only composer
    markers (whitespace and NUDGE_COMPOSER_MARKERS). When rules are present, the line must also be below the last-but-one
    rule (or the sole rule). Activity on a line after the pointer's end indicates submission. An echoed command that
    carries the pointer is no pointer; the search continues until a counting match names an existing file inside
    <verdict dir>/specs/."""
    stripped = [str(ln).strip() for ln in tail]
    rules = [i for i, ln in enumerate(stripped) if nudge_rule_line(ln)]
    region_start = rules[-2 if len(rules) >= 2 else -1] + 1 if rules else 0
    specs_dir = os.path.normcase(os.path.realpath(os.path.join(verdict_dir(plan), "specs")))
    for sep, rx in (("\n", NUDGE_POINTER), (" ", NUDGE_POINTER), ("", NUDGE_POINTER_JOINED)):
        text = sep.join(stripped)
        starts, pos = [], 0
        for ln in stripped:  # the offset of each stripped line in the joined text
            starts.append(pos)
            pos += len(ln) + len(sep)
        m = rx.search(text)
        while m:
            i = bisect.bisect_right(starts, m.start()) - 1
            end = bisect.bisect_right(starts, m.end() - 1) - 1
            prefix = stripped[i][:m.start() - starts[i]]
            if (i >= region_start and all(c.isspace() or c in NUDGE_COMPOSER_MARKERS for c in prefix)
                    and not any(NUDGE_ACTIVITY.search(ln) for ln in stripped[end + 1:])):
                path = m.group(1).strip()
                real = os.path.normcase(os.path.realpath(path))
                if real.startswith(specs_dir + os.sep) and os.path.isfile(path):
                    return path
            m = rx.search(text, m.start() + 1)
    return None


def orca_json(argv, timeout=60):
    """(result dict or None, why): run one read-only orca argv and return the JSON `result` of its stdout. Never raises."""
    exe = shutil.which("orca")
    if not exe:
        return None, "orca is not on PATH"
    try:
        r = subprocess.run([exe] + list(argv[1:]), capture_output=True, text=True, timeout=timeout, encoding="utf-8",
                           errors="replace", stdin=subprocess.DEVNULL)
        if r.returncode != 0:
            return None, f"exit {r.returncode}: " + " ".join(((r.stderr or "").strip() or (r.stdout or "").strip()
                                                            or "no output").split())[:200]
        data = json.loads(r.stdout or "")
    except (OSError, subprocess.SubprocessError, ValueError) as e:
        return None, " ".join(str(e).split())[:200]
    res = data.get("result") if isinstance(data, dict) and data.get("ok") is not False else None
    return (res, "") if isinstance(res, dict) else (None, "unexpected JSON")


def cmd_nudge(a, reg):
    """Find start prompts that stayed unsubmitted (see the module docstring) and with --send press Enter once per spec.
    Exit 0, 1 when a send failed, 2 usage."""
    plan = read_plan(a.plan, reg)
    plan["_path"] = a.plan
    if a.task and a.task.startswith("integration:"):
        die("nudge is per plan task: --task <id>")
    tasks = [find_task(plan, a.task)] if a.task else list(plan.get("tasks", []))
    if a.idle < 0:
        die("--idle must be 0 or more seconds")
    if a.stall < 0:
        die("--stall must be 0 or more seconds")
    why = "orca is not on PATH" if shutil.which("orca") is None else (
        None if orca_cmd.orca_reachable() else "the Orca runtime is not reachable")
    if why:
        print(f"nudge: Orca is not available ({why}): nothing to check")
        return 0
    rc = 0
    for t in tasks:
        tid = t["id"]
        info = repo_info(plan, reg, t["repo"])
        branch = task_branch(plan, info, t)
        wt = worktree_for(info["path"], branch)[0] if info["path"] else None
        if not wt:
            print(f"{tid}: no task worktree (no live session)")
            continue
        res, why = orca_json(orca_cmd.terminal_list(wt))
        rows = [r for r in (res or {}).get("terminals", []) if isinstance(r, dict)
                and norm_wt(r.get("worktreePath")) == norm_wt(wt)] if isinstance(
            (res or {}).get("terminals"), list) else []
        if res is None:
            print(f"{tid}: terminal list failed ({why}): no opinion")
            continue
        if not rows:
            print(f"{tid}: no Orca terminal in {wt}")
            continue
        rec = fstate.read_json(nudge_file(plan, tid))
        nudges = [e for e in rec.get("nudges", []) if isinstance(e, dict)] if isinstance(rec, dict) and isinstance(
            rec.get("nudges"), list) else []
        changed = False
        for row in rows:
            handle = str(row.get("handle") or "?")
            last = row.get("lastOutputAt")
            try:
                idle = (int(time.time() - float(last) / 1000) if isinstance(last, (int, float, str))
                        and not isinstance(last, bool) else None)
            except ValueError:
                idle = None
            head = f"{tid}  {handle}  idle {'?' if idle is None else idle}s"
            screen, why = orca_json(orca_cmd.terminal_read(handle))
            term = (screen or {}).get("terminal")
            tail = term.get("tail") if isinstance(term, dict) else None
            if not isinstance(tail, list):
                print(f"{head}  ok  screen unreadable (no opinion)")
                continue
            spec = nudge_spec(plan, tail)
            if not spec:
                print(f"{head}  ok  no start-prompt pointer on screen")
                continue
            if idle is None:
                print(f"{head}  ok  no lastOutputAt (no opinion)")
                continue
            if idle < a.idle:
                print(f"{head}  ok  recent output ({idle}s < {a.idle}s)")
                continue
            try:
                since = os.path.getmtime(spec)
            except OSError:
                print(f"{head}  ok  spec file unreadable (no opinion)")
                continue
            # an implement spec counts only its own subtask's progress: the lead commits subtask work and sibling
            # implementers report, so task-level progress never proves this session started
            progress = (implement_progress_since(plan, reg, t, spec, since)
                        if implement_spec_name(tid).fullmatch(os.path.basename(spec))
                        else task_progress_since(plan, reg, t, since))
            if progress:
                print(f"{head}  ok  progress since the spec was written: {progress}")
                continue
            real = os.path.normcase(os.path.realpath(spec))
            prior = next((e for e in nudges if os.path.normcase(os.path.realpath(str(e.get("spec") or ""))) == real), None)
            if prior:
                print(f"{head}  STUCK  nudged, still stuck: relaunch the session (nudged at {prior.get('at', '?')})")
                if a.send:
                    prior["still_stuck"], prior["checked_at"], changed = True, now_utc(), True
                continue
            print(f"{head}  STUCK  start prompt not submitted (spec {spec})")
            print(f"  send: orca terminal send --terminal {shlex.quote(handle)} --text $'\\r'")
            if a.send:
                # cmd.exe drops a bare carriage return argument: through a .cmd/.bat shim the send would lose its text
                shim = os.path.splitext(shutil.which("orca") or "")[1].lower() in (".cmd", ".bat")
                sent, why = ((False, "orca resolves to a batch shim, which drops the CR argument: run the send command "
                              "above by hand") if shim else send_orca(orca_cmd.terminal_send(handle)))
                if sent:
                    print(f"  sent CR to {handle}")
                    stamp = now_utc()
                    nudges.append({"spec": os.path.abspath(spec), "handle": handle, "at": stamp, "checked_at": stamp,
                                   "still_stuck": False})
                    changed = True
                else:
                    print(f"  send FAILED ({handle}): {why}")
                    rc = 1
        if changed:
            fstate.write_json(nudge_file(plan, tid), {"plan": plan.get("id"), "task": tid, "nudges": nudges}, indent=2)
    stalled_workers(orca_runs({"tasks": tasks}, a.orca_run), a.stall)
    return rc


NUDGE_TURN_UNOBSERVED = re.compile(r"turn[ _-]?start[ _-]?(?:was[ _-]?)?(?:not[ _-]?observed|unobserved)|turn_unobserved",
                                   re.I)


def worker_turn_unobserved(worker):
    """Whether a worker-show `worker` record says its turn never started: the last dispatch_input effect has state
    `turn_unobserved` (a later dispatch_input state such as `accepted` clears it), or lastError says the turn start was
    not observed and no dispatch_input effect has another state."""
    effects = worker.get("effects") if isinstance(worker.get("effects"), list) else []
    states = [str(e.get("state") or "") for e in effects if isinstance(e, dict) and e.get("kind") == "dispatch_input"]
    last = states[-1] if states else None
    if last == "turn_unobserved":
        return True
    err = worker.get("lastError")
    text = json.dumps(err) if isinstance(err, (dict, list)) else str(err or "")
    return last is None and bool(NUDGE_TURN_UNOBSERVED.search(text))


def stalled_workers(runs, stall):
    """Print one row per running (not settled, not released) worker of each Orca Run: STALLED when its agent terminal
    has been silent for at least `stall` seconds and no human prompt holds it, with the re-dispatch advice. Read-only:
    worker-list, worker-show and terminal list only; nothing is sent or written for a STALLED row."""
    if not runs:
        print("nudge: no Orca Run named (task orca_run or --orca-run): stalled workers not checked")
        return
    terminals = {}  # worktree path -> terminal rows (or None when the list failed), one list call per worktree
    for run in runs:
        workers, why, _ = orca_workers(run)
        if workers is None:
            print(f"{run}: worker-list failed ({why}): stalled workers not checked (no opinion)")
            continue
        for w in workers:
            if worker_settled(w) or worker_released(w):
                continue
            did = str(w.get("dispatchId") or "?")
            head = f"{run}  {did}"
            show, why = orca_json(["orca", "orchestration", "worker-show", "--dispatch", did, "--full", "--json"])
            if show is None:
                print(f"{head}  idle ?s  ok  worker-show failed ({why}) (no opinion)")
                continue
            worker = show.get("worker") if isinstance(show.get("worker"), dict) else {}
            obs = show.get("observation") if isinstance(show.get("observation"), dict) else {}
            if obs.get("agentWait") is not None:
                print(f"{head}  idle ?s  ok  waiting on a human")
                continue
            handle = str(w.get("agentTerminalHandle") or worker.get("agentTerminalHandle") or "")
            wid = str(worker.get("worktreeId") or "")
            path = wid.partition("::")[2] if "::" in wid else (wid or _worker_checkout(w))
            if not handle or not path:
                print(f"{head}  idle ?s  ok  no agent terminal or worktree (no opinion)")
                continue
            if norm_wt(path) not in terminals:
                res, _ = orca_json(orca_cmd.terminal_list(path))
                rows = (res or {}).get("terminals")
                terminals[norm_wt(path)] = [r for r in rows if isinstance(r, dict)] if isinstance(rows, list) else None
            rows = terminals[norm_wt(path)]
            if rows is None:
                print(f"{head}  idle ?s  ok  terminal list failed (no opinion)")
                continue
            row = next((r for r in rows if str(r.get("handle") or "") == handle), None)
            last = (row or {}).get("lastOutputAt")
            try:
                idle = (int(time.time() - float(last) / 1000) if isinstance(last, (int, float, str))
                        and not isinstance(last, bool) else None)
            except ValueError:
                idle = None
            if idle is None:
                print(f"{head}  idle ?s  ok  no lastOutputAt for {handle} (no opinion)")
                continue
            if idle < stall:
                print(f"{head}  idle {idle}s  ok  active ({idle}s < {stall}s)")
                continue
            reason = "no turn start" if worker_turn_unobserved(worker) else "turn ended without worker_done"
            print(f"{head}  idle {idle}s  STALLED  {reason}")
            print(f"  re-dispatch: check `{orca_cmd.quote(['orca', 'terminal', 'read', '--terminal', handle])}`, then "
                  f"`{orca_cmd.quote(['orca', 'orchestration', 'worker-stop', '--dispatch', did])}` and dispatch a fresh "
                  f"session (factory-pipeline.py dispatch ... --phase <same phase>); release it with "
                  f"`{orca_cmd.quote(['orca', 'orchestration', 'worker-release', '--dispatch', did])}`")


def cmd_agents(a, reg):
    plan = read_plan(a.plan, reg)
    pipe = settings(reg)
    agent = a.down or a.up
    if agent and agent not in pipe["agents"]:
        die("unknown agent " + agent)
    if agent:
        pr.mark(plan, agent, a.reason if a.down else None)
    out = pr.available(pipe, plan)
    # warning only: hook trust never changes availability (docs/codex.md "Hooks trust prompt")
    trust = pr.codex_hooks_trust(hook_trust_checkouts(plan, reg)) if "codex" in pipe["agents"] else None
    if a.json:
        if trust is not None and isinstance(out.get("codex"), dict):
            # under the codex entry, so every top-level value stays an agent; copies, never the memoized table
            out = dict(out, codex=dict(out["codex"], codex_hooks_trust=trust))
        print(json.dumps(out, indent=2))
    else:
        for agent, state in out.items():
            print(f"{agent}: {'available' if state['available'] else 'unavailable'} ({state['why']})")
        for row in trust or ():
            print(f"codex hooks: {row['state']} in {row['checkout']}: {row['note']}")
    return 0


def hook_trust_checkouts(plan, reg):
    """The directories where the plan's Codex sessions start, for the hook-trust warning of `agents`: the main
    checkout of each plan repo (plan.repos keys, then task repos, in plan order), then every plan checkout of
    `plan_checkouts` (task worktrees, the integration checkout and their Orca children). A repo whose path cannot be
    resolved is skipped: this only feeds read-only warnings."""
    keys = list(plan.get("repos") or {})
    keys += [t["repo"] for t in plan.get("tasks", []) if isinstance(t, dict) and isinstance(t.get("repo"), str)]
    out = []
    for key in dict.fromkeys(keys):
        try:
            with contextlib.redirect_stderr(io.StringIO()):  # repo_info dies on an unresolvable path: skip it quietly
                path = repo_info(plan, reg, key)["path"]
        except SystemExit:
            continue
        if path and os.path.isdir(path):
            out.append(path)
    try:
        with contextlib.redirect_stderr(io.StringIO()):
            out += list(plan_checkouts(plan, reg).values())
    except SystemExit:
        pass
    seen, rows = set(), []
    for path in out:
        if _canon(path) not in seen:
            seen.add(_canon(path))
            rows.append(path)
    return rows


def main():
    ap = argparse.ArgumentParser(prog="factory-pipeline.py", description=__doc__.split("\n")[0])
    ap.add_argument("--registry", default=os.environ.get("RPG_FACTORY_PIPELINE_REGISTRY", os.path.join(ROOT, "registry.json")))
    # the same option after the verb; SUPPRESS keeps the top-level value unless it is given there (and then it wins)
    common = argparse.ArgumentParser(add_help=False)
    common.add_argument("--registry", default=argparse.SUPPRESS)
    sub = ap.add_subparsers(dest="cmd", required=True)
    t = sub.add_parser("tier", parents=[common])
    t.add_argument("--json", action="store_true")
    t.add_argument("--context-json")
    t.add_argument("--plan")
    t.add_argument("--repo")
    t.add_argument("--paths", nargs="+")
    t.add_argument("rest", nargs=argparse.REMAINDER)
    p = sub.add_parser("validate", parents=[common])
    p.add_argument("plan")
    p.add_argument("--json", action="store_true")
    pe = sub.add_parser("plan-edit", parents=[common])
    pe.add_argument("plan")
    pe.add_argument("--from", dest="from_file", required=True, metavar="COPY")
    pe.add_argument("--commit", action="store_true")
    pe.add_argument("--message")
    sp = sub.add_parser("subplan", parents=[common])
    sp.add_argument("action", choices=("validate",))
    sp.add_argument("subplan")
    sp.add_argument("--plan")
    sp.add_argument("--json", action="store_true")
    for name in ("planner", "dispatch"):
        d = sub.add_parser(name, parents=[common])
        if name == "dispatch":
            d.add_argument("plan")
            d.add_argument("--task")
            d.add_argument("--phase", required=True, choices=("lead", "implement", "review", "qa", "verify", "integrate", "run-lead"))
            d.add_argument("--sha")
            d.add_argument("--paths", nargs="+")
            d.add_argument("--report-to")
            d.add_argument("--resume", action="store_true")
            d.add_argument("--placement", choices=PLACEMENTS)
            d.add_argument("--subplan")
            d.add_argument("--subtask")
            d.add_argument("--suite-warn", type=suite_warn_arg, default=SUITE_WARN, metavar="N")
            d.add_argument("--note", action="append", default=[], metavar="TEXT")
            d.add_argument("--note-file", action="append", default=[], metavar="FILE")
            d.add_argument("--orca-run", metavar="RUN_ID")
            d.add_argument("--step", choices=sorted({s for v in DISPATCH_STEPS.values() for s in v}),
                           help="the step route of the session: implement mechanical|impl|impl-risk|ui-draft, "
                                "review and verify review|ui-review, qa qa|qa-risk, integrate integrate (wins over the fix round and the "
                                "task's `step`)")
            d.add_argument("--fix-round", type=int, metavar="N",
                           help="implement only, N 0-2: the fix round (fix-N step) instead of the task's FAIL count; "
                                "also overrides the BLOCKED refusal after the third FAIL")
        else:
            d.add_argument("--request", required=True)
        d.add_argument("--runner", choices=("orca", "agent", "print"), default=None)
        d.add_argument("--orca-unavailable", metavar="REASON")
        d.add_argument("--agent")
        d.add_argument("--grade", choices=model_policy.GRADES)
        d.add_argument("--model", metavar="ID")
        d.add_argument("--effort", metavar="LEVEL")
    v = sub.add_parser("verdict", parents=[common])
    v.add_argument("plan")
    v.add_argument("--task", required=True)
    v.add_argument("--phase", required=True, choices=("review", "qa", "verify"))
    v.add_argument("--sha", required=True)
    v.add_argument("--by", required=True)
    v.add_argument("--state", required=True)
    v.add_argument("--report")
    v.add_argument("--note")
    v.add_argument("--failed-suites")
    v.add_argument("--failed-at", choices=("review", "qa"),
                   help="--phase verify --state FAIL: `review` = the review blocked and no test ran (no QA record)")
    v.add_argument("--implementer")
    v.add_argument("--subtask")
    v.add_argument("--subplan")
    v.add_argument("--fallback", metavar="'AGENT unavailable'",
                   help="review only: the paired reviewer that was unavailable (not the replacement that reviewed), e.g. "
                        "--fallback 'codex unavailable' --by claude --note TEXT when codex was down and claude reviewed")
    ag = sub.add_parser("agents", parents=[common])
    ag.add_argument("plan")
    change = ag.add_mutually_exclusive_group()
    change.add_argument("--down")
    change.add_argument("--up")
    ag.add_argument("--reason", default="")
    ag.add_argument("--json", action="store_true")
    v.add_argument("--model", metavar="ID")
    v.add_argument("--effort", metavar="LEVEL")
    rp = sub.add_parser("report", parents=[common])
    rp.add_argument("plan")
    rp.add_argument("--task", required=True)
    rp.add_argument("--subtask")
    rp.add_argument("--sha", required=True)
    rp.add_argument("--state", choices=("PASS", "FAIL", "NOT_RUN", "BLOCKED", "INTEGRATED"))
    rp.add_argument("--send", action="store_true")
    rp.add_argument("--to", metavar="RUN_ID")
    body = rp.add_mutually_exclusive_group(required=True)
    body.add_argument("--body")
    body.add_argument("--body-file")
    sy = sub.add_parser("sync", parents=[common])
    sy.add_argument("plan")
    sy.add_argument("--task", required=True)
    sy.add_argument("--send", action="store_true")
    it = sub.add_parser("integrate", parents=[common])
    it.add_argument("plan")
    mode = it.add_mutually_exclusive_group(required=True)
    mode.add_argument("--task")
    mode.add_argument("--lock-only", action="store_true")
    it.add_argument("--repo")
    it.add_argument("--holder", default="run-lead")
    it.add_argument("--dry-run", action="store_true")
    it.add_argument("--no-wait", action="store_true")
    it.add_argument("--timeout", type=float, default=600, metavar="SECONDS")
    it.add_argument("--send", action="store_true")
    nu = sub.add_parser("nudge", parents=[common])
    nu.add_argument("plan")
    nu.add_argument("--task")
    nu.add_argument("--idle", type=int, default=120, metavar="SECONDS")
    nu.add_argument("--stall", type=int, default=900, metavar="SECONDS")
    nu.add_argument("--orca-run", action="append", default=[], metavar="RUN_ID")
    nu.add_argument("--send", action="store_true")
    st = sub.add_parser("status", parents=[common])
    st.add_argument("plan")
    st.add_argument("--json", action="store_true")
    st.add_argument("--brief", action="store_true")
    st.add_argument("--orca-run", action="append", default=[], metavar="RUN_ID")
    bd = sub.add_parser("board", parents=[common], help="read-only board of recorded pipeline plans")
    bd.add_argument("--json", action="store_true")
    bd.add_argument("--all", action="store_true")
    c = sub.add_parser("cleanup", parents=[common])
    c.add_argument("plan")
    c.add_argument("--json", action="store_true")
    c.add_argument("--after-merge", action="store_true")
    c.add_argument("--orca-run", action="append", default=[], metavar="RUN_ID")
    ow = sub.add_parser("orca-wait", parents=[common])
    ow.add_argument("--worktree", required=True, metavar="PATH")
    ow.add_argument("--gone", action="store_true")
    ow.add_argument("--timeout", type=float, default=60.0, metavar="SECONDS")
    ow.add_argument("--interval", type=float, default=2.0, metavar="SECONDS")
    cx = sub.add_parser("context", parents=[common],
                        help="the context tokens of a session's last turn against pipeline.models.lead.handoff_at")
    cx.add_argument("--cwd", metavar="D", help="the session's working directory (default: the current directory)")
    cx.add_argument("--transcript", metavar="F", help="read this transcript (Claude Code JSONL or Codex rollout)")
    co = sub.add_parser("cost", parents=[common],
                        help="token usage per task and model over the transcripts of the plan's checkouts")
    co.add_argument("plan")
    co.add_argument("--json", action="store_true")
    ro = sub.add_parser("routing", parents=[common],
                        help="check the step routes (registry plus personal files, or one dev-flow routing file) or "
                             "show each step's resolved entry")
    ro.add_argument("action", choices=("check", "show"))
    ro.add_argument("--file", metavar="F", help="one dev-flow routing file, validated over the registry alone")
    ro.add_argument("--plan", metavar="P", help="show: the plan's availability marks and model_scope_widen")
    g = sub.add_parser("gate", parents=[common])
    g.add_argument("plan")
    g.add_argument("--allow-same-model", action="store_true")
    g.add_argument("--no-run-checks", action="store_true")
    g.add_argument("--json", action="store_true")
    a, extra = ap.parse_known_args()
    # The lock-only command starts after --; its flags must never become pipeline options.
    if a.cmd == "integrate":
        a.command = extra[1:] if extra[:1] == ["--"] else []
        if extra and extra[:1] != ["--"]:
            ap.error("unrecognized arguments: " + " ".join(extra))
    elif extra:
        ap.error("unrecognized arguments: " + " ".join(extra))
    if a.cmd == "tier" and a.rest[:1] == ["--"]:
        a.rest = a.rest[1:]
    elif a.cmd == "tier" and a.rest and not a.rest[0].startswith("-"):
        # `tier <plan.json>` once reached factory-context.sh as an unknown argument; tier takes no positional
        die(f"tier takes no positional argument ({a.rest[0]}). Forms: `tier --plan <plan.json> --repo <key> --paths <files>` "
            "(a plan repo key) or `tier -- --repo <key> --paths <files>` (the routing snapshot of a registry repo)")
    reg = load_registry(a.registry)
    if getattr(a, "agent", None) and a.agent not in settings(reg)["agents"]:
        die(f"--agent must be one of {', '.join(settings(reg)['agents'])}")
    global _GIT_MEMO_ON
    _GIT_MEMO_ON = True  # memoize rev-parse / worktree list for this verb only
    try:
        return {"agents": cmd_agents, "tier": cmd_tier, "validate": cmd_validate, "plan-edit": cmd_plan_edit, "planner": cmd_planner,
                "dispatch": cmd_dispatch, "subplan": cmd_subplan, "verdict": cmd_verdict, "gate": cmd_gate, "cleanup": cmd_cleanup,
                "status": cmd_status, "board": cmd_board, "report": cmd_report, "sync": cmd_sync, "integrate": cmd_integrate, "nudge": cmd_nudge,
                "orca-wait": cmd_orca_wait, "routing": cmd_routing, "context": cmd_context, "cost": cmd_cost}[a.cmd](a, reg)
    finally:
        _GIT_MEMO_ON = False
        _GIT_MEMO.clear()


if __name__ == "__main__":
    for _stream in (sys.stdout, sys.stderr):
        if hasattr(_stream, "reconfigure"):
            _stream.reconfigure(encoding="utf-8", errors="replace")
    sys.exit(main())
