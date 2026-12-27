QA PASS; gate READY_FOR_PR; plugin PR creation and final-head CI pending at report commit.

The remaining MVVM rollout follow-ups now use a versioned project-local Unity compile harness, remove stale mandatory package references, repair fact/citation drift, and fix four delivery-pipeline edge cases. The harness verifies engine and package reference ownership while rejecting removed-package and foreign-checkout artifacts.

# Run report - mvvm-followups / plugin (integration)

Candidate SHA: ea3b77ea78d790eae4a9e11e4c9244b522ec2b5e (`git rev-parse HEAD`: equal at entry and after QA).
QA agent: codex (Orca configured model gpt-6.1-sol, effort high).
Tree: `${RPG_FACTORY_WORKSPACE}/wt/rpg-factory-mvvm-followups`, branch `fix/ui/mvvm-followups`.
Implementers: pipeline lows: claude; csc harness, registry, engine refs and workspace drift: codex.
Evidence: Factory state `pipeline/mvvm-followups/reports/plugin-integration-ea3b77ea-server-repair/`.

## Acceptance criteria

| Task | Criterion | State | Evidence |
|---|---|---|---|
| plugin-pipeline-lows | Four behaviors fixed with tests; documentation and changelog | PASS | Reused independent task QA: 567 passed, 0 failed, 244 skipped. Four focused proofs failed on the base (0 passed / 4 failed) and passed on the candidate (4 passed / 0 failed). Pipeline implementation, schema and regression test files are byte-identical to that verified candidate. Independent delta review at 2130c613 covers later harness/registry changes; subsequent integration changes only fact/citation documentation. |
| plugin-csc-harness | Versioned project-local harness, removed-package denial, digit-leading names, documentation | PASS | Fresh seven-test control set passes; unchanged harness/test inputs relative to independently verified ea7d653b. Harness CLI, architecture, script documentation and changelog inspected. |
| plugin-registry-stale | Removed GameFoundation paths no longer mandatory; existing MVVM documentation; registry build current | PASS | Fresh workspace registry-path group PASS; fragments remove client.gdk-submodules and reference Documentation~/MVVM.md. Fresh build check: registry.json equals all 15 fragments. |
| plugin-registry-stale | Installed Orca citations pass original validator; changelog and required documentation current | PASS | Fresh unchanged installed-Orca checker PASS. Documentation rewords the prose citation; relevant changelog and client integration documentation inspected. |
| plugin-csc-engine-refs | Engine aliases resolve only through selected Editor | PASS | Fresh HUD ECS and DI compiles pass using exact project-selected Unity 6000.6.7f1. Independent task verification covers selected-Editor and missing-module controls; relevant inputs unchanged. |
| plugin-csc-engine-refs | Locked direct/transitive package DLL ownership and metadata; absent-lock denial; no foreign fallback or widened whitelist | PASS | Independent task verification: 97 harness tests, 3 skipped (Windows symlink availability), including direct/transitive plugins, absent-lock and missing metadata. Inputs unchanged. Fresh removed-package and cross-checkout controls pass; real dependency graphs compile without overrides. |
| plugin-csc-engine-refs | All touched assembly classes inventoried and compiled; regression tests, documentation and changelog | PASS | Five fresh invocations below have nonzero sources/references, errors=0, and nonempty output DLLs. Documentation/changelog inspected. |
| plugin-workspace-drift | Migrator count matches unchanged versioned probe; registry build current | PASS | Fragment/generated value is 16; probe expression unchanged. Fresh live facts group PASS and 15-fragment build equality PASS. Independent drift task QA previously verified 40/40 facts. |
| plugin-workspace-drift | Repaired anchors against current integration refs; original strict validator has nonzero coverage | PASS | Fresh original strict validator: 601 citations, 0 problems, 0 MOVED. Independent drift review verifies repeated-symbol meaning; merged changes match the scoped citation/fact repair. |
| plugin-workspace-drift | Only scoped fact, generated registry, cited documentation and changelog changed | PASS | Diff 2130c613..HEAD has exactly 11 scoped files: registry/core.json, registry.json, eight cited skill documents and the changelog fragment; no product files or checks changed. |


## Checks

Expected before execution: nonzero completed workspace checks, zero failures; five assembly compiles with zero errors and nonempty outputs; seven controls pass; current registry build; nonzero strict citation coverage with zero problems.
Observed: `run-all: 24 checks, 24 passed, 0 failed, 0 skipped (0 not affected by the change)`. Complete workspace log: `workspace.stdout.log`; normal run-all result record corroborates completion. All eight extra command invocations exited 0 (`extras-results.json`).

| Tier | Check | State | Evidence |
|---|---|---|---|
| integration | `tests/run-all.sh --workspace-only --base main -j 1` | PASS | 24 passed, 0 failed, 0 skipped; original checks unchanged |
| integration | Registry paths and installed Orca command citations | PASS | Fresh tier results; original scripts/check-registry.sh and tests/orca-commands.test.sh |
| integration | Routing, facts, citations, context and live product checks | PASS | Fresh complete tier log, including repaired wire parity |
| extra | `python3 -B scripts/build-registry.py --check` | PASS | registry.json equals 15 fragments; registry-build.log |
| extra | `python3 -B scripts/checks/skill-citations.py --strict` | PASS | 601 citations, 0 problems, 0 MOVED; citations.log |
| extra | Seven harness negative/edge controls | PASS | 7 tests, OK; negative-controls.log |
| extra | Five client assembly compile probes | PASS | Five errors=0 results; exact counts below |

Every run explicitly set `${RPG_FACTORY_WORKSPACE}` to the workspace root; Git Bash was used, never WSL. All commands used the topic plugin scripts. The product registry has no plugin key: the assigned workspace tier supplies integration evidence. Loaded plugin install state is RESTART_REQUIRED; no reinstall or restart occurred during QA.

Compile command repeated per assembly (add `--include-tests` for NDC.Tests.Editor):

```text
python3 -B scripts/checks/unity-csc.py --project ${RPG_FACTORY_WORKSPACE}/wt/client-mvvm-followups --assembly <assembly>
```

| Assembly | Sources | References | Errors | Output bytes |
|---|---|---|---|---|
| NDC.Scripts.UI | 64 | 342 | 0 | 117248 |
| NDC.Scripts.UI.Hud.Ecs | 8 | 332 | 0 | 11776 |
| NDC.Scripts.DI | 18 | 366 | 0 | 95232 |
| NDC.Scripts.Session | 8 | 335 | 0 | 35328 |
| NDC.Tests.Editor | 76 | 333 | 0 | 549888 |

Client HEAD: f7d57a4f7884231695123b3e20fef7f69de80224, clean at entry and after probes. Exact selected Editor: Unity 6000.6.7f1. No local Unity Editor, extra defines, reference overrides or compiler substitution. Compilation is a fallback only: it does not execute Unity imports, source generators, analyzers or tests.

Control command:

```text
python3 -B tests/unity-csc.test.py ResolutionTests.test_removed_package_asmdef_reference_is_denied ResolutionTests.test_removed_package_explicit_script_assembly_is_denied ResolutionTests.test_removed_package_explicit_precompiled_dll_is_denied ResolutionTests.test_removed_package_precompiled_name_is_denied ResolutionTests.test_authorized_transitive_graph_and_digit_leading_name ResolutionTests.test_bee_cross_checkout_references_never_use_basename_identity ResolutionTests.test_bee_removed_package_references_are_denied_even_with_stale_lock_and_artifacts
```

## Regressions

- Fresh workspace tier covers its selected live checks; fixture suites remain for PR CI.
- Reused independent task evidence only for unchanged inputs: pipeline implementation/schema/tests byte-identical to b03f51d0 (567 passed, 0 failed, 244 skipped); harness and tests byte-identical to ea7d653b (97 tests, 3 Windows symlink skips); workspace drift task 728 passed, 0 failed, facts 40/40, skills lint 759/759, fragments 23/23. Exact git comparisons produced no diff for the reused pipeline and harness inputs.
- Five compile probes and seven controls were rerun because previous evidence lacked a complete input fingerprint.

Failing at base: four focused pipeline proofs: base 0 passed / 4 failed, fixed candidate 4 passed / 0 failed; preserved independent report `reports/plugin-pipeline-lows-verify-cdd684b.md` and its cited proof log.
Fixed: prior migrator fact/citation failures pass original validators; prior wire parity failure passes after the owner-authorized external canonical server repair to 5ee299be4c2496bc8257703fd06ccfe737394555. No product files or checks were edited here.

## Edge and failure cases

- Fresh controls deny removed-package asmdefs, ScriptAssemblies DLLs, precompiled DLL paths/names, stale Bee metadata and foreign-checkout references; authorized digit-leading transitive names resolve: 7/7.
- Unchanged independent harness tests cover selected-Editor aliases, missing modules, direct/transitive locked plugins, absent-lock packages and missing PluginImporter metadata.
- Original strict validator previously reported nonzero failures, and the original wire validator detected the prior byte mismatch. Current successful results do not weaken either validator.

## NOT_RUN

- Spec commands explicitly marked DO NOT RUN with task-base placeholders: not executed; independent task evidence quoted, fixture suites left to CI.
- `python3 -B scripts/check-registry.py --workspace`: no such versioned file; actual scripts/check-registry.sh ran successfully in the tier, as the run lead previously directed.
- Local Unity imports, batchmode and tests: prohibited by dispatch; no Unity resource acquired.
- Final plugin PR CI is pending at this report commit; final results will be recorded in persistent Factory state and the PR body without modifying this committed report.

## Findings

- No new blocking findings in the assigned plugin candidate.
- Nonblocking compile warnings concern serialized/test fixture fields and unused test events; zero errors.
- Inherited informational follow-up: server-realtime simulation composition prose needs separate review.
- Existing canonical server drawing changes are the user baseline and were preserved.

## Process and tree cleanup

Workspace run PID 33696 completed; no run started by this session remains and this checkout owns zero run-all slot directories (confirmed before recording verdict). All extra commands completed. All task files remain unchanged; this report is the sole integration report commit after the verified candidate.

## Gate

Command: `python3 -B scripts/factory-pipeline.py gate <plan>`.
Result: READY_FOR_PR, exit 0. The two earlier stale sibling fast-check records were refreshed by their owners; no check or gate changed. Run-lead clearance and the resumed dispatch authorized continuing.
Blockers: none. Open Unity/external checks for sibling repos remain with their integrators; no sibling CI result is claimed here.

Plugin delivery commands printed by the gate (run from this assigned integration checkout):

```text
git push -u origin fix/ui/mvvm-followups
gh pr create --base main --head fix/ui/mvvm-followups --title <title> --body-file docs/plans/mvvm-followups/report.md
gh pr checks <pr> --watch
```

## PR

- URL: pending creation after this report commit.
- Title: fix(ui): complete MVVM rollout tooling and pipeline follow-ups.
- Base: main. Head: fix/ui/mvvm-followups.
- The integrator will send the report commit SHA and PR URL to the run lead before the long CI watch. No merge, tag or release is authorized for this worker.

## CI

Command: `gh pr checks <pr> --watch`.

| Check | State | Link |
|---|---|---|
| Final-head affected suites on Linux and Windows, plus ci-ok | PENDING | PR will be created after this report commit |

Final state at report commit: pending; no final delivery PASS until all required checks and ci-ok are green. Later CI details belong to persistent Factory state and the PR body, keeping this report commit clean.

## Cost and provider provenance

- Model: gpt-6.1-sol, effort high (Orca dispatch settings); no subagents.
- The initial integration attempt encountered unexpected HTTP 503 wrapping HTTP 401 token_revoked. Run-lead message msg_1547a12cbbec authorized one Codex retry. That single retry succeeded: it collected the original run PID 33696 and its complete exit-0 record, recorded local QA PASS, obtained clearance and ran the unchanged gate. No duplicate tier was started and no Sonnet fallback occurred.
- This resumed dispatch continues the same candidate after the sibling evidence refresh; it reuses current QA and required probes without reruns.
- Sessions: initial integrator, one successful Codex retry, and current resumed integrator. Tokens/cost: not recorded.

VERDICT: QA PASS; delivery pending final-head CI.
