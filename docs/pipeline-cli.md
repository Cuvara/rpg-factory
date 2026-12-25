# Delivery pipeline CLI

Command forms and flag rules of `scripts/factory-pipeline.py`. The policy they implement is
`skills/delivery/references/delivery.md` (section 10); this file holds only the CLI details that policy points to.
Run the script as `python3 -B ${CLAUDE_PLUGIN_ROOT}/scripts/factory-pipeline.py <verb>`; `--registry none` (before or
after the verb) reads `skills/delivery/pipeline-defaults.json` instead of the registry `pipeline` block.

## tier and planner

- `tier -- --repo <key> --paths <files>` prints XS, S, M or L and the flow. An S task is still a one-task `plan.json`
  with its own task lead (the task worktree, or the main checkout of a no-worktree repo).
- XS applies only when every path is prose (`pipeline_route.prose_path`, see "dispatch" below), no path is a contract
  or generated path, and the change stays within `pipeline.tiers.XS` (`max_files`, `max_changed_lines`). All forms
  measure changed lines against the same `max_changed_lines`: the plain `tier -- <factory-context.sh args>` and
  `--context-json` forms, with a checkout, count `git diff --numstat` over the snapshot's files plus the lines of
  untracked ones, against the merge-base with `HEAD` of the repo's `branch_diff_base` (the branch scan), else of the
  `--base` of the args (`--paths` leaves `branch_diff_base` null, so `tier -- --repo <key> --paths <files> --base <b>`
  counts the committed lines since `<b>` too), else against `HEAD`. When `git merge-base <base> HEAD` fails, that
  repo is measured against `HEAD` and the basis says so (`HEAD (merge-base <base> HEAD failed)`), never silently; a
  base starting with `-` reaches git after `--end-of-options`. `tier --plan` counts the changed lines of the
  checkout, and the gate those of the committed diff. The output names what was measured:
  `changed lines: <n> (<basis>)`, or `changed lines: not measured (no checkout)`; `--json` carries `lines_basis`, and
  `changed_lines` only when something was measured.
  An XS task has no task lead, task worktree or implement session: the run lead itself edits and
  commits it on the plan `topic` branch, dispatches one cross-model review and runs the task tier command (delivery.md
  section 10 step 1). A plan tier XS is a one-task plan; a task tier XS may sit in a multi-task plan and follows the
  same flow.
- `tier --plan plan.json --repo <key> --paths <files>` is the form for `--registry none` and for repos the plan names
  by path: the repo is read from the plan's `repos` entry, not from the registry.
- `planner --request <text> --runner orca` starts the L-tier planner worker. Planning is read-only and runs in the
  run lead's checkout, never in a new worktree.

## validate and subplan validate

- `validate plan.json` prints OK when the owned paths of the tasks are disjoint (or the tasks depend on each other),
  there is no cycle, the waves resolve, a no-worktree repo has no worktree and never two tasks in one wave, and every
  reviewer is of another model than its implementer. It warns (never errors) when one wave shares an exclusive
  resource (queue those runs), when an explicit `implementer` against the "Which model" table has no `reason`, when 3
  or more tasks all use one model, when a task's `checks` or acceptance require a full run ("full runs belong to
  integration QA"), and when a task owns code or test paths (not only prose) but its `checks` name no test suite
  ("checks name no test suite; name the suites that test the changed behaviour (task QA runs only them with
  `--within`)"). A scoped `tests/run-all.sh --affected ... --within <suites>` check counts as naming them.
- Task IDs `run-lead` and `integration_<repo>` are reserved when they would share a report record with the run lead
  or an integration target. Repo keys in `repos` count even when no task uses them; keys are sanitized as record names.
- `subplan validate subplan.json` (format: `docs/schemas/pipeline-subplan.schema.json`) prints OK when every
  subtask path is repo-relative (no absolute or `..` path),
  inside the task's owned paths and outside its exclusions, overlapping subtasks are ordered by deps, there is no
  unknown dep or cycle, each subtask names an `implementer` or a `kind`, each implementer is a pipeline agent and each
  reviewer is of the other model. It prints the waves (one subtask per wave in a no-worktree repo) and refuses
  `placement: child` in a no-worktree repo. It warns like `validate` on a missing `reason` or one model for 3 or more
  subtasks.
- When the plan has no error, `validate` prints a `NOTE` line (`notes` in `--json`; never an error, the exit code is
  unchanged) for each recorded review or QA verdict of a task (or `integration:<repo>` QA) whose fingerprint no longer
  matches the plan: `recorded <phase> verdict of <id> is stale: the task's objective, paths, acceptance, checks or
  agents changed since it was recorded; re-run review/QA (status shows it)`. It only reads the verdict records.
- `validate` accepts a plan tier XS only for a one-task plan, and a task tier XS in a plan of any size, when the XS
  task's owned paths are all prose, within `max_files` and, where the XS rule sets `contracts: false` /
  `generated: false`, no contract end or generated path; a non-prose path, a second task under a plan tier XS, a
  threshold exceeded, a contract or a generated path is an error. No dependent stacks on a tier XS task.
- Both reject an unknown grade, a task `step` other than `ui-draft` or `ui-review`, a broken policy, override or
  routing file and a step the model policy cannot resolve. They print the step route of each session with the agents
  available now ("Model flags and runners"): `validate` prints `Model: task lead <agent> <model> <effort> (step lead)`
  and per task its grade (with its source) and its implement, review and QA routes in the same
  `<agent> <model> <effort> (step <step>)` form; `subplan validate` prints each subtask's grade and its implement and
  review routes. Review and QA avoid the implementer's family. In `--json` each entry carries `agent`, `model`,
  `effort`, `step` and `why`.

## plan-edit

`plan-edit <plan.json> --from <edited copy> [--commit [--message <text>]]` is the atomic plan edit of delivery.md
section 8: edit a copy, never the plan, then let the verb check it and replace the plan.

- It validates the copy with the `validate` code path (same registry or `--registry none`, same checks and warnings),
  with the copy read as if it sat at the plan's path, so relative `repos.*.path` entries resolve exactly as they do
  for the plan.
- Only when validation has no error does it replace the plan, atomically: it writes a temp file in the plan's
  directory, then `os.replace`s the plan with it. Warnings never block the replace.
- On any validation error it prints the errors, leaves the plan file and the git index untouched (also with
  `--commit`: no commit is made) and exits 1.
- It exits 2, changing nothing, when the copy is missing or unreadable, when the copy's `id` differs from the plan's,
  or when `--commit` is given and the plan is not inside a git checkout.
- It prints what changed at task level: tasks added, tasks removed, and tasks whose owned paths, acceptance or deps
  changed. For changed paths or acceptance it also prints the staleness note: the recorded verdicts of those tasks
  go stale, so re-run `status` after the plan edit.
- `--commit` stages only the plan file (never `git add -A`, so other dirty files stay unstaged) and commits it in the
  plan's checkout. The default message is `docs(plans): edit plan <id>`; `--message <text>` replaces it. The verb
  never pushes.

## dispatch

- `--note TEXT` is repeatable; `RPG_FACTORY_SESSION_NOTE` supplies one additional note. Dispatch appends each as a
  `Session note: <text>` line to every spec kind, collapsing whitespace and dropping duplicates. The lead's
  `<dispatch>` carries them on to its sessions. On win32, when `python3` resolves into WindowsApps or the Store alias
  `%LOCALAPPDATA%\Microsoft\WindowsApps\python3.exe` exists (also behind a `python3` shim first on PATH), the spec
  also explains how to use the dispatch interpreter or a `python3` shim instead of the Microsoft Store alias.
- `--note-file FILE` is repeatable and adds the file's text to every spec kind verbatim, as its own
  `Session note file <path>:` section. Nothing is collapsed, so parentheses, quotes, `&`, `|` and newlines survive.
  Files are deduplicated by absolute path. A missing, unreadable or blank file exits 2 before anything is written or
  printed. The lead spec forwards each one to the sessions it dispatches as `--note-file=<path>`. The Orca prompt is
  only the spec pointer `Read your task spec at <path> and follow it.`, so notes never go on `--prompt` (a note with
  quotes appended to `--prompt` once broke a lead launch with `unknown option '-FilePath'`).
- `dispatch plan.json --task <id> --phase lead --report-to <run lead run id> --runner orca` prints the task-lead
  handoff. A new task worktree: `git worktree add --no-track -b <branch> <path> <base>` (beside the checkout that has
  the plan `topic` checked out, else beside the repo checkout), then
  `<pipeline> orca-wait --worktree <path> && orca worktree set ...` (the lineage line of delivery.md section 4
  "Orca visibility", run only once Orca lists the new worktree: see "orca-wait"), then
  `orca agent launch --worktree path:<path>`. An existing task worktree, or the main
  checkout of a no-worktree repo, gets only the launch (never a worktree create or a new top-level worker there);
  `--placement shared|child` gives the same result. Orca allows one worker level (maximum depth 1), so the task lead
  then creates its own Run (`orca orchestration run-create --objective <text>`), starts its sessions as workers of that
  Run (`orca orchestration worker-start --worktree path:<task worktree>`, depth 1) and reports to the run lead with
  `<pipeline> report <plan> --task <id> --sha <HEAD> --body-file <file> --send` (see "report"): it records the report,
  then sends one status line. After its verify PASS and report the lead runs `<pipeline> integrate <plan> --task <id>`
  (exit 3: merge the topic into the task branch, never rebase, resolve inside the owned paths, delta verify, integrate
  again; exit 1: fix the listed blockers; exit 4: retry later; exit 5: fix the reported merge failure, then integrate
  again) and records `report ... --state INTEGRATED --send`. The lead spec states the decision boundary: the lead
  decides everything inside the owned paths, technical and artistic,
  and asks the run lead (`orca orchestration send --type question`) only for a scope or owned-path change or a plan
  edit, a shared exclusive resource, a human gate, or a BLOCKED third FAIL. It never pushes, tags, merges anywhere
  except through `integrate`, or removes the task worktree; the run lead cleans up. `--report-to` stores the address
  (see "report", `report-to.json`).
- `dispatch plan.json [--task integration:<repo>] --phase integrate [--runner orca|agent|print]
  [--placement shared|child] [--report-to RUN_ID|run:RUN_ID] [--orca-unavailable REASON] [--agent ID]` starts ONE
  fresh integrator session for a repo once all its tasks are integrated.
  - `--task` may be omitted when exactly one plan repo has tasks, else it is a usage error (exit 2) naming the repo
    keys; a plain task id with `--phase integrate` is a usage error. `--subplan` and `--subtask` are refused.
  - Refused (exit 2) until every task of the repo is integrated: a task counts when its phase is `integrated` or `qa`
    (a tier XS task counts once its review PASS and QA are recorded). Per missing task it prints
    `integrate phase: <task> is <phase>, not integrated (run integrate --task <task>)`, then
    `dispatch --phase integrate refused: <n> task(s) of <repo> not integrated`.
  - Where: the existing checkout of the plan `topic` (the one integration QA uses; none: exit 1 and no worktree is
    created); a no-worktree repo uses its main checkout. `--placement child` makes an Orca child of that checkout,
    as the integration QA dispatch does; a repo that takes no worktree refuses `child`. The run lead removes the
    integrator's child worktree after the report (status lists it); the integrator never removes it.
  - Model step `integrate` (see "Model routing"). `--report-to` stores `run_lead` in `report-to.json`.
  - The spec (title `Integrator for plan <id> (<title>), repo <key>, branch <topic>`) tells the session, in order:
    (1) run the integration QA tier command that `dispatch --task integration:<repo> --phase qa` prints and record
    `verdict --task integration:<repo> --phase qa`; only PASS continues; (2) run `gate`, READY is required;
    (3) draft `docs/plans/<plan id>/report.md` from `templates/pipeline/integrator-report.md` (the QA report sections
    plus Gate, PR, CI and Cost) and commit only that file with `integrate --lock-only --repo <key> --holder integrator
    -- git add ...` / `-- git commit ...`, so the commit holds the integrate lock; (4) with `deliver: pr`, push the
    topic, open the PR with the gate's commands (`--body-file` the report) and run `gh pr checks <pr> --watch`, any
    other `deliver` skips this step and says so; (5) record `report --task integration:<repo> --sha <HEAD>
    --body-file <report> --state PASS --send`; (6) on any FAIL (QA, gate NOT READY, CI red, push or PR error, NOT_RUN,
    BLOCKED, a changed candidate) stop, and record and send the report with `--state BLOCKED` naming the failing suite or
    blocker. Fill the report's first line with the final outcome (`PASS` with PR URL and CI state, or `BLOCKED` with
    the failing suite or blocker), so the sent summary carries that outcome. It never merges the PR, tags,
    force-pushes or removes a worktree.
- Plan-path record: every `dispatch` (any phase and runner, `print` included) that reads a valid plan records the
  absolute plan file path as one line in `<state dir>/pipeline/<plan id>/plan-path`, after `validate` passes and before
  anything is printed. The write is atomic and repeating it is harmless. A state-dir write error prints a warning on
  stderr and never fails the dispatch. `board` finds plans through these records.
- `dispatch plan.json --phase run-lead [--resume] [--report-to OWNER_RUN_ID|run:OWNER_RUN_ID] [--runner orca|agent|print]`
  prints the launch of a fresh run lead session for the plan.
  - `--task`, `--subplan`, `--subtask`, `--sha`, `--paths` and `--placement` are usage errors; `--resume` goes only
    with `--phase lead` or `run-lead`.
  - Where: the integration checkout, the existing checkout of the plan `topic` in the first repo key (sorted) that
    takes worktrees; a no-worktree repo uses its main checkout. When no checkout holds the topic it exits 1 with
    `run-lead phase: no worktree of <repo path> has the integration branch <topic> checked out. Create it: git -C <repo
    path> worktree add --no-track -b <topic> <sibling path> <base>` (`git worktree add <path> <topic>` when the
    branch exists already), prints nothing on stdout and writes no spec.
  - Model step `lead` (see "Model routing"), launched in that checkout and never in a new worktree:
    `orca agent launch --agent <agent> --worktree path:<checkout> --prompt <spec pointer> <model flags> --json`
    with `--runner orca`; `--runner agent|print` prints the spec instead. The spec is written under
    `<state dir>/pipeline/<plan id>/specs` (task key `run-lead`).
  - The spec says: run lead for the plan, branch and integration checkout; read delivery.md (the run lead's sections)
    and this document; poll `<pipeline> status <plan> --brief` and `<pipeline> board`; wait with
    `scripts/orca-wait.sh --run <your run> --brief`; the plan file path; report to the owner run with
    `<pipeline> report <plan> --task run-lead --sha <HEAD> --body-file <file> --send` (plus `--to <owner run id>` when
    `--report-to` was given), then the session lines (language, notes).
  - `--report-to` stores the owner run id as `owner` in `report-to.json`, merged with the existing `run_lead` and
    `tasks` keys (see "report").
  - The owner address is recorded in `report-to.json` only after the handoff prints successfully; a spec or output
    failure preserves the previous address.
  - `--resume` appends `Last run-lead report:` and the run-lead report record (`at`, `sha`, `state`, `summary`), or
    `no run-lead report recorded`.
  A first-wave task branches from `repos.<key>.base`; a later-wave task (one with deps) from the plan's `topic`
  integration branch when it exists, because that branch carries the earlier waves. `repos.<key>.base` stays the
  comparison base of `status` and the gate: never point it at the topic (then `base..head` counts nothing and
  integrated tasks show as pending).
- Base health (advisory, print only): for a repo with a GitHub remote (read from the local `git remote -v`, never a
  network command) and a base branch name (a SHA base falls back to the repo's base branch), `--phase lead` prints
  ``factory-pipeline: base health: run `gh run list --branch <branch> --limit 1` before starting`` on stderr, and the
  lead spec carries the same advice on a `Base health:` line, so the task lead sees it too, not only the run lead.
  Dispatch never runs `gh` itself.
- Stacked task (the rule: delivery.md section 4 "Stacked dependents"): a task stacks when its one in-flight
  dependency in the same repo is a candidate or reviewed and every other dependency is integrated; two in-flight
  dependencies, or a pending or implementing one, never stack. When `status` notes `stackable on <dep>@<sha>`,
  `--phase lead` prints `git worktree add --no-track -b <topic>-<id> <path> <dependency tip SHA>` for a sibling beside
  the integration checkout (never a child of the dependency's worktree), the `orca-wait`-chained `orca worktree set`
  with the integration checkout (else the main checkout) as parent, then the launch; the lead prompt says to
  implement now and to run no verify, review or QA dispatch before `status` clears it. It records the dependency SHA
  as the base (a SHA, never a branch name) in `<task>__stack.json`, outside the task fingerprint, so recorded
  verdicts stay valid. A fresh dispatch (no task branch yet) first removes a leftover `<task>__stack.json` and
  `<task>__sync.json`. Tier XS and no-worktree tasks keep the unchanged handoff.
- Topic start base (no stack): a dependency whose task branch tip is already on the topic counts as settled even when
  its recorded phase is still candidate or reviewed (its verdicts may be STALE after the plan changed), so a task
  whose dependencies are all merged into the topic is not stackable. `--phase lead` then prints `git worktree add
  --no-track -b <topic>-<id> <path> <topic>`, never a dependency's old branch tip, and removes any leftover
  `<task>__stack.json`; no stack record exists afterwards. A task branch that exists and was cut from (or merged
  into) the topic ahead of `repos.<key>.base` starts at the topic, with or without deps: its review base and own
  start are the newest topic commit in its HEAD, so the tier command (`--affected`) and the review select only its
  own delta instead of every suite. A stack record whose dependency was integrated into the topic before the task
  branch was cut is ignored by `status` (no `stacked on` note), verify, review and QA dispatch and the gate (no
  `integrated before its dependency` blocker). Stacking on one in-flight dependency is unchanged.
- `dispatch plan.json --task <id> --phase implement --subplan subplan.json --subtask <sid> --runner orca` takes the
  subtask's paths, agent and placement; the ad hoc form is `--paths <subtask paths> [--agent claude|codex]
  [--placement shared|child]`. Paths outside the task's owned paths, or inside its exclusions, are refused; without
  a task worktree the dispatch fails (run `--phase lead` first). It records the agent, model, effort, step and fix
  round it started, per task and per subtask (`<task>[@<subtask>]__implementer.model.json`), and prints
  `--worktree path:<task worktree>` or `new-child` (run from the task worktree). Without `--paths`, an `--agent`
  other than the routed implement agent is refused (`task <id> is planned for <agent> (step <step>)`): set
  `implementer` in the plan instead.
  `dispatch` refuses `placement: child` in a no-worktree repo.
- `dispatch ... --phase verify --sha <sha>` starts ONE read-only session of the reviewing model on the candidate in
  the task worktree: its prompt holds the review checklist first and the task tier command second (a blocking review
  finding is a FAIL and no test runs). When only the implementer's family is up it records the same-model fallback
  for that SHA ("Model routing"). `status` names `--phase verify` after the last subtask; after a FAIL it names
  `--phase lead`, which resumes the task lead in its worktree (or the main checkout of a no-worktree repo) for the fix
  ("Fix rounds").
- XS task (plan or task tier XS, in a one-task or multi-task plan): `--phase lead` starts no session; it says the
  run lead edits the task on the `topic` branch and prints the run lead's steps: commit with explicit paths, the
  review command, the task tier command, the QA `verdict` record (note `tier XS: lead ran task suites`) and the gate.
  `--phase implement` exits 2. `--phase review --sha <sha>` then
  needs no task worktree: the reviewer reads the topic checkout, and the implementer is recorded as the run lead's
  model, so the review avoids the run lead's family.
- `dispatch ... --phase review --sha <sha>` and `--phase qa --sha <sha>` start one of the two alone, for a lead that
  needs only one of them. `--phase qa` (like `--phase verify`) prints the tier command (never a full run) and the case
  list for its base and suite selection (`ALL` for a check suite the change does not reach), with the affected suites
  outside the task checks named as left to CI. `--task integration:<repo>` targets the
  integration HEAD (a child of the integration checkout with `--placement child`); in a no-worktree repo `--task <id>`
  also runs per task, before the next task starts.
- A stacked task's `--phase verify|review|qa` exits 2 (no prompt, record or launch) until its dependency's
  review PASS SHA is in `--sha`; the reason names the merge (`git merge <dependency branch or PASS SHA>, never
  rebase`). Its review and QA `--affected --base` is the newest dependency SHA in HEAD (once the recorded dependency
  SHA is on the `topic`, the later-wave base), so they see only the task's own delta.
- Task QA tier command (`--phase verify|qa`, tier XS lead step): `tests/run-all.sh --affected --base <review base>
  --within <the checks' suites> -j 1`. Only the suites the task checks name run, each with its affected cases
  (`--case`; all cases when the change does not reach it); the other affected suites are left to CI and run-all names
  them on one `left to CI:` line. A check is folded in only when it is one standalone suite or plain run-all command
  and the suite is one `tests/run-all.sh --list-suites` prints; other checks stay extra commands. A task whose checks
  name no suite keeps the safe form `tests/run-all.sh --affected --base <review base> -j 1` (the whole affected
  closure; the spec says to name the suites in the task checks to scope it). Without a review base only the check
  suites run (`tests/run-all.sh --only-suites <suites> -j 1`), else the command is `NONE`; never a full run.
  Re-QA after a QA FAIL with `--failed-suites` (`--phase verify` and `--phase qa` alike): the same form with
  `--base <that FAIL's candidate>`, `--within` only the failed suites plus the task check suites the fix delta reaches
  (tests/affected.py: the delta since the failed candidate touches the suite or a path it tests); the other task check
  suites are not rerun, because their PASS stands on the failed candidate. The task's other check commands stay extra
  commands. When the affected selection cannot be computed (tests/affected.py missing or failing, `git diff`
  failing) the re-QA keeps every task check suite, the safe side, plus the failed suites. The repo-wide guard scripts
  `--within` also runs (`WITHIN_GUARDS` in tests/run-all.sh: `scripts/checks/english-only.py`,
  `scripts/checks/portable-paths.py`) are never listed as left to CI.
  Integration QA (`--task integration:<repo> --phase qa`): `tests/run-all.sh --workspace-only --base
  <plan base>` (the plan's comparison base: `repos.<key>.base_sha`, else `base`), only the workspace checks the
  change reaches; without a known base `tests/run-all.sh --workspace-only`. Exit 6 (nothing the change reaches) is
  NOT_RUN, never a pass: integration QA then runs `tests/run-all.sh --workspace-only` without a base and grades
  that run.
- Pre-flight (advisory): `--phase verify|qa` prints on stderr `factory-pipeline: selected N of M suites
  (tests/affected.py; K affected suites left to CI)` (N: the suites the tier command runs, the check suites under
  `--within`, else the whole affected closure; K: the affected suites outside the checks, the clause is omitted
  without check suites; M: `tests/run-all.sh --list-suites`), or
  `factory-pipeline: selected suites: not computed (<reason>)`, and a warning to narrow the task paths or its checks
  when N (the scoped count) is above `--suite-warn N` (default 40; below 1 is a usage error, exit 2). The prompt and exit code do not
  change. `tests/run-all.sh --affected` exits 2 when python3 cannot run instead of
  widening to every suite. run-all records each suite's wall seconds, exit status and cases in the state dir's
  `run-all/timings.json` (JSON Lines).
- Tier S: `--phase verify` and `--phase qa` mark a task tier S when the plan or the task has tier S or every owned
  path is prose (`pipeline_route.prose_path`): a `.md` file anywhere, a path under `changelog.d/`, or a `skills/`
  directory path (no dot in its last segment). A non-`.md` file under `skills/`, `docs/*.json` and `docs/schemas/`
  are machine inputs, not prose: `docs/` alone does not make a task tier S.
- `--runner orca|agent|print` picks the runner; inside Orca `--runner agent` needs `--orca-unavailable <reason>`
  (delivery.md section 5, "Orca first inside Orca"). `--runner agent` (Claude only) marks a session planned for
  Codex SAME_MODEL in its prompt and uses `isolation: "worktree"` only where delivery.md section 4 creates a
  worktree.

## Model routing

Every session `planner` and `dispatch` start resolves through the step routes ("Model flags and runners"):
`model_policy.resolve_step` over the agents available now (`agents`) picks the first chain entry of the session's
step whose agent is available and in scope. `routing show` prints what each step resolves to.

- Step per phase:
  - `planner`: step `planner`, preferring the agent `agent_routing.plan` names. `--grade` does not change it (a stderr
    note says so).
  - `--phase lead`: step `lead`, preferring `pipeline.lead_agent`; `--agent` is ignored (a stderr note names the
    lead and why).
  - `--phase implement`: `--step` when given, else the fix round's step ("Fix rounds"), else `ui-draft` for a task
    whose `step` is `ui-draft`, else the grade's step: `light` `mechanical`, `standard` `impl`, `heavy` `impl-risk`
    (the subtask's grade, else the task's; `--grade` replaces it). It prefers the planned implementer: the subtask's
    or task's `implementer`, else `agent_routing` of its kind.
  - `--phase review` and `--phase verify`: step `review`, or `ui-review` for a task with a `step` field; it avoids the
    implementer's family (the recorded implementer, else the planned one) and prefers an explicit `reviewer` (the
    subtask's, else the task's). The grade never changes the review step.
  - `--phase qa` of a task: step `qa`, `qa-risk` for a heavy grade; it avoids the implementer's family.
  - `--task integration:<repo> --phase qa`: step `qa-risk` when a task of the repo is heavy (`--grade` replaces the
    tasks' grades), else `qa`; it avoids the implementers' family when every task of the repo has the same one.
  - `--task integration:<repo> --phase integrate`: step `integrate` (the integrator session: integration QA, gate,
    run report, PR and CI watch of one repo). Its route (registry `pipeline.models.routes.integrate`, mirrored in
    `skills/delivery/pipeline-defaults.json` so `--registry none` works) is the chain of `lead`: claude
    `claude-opus-5-5` medium, then codex `gpt-6.1-sol` high. It avoids the implementers' family when every task of
    the repo has the same one, as integration QA does. `--step` does not apply to it.
- `--step mechanical|impl|impl-risk|ui-draft|review|ui-review|qa|qa-risk` sets the session's step: implement takes
  `mechanical`, `impl`, `impl-risk` or `ui-draft`, review and verify `review` or `ui-review`, qa `qa` or `qa-risk`;
  another phase or a step that does not fit the phase is a usage error (exit 2). The optional task field `step`
  (`docs/schemas/pipeline-plan.schema.json`) is the default: `ui-draft` runs implement on `ui-draft` and review and
  verify on `ui-review`; `ui-review` changes only review and verify. `--step` wins over the field and over a fix
  round's step; a fix round's step wins over `ui-draft`.
- Model lines: each dispatch prints on stderr one line for the session it starts,
  `model: <label> <role> -> <agent> <model> <effort> (step <step>: <why>)`, where `<label>` is the task,
  `<task>/<subtask>` or `integration:<repo>` and `<why>` names every chain entry it skipped and why (else the first
  entry was taken). `--phase lead` adds the forecast `model: <task> implement -> ...` and `model: <task> review -> ...`
  lines its prompt names (`UNRESOLVED (<error>)` when the step cannot be resolved). `status` prints
  `model: <task> <role> -> <agent> <model> <effort> (step <step>: <why>)` for `implement`, `lead`, `review` and `qa`
  with the agents available now (review and QA avoid the recorded implementer, else the implement route's agent); in
  `status --json` each `models` entry stays `{agent, why}` with `why` = `<model> <effort> (step <step>: <why>)`, and a
  step the policy cannot resolve shows agent `unresolved`.
- Avoid and SAME_MODEL: review, verify and QA avoid the implementer's family, so they go to the other family when it
  is up. When only the implementer's family is left the route is a same-model fallback,
  `SAME_MODEL (fallback: <agent> unavailable)`, as before: the review prompt starts with that line and the reviewer
  record keeps the unavailable agent as `fallback`, the only source `verdict` stamps a fallback from ("Fallback
  reviews"). An explicit `--agent` of the implementer's family while the other family is up is no fallback (its why
  says `explicit --agent <agent>; the implementer's family (SAME_MODEL)` and no fallback is recorded).
- Overrides, always inside the scope: `--agent ID` restricts the chain to that agent (why `explicit --agent <agent>`);
  an unavailable `--agent` is still dispatched, with one stderr warning (`factory-pipeline: --agent <agent> is
  unavailable (<why>): dispatching it as an explicit override`); when the step has no in-scope entry for it,
  `--model` and `--effort` are both required, else a usage error (exit 2).
  `--model ID` and `--effort LEVEL` replace the resolved entry's model and effort (the why adds
  `explicit --model/--effort`); outside the scope (the registry plus the personal files, plus the plan's
  `model_scope_widen`) they are a usage error (exit 2) and nothing is dispatched. `--grade` changes only the grade the
  implement and QA steps derive from. A broken policy or a step it cannot resolve exits 1.
- No agent available at all (nothing on PATH, no marks): every pipeline agent counts and the why starts with
  `WARNING no agents available`, so `validate`, `status` and a print dispatch still work on such a host.
- `--runner agent` re-resolves the same step over Claude only (the why adds `--runner agent runs claude only`); when
  Claude has no in-scope entry for the step, pass `--model` and `--effort`.

## Fix rounds

- The fix round of `--phase implement` is the task's FAIL count: the number of distinct candidate SHAs with a FAIL
  among the task's review and QA candidate verdicts (`<task>__<phase>__<sha12>__<by>.json`; `--phase verify` records
  land there too). A subtask counts its own verdicts plus the task's.
- Count 0 runs the grade's implement step, 1 runs `fix-1`, 2 runs `fix-2` (a heavy grade: `fix-1-risk`,
  `fix-2-risk`). The implement prompt names its round (`Fix round <n> of 2 (step <step>): ...`, or `Fix round 0` for
  the first implementation) and the implementer record keeps `fix_round`.
- A third FAIL with no later PASS blocks the task: `dispatch --phase implement` exits 1 with `BLOCKED: task <id> has
  <n> FAIL verdicts (two fix rounds spent): report to the run lead. Nothing was dispatched.` before anything is
  printed, written or recorded. With a later PASS, three or more FAILs run at most `fix-2`; the refusal and the
  `status` note use the same rule.
- `--fix-round N` (implement only, N 0, 1 or 2; otherwise exit 2) replaces the count and also lifts the refusal, for a
  run lead who decided to continue. `--step` still wins over the round's step.
- `status` adds the same `BLOCKED: ...` note to a task (and to a subtask with verdict records) with three or more
  FAIL candidates and no PASS recorded at or after the latest FAIL on a candidate without a FAIL, and names no next
  command for it; `status --json` carries the note in the task's `notes`.
- A tier XS task has no fix rounds: the run lead edits it and `--phase implement` exits 2.

## verdict

```
factory-pipeline.py verdict plan.json --task <id> [--subtask <sid>] --phase verify|review|qa --sha <sha> --by <agent>
  --state PASS|FAIL --report <file> [--note TEXT] [--implementer AGENT] [--fallback '<model> unavailable']
  [--failed-at review|qa] [--failed-suites <tests/a.sh,...>] [--model ID] [--effort LEVEL]
```

- `--phase verify` (per task, never `integration:<repo>`) records the review and the QA verdict of one SHA in one
  call. A FAIL names where it failed: `--failed-at review` (the review blocked the candidate, no test ran) writes the
  review FAIL and no QA record, so the next verify keeps the original base and the task's checks;
  `--failed-at qa [--failed-suites <tests/a.sh,...>]` records review PASS and QA FAIL (`--failed-suites` alone implies
  `qa`). A QA-only FAIL is recorded the same way with `--phase qa`.

- `--report` names an existing file; `--note` takes free text.
- `--subtask <sid>` records a subtask's own review apart from the task review; the gate needs none (single verify).
- `--implementer` declares the true implementer and is refused when it conflicts with the one the dispatch recorded.
- `--failed-suites` goes with a QA FAIL. The next `dispatch --phase verify` (or `--phase qa`) on a new candidate prints
  `--affected --base <that FAIL's candidate>` with only those suites in `--within`, plus the task check suites the
  fix delta reaches, never all the task's own check suites; a repo without `tests/run-all.sh` keeps its task check commands.
- `--model` and `--effort` are optional and stored with the verdict.
- A stacked task: a review or QA PASS (task, `--subtask`, or `--phase verify`) on a SHA without the dependency's
  current review PASS is refused (exit 2, nothing written); FAIL and the other states are recorded.

## report

```
factory-pipeline.py report plan.json --task <id>|integration:<repo>|run-lead [--subtask <sid>] --sha <sha>
  (--body TEXT | --body-file FILE) [--state PASS|FAIL|NOT_RUN|BLOCKED|INTEGRATED] [--send] [--to RUN_ID|run:RUN_ID]
```

- The durable report of a task lead, the integrator or the run lead. It writes
  `<state dir>/pipeline/<plan id>/<task>__lead-report.json` beside the verdicts: `plan`, `task`, `sha` (the full commit
  id `--sha` resolves to), `at` (UTC time), `summary` (the first non-blank line of the body, capped at 200
  characters), the full `body`, and `state` when `--state` is given. A new report replaces the previous one.
- Targets:
  - a plan task id: the task lead's report; `--sha` is checked in the task's repo; `--subtask` records a subtask
    report;
  - `--task integration:<repo>` (the repo must be a plan repo key): the integrator's report, stored like a task report
    under the name `lead_report_file` derives for it (`integration_<repo>__lead-report.json`); `--sha` is checked in
    that repo;
  - `--task run-lead`: the run lead's own report (`run-lead__lead-report.json`); `--sha` is checked in the first plan
    repo.
  `--subtask` goes only with a plan task (exit 2 otherwise).
- The task lead runs it after the verify verdict, then `integrate`, then again with `--state INTEGRATED` (delivery.md
  section 1 "Roles" and section 8 "Session lifecycle"), so the run lead's `status` shows completion even when the
  message never arrives. `status` shows the record as the `lead report:` note of the task row and uses it for
  `READY_FOR_PR` (see "status and cleanup"); `nudge` counts a new report as progress.
- `--send` runs after the record is written, always, and sends exactly one line to the run lead's Orca Run:
  `<plan id>/<task> <STATE> @<sha10>: <summary> (details: status)`, at most 200 characters (the summary is shortened,
  the ` (details: status)` suffix stays; the summary is the first non-blank body line). With `--state` that is STATE;
  without it a plan task uses the verify verdict state at that SHA (review and QA both PASS: `PASS`; any FAIL:
  `FAIL`; a blocked task: `BLOCKED`; otherwise `NOT_RUN`) and integration and run-lead reports use `NOT_RUN`. The
  command is `orca orchestration send --to run:<id> --type status --subject "<plan>/<task> <STATE>" --body "<line>"
  --json`.
- Address (`--to RUN_ID|run:RUN_ID` wins; `--to` without `--send` is a usage error): else the stored address in
  `<state dir>/pipeline/<plan id>/report-to.json`,
  `{"run_lead": "<run id>|null", "owner": "<run id>|null", "tasks": {"<task>": "<run id>"}}`, written atomically and
  merged, so other keys are never dropped. A plan task goes to `tasks.<task>`, then `run_lead`; an integration report to
  `run_lead`; a run-lead report to `owner`. `dispatch --phase lead --report-to X` sets `tasks.<task>` and `run_lead`;
  `dispatch --phase integrate --report-to X` sets `run_lead`; a `run:` prefix is dropped. `owner` is read when present
  and is written by `dispatch --phase run-lead --report-to` (task board, later in this plan). Until that writer is
  available, `report --task run-lead --send` needs `--to`.
- Output and exit codes: after the record the verb prints `recorded ... at <sha10>: <path>`. A sent line prints
  `sent: <line>` (exit 0). Without `orca` on PATH or without an address it prints
  `report: not sent (<why>): <the full command>` and exits 0. A failed send prints `report: send failed: <why>` and
  exits 1; the record stays written. Exit 2 is usage: an unknown task or repo, `--subtask` with a non-task target, a
  `--sha` that is no commit of the target repo, an unreadable `--body-file`, an empty body, or `--to` without
  `--send`.

## sync

```
factory-pipeline.py sync plan.json --task <id> [--send]
```

- The dependency's task lead runs it after each new candidate (a fix included); without stacked dependents it is a
  no-op. It compares the task's latest SHA (its task branch tip, else its review PASS) with the HEAD of each stacked
  dependent, prints `<dependent>: <id> moved to <sha>, not in HEAD <sha>: git -C <worktree> merge <ref>` (never a
  rebase) and records `<dependent>__sync.json`, the durable signal `status` shows until that HEAD contains the SHA.
  An up-to-date dependent prints `up to date` and its record is removed.
- `--send` also runs `orca orchestration send --type status` to the dependent's lead: `run:<task orca_run>`, else
  `@worktree:<its Orca worktree id>`. Without Orca (no address, or no Orca executable on PATH) it prints the command
  for the lead and exits 0. The message is only a nudge: the durable signal is the `sync` record in `status`.
- The dependent's task lead, at each subtask boundary, on a `sync:` or `<dep> now at <sha> not in HEAD` note, runs
  `git merge <dependency branch>` (never a rebase), resolving conflicts only inside its owned paths.
- Exit 0, 1 when a send failed, 2 usage (`--task integration:<repo>` included).

## integrate

```
factory-pipeline.py integrate plan.json --task <id> [--dry-run] [--no-wait] [--timeout SECONDS] [--send]
factory-pipeline.py integrate plan.json --lock-only --repo <key> [--holder NAME] [--no-wait] [--timeout SECONDS] -- <command ...>
```

- The task lead runs the first form after its verify PASS and its `report`. It merges the task branch into the plan
  topic in the integration checkout, so the run lead no longer merges task branches itself. `--task` and `--lock-only`
  are mutually exclusive and exactly one is required.
- Exit 0 merged, no-op (tier XS task, repo without task worktrees), already integrated, or dry run OK; 1 precondition
  blockers (nothing merged); 2 usage error or protected topic; 3 merge conflict (merge aborted, topic unchanged); 4 lock
  busy (`--no-wait`, or `--timeout` expired); 5 merge failed without a conflict (the topic is unchanged).
- A topic that is `develop`, `main`, `master`, `staging` or `release-*` is refused with exit 2, before every other
  check (tier XS and no-worktree repos included). A tier XS task and a no-worktree repo are already on the topic: the
  verb prints a no-op line and exits 0. A task branch already contained in the topic prints
  `integrate: <task> @<sha10> is already in <topic>` and exits 0.
- Preconditions: every failure is printed as `BLOCKER <text>` and the verb ends with
  `integrate: <task> NOT integrated (<n> blocker(s))` and exit 1. The checks reuse the `gate` and `status` logic, they
  do not copy it:
  - the task branch exists;
  - a current review PASS and QA PASS (the verify verdict) at the task HEAD, and no subtask failure at that HEAD;
  - a current lead report (`report` record) at the task HEAD;
  - every dependency is already integrated into the topic (phase `integrated` or `qa`), the dependency order the gate
    applies;
  - the task worktree, when it exists, is clean;
  - the integration checkout (the worktree of the repo that has the topic checked out) exists and is clean.
- `--dry-run` checks the preconditions and inspects the lock without taking it, prints
  `integrate: dry run: <task> @<sha10> can be merged into <topic> (no merge made)` and merges nothing. A busy lock exits
  4, a stale lock is reported as one that would be taken over.
- Lock: the directory `<state dir>/pipeline/<plan dir>/integrate-<key>.lock` (the plan's persistent verdict directory,
  resolved through `scripts/lib/fstate.py`), created with `mkdir` (atomic). `<key>` is the first 16 hex digits of the
  SHA-1 of the resolved integration checkout path (`os.path.normcase(os.path.realpath(checkout))` with `/`
  separators), not the repo key, so two repo keys that alias one checkout share one lock. `pipeline_integrate.lock_dir_for(plan,
  home, h)` returns it. It holds `holder.txt` with the lines `task=<task or holder name>`, `pid=<pid>`,
  `start=<UTC ISO time>` and `checkout=<path>`. The lock is released in a `finally` block, and only when `holder.txt`
  still names the releasing process. A failure to remove the directory prints
  `integrate: warning: cannot remove lock <dir>: <error>` and keeps the operation's result (a successful merge still
  exits 0).
  - Busy: with `--no-wait` the verb prints `integrate: lock busy: held by <task> pid <pid> since <start> (<dir>)` and
    exits 4. Without it the verb prints `integrate: lock held by <task> pid <pid>: waiting up to <timeout>s` once, polls
    every second, and on expiry prints the busy line and exits 4. `--timeout` defaults to 600.
  - Stale: a lock whose holder PID is gone (or whose `holder.txt` is unreadable and older than 60 s) is taken over:
    `integrate: stale lock <dir> (holder <task> pid <pid> is gone): taking it over`. An unknown PID state counts as
    alive. Takers of one stale lock are serialized by an OS file lock on the sibling file `integrate-<key>.lock.recovery`
    (it stays in the state directory on purpose; it never guards a merge): the stale directory is renamed away, then
    removed, and `mkdir` decides the next owner.
- Merge, under the lock: `git -C <integration checkout> merge --no-ff --no-edit -m 'Merge task <id> into <topic>' <task branch>`.
  The verb re-checks that the integration checkout is clean before the merge. The merge has a 1800-second timeout;
  a launch error, subprocess error or timeout aborts any pending merge, prints
  `integrate: merge failed: <why> (<topic> unchanged)`, and exits 5.
- Merge failed without a conflict (no `MERGE_HEAD`, for example a hook rejected the merge): the verb prints
  `integrate: merge failed: <git's last non-empty stderr line> (<topic> unchanged)` and exits 5. Fix the cause (the
  hook, the checkout) and run it again.
- Conflict: the verb runs `git merge --abort`, releases the lock and prints
  `integrate: CONFLICT merging <branch> into <topic>: merge aborted, <topic> unchanged`, one `  conflict: <file>` line
  per file and the remedy: merge the topic into the task branch in the task worktree (never rebase), resolve inside the
  owned paths, run a delta verify, then integrate again. Exit 3.
- Success: the verb writes the record `<task>__integrated.json` in the plan state directory (`plan`, `task`, `repo`,
  `branch`, `topic`, `task_sha`, `merge_sha`, `at`), runs the `sync` logic for stacked dependents (it prints the lines
  and sends nothing unless `--send` is given; a failed send is printed and does not change the exit code), releases the
  lock and prints `integrated <task> @<sha10> into <topic> as <merge sha10>`.
- `--lock-only` is for the run lead's own commits on the integration checkout. It takes the same lock for the repo
  `--repo <key>` (holder name `--holder`, default `run-lead`), runs the command after `--` (argv, no shell) with the
  integration checkout as working directory, releases the lock and exits with the command's exit code (busy lock: 4).
  Example: `factory-pipeline.py integrate plan.json --lock-only --repo plugin -- git commit -m 'docs: update plan'`.
  Python callers use the context manager `pipeline_integrate.integration_lock(lock_dir, holder, timeout=600,
  no_wait=False, out=print, checkout=None)` with `lock_dir_for(...)`, which raises `LockBusy` (with `.holder`) when the lock is busy.

## nudge

```
factory-pipeline.py nudge plan.json [--task <id>] [--idle SECONDS] [--stall SECONDS] [--orca-run RUN_ID]... [--send]
```

- Finds a start prompt that stayed unsubmitted in a task session's terminal (an Orca session whose prompt was typed
  but never submitted idles for hours). Per task with a task worktree it lists that worktree's Orca terminals
  (`orca terminal list`) and reads each screen (`orca terminal read`). Both are read-only.
- A terminal is `STUCK` only when all three hold: its screen still shows the spec pointer of a spec file of this plan
  (`Read your task spec at <path>`, a wrapped pointer is joined), its last output is older than `--idle` (default 120
  seconds), and the task made no progress since the spec file was written. Progress is a new commit on the task
  branch, a new lead report, or a new review or QA verdict file; model records do not count.
- One row per terminal: task, handle, idle seconds, `ok` or `STUCK`, the reason, and for a `STUCK` one the exact send
  command.
- `--send` sends one carriage return per `STUCK` terminal (`orca terminal send --terminal <handle> --text ...`) and
  records `<task>__nudge.json` (handle, time, spec path). Without `--send` nothing is written.
- One send per spec: a spec that was already nudged prints `nudged, still stuck: relaunch the session` and is never
  sent again.
- An `orca` that resolves to a `.cmd` or `.bat` shim is not sent to (the CR argument is dropped) and counts as a
  failed send; the row prints the command to run by hand.
- Orca missing or unreachable prints a note and exits 0. Exit 1 when a send failed, 2 on usage (an `integration:`
  task, a negative `--idle` or `--stall`, an unknown task).
- STALLED workers (read-only): `nudge` then checks the running workers of the task leads' Orca Runs: each listed
  task's `orca_run` plus `--orca-run RUN_ID` (repeatable). With no Run named it prints
  `nudge: no Orca Run named (task orca_run or --orca-run): stalled workers not checked`. Per Run it calls
  `orca orchestration worker-list --full` and skips settled or released workers; per running worker
  `orca orchestration worker-show --dispatch <id> --full --json` and the last output of its agent terminal
  (`agentTerminalHandle` in `orca terminal list` of its worktree).
- One row per running worker, `<run>  <dispatch>  idle <n>s  ...`: `ok  waiting on a human` when
  `observation.agentWait` is set; `ok  active (<n>s < <stall>s)` when the terminal was silent for less than `--stall`
  seconds (default 900); `ok ... (no opinion)` when a call fails or data is missing (worker-show, terminal list, no
  agent terminal or worktree, no `lastOutputAt`). Otherwise `STALLED  no turn start` (its last dispatch input ended
  `turn_unobserved`, or it has no dispatch input record and `lastError` says the turn start was not observed) or
  `STALLED  turn ended without worker_done`, followed by a `re-dispatch:` line: read the terminal
  (`orca terminal read --terminal <handle>`), `orca orchestration worker-stop --dispatch <id>`, dispatch a fresh
  session with the same phase, and release the old one with `orca orchestration worker-release --dispatch <id>`.
- `--send` never sends anything for a `STALLED` row and nothing is written for it; a `STALLED` row does not change the
  exit code.

## Fallback reviews

- `verdict` stamps `SAME_MODEL (fallback: <model> unavailable)` only when that SHA's verify or review dispatch was a
  recorded fallback and `--by` is its reviewer, never from availability at verdict time. A subtask's fallback review
  is noted `SAME_MODEL (fallback: <pair> unavailable)`.
- Delta review: a task review recorded with `verdict --phase review` at a later SHA of a task already reviewed, by the
  implementer's model and with no review dispatch at that SHA, keeps the fallback that dispatch recorded for an earlier
  review of the same task by the same model whose SHA is an ancestor (the record notes `fallback_from`), so it stays an
  accepted `SAME_MODEL` note. A task never reviewed before still needs the dispatch record, and a git error keeps the
  blocker.
- Retrospective form: a same-model review made before dispatch recorded fallbacks (for example during an outage of
  the paired model) is recorded after the fact for a subtask review only, with
  `verdict --subtask <sid> --fallback '<model> unavailable' --note <why>`: `--subtask` and `--note` are required and
  `--by` must be the implementer's model. The bare form `--fallback <model>` is refused while that model is available.
- The task level refuses the retrospective form: a task review keeps a dispatch-recorded fallback or
  `gate --allow-same-model`.
- `gate` prints an accepted fallback with its reason and note, never silently; it needs `--allow-same-model` only for
  an unrecorded SAME_MODEL review.

## gate

- `gate plan.json` is a read-only report. READY_FOR_PR needs every task integrated, reviewed PASS by its paired model
  on a commit whose owned paths have not changed since (the verify verdict records review and QA of a task), QA PASS
  on each integration HEAD, clean integration trees, fast checks PASS and not STALE (`run-checks.py --status` in a
  registered workspace), and no pipeline worktree in a no-worktree repo. Anything else is a listed blocker. With
  `deliver: pr` it prints the push, PR and `gh pr checks <pr> --watch` commands.
- The gate credits a later wave's changes under an earlier task's or subtask's paths only through the merge commits
  on the topic's first-parent chain, each later task with its own current PASS review (and QA where required). A
  fast-forward or squash leaves those changes unattributed and the earlier review STALE.
- Stacked task: a blocker when its review PASS lacks the dependency's review PASS SHA (merge the dependency branch,
  then verify again), or when it was integrated before or together with its dependency (integrate the dependency
  first with `git merge --no-ff`, then the task). A clean merge of the dependency into the dependent is a sync merge
  and never makes the dependency's review STALE; its conflict resolutions do.
  The dependency's review PASS the gate uses is the newest PASS record of the dependency (its current verdict or a
  kept per-candidate record `<task>__review__<sha>__<agent>.json`) whose SHA is an ancestor of the dependent's
  reviewed commit; it is used when it is the dependency's current PASS or when the current PASS contains the
  dependent's reviewed commit (a delta review of the dependency at the integration HEAD). The integration order
  compares the merge point of that SHA, so a later delta review of the dependency no longer reports "integrated
  before its dependency". When the dependent's own current review is a delta review too (its reviewed commit is the
  integration HEAD), its earlier review PASS records contained in it (same plan version, newest first) are tried as
  well: one that contains a dependency PASS merged strictly earlier clears both checks. A review SHA that is itself a
  commit of the integration head's first-parent chain (an integration commit, for example a delta review at the
  integration HEAD or later) never stands for the task's own merge point: such a candidate is skipped, and without an
  earlier PASS on the task branch merged after the dependency the order blocker stays. A dependent integrated before
  its dependency stays blocked, because its merge brings the dependency PASS in at the same first-parent position,
  even when it is reviewed again at a later integration HEAD. Any git error keeps the blocker (fail safe).
- A task review recorded at a later SHA of an already reviewed task (a delta review) keeps the fallback that dispatch
  recorded for its earlier review, so a recorded SAME_MODEL fallback stays an accepted note and a task never reviewed
  before still blocks (see "Fallback reviews").
- A recorded verdict holds for its task's fingerprint (objective, owned paths, exclusions, acceptance, checks,
  agents): a plan edit that only changes deps keeps it; changing a task's paths or acceptance makes it stale. Re-run
  `status` after any plan edit.
- Review, QA, `verdict` and the gate pair against the implementer `dispatch --phase implement` recorded (the
  planned routing when none is recorded), never against current availability: a model that comes back after a
  fallback does not change who reviews. No subtask needs a review of its own: the task's verify review covers every
  subtask, and the gate lists a code subtask written by the reviewer's model as an accepted
  `SAME_MODEL (single verify)` note (delivery.md section 10, `policy:single-verify`).
- An XS task needs its review PASS on the run lead's commit and the lead-run QA verdict (note starting `tier XS`) at
  the `topic` HEAD. In a one-task plan that verdict stands in for the integration QA while none is recorded; in a
  multi-task plan the integration QA still runs. The gate blocks the task when its committed diff (limited to its
  owned paths) exceeds the XS rule (a non-prose path, files, changed lines, a contract or generated path).
- The integration QA (or the tier XS lead QA) stays current after a later commit when its SHA is an ancestor of the
  integration HEAD and every file changed between them is a run lead file (the plan file, its `report.md` and the
  `backlog.md` beside it, and `docs/plans/backlog.md`); the gate then prints a NOTE instead of rerunning the workspace
  QA. Any other changed file, a QA SHA that is not an ancestor or a failing git command keeps the `QA is STALE`
  blocker (fail safe).
- A task's review and QA follow the same run lead file rule. A task verdict is STALE when its owned paths changed
  after the verdict SHA (`review is STALE - owned paths changed after`, `QA is STALE - owned paths changed after`),
  but every changed file that is a run lead file is ignored. A commit that changes only run lead files never makes a
  task review or task QA STALE. The gate prints one NOTE per kept verdict, never silently:
  `<task>: review at <sha> covers HEAD: only run lead files changed since (<files>)`, or `QA at <sha>` for a QA
  verdict. A change to any other owned path, or a failing git command, keeps the STALE blocker (fail safe). `gate`
  and `status` use one shared helper, so they never disagree.
- The gate checks the run lead files present on the integration branch with the machine-path rule of
  `scripts/lib/plan_paths.py` (the same rule as the portable-plans case of `tests/parallel-policy.test.sh`) and lists
  a blocker naming each file that holds machine-specific path text, so it is caught before the PR, not by CI.
- The gate also applies the English-only rule of `scripts/lib/english.py` to each of those files as read from the
  integration HEAD, honouring `tests/fixtures/english-allow.txt` read from the same HEAD (`path:line` and `path:*`
  entries, as `scripts/checks/english-only.py` does; no file means an empty allowlist). It lists one blocker per file
  naming the file, the first offending line number and the rule (`run lead file <path> line <n> is not English`), and a
  blocker when the allowlist itself is malformed. `status` shows the same blockers as `gate blocker:` notes on the
  first task of the repo.
- `status` follows the same XS flow for a task tier XS in any plan: the task's branch is the `topic`; uncommitted
  edits in its paths are the run lead's; a commit names `--phase review --sha <sha>`; after the review PASS the next
  step is the task tier command and the lead QA record at the `topic` HEAD (never a QA session for the task); with that
  QA PASS the task is done, and a one-task plan names the gate (a multi-task plan still needs its integration QA).

## orca-wait

`orca-wait --worktree PATH [--gone] [--timeout SECONDS] [--interval SECONDS]` (PATH may carry a `path:` prefix) is
read-only: it polls `orca worktree list --json` every `--interval` seconds (default 2) until Orca lists PATH, or with
`--gone` no longer lists it, and writes nothing. It is not `scripts/orca-wait.sh` (the run lead's Orca message waiter,
`orca-wait.sh --run <id>`, below).

- Exit 0 once the condition holds: `orca-wait: <path> is listed by Orca` (`is no longer listed` with `--gone`).
- Exit 1 after `--timeout` seconds (default 60). Without `--gone`: the worktree stays hidden in Orca (an
  `orca worktree set` now changes nothing); retry, or run `orca worktree set` by hand once `orca worktree list` shows
  the path. With `--gone`: its branch is still in use by the worktree (`git branch -d` would fail with 'used by
  worktree'); retry, or delete the branch by hand once `orca worktree list` no longer shows the path.
- Exit 1 when `orca` is not on PATH or `orca worktree list --json` fails or prints no worktree list: it cannot tell,
  so run the next command by hand once the list shows (or no longer shows) the path.
- Exit 2 on a negative `--timeout` or `--interval`.
- Callers: the `dispatch --phase lead` handoff chains it before `orca worktree set` (Orca lists a worktree it did not
  create only after a while); `cleanup` prints `orca-wait --gone` per path it removes through `orca worktree rm`
  before a repo's first `git branch -d` (`orca worktree rm` removes asynchronously).
- Each time it returns once the condition holds or the timeout ends (exit 0 or 1), it also prints
  `Context: <context line>` for the current directory (see "context and cost"), so the run lead sees its own context
  at each wake. The exits for a missing or failing `orca` print no Context line.

## context and cost

```
factory-pipeline.py context [--cwd D] [--transcript F]
factory-pipeline.py cost <plan.json> [--json]
```

Both are read-only (`scripts/lib/context_usage.py`, stdlib only): they read session transcripts, write nothing and
never print message text, only token counts, model ids and paths.

- `context` prints the context size of a session's last turn (input + cache read + cache write tokens) against
  registry `pipeline.models.lead.handoff_at` (a personal routing file's `lead.handoffAt` or override file's
  `lead.handoff_at` replaces it): `context: N tokens / handoff_at M`, plus `  HANDOFF` when N >= M. Without a usable
  transcript it prints `context: UNKNOWN / handoff_at M (<why>)`, where the why is `no transcript for <cwd or file>`,
  `format not recognised: <file>` or `no usage in <file>`. It exits 0 in every case.
- The transcript: `--transcript F` (a Claude Code JSONL or a Codex rollout), else the caller's own session when D is
  the current directory (no `--cwd`, or `--cwd` naming it) and its id is set: `CLAUDE_CODE_SESSION_ID` picks
  `<project directory>/<id>.jsonl`, `CODEX_THREAD_ID` (or `CODEX_SESSION_ID`) the newest Codex rollout of D whose file
  name or `session_meta` id contains it. A shared task worktree holds the transcripts of the task lead and its workers
  in one project directory, so the newest is often another session's. The ids are never read for another `--cwd`;
  an id without a transcript falls back to the next rule. Otherwise the newer by mtime of the newest
  top-level Claude Code JSONL of the project directory of D (default: the current directory) under
  `CLAUDE_CONFIG_DIR` (else the home `.claude`) and the newest Codex rollout under `CODEX_HOME` (else the home
  `.codex`) whose recorded cwd is D. Subagent transcripts are never the session. A Claude Code turn counts once
  however many lines it spans; synthetic API-error records are skipped; a Codex turn is the last `token_count` event.
- The Context line: `status` (its text form only: nothing with `--json`, on stdout or stderr, since callers capture
  `status --json 2>&1` and parse it) and `orca-wait` end with
  `Context: <context line>` for the current directory, the run lead's checkout. The task lead prompt tells a task lead
  to run `<pipeline> context` at each boundary (after each subtask commit and each verdict) and, once it prints
  HANDOFF, to write the handoff state to its report file, record it with `report` and ask the run lead for a fresh
  lead session instead of continuing.
- `cost <plan.json>` sums token usage (`in`, `cached`, `write`, `out`) per task and model over the transcripts of the
  plan's checkouts: the run lead's checkout (the git toplevel of the plan file's directory) and every task, child and
  integration worktree of the plan as `status` finds them; each transcript counts once. A checkout belongs to the
  task whose branch (or child prefix `<task branch>--`) it carries, else to `run lead` or `integration`. Claude Code
  messages count once by message id; a Codex rollout counts the deltas of its running total per current model.
- The window: the run lead's checkout also hosts the sessions of earlier plans, so only records whose `timestamp`
  (ISO 8601, on the Claude Code line and the Codex line alike) is at or after the plan file's first commit count
  (`git log --diff-filter=A --format=%cI -- <plan file>` in its repo, the oldest line); a record without a timestamp
  counts. It applies to every checkout. The header names it (`since <iso>`), or `since: all transcripts (plan file not
  committed)` when the plan file has no commit. Task worktrees removed by `cleanup` drop out of the sum.
- Each row prints `cost: <task> <model> in=.. cached=.. write=.. out=.. -> $X.XX` where `pipeline.models.prices` has
  the model (USD per million tokens; a price without `write` charges it at the `in` rate), else
  `-> W weighted tokens (no price)` by `pipeline.models.token_weights`. A header line names the window, `prices as of <as_of>`
  (or `no price date`) and the weights; per-model `cost: total <model> ...` lines and
  `cost: total $X.XX + W weighted tokens` follow. Without any transcript: `cost: no transcripts for the plan's
  checkouts`. `--json` prints the same as `{plan, since, as_of, token_weights, note, checkouts, tasks, models,
  total}`.
  Exit 0; 1 on a broken model policy. Prices are point-in-time values the owner sets in a personal file, never in
  the registry.

## Orca commands

The Orca commands delivery.md relies on: `orca orchestration run-create`, `orca orchestration task-create`,
`orca orchestration worker-start`, `orca orchestration check`, `orca orchestration reply`, `orca orchestration send`,
`orca orchestration worker-show`, `orca orchestration worker-read`, `orca orchestration worker-list`,
`orca orchestration worker-release`, `orca agent launch`, `orca worktree list`, `orca worktree create`,
`orca worktree rm`, `orca terminal list`, `orca terminal read`, `orca terminal send` (the last three: `nudge`).
`scripts/orca-wait.sh` allows one waiter per Run through a lock file in the state dir (it waits for messages; the
verb `orca-wait` above waits for a worktree record).

`scripts/orca-wait.sh --run <id> [--brief] [--timeout-ms N] [--types T] [--stall-poll-ms N] [--stall-ms N]` exits:

- 0: a real delivery, printed on stdout.
  `--brief` prints one line per delivered message instead of the bodies:
  `<type>  <sender>  <subject>  <message id>` (two spaces between fields, `-` for a missing field, line breaks and tabs
  inside a field replaced by spaces). A batch carrying an older Orca's `deliveryId` adds a final `delivery <id>`
  line, so the caller can acknowledge that delivery. The run lead waits with `--brief`, so a long report body never enters its
  context; it reads a body with `orca orchestration inbox` or from the report record (`status`). Without `--brief`
  the whole delivery JSON is printed as before. Exit codes are the same either way.
- 2: usage, NOT_AVAILABLE (no `orca` on PATH), an invalid receipt or state.
- 3: the lock is held by another waiter (an orphaned holder is named and exits at its next poll) or the acquisition
  stays busy.
- 4: `orca orchestration check` failed.
- 5: a stalled worker (`STALL` lines; a provider error also prints the `agents --down` command as a `NEXT` line).
- 6: its parent process is gone (an orphaned waiter). It releases the lock. A real delivery it had already received
  is saved to `<lock>.orphan.<pid>.json` and the file is named on stderr; otherwise read it with
  `orca orchestration inbox` (Orca marks a returned batch as handled).
- 130 and 143: interrupted (INT, TERM).

## agents

An agent is available when its `agents.<a>.bin` of the pipeline settings is on PATH. Codex additionally needs one
auth source, checked in this order:

- `orca account`: Orca's account list (when Orca runs) has auth for it;
- `OPENAI_API_KEY set`: the variable is set;
- `api provider <name>`: the active `model_provider` of the Codex config (`$CODEX_HOME/config.toml`, else
  `~/.codex/config.toml`; top level or the default profile) carries authentication: an `http_headers` Authorization
  entry, an `env_key` whose variable is set, or a provider other than `openai` with a `base_url`;
- `codex login`: `codex login status` exits 0 (this also covers `requires_openai_auth`).

The `orca` and `codex login status` calls time out after 5 s. `agents` prints the source that made Codex available,
or every reason it is not (e.g. `no Orca account, codex login missing, no authenticated api provider`); it never
prints, logs or records a header, key or token value, only the source name. `RPG_FACTORY_AGENTS` (comma list)
overrides the detection, and a runtime MODEL_UNAVAILABLE still wins over any auth source. `agents plan.json --down
<agent> --reason <text>` records a runtime MODEL_UNAVAILABLE (revoked token, 401) for the run; `--up <agent>` clears
it. Mark Codex down when its session cannot start or never picks up its prompt (a trust prompt for hooks, CLI error,
quota, idle terminal, a 401), then dispatch the role again.

Hook trust never changes availability. For each plan checkout that has `hooks/codex-hooks.json`, `agents` prints a
`codex hooks:` warning line with the checkout, a state and a note: `RECORDED` (Codex recorded trust for every handler
of the plugin's Codex hooks; not checked against the current hooks), `UNTRUSTED` (a session there stops at "Hooks need
review"; the note names the events and the one-time trust step, or `agents --down codex` and dispatch on Claude) or
`UNKNOWN` with the reason (Codex config or hooks file unreadable). The checkouts are the existing directories of the
plan's repos (plan `repos` and task repos); there is no line when `codex` is not a pipeline agent or no checkout has
the hooks file. `--json` adds the `codex_hooks_trust` list of `{checkout, state, note}` inside the `codex` entry
(`codex.codex_hooks_trust`), so every top-level value stays an agent's `{available, why}`. The check only reads the Codex config: it never writes it, never marks Codex down and never
prints a hash. Key form and states: `docs/codex.md` "Hooks trust prompt".

## routing

```
factory-pipeline.py routing check [--file F]
factory-pipeline.py routing show [--plan P] [--file F]
```

Both are read-only and dispatch nothing. The policy sources are those of "Model flags and runners".

- `routing check` without `--file` loads the registry routes plus the personal routing file (`$RPG_FACTORY_ROUTING`,
  else `<persistent state dir>/routing.json`) and the personal override (`$RPG_FACTORY_MODEL_POLICY`, else
  `<persistent state dir>/model-policy.json`), each only when it exists. `--file F` checks that one routing file in
  the dev-flow format over the registry alone (the personal files are not read). It prints
  `routing: OK (<source>)` and exits 0, where the source names what was loaded (for example
  `registry plus routing file <path>`), or prints one `routing: ERROR <problem>` line per problem (an unknown key or
  step, a model outside the registry scope, a bad effort, an empty chain, an unknown agent) and exits 1. `--plan`
  goes with `show` only (exit 2).
- `routing show` prints `routing: <source>` (with ` for plan <id>` under `--plan`), one
  `agent <agent>: available|unavailable (<why>)` line per pipeline agent, then one line per step in the routes'
  order: `<step>: <agent> <model> <effort> (<why>)`, where the why names the chain entries skipped (unavailable or
  out of scope), or `<step>: UNRESOLVED (<error>)`. `--plan P` applies the plan's availability marks
  (`agents --down`) and its `model_scope_widen`; `--file F` shows that routing file over the registry alone, as
  `check --file` does. It exits 0, and 1 only when the policy itself does not load (the `routing: ERROR` lines of
  `check`).

## board

`factory-pipeline.py board [--json] [--all]` is a read-only overview of every plan `dispatch` recorded
(`scripts/lib/pipeline_board.py`). It runs no network command (no `git fetch`, `gh` or `ls-remote`), only the local git
and `orca` reads that `status` and `cleanup` do, and it calls their code in-process, not once per task.

- Plans: every `<state dir>/pipeline/<plan id>/plan-path` (`_planner` skipped; see "dispatch", plan-path record). A
  path that no longer exists is skipped and counted: `skipped N plan path(s) no longer on disk` on stderr.
- An unreadable or invalid plan prints `<plan id or directory name>  INVALID  <first error>` and the board goes on.
- Without `--all`, a plan is hidden only when its `cleanup --after-merge` state is CLEAN and its verdict directory
  contains a saved task, integration or run-lead report or verdict (`*__lead-report.json`, `*__review.json` or
  `*__qa.json`). A never-started plan with no such record stays visible even when cleanup is CLEAN. The header says
  `Board: <n> plan(s) (<m> done hidden; --all shows them)`. `--all` lists hidden plans too.
- One line per plan, fields separated by two spaces:
  `<plan id>  run <run lead Run id or ->  <phase counts>  next: <owner>: <action>  blockers <n>  <PR/CI>  age <age>`
  - `run`: the run lead's Orca Run from `report-to.json` (`run_lead`, see "report"). Without it, the raw
    `run-lead__lead-report.json` record supplies `run_lead`, `orca_run`, `run` or `run_id`, else a `sender` or `from`
    address beginning with `run:` (the prefix is removed). Without a recorded Run it prints `-`; the owner address
    is never used as the run lead.
  - Phase counts: `pending N implementing N candidate N reviewed N integrated N qa N`, only phases with a count above
    0, in that order; `none` for an empty plan.
  - `next: <owner>: <action>`: the first task row with a next command (plan order), else the first plan-level next
    command, else a wait note, else `-: none`. The action is the verb plus `--task <id> --phase <phase>` (or
    `merge <branch>`), never the full command. For commands chained with `&&`, the last segment running
    `factory-pipeline.py` supplies the verb (after the script argument). Owner by command:

    | Command | Owner |
    | --- | --- |
    | `dispatch --phase lead` of a pending task; `dispatch --phase review` of a tier XS candidate; `dispatch --phase run-lead\|integrate`; `dispatch --task integration:<repo>` | run lead |
    | Other `dispatch --phase implement\|verify\|qa\|lead`; dependency `git ... merge <branch>` | task lead |
    | `integrate`; `git ... merge --no-ff`; `git ... branch <topic> <base>`; `validate`; `cleanup`; `worker-release`; process stop | run lead |
    | `verdict --phase qa` with a `tier XS` note; `verdict\|report --task run-lead` | run lead |
    | Other task `verdict` or `report`; `sync` | task lead |
    | `gate`; `verdict\|report --task integration:<repo>` | integrator |
    | Unknown command (keeps its verb, the first word after the program) | run lead |

    A task with notes and no next
    command waits as `task lead: wait`; a note containing `BLOCKED` makes it `owner: wait`. The one function
    `next_action` holds this table, and `status --brief` uses it too.
  - `blockers`: the task notes that start with `gate blocker:` or contain ` FAIL` or `BLOCKED`.
  - PR/CI: `integration <STATE> <first summary line>`, 80 characters at most, from the newest integration report
    (`report --task integration:<repo>`), `-` without one.
  - `age`: the age of the newest report record of the plan (task lead, subtask, `run-lead` and
    `integration:<repo>` reports, by their `at` time) as `Ns`, `Nm`, `Nh` or `Nd` (largest unit, rounded down), `-`
    without one.
- `--json` prints `{"schema": "rpg-factory.pipeline-board/1", "plans": [...], "hidden": <m>, "skipped_paths": <n>}`.
  Each plan has `plan`, `path`, `topic`, `run_lead`, `phases` (a count per phase), `next` (`owner`, `action`,
  `command`), `blockers`, `integration` (the newest integration report record or null), `newest_report_at`,
  `age_seconds`, `cleanup` (`CLEAN` or `LEFTOVER`), `valid` and `error`.
- Exit 0 always, also with no plan (`Board: 0 plan(s)`) or an invalid one.

## sweep

`factory-pipeline.py sweep [--json] [--apply] [--remote] [--idle-minutes N] [--stale-hours H]` finds what is no longer in
use across the whole machine (`scripts/lib/pipeline_sweep.py`) and, with `--apply`, removes the proven leftovers. It takes
no plan argument. It runs no git command and no per-plan `status` or `cleanup`; each source is read once, so it stays
fast under load. Run leads run it after each task integration and before the final report (delivery.md section 8); the
owner may run `sweep --apply` at any time.

Sources (an unreadable one is `NOT_AVAILABLE` for the findings that need it, never an error and never a finding):

- `orca terminal list --json`: handle, `ptyId`, title, worktree path, verdict, last output time.
- `orca diagnostics memory --json`: host total and available memory; per session (`sessionId` equal to the terminal
  `ptyId`) the session root pid and its memory.
- The process table (`process_table()`, `RPG_FACTORY_PROCESS_TABLE` in tests).
- The Factory state dir `<state dir>/pipeline/<plan>/`: `plan-path`, `specs/`, `<task>__integrated.json`,
  `<task>__lead-report.json`, `run-lead__lead-report.json` and `integration_<repo>__lead-report.json`.

Mapping. A terminal is a Factory session when an agent process below its session root pid (parent chain in the process
table) has a command line that names a spec file `<state dir>/pipeline/<plan>/specs/<task>-lead-<hash>.md` (task lead),
`.../specs/run-lead-run-lead-<hash>.md` (run lead) or an Orca dispatch (`orca orchestration brief --dispatch <ctx id>`, a
worker); the spec pointer arrives as an argument of the agent's launch command. An agent process is one whose process
name or argv[0] basename (without `.exe`, `.cmd`, `.js`) is `claude` or `codex`, or `node` running a claude or codex CLI
script (`@anthropic-ai/claude-code`, `@openai/codex`). Any other process that names a spec (a `cat` of it, a shell) maps
nothing. A terminal that maps to nothing (an owner chat, a plain shell) is never a finding and never acted on.

Findings, each with its evidence and action:

| Class | Evidence | Action |
| --- | --- | --- |
| `SESSION` (task lead done) | a live task-lead terminal whose task has `<task>__integrated.json` and a lead report, and whose output is older than `--idle-minutes` (default 10; only a guard that skips a busy session, never the proof) | `orca terminal close --terminal <handle>` |
| `SESSION` (run lead done), only with `--remote` | a live run-lead terminal of a plan where every repo of the plan's tasks (plan file read as JSON through `plan-path`) has an `integration_<repo>__lead-report.json` that says the integration is ready (`state` PASS, or without a state a summary starting with `PASS` or `READY_FOR_PR`) and names a PR URL in its summary (the first one), and `gh pr view <url> --json state` says `MERGED` for all (one `gh` call per PR, only for plans with a live run-lead terminal; a `gh` failure is `NOT_AVAILABLE`); a missing or `BLOCKED` report, an unreadable plan file or a plan with no tasks means not done (`INFO`); same idle guard | `orca terminal close --terminal <handle>` |
| `WORKER` | a settled Orca worker, not released, in a Run (task `orca_run`) of a plan with at least one live mapped session (plan file read as JSON through `plan-path`: no validation, no git) | `orca orchestration worker-release --dispatch <id>` |
| `FOLLOWER` | a `tail` process with `-f`, `-F` or `--follow` that started more than `--stale-hours` (default 2) ago and whose every followed file is missing or was last modified more than `--stale-hours` ago; paths in Windows, MSYS (`/c/x`) and WSL (`/mnt/c/x`) spelling | stop exactly that PID |
| `INFO` | never acted on: terminals Orca reports as exited (count and the `orca terminal close` form); run-lead terminals without `--remote` (with the age of the last run-lead report); a summary of host memory total and available, live agent sessions, and memory and session count per plan (mapped Orca worker sessions under `workers`, unmapped sessions under `other`), largest first | none |

`--apply` runs the actions of `SESSION`, `WORKER` and `FOLLOWER` findings and prints one result line per action, `DONE`
or `FAILED <reason>`. Before it stops a `FOLLOWER` it reads the process table again and stops the PID only when pid, name,
command line and start time are unchanged (PID reuse). It stops by PID only (Windows `taskkill /PID <pid> /F`, elsewhere
SIGTERM), never by name or pattern, and never a process outside the follower class. Without `--apply` the verb writes
nothing and stops nothing: it prints the commands of `SESSION` and `WORKER` findings and names the `FOLLOWER` PIDs.

- Exit 0 when no `SESSION`, `WORKER` or `FOLLOWER` finding is left, 1 otherwise, 2 for a usage error.
- `--json` prints `{"schema": "rpg-factory.pipeline-sweep/1", "host": {...}, "plans": [...], "findings": [...]}`; each
  finding has `class`, `evidence`, `action` and, with `--apply`, `result`. Each `plans` row is `{plan, sessions, memory}`;
  `plan` is a plan id, `workers` (mapped Orca worker sessions) or `other` (unmapped sessions).
- Never touched: a terminal that maps to no Factory session, any process outside the follower class, git, any repository,
  and per-plan `status` and `cleanup` state. delivery.md section 8 keeps the no-kill rule for everything else.

## status and cleanup

- `status plan.json` re-derives where the plan stands (a pending task's next command is its `--phase lead`
  dispatch); `--orca-run <run id>` lists the Run's settled workers that are not released. `status` and `cleanup` list
  each leftover child ("child of <task>") with its merge state. A lineage-only child must have a branch belonging
  to the plan topic or start with `<topic>-` (also after an Orca prefix); foreign and detached worktrees are
  excluded. Named child branches still match the `<parent branch>--` rule.
- `status plan.json --brief` prints one line per task, `<id> <phase> <next owner> <next action>` (owner and action as
  in "board", including waits and `- none` without a command or notes), then the `Context:` line, and nothing else
  (no model, widening, note or report lines). Run leads poll it instead of the full text. `--brief --json` is a usage
  error (exit 2) and `--json` is unchanged. An invalid plan prints `INVALID <first error>` before the Context line and exits 1.
- `status` ignores run lead files (the plan file, its `report.md` and the `backlog.md` beside it, and
  `docs/plans/backlog.md`) when it decides whether a task review or QA is STALE, exactly as `gate` does (see "gate"):
  a commit that changes only run lead files keeps the verdict current and `status` prints the note
  `<task>: review at <sha> covers HEAD: only run lead files changed since (<files>)` (or `QA at <sha>`). Any other
  owned-path change, or a failing git command, keeps the verdict STALE.
- `integrated` is derived from git (the task branch is contained in the topic). The `<task>__integrated.json` record that `integrate` writes is informational: `status` never reads it.
- `stuck?: session <handle> still shows its start prompt after a nudge at <time>: relaunch the session` on a task row:
  the latest `nudge` record still shows the unsubmitted prompt and the task made no progress since (`nudge`).
- `lead report: <at> @<sha10> <summary>` on a task row comes from the task's `report` record, with
  `(stale: task HEAD is <sha10>)` when the task HEAD moved on. Without a record, a `task done: <id>` message of the
  task lead's Orca Run (read-only `orca orchestration check --run <id> --all --json`, never marks a message read; any
  failure is no opinion) shows as `lead report: task done: <id> (an Orca message only ...)`.
- `integration report: <at> @<sha10> <STATE> <summary>` is a note on every task row of a repo whose integrator
  recorded `report --task integration:<repo>`; `--json` has top-level `integration_reports`
  (`{<repo>: {at, sha, state, summary}}`). A `report --task run-lead` record prints as
  `Run lead: <at> @<sha10> <summary>` after the task table; `--json` has top-level `run_lead_report`
  (`{at, sha, summary}` or null). Both are optional properties of the status schema.
- Next step once every task of a repo is integrated and its integration QA is not PASS at the topic HEAD: `status`
  names `<pipeline> dispatch <plan> --task integration:<repo> --phase integrate --runner orca` instead of the
  integration QA dispatch (the notes keep the reason line). The one-task tier XS path keeps its lead QA command.
- `READY_FOR_PR: yes` or `READY_FOR_PR: no (<first missing reason>)` on each task row once the task has a candidate
  (phase candidate, reviewed, integrated or qa; never for a tier XS task). `yes` needs all of: a lead report at the
  task HEAD, a current review PASS and a current QA PASS at the task HEAD (an integrated task may have them at an
  ancestor, as the phase rules allow), and no blocker such as a subtask review or QA FAIL. The reason names the first
  of these that fails, for example `no lead report`, `review is at <sha10>, task HEAD is <sha10>` or `no QA`.
- `status --json` (`docs/schemas/pipeline-status.schema.json`) carries the same facts as typed fields; the text
  output is unchanged:
  - per task `lead_report`: `{at, sha, summary, current}` (`current` is true when the report counts for the task HEAD),
    or null without a durable record;
  - per task `ready_for_pr`: `{ready, missing}` (`missing` is the first missing reason, null when ready), or null
    where the text output prints no `READY_FOR_PR` note;
  - top-level `model_scope_widen`: the plan's valid model scope widenings (`agent`, `model`, `efforts`, `basis`,
    `reason`, plus the `text` the stderr line prints), `[]` when none. The `model scope widening: ...` lines still
    go to stderr.
- Test slots held by a run in one of the plan's checkouts print as `Slots: slot <n> held by PID <pid> in <checkout>
  since <start>` with the holder's liveness and its last progress (check, result, counts, age of the update); with
  `--json` these lines go to stderr and the `slots` field carries the same holders (slot, pid, winpid, alive,
  checkout, started, and `progress` with check, result, passed, failed, updated, age_seconds, or null before the
  first one), the entries `cleanup --json` has. Status never stops a holder: the user decides.
- A slot left by a verify dispatch: a slot whose holder is alive (or cannot be checked) in a task worktree of the plan
  (the task branch's worktree or one of its children) where, at or after the slot's start, that task's verify
  reported (a `qa` verdict, or a `review` FAIL, of the task or a subtask) or a verify worker of the task's Orca Run in
  that checkout was released (`releaseCompletedAt`, else the `releaseRequestedAt` of a released row; a release with
  neither time flags nothing). The released-worker leg counts only verify workers: a worker whose Orca task title is
  `verify <plan>/<task>[/<subtask>]`, read from one read-only `orca orchestration task-list --run <run> --json` per
  Run with a released worker (only while a slot is held). An implement or fix worker released in the same checkout
  flags nothing, and a worker whose title is unknown (no task-list row, the call failed) is no opinion. Status prints `Slots: LEFT BY VERIFY slot <n> held by PID <pid>
  [(Windows PID <winpid>)] in <checkout> since <start> [(alive)|(liveness unknown)]: task <id>: <what reported or
  was released, when> after the run started; stop that PID only: <command> (status never runs it)`. The command is
  `kill <pid>`, or `taskkill //PID <winpid> //T //F` when the slot has a Windows PID. The task row gets a note
  (`test slot <n> (PID <pid>) in <checkout> left by the verify session (...)`) and the command comes first in `next`.
  Status stays read-only and reuses its one `worker-list` call. With `--json` the line goes to stderr only: the
  schema's slot entries take no extra field.
- Worker listing requests `--full` and retries without it when Orca reports that flag as unknown, keeping the concise
  form for later pages. Concise rows use `terminalState` for release and `state` for settledness (a row whose
  `terminalState` is `released` counts as released even without a `state`); the Run line names missing fields and
  the checks they prevent. Other Orca failures remain NOT_AVAILABLE.
- Stacked notes on a task row: `stackable on <dep>@<sha>` (a pending task, ready: next is its `--phase lead`),
  `stacked on <dep>@<sha>`, `<dep> now at <sha> not in HEAD: merge it (never rebase), then continue` (next: the
  `git merge`), `sync: <dep> moved to <sha> (<at>)` (from the `sync` record, only for the current dependency, until
  HEAD contains the SHA), `verify waits: <reason>` (a candidate; next: the merge, or none while the dependency has no
  PASS), `integrate <dep> first (dependency first), then merge <branch> with git merge --no-ff` and, while one of
  them is not integrated, `stacked siblings <ids> on <dep>: sibling worktrees, not children of <dep>'s worktree;
  merge order <dep branch>, then <dependent branch> into <topic> (dependency first, git merge --no-ff); git branch -d
  a branch only after its merge`.
- `cleanup plan.json` lists what is left: the plan's worktrees and task branches (the same ownership as `status`: the
  topic or `<topic>--...` (the integration QA child), a task branch or `<task branch>-...`, each with an optional
  Orca prefix; a `<topic>-...` branch of another
  plan or a longer topic is not the plan's), leftover children, and settled Orca
  workers not released in each task lead's Run (task `orca_run` or `--orca-run <id>`, read-only `worker-list`; no
  orca is NOT_AVAILABLE), with the commands to remove them (`orca orchestration worker-release` closes only that
  worker's terminal and keeps its output readable). A leftover task directory (empty or not) or an Orca
  record of a removed worktree is LEFTOVER, never CLEAN, with `git worktree prune`, then
  `orca worktree rm --worktree path:<dir>` once the directory is free. `orca worktree rm` removes asynchronously, so
  before a repo's first `git branch -d` the commands carry one `<pipeline> orca-wait --gone --worktree <path>` per
  path removed through `orca worktree rm` (merged children, leftover directories and records): a branch is deleted
  only once its worktree record is gone ("orca-wait").
- For such a leftover directory `cleanup` lists `BUSY?` candidates from a read-only process listing (Windows:
  PowerShell `Get-CimInstance Win32_Process`, 20 s timeout; elsewhere `ps`): processes whose command line names the
  directory and an orphaned `wsl.exe ... sleep infinity` whose parent is gone, each with PID, command and start time.
  The user decides: no kill command is printed, and a failing probe names nothing. Before a task worktree is removed
  it names the Orca terminals bound to it (read-only `orca terminal list`). It also prints `SLOT` lines for held test
  slots in the plan's checkouts, as `status` prints its `Slots:` lines (`slots` in `--json`).
- `cleanup` prints the stacked siblings as `STACK <repo>: stacked siblings ... merge order ...` (`stacked` in
  `--json`: repo, dep, dependents, order, states `merged|not merged|gone`, text); they never change the state. A
  stacked dependent's worktree is a task worktree, never "child of <dependency>".
- `cleanup plan.json --after-merge`, once the integration PR is merged, lists the integration checkout, the local and
  origin branches of the plan that main contains (`git merge-base --is-ancestor <branch> origin/main` or
  `git branch --merged origin/main`; never `git branch -D`), and unreleased workers, and reports CLEAN only when none
  is left.
  The plan's `repos` path must point at the main checkout; a missing path is LEFTOVER.

## Model flags and runners

The model policy is delivery.md section 10 "Model choice"; these are its flags and runners.

- **Routes.** `models.routes` names per step (`lead`, `integrate`, `planner`, `explore`, `mechanical`, `impl`, `impl-risk`,
  `ui-draft`, `qa`, `qa-risk`, `fix-1`, `fix-1-risk`, `fix-2`, `fix-2-risk`, `review`, `ui-review`) a `use` and a
  `chain` of `{agent, model, effort}` entries: the first is the default, the rest are fallbacks taken in order when
  an agent is unavailable or avoided. The models and efforts live in the registry, not here: `routing show` prints
  what each step resolves to now. `models.scope` and `docs/registry.schema.json` enforce that every chain entry lies
  inside the scope. Which step a session runs: "Model routing".
- **Grades.** A task or subtask carries an optional `grade` and `grade_reason`
  (`docs/schemas/pipeline-plan.schema.json`, `docs/schemas/pipeline-subplan.schema.json`). Without a grade the
  pipeline derives one from the task tier: S is `light`, M is `standard`, L, contract paths and generated paths are
  `heavy`. A subtask without a grade inherits its task's grade. The grade picks the implement step (`mechanical`,
  `impl`, `impl-risk`), the QA step (`qa`, `qa-risk` for heavy) and the fix-round steps (`fix-N`, `fix-N-risk` for
  heavy); review always runs `review` (or `ui-review`). A task may also carry `step` (`ui-draft` or `ui-review`).
- **Flags.** `planner` and `dispatch` accept `--grade light|standard|heavy`, `--agent ID`, `--model ID` and
  `--effort LEVEL` as explicit overrides inside the scope; `dispatch` also takes `--step` and, for implement,
  `--fix-round N` ("Model routing", "Fix rounds"). A model or effort outside the scope is a usage error (exit 2); the
  pipeline never dispatches it. `verdict` accepts optional `--model` and `--effort` and stores them with the verdict.
- **Runners.** The `orca` runner adds `--model` and `--effort` to `orca orchestration worker-start`,
  `orca worktree create` and `orca agent launch`. The Agent-tool runner passes only a model alias
  (`models.agent_tool_alias`) and opens the prompt with `Model: <model> (step <step>), planned effort <effort>`: the
  Agent tool cannot set an effort, so the output and that prompt line say so. The `print`
  runner shows model and effort in its header.
- **Personal routing file.** An optional file in the dev-flow routing format (`backend`, `lead.handoffAt`, `prices`,
  `efforts`, `steps`; keys starting with `$` are comments), at `$RPG_FACTORY_ROUTING` or
  `<persistent state dir>/routing.json`, is translated into the policy before the override: its `steps` replace those
  routes, `efforts` narrow the scope per model and `backend` (`orca` or `cli`) sets the runner. An unknown key, a
  model outside the registry scope or a bad effort fails with the file and key named; `routing check --file <file>`
  validates one before it is put in place.
- **Personal override.** An optional JSON file, at `$RPG_FACTORY_MODEL_POLICY` or
  `<persistent state dir>/model-policy.json`, may narrow `scope` and replace `routes` (also `lead` and `prices`); a
  `profiles` key is an unknown-key error. The result is checked again and an out-of-scope chain entry is an error.
  Neither personal file is committed; they let one person limit their own spend and never widen the scope.
- **Plan scope widening.** An optional plan field `model_scope_widen` (`docs/schemas/pipeline-plan.schema.json`) lets
  one plan use a model outside `models.scope`. It is a list of entries
  `{agent, model, efforts, basis, reason}`: `agent` is a pipeline agent, `efforts` a non-empty list, `basis` is
  `owner-approved` (`reason` holds the owner's word and its date) or `necessary` (`reason` says why no in-scope model
  can do the work), and `reason` is never empty. The policy order is the registry, then the personal override (narrow
  only), then the plan's widening; the widening applies to that plan alone and never to another plan.
  - A widened model is used only when passed explicitly (`dispatch --model` and `--effort`); the routes do not
    change. `subplan` validation uses the widened scope too. Without an entry a model outside the scope still exits 2.
  - `validate` fails on a malformed entry, an unknown agent, an unknown basis or an empty reason, and prints a NOTE for
    an entry whose model and efforts are already in scope. It prints `Model scope widening: ...` per entry, `status`
    prints `model scope widening: ...` per entry (stderr with `--json`, where the `model_scope_widen` field carries
    the entries), and `gate` prints a note per widening
    and the lead report lists them, so the final report shows them.
  - Every command that accepts a widened model prints one line, for example
    `model scope widened by plan <id>: <agent> <model> [<efforts>] (basis <basis>: <reason>)`.
