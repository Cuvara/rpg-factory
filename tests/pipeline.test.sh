#!/usr/bin/env bash
# factory-pipeline.py on a throwaway workspace (a server repo and a Unity client project): tiers, plan validation
# (ownership, cycles, cross-model review, the no-worktree rule for Unity projects, exclusive resources), dispatch
# commands for Orca and the Agent fallback, verdicts and the READY_FOR_PR gate, and run-all's --affected python3 guard
# and suite timings (runall-preflight). Never touches the real workspace.
# case-map: validate scripts/factory-pipeline.py::cmd_planner scripts/factory-pipeline.py::cmd_validate scripts/lib/pipeline_route.py::SUITE_CHECK scripts/lib/pipeline_route.py::above_xs scripts/lib/pipeline_route.py::available scripts/lib/pipeline_route.py::choose scripts/lib/pipeline_route.py::full_run scripts/lib/pipeline_route.py::mentions_runall scripts/lib/pipeline_route.py::names_test_suite scripts/lib/pipeline_route.py::planned scripts/lib/pipeline_route.py::qa_warnings scripts/lib/pipeline_route.py::roles scripts/lib/pipeline_route.py::route scripts/lib/pipeline_route.py::warnings scripts/lib/pipeline_route.py::xs_plan
# case-map: plan-edit scripts/factory-pipeline.py::cmd_plan_edit scripts/lib/pipeline_route.py::SUITE_CHECK scripts/lib/pipeline_route.py::above_xs scripts/lib/pipeline_route.py::available scripts/lib/pipeline_route.py::choose scripts/lib/pipeline_route.py::full_run scripts/lib/pipeline_route.py::mentions_runall scripts/lib/pipeline_route.py::names_test_suite scripts/lib/pipeline_route.py::planned scripts/lib/pipeline_route.py::qa_warnings scripts/lib/pipeline_route.py::roles scripts/lib/pipeline_route.py::route scripts/lib/pipeline_route.py::warnings scripts/lib/pipeline_route.py::xs_plan
# case-map: subplan docs/schemas/pipeline-subplan.schema.json scripts/factory-pipeline.py::cmd_dispatch scripts/factory-pipeline.py::cmd_subplan scripts/factory-pipeline.py::cmd_validate scripts/factory-pipeline.py::cmd_verdict scripts/lib/pipeline_route.py::SUITE_CHECK scripts/lib/pipeline_route.py::above_xs scripts/lib/pipeline_route.py::available scripts/lib/pipeline_route.py::choose scripts/lib/pipeline_route.py::codex_hooks_trust scripts/lib/pipeline_route.py::failed_suite_ok scripts/lib/pipeline_route.py::full_run scripts/lib/pipeline_route.py::mark scripts/lib/pipeline_route.py::mentions_runall scripts/lib/pipeline_route.py::names_test_suite scripts/lib/pipeline_route.py::paired scripts/lib/pipeline_route.py::planned scripts/lib/pipeline_route.py::prose_path scripts/lib/pipeline_route.py::qa_checks scripts/lib/pipeline_route.py::qa_warnings scripts/lib/pipeline_route.py::record scripts/lib/pipeline_route.py::recorded scripts/lib/pipeline_route.py::roles scripts/lib/pipeline_route.py::route scripts/lib/pipeline_route.py::small_task scripts/lib/pipeline_route.py::warnings scripts/lib/pipeline_route.py::xs_plan
# case-map: dispatch scripts/factory-pipeline.py::cmd_dispatch scripts/factory-pipeline.py::cmd_planner scripts/factory-pipeline.py::cmd_report scripts/factory-pipeline.py::cmd_status scripts/factory-pipeline.py::cmd_tier scripts/factory-pipeline.py::cmd_verdict scripts/factory-pipeline.py::known_failing_block scripts/factory-pipeline.py::python_alias_line scripts/lib/pipeline_route.py::SUITE_CHECK scripts/lib/pipeline_route.py::above_xs scripts/lib/pipeline_route.py::available scripts/lib/pipeline_route.py::choose scripts/lib/pipeline_route.py::codex_hooks_trust scripts/lib/pipeline_route.py::failed_suite_ok scripts/lib/pipeline_route.py::full_run scripts/lib/pipeline_route.py::mark scripts/lib/pipeline_route.py::mentions_runall scripts/lib/pipeline_route.py::names_test_suite scripts/lib/pipeline_route.py::paired scripts/lib/pipeline_route.py::planned scripts/lib/pipeline_route.py::prose_path scripts/lib/pipeline_route.py::qa_checks scripts/lib/pipeline_route.py::qa_warnings scripts/lib/pipeline_route.py::record scripts/lib/pipeline_route.py::recorded scripts/lib/pipeline_route.py::roles scripts/lib/pipeline_route.py::route scripts/lib/pipeline_route.py::small_task scripts/lib/pipeline_route.py::warnings scripts/lib/pipeline_route.py::xs_plan
# case-map: model-policy docs/schemas/pipeline-subplan.schema.json docs/schemas/pipeline-plan.schema.json scripts/lib/model_policy.py tests/fixtures/model-policy/* scripts/factory-pipeline.py::cmd_dispatch scripts/factory-pipeline.py::cmd_planner scripts/factory-pipeline.py::cmd_routing scripts/factory-pipeline.py::cmd_status scripts/factory-pipeline.py::cmd_subplan scripts/factory-pipeline.py::cmd_tier scripts/factory-pipeline.py::cmd_validate scripts/factory-pipeline.py::cmd_verdict scripts/factory-pipeline.py::grade_paths scripts/factory-pipeline.py::plan_models scripts/factory-pipeline.py::task_grades scripts/lib/pipeline_route.py::SUITE_CHECK scripts/lib/pipeline_route.py::above_xs scripts/lib/pipeline_route.py::available scripts/lib/pipeline_route.py::choose scripts/lib/pipeline_route.py::codex_hooks_trust scripts/lib/pipeline_route.py::failed_suite_ok scripts/lib/pipeline_route.py::full_run scripts/lib/pipeline_route.py::mark scripts/lib/pipeline_route.py::mentions_runall scripts/lib/pipeline_route.py::names_test_suite scripts/lib/pipeline_route.py::paired scripts/lib/pipeline_route.py::planned scripts/lib/pipeline_route.py::prose_path scripts/lib/pipeline_route.py::qa_checks scripts/lib/pipeline_route.py::qa_warnings scripts/lib/pipeline_route.py::record scripts/lib/pipeline_route.py::recorded scripts/lib/pipeline_route.py::roles scripts/lib/pipeline_route.py::route scripts/lib/pipeline_route.py::small_task scripts/lib/pipeline_route.py::warnings scripts/lib/pipeline_route.py::xs_plan
# case-map: child-dispatch scripts/factory-pipeline.py::cmd_dispatch scripts/factory-pipeline.py::cmd_planner scripts/factory-pipeline.py::cmd_subplan scripts/factory-pipeline.py::cmd_verdict scripts/lib/pipeline_route.py::SUITE_CHECK scripts/lib/pipeline_route.py::above_xs scripts/lib/pipeline_route.py::available scripts/lib/pipeline_route.py::choose scripts/lib/pipeline_route.py::codex_hooks_trust scripts/lib/pipeline_route.py::failed_suite_ok scripts/lib/pipeline_route.py::full_run scripts/lib/pipeline_route.py::mark scripts/lib/pipeline_route.py::mentions_runall scripts/lib/pipeline_route.py::names_test_suite scripts/lib/pipeline_route.py::paired scripts/lib/pipeline_route.py::planned scripts/lib/pipeline_route.py::prose_path scripts/lib/pipeline_route.py::qa_checks scripts/lib/pipeline_route.py::qa_warnings scripts/lib/pipeline_route.py::record scripts/lib/pipeline_route.py::recorded scripts/lib/pipeline_route.py::roles scripts/lib/pipeline_route.py::route scripts/lib/pipeline_route.py::small_task scripts/lib/pipeline_route.py::warnings scripts/lib/pipeline_route.py::xs_plan
# case-map: tier scripts/factory-pipeline.py::cmd_tier scripts/lib/pipeline_route.py::above_xs
# case-map: verdict-gate scripts/factory-pipeline.py::cmd_agents scripts/factory-pipeline.py::cmd_dispatch scripts/factory-pipeline.py::cmd_gate scripts/factory-pipeline.py::cmd_status scripts/factory-pipeline.py::cmd_verdict scripts/lib/pipeline_route.py::SUITE_CHECK scripts/lib/pipeline_route.py::above_xs scripts/lib/pipeline_route.py::available scripts/lib/pipeline_route.py::choose scripts/lib/pipeline_route.py::codex_hooks_trust scripts/lib/pipeline_route.py::failed_suite_ok scripts/lib/pipeline_route.py::full_run scripts/lib/pipeline_route.py::mark scripts/lib/pipeline_route.py::mentions_runall scripts/lib/pipeline_route.py::names_test_suite scripts/lib/pipeline_route.py::paired scripts/lib/pipeline_route.py::planned scripts/lib/pipeline_route.py::prose_path scripts/lib/pipeline_route.py::qa_checks scripts/lib/pipeline_route.py::qa_warnings scripts/lib/pipeline_route.py::record scripts/lib/pipeline_route.py::recorded scripts/lib/pipeline_route.py::roles scripts/lib/pipeline_route.py::route scripts/lib/pipeline_route.py::small_task scripts/lib/pipeline_route.py::warnings scripts/lib/pipeline_route.py::xs_plan
# case-map: cleanup docs/schemas/pipeline-status.schema.json scripts/factory-pipeline.py::cmd_cleanup scripts/factory-pipeline.py::cmd_dispatch scripts/factory-pipeline.py::cmd_status scripts/lib/pipeline_route.py::SUITE_CHECK scripts/lib/pipeline_route.py::above_xs scripts/lib/pipeline_route.py::available scripts/lib/pipeline_route.py::choose scripts/lib/pipeline_route.py::codex_hooks_trust scripts/lib/pipeline_route.py::failed_suite_ok scripts/lib/pipeline_route.py::full_run scripts/lib/pipeline_route.py::mark scripts/lib/pipeline_route.py::mentions_runall scripts/lib/pipeline_route.py::names_test_suite scripts/lib/pipeline_route.py::paired scripts/lib/pipeline_route.py::planned scripts/lib/pipeline_route.py::prose_path scripts/lib/pipeline_route.py::qa_checks scripts/lib/pipeline_route.py::qa_warnings scripts/lib/pipeline_route.py::record scripts/lib/pipeline_route.py::recorded scripts/lib/pipeline_route.py::roles scripts/lib/pipeline_route.py::route scripts/lib/pipeline_route.py::small_task scripts/lib/pipeline_route.py::warnings scripts/lib/pipeline_route.py::xs_plan
# case-map: settled-workers docs/schemas/pipeline-status.schema.json scripts/factory-pipeline.py::cmd_cleanup scripts/factory-pipeline.py::cmd_dispatch scripts/factory-pipeline.py::cmd_report scripts/factory-pipeline.py::cmd_status scripts/factory-pipeline.py::cmd_validate scripts/factory-pipeline.py::norm_wt scripts/factory-pipeline.py::place_show_line scripts/lib/pipeline_route.py::SUITE_CHECK scripts/lib/pipeline_route.py::above_xs scripts/lib/pipeline_route.py::available scripts/lib/pipeline_route.py::choose scripts/lib/pipeline_route.py::codex_hooks_trust scripts/lib/pipeline_route.py::failed_suite_ok scripts/lib/pipeline_route.py::full_run scripts/lib/pipeline_route.py::mark scripts/lib/pipeline_route.py::mentions_runall scripts/lib/pipeline_route.py::names_test_suite scripts/lib/pipeline_route.py::paired scripts/lib/pipeline_route.py::planned scripts/lib/pipeline_route.py::prose_path scripts/lib/pipeline_route.py::qa_checks scripts/lib/pipeline_route.py::qa_warnings scripts/lib/pipeline_route.py::record scripts/lib/pipeline_route.py::recorded scripts/lib/pipeline_route.py::roles scripts/lib/pipeline_route.py::route scripts/lib/pipeline_route.py::small_task scripts/lib/pipeline_route.py::warnings scripts/lib/pipeline_route.py::xs_plan
# case-map: orca-first scripts/factory-pipeline.py::cmd_dispatch scripts/factory-pipeline.py::cmd_planner scripts/factory-pipeline.py::cmd_status scripts/lib/pipeline_route.py::SUITE_CHECK scripts/lib/pipeline_route.py::above_xs scripts/lib/pipeline_route.py::available scripts/lib/pipeline_route.py::choose scripts/lib/pipeline_route.py::codex_hooks_trust scripts/lib/pipeline_route.py::failed_suite_ok scripts/lib/pipeline_route.py::full_run scripts/lib/pipeline_route.py::mark scripts/lib/pipeline_route.py::mentions_runall scripts/lib/pipeline_route.py::names_test_suite scripts/lib/pipeline_route.py::paired scripts/lib/pipeline_route.py::planned scripts/lib/pipeline_route.py::prose_path scripts/lib/pipeline_route.py::qa_checks scripts/lib/pipeline_route.py::qa_warnings scripts/lib/pipeline_route.py::record scripts/lib/pipeline_route.py::recorded scripts/lib/pipeline_route.py::roles scripts/lib/pipeline_route.py::route scripts/lib/pipeline_route.py::small_task scripts/lib/pipeline_route.py::warnings scripts/lib/pipeline_route.py::xs_plan
# case-map: review-findings scripts/factory-pipeline.py::cmd_dispatch scripts/factory-pipeline.py::cmd_gate scripts/factory-pipeline.py::cmd_status scripts/factory-pipeline.py::cmd_tier scripts/factory-pipeline.py::cmd_validate scripts/factory-pipeline.py::cmd_verdict scripts/lib/pipeline_route.py::SUITE_CHECK scripts/lib/pipeline_route.py::above_xs scripts/lib/pipeline_route.py::available scripts/lib/pipeline_route.py::choose scripts/lib/pipeline_route.py::codex_hooks_trust scripts/lib/pipeline_route.py::failed_suite_ok scripts/lib/pipeline_route.py::full_run scripts/lib/pipeline_route.py::mark scripts/lib/pipeline_route.py::mentions_runall scripts/lib/pipeline_route.py::names_test_suite scripts/lib/pipeline_route.py::paired scripts/lib/pipeline_route.py::planned scripts/lib/pipeline_route.py::prose_path scripts/lib/pipeline_route.py::qa_checks scripts/lib/pipeline_route.py::qa_warnings scripts/lib/pipeline_route.py::record scripts/lib/pipeline_route.py::recorded scripts/lib/pipeline_route.py::roles scripts/lib/pipeline_route.py::route scripts/lib/pipeline_route.py::small_task scripts/lib/pipeline_route.py::warnings scripts/lib/pipeline_route.py::xs_plan
# case-map: tier-plugin scripts/factory-pipeline.py::cmd_tier scripts/lib/pipeline_route.py::above_xs
# case-map: status docs/schemas/pipeline-status.schema.json scripts/factory-pipeline.py::cmd_dispatch scripts/factory-pipeline.py::cmd_gate scripts/factory-pipeline.py::cmd_report scripts/factory-pipeline.py::cmd_status scripts/factory-pipeline.py::cmd_validate scripts/factory-pipeline.py::cmd_verdict scripts/factory-pipeline.py::lead_report_file scripts/factory-pipeline.py::lead_report_state scripts/lib/pipeline_route.py::SUITE_CHECK scripts/lib/pipeline_route.py::above_xs scripts/lib/pipeline_route.py::available scripts/lib/pipeline_route.py::choose scripts/lib/pipeline_route.py::codex_hooks_trust scripts/lib/pipeline_route.py::failed_suite_ok scripts/lib/pipeline_route.py::full_run scripts/lib/pipeline_route.py::mark scripts/lib/pipeline_route.py::mentions_runall scripts/lib/pipeline_route.py::names_test_suite scripts/lib/pipeline_route.py::paired scripts/lib/pipeline_route.py::planned scripts/lib/pipeline_route.py::prose_path scripts/lib/pipeline_route.py::qa_checks scripts/lib/pipeline_route.py::qa_warnings scripts/lib/pipeline_route.py::record scripts/lib/pipeline_route.py::recorded scripts/lib/pipeline_route.py::roles scripts/lib/pipeline_route.py::route scripts/lib/pipeline_route.py::small_task scripts/lib/pipeline_route.py::warnings scripts/lib/pipeline_route.py::xs_plan
# case-map: owned-case scripts/factory-pipeline.py::cmd_gate scripts/factory-pipeline.py::cmd_status scripts/factory-pipeline.py::cmd_verdict scripts/lib/pipeline_route.py::SUITE_CHECK scripts/lib/pipeline_route.py::above_xs scripts/lib/pipeline_route.py::available scripts/lib/pipeline_route.py::failed_suite_ok scripts/lib/pipeline_route.py::full_run scripts/lib/pipeline_route.py::mentions_runall scripts/lib/pipeline_route.py::names_test_suite scripts/lib/pipeline_route.py::paired scripts/lib/pipeline_route.py::planned scripts/lib/pipeline_route.py::prose_path scripts/lib/pipeline_route.py::qa_checks scripts/lib/pipeline_route.py::qa_warnings scripts/lib/pipeline_route.py::recorded scripts/lib/pipeline_route.py::roles scripts/lib/pipeline_route.py::route scripts/lib/pipeline_route.py::small_task scripts/lib/pipeline_route.py::warnings scripts/lib/pipeline_route.py::xs_plan
# case-map: dogfood scripts/factory-cmd.py tests/dogfood.sh tests/dogfood/* scripts/factory-pipeline.py::* scripts/lib/pipeline_route.py::*
# case-map: recorded-implementer docs/registry.schema.json docs/schemas/kinds/* docs/schemas/pipeline-subplan.schema.json scripts/check-registry.sh scripts/checks/domains/assetgen.py scripts/factory-pipeline.py::cmd_dispatch scripts/factory-pipeline.py::cmd_gate scripts/factory-pipeline.py::cmd_status scripts/factory-pipeline.py::cmd_subplan scripts/factory-pipeline.py::cmd_verdict scripts/lib/pipeline_route.py::SUITE_CHECK scripts/lib/pipeline_route.py::above_xs scripts/lib/pipeline_route.py::available scripts/lib/pipeline_route.py::choose scripts/lib/pipeline_route.py::codex_hooks_trust scripts/lib/pipeline_route.py::failed_suite_ok scripts/lib/pipeline_route.py::full_run scripts/lib/pipeline_route.py::mark scripts/lib/pipeline_route.py::mentions_runall scripts/lib/pipeline_route.py::names_test_suite scripts/lib/pipeline_route.py::paired scripts/lib/pipeline_route.py::planned scripts/lib/pipeline_route.py::prose_path scripts/lib/pipeline_route.py::qa_checks scripts/lib/pipeline_route.py::qa_warnings scripts/lib/pipeline_route.py::record scripts/lib/pipeline_route.py::recorded scripts/lib/pipeline_route.py::roles scripts/lib/pipeline_route.py::route scripts/lib/pipeline_route.py::small_task scripts/lib/pipeline_route.py::warnings scripts/lib/pipeline_route.py::xs_plan
# case-map: cleanup-merged scripts/factory-pipeline.py::cmd_cleanup scripts/lib/pipeline_route.py::SUITE_CHECK scripts/lib/pipeline_route.py::above_xs scripts/lib/pipeline_route.py::available scripts/lib/pipeline_route.py::choose scripts/lib/pipeline_route.py::codex_hooks_trust scripts/lib/pipeline_route.py::failed_suite_ok scripts/lib/pipeline_route.py::full_run scripts/lib/pipeline_route.py::mark scripts/lib/pipeline_route.py::mentions_runall scripts/lib/pipeline_route.py::names_test_suite scripts/lib/pipeline_route.py::paired scripts/lib/pipeline_route.py::planned scripts/lib/pipeline_route.py::prose_path scripts/lib/pipeline_route.py::qa_checks scripts/lib/pipeline_route.py::qa_warnings scripts/lib/pipeline_route.py::record scripts/lib/pipeline_route.py::recorded scripts/lib/pipeline_route.py::roles scripts/lib/pipeline_route.py::route scripts/lib/pipeline_route.py::small_task scripts/lib/pipeline_route.py::warnings scripts/lib/pipeline_route.py::xs_plan
# case-map: gate-merge tests/fixtures/assetgen/*.py scripts/factory-pipeline.py::cmd_gate scripts/factory-pipeline.py::cmd_report scripts/factory-pipeline.py::cmd_status scripts/factory-pipeline.py::cmd_sync scripts/factory-pipeline.py::cmd_verdict scripts/factory-pipeline.py::gate scripts/factory-pipeline.py::merged_into_base_note scripts/factory-pipeline.py::paths_by_domain scripts/factory-pipeline.py::run_lead_file_blockers scripts/lib/pipeline_route.py::SUITE_CHECK scripts/lib/pipeline_route.py::above_xs scripts/lib/pipeline_route.py::available scripts/lib/pipeline_route.py::failed_suite_ok scripts/lib/pipeline_route.py::full_run scripts/lib/pipeline_route.py::mentions_runall scripts/lib/pipeline_route.py::names_test_suite scripts/lib/pipeline_route.py::paired scripts/lib/pipeline_route.py::planned scripts/lib/pipeline_route.py::prose_path scripts/lib/pipeline_route.py::qa_checks scripts/lib/pipeline_route.py::qa_warnings scripts/lib/pipeline_route.py::recorded scripts/lib/pipeline_route.py::roles scripts/lib/pipeline_route.py::route scripts/lib/pipeline_route.py::small_task scripts/lib/pipeline_route.py::warnings scripts/lib/pipeline_route.py::xs_plan
# case-map: approval-commits tests/fixtures/assetgen/*.py scripts/factory-pipeline.py::cmd_gate scripts/factory-pipeline.py::cmd_report scripts/factory-pipeline.py::cmd_status scripts/factory-pipeline.py::cmd_sync scripts/factory-pipeline.py::cmd_verdict scripts/factory-pipeline.py::run_lead_file_blockers scripts/lib/pipeline_route.py::SUITE_CHECK scripts/lib/pipeline_route.py::above_xs scripts/lib/pipeline_route.py::available scripts/lib/pipeline_route.py::failed_suite_ok scripts/lib/pipeline_route.py::full_run scripts/lib/pipeline_route.py::mentions_runall scripts/lib/pipeline_route.py::names_test_suite scripts/lib/pipeline_route.py::paired scripts/lib/pipeline_route.py::planned scripts/lib/pipeline_route.py::prose_path scripts/lib/pipeline_route.py::qa_checks scripts/lib/pipeline_route.py::qa_warnings scripts/lib/pipeline_route.py::recorded scripts/lib/pipeline_route.py::roles scripts/lib/pipeline_route.py::route scripts/lib/pipeline_route.py::small_task scripts/lib/pipeline_route.py::warnings scripts/lib/pipeline_route.py::xs_plan scripts/factory-pipeline.py::is_approval_commit scripts/factory-pipeline.py::approval_stray
# case-map: model-routing docs/registry.schema.json docs/schemas/kinds/* docs/schemas/pipeline-subplan.schema.json scripts/check-registry.sh scripts/checks/domains/assetgen.py scripts/factory-pipeline.py::cmd_agents scripts/factory-pipeline.py::cmd_dispatch scripts/factory-pipeline.py::cmd_status scripts/factory-pipeline.py::plan_models scripts/factory-pipeline.py::subplan_models scripts/factory-pipeline.py::subtask_failures scripts/factory-pipeline.py::validate scripts/factory-pipeline.py::validate_subplan scripts/factory-pipeline.py::verdict_dir scripts/lib/pipeline_route.py::*
# case-map: multiwave scripts/factory-pipeline.py::stale_review_details scripts/factory-pipeline.py::cleanup scripts/factory-pipeline.py::cmd_cleanup scripts/factory-pipeline.py::cmd_dispatch scripts/factory-pipeline.py::cmd_sync scripts/factory-pipeline.py::cmd_verdict scripts/factory-pipeline.py::gate scripts/factory-pipeline.py::merged_into_base_note scripts/factory-pipeline.py::norm_wt scripts/factory-pipeline.py::own_start scripts/factory-pipeline.py::repo_info scripts/factory-pipeline.py::review_base scripts/factory-pipeline.py::scope_fingerprint scripts/factory-pipeline.py::stack_base scripts/factory-pipeline.py::stack_file scripts/factory-pipeline.py::stack_gate scripts/factory-pipeline.py::stack_groups scripts/factory-pipeline.py::stack_record scripts/factory-pipeline.py::stack_record_live scripts/factory-pipeline.py::stackable scripts/factory-pipeline.py::start_base scripts/factory-pipeline.py::status scripts/factory-pipeline.py::sync_file scripts/factory-pipeline.py::sync_record scripts/factory-pipeline.py::task_status scripts/factory-pipeline.py::uncovered_changes scripts/factory-pipeline.py::verdict_dir scripts/factory-pipeline.py::verdict_file scripts/factory-pipeline.py::verdict_of scripts/lib/pipeline_route.py::SUITE_CHECK scripts/lib/pipeline_route.py::_cache scripts/lib/pipeline_route.py::above_xs scripts/lib/pipeline_route.py::available scripts/lib/pipeline_route.py::choose scripts/lib/pipeline_route.py::codex_hooks_trust scripts/lib/pipeline_route.py::failed_suite_ok scripts/lib/pipeline_route.py::full_run scripts/lib/pipeline_route.py::mark scripts/lib/pipeline_route.py::mentions_runall scripts/lib/pipeline_route.py::names_test_suite scripts/lib/pipeline_route.py::paired scripts/lib/pipeline_route.py::planned scripts/lib/pipeline_route.py::prose_path scripts/lib/pipeline_route.py::qa_checks scripts/lib/pipeline_route.py::qa_warnings scripts/lib/pipeline_route.py::record scripts/lib/pipeline_route.py::recorded scripts/lib/pipeline_route.py::roles scripts/lib/pipeline_route.py::route scripts/lib/pipeline_route.py::small_task scripts/lib/pipeline_route.py::warnings scripts/lib/pipeline_route.py::xs_plan
# case-map: qa-tiers tests/run-all.sh scripts/factory-pipeline.py::cmd_dispatch scripts/factory-pipeline.py::cmd_verdict scripts/factory-pipeline.py::emit_lead_handoff scripts/factory-pipeline.py::gate scripts/factory-pipeline.py::merged_into_base_note scripts/factory-pipeline.py::qa_body scripts/factory-pipeline.py::retry_checks scripts/factory-pipeline.py::runall_suites scripts/factory-pipeline.py::task_qa_warnings scripts/factory-pipeline.py::tier_command scripts/factory-pipeline.py::validate scripts/factory-pipeline.py::verdict_file scripts/lib/pipeline_route.py::SUITE_CHECK scripts/lib/pipeline_route.py::above_xs scripts/lib/pipeline_route.py::available scripts/lib/pipeline_route.py::choose scripts/lib/pipeline_route.py::codex_hooks_trust scripts/lib/pipeline_route.py::failed_suite_ok scripts/lib/pipeline_route.py::full_run scripts/lib/pipeline_route.py::mark scripts/lib/pipeline_route.py::mentions_runall scripts/lib/pipeline_route.py::names_test_suite scripts/lib/pipeline_route.py::paired scripts/lib/pipeline_route.py::planned scripts/lib/pipeline_route.py::prose_path scripts/lib/pipeline_route.py::qa_checks scripts/lib/pipeline_route.py::qa_warnings scripts/lib/pipeline_route.py::record scripts/lib/pipeline_route.py::recorded scripts/lib/pipeline_route.py::roles scripts/lib/pipeline_route.py::route scripts/lib/pipeline_route.py::small_task scripts/lib/pipeline_route.py::warnings scripts/lib/pipeline_route.py::xs_plan
# case-map: tier-xs scripts/factory-pipeline.py::cmd_dispatch scripts/factory-pipeline.py::cmd_gate scripts/factory-pipeline.py::cmd_status scripts/factory-pipeline.py::cmd_tier scripts/factory-pipeline.py::cmd_validate scripts/factory-pipeline.py::cmd_verdict scripts/factory-pipeline.py::implementer_of scripts/factory-pipeline.py::task_context scripts/factory-pipeline.py::validate scripts/lib/pipeline_route.py::SUITE_CHECK scripts/lib/pipeline_route.py::above_xs scripts/lib/pipeline_route.py::available scripts/lib/pipeline_route.py::choose scripts/lib/pipeline_route.py::codex_hooks_trust scripts/lib/pipeline_route.py::failed_suite_ok scripts/lib/pipeline_route.py::full_run scripts/lib/pipeline_route.py::mark scripts/lib/pipeline_route.py::mentions_runall scripts/lib/pipeline_route.py::names_test_suite scripts/lib/pipeline_route.py::paired scripts/lib/pipeline_route.py::planned scripts/lib/pipeline_route.py::prose_path scripts/lib/pipeline_route.py::qa_checks scripts/lib/pipeline_route.py::qa_warnings scripts/lib/pipeline_route.py::record scripts/lib/pipeline_route.py::recorded scripts/lib/pipeline_route.py::roles scripts/lib/pipeline_route.py::route scripts/lib/pipeline_route.py::small_task scripts/lib/pipeline_route.py::warnings scripts/lib/pipeline_route.py::xs_plan
# case-map: runall-preflight tests/run-all.sh scripts/factory-pipeline.py::* scripts/lib/pipeline_route.py::*
# case-map: nudge scripts/factory-pipeline.py::cmd_nudge scripts/factory-pipeline.py::implement_progress_since scripts/factory-pipeline.py::cmd_report scripts/factory-pipeline.py::cmd_status scripts/lib/pipeline_route.py::SUITE_CHECK scripts/lib/pipeline_route.py::above_xs scripts/lib/pipeline_route.py::available scripts/lib/pipeline_route.py::full_run scripts/lib/pipeline_route.py::mentions_runall scripts/lib/pipeline_route.py::names_test_suite scripts/lib/pipeline_route.py::paired scripts/lib/pipeline_route.py::planned scripts/lib/pipeline_route.py::qa_checks scripts/lib/pipeline_route.py::qa_warnings scripts/lib/pipeline_route.py::recorded scripts/lib/pipeline_route.py::roles scripts/lib/pipeline_route.py::route scripts/lib/pipeline_route.py::warnings scripts/lib/pipeline_route.py::xs_plan
# case-map: context-cost tests/fixtures/context-usage/ scripts/lib/context_usage.py scripts/factory-pipeline.py::cmd_context scripts/factory-pipeline.py::cmd_cost scripts/factory-pipeline.py::cmd_orca_wait scripts/factory-pipeline.py::cmd_status scripts/factory-pipeline.py::context_line scripts/factory-pipeline.py::plan_since scripts/lib/pipeline_route.py::SUITE_CHECK scripts/lib/pipeline_route.py::above_xs scripts/lib/pipeline_route.py::available scripts/lib/pipeline_route.py::full_run scripts/lib/pipeline_route.py::mentions_runall scripts/lib/pipeline_route.py::names_test_suite scripts/lib/pipeline_route.py::paired scripts/lib/pipeline_route.py::planned scripts/lib/pipeline_route.py::qa_checks scripts/lib/pipeline_route.py::qa_warnings scripts/lib/pipeline_route.py::recorded scripts/lib/pipeline_route.py::route scripts/lib/pipeline_route.py::warnings scripts/lib/pipeline_route.py::xs_plan
# case-map: integrate scripts/factory-pipeline.py::cmd_dispatch scripts/factory-pipeline.py::cmd_integrate scripts/factory-pipeline.py::cmd_report scripts/factory-pipeline.py::cmd_status scripts/factory-pipeline.py::cmd_verdict scripts/factory-pipeline.py::sync_dependents scripts/lib/pipeline_integrate.py::lock_dir_for scripts/lib/pipeline_integrate.py::run scripts/lib/pipeline_integrate.py::integration_lock scripts/lib/pipeline_integrate.py::LockBusy scripts/lib/pipeline_route.py::SUITE_CHECK scripts/lib/pipeline_route.py::above_xs scripts/lib/pipeline_route.py::available scripts/lib/pipeline_route.py::failed_suite_ok scripts/lib/pipeline_route.py::full_run scripts/lib/pipeline_route.py::mentions_runall scripts/lib/pipeline_route.py::names_test_suite scripts/lib/pipeline_route.py::paired scripts/lib/pipeline_route.py::planned scripts/lib/pipeline_route.py::qa_checks scripts/lib/pipeline_route.py::qa_warnings scripts/lib/pipeline_route.py::recorded scripts/lib/pipeline_route.py::route scripts/lib/pipeline_route.py::warnings scripts/lib/pipeline_route.py::xs_plan scripts/lib/pipeline_route.py::codex_hooks_trust scripts/lib/pipeline_route.py::mark scripts/lib/pipeline_route.py::prose_path scripts/lib/pipeline_route.py::record scripts/lib/pipeline_route.py::small_task
# case-map: status scripts/factory-pipeline.py::resume_lead_block scripts/factory-pipeline.py::subtask_report_file
# case-map: board scripts/factory-pipeline.py::cmd_board scripts/factory-pipeline.py::cmd_dispatch scripts/factory-pipeline.py::cmd_report scripts/factory-pipeline.py::cmd_status scripts/factory-pipeline.py::cmd_verdict scripts/lib/pipeline_board.py::board scripts/lib/pipeline_board.py::dispatch_run_lead scripts/lib/pipeline_board.py::next_action scripts/lib/pipeline_board.py::print_board scripts/lib/pipeline_board.py::record_owner_run scripts/lib/pipeline_board.py::record_plan_path scripts/lib/pipeline_route.py::SUITE_CHECK scripts/lib/pipeline_route.py::above_xs scripts/lib/pipeline_route.py::available scripts/lib/pipeline_route.py::codex_hooks_trust scripts/lib/pipeline_route.py::failed_suite_ok scripts/lib/pipeline_route.py::full_run scripts/lib/pipeline_route.py::mark scripts/lib/pipeline_route.py::mentions_runall scripts/lib/pipeline_route.py::names_test_suite scripts/lib/pipeline_route.py::paired scripts/lib/pipeline_route.py::planned scripts/lib/pipeline_route.py::prose_path scripts/lib/pipeline_route.py::qa_checks scripts/lib/pipeline_route.py::qa_warnings scripts/lib/pipeline_route.py::record scripts/lib/pipeline_route.py::recorded scripts/lib/pipeline_route.py::route scripts/lib/pipeline_route.py::small_task scripts/lib/pipeline_route.py::warnings scripts/lib/pipeline_route.py::xs_plan
# case-map: cli-selftest scripts/factory-pipeline.py::* scripts/lib/pipeline_route.py::*
# scripts/factory-pipeline.py has a symbol map (`path::name`, tests/affected.py): a change confined to one top-level
# function selects only the groups that name it or a symbol that reaches it (a group names the `cmd_*` verb functions its
# commands run, plus every function its embedded python calls directly on the module it loads with importlib; the helpers
# below those are found by the static in-module reference closure). `::*` marks a group that exercises the file as a
# whole (dogfood and cli-selftest run no verb, runall-preflight only run-all.sh): any change to the file selects it. A
# change to main(), a helper main() runs before the dispatch (registry loading, argument parsing), a module-level
# statement, an import, or a function that no group names or reaches falls back to every group, as does a new, deleted
# or renamed function. When a verb or a directly called function is added to a group, name it here; when unsure, name `::*`.
# scripts/lib/pipeline_route.py has a symbol map too: a group names every `pr.NAME` that the in-module reference closure
# of its factory-pipeline.py symbols uses (plus what its embedded python calls on `m.pr` directly: multiwave, qa-tiers),
# or `::*` when it exercises the file whole (dogfood, runall-preflight, cli-selftest; model-routing imports it directly).
# The cli-selftest case "pipeline_route case map" recomputes that closure with ast and fails on a name the map misses.
# The other files run in every case or in most of them (registry.json, the plan schema, model_policy.py, orca_cmd.py,
# plan_paths.py: measured with sys.monitoring and an audit hook over a full run; fstate.py in 17 of 20), so they have no
# map: ALL is the safe fallback for them (and for any file not listed).
set -uo pipefail
CASES='validate plan-edit subplan dispatch model-policy child-dispatch tier verdict-gate cleanup settled-workers orca-first review-findings tier-plugin status owned-case dogfood recorded-implementer cleanup-merged approval-commits gate-merge model-routing multiwave qa-tiers tier-xs runall-preflight nudge context-cost integrate board cli-selftest'
usage() {
  printf '%s\n' 'Usage: pipeline.test.sh [--case NAMES | --only NAMES] [--list-cases] [-h|--help]' \
    'NAMES is a comma-separated list; selectors may be repeated. No selector runs every case.' \
    'Prerequisite cases run automatically; dependencies are documented beside case_deps below.' \
    'Independent units (the dependency chain, status, recorded-implementer, ...) run as parallel child runs; PIPELINE_TEST_UNITS'     'sets how many at once (default 4). PIPELINE_TEST_TIMES=1 prints section wall times; PIPELINE_TEST_JOBS sets the'     'background case limit (default 4); PIPELINE_TEST_MATCH=check compares the bash matcher with grep -E.'
}
SELECTED=; list_cases=0
# one selector value (the argument of --case/--only) is validated as it is parsed, before the commas become spaces: an
# empty or whitespace-only value and an empty name inside the list (leading, trailing or doubled comma, `tier,,status`,
# `,tier`, `tier,`, `tier, ,status`) are usage errors, never silently dropped and never "run everything"
add_selector() {
  local compact="${1//[[:space:]]/}"
  case "$compact" in
    ''|,*|*,|*,,*) printf 'Empty case name in selector: %s\n' "$1" >&2; usage >&2; exit 2 ;;
  esac
  SELECTED+=" ${1//,/ }"
}
while [ "$#" -gt 0 ]; do
  case "$1" in
    -h|--help) usage; exit 0 ;;
    --list-cases) list_cases=1; shift ;;
    --case|--only)
      [ "$#" -ge 2 ] || { usage >&2; exit 2; }
      add_selector "$2"; shift 2 ;;
    --case=*|--only=*) add_selector "${1#*=}"; shift ;;
    *) printf 'Unknown argument: %s\n' "$1" >&2; usage >&2; exit 2 ;;
  esac
done
# Validate before sourcing helpers or creating any fixture (also with --list-cases).
unique_selected=
for selected in $SELECTED; do
  [[ " $CASES " == *" $selected "* ]] || { printf 'Unknown case: %s\n' "$selected" >&2; exit 2; }
  [[ " $unique_selected " == *" $selected "* ]] || unique_selected+=" $selected"
done
SELECTED="$unique_selected"
if [ "$list_cases" = 1 ]; then printf '%s\n' $CASES; exit 0; fi
[ -n "$SELECTED" ] || SELECTED="$CASES"
case_deps() {
  case "$1" in
    subplan) echo validate ;;                      # OK/TOOL plans
    dispatch) echo subplan ;;                      # EX/SPC plans and reg-nowt
    model-policy) echo dispatch ;;                 # existing demo-gw worktree and subplans
    child-dispatch) echo dispatch ;;               # WT and SPC; removes demo-gw afterwards
    verdict-gate) echo child-dispatch ;;           # demo-gw must have been removed
    cleanup) echo verdict-gate ;;                  # integrated SG/G candidate and its verdicts
    settled-workers) echo cleanup ;;              # G and persisted dispatch specs
    orca-first) echo settled-workers ;;            # fake Orca and integration children to remove
    review-findings) echo orca-first tier ;;       # integration branches of the chain above, and the ctx helper of tier
  esac
}
# Expand to a fixed point so even the last requested case brings all of its setup.
pending="$SELECTED"
while [ -n "$pending" ]; do
  next_pending=
  for selected in $pending; do
    for dependency in $(case_deps "$selected"); do
      if [[ " $SELECTED " != *" $dependency "* ]]; then SELECTED+=" $dependency"; next_pending+=" $dependency"; fi
    done
  done
  pending="$next_pending"
done
has_case() { [[ " $SELECTED " == *" $1 "* ]]; }
case_start() { CASE_START="$EPOCHREALTIME"; }
case_end() {
  if [ "${PIPELINE_TEST_TIMES:-0}" = 1 ]; then
    local now="$EPOCHREALTIME" elapsed
    elapsed=$(( ${now/./} - ${CASE_START/./} ))
    printf 'TIME  %s %d.%03ds\n' "$1" "$((elapsed / 1000000))" "$((elapsed / 1000 % 1000))"
  fi
}
. "$(dirname "${BASH_SOURCE[0]}")/../scripts/lib/compat.sh"
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && { pwd -W 2>/dev/null || pwd; })"
P="$ROOT/scripts/factory-pipeline.py"
# Units: groups of cases that need no state of any other unit. With more than one unit selected the suite re-runs
# itself once per unit (up to PIPELINE_TEST_UNITS at once, default 4), then prints the outputs in this order and
# adds the counts; a child (PIPELINE_TEST_UNIT set) runs its own cases inline. The chain is the longest unit, first.
UNITS='chain plan-edit status recorded-implementer dogfood cleanup-merged approval-commits gate-merge owned-case tier-plugin model-routing multiwave qa-tiers tier-xs runall-preflight nudge context-cost integrate board cli-selftest'
unit_cases() {
  case "$1" in
    chain) echo 'validate subplan dispatch model-policy child-dispatch tier verdict-gate cleanup settled-workers orca-first review-findings' ;;
    *) echo "$1" ;;
  esac
}
if [ -z "${PIPELINE_TEST_UNIT:-}" ]; then
  chosen=()
  for u in $UNITS; do
    mine=
    for c in $(unit_cases "$u"); do has_case "$c" && mine+="${mine:+,}$c"; done
    [ -z "$mine" ] || chosen+=("$u=$mine")
  done
  # selection only (cli-selftest): print what would run, run nothing and build no fixture
  if [ "${PIPELINE_SELFTEST_CHILD:-}" = select ]; then
    printf 'selected:%s
units:%s
' "${SELECTED# }" "${chosen[*]}"; exit 0
  fi
  if [ "${#chosen[@]}" -gt 1 ]; then
    OUTD="$(mktemp_win)" || exit 1; trap 'wait; rm -rf "$OUTD"' EXIT
    running=0
    for entry in "${chosen[@]}"; do
      [ "$running" -lt "${PIPELINE_TEST_UNITS:-4}" ] || { wait -n; running=$((running - 1)); }
      ( PIPELINE_TEST_UNIT="${entry%%=*}" bash "${BASH_SOURCE[0]}" --case "${entry#*=}" > "$OUTD/${entry%%=*}.out" 2>&1
        echo "$?" > "$OUTD/${entry%%=*}.rc" ) &
      running=$((running + 1))
    done
    wait
    run=0; passed=0; failed=0; reused_total=0; bad=0
    for entry in "${chosen[@]}"; do
      u="${entry%%=*}"
      grep -vE '^(pipeline tests: |capture once: )' "$OUTD/$u.out"
      sum=$(grep -E '^pipeline tests: [0-9]+ run, [0-9]+ passed, [0-9]+ failed' "$OUTD/$u.out" | tail -n 1)
      if [[ $sum =~ ^pipeline\ tests:\ ([0-9]+)\ run,\ ([0-9]+)\ passed,\ ([0-9]+)\ failed ]]; then
        run=$((run + BASH_REMATCH[1])); passed=$((passed + BASH_REMATCH[2])); failed=$((failed + BASH_REMATCH[3]))
      else bad=1; echo "FAIL  unit $u printed no summary"; fi
      [ "$(cat "$OUTD/$u.rc" 2>/dev/null)" = 0 ] || bad=1
      if [[ $(grep -E '^capture once: ' "$OUTD/$u.out") =~ ^capture\ once:\ ([0-9]+) ]]; then reused_total=$((reused_total + BASH_REMATCH[1])); fi
    done
    [ "$reused_total" = 0 ] || echo "capture once: $reused_total assertion(s) reused the output of the identical command before them"
    echo "pipeline tests: $run run, $passed passed, $failed failed"
    [ "$run" -gt 0 ] && [ "$failed" -eq 0 ] && [ "$bad" = 0 ]
    exit
  fi
fi
# The case selection itself (its own unit: it needs no fixture). --help exits 0, an unknown argument, an unknown case or
# an empty selector exits 2 before any run, --list-cases lists every case, and the selection itself (the case list and the
# units, printed by PIPELINE_SELFTEST_CHILD=select without running any) is deduplicated and narrow: no child suite run.
if [ "${SELECTED// /}" = cli-selftest ]; then
  self="${BASH_SOURCE[0]}"; spass=0; sfail=0
  sok() { spass=$((spass + 1)); echo "PASS  $1"; }
  sno() { sfail=$((sfail + 1)); echo "FAIL  $1"; }
  bash "$self" --help >/dev/null 2>&1 && sok "--help exits 0" || sno "--help did not exit 0"
  bash "$self" --no-such-option >/dev/null 2>&1; rc=$?
  [ "$rc" -eq 2 ] && sok "unknown argument exits 2" || sno "unknown argument exited $rc, want 2"
  bash "$self" --case no-such-case >/dev/null 2>&1; rc=$?
  [ "$rc" -eq 2 ] && sok "unknown case exits 2" || sno "unknown case exited $rc, want 2"
  for sel in ',' '' ' , '; do
    bash "$self" --case "$sel" >/dev/null 2>&1; rc=$?
    [ "$rc" -eq 2 ] && sok "empty selector '$sel' exits 2 and runs nothing" || sno "empty selector '$sel' exited $rc, want 2"
  done
  # an empty name inside a list or among repeated selectors is a usage error too, before any run: the selection (child mode
  # select, which would print "selected:...") must not even be reached
  for args in '--case|tier,,status' '--case|tier|--case|,' '--case|,tier' '--case|tier,' '--only=tier,' '--case|tier, ,status' '--case=,tier' '--case|tier|--only|'; do
    IFS='|' read -ra eargs <<<"$args"
    out=$(PIPELINE_TEST_UNIT= PIPELINE_SELFTEST_CHILD=select bash "$self" "${eargs[@]}" 2>&1); rc=$?
    if [ "$rc" -eq 2 ] && ! grep -q '^selected:' <<<"$out"; then sok "empty case name in '${args//|/ }' exits 2 and runs nothing"
    else sno "empty case name in '${args//|/ }' rc=$rc, want 2: $(head -c 200 <<<"$out")"; fi
  done
  listed=$(bash "$self" --list-cases 2>&1); rc=$?
  want=$(printf '%s
' $CASES)
  [ "$rc" -eq 0 ] && [ "$listed" = "$want" ] && sok "--list-cases exits 0 and lists the $(wc -w <<<"$CASES") cases" || sno "--list-cases rc=$rc, listed: $(head -c 200 <<<"$listed")"
  # --help prints the usage and runs nothing: no fixture (TMPDIR stays empty), no case, no summary line
  helpdir=$(mktemp -d "${TMPDIR:-/tmp}/pt-help.XXXXXX") && helpout=$(TMPDIR="$helpdir" bash "$self" --help 2>&1); rc=$?
  if [ "$rc" -eq 0 ] && grep -q '^Usage: pipeline.test.sh' <<<"$helpout" && ! grep -qE '^(PASS|FAIL|-- |pipeline tests: )' <<<"$helpout"      && [ -z "$(ls -A "$helpdir")" ]; then sok "--help prints the usage only: no fixture, no case run"
  else sno "--help rc=$rc, fixture dir: $(ls -A "$helpdir" | head -c 100), output: $(head -c 200 <<<"$helpout")"; fi
  rm -rf "$helpdir"
  # the selection (PIPELINE_SELFTEST_CHILD=select prints it and exits before any unit runs): one case runs once, a repeated
  # or comma-listed duplicate selector selects it once, a dependent case brings its prerequisites in order, and a
  # one-case selection is one unit, not the full run
  sel() { PIPELINE_TEST_UNIT= PIPELINE_SELFTEST_CHILD=select bash "$self" "$@" 2>&1; }
  for form in comma repeated; do
    if [ "$form" = comma ]; then args=(--case cli-selftest,cli-selftest)
    else args=(--case cli-selftest --only cli-selftest); fi
    duplicate=$(sel "${args[@]}"); rc=$?
    if [ "$rc" -eq 0 ] && [ "$duplicate" = $'selected:cli-selftest
units:cli-selftest=cli-selftest' ]; then sok "$form duplicate selector selects cli-selftest once"
    else sno "$form duplicate selector rc=$rc, selection: $(head -c 200 <<<"$duplicate")"; fi
  done
  one=$(sel --case tier); rc=$?
  if [ "$rc" -eq 0 ] && [ "$one" = $'selected:tier
units:chain=tier' ]; then sok "--case tier selects one case in one unit, not the full run"
  else sno "--case tier rc=$rc, selection: $(head -c 200 <<<"$one")"; fi
  # a comma list of non-empty names still selects each of them (whitespace around a comma is fine)
  for list in 'tier,status' 'tier, status'; do
    two=$(sel --case "$list"); rc=$?
    if [ "$rc" -eq 0 ] && [ "$two" = $'selected:tier status
units:chain=tier status=status' ]; then sok "--case '$list' selects both cases in their units"
    else sno "--case '$list' rc=$rc, selection: $(head -c 200 <<<"$two")"; fi
  done
  dep=$(sel --case subplan --only subplan); rc=$?
  if [ "$rc" -eq 0 ] && [ "$dep" = $'selected:subplan validate
units:chain=validate,subplan' ]; then sok "--case subplan brings its prerequisite validate once"
  else sno "--case subplan rc=$rc, selection: $(head -c 200 <<<"$dep")"; fi
  all=$(sel); rc=$?
  if [ "$rc" -eq 0 ] && [ "$(sed -n 's/^selected://p' <<<"$all")" = "$CASES" ]; then sok "no selector selects every case"
  else sno "no selector rc=$rc, selection: $(head -c 200 <<<"$all")"; fi
  # the pipeline_route.py case map cannot drift: every group that names factory-pipeline.py symbols must name each
  # `pr.NAME` their static in-module reference closure uses (ast.Name edges between top-level defs and assignments, a
  # superset of tests/affected.py's scope-aware edges), or that group would not run for a change to that function
  prmap=$(python3 -B - "$ROOT" "$self" <<'PRMAP' 2>&1
import ast, re, sys
root, suite = sys.argv[1], sys.argv[2]
FP, PR = 'scripts/factory-pipeline.py', 'scripts/lib/pipeline_route.py'

def tops_of(path):
    found = {}
    for node in ast.parse(open(f'{root}/{path}', encoding='utf-8').read()).body:
        if isinstance(node, (ast.FunctionDef, ast.AsyncFunctionDef, ast.ClassDef)):
            found.setdefault(node.name, []).append(node)
        elif isinstance(node, (ast.Assign, ast.AnnAssign, ast.AugAssign)):
            for target in (node.targets if isinstance(node, ast.Assign) else [node.target]):
                for n in ast.walk(target):
                    if isinstance(n, ast.Name) and isinstance(n.ctx, ast.Store):
                        found.setdefault(n.id, []).append(node)
    return found

tops, pr_tops = tops_of(FP), tops_of(PR)
edges, uses = {}, {}
for name, nodes in tops.items():
    walked = [n for node in nodes for n in ast.walk(node)]
    edges[name] = {n.id for n in walked if isinstance(n, ast.Name) and n.id in tops}
    uses[name] = {n.attr for n in walked if isinstance(n, ast.Attribute) and isinstance(n.value, ast.Name)
                  and n.value.id == 'pr' and n.attr in pr_tops}

def reach(starts):
    seen, todo = set(), list(starts)
    while todo:
        name = todo.pop()
        if name not in seen:
            seen.add(name)
            todo.extend(edges.get(name, ()))
    return set().union(*(uses.get(n, set()) for n in seen))

groups = {}
for line in open(suite, encoding='utf-8'):
    if line.strip() and not line.startswith('#'):
        break
    m = re.match(r'#\s*case-map:\s+(\S+)\s+(.*)', line)
    if m:
        groups.setdefault(m.group(1), []).extend(m.group(2).split())
assert len(groups) > 20, f'read {len(groups)} case-map groups'
assert 'route' in reach(['cmd_validate']), 'the closure lost cmd_validate -> verdict_of -> task_fingerprint -> pr.route'
problems = []
for group, patterns in groups.items():
    fp = {p.split('::', 1)[1] for p in patterns if p.startswith(FP + '::')}
    pr = {p.split('::', 1)[1] for p in patterns if p.startswith(PR + '::')}
    problems += [f'{group}: {PR}::{n} is not a top-level name of it' for n in sorted(pr - set(pr_tops) - {'*'})]
    if '*' in pr or not fp:
        continue
    want = set(pr_tops) if '*' in fp else reach(fp)
    problems += [f'{group}: misses {PR}::{n}' for n in sorted(want - pr)]
print('\n'.join(problems) if problems else f'OK {len(groups)} groups')
PRMAP
  ); rc=$?
  if [ "$rc" -eq 0 ] && [[ $prmap == OK* ]]; then sok "pipeline_route case map names every pr.NAME the groups' factory-pipeline symbols reach ($prmap)"
  else sno "pipeline_route case map rc=$rc: $(head -c 600 <<<"$prmap")"; fi
  total=$((spass + sfail)); echo "pipeline tests: $total run, $spass passed, $sfail failed"
  [ "$sfail" -eq 0 ]; exit
fi
TMP="$(mktemp_win)" || exit 1; [ -d "$TMP" ] || exit 1; trap 'wait; rm -rf "$TMP"' EXIT
export RPG_FACTORY_AGENTS=claude,codex
export RPG_FACTORY_STATE_DIR="$TMP/state" TMPDIR="$TMP" RPG_FACTORY_WORKSPACE="$TMP/ws"
# no personal model policy or routing file of the caller: both default to <state dir>/model-policy.json and
# <state dir>/routing.json under $TMP (the cases that set one do so on purpose)
unset RPG_FACTORY_MODEL_POLICY RPG_FACTORY_ROUTING
# no session transcript of the caller: status and orca-wait print a Context line read from CLAUDE_CONFIG_DIR and
# CODEX_HOME (else the home .claude and .codex), so both point at empty directories under $TMP for every case (the
# context-cost case sets its own copies of tests/fixtures/context-usage)
mkdir -p "$TMP/no-claude-config" "$TMP/no-codex-home"
export CLAUDE_CONFIG_DIR="$TMP/no-claude-config" CODEX_HOME="$TMP/no-codex-home"
# Process starts dominate this suite and python3 -B compiles the 7000-line factory-pipeline.py on every start (the
# main script is never cached): run it through a launcher that loads its bytecode from a cache under $TMP (never the
# repository; set in the process only, children see no such variable), with the same argv[0], __file__, sys.path[0] and
# __main__ namespace. Any other python3 call is untouched.
cat > "$TMP/fp-launch.py" <<'LAUNCH'
import importlib.machinery, os, sys
p = sys.argv[1]
sys.pycache_prefix = os.environ.pop('PIPELINE_TEST_PYC')
code = importlib.machinery.SourceFileLoader('__main__', p).get_code('__main__')
sys.argv = [p] + sys.argv[2:]
sys.path[0] = os.path.dirname(p)
g = sys.modules['__main__'].__dict__
g['__file__'] = p
exec(code, g)
LAUNCH
PIPELINE_MAIN="$P"
python3() {
  if [ "${1:-}" = -B ] && [ "${2:-}" = "$PIPELINE_MAIN" ] && [ "$P" = "$PIPELINE_MAIN" ]; then shift 2; PIPELINE_TEST_PYC="$TMP/pycache" command python3 "$TMP/fp-launch.py" "$PIPELINE_MAIN" "$@"
  else command python3 "$@"; fi
}
# a caller's session note must not leak into any dispatch (the session-note cases set it on purpose)
unset RPG_FACTORY_SESSION_NOTE
# hermetic inside an Orca terminal: no ORCA_* variable, so the default runner is print and --runner agent is allowed
# (the Orca-first cases below set them on purpose)
for v in $(compgen -e | grep '^ORCA_'); do unset "$v"; done
# no real process listing either: cleanup and status read RPG_FACTORY_PROCESS_TABLE (a JSON list; the cases that name
# processes point it at their own fixture)
echo '[]' > "$TMP/proc-none.json"; export RPG_FACTORY_PROCESS_TABLE="$TMP/proc-none.json"
WS="$TMP/ws"; S="$WS/rpg-mmo-server"; C="$WS/IndieRPGMMOAdventure"; T="$TMP/tool"
pass=0; fail=0
# Capture once: consecutive assertions on one command (same arguments, directory, PATH and env prefix, no other
# top-level command in between) share one run of factory-pipeline.py. The DEBUG trap (top level only: functions and
# subshells do not inherit it) drops the capture before every other command - git, a verdict, a file edit, a plan.
# verdict and agents always run (they write state; a dispatch only writes a content-named spec, so it is reused). PIPELINE_TEST_REUSE=0 runs every assertion's command;
# PIPELINE_TEST_REUSE=check also re-runs each reused command and fails the case when its output or exit code differs.
REUSE="${PIPELINE_TEST_REUSE:-1}"; MEMO_KEY=; MEMO_ENV=(); MEMO_OUT=; MEMO_RC=0; MEMO_SPEC=; MEMO_SRC=; reused=0
memo_trap() {
  local c="$BASH_COMMAND" names=()
  while [[ $c =~ ^([A-Za-z_][A-Za-z_0-9]*)=(\"[^\"]*\"|\'[^\']*\'|[^ ]*)\ +(.*)$ ]]; do
    names+=("${BASH_REMATCH[1]}"); c="${BASH_REMATCH[3]}"
  done
  case "${c%% *}" in expect|refute|expect_spec|refute_spec|opath|oref|inorca|st_phase|agree|pp|pp_spec|for) MEMO_ENV=("${names[@]}") ;; *) MEMO_KEY= ;; esac
}
[ "$REUSE" = 0 ] || trap memo_trap DEBUG
# pp <args...>: OUT and RC of `factory-pipeline.py <args>` (stdout and stderr), reused per the capture-once rule
pp() {
  local IFS=$'\x1f' key n env=
  for n in "${MEMO_ENV[@]}"; do env+="$n=${!n-}$IFS"; done
  key="$PWD$IFS$PATH$IFS${ORCA_WORKTREE_ID-}$IFS$env$IFS$*"
  if [ "$REUSE" != 0 ] && [ "$key" = "$MEMO_KEY" ] && [[ "$IFS$*$IFS" != *"${IFS}verdict$IFS"* && "$IFS$*$IFS" != *"${IFS}agents$IFS"* ]]; then
    OUT="$MEMO_OUT"; RC="$MEMO_RC"; reused=$((reused + 1))
    if [ "$REUSE" = check ]; then
      local fresh rc; fresh=$(python3 -B "$P" "$@" 2>&1); rc=$?
      [ "$fresh" = "$OUT" ] && [ "$rc" = "$RC" ] || { fail=$((fail + 1)); echo "FAIL  capture once: a rerun of '$*' differs"; }
    fi
    return
  fi
  python3 -B "$P" "$@" > "$TMP/pp.out" 2>&1; RC=$?; OUT=$(<"$TMP/pp.out")  # no subshell: a fork costs most on Windows
  MEMO_KEY="$key"; MEMO_OUT="$OUT"; MEMO_RC="$RC"; MEMO_SPEC=; MEMO_SRC=
}
# pp_spec <args...>: pp, then SPEC and SRC: the persisted Orca spec the one-line prompt names (and the read's exit code).
# Only the last line that carries the prompt (`--prompt ` or `--spec ` with `Read your task spec at`) is split: OUT also
# holds stderr, and a quote character in a stderr line must not break the parse.
pp_spec() {
  pp "$@"
  if [ -z "$MEMO_SRC" ] || [ "$REUSE" = check ]; then
    MEMO_SPEC=$(read_spec "$OUT"); MEMO_SRC=$?
  fi
  SPEC="$MEMO_SPEC"; SRC="$MEMO_SRC"
}
# read_spec <output>: the persisted spec named by the output's last one-line prompt (stdout and stderr, exit code)
read_spec() {
  python3 -c 'import pathlib,shlex,sys
lines=[l for l in sys.argv[1].splitlines() if ("--prompt " in l or "--spec " in l) and "Read your task spec at " in l]
args=shlex.split(lines[-1]); flag="--prompt" if "--prompt" in args else "--spec"
prompt=args[args.index(flag)+1]
assert prompt.startswith("Read your task spec at ") and prompt.endswith(" and follow it.")
print(pathlib.Path(prompt[len("Read your task spec at "):-len(" and follow it.")]).read_text(encoding="utf-8"))' "$1" 2>&1
}
# has_ere <text> <ere>: grep -qE on the text without a process (bash regex per line; a fork costs most on Windows).
# PIPELINE_TEST_MATCH=check also runs grep and fails on any difference between the two.
CR=$'\r'
has_ere() {
  local line found=1
  while IFS= read -r line; do line=${line%"$CR"}; [[ $line =~ $2 ]] && { found=0; break; }; done <<<"$1"
  if [ "${PIPELINE_TEST_MATCH:-}" = check ]; then
    local g=1; grep -qE -- "$2" <<<"$1" && g=0
    [ "$g" = "$found" ] || { fail=$((fail + 1)); echo "FAIL  matcher differs from grep -E for '$2' (bash $found, grep $g)"; }
  fi
  return "$found"
}
# expect <name> <rc> <grep-regex|-> <args...>: exit code and (optionally) a line of the combined output
expect() {
  local name="$1" want="$2" pat="$3"; shift 3
  local out rc; pp "$@"; out="$OUT"; rc="$RC"
  if [ "$rc" = "$want" ] && { [ "$pat" = - ] || has_ere "$out" "$pat"; }; then pass=$((pass + 1)); echo "PASS  $name"
  else fail=$((fail + 1)); echo "FAIL  $name (rc=$rc, want $want, pattern '$pat')"; sed 's/^/      /' <<<"$out" | head -30; fi
}
# refute <name> <grep-regex> <args...>: the output must NOT contain the pattern (exit code ignored)
refute() {
  local name="$1" pat="$2"; shift 2
  local out; pp "$@"; out="$OUT"
  if has_ere "$out" "$pat"; then fail=$((fail + 1)); echo "FAIL  $name (found '$pat')"; sed 's/^/      /' <<<"$out" | head -20
  else pass=$((pass + 1)); echo "PASS  $name"; fi
}
# Match a rule in the persisted Orca spec, rather than the one-line launch prompt.
expect_spec() {
  local name="$1" pat="$2"; shift 2
  local rc spec
  pp_spec "$@"; rc="$RC"; spec="$SPEC"
  if [ "$rc" = 0 ] && has_ere "$spec" "$pat"; then pass=$((pass + 1)); echo "PASS  $name"
  else fail=$((fail + 1)); echo "FAIL  $name (rc=$rc, pattern '$pat')"; head -20 <<<"$spec"; fi
}
# refute_spec <name> <grep-regex> <args...>: the persisted Orca spec must NOT contain the pattern (exit 0, spec read)
refute_spec() {
  local name="$1" pat="$2"; shift 2
  local rc spec src
  pp_spec "$@"; rc="$RC"; spec="$SPEC"; src="$SRC"
  if [ "$rc" = 0 ] && [ "$src" = 0 ] && [ -n "$spec" ] && ! has_ere "$spec" "$pat"; then pass=$((pass + 1)); echo "PASS  $name"
  else fail=$((fail + 1)); echo "FAIL  $name (rc=$rc, spec rc=$src, found or no spec '$pat')"; head -20 <<<"$spec"; fi
}
gi() { local d="$1"; shift; git -C "$d" -c user.email=t@t -c user.name=t "$@"; }
plan() { printf '%s\n' "$2" > "$TMP/$1.json"; echo "$TMP/$1.json"; }

for d in "$S" "$C" "$T"; do mkdir -p "$d"; git init -q -b develop "$d"; done
mkdir -p "$C/ProjectSettings" "$T/ProjectSettings"; echo "m_EditorVersion: 6000.0.0f1" > "$C/ProjectSettings/ProjectVersion.txt"
cp "$C/ProjectSettings/ProjectVersion.txt" "$T/ProjectSettings/"
for d in "$S" "$C"; do echo base > "$d/README.md"; gi "$d" add -A; gi "$d" commit -qm base; done
cp -R "$S" "$TMP/base-server"
HEAD='"schema":"rpg-factory.pipeline-plan/1","id":"demo","title":"Demo change","topic":"feat/core/demo","deliver":"pr"'

# Independent case groups (model routing, multi-wave currency, QA tiers): every case has its own directories and state
# dir, so they run in the background, at most $PIPELINE_TEST_JOBS at once, while the linear scenario runs; each
# section prints its results at its place, in the original order.
ROUTING_CASES="model-composition kind-lead kind-plan kind-docs kind-policy kind-design kind-code kind-test kind-fix kind-refactor kind-generated overrides-and-qa availability-claude availability-codex marks-and-empty orca-no-auth orca-system-auth orca-account-auth orca-malformed orca-offline codex-provider codex-no-config codex-openai-provider codex-no-base-url codex-invalid-toml codex-non-utf8 codex-api-key codex-override validation followup-validation followup-legacy followup-preview dispatch-claude dispatch-codex status-claude status-codex registry-defaults planned-warning subtask-kind no-probe kinds-single-list enum-copy-original enum-copy-subplan enum-copy-registry codex-header codex-no-auth codex-login codex-env-key codex-openai-auth codex-profile codex-malformed codex-secrets codex-precedence codex-hooks-recorded codex-hooks-untrusted codex-hooks-unknown codex-hooks-disabled codex-hooks-silent"
MULTIWAVE_CASES="shared-path-branch shared-path-review covered direct post-review outside-owner invalid-review missing-review evil-merge task-qa integration-qa report implementer override legacy-implementer serial-covered serial-missing-qa serial-run-lead run-lead-git-error subtask-covered subtask-legacy subtask-direct subtask-post-review subtask-missing-review subtask-evil-merge subtask-same-task subtask-sibling-covered subtask-sibling-pre-start subtask-sibling-unknown-start subtask-sibling-post-review subtask-sibling-outside subtask-sibling-missing subtask-sibling-unpaired subtask-sibling-fingerprint repo-path stack-base stack-two-deps stack-one-integrated stack-xs stack-no-worktree stack-gate-dispatch stack-gate-order stack-gate-correct stack-gate-delta stack-gate-delta-both stack-gate-delta-late stack-gate-missing stack-sync-merge stack-sync-evil stack-sync-verb stack-sync-no-orca stack-dispatch-handoff stack-dispatch-order stack-deps-merged stack-stale-record topic-start-no-deps merged-topic-review-base"
cat > "$TMP/routing-cases.py" <<'ROUTING'
import importlib.util, json, os, pathlib, sys
from unittest.mock import patch
root, tmp, case = sys.argv[1:]
sys.path.insert(0, root + '/scripts/lib')
import pipeline_route as r
pipe = json.loads(pathlib.Path(root + '/registry.json').read_text())['pipeline']
both = {a: {'available': True} for a in pipe['agents']}
if case.startswith('kind-'):
    kind = case[len('kind-'):]
    assert kind in r.KINDS
    assert r.route(pipe, {'kind': kind}, both)[0] == pipe['agent_routing'][kind]
if case == 'overrides-and-qa':
    assert r.route(pipe, {'kind': 'code', 'implementer': 'claude'}, both)[0] == 'claude'
    assert r.warnings(pipe, [{'kind': 'code', 'implementer': 'claude'}])
    assert not r.warnings(pipe, [{'kind': 'code', 'implementer': 'claude', 'reason': 'special expertise'}])
    assert r.warnings(pipe, [{'kind': 'code'}] * 3)
    assert r.roles(pipe, {'kind': 'code'}, both)['qa'][0] == 'claude'
    assert r.roles(pipe, {'kind': 'docs'}, both)['qa'][0] == 'codex'
plan = {'id': 'routing-unit'}
for sole in ('claude', 'codex'):
    if case != 'availability-' + sole:
        continue
    with patch.dict(os.environ, {'RPG_FACTORY_AGENTS': sole}):
        avail = r.available(pipe, plan)
        for kind in r.KINDS:
            roles = r.roles(pipe, {'kind': kind}, avail)
            assert all(agent == sole for agent, why in roles.values()), roles
            assert 'SAME_MODEL (fallback:' in roles['review'][1]
    bindir = pathlib.Path(tmp) / ('only-' + sole)
    bindir.mkdir(exist_ok=True)
    binary = bindir / (pipe['agents'][sole]['bin'] + ('.exe' if os.name == 'nt' else ''))
    binary.write_text('fixture')
    binary.chmod(0o755)
    configdir = pathlib.Path(tmp) / ('config-' + sole)
    configdir.mkdir(exist_ok=True)
    (configdir / 'config.toml').write_text('model_provider = "fixture"\n[model_providers.fixture.http_headers]\nAuthorization = "fixture"\n')
    with patch.dict(os.environ, {'PATH': str(bindir), 'PATHEXT': '.EXE;.CMD', 'CODEX_HOME': str(configdir)}, clear=True):
        avail = r.available(pipe, plan)
        assert all(a == sole for a, why in r.roles(pipe, {'kind': 'code'}, avail).values())
if case == 'marks-and-empty':
    with patch.dict(os.environ, {'RPG_FACTORY_AGENTS': 'claude,codex'}):
        r.mark(plan, 'codex', '401 revoked token')
        assert r.route(pipe, {'kind': 'code'}, r.available(pipe, plan)) == ('claude', 'fallback: codex unavailable')
        r.mark(plan, 'codex')
        assert r.available(pipe, plan)['codex']['available']
    with patch.dict(os.environ, {'RPG_FACTORY_AGENTS': ''}):
        assert 'WARNING' in r.route(pipe, {'kind': 'code'}, r.available(pipe, plan))[1]
import subprocess
for label, payload, down in (
    ('no-auth', json.dumps({'result': {'codex': {'accounts': [], 'systemDefault': {'hasAuth': False}}}}), True),
    ('system-auth', json.dumps({'result': {'codex': {'accounts': [], 'systemDefault': {'hasAuth': True}}}}), False),
    ('account-auth', json.dumps({'result': {'codex': {'accounts': [{}], 'systemDefault': {'hasAuth': False}}}}), False),
    ('malformed', '{"result":null}', True),
):
    if case != 'orca-' + label:
        continue
    with patch.dict(os.environ, {'ORCA_WORKTREE_ID': 'fixture', 'PATH': 'orca-' + label,
                                'CODEX_HOME': tmp + '/missing-account-config',
                                'RPG_FACTORY_STATE_DIR': tmp + '/account-state'}, clear=True), \
         patch('pipeline_route.shutil.which', return_value='/fake'), \
         patch('pipeline_route.subprocess.run', side_effect=lambda args, **kw: subprocess.CompletedProcess(
             args, 0 if args[0] == 'orca' else 1, payload if args[0] == 'orca' else '')):
        avail = r.available(pipe, {'id': 'account-' + label})
        assert avail['claude']['available']
        assert avail['codex']['available'] != down
codex_cases = ('codex-provider', 'codex-no-config', 'codex-openai-provider', 'codex-no-base-url',
               'codex-invalid-toml', 'codex-non-utf8', 'codex-api-key', 'codex-override')
if case in codex_cases:
    codex_home = pathlib.Path(tmp) / case / 'codex-home'
    codex_home.mkdir(parents=True, exist_ok=True)
    provider_config = ('model_provider = "router"\n[model_providers.router]\n'
                       'base_url = "http://127.0.0.1:1/v1"\nenv_key = "ROUTER_KEY"\n'
                       '[model_providers.router.http_headers]\nAuthorization = "secret-header-fixture"\n')
    configs = {
        'codex-provider': provider_config,
        'codex-override': provider_config,
        'codex-openai-provider': 'model_provider = "openai"\n[model_providers.openai]\nbase_url = "http://127.0.0.1:1/v1"\n',
        'codex-no-base-url': 'model_provider = "router"\n[model_providers.router]\nenv_key = "ROUTER_KEY"\n',
        'codex-invalid-toml': 'model_provider = [\n',
    }
    if case in configs:
        (codex_home / 'config.toml').write_text(configs[case], encoding='utf-8')
    if case == 'codex-non-utf8':
        (codex_home / 'config.toml').write_bytes(b'\xff')
    env = {'ORCA_WORKTREE_ID': 'fixture', 'PATH': case, 'CODEX_HOME': str(codex_home),
           'RPG_FACTORY_STATE_DIR': tmp + '/account-state'}
    if case == 'codex-api-key':
        env['OPENAI_API_KEY'] = 'secret-api-key-fixture'
    if case == 'codex-override':
        env['RPG_FACTORY_AGENTS'] = 'claude'
    payload = json.dumps({'result': {'codex': {'accounts': [], 'systemDefault': {'hasAuth': False}}}})
    with patch.dict(os.environ, env, clear=True), \
         patch('pipeline_route.shutil.which', return_value='/fake'), \
         patch('pipeline_route.subprocess.run', side_effect=lambda args, **kw: subprocess.CompletedProcess(
             args, 0 if args[0] == 'orca' else 1, payload if args[0] == 'orca' else '')) as probe:
        # the codex login probe fails: only the API configuration can make codex available
        avail = r.available(pipe, {'id': 'account-' + case})
        assert avail['claude']['available'], avail
        if case == 'codex-provider':
            assert avail['codex'] == {'available': True, 'why': 'codex on PATH; api provider router in config.toml'}, avail
        elif case == 'codex-api-key':
            assert avail['codex'] == {'available': True, 'why': 'codex on PATH; OPENAI_API_KEY set'}, avail
        elif case == 'codex-override':
            assert avail['codex'] == {'available': False, 'why': 'RPG_FACTORY_AGENTS override'}, avail
        else:
            assert not avail['codex']['available'] and 'codex login missing' in avail['codex']['why'], avail
        orca_calls = [c for c in probe.call_args_list if c.args and c.args[0][0] == 'orca']
        if case == 'codex-override':
            probe.assert_not_called()
        else:
            assert len(orca_calls) == 1, probe.call_args_list
        assert all(secret not in repr(avail) for secret in
                   ('secret-header-fixture', 'ROUTER_KEY', 'secret-api-key-fixture')), avail
if case == 'orca-offline':
    with patch.dict(os.environ, {'ORCA_WORKTREE_ID': 'fixture', 'PATH': 'orca-offline',
                                'CODEX_HOME': tmp + '/missing-account-config',
                                'RPG_FACTORY_STATE_DIR': tmp + '/account-state'}, clear=True), \
         patch('pipeline_route.shutil.which', return_value='/fake'), \
         patch('pipeline_route.subprocess.run', side_effect=OSError('offline')):
        avail = r.available(pipe, {'id': 'account-offline'})
        assert avail['claude']['available'] and not avail['codex']['available']
spec = importlib.util.spec_from_file_location('routing_pipeline', root + '/scripts/factory-pipeline.py')
m = importlib.util.module_from_spec(spec)
spec.loader.exec_module(m)
reg = json.loads(pathlib.Path(root + '/registry.json').read_text())
plan = {'schema': m.SCHEMA, 'id': 'route-validation', 'title': 'test', 'topic': 'test',
        'repos': {'plugin': {'path': root}},
        'tasks': [{'id': 't', 'repo': 'plugin', 'kind': 'code', 'implementer': 'claude',
                   'objective': 'x', 'paths': ['scripts/'], 'acceptance': ['x']}]}
if case == 'followup-validation':
    plan['tasks'][0].pop('kind')
    plan['tasks'][0]['implementer'] = 'claude' if r.route(pipe, {}, both)[0] == 'codex' else 'codex'
    assert any('default routing without reason' in w for w in m.validate(plan, reg)['warnings'])
    sub = {'schema': m.SUBPLAN_SCHEMA, 'plan': 'p', 'task': 't', 'subtasks': [
           {'id': 's', 'objective': 'x', 'paths': ['scripts/x'], 'implementer': plan['tasks'][0]['implementer']}]}
    assert any('default routing without reason' in w for w in m.validate_subplan(sub, plan, reg)['warnings'])
    custom = dict(pipe, agent_routing={})
    other = next(agent for agent in pipe['agents'] if agent != pipe['default_implementer'])
    assert r.warnings(custom, [{'implementer': other}])
    assert r.warnings(custom, [{'kind': 'code', 'implementer': other}]) == [
        '?: implementer overrides default routing without reason']
    assert not r.warnings(custom, [{'implementer': other, 'reason': 'expertise'}])
    plan['tasks'][0]['kind'] = 'outside-schema'
    assert m.validate(plan, reg)['errors']
if case == 'followup-legacy':
    with patch.object(m, 'verdict_dir', return_value=tmp + '/legacy-followup'), \
         patch.object(m, 'scope_fingerprint', return_value='current'), \
         patch.object(m, 'repo_info', return_value={'path': root}):
        directory = pathlib.Path(m.verdict_dir(plan))
        directory.mkdir(exist_ok=True)
        legacy = {'task': 't', 'subtask': 'a', 'phase': 'review', 'sha': 'abc',
                  'state': 'FAIL', 'by': 'codex', 'fingerprint': 'current'}
        (directory / 't__sub-a__review.json').write_text(json.dumps(legacy))
        (directory / 't@a__review__b__review.json').write_text(json.dumps(dict(legacy, subtask='a__review__b', state='PASS')))
        assert m.subtask_failures(plan, reg, 't', 'abc')
        current = directory / 't@a__review.json'
        current.write_text(json.dumps(dict(legacy, state='PASS', fingerprint='stale')))
        assert m.subtask_failures(plan, reg, 't', 'abc')
        current.write_text(json.dumps(dict(legacy, state='PASS')))
        assert not m.subtask_failures(plan, reg, 't', 'abc')
        current.rename(directory / 't@a__review__0123456789ab__codex.json')
        assert not m.subtask_failures(plan, reg, 't', 'abc')
if case == 'model-composition':
    policy = m.model_policy.load(reg)
    task = plan['tasks'][0]
    task.pop('implementer', None)
    task.update(kind='code', grade='heavy')
    sub = {'task': task['id'], 'subtasks': [{'id': 's', 'kind': 'code', 'grade': 'light'}]}
    # every session resolves through the step routes over the agents available now: implement prefers the planned
    # implementer (agent_routing code), review and QA avoid the implement route's agent (only it up: SAME_MODEL)
    keys = ('agent', 'model', 'effort', 'step', 'why')
    planned = pipe['agent_routing']['code']
    for agents in ('claude,codex', 'claude', 'codex'):
        with patch.dict(os.environ, {'RPG_FACTORY_AGENTS': agents}):
            errors = []
            row = m.plan_models(plan, reg, errors)['tasks'][task['id']]
            subrow = m.subplan_models(sub, plan, reg, errors)['subtasks']['s']
            avail = agents.split(',')

            def want(step, **kw):
                got = m.model_policy.resolve_step(policy, step, avail, **kw)
                return {k: got[k] for k in keys}
            impl = want('impl-risk', prefer=planned)  # the task is heavy
            assert row['implement'] == impl, row
            assert row['review'] == want('review', avoid=impl['agent']), row
            assert row['qa'] == want('qa-risk', avoid=impl['agent']), row
            simpl = want('mechanical', prefer=planned)  # the subtask is light
            assert subrow['implement'] == simpl, subrow
            assert subrow['review'] == want('review', avoid=simpl['agent']), subrow
            assert all(set(x) == set(keys) for x in (row['implement'], row['review'], row['qa'])), row
            if len(avail) == 2:
                assert row['implement']['agent'] == planned and row['review']['agent'] != planned, row
                assert row['qa']['agent'] != planned and 'SAME_MODEL' not in row['review']['why'], row
            else:
                assert all(row[p]['agent'] == agents for p in ('implement', 'review', 'qa')), row
                assert row['review']['why'].startswith('SAME_MODEL (fallback: '), row
                assert row['qa']['why'].startswith('SAME_MODEL (fallback: '), row
            assert not errors, errors
if case == 'validation':
    assert any('without reason' in w for w in m.validate(plan, reg)['warnings'])
    plan['tasks'][0]['reason'] = 'expertise'
    # the code task names no suite in its checks: that rule is the only warning left (task QA runs the suites the checks name)
    assert [w for w in m.validate(plan, reg)['warnings'] if 'without reason' in w] == []
    assert len([w for w in m.validate(plan, reg)['warnings'] if 'checks name no test suite' in w]) == 1
    plan['tasks'][0]['checks'] = ['tests/routing.test.sh']
    assert not m.validate(plan, reg)['warnings']
    sub = {'schema': m.SUBPLAN_SCHEMA, 'plan': 'p', 'task': 't', 'subtasks': [
           {'id': 's', 'objective': 'x', 'paths': ['scripts/x'], 'implementer': 'gpt'}]}
    assert any('implementer `gpt` is not' in e for e in m.validate_subplan(sub, plan, reg)['errors'])
    sub['subtasks'][0].update(implementer='claude', kind='code')
    assert any('without reason' in w for w in m.validate_subplan(sub, plan, reg)['warnings'])
    sub['subtasks'][0]['reason'] = 'expertise'
    assert not m.validate_subplan(sub, plan, reg)['warnings']
import subprocess
project = pathlib.Path(tmp) / ('routing-project-' + case)
(project / 'ProjectSettings').mkdir(parents=True, exist_ok=True)
(project / 'ProjectSettings/ProjectVersion.txt').write_text('m_EditorVersion: 6000.0.0f1')
plan['repos']['plugin']['path'] = str(project)
plan['repos']['plugin']['base'] = 'main'
planfile = pathlib.Path(tmp) / ('routing-command-plan-' + case + '.json')
plan['tasks'][0].pop('implementer', None)
planfile.write_text(json.dumps(plan))
if case in ('codex-header', 'codex-no-auth', 'codex-login', 'codex-env-key', 'codex-openai-auth',
            'codex-profile', 'codex-malformed', 'codex-secrets', 'codex-precedence'):
    fixture = pathlib.Path(tmp) / ('auth-' + case)
    bindir, home, codexhome = fixture / 'bin', fixture / 'home', fixture / 'codex'
    for directory in (bindir, home, codexhome):
        directory.mkdir(parents=True, exist_ok=True)
    suffix = '.cmd' if os.name == 'nt' else ''
    for binary, body in (('codex', 'exit /b 1\n' if os.name == 'nt' else '#!/bin/sh\nexit 1\n'),
                         ('orca', '@echo {"result":{"codex":{"accounts":[],"systemDefault":{"hasAuth":false}}}}\n'
                          if os.name == 'nt' else '#!/bin/sh\necho \'{"result":{"codex":{"accounts":[],"systemDefault":{"hasAuth":false}}}}\'\n')):
        executable = bindir / (binary + suffix)
        executable.write_text(body)
        executable.chmod(0o755)
    env = {k: v for k, v in os.environ.items() if not k.startswith('ORCA_') and k != 'RPG_FACTORY_AGENTS'}
    env.update(PATH=str(bindir), PATHEXT='.CMD;.EXE', HOME=str(home), USERPROFILE=str(home),
               CODEX_HOME=str(codexhome), ORCA_WORKTREE_ID='fixture', RPG_FACTORY_STATE_DIR=str(fixture / 'state'))
    config = codexhome / 'config.toml'
    secret = 'SENTINEL_PRIVATE_VALUE_8ab7'
    header = 'model_provider = "proxy"\n[model_providers.proxy.http_headers]\nauthorization = "' + secret + '"\n'
    no_auth = json.dumps({'result': {'codex': {'accounts': [], 'systemDefault': {'hasAuth': False}}}})
    def probe(content, login=False, extra=None):
        config.write_text(content)
        with patch.dict(os.environ, dict(env, **(extra or {})), clear=True), \
             patch('pipeline_route.subprocess.run', side_effect=lambda args, **kw: subprocess.CompletedProcess(
                 args, 0 if args[0] == 'orca' or login else 1, no_auth if args[0] == 'orca' else '')):
            return r.available(pipe, {'id': 'auth-' + case})['codex']
    if case == 'codex-header':
        result = probe(header)
        assert result['available'] and 'api provider proxy' in result['why']
    if case == 'codex-no-auth':
        result = probe('')
        assert not result['available'] and all(reason in result['why'] for reason in
            ('no Orca account', 'codex login missing', 'no authenticated api provider'))
    if case == 'codex-login':
        result = probe('', login=True)
        assert result['available'] and 'codex login' in result['why']
    if case == 'codex-env-key':
        content = 'model_provider = "proxy"\n[model_providers.proxy]\nenv_key = "FIXTURE_API_KEY"\n'
        assert not probe(content)['available']
        result = probe(content, extra={'FIXTURE_API_KEY': secret})
        assert result['available'] and 'api provider proxy' in result['why'] and secret not in str(result)
        assert not probe(content, extra={'FIXTURE_API_KEY': ''})['available']
    if case == 'codex-openai-auth':
        content = 'model_provider = "proxy"\n[model_providers.proxy]\nrequires_openai_auth = true\n'
        assert not probe(content)['available']
        r._cache.clear()  # A changed login status starts a new CLI invocation.
        assert probe(content, login=True)['available']
    if case == 'codex-profile':
        content = ('profile = "work"\nmodel_provider = "other"\n[profiles.work]\nmodel_provider = "proxy"\n'
                   '[model_providers.proxy.http_headers]\nAuthorization = "fixture"\n')
        assert 'api provider proxy' in probe(content)['why']
        # CODEX_HOME absent uses HOME/.codex.
        (home / '.codex').mkdir(exist_ok=True)
        (home / '.codex/config.toml').write_text(content)
        fallback_env = dict(env)
        fallback_env.pop('CODEX_HOME')
        with patch.dict(os.environ, fallback_env, clear=True), \
             patch('pipeline_route.subprocess.run', side_effect=lambda args, **kw: subprocess.CompletedProcess(
                 args, 0 if args[0] == 'orca' else 1, no_auth if args[0] == 'orca' else '')):
            assert 'api provider proxy' in r.available(pipe, {'id': 'home-fallback'})['codex']['why']
    if case == 'codex-malformed':
        assert not probe('invalid = [')['available']
    if case == 'codex-secrets':
        assert secret not in str(probe(header))
        key_config = 'model_provider = "proxy"\n[model_providers.proxy]\nenv_key = "FIXTURE_API_KEY"\n'
        for content in (header, key_config):
            config.write_text(content)
            for flags in ([], ['--json']):
                result = subprocess.run([sys.executable, '-B', root + '/scripts/factory-pipeline.py',
                                         'agents', str(planfile)] + flags, capture_output=True, text=True,
                                        env=dict(env, FIXTURE_API_KEY=secret))
                assert result.returncode == 0 and secret not in result.stdout + result.stderr
                assert 'api provider proxy' in result.stdout
        assert all(secret not in p.read_text(errors='replace') for p in (fixture / 'state').rglob('*') if p.is_file())
    if case == 'codex-precedence':
        config.write_text(header)
        with patch.dict(os.environ, dict(env, RPG_FACTORY_AGENTS='claude'), clear=True):
            assert not r.available(pipe, {'id': 'override'})['codex']['available']
        result = subprocess.run([sys.executable, '-B', root + '/scripts/factory-pipeline.py',
                                 'agents', str(planfile), '--down', 'codex', '--json'],
                                capture_output=True, text=True, env=env)
        assert result.returncode == 0 and 'MODEL_UNAVAILABLE' in result.stdout and secret not in result.stdout + result.stderr
if case.startswith('codex-hooks-'):
    # agents reports Codex hook trust for the plan checkouts as a warning only: a fake CODEX_HOME and a plugin-like
    # checkout holding hooks/codex-hooks.json only; never the real home directory or host tools
    fixture = pathlib.Path(tmp) / ('trust-' + case)
    home, codexhome, checkout = fixture / 'home', fixture / 'codex', fixture / 'checkout'
    for directory in (home, codexhome, checkout / 'hooks'):
        directory.mkdir(parents=True, exist_ok=True)
    if case != 'codex-hooks-silent':
        (checkout / 'hooks/codex-hooks.json').write_text(json.dumps({'hooks': {
            'SessionStart': [{'hooks': [{'type': 'command', 'command': 'true'}]}],
            'PreToolUse': [{'matcher': 'Bash', 'hooks': [{'type': 'command', 'command': 'true'}]}]}}))
    trust_plan = json.loads(planfile.read_text())
    trust_plan['repos']['plugin']['path'] = str(checkout)
    trust_planfile = fixture / 'plan.json'
    trust_planfile.write_text(json.dumps(trust_plan))
    dummy = 'DUMMYTRUSTEDHASH0123456789abcdef'
    source = 'rpg-factory@local:hooks/codex-hooks.json'
    def entry(slot, enabled=True):
        return ("[hooks.state.'" + source + ':' + slot + "']\nenabled = " + ('true' if enabled else 'false')
                + '\ntrusted_hash = "' + dummy + '"\n')
    config = codexhome / 'config.toml'
    config.write_bytes({
        'codex-hooks-recorded': entry('session_start:0:0') + entry('pre_tool_use:0:0'),
        'codex-hooks-untrusted': "[hooks.state.'other-plugin@x:hooks/hooks.json:session_start:0:0']\nenabled = true\n"
                                 'trusted_hash = "' + dummy + '"\n',
        'codex-hooks-unknown': 'not = [valid toml\n',
        'codex-hooks-disabled': entry('session_start:0:0', enabled=False) + entry('pre_tool_use:0:0'),
    }.get(case, entry('session_start:0:0') + entry('pre_tool_use:0:0')).encode())
    before = config.read_bytes()
    env = {k: v for k, v in os.environ.items() if not k.startswith('ORCA_') and k != 'RPG_FACTORY_AGENTS'}
    env.update(HOME=str(home), USERPROFILE=str(home), CODEX_HOME=str(codexhome),
               RPG_FACTORY_STATE_DIR=str(fixture / 'state'))
    def agents(chosen, flags=(), registry=None):
        result = subprocess.run([sys.executable, '-B', root + '/scripts/factory-pipeline.py', 'agents',
                                 str(trust_planfile)] + (['--registry', str(registry)] if registry else [])
                                + list(flags), capture_output=True, text=True, env=dict(env, RPG_FACTORY_AGENTS=chosen))
        assert result.returncode == 0, result.stderr
        assert dummy not in result.stdout + result.stderr
        assert config.read_bytes() == before
        return result.stdout
    state = {'codex-hooks-recorded': 'RECORDED', 'codex-hooks-untrusted': 'UNTRUSTED',
             'codex-hooks-unknown': 'UNKNOWN', 'codex-hooks-disabled': 'UNTRUSTED'}.get(case)
    for chosen, line in (('claude,codex', 'codex: available (RPG_FACTORY_AGENTS override)'),
                         ('claude', 'codex: unavailable (RPG_FACTORY_AGENTS override)')):
        out = agents(chosen)
        assert line in out.splitlines(), out  # availability does not depend on the trust state
        rows = [x for x in out.splitlines() if x.startswith('codex hooks: ')]
        if state is None:
            assert rows == [], out
            continue
        assert len(rows) == 1 and rows[0].startswith('codex hooks: ' + state + ' in '), out
        assert os.path.normcase(str(checkout) + ': ') in os.path.normcase(rows[0]), out
        data = json.loads(agents(chosen, ['--json']))
        assert all(isinstance(v, dict) and 'available' in v for v in data.values()), data
        assert data['codex']['available'] == (chosen == 'claude,codex')
        assert [x['state'] for x in data['codex']['codex_hooks_trust']] == [state], data
        assert 'codex_hooks_trust' not in data['claude']
    if state == 'UNTRUSTED':
        assert "Hooks need review" in rows[0] and 'one-time trust step' in rows[0] and 'agents --down codex' in rows[0]
        assert ('not trusted or disabled: SessionStart' in rows[0]) == (case == 'codex-hooks-disabled'), rows[0]
        assert ('no trust entry for SessionStart, PreToolUse' in rows[0]) == (case == 'codex-hooks-untrusted'), rows[0]
    if state == 'UNKNOWN':
        assert 'not valid TOML' in rows[0], rows[0]
    if case == 'codex-hooks-recorded':
        # codex not a pipeline agent: no trust line, no key
        reg = json.loads(pathlib.Path(root + '/registry.json').read_text())
        reg['pipeline']['agents'].pop('codex')
        reg_file = fixture / 'registry-no-codex.json'
        reg_file.write_text(json.dumps(reg))
        out = agents('claude', registry=reg_file)
        assert 'codex' not in out, out
        assert 'codex_hooks_trust' not in agents('claude', ['--json'], registry=reg_file)
if case == 'followup-preview':
    state = tmp + '/preview-state'
    env = dict(os.environ, RPG_FACTORY_AGENTS='claude,codex', RPG_FACTORY_STATE_DIR=state)
    for runner in ('print', 'orca', 'agent'):
        for phase in ('implement', 'review'):
            args = [sys.executable, '-B', root + '/scripts/factory-pipeline.py', 'dispatch', str(planfile),
                    '--task', 't', '--phase', phase, '--runner', runner]
            if phase == 'review':
                args += ['--sha', 'abc1234']
            if runner == 'agent':
                args += ['--orca-unavailable', 'fixture']
            result = subprocess.run(args, capture_output=True, text=True, env=env)
            assert result.returncode == 0, result.stderr
            records = list(pathlib.Path(state).rglob('*.model.json'))
            assert bool(records) == (runner != 'print'), records
            if runner != 'print':
                role = 'implementer' if phase == 'implement' else 'reviewer'
                assert any('__' + role in record.name for record in records), records
                for record in records:
                    record.unlink()
    for reason in (None, 'revoked'):
        args = [sys.executable, '-B', root + '/scripts/factory-pipeline.py', 'agents', str(planfile), '--down', 'codex']
        if reason:
            args += ['--reason', reason]
        result = subprocess.run(args, capture_output=True, text=True, env=env)
        assert result.returncode == 0, result.stderr
        assert result.stdout.count('MODEL_UNAVAILABLE') == 1, result.stdout
        assert ('MODEL_UNAVAILABLE: revoked' if reason else 'MODEL_UNAVAILABLE') in result.stdout
for sole in ('claude', 'codex'):
    if case != 'dispatch-' + sole and case != 'status-' + sole:
        continue
    # own state per case: an implement dispatch records its model, which later review/QA dispatches pair against
    env = dict(os.environ, RPG_FACTORY_AGENTS=sole, RPG_FACTORY_STATE_DIR=tmp + '/state-' + case)
    if case == 'status-' + sole:
        result = subprocess.run([sys.executable, '-B', root + '/scripts/factory-pipeline.py', 'status', str(planfile), '--json'], capture_output=True, text=True, encoding='utf-8', env=env)
        models = json.loads(result.stdout)['models']['t']
        assert all(x['agent'] == sole and x['why'] for x in models.values()), models
        assert 'SAME_MODEL (fallback:' in models['review']['why']
        continue
    for phase in ('lead', 'implement', 'review', 'qa'):
        args = [sys.executable, '-B', root + '/scripts/factory-pipeline.py', 'dispatch', str(planfile),
                '--task', 't', '--phase', phase, '--runner', 'print']
        if phase == 'lead':
            args += ['--agent', 'codex' if sole == 'claude' else 'claude']
        if phase in ('review', 'qa'):
            args += ['--sha', 'abc1234']
        result = subprocess.run(args, capture_output=True, text=True, env=env)
        assert result.returncode == 0, result.stderr
        assert '# agent: ' + sole in result.stdout, result.stdout
        # `model: <task> <role> -> <agent> <model> <effort> (step <step>: <why>)`
        line = next((x for x in result.stderr.splitlines() if x.startswith('model: t ' + phase + ' -> ')), '')
        fields = line.split(' ')
        assert len(fields) > 8 and fields[4] == sole and fields[7] == '(step' and line.endswith(')'), result.stderr
        if phase in ('review', 'qa'):  # avoid the planned implementer (code: codex); only it up: SAME_MODEL
            assert ('SAME_MODEL (fallback: ' in line) == (sole == pipe['agent_routing']['code']), line
        if phase == 'lead':
            assert 'the task lead is ' + sole in result.stderr and 'always' not in result.stderr
            if sole == 'codex':
                first = pipe['models']['routes']['lead']['chain'][0]
                assert f"{first['agent']} {first['model']} {first['effort']}: claude unavailable" in line, line
if case == 'registry-defaults':
    custom = dict(pipe, available_agents=['claude'], agent_routing=dict(pipe['agent_routing'], default='codex'))
    with patch.dict(os.environ, {'RPG_FACTORY_AGENTS': 'claude,codex'}):
        avail = r.available(custom, {'id': 'candidate-set'})
        assert not avail['codex']['available']
        assert avail['codex']['why'] == 'not in pipeline.available_agents'
    assert r.route(custom, {}, both) == ('codex', 'agent_routing.default')
if case == 'planned-warning':
    assert not r.warnings(pipe, [{'kind': k} for k in ('code', 'docs', 'test')])
if case == 'subtask-kind':
    sub = {'schema': m.SUBPLAN_SCHEMA, 'plan': 'p', 'task': 't', 'subtasks': [
           {'id': 's', 'objective': 'x', 'paths': ['scripts/x']}]}
    assert 'subtask s: missing implementer (or kind)' in m.validate_subplan(sub, plan, reg)['errors']
    sub['subtasks'][0]['kind'] = 'code'
    assert not m.validate_subplan(sub, plan, reg)['errors']
if case == 'no-probe':
    import shutil
    orig_run, orig_which, started = subprocess.run, shutil.which, []
    def spy(args, *k, **kw):
        if isinstance(args, (list, tuple)) and list(args[:1]) == ['orca']:
            started.append(args)
            return subprocess.CompletedProcess(args, 0, '{}')
        if isinstance(args, (list, tuple)) and list(args[:1]) == ['codex']:
            return subprocess.CompletedProcess(args, 1, '')
        return orig_run(args, *k, **kw)
    env = {k: v for k, v in os.environ.items() if k != 'RPG_FACTORY_AGENTS'}
    env['ORCA_WORKTREE_ID'] = 'fixture'
    env['CODEX_HOME'] = tmp + '/no-probe-empty-codex-home'
    sub = {'schema': m.SUBPLAN_SCHEMA, 'plan': 'p', 'task': 't', 'subtasks': [
           {'id': 's', 'objective': 'x', 'paths': ['scripts/x'], 'kind': 'code'}]}
    with patch.dict(os.environ, env, clear=True), patch('subprocess.run', spy), \
         patch('shutil.which', lambda n, *a, **k: '/fake' if n in ('orca', 'codex') else orig_which(n, *a, **k)):
        m.validate(plan, reg)
        m.validate_subplan(sub, plan, reg)
        assert not started, started
        r.available(pipe, {'id': 'probe-control'})
        assert started, 'control: available() starts the orca account probe'
    with patch.dict(os.environ, {'RPG_FACTORY_AGENTS': 'claude,codex'}), \
         patch('pipeline_route.fstate.read_json', side_effect=AssertionError('marks read')):
        r.available(pipe, None)  # the planner: no per-run marks
        try:
            r.available(pipe, {'id': 'marks-control'})
            raise RuntimeError('control: a plan reads its marks')
        except AssertionError as e:
            assert 'marks read' in str(e)
if case == 'kinds-single-list':
    import re
    kinds = list(r.KINDS)
    assert set(kinds) == set(pipe['agent_routing']) - {'default'}, pipe['agent_routing']
    def find(node, key, out):
        if isinstance(node, dict):
            for k, v in node.items():
                if k == key:
                    out.append(v)
                find(v, key, out)
        elif isinstance(node, list):
            for v in node:
                find(v, key, out)
        return out
    for name in ('pipeline-plan', 'pipeline-subplan'):
        schema = json.loads(pathlib.Path(root + '/docs/schemas/' + name + '.schema.json').read_text(encoding='utf-8'))
        found = [v['enum'] for v in find(schema, 'kind', []) if isinstance(v, dict) and 'enum' in v]
        assert found and all(e == kinds for e in found), (name, found)
    schema = json.loads(pathlib.Path(root + '/docs/registry.schema.json').read_text(encoding='utf-8'))
    found = [v['propertyNames']['enum'] for v in find(schema, 'agent_routing', []) if isinstance(v, dict) and 'propertyNames' in v]
    assert found and all(e == kinds + ['default'] for e in found), found
    text = pathlib.Path(root + '/scripts/check-registry.sh').read_text(encoding='utf-8')
    assert '--argjson pipeline_kinds "$pipeline_kinds"' in text
if case in ('enum-copy-original', 'enum-copy-subplan', 'enum-copy-registry'):
    import shutil
    sys.path.insert(0, root + '/scripts/lib')
    from shells import find_bash
    bash = find_bash()
    assert bash, 'Git Bash is required for enum-copy registry checks'
    copied = pathlib.Path(tmp) / case
    for name in ('registry.json', 'docs/registry.schema.json', 'docs/schemas/pipeline-plan.schema.json',
                 'docs/schemas/pipeline-subplan.schema.json', 'scripts/check-registry.sh', 'scripts/lib/compat.sh'):
        dest = copied / name; dest.parent.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(pathlib.Path(root) / name, dest)
    shutil.copytree(pathlib.Path(root) / 'docs/schemas/kinds', copied / 'docs/schemas/kinds')
    shutil.copytree(pathlib.Path(root) / 'scripts/checks', copied / 'scripts/checks')
    changed = None
    if case == 'enum-copy-subplan':
        changed = 'docs/schemas/pipeline-subplan.schema.json'
        keys = ('properties', 'subtasks', 'items', 'properties', 'kind', 'enum')
    elif case == 'enum-copy-registry':
        changed = 'docs/registry.schema.json'
        keys = ('properties', 'pipeline', 'properties', 'agent_routing', 'propertyNames', 'enum')
    if changed:
        doc = json.loads((copied / changed).read_text())
        value = doc
        for key in keys:
            value = value[key]
        value.append('drift')
        (copied / changed).write_text(json.dumps(doc))
    result = subprocess.run([bash, str(copied / 'scripts/check-registry.sh'), '--structure-only'],
                            capture_output=True, text=True, env=dict(os.environ, CLAUDE_PLUGIN_ROOT=str(copied)))
    if changed:
        assert result.returncode != 0, result.stdout
        assert ('pipeline kind enum: ' + changed + ' differs from docs/schemas/pipeline-plan.schema.json') in result.stdout, (result.stdout, result.stderr)
    else:
        assert result.returncode == 0, (result.stdout, result.stderr)
print('routing assertions passed')
ROUTING
# Keep each here-document below 64 KiB: Git Bash (MSYS bash 5.2) hung on a larger one (the multiwave script at
# 65569 bytes stalled every run at the next here-document), so the multiwave script is written in two parts.
cat > "$TMP/multiwave.py" <<'MULTIWAVE'
import copy, importlib.util, json, os, pathlib, shutil, subprocess, sys
root, tmp, case = sys.argv[1:]
spec = importlib.util.spec_from_file_location('multiwave_pipeline', root + '/scripts/factory-pipeline.py')
m = importlib.util.module_from_spec(spec); spec.loader.exec_module(m)
reg = json.loads(pathlib.Path(root + '/registry.json').read_text())
work = pathlib.Path(tmp) / ('multiwave-' + case); work.mkdir()
repo = work / 'repo'
variant = ('serial' if case.startswith('serial-') or case == 'stack-no-worktree'
           else 'subtask' if case.startswith('subtask-') else 'base')
shutil.copytree(pathlib.Path(tmp) / 'templates' / variant, repo, ignore=shutil.ignore_patterns('*.lock'))
os.environ['RPG_FACTORY_STATE_DIR'] = str(work / 'state')
def git(*args):
    r = subprocess.run(['git', '-C', str(repo), '-c', 'user.name=test', '-c', 'user.email=t@t', *args],
                       capture_output=True, text=True)
    assert r.returncode == 0, (args, r.stderr)
    return r.stdout.strip()
def commit(text, filename='shared.txt'):
    (repo / filename).write_text(text)
    git('add', filename); git('commit', '-qm', text)
    return git('rev-parse', 'HEAD')
base = git('rev-parse', 'HEAD')
git('switch', '--no-track', '-c', 'topic')
plan = {'schema': m.SCHEMA, 'id': 'multiwave-' + case, 'title': 'test', 'topic': 'topic',
        'repos': {'fixture': {'path': str(repo), 'base': 'main'}},
        'tasks': [{'id': 'a', 'repo': 'fixture', 'kind': 'code', 'objective': 'first',
                   'paths': ['shared.txt'], 'acceptance': ['reviewed']},
                  {'id': 'b', 'repo': 'fixture', 'kind': 'code', 'objective': 'second',
                   'paths': ['shared.txt'], 'acceptance': ['reviewed'], 'deps': ['a']}]}
pf = work / 'plan.json'; plan['_path'] = str(pf)
if case.startswith('subtask-'):
    plan['tasks'][0]['paths'] = ['.']  # task owns the directory, subtask owns only shared.txt
    plan['tasks'][1]['paths'] = ['shared.txt', 'outside.txt']
def save():
    pf.write_text(json.dumps(plan))
save()
if case == 'repo-path':
    workspace = work / 'workspace'; workspace.mkdir()
    for marker in reg['workspace']['root_markers']:
        (workspace / marker).mkdir(parents=True, exist_ok=True)
    os.environ[reg['workspace']['root_env']] = str(workspace)
    for value in ('$' + reg['workspace']['root_env'] + '/repo', '${' + reg['workspace']['root_env'] + '}/repo'):
        plan['repos']['fixture']['path'] = value
        assert m.repo_info(plan, reg, 'fixture')['path'] == str(workspace / 'repo')
    plan['repos']['fixture']['path'] = str(repo)
    assert m.repo_info(plan, reg, 'fixture')['path'] == str(repo)
    plan['repos']['fixture']['path'] = 'repo'
    assert m.repo_info(plan, reg, 'fixture')['path'] == str(repo)
    print(case + ' assertions passed')
    sys.exit(0)

def pipeline_cli(*args):
    if os.environ.get('PIPELINE_TEST_CLI') == 'process':
        return subprocess.run([sys.executable, '-B', root + '/scripts/factory-pipeline.py', *args],
                              capture_output=True, text=True)
    import contextlib, io
    out, err = io.StringIO(), io.StringIO()
    argv = sys.argv
    try:
        sys.argv = [root + '/scripts/factory-pipeline.py', *args]
        m.pr._cache.clear()  # availability probes belong to one CLI invocation
        with contextlib.redirect_stdout(out), contextlib.redirect_stderr(err):
            try:
                rc = m.main()
            except SystemExit as exc:
                rc = exc.code
    finally:
        sys.argv = argv
    return subprocess.CompletedProcess(args, rc, out.getvalue(), err.getvalue())

def cli(*args, rc=0):
    r = pipeline_cli(*args)
    assert r.returncode == rc, (args, r.stdout, r.stderr)
    return r
def verdict(task, phase, sha, by='claude', extra=()):
    return cli('verdict', str(pf), '--task', task, '--phase', phase, '--sha', sha,
               '--by', by, '--state', 'PASS', *extra)
def record(task, phase):
    return m.verdict_of(plan, reg, task, phase)[0]
def stale_a(expected):
    g = m.gate(plan, reg)
    blockers = [b for b in g['blockers'] if b.startswith('a: review is STALE')]
    row = m.task_status(plan, reg, plan['tasks'][0], 2)[0]
    stale = [n for n in row['notes'] if n.startswith('review at') and 'STALE' in n]
    assert bool(blockers) == expected, g
    assert bool(stale) == expected, row
    if expected:
        assert 'shared.txt' in blockers[0] and 'shared.txt' in stale[0]
    return g, row
import contextlib, re, shlex
@contextlib.contextmanager
def no_orca():
    """shutil.which finds no orca (in-process CLI): no real Orca is called."""
    real_which = shutil.which
    def which(cmd, *args, **kw):
        if os.path.splitext(os.path.basename(str(cmd)))[0].lower() == 'orca':
            return None
        return real_which(cmd, *args, **kw)
    shutil.which = which
    try:
        yield
    finally:
        shutil.which = real_which
def argv_lines(out):
    """Each printed line split back into its argv (orca_cmd.quote is shell quoting); [] for a line that is no command."""
    rows = []
    for line in out.splitlines():
        try:
            rows.append(shlex.split(line))
        except ValueError:
            rows.append([])
    return rows
def arg_of(argv, name):
    return argv[argv.index(name) + 1]
def same_path(p, q):
    return m.norm_wt(os.path.realpath(str(p))) == m.norm_wt(os.path.realpath(str(q)))
def spec_of(out):
    """The text of the spec file a printed launch prompt points at, or None."""
    for argv in argv_lines(out):
        for x in argv:
            hit = re.match(r'Read your task spec at (.+?\.md) and follow it\.', x)
            if hit:
                return pathlib.Path(hit.group(1)).read_text(encoding='utf-8')
    return None
def assert_unstacked_lead(tid='b'):
    """`dispatch --phase lead --runner orca` of a task that never stacks: the unchanged handoff, no stack record."""
    with no_orca():
        r = cli('dispatch', str(pf), '--task', tid, '--phase', 'lead', '--runner', 'orca')
    assert 'worktree add' not in r.stdout and 'stacks on' not in r.stderr, (r.stdout, r.stderr)
    for text in (r.stdout, spec_of(r.stdout) or ''):
        assert 'Implement now' not in text and 'run no verify' not in text, text
    assert m.stack_record(plan, tid) is None, m.stack_record(plan, tid)
if case == 'serial-run-lead':
    # a no-worktree repo with two serial tasks (gate: per-task QA): a task owning docs/ with review and QA PASS keeps both
    # when only a run lead file (docs/plans/<id>/report.md) changed since; another owned docs file makes both STALE
    plan['tasks'][0]['paths'] = ['docs/']
    plan['tasks'][1]['paths'] = ['shared.txt']
    save()
    assert not m.repo_info(plan, reg, 'fixture')['worktrees']
    (repo / 'docs').mkdir()
    a = commit('a', 'docs/a.md')
    verdict('a', 'review', a); verdict('a', 'qa', a)
    b = commit('b', 'shared.txt')
    verdict('b', 'review', b); verdict('b', 'qa', b)
    verdict('integration:fixture', 'qa', b)
    a10 = a[:10]
    lead = 'docs/plans/' + plan['id'] + '/report.md'
    kept = {'review': 'a: review at ' + a10 + ' covers HEAD: only run lead files changed since (' + lead + ')',
            'QA': 'a: QA at ' + a10 + ' covers HEAD: only run lead files changed since (' + lead + ')'}
    def a_stale(g):
        return [x for x in g['blockers'] if x.startswith('a: ') and 'STALE' in x]
    g = m.gate(plan, reg)
    assert not a_stale(g) and not [n for n in g['notes'] if 'only run lead files' in n], g
    # (1) a commit of only the run lead's report.md: gate and status keep review and QA, and say so
    (repo / 'docs/plans' / plan['id']).mkdir(parents=True)
    h1 = commit('report', lead)
    verdict('integration:fixture', 'qa', h1)
    g = m.gate(plan, reg)
    assert not a_stale(g), g
    assert kept['review'] in g['notes'] and kept['QA'] in g['notes'], g['notes']
    row = m.task_status(plan, reg, plan['tasks'][0], 2)[0]
    assert not [n for n in row['notes'] if 'STALE' in n] and not row['stale'], row
    assert kept['review'][3:] in row['notes'] and kept['QA'][3:] in row['notes'], row['notes']
    assert row['phase'] == 'qa', row
    # (2) another owned file after it: gate keeps both verdicts STALE, no NOTE, and status agrees
    commit('other', 'docs/other.md')
    verdict('integration:fixture', 'qa', git('rev-parse', 'HEAD'))
    g = m.gate(plan, reg)
    assert any(x.startswith('a: QA is STALE - owned paths changed after ' + a10) for x in g['blockers']), g['blockers']
    assert any(x.startswith('a: review is STALE - owned paths changed after ' + a10 + ': docs/other.md') for x in g['blockers']), g['blockers']
    assert not [n for n in g['notes'] if n.startswith('a: ') and 'only run lead files' in n], g['notes']
    row = m.task_status(plan, reg, plan['tasks'][0], 2)[0]
    assert [n for n in row['notes'] if n.startswith('review at ' + a10 + ' is STALE') and 'docs/other.md' in n], row
    assert 'review' in row['stale'] and not [n for n in row['notes'] if 'only run lead files' in n], row
    print(case + ' assertions passed')
    sys.exit(0)
if case == 'run-lead-git-error':
    # fail safe: when git errors make _uncovered_changes fall back to the owned paths (failed=True), a run lead file among
    # them is NOT dropped, so the verdict stays STALE and no NOTE is printed. Without the failed flag, uncovered_changes
    # would filter the owned run lead file out ([]) and lead_files_only would report it as the only change: STALE lost.
    lead = 'docs/plans/' + plan['id'] + '/report.md'
    plan['tasks'][0]['paths'] = [lead]
    save()
    task = plan['tasks'][0]
    start = git('rev-parse', 'HEAD')
    (repo / 'docs/plans' / plan['id']).mkdir(parents=True)
    tip = commit('report', lead)
    # control: git works, only the run lead file changed: nothing is uncovered and the NOTE names it
    assert m.uncovered_changes(plan, reg, task, start, tip) == []
    assert m.lead_files_only(plan, reg, task, start, tip) == [lead]
    assert m.lead_files_note(plan, reg, task, 'review', start, tip).startswith('review at ' + start[:10] + ' covers HEAD')
    # git error 1: the diff of the owned paths fails (net unknown, per-commit files fall back to the owned paths)
    real_git = m.git
    m.git = lambda repo_path, *a: (None, 1) if a[:2] == ('diff', '--name-only') else real_git(repo_path, *a)
    try:
        assert m.uncovered_pair(plan, reg, task, start, tip)[1] is True
        assert m.uncovered_changes(plan, reg, task, start, tip) == [lead]
        assert m.lead_files_only(plan, reg, task, start, tip) == []
        assert m.lead_files_note(plan, reg, task, 'review', start, tip) is None
    finally:
        m.git = real_git
    # git error 2: the verdict SHA is no ancestor of the target (an unusable range): the owned paths, flagged failed
    git('switch', '--no-track', '-c', 'side', start)
    side = commit('side', 'side.txt')
    git('switch', 'topic')
    assert m.uncovered_pair(plan, reg, task, side, tip) == ([lead], True)
    assert m.uncovered_changes(plan, reg, task, side, tip) == [lead]
    assert m.lead_files_only(plan, reg, task, side, tip) == []
    assert m.lead_files_note(plan, reg, task, 'QA', side, tip) is None
    print(case + ' assertions passed')
    sys.exit(0)
if case.startswith('serial-'):
    a = commit('a')
    verdict('a', 'review', a); verdict('a', 'qa', a)
    b = commit('b')
    verdict('b', 'review', b)
    if case != 'serial-missing-qa':
        verdict('b', 'qa', b)
    verdict('integration:fixture', 'qa', b)
    g, row = stale_a(case == 'serial-missing-qa')
    if case == 'serial-covered':
        assert g['state'] == 'READY_FOR_PR', g
        assert row['phase'] == 'qa', row
    else:
        assert any(x.startswith('a: QA is STALE') for x in g['blockers']), g
    print(case + ' assertions passed')
    sys.exit(0)
if case == 'stack-no-worktree':
    # a no-worktree repo (Unity marker): tasks share plan.topic one at a time, nothing stacks
    a = commit('a')
    info = m.repo_info(plan, reg, 'fixture')
    assert not info['worktrees'], info
    assert m.stackable(plan, reg, info, plan['tasks'][1]) is None
    assert m.start_base(plan, info, plan['tasks'][1], reg) == (info['base_sha'] or info['base'])
    assert_unstacked_lead()
    print(case + ' assertions passed')
    sys.exit(0)
if case == 'merged-topic-review-base':
    # a task cut from main that merged the topic (another integrated task's file): the review, verify and QA diff starts
    # at the topic commit it merged, so that file is no scope finding; not merged, or once integrated, the base stays
    info = m.repo_info(plan, reg, 'fixture')
    start_main = info['base_sha'] or info['base']
    other = commit('other task', 'other.txt')  # integrated on the topic: a file task a does not own
    git('switch', '--no-track', '-c', 'topic-a', start_main)
    own = commit('a own', 'shared.txt')
    assert m.review_base(info, plan['topic'], start_main, own) == (start_main, None)
    git('merge', '--no-ff', '-q', '-m', 'merge topic', 'topic')
    merged = git('rev-parse', 'HEAD')
    rb, note = m.review_base(info, plan['topic'], start_main, merged)
    assert rb == other and note and 'merge-base(topic, sha)' in note, (rb, note)
    assert git('diff', '--name-only', rb + '...' + merged) == 'shared.txt', rb
    # the merge on a child branch, the task branch tip before it: start_base keeps main, the review diff does not
    git('branch', 'topic-a--s1', merged); git('reset', '-q', '--hard', own)
    assert m.start_base(plan, info, plan['tasks'][0], reg) == start_main
    out = cli('dispatch', str(pf), '--task', 'a', '--phase', 'review', '--sha', merged, '--runner', 'print').stdout
    assert 'git diff ' + other + '...' + merged in out and 'git diff ' + start_main + '...' not in out, out
    # integrated: the candidate is on the topic, review_base keeps its answer for a branch cut from main
    git('switch', 'topic'); git('merge', '--no-ff', '-q', '-m', 'integrate a', merged)
    assert m.review_base(info, plan['topic'], start_main, merged) == (start_main, None)
    print(case + ' assertions passed')
    sys.exit(0)
if case == 'topic-start-no-deps':
    # a no-deps task cut from a topic that is ahead of main starts at the topic: its review base, own start and the
    # affected selection see only its own delta, not the topic's earlier wave; the same task cut from main keeps main
    ta = plan['tasks'][0]
    info = m.repo_info(plan, reg, 'fixture')
    start_main = info['base_sha'] or info['base']
    aspec = importlib.util.spec_from_file_location('affected_mod', root + '/tests/affected.py')
    aff = importlib.util.module_from_spec(aspec); aspec.loader.exec_module(aff)
    aff.ROOT = str(repo)  # affected.changed() reads the throwaway repo
    wave1 = commit('wave 1', 'wave1.txt')  # on the topic: ahead of main, a file task a does not own
    assert m.start_base(plan, info, ta, reg) == start_main  # no task branch yet: a fresh dispatch keeps the base
    git('switch', '--no-track', '-c', 'topic-a')
    ca = commit('a own', 'shared.txt')
    def fork_of(base):
        """The commit a base (branch name or SHA) forks from ca: where the review diff `base...ca` starts."""
        return git('merge-base', base, ca)
    start = m.start_base(plan, info, ta, reg)
    assert start in (plan['topic'], wave1), start
    rb, note = m.review_base(info, plan['topic'], start, ca)
    assert note is None and fork_of(rb) == wave1, (rb, note, wave1)
    os_ = m.own_start(plan, reg, info, ta, ca)
    assert os_ and fork_of(os_) == wave1, (os_, wave1)
    # affected selection: the task's own file only; against main it would also pull the topic's earlier file
    assert aff.changed(rb) == ['shared.txt'], aff.changed(rb)
    assert aff.changed(os_) == ['shared.txt'], aff.changed(os_)
    assert aff.changed(start_main) == ['shared.txt', 'wave1.txt'], aff.changed(start_main)
    # verify dispatch: the tier command and the review diff start at the topic, not at main
    (repo / 'tests').mkdir()
    (repo / 'tests' / 'run-all.sh').write_text('case "$1" in --list-suites) printf "tests/x.test.sh\\n"; exit 0 ;; esac\n'
                                              'exit 1\n', newline='\n')
    (repo / '.git' / 'info').mkdir(exist_ok=True)
    with open(repo / '.git' / 'info' / 'exclude', 'a') as f:
        f.write('\ntests/\n')
    out = cli('dispatch', str(pf), '--task', 'a', '--phase', 'verify', '--sha', ca, '--runner', 'print').stdout
    assert '--affected --base ' + rb in out and 'git diff ' + rb + '...' + ca in out, out
    assert '--affected --base ' + start_main + ' ' not in out and 'git diff ' + start_main + '...' not in out, out
    # the same task cut from main (the topic is ahead of it, the branch does not contain the topic's commit): main
    git('switch', 'topic'); git('branch', '-D', 'topic-a')
    git('switch', '--no-track', '-c', 'topic-a', start_main)
    cm = commit('a own from main', 'shared.txt')
    assert m.start_base(plan, info, ta, reg) == start_main
    assert m.own_start(plan, reg, info, ta, cm) == start_main
    rb2, note2 = m.review_base(info, plan['topic'], m.start_base(plan, info, ta, reg), cm)
    assert rb2 == start_main and note2 is None, (rb2, note2)
    assert aff.changed(rb2) == ['shared.txt'], aff.changed(rb2)
    print(case + ' assertions passed')
    sys.exit(0)
MULTIWAVE
cat >> "$TMP/multiwave.py" <<'MULTIWAVE'
git('switch', '--no-track', '-c', 'topic-a')
a = commit('a')
if case in ('shared-path-branch', 'shared-path-review'):
    # Ordered tasks share a changelog; B has no covering PASS for its later edit.
    for task in plan['tasks']:
        task['paths'] = ['CHANGELOG.md']
    save()
    a = commit('a changelog', 'CHANGELOG.md')
    verdict('a', 'review', a)
    git('switch', 'topic'); git('merge', '--no-ff', '-qm', 'merge a', 'topic-a')
    git('switch', '--no-track', '-c', 'topic-b')
    b = commit('b changelog', 'CHANGELOG.md')
    if case == 'shared-path-review':
        cli('verdict', str(pf), '--task', 'b', '--phase', 'review', '--sha', b,
            '--by', 'claude', '--state', 'FAIL', '--note', 'needs fixes')
    git('switch', 'topic'); git('merge', '--no-ff', '-qm', 'merge b', 'topic-b')
    head = git('rev-parse', 'HEAD')
    if case == 'shared-path-review':
        git('branch', '-D', 'topic-b')
    assert m.uncovered_changes(plan, reg, plan['tasks'][0], a, head) == ['CHANGELOG.md']
    row = m.task_status(plan, reg, plan['tasks'][0], len(plan['tasks']))[0]  # status() rows omit the internal 'stale'
    blocker = next(x for x in m.gate(plan, reg)['blockers'] if x.startswith('a: review is STALE'))
    for text in (blocker, row['stale']['review'], *[n for n in row['notes'] if n.startswith('review at')]):
        assert 'CHANGELOG.md (changed by later task b)' in text, text
        assert 'delta review of a at the integration HEAD' in text, text
        assert 'dispatch <plan> --task a --phase review --sha ' + head in text, text
        assert 'verdict <plan> --task a --phase review --sha ' + head in text, text
        assert "--by <reviewer> --state PASS --note 'delta after b'" in text, text
    verdict('a', 'review', head, extra=('--note', 'delta after b'))
    assert m.uncovered_changes(plan, reg, plan['tasks'][0], head, head) == []
    assert not any(x.startswith('a: review is STALE') for x in m.gate(plan, reg)['blockers'])
    row = m.task_status(plan, reg, plan['tasks'][0], len(plan['tasks']))[0]  # status() rows omit the internal 'stale'
    assert not row['stale'].get('review'), row
    print(case + ' assertions passed')
    sys.exit(0)
if case.startswith('stack-'):
    # stacked dispatch: a dependent task starts on its one in-flight dependency's tip, recorded by SHA
    info = m.repo_info(plan, reg, 'fixture')
    tb = plan['tasks'][1]
    def status_row(tid):
        return next(r for r in m.status(plan, reg)['tasks'] if r['id'] == tid)
    if case == 'stack-xs':
        plan['tier'] = 'XS'; save()
        assert m.stackable(plan, reg, info, tb) is None
        # a tier XS task has no task branch: it starts at the base, deps or not (its commits are read by owned path)
        assert m.start_base(plan, info, tb, reg) == m.start_base(plan, info, tb) == (info['base_sha'] or info['base'])
        # a two-task plan is no tier XS plan: the lead dispatch of the dependent is refused (invalid plan, exit 1),
        # nothing printed or stacked
        with no_orca():
            r = cli('dispatch', str(pf), '--task', 'b', '--phase', 'lead', '--runner', 'orca', rc=1)
        assert not r.stdout and 'plan is invalid' in r.stderr and 'tier XS' in r.stderr, (r.stdout, r.stderr)
        assert 'worktree add' not in r.stdout + r.stderr and 'stacks on' not in r.stdout + r.stderr, (r.stdout, r.stderr)
        assert m.stack_record(plan, 'b') is None, m.stack_record(plan, 'b')
        # a valid tier XS plan (one prose task): the XS lead steps, unchanged
        plan['tasks'] = [{'id': 'x', 'repo': 'fixture', 'kind': 'docs', 'objective': 'note',
                          'paths': ['notes.md'], 'acceptance': ['ok']}]
        save()
        assert_unstacked_lead('x')
        print(case + ' assertions passed')
        sys.exit(0)
    if case in ('stack-two-deps', 'stack-one-integrated'):
        plan['tasks'].append({'id': 'c', 'repo': 'fixture', 'kind': 'code', 'objective': 'third',
                              'paths': ['c.txt'], 'acceptance': ['reviewed']})
        tb['deps'] = ['a', 'c']; save()
        git('switch', 'topic'); git('switch', '--no-track', '-c', 'topic-c')
        c = commit('c', 'c.txt')
        if case == 'stack-two-deps':
            # two in-flight dependencies (a and c candidates): the dependent keeps waiting
            assert m.stackable(plan, reg, info, tb) is None
            assert m.start_base(plan, info, tb, reg) not in (a, c)
            row = status_row('b')
            assert row['phase'] == 'pending' and any(n.startswith('waits for') for n in row['notes']), row
            assert not any('stackable' in n or 'stacked' in n for n in row['notes']), row
        else:
            # c reviewed and merged into plan.topic (integrated), a still a candidate: b stacks on a
            verdict('c', 'review', c)
            git('switch', 'topic'); git('merge', '--no-ff', '-m', 'merge c', 'topic-c')
            assert status_row('c')['phase'] == 'integrated'
            assert m.stackable(plan, reg, info, tb) == {'dep': 'a', 'branch': 'topic-a', 'sha': a}
        print(case + ' assertions passed')
        sys.exit(0)
    if case == 'stack-deps-merged':
        # a's branch is merged into the topic (--no-ff) but its verdicts leave it candidate or reviewed (none, or STALE):
        # it counts as settled, so b is not stackable, starts from the topic and gets no stack record
        tb['paths'] = ['b.txt']; save()
        assert m.stackable(plan, reg, info, tb) == {'dep': 'a', 'branch': 'topic-a', 'sha': a}  # before the merge
        git('switch', 'topic'); git('merge', '--no-ff', '-m', 'merge a', 'topic-a')
        topic_head = git('rev-parse', 'HEAD')
        assert topic_head != a
        def lead_b(leftover):
            """`dispatch --phase lead --runner orca` of b: a worktree cut from the topic HEAD, no stack note or record."""
            if leftover:  # the record of an earlier dispatch, written while a was still in flight
                m.fstate.write_json(m.stack_file(plan, 'b'), {'dep': 'a', 'branch': 'topic-a', 'sha': a, 'at': 't'})
                assert m.stack_record(plan, 'b')
            with no_orca():
                r = cli('dispatch', str(pf), '--task', 'b', '--phase', 'lead', '--runner', 'orca')
            adds = [x for x in argv_lines(r.stdout) if x[:2] == ['git', '-C'] and x[3:5] == ['worktree', 'add']]
            assert len(adds) == 1, r.stdout
            add = adds[0]
            assert add[5:8] == ['--no-track', '-b', 'topic-b'] and len(add) == 10, add
            assert add[-1] in (plan['topic'], topic_head) and add[-1] != a, add
            assert 'stacks on' not in r.stdout + r.stderr and 'stacked on' not in r.stdout + r.stderr, (r.stdout, r.stderr)
            for text in (r.stdout, spec_of(r.stdout) or ''):
                assert 'Implement now' not in text and 'run no verify' not in text, text
            assert not pathlib.Path(m.stack_file(plan, 'b')).exists()
            assert m.stack_record(plan, 'b') is None, m.stack_record(plan, 'b')
        for variant in ('no-review', 'stale-review'):
            if variant == 'stale-review':
                verdict('a', 'review', a)
                plan['tasks'][0]['acceptance'] = ['reviewed', 'changed after the review']; save()  # a's PASS is STALE
            assert status_row('a')['phase'] in m.STACK_PHASES, (variant, status_row('a'))
            assert m.stackable(plan, reg, info, tb) is None, variant
            assert m.start_base(plan, info, tb, reg) == plan['topic'], variant
            assert not any('stackable' in n or 'stacked' in n for n in status_row('b')['notes']), status_row('b')
            lead_b(False)  # no leftover record: none is written
            lead_b(True)   # a leftover record: removed by the fresh dispatch
        print(case + ' assertions passed')
        sys.exit(0)
    if case == 'stack-stale-record':
        # a leftover b__stack.json names a's tip, but topic-b was cut from the topic after a was merged into it: the
        # record is ignored by stack_base, stack_gate, verify dispatch, status and the gate
        tb['paths'] = ['b.txt']; save()
        git('switch', 'topic'); git('merge', '--no-ff', '-m', 'merge a', 'topic-a')
        git('switch', '--no-track', '-c', 'topic-b', 'topic')
        bh = commit('b', 'b.txt')
        m.fstate.write_json(m.stack_file(plan, 'b'), {'dep': 'a', 'branch': 'topic-a', 'sha': a, 'at': 't'})
        assert m.stack_record(plan, 'b')['sha'] == a
        assert m.stack_record_live(plan, info, tb) is None
        assert m.stack_base(plan, reg, info, tb, bh) is None
        assert m.stack_gate(plan, reg, info, tb, bh) is None
        # a has no review PASS: a live record would make b's verify dispatch exit 2 (`has no current review PASS`)
        r = cli('dispatch', str(pf), '--task', 'b', '--phase', 'verify', '--sha', bh, '--runner', 'print')
        assert r.stdout and 'has no current review PASS' not in r.stderr and 'stacked on' not in r.stdout, (r.stdout, r.stderr)
        row = status_row('b')
        assert not any('stacked on' in n or 'sync:' in n for n in row['notes']), row
        assert not any(x['dep'] == 'a' for x in m.stack_groups(plan, reg)), m.stack_groups(plan, reg)
        # b's review PASS is recorded (a live record would refuse it) and merged after a: no stack blocker at the gate
        cli('verdict', str(pf), '--task', 'b', '--phase', 'review', '--sha', bh, '--by', 'claude', '--state', 'PASS')
        assert record('b', 'review')['sha'] == bh
        git('switch', 'topic'); git('merge', '--no-ff', '-m', 'merge b', 'topic-b')
        blockers = m.gate(plan, reg)['blockers']
        assert not any(x.startswith('b: stacked on a') or 'integrated before its dependency' in x for x in blockers), blockers
        print(case + ' assertions passed')
        sys.exit(0)
    if case.startswith(('stack-gate-', 'stack-sync-')):
        # stacked dispatch, part 2: the stack gate keeps unverified dependency code out; a owns shared.txt, b owns b.txt
        tb['paths'] = ['b.txt']; save()
        def stacked_b(review_a):
            """b's stack record on a (a candidate, or reviewed at a), then topic-b cut at a with b's own commit."""
            if review_a:
                verdict('a', 'review', a)
            cli('dispatch', str(pf), '--task', 'b', '--phase', 'lead', '--runner', 'print')
            rec = m.stack_record(plan, 'b')
            assert rec and rec['dep'] == 'a' and rec['branch'] == 'topic-a' and rec['sha'] == a, rec
            git('switch', '--no-track', '-c', 'topic-b', a)
            return commit('b', 'b.txt')
        def b_dispatch(phase, sha, rc=0):
            return cli('dispatch', str(pf), '--task', 'b', '--phase', phase, '--sha', sha, '--runner', 'print', rc=rc)
        def b_verdict(phase, sha, state='PASS', rc=0):
            return cli('verdict', str(pf), '--task', 'b', '--phase', phase, '--sha', sha, '--by', 'claude',
                       '--state', state, rc=rc)
        def fix_a():
            """a fixes shared.txt in a2 on topic-a and passes review there; back on topic-b."""
            git('switch', 'topic-a')
            a2 = commit('a2')
            verdict('a', 'review', a2)
            git('switch', 'topic-b')
            return a2
        def integrate(*branches):
            git('switch', 'topic')
            for branch in branches:
                git('merge', '--no-ff', '-m', 'merge ' + branch, branch)
            return git('rev-parse', 'HEAD')
        def blockers():
            return m.gate(plan, reg)['blockers']
        if case == 'stack-gate-dispatch':
            bh = stacked_b(False)
            # a has no review: verify, review and QA of b wait, and a PASS of b is refused (a FAIL is not)
            for phase in ('verify', 'review', 'qa'):
                r = b_dispatch(phase, bh, rc=2)
                assert 'has no current review PASS' in r.stderr and not r.stdout, (phase, r.stdout, r.stderr)
            g = m.stack_gate(plan, reg, info, tb, bh)
            assert g and g['dep'] == 'a' and g['merge'] is None and 'has no current review PASS' in g['reason'], g
            row = status_row('b')
            assert row['phase'] == 'candidate', row
            assert any(n.startswith('verify waits:') and 'has no current review PASS' in n for n in row['notes']), row
            assert row['next'] is None, row
            for phase in ('review', 'qa'):
                r = b_verdict(phase, bh, rc=2)
                assert 'refused:' in r.stderr and 'has no current review PASS' in r.stderr, (phase, r.stderr)
                assert m.verdict_of(plan, reg, 'b', phase)[0] is None, phase
            b_verdict('review', bh, state='FAIL')
            assert record('b', 'review')['state'] == 'FAIL' and record('b', 'review')['sha'] == bh
            pathlib.Path(m.verdict_file(plan, 'b', 'review')).unlink()  # back to an unreviewed candidate
            # a passes review at a fix a2 that b's HEAD lacks: the gate names the merge of a's branch, never a rebase
            a2 = fix_a()
            r = b_dispatch('verify', bh, rc=2)
            assert 'is not in' in r.stderr and 'git merge topic-a' in r.stderr and not r.stdout, (r.stdout, r.stderr)
            g = m.stack_gate(plan, reg, info, tb, bh)
            assert g and g['dep'] == 'a' and g['merge'] == 'topic-a' and a2[:10] in g['reason'], g
            r = b_verdict('review', bh, rc=2)
            assert 'refused:' in r.stderr and 'is not in' in r.stderr, r.stderr
            assert m.verdict_of(plan, reg, 'b', 'review')[0] is None
            row = status_row('b')
            assert row['phase'] == 'candidate', row
            assert any(n.startswith('verify waits:') and 'is not in' in n for n in row['notes']), row
            assert row['next'] and 'merge' in row['next'] and 'topic-a' in row['next'], row
            # after the merge of a's PASS into b, verify runs and b's review PASS is recorded
            git('merge', '--no-ff', '-m', 'merge a', 'topic-a')
            merged = git('rev-parse', 'HEAD')
            assert m.stack_gate(plan, reg, info, tb, merged) is None
            b_dispatch('verify', merged)
            b_verdict('review', merged)
            assert record('b', 'review')['state'] == 'PASS' and record('b', 'review')['sha'] == merged
            assert not any(n.startswith('verify waits:') for n in status_row('b')['notes'])
        elif case in ('stack-gate-order', 'stack-gate-correct', 'stack-gate-delta', 'stack-gate-delta-both',
                      'stack-gate-delta-late'):
            bh = stacked_b(True)
            assert m.stack_gate(plan, reg, info, tb, bh) is None
            b_verdict('review', bh)
            # b reviewed while a is not integrated: the dependency integrates first
            row = status_row('b')
            assert row['phase'] == 'reviewed', row
            assert any(n.startswith('integrate a first') and 'git merge --no-ff' in n for n in row['notes']), row
            assert row['next'] is None, row
            if case == 'stack-gate-order':
                head = integrate('topic-b')  # the dependent first: it carries a in, unintegrated on its own
                g = blockers()
                assert any(x.startswith('b: integrated before its dependency a') for x in g), g
                # a delta review of a at the integration HEAD does not hide the order: the dependency PASS b contains
                # is the one at a, and its merge point is still after b's
                git('switch', 'topic')
                verdict('a', 'review', head)
                g = blockers()
                assert any(x.startswith('b: integrated before its dependency a') for x in g), g
                # b's own delta review at that HEAD (its earlier PASS is on its task branch) keeps the blocker: b's
                # merge brings a's PASS in at the same first-parent position, so the merge points tie
                b_verdict('review', head)
                assert record('b', 'review')['sha'] == head, record('b', 'review')
                g = blockers()
                assert any(x.startswith('b: integrated before its dependency a') for x in g), g
            elif case == 'stack-gate-delta-late':
                # the dependent integrated first (it carries a in), one more commit on topic, then b reviewed again at
                # that later HEAD without re-reviewing a: the delta SHA is an integration commit, never b's own merge
                # point, so the order blocker stays (b's earlier PASS merged at the same position as a's)
                integrate('topic-b')
                git('commit', '-q', '--allow-empty', '-m', 'chore: later integration commit')
                late = git('rev-parse', 'HEAD')
                b_verdict('review', late)
                assert record('b', 'review')['sha'] == late, record('b', 'review')
                g = blockers()
                assert any(x.startswith('b: integrated before its dependency a') for x in g), g
            elif case == 'stack-gate-delta-both':
                # a and b integrated in order, then delta reviews of BOTH at the integration HEAD: b's earlier PASS
                # (on its task branch) contains a's PASS merged strictly earlier, so no stacked blocker remains
                head = integrate('topic-a', 'topic-b')
                verdict('a', 'review', head)
                b_verdict('review', head)
                assert record('a', 'review')['sha'] == head and record('b', 'review')['sha'] == head
                g = blockers()
                assert not any('integrated before its dependency' in x for x in g), g
                assert not any("lacks a's review PASS" in x for x in g), g
                assert not any(x.startswith('b: stacked on a') for x in g), g
            elif case == 'stack-gate-delta':
                # a and b integrated in order, then a delta review of a at the integration HEAD (a's latest review is
                # no longer an ancestor of b's reviewed commit): the gate keeps using the PASS b actually contains
                head = integrate('topic-a', 'topic-b')
                g = blockers()
                assert not any('integrated before its dependency' in x or "lacks a's review PASS" in x for x in g), g
                verdict('a', 'review', head)
                assert record('a', 'review')['sha'] == head, record('a', 'review')
                g = blockers()
                assert not any('integrated before its dependency' in x for x in g), g
                assert not any("lacks a's review PASS" in x for x in g), g
                assert not any(x.startswith('b: stacked on a') for x in g), g
            else:
                integrate('topic-a', 'topic-b')
                g = blockers()
                assert not any('integrated before its dependency' in x or "lacks a's review PASS" in x for x in g), g
                assert not any(x.startswith(('a: review is STALE', 'b: review is STALE')) for x in g), g
        elif case == 'stack-sync-verb':
            # stacked dispatch, part 3: `sync --task a` tells each stacked dependent whose HEAD lacks a's tip
            import re
            plan['tasks'].append({'id': 'c', 'repo': 'fixture', 'kind': 'code', 'objective': 'third',
                                  'paths': ['c.txt'], 'acceptance': ['reviewed'], 'deps': ['a']})
            tb['orca_run'] = 'run_B'; save()
            leads = {}
            for tid in ('c', 'b'):  # a is a candidate, topic-b and topic-c do not exist yet: both stack on a
                leads[tid] = cli('dispatch', str(pf), '--task', tid, '--phase', 'lead', '--runner', 'print').stdout
                rec = m.stack_record(plan, tid)
                assert rec and rec['dep'] == 'a' and rec['branch'] == 'topic-a' and rec['sha'] == a, (tid, rec)
            leads['a'] = cli('dispatch', str(pf), '--task', 'a', '--phase', 'lead', '--runner', 'print').stdout
            # the stacked lead merges its dependency's moves at each subtask boundary, never rebases;
            # every lead in a worktree repo tells its own dependents with `sync --send`
            lb = leads['b']
            assert 'at each subtask boundary' in lb and '`git merge topic-a`' in lb and 'never rebase' in lb, lb
            for tid, out in leads.items():
                assert re.search(r'sync <plan> --task (' + tid + r'|<id>) --send', out), (tid, out)
            # b in the main checkout, c in a worktree of its own, each with its own commit on a
            git('switch', '--no-track', '-c', 'topic-b', a)
            bh = commit('b', 'b.txt')
            wtc = work / 'wt-c'
            git('worktree', 'add', '-b', 'topic-c', str(wtc), a)
            def gitc(*args):
                r = subprocess.run(['git', '-C', str(wtc), '-c', 'user.name=test', '-c', 'user.email=t@t', *args],
                                   capture_output=True, text=True)
                assert r.returncode == 0, (args, r.stderr)
                return r.stdout.strip()
            (wtc / 'c.txt').write_text('c')
            gitc('add', 'c.txt'); gitc('commit', '-qm', 'c')
            a2 = fix_a()  # a moves to a2 on topic-a; b's HEAD lacks it
            gitc('merge', '--no-ff', '-m', 'sync a', 'topic-a')  # c is up to date
            ch = gitc('rev-parse', 'HEAD')
            # the fake orca answers `worktree list` with git's own worktree paths (8.3 short paths stay comparable)
            wt_rows, cur = [], None
            for line in git('worktree', 'list', '--porcelain').splitlines():
                if line.startswith('worktree '):
                    cur = line[len('worktree '):]
                elif line.startswith('branch ') and line.endswith(('/topic-b', '/topic-c')):
                    wt_rows.append({'id': 'wt_' + line[-1], 'path': cur})
            assert sorted(r['id'] for r in wt_rows) == ['wt_b', 'wt_c'], wt_rows
            fb = work / 'fakebin'; fb.mkdir()
            orca_log = work / 'orca.log'
            (fb / 'fake_orca.py').write_text(
                'import json, os, sys\n'
                'with open(' + repr(str(orca_log)) + ', "a", encoding="utf-8") as fh:\n'
                '    fh.write(json.dumps(sys.argv[1:]) + "\\n")\n'
                'if sys.argv[1:3] == ["worktree", "list"]:\n'
                '    print(json.dumps({"ok": True, "result": {"worktrees": ' + json.dumps(wt_rows) + '}})); sys.exit(0)\n'
                'if sys.argv[1:3] == ["orchestration", "send"] and not os.environ.get("FAKE_ORCA_SEND_FAIL"):\n'
                '    print(json.dumps({"ok": True, "result": {}})); sys.exit(0)\n'
                'print("error: run not found", file=sys.stderr); sys.exit(1)\n', encoding='utf-8')
            if os.name == 'nt':
                (fb / 'orca.cmd').write_text('@"' + sys.executable + '" "%~dp0fake_orca.py" %*\r\n', newline='')
            else:
                (fb / 'orca').write_text('#!/bin/sh\nexec "' + sys.executable + '" "$(dirname "$0")/fake_orca.py" "$@"\n')
                (fb / 'orca').chmod(0o755)
            old_path = os.environ['PATH']
            os.environ['PATH'] = str(fb) + os.pathsep + old_path
            def sends():
                calls = ([json.loads(x) for x in orca_log.read_text(encoding='utf-8').splitlines()]
                         if orca_log.exists() else [])
                return [c for c in calls if c[:2] == ['orchestration', 'send']]
            def opt(call, name):
                return call[call.index(name) + 1]
            def sync(*extra, rc=0):
                return cli('sync', str(pf), '--task', 'a', *extra, rc=rc).stdout
            try:
                # without --send: b's merge command and its send command, c up to date, nothing sent
                out = sync()
                lines = out.splitlines()
                assert lines and lines[0].startswith('sync: a at ' + a2[:10] + ' (topic-a)'), out
                bl = [x for x in lines if x.startswith('b: a moved to ' + a2[:10] + ', not in HEAD ' + bh[:10])]
                assert len(bl) == 1 and 'merge topic-a' in bl[0] and 'rebase' not in bl[0], out
                assert any(x.startswith('  send: orca orchestration send --to run:run_B --type status') for x in lines), out
                assert 'c: up to date (HEAD ' + ch[:10] + ' contains a@' + a2[:10] + ')' in out, out
                assert not any(x.startswith('c: a moved') for x in lines) and 'sent to' not in out, out
                assert sends() == [], sends()
                rec = m.sync_record(plan, 'b')
                assert rec and rec['dep'] == 'a' and rec['ref'] == 'topic-a' and rec['sha'] == a2, rec
                assert 'merge topic-a' in rec['command'] and rec['to'] == 'run:run_B' and not rec['sent'] and rec['at'], rec
                assert pathlib.Path(m.sync_file(plan, 'b')).is_file()
                assert m.sync_record(plan, 'c') is None and not pathlib.Path(m.sync_file(plan, 'c')).exists()
                # with --send: exactly one status message, to b's lead Run
                out = sync('--send')
                assert '  sent to run:run_B' in out.splitlines(), out
                s = sends()
                assert len(s) == 1, s
                assert opt(s[0], '--to') == 'run:run_B' and opt(s[0], '--type') == 'status', s
                assert opt(s[0], '--subject') == 'sync: a moved to ' + a2[:10], s
                assert 'merge topic-a' in opt(s[0], '--body'), s
                assert m.sync_record(plan, 'b')['sent'], m.sync_record(plan, 'b')
                # a failing send is an error (exit 1), never hidden
                os.environ['FAKE_ORCA_SEND_FAIL'] = '1'
                try:
                    r = pipeline_cli('sync', str(pf), '--task', 'a', '--send')
                finally:
                    del os.environ['FAKE_ORCA_SEND_FAIL']
                assert r.returncode == 1 and '  send FAILED (run:run_B): ' in r.stdout + r.stderr, (r.stdout, r.stderr)
                # without orca_run: b's lead is addressed by its worktree, from orca's worktree list
                del tb['orca_run']; save()
                orca_log.unlink()
                out = sync('--send')
                assert '  sent to @worktree:wt_b' in out.splitlines(), out
                s = sends()
                assert len(s) == 1 and opt(s[0], '--to') == '@worktree:wt_b', s
                assert m.sync_record(plan, 'b')['to'] == '@worktree:wt_b', m.sync_record(plan, 'b')
            finally:
                os.environ['PATH'] = old_path
            # status shows the sync note on b until b's HEAD contains a2, never on c
            note = [n for n in status_row('b')['notes'] if n.startswith('sync:')]
            assert len(note) == 1 and note[0].startswith('sync: a moved to ' + a2[:10]), note
            assert 'merge topic-a' in note[0] and 'never rebase' in note[0], note
            assert not any(n.startswith('sync:') for n in status_row('c')['notes'])
            git('merge', '--no-ff', '-m', 'sync a', 'topic-a')
            merged = git('rev-parse', 'HEAD')
            assert not any(n.startswith('sync:') for n in status_row('b')['notes']), status_row('b')
            out = sync()
            assert 'b: up to date (HEAD ' + merged[:10] + ' contains a@' + a2[:10] + ')' in out, out
            assert m.sync_record(plan, 'b') is None and not pathlib.Path(m.sync_file(plan, 'b')).exists()
        elif case == 'stack-sync-no-orca':
            # without Orca the verb still prints every command and exits 0; an unknown task is a usage error
            tb['orca_run'] = 'run_B'; save()
            bh = stacked_b(False)
            a2 = fix_a()
            real_which = shutil.which
            def which(cmd, *args, **kw):
                if os.path.splitext(os.path.basename(str(cmd)))[0].lower() == 'orca':
                    return None
                return real_which(cmd, *args, **kw)
            shutil.which = which
            try:
                out = cli('sync', str(pf), '--task', 'a', '--send').stdout
            finally:
                shutil.which = real_which
            lines = out.splitlines()
            assert any(x.startswith('b: a moved to ' + a2[:10] + ', not in HEAD ' + bh[:10]) and 'merge topic-a' in x
                       for x in lines), out
            assert any(x.startswith('  send: orca orchestration send') for x in lines), out
            assert '  not sent: orca is not on PATH' in lines, out
            rec = m.sync_record(plan, 'b')
            assert rec and rec['sha'] == a2 and not rec['sent'], rec
            r = cli('sync', str(pf), '--task', 'zz', rc=2)
            assert 'unknown task zz' in r.stderr, (r.stdout, r.stderr)
        elif case == 'stack-gate-missing':
            bh = stacked_b(True)
            b_verdict('review', bh)
            a2 = fix_a()  # a's current PASS moves to a2, which b's reviewed commit lacks
            g = blockers()
            assert any(x.startswith('b: stacked on a: review ' + bh[:10]) and "lacks a's review PASS" in x
                       and a2[:10] in x for x in g), g
        else:
            # b syncs a's fix a2 into topic-b: a clean merge is a sync merge, a resolution in a's file is not
            bh = stacked_b(False)
            a2 = fix_a()
            if case == 'stack-sync-merge':
                git('merge', '--no-ff', '-m', 'sync a', 'topic-a')
            else:
                assert case == 'stack-sync-evil', case
                git('merge', '--no-ff', '--no-commit', 'topic-a')
                (repo / 'shared.txt').write_text('evil sync resolution')
                git('add', 'shared.txt'); git('commit', '-qm', 'evil sync a')
            sync = git('rev-parse', 'HEAD')
            b_verdict('review', sync)
            head = integrate('topic-a', 'topic-b')
            g = blockers()
            stale = [x for x in g if x.startswith('a: review is STALE')]
            if case == 'stack-sync-merge':
                assert m.uncovered_changes(plan, reg, plan['tasks'][0], a2, head) == []
                assert not stale, g
                # c (after b) edits a's file: the net diff since a2 is no longer empty, so only the sync-merge
                # credit keeps the clean sync merge in topic-b (before c's start, b does not own shared.txt) off a
                plan['tasks'].append({'id': 'c', 'repo': 'fixture', 'kind': 'code', 'objective': 'third',
                                      'paths': ['shared.txt'], 'acceptance': ['reviewed'], 'deps': ['b']})
                save()
                git('switch', 'topic'); git('switch', '--no-track', '-c', 'topic-c')
                c = commit('c')
                verdict('c', 'review', c)
                head = integrate('topic-c')
                assert m.uncovered_changes(plan, reg, plan['tasks'][0], a2, head) == []
                g = blockers()
                assert not any(x.startswith('a: review is STALE') for x in g), g
            else:
                assert m.uncovered_changes(plan, reg, plan['tasks'][0], a2, head) == ['shared.txt']
                assert stale and 'shared.txt' in stale[0], g
        print(case + ' assertions passed')
        sys.exit(0)
    def trees():
        """(main checkout, {branch: path}) from git's own `worktree list --porcelain` (8.3 short paths stay comparable)."""
        main, rows, cur = None, {}, None
        for line in git('worktree', 'list', '--porcelain').splitlines():
            if line.startswith('worktree '):
                cur = line[len('worktree '):]
                main = main or cur
            elif line.startswith('branch refs/heads/'):
                rows[line[len('branch refs/heads/'):]] = cur
        return main, rows
    if case == 'stack-dispatch-handoff':
        # stacked dispatch, part 4: the Orca handoff of a stacked lead cuts a sibling worktree at the dependency's tip
        tb['paths'] = ['b.txt']; save()
        sibling = ("task b stacks on a@" + a[:10] + " (topic-a): a sibling worktree beside the integration checkout, "
                   "not a child of a's worktree")
        def lead_b():
            r = cli('dispatch', str(pf), '--task', 'b', '--phase', 'lead', '--runner', 'orca')
            rows = argv_lines(r.stdout)
            def find(pred):
                hits = [i for i, x in enumerate(rows) if pred(x)]
                assert len(hits) == 1, (hits, r.stdout)
                return hits[0]
            i_add = find(lambda x: x[:2] == ['git', '-C'] and x[3:5] == ['worktree', 'add'])
            # the set runs only once orca-wait saw Orca list the new worktree: `<pipeline> orca-wait ... && orca worktree set`
            after = lambda x: x[x.index('&&') + 1:] if '&&' in x else []
            i_set = find(lambda x: after(x)[:3] == ['orca', 'worktree', 'set'])
            i_launch = find(lambda x: x[:3] == ['orca', 'agent', 'launch'])
            assert i_add < i_set < i_launch, r.stdout
            add, wset, launch = rows[i_add], after(rows[i_set]), rows[i_launch]
            wait = rows[i_set][:rows[i_set].index('&&')]
            assert wait[:2] == ['python3', '-B'] and wait[2].replace('\\', '/').endswith('factory-pipeline.py'), wait
            assert wait[-3:-1] == ['orca-wait', '--worktree'] and same_path(wait[-1], add[8]), (wait, add)
            assert add[5:8] == ['--no-track', '-b', 'topic-b'] and len(add) == 10 and add[-1] == a, add
            assert os.path.basename(add[8].replace('\\', '/').rstrip('/')) == 'topic-b', add
            assert same_path(arg_of(wset, '--worktree').removeprefix('path:'), add[8]), (wset, add)
            assert arg_of(wset, '--display-name') == 'topic-b', wset
            assert arg_of(wset, '--workspace-status') == 'in-progress', wset
            assert same_path(arg_of(launch, '--worktree').removeprefix('path:'), add[8]), (launch, add)
            assert 'topic-a--' not in r.stdout + r.stderr, (r.stdout, r.stderr)
            assert sibling in r.stderr, r.stderr
            rec = m.stack_record(plan, 'b')
            assert rec and rec['dep'] == 'a' and rec['branch'] == 'topic-a' and rec['sha'] == a, rec
            return r, add, arg_of(wset, '--parent-worktree').removeprefix('path:'), launch
        with no_orca():
            # no integration checkout (the main checkout is on topic-a): beside the repo checkout, parent the main checkout
            main, rows = trees()
            assert 'topic' not in rows, rows
            r, add, parent, launch = lead_b()
            assert same_path(add[8], os.path.join(os.path.dirname(main.rstrip('/\\')), 'topic-b')), (add, main)
            assert same_path(parent, main), (parent, main)
            # an integration checkout (topic): the sibling goes beside it and Orca's parent is it, never topic-a's worktree
            git('worktree', 'add', str(work / 'int'), 'topic')
            main, rows = trees()
            integ = rows['topic']
            assert same_path(integ, work / 'int') and same_path(rows['topic-a'], main), rows
            leftover = m.sync_file(plan, 'b')  # a sync record of an earlier, removed task branch
            m.fstate.write_json(leftover, {'dep': 'a', 'ref': 'topic-a', 'sha': a, 'command': 'git merge topic-a',
                                           'at': 't'})
            assert pathlib.Path(leftover).is_file()
            r, add, parent, launch = lead_b()
            assert not pathlib.Path(leftover).exists(), leftover
            assert m.sync_record(plan, 'b') is None
            assert same_path(add[8], os.path.join(os.path.dirname(integ.rstrip('/\\')), 'topic-b')), (add, integ)
            assert same_path(parent, integ), (parent, integ)
            assert not same_path(parent, rows['topic-a']), (parent, rows)
            # the stacked lead implements at once and runs no verify before status clears it
            text = spec_of(r.stdout)
            assert text is not None, r.stdout
            assert ("Stacked on a: your worktree is a sibling cut from a@" + a[:10] + ", not a child of its worktree. "
                    "Implement now, in parallel with a's verify; run no verify, review or QA dispatch before "
                    "`<pipeline> status <plan>` clears it") in text, text
            # an unstacked lead (a) has none of it
            ra = cli('dispatch', str(pf), '--task', 'a', '--phase', 'lead', '--runner', 'print')
            assert 'Implement now' not in ra.stdout and 'run no verify' not in ra.stdout, ra.stdout
        print(case + ' assertions passed')
        sys.exit(0)
    if case == 'stack-dispatch-order':
        # stacked siblings b and c on a: status and cleanup name the merge order, never a child of a's worktree
        plan['tasks'].append({'id': 'c', 'repo': 'fixture', 'kind': 'code', 'objective': 'third',
                              'paths': ['c.txt'], 'acceptance': ['reviewed'], 'deps': ['a']})
        tb['paths'] = ['b.txt']; save()
        order = ['topic-a', 'topic-b', 'topic-c']
        note = ("stacked siblings b, c on a: sibling worktrees, not children of a's worktree; merge order "
                "topic-a, then topic-b, then topic-c into topic (dependency first, git merge --no-ff); "
                "git branch -d a branch only after its merge")
        def gitw(path, *args):
            r = subprocess.run(['git', '-C', str(path), '-c', 'user.name=test', '-c', 'user.email=t@t', *args],
                               capture_output=True, text=True)
            assert r.returncode == 0, (args, r.stderr)
            return r.stdout.strip()
        with no_orca():
            for tid in ('b', 'c'):  # a is a candidate, topic-b and topic-c do not exist yet: both stack on a
                cli('dispatch', str(pf), '--task', tid, '--phase', 'lead', '--runner', 'print')
                rec = m.stack_record(plan, tid)
                assert rec and rec['dep'] == 'a' and rec['branch'] == 'topic-a' and rec['sha'] == a, (tid, rec)
            heads = {}
            for tid in ('b', 'c'):
                wt = work / ('wt-' + tid)
                git('worktree', 'add', '-b', 'topic-' + tid, str(wt), a)
                (wt / (tid + '.txt')).write_text(tid)
                gitw(wt, 'add', tid + '.txt'); gitw(wt, 'commit', '-qm', tid)
                heads[tid] = gitw(wt, 'rev-parse', 'HEAD')
            for tid in ('a', 'b', 'c'):
                row = status_row(tid)
                assert note in row['notes'], (tid, row)
            groups = m.stack_groups(plan, reg)
            assert len(groups) == 1, groups
            g = groups[0]
            assert g['repo'] == 'fixture' and g['dep'] == 'a' and g['dependents'] == ['b', 'c'], g
            assert g['order'] == order and g['text'] == note, g
            out = cli('cleanup', str(pf), rc=1).stdout
            lines = out.splitlines()
            assert any(x.startswith("  STACK fixture: stacked siblings b, c on a: ") for x in lines), out
            assert '  STACK fixture: ' + note in lines, out
            assert not any('child of a' in x for x in lines), out
            assert m.cleanup(plan, reg)['stacked'][0]['order'] == order
            # a sync record naming another dependency (c) than b's stack dependency (a) shows no sync note
            m.fstate.write_json(m.sync_file(plan, 'b'), {'dep': 'c', 'ref': 'topic-c', 'sha': heads['c'],
                                                         'command': 'git merge topic-c', 'at': 't'})
            assert not any(n.startswith('sync:') for n in status_row('b')['notes']), status_row('b')
            os.remove(m.sync_file(plan, 'b'))
            # review a, b and c, then integrate in the merge order (dependency first), as the run lead does
            verdict('a', 'review', a); verdict('b', 'review', heads['b']); verdict('c', 'review', heads['c'])
            git('switch', 'topic')
            for branch in order:
                git('merge', '--no-ff', '-m', 'merge ' + branch, branch)
            for tid in ('a', 'b', 'c'):
                row = status_row(tid)
                assert row['phase'] in ('integrated', 'qa'), (tid, row)
                assert not any('stacked siblings' in n for n in row['notes']), (tid, row)
            cl = m.cleanup(plan, reg)
            assert len(cl['stacked']) == 1 and cl['stacked'][0]['order'] == order, cl['stacked']
            merged = 'topic-a (merged), then topic-b (merged), then topic-c (merged)'
            assert merged in cl['stacked'][0]['text'], cl['stacked']
            assert any(' branch -d topic-a' in x for x in cl['commands']), cl['commands']
            out = cli('cleanup', str(pf), rc=1).stdout
            assert any(x.startswith('  STACK fixture: ') and merged in x for x in out.splitlines()), out
            assert not any('child of a' in x for x in out.splitlines()), out
            # worktrees removed and branches deleted after their merges: no stack group left
            for tid in ('b', 'c'):
                git('worktree', 'remove', str(work / ('wt-' + tid)))
            git('branch', '-d', *order)
            assert m.stack_groups(plan, reg) == [], m.stack_groups(plan, reg)
            r = pipeline_cli('cleanup', str(pf))
            assert not any(x.startswith('  STACK') for x in r.stdout.splitlines()), r.stdout
        print(case + ' assertions passed')
        sys.exit(0)
    assert case == 'stack-base', case
    # a is a candidate (no review): b is stackable on a's tip and its spec base is that tip
    assert m.stackable(plan, reg, info, tb) == {'dep': 'a', 'branch': 'topic-a', 'sha': a}
    assert m.start_base(plan, info, tb, reg) == a
    row = status_row('b')
    assert row['phase'] == 'pending' and any('stackable on a@' + a[:10] in n for n in row['notes']), row
    assert row['next'] and '--phase lead' in row['next'], row
    assert m.stack_record(plan, 'b') is None
    # the stack record lives outside task_fingerprint: a verdict recorded on b before it stays current
    verdict('b', 'review', a)
    fingerprint = m.scope_fingerprint(plan, reg, 'b')
    lead = cli('dispatch', str(pf), '--task', 'b', '--phase', 'lead', '--runner', 'print')
    assert '"base": ' + json.dumps(a) in lead.stdout, lead.stdout
    rec = m.stack_record(plan, 'b')
    assert rec and rec['dep'] == 'a' and rec['branch'] == 'topic-a' and rec['sha'] == a and rec.get('at'), rec
    assert len(rec['sha']) == 40 and all(ch in '0123456789abcdef' for ch in rec['sha']), rec
    assert pathlib.Path(m.stack_file(plan, 'b')).is_file()
    assert m.scope_fingerprint(plan, reg, 'b') == fingerprint
    kept, stale = m.verdict_of(plan, reg, 'b', 'review')
    assert kept and kept['sha'] == a and stale is False, (kept, stale)
    pathlib.Path(m.verdict_file(plan, 'b', 'review')).unlink()  # b's own review comes later, at its own commit
    verdict('a', 'review', a)  # the stack gate: b's verify and QA dispatch wait for a's review PASS in b's HEAD
    # a stand-in run-all (untracked, excluded) so verify prints the QA tier command with its --affected --base
    (repo / 'tests').mkdir()
    (repo / 'tests' / 'run-all.sh').write_text('case "$1" in --list-suites) printf "tests/x.test.sh\\n"; exit 0 ;; esac\n'
                                              'exit 1\n', newline='\n')
    (repo / '.git' / 'info').mkdir(exist_ok=True)
    with open(repo / '.git' / 'info' / 'exclude', 'a') as f:
        f.write('\ntests/\n')
    git('switch', '--no-track', '-c', 'topic-b', a)
    bh = commit('b')
    assert m.own_start(plan, reg, info, tb, bh) == a
    def verify_out(sha):
        return cli('dispatch', str(pf), '--task', 'b', '--phase', 'verify', '--sha', sha, '--runner', 'print').stdout
    out = verify_out(bh)
    assert '--affected --base ' + a in out and 'git diff ' + a + '...' + bh in out, out
    for other in (base, 'main ', 'topic '):
        assert '--affected --base ' + other not in out, (other, out)
    # per-task QA of the stacked task: the same own-delta base past the dependency
    qa = cli('dispatch', str(pf), '--task', 'b', '--phase', 'qa', '--sha', bh, '--runner', 'print').stdout
    assert '--affected --base ' + a in qa, qa
    # a moves on: status of b names the stack and the dependency's new tip, with the merge as next command
    git('switch', 'topic-a')
    a2 = commit('a2', 'a-extra.txt')
    git('switch', 'topic-b')
    row = status_row('b')
    assert row['phase'] == 'candidate', row
    assert any('stacked on a@' + a[:10] in n for n in row['notes']), row
    assert any('a now at ' + a2[:10] + ' not in HEAD' in n for n in row['notes']), row
    assert row['next'] and 'merge' in row['next'] and 'topic-a' in row['next'], row
    # after merging a's new tip into b, the moved note is gone and the verify base is that tip
    git('merge', '--no-ff', '-m', 'merge a', 'topic-a')
    merged = git('rev-parse', 'HEAD')
    row = status_row('b')
    assert not any('now at' in n for n in row['notes']), row
    out = verify_out(merged)
    assert '--affected --base ' + a2 in out and '--affected --base ' + a + ' ' not in out, out
    print(case + ' assertions passed')
    sys.exit(0)
if case.startswith('subtask-'):
    m.pr.record(plan, 'a', 's', 'implementer', {'agent': 'claude', 'paths': ['shared.txt']})
    m.pr.record(plan, 'a', None, 'implementer', {'agent': 'codex'})  # the task-level implement dispatch the explicit --implementer codex below matches
    verdict('a', 'review', a, by='codex', extra=('--subtask', 's'))
    if case == 'subtask-legacy':
        folder = pathlib.Path(m.verdict_dir(plan)) / 'a'; folder.mkdir()
        (folder / 'subplan-old.json').write_text(json.dumps({'task': 'a', 'subtasks': [{'id': 's', 'paths': ['shared.txt']}]}))
        m.pr.record(plan, 'a', 's', 'implementer', {'agent': 'claude'})
        for filename in pathlib.Path(m.verdict_dir(plan)).glob('a@s__review*.json'):
            doc = json.loads(filename.read_text()); doc.pop('paths', None); filename.write_text(json.dumps(doc))
    verdict('a', 'review', a, extra=('--implementer', 'codex'))
else:
    verdict('a', 'review', a)
verdict('a', 'qa', a)
if case.startswith('subtask-sibling-'):
    if case == 'subtask-sibling-pre-start':
        commit('unreviewed edit before sibling starts')
    start = git('rev-parse', 'HEAD')
    sibling = commit('sibling edit')
    sibling_paths = ['outside.txt'] if case == 'subtask-sibling-outside' else ['shared.txt']
    m.pr.record(plan, 'a', 'later', 'implementer', {'agent': 'claude', 'paths': sibling_paths, **({} if case == 'subtask-sibling-unknown-start' else {'start': start})})
    if case != 'subtask-sibling-missing':
        by = 'claude' if case == 'subtask-sibling-unpaired' else 'codex'
        verdict('a', 'review', sibling, by=by, extra=('--subtask', 'later'))
    if case == 'subtask-sibling-fingerprint':
        for filename in pathlib.Path(m.verdict_dir(plan)).glob('a@later__review*.json'):
            doc = json.loads(filename.read_text()); doc['fingerprint'] = 'invalid'
            filename.write_text(json.dumps(doc))
    if case == 'subtask-sibling-post-review':
        commit('unreviewed sibling edit')
    git('switch', 'topic'); git('merge', '--no-ff', '-m', 'merge sibling work', 'topic-a')
    head = git('rev-parse', 'HEAD')
    verdict('a', 'review', head, extra=('--implementer', 'codex'))
    verdict('a', 'qa', head)
    verdict('b', 'review', head); verdict('b', 'qa', head)
    verdict('integration:fixture', 'qa', head)
    g = m.gate(plan, reg)
    stale = [x for x in g['blockers'] if 'subtask s recorded' in x and 'stale subtask review:' in x]
    assert not stale, g
    if stale:
        assert 'shared.txt' in stale[0], stale
        if case == 'subtask-sibling-unknown-start':
            assert 'unknown legacy starts receive no credit' in stale[0], stale
    else:
        assert g['state'] == 'READY_FOR_PR', g
    print(case + ' assertions passed')
    sys.exit(0)
if case == 'task-qa':
    row = m.task_status(plan, reg, plan['tasks'][0], 2)[0]
    assert row['qa']['task'] == 'a' and row['qa']['sha'] == a, row
    assert not any('STALE' in n for n in row['notes']), row
elif case in ('report', 'implementer', 'override', 'legacy-implementer'):
    if case == 'report':
        r = cli('verdict', str(pf), '--task', 'a', '--phase', 'qa', '--sha', a, '--by', 'claude',
                '--state', 'PASS', '--report', 'free text is not a file', rc=2)
        assert '--report must name an existing file' in r.stderr and '--note' in r.stderr
        verdict('a', 'qa', a, extra=('--note', 'free text'))
        assert record('a', 'qa')['note'] == 'free text'
        report = work / 'report.md'; report.write_text('evidence')
        verdict('a', 'qa', a, extra=('--report', str(report)))
        assert pathlib.Path(record('a', 'qa')['report']).is_file()
    else:
        m.pr.record(plan, 'a', 's1', 'implementer', {'agent': 'claude'})
        m.pr.record(plan, 'a', 's2', 'implementer', {'agent': 'claude'})
        extra = ('--implementer', 'codex') if case == 'override' else ()
        if extra:
            m.pr.record(plan, 'a', None, 'implementer', {'agent': 'codex'})  # a task-level implement dispatch: the explicit declaration is recorded, not contradicting
        if extra:
            pathlib.Path(m.verdict_file(plan, 'a', 'review')).unlink()  # exercise a fresh explicit declaration, not review preservation
        verdict('a', 'review', a, by='codex', extra=extra)
        rv = record('a', 'review')
        assert rv['implementer'] == ('codex' if extra else 'claude'), rv
        assert rv['implementer_source'] == ('explicit' if extra else 'subtask implementers'), rv
        assert rv['implementers'] == {'s1': 'claude', 's2': 'claude'}, rv
        if case == 'legacy-implementer':
            del rv['implementer']
            m.fstate.write_json(m.verdict_file(plan, 'a', 'review'), rv)
        git('switch', 'topic'); git('merge', '--no-ff', '-m', 'merge a', 'topic-a')
        g = m.gate(plan, reg)
        pair_errors = [b for b in g['blockers'] if b.startswith('a: reviewed by')]
        assert bool(pair_errors) == bool(extra), g
        if extra:
            assert 'cross-model review needs claude' in pair_errors[0]
else:
    git('switch', 'topic'); git('merge', '--no-ff', '-m', 'merge a', 'topic-a')
    verdict('integration:fixture', 'qa', git('rev-parse', 'HEAD'))
    if case == 'integration-qa':
        row = m.task_status(plan, reg, plan['tasks'][0], 2)[0]
        assert not any('STALE' in n for n in row['notes']), row
        plan['tasks'][1]['objective'] = 'updated later wave'; save()
        row = m.task_status(plan, reg, plan['tasks'][0], 2)[0]
        assert row['qa']['task'] == 'a', row
        s = m.status(plan, reg)
        assert any('integration QA' in n and 'STALE' in n for r in s['tasks'] for n in r['notes']), s
        assert all(sum('integration QA' in n and 'STALE' in n for n in r['notes']) == 1 for r in s['tasks']), s
        assert not any(n.startswith('qa verdict is STALE') for r in s['tasks'] for n in r['notes']), s
    else:
        git('switch', '--no-track', '-c', 'topic-b')
        b = commit('b')
        if case.startswith('subtask-'):
            b = commit('outside later wave', 'outside.txt')
        verdict('b', 'review', b)
        if case in ('post-review', 'subtask-post-review'):
            commit('unreviewed b')
        if case == 'outside-owner':
            plan['tasks'][1]['paths'] = ['other.txt']; save()
            verdict('b', 'review', b)
        git('switch', 'topic'); git('merge', '--no-ff', '-m', 'merge b', 'topic-b')
        if case in ('direct', 'subtask-direct'):
            commit('unreviewed topic')
        if case == 'subtask-same-task':
            commit('later first-task edit')
            verdict('a', 'review', git('rev-parse', 'HEAD'), extra=('--implementer', 'codex'))
        if case == 'invalid-review':
            plan['tasks'][1]['objective'] = 'review fingerprint changed'; save()
        if case in ('missing-review', 'subtask-missing-review'):
            pathlib.Path(m.verdict_file(plan, 'b', 'review')).unlink()
        if case in ('evil-merge', 'subtask-evil-merge'):
            # A merge commit can introduce content absent from either parent.
            git('switch', '--no-track', '-c', 'evil-side')
            commit('side', 'other.txt')
            git('switch', 'topic')
            git('merge', '--no-ff', '--no-commit', 'evil-side')
            (repo / 'shared.txt').write_text('evil resolution')
            git('add', 'shared.txt'); git('commit', '-qm', 'evil merge')
        head = git('rev-parse', 'HEAD')
        verdict('integration:fixture', 'qa', head)
        if case.startswith('subtask-'):
            g = m.gate(plan, reg)
            stale = [x for x in g['blockers'] if 'stale subtask review:' in x]
            assert not stale, g
            if stale:
                assert 'shared.txt' in stale[0] and 'outside.txt' not in stale[0], stale
            if case in ('subtask-covered', 'subtask-legacy'):
                assert g['state'] == 'READY_FOR_PR', g
            print(case + ' assertions passed')
            sys.exit(0)
        g, row = stale_a(case != 'covered')
        if case == 'covered':
            assert g['state'] == 'READY_FOR_PR', g
            assert row['phase'] == 'qa', row
            # Branch removal must not change currency.
            git('branch', '-d', 'topic-a')
            assert not stale_a(False)[0]['blockers']
print(case + ' assertions passed')
MULTIWAVE
cat > "$TMP/qa-tiers.py" <<'QA_TIERS'
import argparse, contextlib, importlib.util, io, json, os, pathlib, re, shlex, subprocess, sys
root, tmp = sys.argv[1:]
spec = importlib.util.spec_from_file_location('qa_pipeline', root + '/scripts/factory-pipeline.py')
m = importlib.util.module_from_spec(spec); spec.loader.exec_module(m)
reg = json.loads(pathlib.Path(root + '/registry.json').read_text())
work = pathlib.Path(tmp) / 'qa-tiers'; work.mkdir()
repo = work / 'repo'; repo.mkdir()
os.environ['RPG_FACTORY_STATE_DIR'] = str(work / 'state')
def git(*args):
    p = subprocess.run(['git', '-C', str(repo), '-c', 'user.name=test', '-c', 'user.email=t@t', *args], capture_output=True, text=True)
    assert p.returncode == 0, p.stderr
    return p.stdout.strip()
git('init', '-q', '-b', 'main')
(repo / 'code.py').write_text('base')
# stand-in run-all: --list-suites prints the suites it runs (tests/dogfood.sh, installed-safety.sh, orca-wait not among them)
(repo / 'tests').mkdir()
(repo / 'tests' / 'run-all.sh').write_text('case "$1" in --list-suites) printf "tests/pipeline.test.sh\\ntests/routing-properties.test.py\\ntests/routing.test.sh\\n"; exit 0 ;; esac\n'
                                          'echo full > "$(dirname "$0")/../full-run"; exit 1\n', newline='\n')
git('add', '.'); git('commit', '-qm', 'base')
base = git('rev-parse', 'HEAD'); git('switch', '--no-track', '-c', 'topic')
(repo / 'code.py').write_text('change'); git('commit', '-qam', 'change'); first = git('rev-parse', 'HEAD')
task = {'id': 'a', 'repo': 'fixture', 'kind': 'code', 'objective': 'test', 'paths': ['code.py', 'fix.py'],
        'checks': ['bash tests/pipeline.test.sh', 'env -u TMPDIR tests/pipeline.test.sh',
                   'tests/run-all.sh -j 4', 'tests/run-all.sh --affected --only-suites tests/pipeline.test.sh',
                   'python3 -B scripts/build-registry.py --check', 'tests/dogfood.sh',
                   'python3 -B tests/routing-properties.test.py', 'env -u TMPDIR python3 -B tests/routing-properties.test.py',
                   'tests/run-all.sh --affected --only-suites tests/installed-safety.sh'],
        'acceptance': ['full run-all 0 failed']}
plan = {'schema': m.SCHEMA, 'id': 'qa-tiers', 'title': 'QA', 'topic': 'topic', 'tier': 'M',
        'repos': {'fixture': {'path': str(repo), 'base': 'main'}}, 'tasks': [task]}
pf = work / 'plan.json'
def save(): pf.write_text(json.dumps(plan))
save()
git('worktree', 'add', '-q', '-b', 'topic-a', str(work / 'task'), 'topic')
warnings = m.validate(plan, reg)['warnings']
assert len([w for w in warnings if 'full runs belong to integration QA' in w]) == 2, warnings
safe = dict(task, checks=['tests/run-all.sh --affected'], acceptance=['run-all.sh --affected 0 failed',
                                                                      'tests/run-all.sh --only-suites tests/x.sh 0 failed'])
# the old 'checks contain test suites' warning is gone: the suites and test commands the checks name are what task QA
# runs (--within), so they never warn; a scoped run-all tier command does not warn either
OLD_SUITE_WARN = 'implementers run syntax checks only'
assert not any(OLD_SUITE_WARN in w or 'checks contain test suites' in w for w in warnings), warnings
assert not any('checks name no test suite' in w for w in warnings), warnings
for named in (['bash tests/pipeline.test.sh'], ['dotnet test Game.Tests.csproj'],
              ['tests/run-all.sh --affected && bash tests/pipeline.test.sh']):
    assert not m.task_qa_warnings(dict(safe, checks=named)), named
assert not m.task_qa_warnings(dict(safe, acceptance=['a'], checks=['tests/run-all.sh --affected --only-suites tests/x.sh -j 1']))
assert not m.task_qa_warnings(dict(safe, acceptance=['a'], checks=['tests/run-all.sh --only-suites=tests/x.sh,tests/y.sh -j 1']))
assert not m.task_qa_warnings(dict(safe, acceptance=['a'], checks=['tests/run-all.sh --affected --base main --within tests/x.sh -j 1']))
assert not m.task_qa_warnings(dict(safe, acceptance=['a'], checks=['tests/run-all.sh --affected --within=tests/x.sh,tests/y.sh']))
assert not m.task_qa_warnings(dict(safe, checks=['tests/run-all.sh --affected --only-suites tests/x.sh && bash tests/y.sh']))
assert not m.task_qa_warnings(dict(safe, acceptance=['a']))
# the rule that replaces it: checks name the suites that test the changed behaviour (task QA runs only them, --within).
# A task that owns code and whose checks name no suite warns, once; prose-only and path-less tasks never do
NAMES_RULE = ('task a: checks name no test suite; name the suites that test the changed behaviour '
              '(task QA runs only them with --within)')
for unnamed in (['python3 -B scripts/build-registry.py --check'], [], ['echo done']):
    assert m.task_qa_warnings(dict(safe, checks=unnamed)) == [NAMES_RULE], unnamed
    assert m.validate(dict(plan, tasks=[dict(task, checks=unnamed)]), reg)['warnings'].count(NAMES_RULE) == 1, unnamed
    assert not any(OLD_SUITE_WARN in w or 'checks contain test suites' in w
                   for w in m.validate(dict(plan, tasks=[dict(task, checks=unnamed)]), reg)['warnings']), unnamed
    assert not m.task_qa_warnings(dict(safe, paths=['docs/a.md', 'changelog.d/x.md', 'skills/foo/'], checks=unnamed)), unnamed
    assert not m.task_qa_warnings(dict(safe, paths=[], checks=unnamed)), unnamed
assert NAMES_RULE not in m.validate(plan, reg)['warnings']
# a full run still warns on its own
assert any('full run in checks' in w for w in m.task_qa_warnings(dict(safe, checks=['tests/run-all.sh -j 4'])))
# a run-all re-verify drops the run-all commands and suites (failed suites plus --affected replace them), keeps any other command
retry_task = dict(task, checks=['tests/run-all.sh --affected --only-suites tests/x.sh', 'env -u TMPDIR bash tests/x.sh --case a',
                                'python3 -B scripts/build-registry.py --check'])
assert m.retry_checks(retry_task, {'tests/x.sh'}) == ['python3 -B scripts/build-registry.py --check'], m.retry_checks(retry_task, {'tests/x.sh'})
assert m.retry_checks(retry_task) == ['env -u TMPDIR bash tests/x.sh --case a', 'python3 -B scripts/build-registry.py --check']
for text in ['full suite 0 failed', 'the whole suite passes', 'all suites 0 failed', 'entire test suite green']:
    assert m.pr.qa_warnings(dict(safe, acceptance=[text])), text
assert not any('acceptance' in w for w in m.pr.qa_warnings(dict(safe, acceptance=['git-guard suite same case count'])))
# without run-all --list-suites nothing is folded: every check stays an extra command, no full run is started
assert m.pr.qa_checks([task], None)[0] == [] and '[a] tests/dogfood.sh' in m.pr.qa_checks([task], None)[1]
old = work / 'old'; (old / 'tests').mkdir(parents=True)
(old / 'tests' / 'run-all.sh').write_text('echo full > "$(dirname "$0")/../full-run"\n', newline='\n')
assert m.runall_suites(str(old)) is None and not (old / 'full-run').exists()
(old / 'tests' / 'run-all.sh').write_text('[ "$1" = --list-suites ] && exit 2\n', newline='\n')
assert m.runall_suites(str(old)) is None
listed = {'tests/pipeline.test.sh', 'tests/routing-properties.test.py', 'tests/routing.test.sh'}
assert m.runall_suites(str(repo)) == listed
assert m.runall_suites(str(work / 'none')) is False  # no tests/run-all.sh: a product repo
# --list-suites starts Git Bash through find_bash (never a bare "bash": the System32 WSL launcher on Windows)
real_find_bash = m.find_bash
m.find_bash = lambda: str(work / 'no-such-bash')
assert m.runall_suites(str(repo)) is None
m.find_bash = real_find_bash
# registry pipeline.qa_tiers picks the tier command; a missing key falls back to task: affected, integration: ci+workspace
assert reg['pipeline']['qa_tiers']['task'] == 'affected' and reg['pipeline']['qa_tiers']['integration'] == 'ci+workspace'
# the safe form (a base, no check suites): the whole affected closure, one job; with check suites the scoped form
assert m.tier_command('affected', 'main', []) == 'tests/run-all.sh --affected --base main -j 1'
assert m.tier_command('affected', 'main', ['tests/x.sh', 'tests/y.sh']) == \
    'tests/run-all.sh --affected --base main --within tests/x.sh,tests/y.sh -j 1'
lone = [dict(task, checks=['bash tests/pipeline.test.sh'])]
assert m.tier_command('full', 'main', ['tests/x.sh']) == 'tests/run-all.sh --reuse -j 4'
# task QA never gets a full run: without a base only the check suites, with no suites the lead must give a base;
# with a base and check suites it is --within for either level, with a base and none the safe form
for level in ('affected', 'full'):
    assert m.tier_command(level, '', ['tests/x.sh'], task=True) == 'tests/run-all.sh --only-suites tests/x.sh -j 1'
    assert m.tier_command(level, 'main', ['tests/x.sh'], task=True) == \
        'tests/run-all.sh --affected --base main --within tests/x.sh -j 1'
    assert m.tier_command(level, 'main', [], task=True) == 'tests/run-all.sh --affected --base main -j 1'
    assert m.tier_command(level, None, [], task=True).startswith('NONE: the review base is missing')
    assert '--within <check suites> -j 1' in m.tier_command(level, None, [], task=True)
    assert '--reuse' not in m.tier_command(level, None, [], task=True)
    assert '--reuse' not in m.tier_command(level, 'main', ['tests/x.sh'], task=True)
# integration QA (ci+workspace): only the workspace checks the change reaches, against the plan's base when known
assert m.tier_command('ci+workspace', None, [], plan_base='main') == 'tests/run-all.sh --workspace-only --base main'
assert m.tier_command('ci+workspace', None, []) == 'tests/run-all.sh --workspace-only'
assert m.tier_command('ci+workspace', None, [], plan_base='feat/x y') == "tests/run-all.sh --workspace-only --base 'feat/x y'"
assert 'QA tier command:\ntests/run-all.sh --only-suites tests/pipeline.test.sh -j 1\n' in m.qa_body('x', lone, runall=listed) + '\n'
assert 'QA tier command:\ntests/run-all.sh --affected --base main --within tests/pipeline.test.sh -j 1\n' in \
    m.qa_body('x', lone, base='main', runall=listed) + '\n'
assert 'QA tier command:\ntests/run-all.sh --affected --base main --within tests/pipeline.test.sh -j 1\n' in \
    m.qa_body('x', lone, base='main', runall=listed, tiers={'task': 'full'}) + '\n'
assert '--only-suites' not in m.qa_body('x', lone, base='main', runall=listed)
SCOPED_POLICY = ('The command runs only the suites the task checks name (--within), each with its affected cases; the '
                 'other affected suites are left to CI.')
SAFE_POLICY = ('No check suites: the whole affected closure runs; name the suites that test the changed behaviour in '
               'the task checks to scope it (--within).')
scoped_body = m.qa_body('x', lone, base='main', runall=listed)
assert SCOPED_POLICY in scoped_body and SAFE_POLICY not in scoped_body, scoped_body
# no check suites: the safe form and its explanation, never --within or --only-suites
unnamed_body = m.qa_body('x', [dict(task, checks=['python3 -B scripts/build-registry.py --check'])], base='main', runall=listed)
assert 'QA tier command:\ntests/run-all.sh --affected --base main -j 1\n' in unnamed_body + '\n', unnamed_body
assert SAFE_POLICY in unnamed_body and SCOPED_POLICY not in unnamed_body, unnamed_body
assert '--within tests' not in unnamed_body and '--only-suites' not in unnamed_body, unnamed_body
# no base: only the check suites, and neither policy sentence (nothing is scoped by a base)
assert SCOPED_POLICY not in m.qa_body('x', lone, runall=listed) and SAFE_POLICY not in m.qa_body('x', lone, runall=listed)
# the integration QA names --workspace-only --base <plan base>; without a known plan base --workspace-only alone
assert 'QA tier command:\ntests/run-all.sh --workspace-only\n' in \
    m.qa_body('x', lone, integration=True, runall=listed, tiers={}) + '\n'
assert 'QA tier command:\ntests/run-all.sh --workspace-only --base main\n' in \
    m.qa_body('x', lone, integration=True, runall=listed, tiers={}, plan_base='main') + '\n'
assert '--workspace-only --base <plan base>' in m.qa_body('x', lone, integration=True, runall=listed, tiers={}, plan_base='main')
# exit 6 (no workspace check reached) is NOT_RUN, never PASS; the fallback is --workspace-only without --base
ws_body = m.qa_body('x', lone, integration=True, runall=listed, tiers={}, plan_base='main')
assert ('Exit 6 from the tier command means no workspace check was reached: that is NOT_RUN, never PASS; then run '
        '`tests/run-all.sh --workspace-only` without --base and grade that run.') in ws_body, ws_body
assert 'Exit 6' not in m.qa_body('x', lone, integration=True, runall=listed, tiers={'integration': 'full'}, plan_base='main')
assert 'Exit 6' not in m.qa_body('x', lone, base='main', runall=listed)
assert ('exit 6 from that command means no workspace check was reached: NOT_RUN,\n        never PASS; then run '
        '`tests/run-all.sh --workspace-only` without --base and grade that run.') in m.__doc__
assert 'gh pr checks' not in m.qa_body('x', lone, integration=True, runall=listed, tiers={})
assert 'tests/run-all.sh --workspace-only --base' not in m.qa_body('x', lone, integration=True, runall=listed,
                                                                   tiers={'integration': 'full'}, plan_base='main')
assert 'QA tier command:\ntests/run-all.sh --reuse -j 4' in m.qa_body('x', lone, integration=True, runall=listed, tiers={'integration': 'full'})
assert 'CI runs the affected suites and ci-ok must be green before merging' in m.qa_body('x', lone, integration=True, runall=listed)
assert ('Task QA: never a full tests/run-all.sh run; CI runs the affected suites per change and ci-ok must be green '
        'before merging') in m.qa_body('x', lone, base='main', runall=listed)
handoff = io.StringIO()
with contextlib.redirect_stdout(handoff):
    m.emit_lead_handoff(reg, 'claude', 'prompt', {'new': True, 'repo': 'path:' + str(repo),
                        'parent': str(work / 'integration'), 'base': 'main'}, 'topic-task',
                        {'model': 'model', 'effort': 'high'})
commands = handoff.getvalue().splitlines()
assert len(commands) == 3 and 'worktree add --no-track -b topic-task' in commands[0]
# Orca lists a worktree it did not create only after a while: the set runs only once orca-wait saw it listed
wait, _, setc = commands[1].partition(' && ')
assert ' orca-wait --worktree ' in wait and 'topic-task' in wait and '--gone' not in wait, commands[1]
assert setc.startswith('orca worktree set ') and '--parent-worktree' in setc, commands[1]
assert m.orca_wait_command(dict(reg, _defaults=True), 'x').endswith(' --registry none orca-wait --worktree x')
# compare argv tokens, not text: on Windows the script path is quoted
wait_argv = shlex.split(m.orca_wait_command(reg, 'x', gone=True))
assert wait_argv[-4:] == ['orca-wait', '--gone', '--worktree', 'x'], wait_argv
assert wait_argv[-5].replace('\\', '/').endswith('/factory-pipeline.py'), wait_argv
assert commands[2].startswith('orca agent launch ') and 'path:' in commands[2]
assert 'worktree create' not in handoff.getvalue()
# without a known suite list, an --only-suites suite path runs as run-all runs it (TMPDIR unset), attributed to its task
unknown = 'tests/run-all.sh --only-suites tests/session-state.test.sh,tests/r.test.py'
assert m.pr.qa_checks([dict(task, checks=[unknown])], None)[1] == ['[a] env -u TMPDIR bash tests/session-state.test.sh',
                                                                  '[a] env -u TMPDIR python3 -B tests/r.test.py']
# with the list known, an entry run-all does not list makes the whole check DO NOT RUN (run-all would reject it)
assert m.pr.qa_checks([dict(task, checks=[unknown])], listed) == ([], ['[a] ' + m.pr.DO_NOT_RUN + unknown], False)
# r11 review: an --only-suites entry that is run-all itself never becomes a runnable command (a full run), known list
# or not, and neither does a sibling entry of the same check; nor a non-suite path when the list is unknown
for check in ('tests/run-all.sh --only-suites tests/run-all.sh', 'tests/run-all.sh --only-suites=./tests/run-all.sh',
              'tests/run-all.sh --affected --only-suites tests/routing.test.sh,tests/run-all.sh',
              'tests/run-all.sh --only-suites scripts/x.sh', 'tests/run-all.sh --only-suites tests/x'):
    for known in (listed, None):
        got = m.pr.qa_checks([dict(task, checks=[check])], known)
        assert got == ([], ['[a] ' + m.pr.DO_NOT_RUN + check], False), (check, known, got)
# r11 review: only an exact --only-suites token with a list, or --only-suites=LIST, scopes a check; any other flag
# word run-all ignores or misreads (a flag taken as a value) leaves a full run: DO NOT RUN, and validate warns
for check in ('tests/run-all.sh --only-suitesXYZ', 'tests/run-all.sh --only-suitesXYZ tests/routing.test.sh',
              'tests/run-all.sh --only-suites', 'tests/run-all.sh --only-suites=', 'tests/run-all.sh --only-suites=,',
              'tests/run-all.sh --only-suites --affected', 'tests/run-all.sh --base --affected',
              'tests/run-all.sh -j --affected', 'tests/run-all.sh --affected=1', 'tests/run-all.sh --affectedX',
              'tests/run-all.sh --affected --bogus', 'tests/run-all.sh --affected --release',
              'tests/run-all.sh --affected --list-suites'):
    for known in (listed, None):
        got = m.pr.qa_checks([dict(task, checks=[check])], known)
        assert got == ([], ['[a] ' + m.pr.DO_NOT_RUN + check], False), (check, known, got)
for check in ('tests/run-all.sh --only-suitesXYZ', 'tests/run-all.sh --only-suites=', 'tests/run-all.sh --base --affected',
              'tests/run-all.sh --affected=1', 'true && tests/run-all.sh --only-suitesXYZ tests/x.sh'):
    assert m.pr.full_run(check), check
for check in ('tests/run-all.sh --only-suites tests/x.sh', 'tests/run-all.sh --only-suites=tests/x.sh -j 2',
              'tests/run-all.sh --base main --affected --jobs=2 --no-reuse'):
    assert not m.pr.full_run(check), check
assert m.pr.qa_checks([dict(task, checks=['tests/run-all.sh --no-wait --reuse --no-reuse -j2 --jobs 2 --no-workspace '
                                          '--no-claude --base main --only-suites tests/routing.test.sh'])],
                      listed) == (['tests/routing.test.sh'], [], False)
# --within names suites like --only-suites (the scoped task QA form): the check folds into the tier command and is no
# full run; a malformed one (no list, a flag as the list, run-all itself, a name run-all does not list) is DO NOT RUN
for check in ('tests/run-all.sh --affected --base main --within tests/routing.test.sh -j 1',
              'tests/run-all.sh --affected --within=tests/routing.test.sh', 'bash tests/run-all.sh --affected --within tests/routing.test.sh',
              'env -u TMPDIR tests/run-all.sh --affected --base plugin-flow-2 --within tests/routing.test.sh -j 1'):
    assert m.pr.qa_checks([dict(task, checks=[check])], listed) == (['tests/routing.test.sh'], [], False), check
    assert not m.pr.full_run(check), check
for check in ('tests/run-all.sh --within', 'tests/run-all.sh --within=', 'tests/run-all.sh --within=,',
              'tests/run-all.sh --affected --within --base', 'tests/run-all.sh --affected --within tests/run-all.sh',
              'tests/run-all.sh --affected --within tests/x', 'tests/run-all.sh --withinXYZ tests/routing.test.sh',
              'tests/run-all.sh --affected --within tests/routing.test.sh && true'):
    for known in (listed, None):
        got = m.pr.qa_checks([dict(task, checks=[check])], known)
        assert got == ([], ['[a] ' + m.pr.DO_NOT_RUN + check], False), (check, known, got)
for check in ('tests/run-all.sh --within', 'tests/run-all.sh --within=', 'tests/run-all.sh --withinXYZ tests/routing.test.sh'):
    assert m.pr.full_run(check), check
# a repo without tests/run-all.sh keeps the previous body: the task checks and the run-checks.py fast tier
old_body = ('Candidate SHA: x. First check `git rev-parse HEAD` equals it; otherwise report NOT_INDEPENDENT.\n'
            'Read-only unless a check writes its own build output. Check each acceptance criterion against the tree, '
            'run the checks (run-checks.py fast tier for registry repos), regressions, edge and failure cases. A Unity '
            'test run waits for the `unity-test` resource; never a second Editor.\n' + m.QA_CLEANUP + '\n'
            'Report: templates/pipeline/qa-report.md, ending `VERDICT: PASS|FAIL|NOT_RUN|BLOCKED`.\nAcceptance:\n'
            '- [s] tests pass\nChecks:\n- [s] dotnet test x\n- [s] tests/run-all.sh -j 4')
srv = {'id': 's', 'checks': ['dotnet test x', 'tests/run-all.sh -j 4'], 'acceptance': ['tests pass']}
for kw in ({'base': 'main'}, {'integration': True}, {'base': 'main', 'failed_suites': ['tests/x.sh']}):
    assert m.qa_body('x', [srv], runall=False, **kw) == old_body + ('\nPreviously failed suites:\n- tests/x.sh' if kw.get('failed_suites') else ''), kw
assert m.pr.small_task({'tier': 'M'}, dict(task, paths=['docs/a.md', 'skills/foo/']))
assert not m.pr.small_task({'tier': 'M'}, task)
# tier S prose is .md anywhere, changelog.d/ and skills/ directories: a schema or JSON under docs/ is a machine input
for paths in (['docs/schemas/pipeline-plan.schema.json'], ['docs/registry.schema.json'], ['docs/a.md', 'docs/x.json'],
              ['skills/foo/run.py'], ['docs/plans/']):
    assert not m.pr.small_task({'tier': 'M'}, dict(task, paths=paths)), paths
assert m.pr.small_task({'tier': 'M'}, dict(task, paths=['changelog.d/x.md', 'changelog.d/', 'skills/foo', 'x/y.md']))
# task QA folds only a plain scoped run-all: an optional `env -u TMPDIR` / `bash` prefix, then plain flag tokens with
# --affected or --only-suites among them; the suites it names join the one tier command
for plain in ('tests/run-all.sh --affected', './tests/run-all.sh --affected --base plugin-flow-2 -j 2',
              'bash tests/run-all.sh --only-suites=tests/routing.test.sh', '  env -u TMPDIR tests/run-all.sh --affected\t'):
    assert m.pr.qa_checks([dict(task, checks=[plain])], listed) == (
        ['tests/routing.test.sh'] if 'routing' in plain else [], [], False), repr(plain)
assert m.pr.qa_checks([dict(task, checks=['env -u TMPDIR bash tests/run-all.sh --only-suites tests/routing.test.sh'])],
                      listed) == (['tests/routing.test.sh'], [], False)
# every other check that mentions run-all is DO NOT RUN: full, compound, wrapped, adjacent operators, redirections,
# quotes, escapes, comments, other env prefixes and newlines (no shell parsing decides whether a full run hides)
dnr = [
    # full runs (no scoped flag)
    'tests/run-all.sh', 'tests/run-all.sh -j 4', 'tests/run-all.sh --reuse -j 4', 'env -u TMPDIR X=1 tests/run-all.sh -j 4',
    'tests/run-all.sh # --affected', 'echo tests/run-all.sh',
    # compound, scoped or not
    'tests/run-all.sh --only-suites tests/pipeline.test.sh && python3 -B scripts/build-registry.py --check',
    'tests/run-all.sh --affected || true', 'tests/run-all.sh --affected; echo done', 'tests/run-all.sh --affected | tail -1',
    '(tests/run-all.sh --affected)', 'echo $(tests/run-all.sh --affected)', 'tests/run-all.sh --affected > out.txt',
    'tests/run-all.sh --affected\npython3 -B scripts/build-registry.py --check',
    'tests/run-all.sh --affected\r\npython3 -B scripts/build-registry.py --check',
    'tests/run-all.sh -j 4 && python3 -B scripts/build-registry.py --check', 'tests/run-all.sh --affected\ntests/run-all.sh',
    # wrapped
    "bash -c 'tests/run-all.sh -j 4' > out.txt", 'bash -c "tests/run-all.sh -j 4"', "bash -c 'tests/run-all.sh'",
    "bash -c 'tests/run-all.sh --affected -j 2'", 'sh tests/run-all.sh', 'sh ./tests/run-all.sh -j 4',
    'env -u TMPDIR sh tests/run-all.sh --reuse', 'env tests/run-all.sh --affected', 'env -u HOME tests/run-all.sh --affected',
    # operators and redirections without spaces
    'tests/run-all.sh>qa.log', 'tests/run-all.sh>>qa.log', 'tests/run-all.sh 2>&1', 'tests/run-all.sh&>qa.log',
    'tests/run-all.sh|tee qa.log', 'tests/run-all.sh 2>&1|tee qa.log', 'true;tests/run-all.sh', 'true&&tests/run-all.sh -j 4',
    'tests/run-all.sh --affected;tests/run-all.sh', '(tests/run-all.sh)', 'tests/run-all.sh>--affected',
    'bash -c "tests/run-all.sh">qa.log', 'echo $(tests/run-all.sh)', 'X="tests/run-all.sh -j 4" true',
    'tests/run-all.sh "unbalanced', 'tests/run-all.sh --affected>qa.log', 'tests/run-all.sh --affected 2>&1|tee qa.log',
    'tests/run-all.sh --only-suites=tests/x.sh;true', 'tests/run-all.sh --affected&>qa.log',
    'bash -c "tests/run-all.sh --affected">qa.log', 'tests/run-all.sh --affected `true`', 'tests/run-all.sh --affected $X',
    # comments
    'tests/run-all.sh --affected # scoped', 'tests/run-all.sh --affected # scoped\ntests/run-all.sh',
    'tests/run-all.sh --affected #c\r\ntests/run-all.sh -j 4', 'tests/run-all.sh --affected;#x\ntests/run-all.sh',
    'true # c\n\ntests/run-all.sh', 'bash -c "true # c\ntests/run-all.sh"', 'echo "#"; tests/run-all.sh',
    'echo \\# x; tests/run-all.sh', 'tests/run-all.sh \\', 'tests/run-all.sh --affected # tests/run-all.sh',
    'echo a#b; tests/run-all.sh --affected',
    # escaped spaces and operators (the r10 review repro first), quoted or escaped names
    'echo x\\ #literal; tests/run-all.sh', 'echo x\\ #literal\ntests/run-all.sh', 'tests/run-all.sh --affected\\ ;tests/run-all.sh',
    'tests/run-all.sh\\;true', 'tests/run-all.sh --affected \\&\\& tests/run-all.sh', 'tests/run-all.sh --affected \\| true',
    'tests/run-all.sh --affected \\> qa.log', 'tests/run-all.sh "--affected"', "tests/run-all.sh '--only-suites=tests/x.sh'",
    'tests/run-a"ll".sh -j 4', "tests/run-a'll'.sh", 'tests/run-all\\.sh', 'tests/run-al\\l.sh --affected',
]
for check in dnr:
    assert m.pr.qa_checks([dict(task, checks=[check])], listed) == ([], ['[a] ' + m.pr.DO_NOT_RUN + check], False), repr(check)
assert m.pr.DO_NOT_RUN.startswith('DO NOT RUN') and 'NOT_RUN' in m.pr.DO_NOT_RUN
# a check without run-all stays a plain extra command (compound commands are never split)
for other in ('bash tests/pipeline.test.sh && true', 'bash tests/run-all-parallel.test.sh', 'echo run-all'):
    assert m.pr.qa_checks([dict(task, checks=[other])], listed) == ([], ['[a] ' + other], False), other
# validate still warns on a full run inside a compound check; a scoped one is fine
assert m.pr.qa_warnings(dict(safe, checks=['tests/run-all.sh -j 4 && python3 -B scripts/build-registry.py --check']))
assert m.pr.qa_warnings(dict(safe, checks=['tests/run-all.sh --affected && tests/run-all.sh -j 4']))
assert not m.task_qa_warnings(dict(safe, checks=['tests/run-all.sh --affected && python3 -B scripts/build-registry.py --check']))
for wrapped in ("bash -c 'tests/run-all.sh -j 4'", 'bash -c "tests/run-all.sh"', "bash -c 'true && tests/run-all.sh'",
                'tests/run-all.sh --affected\ntests/run-all.sh -j 4', 'echo x\\ #literal; tests/run-all.sh',
                'echo x\\;#literal\ntests/run-all.sh', 'tests/run-all.sh # --affected'):
    assert m.pr.full_run(wrapped), repr(wrapped)
for scoped in ("bash -c 'tests/run-all.sh --affected -j 2'", 'tests/run-all.sh --affected # tests/run-all.sh',
               'echo a#b; tests/run-all.sh --affected', 'tests/run-all.sh --affected 2>&1|tee qa.log'):
    assert not m.pr.full_run(scoped), scoped
# re-QA: a failed suite already among the extra checks (any invocation form) runs once, under its first form
for form in ('tests/dogfood.sh', 'bash tests/dogfood.sh', 'env -u TMPDIR tests/dogfood.sh'):
    assert m.pr.qa_checks([dict(task, checks=[form])], listed, ['tests/dogfood.sh']) == ([], ['[a] ' + form], False), form
assert m.pr.qa_checks([dict(task, checks=['tests/dogfood.sh', 'bash tests/dogfood.sh',
                                          'tests/run-all.sh --only-suites tests/dogfood.sh'])], None,
                      ['tests/dogfood.sh', 'tests/x.sh']) == ([], ['[a] env -u TMPDIR bash tests/dogfood.sh',
                                                                   '[a] env -u TMPDIR bash tests/x.sh'], False)
# the same with run-all's list known: the --only-suites check names a suite run-all does not list, so DO NOT RUN
dog = 'tests/run-all.sh --only-suites tests/dogfood.sh'
assert m.pr.qa_checks([dict(task, checks=['tests/dogfood.sh', 'bash tests/dogfood.sh', dog])], listed,
                      ['tests/dogfood.sh', 'tests/x.sh']) == ([], ['[a] tests/dogfood.sh', '[a] ' + m.pr.DO_NOT_RUN + dog,
                                                                   '[a] env -u TMPDIR bash tests/x.sh'], False)
# the same suite with and without `env -u TMPDIR`: the env form wins, in the first form's place, task ids merged
assert m.pr.qa_checks([dict(task, checks=['tests/x.sh', 'python3 -B scripts/y.py', 'env -u TMPDIR tests/x.sh'])],
                      listed) == ([], ['[a] env -u TMPDIR tests/x.sh', '[a] python3 -B scripts/y.py'], False)
envs = [dict(task, id='a', checks=['bash tests/x.sh']), dict(task, id='b', checks=['env -u TMPDIR bash tests/x.sh', 'tests/x.sh'])]
assert m.pr.qa_checks(envs, listed)[1] == ['[a, b] env -u TMPDIR bash tests/x.sh']
two = [dict(task, id='a', checks=['tests/dogfood.sh']), dict(task, id='b', checks=['bash tests/dogfood.sh'])]
assert m.pr.qa_checks(two, listed, ['tests/dogfood.sh'])[1] == ['[a, b] tests/dogfood.sh']
# release-only suites stay extras, also against the REAL `tests/run-all.sh --list-suites` of this checkout
runall_text = pathlib.Path(root, 'tests', 'run-all.sh').read_text(encoding='utf-8')
assert set(re.search(r'^RELEASE_ONLY="([^"]*)"', runall_text, re.M)[1].split()) == m.pr.RELEASE_ONLY
real = m.runall_suites(root)
assert real and 'tests/pipeline.test.sh' in real, real
for check in ('tests/installed-safety.sh', 'env -u TMPDIR tests/installed-safety.sh', 'tests/dogfood.sh'):
    got = m.pr.qa_checks([dict(task, checks=[check, 'bash tests/pipeline.test.sh'])], real, ['tests/installed-safety.sh'])
    assert got[0] == ['tests/pipeline.test.sh'], (check, got)
    assert any('installed-safety.sh' in x for x in got[1]) or 'installed-safety' not in check, (check, got)
    assert any('dogfood.sh' in x for x in got[1]) or 'dogfood' not in check, (check, got)
    assert len([x for x in got[1] if 'installed-safety.sh' in x]) == 1, (check, got)
# run-all rejects a release-only or unlisted --only-suites entry without --release: that check is DO NOT RUN
check = 'tests/run-all.sh --affected --only-suites tests/installed-safety.sh,tests/dogfood.sh'
got = m.pr.qa_checks([dict(task, checks=[check, 'bash tests/pipeline.test.sh'])], real, ['tests/installed-safety.sh'])
assert got == (['tests/pipeline.test.sh'], ['[a] ' + m.pr.DO_NOT_RUN + check,
                                           '[a] env -u TMPDIR bash tests/installed-safety.sh'], False), got
# a recorded failed suite that is run-all itself (any spelling) or no suite path is DO NOT RUN, never a runnable extra
for bad in ('tests/run-all.sh', './tests/run-all.sh', 'tests/run-a"ll".sh', 'docs/x.md', 'tests/../x.sh'):
    for runall in (real, None):
        got = m.pr.qa_checks([dict(task, checks=['bash tests/pipeline.test.sh'])], runall, [bad])
        assert got[1][-1] == '[a] ' + m.pr.DO_NOT_RUN_FAILED + bad, (bad, got)
        assert not any(e.startswith('[a] env') and 'run-all' in e for e in got[1]), (bad, got)
assert not m.pr.failed_suite_ok('tests/run-all.sh') and m.pr.failed_suite_ok('tests/orca-wait.test.sh')

def pipeline_cli(*args):
    if os.environ.get('PIPELINE_TEST_CLI') == 'process':
        return subprocess.run([sys.executable, '-B', root + '/scripts/factory-pipeline.py', *args],
                              capture_output=True, text=True)
    import contextlib, io
    out, err = io.StringIO(), io.StringIO()
    argv = sys.argv
    try:
        sys.argv = [root + '/scripts/factory-pipeline.py', *args]
        m.pr._cache.clear()  # availability probes belong to one CLI invocation
        with contextlib.redirect_stdout(out), contextlib.redirect_stderr(err):
            try:
                rc = m.main()
            except SystemExit as exc:
                rc = exc.code
    finally:
        sys.argv = argv
    return subprocess.CompletedProcess(args, rc, out.getvalue(), err.getvalue())

def cli(*args):
    p = pipeline_cli(*args)
    assert p.returncode == 0, (args, p.stdout, p.stderr)
    return p.stdout
def cli_fail(*args):
    p = pipeline_cli(*args)
    assert p.returncode != 0 and '--failed-suites' in p.stderr, (args, p.stdout, p.stderr)
def dispatch(phase, sha, tid='a'):
    return cli('dispatch', str(pf), '--task', tid, '--phase', phase, '--sha', sha, '--runner', 'print')
verify = dispatch('verify', first)
assert '# agent: claude' in verify and verify.index('Review the whole diff') < verify.index('QA tier command:')
TASK_QA = ('Task QA: never a full tests/run-all.sh run; CI runs the affected suites per change and ci-ok must be green '
           'before merging')
assert TASK_QA in verify, verify
assert 'blocking finding' in verify and 'run no tests' in verify
implementation = cli('dispatch', str(pf), '--task', 'a', '--phase', 'implement', '--runner', 'print')
assert 'Run no test suites; only a syntax check' in implementation and 'bash tests/pipeline.test.sh' not in implementation
out = dispatch('qa', first)
assert TASK_QA in out, out
assert 'Affected cases: not computed (tests/affected.py missing)' in out, out
assert 'tier command already passes these cases' not in out, out
# selection pre-flight (stderr only, advisory): verify and qa print `selected N of M suites` (N: the Affected cases
# suites, M: the stand-in run-all's --list-suites) and warn when N > --suite-warn (default 40); stdout and the exit
# code do not change. Without a selection they say why and never warn.
def dispatch_p(phase, sha, *extra):
    p = pipeline_cli('dispatch', str(pf), '--task', 'a', '--phase', phase, '--sha', sha, '--runner', 'print', *extra)
    assert p.returncode == 0, (phase, extra, p.returncode, p.stdout, p.stderr)
    return p
SUITE_WARN = 'factory-pipeline: warning: '
SELECTED_RE = re.compile(r'factory-pipeline: selected \d+ of \d+ suites')
for phase in ('verify', 'qa'):
    for extra in ((), ('--suite-warn', '1')):
        missing = dispatch_p(phase, first, *extra)
        assert 'factory-pipeline: selected suites: not computed (tests/affected.py missing)\n' in missing.stderr, (phase, extra, missing.stderr)
        assert SUITE_WARN not in missing.stderr and not SELECTED_RE.search(missing.stderr), (phase, extra, missing.stderr)
        assert 'not computed (tests/affected.py missing)' in missing.stdout and 'factory-pipeline: selected' not in missing.stdout, missing.stdout
# --suite-warn below 1 or not an integer is a usage error (exit 2), for both phases, before any prompt
for phase in ('verify', 'qa'):
    for bad in ('0', '-1', 'x', ''):
        p = pipeline_cli('dispatch', str(pf), '--task', 'a', '--phase', phase, '--sha', first, '--runner', 'print',
                         '--suite-warn', bad)
        assert p.returncode == 2 and '--suite-warn' in p.stderr and not p.stdout, (phase, bad, p.returncode, p.stdout, p.stderr)
        assert not SELECTED_RE.search(p.stderr) and 'not computed' not in p.stderr, (phase, bad, p.stderr)
affected = work / 'task' / 'tests' / 'affected.py'
# affected_selection passes the base it diffs against (`cases --base <base> FILE SUITE...`): affected.py's per-symbol
# reach applies only when FILE equals the changed set from that base, so without --base it held only for its default
stand_in_affected = ('import pathlib, sys\nassert sys.argv[1:4] == ["cases", "--base", "main"], sys.argv\n'
                     'assert pathlib.Path(sys.argv[4]).read_text().splitlines() == ["code.py"]\n'
                     'print("tests/pipeline.test.sh\\tdispatch,qa-tiers")\n'
                     'print("tests/routing.test.sh\\tselection")\n')
affected.write_text(stand_in_affected, encoding='utf-8')
case_out = dispatch('qa', first)
# --within: only the two check suites run, each with its affected cases (the affected suite the task checks do not name
# is left to CI: listed on its own line, not run)
assert ('Affected cases (tests/affected.py cases):\ntests/pipeline.test.sh --case dispatch,qa-tiers\n'
        'tests/routing-properties.test.py ALL\n'
        'Left to CI (1 affected suites outside the task checks): tests/routing.test.sh') in case_out, case_out
assert 'tests/routing.test.sh --case selection' not in case_out and 'tests/pipeline.test.sh ALL' not in case_out, case_out
assert 'tier command already passes these cases' in case_out, case_out
# the three suites of the stand-in run-all list, the two check suites selected: 2 of 3 and 1 affected suite left to CI;
# no warning at the default (40) nor at --suite-warn 2 (warns only above it), the warning line at --suite-warn 1; the
# prompt is the same every time
SELECTED_2 = 'factory-pipeline: selected 2 of 3 suites (tests/affected.py; 1 affected suites left to CI)\n'
for phase in ('verify', 'qa'):
    quiet = dispatch_p(phase, first)
    assert SELECTED_2 in quiet.stderr and SUITE_WARN not in quiet.stderr and 'not computed' not in quiet.stderr, (phase, quiet.stderr)
    assert 'Affected cases (tests/affected.py cases):\n' in quiet.stdout and 'factory-pipeline: selected' not in quiet.stdout, (phase, quiet.stdout)
    assert quiet.stderr.count(SELECTED_2) == 1, (phase, quiet.stderr)
    assert 'selected 3 of 3' not in quiet.stderr, (phase, quiet.stderr)
    at = dispatch_p(phase, first, '--suite-warn', '2')
    assert SELECTED_2 in at.stderr and SUITE_WARN not in at.stderr, (phase, at.stderr)
    for threshold in ('1',):
        loud = dispatch_p(phase, first, '--suite-warn', threshold)
        want = (SELECTED_2 + SUITE_WARN + f'2 of 3 suites selected (threshold {threshold}): narrow the task paths or '
                'its checks before QA\n')
        assert want in loud.stderr and loud.stderr.count(SUITE_WARN) == 1, (phase, threshold, loud.stderr)
        assert loud.stdout == quiet.stdout == at.stdout, (phase, threshold)
        assert SUITE_WARN not in loud.stdout, (phase, loud.stdout)
# N counts the selection, not the list: affected.py naming no suite leaves the two explicit task suites, 2 of 3
affected.write_text('import sys\nassert sys.argv[1] == "cases"\n', encoding='utf-8')
for phase in ('verify', 'qa'):
    two = dispatch_p(phase, first, '--suite-warn', '2')
    assert 'factory-pipeline: selected 2 of 3 suites (tests/affected.py)\n' in two.stderr and SUITE_WARN not in two.stderr, (phase, two.stderr)
    two = dispatch_p(phase, first, '--suite-warn', '1')
    assert SUITE_WARN + '2 of 3 suites selected (threshold 1)' in two.stderr, (phase, two.stderr)
affected.write_text(stand_in_affected, encoding='utf-8')
bad_out = dispatch('qa', 'bad-sha')
assert 'Affected cases: not computed (git diff failed)' in bad_out and 'tier command already passes these cases' not in bad_out, bad_out
bad_p = dispatch_p('qa', 'bad-sha', '--suite-warn', '1')
assert 'factory-pipeline: selected suites: not computed (git diff failed)\n' in bad_p.stderr and SUITE_WARN not in bad_p.stderr, bad_p.stderr
affected.unlink()
command = ('tests/run-all.sh --affected --base main --within '
           'tests/pipeline.test.sh,tests/routing-properties.test.py -j 1')
assert out.count(command) == 1, out
assert 'QA tier command:\n' + command + '\n' in out and '--only-suites' not in out.split('QA tier command:')[1].split('\n')[1], out
assert SCOPED_POLICY in out and SAFE_POLICY not in out, out
assert 'never a full tests/run-all.sh run' in out and 'A full run-all check was dropped' not in out
# the full run-all check is marked DO NOT RUN, in its place among the extras, never folded or runnable
extras = ('Extra commands:\n[a] ' + m.pr.DO_NOT_RUN + 'tests/run-all.sh -j 4\n'
          '[a] python3 -B scripts/build-registry.py --check\n[a] tests/dogfood.sh\n'
          '[a] ' + m.pr.DO_NOT_RUN + 'tests/run-all.sh --affected --only-suites tests/installed-safety.sh')
assert out.count('tests/run-all.sh -j 4') == 1 and extras in out, out
assert 'routing-properties.test.py' not in out.split('Extra commands:')[1], out
assert not (work / 'task' / 'full-run').exists() and not (repo / 'full-run').exists()
assert 'Run no suites; only a minimal repro when needed' in dispatch('review', first)
out = dispatch('qa', first, 'integration:fixture')
assert 'tests/run-all.sh --workspace-only' in out and 'gh pr checks' not in out and 'tests/run-all.sh --reuse -j 4' not in out and extras in out, out
# the integration QA spec names the workspace checks against the plan's base (the repo base branch here)
assert 'QA tier command:\ntests/run-all.sh --workspace-only --base main\n' in out, out
assert '--workspace-only --base <plan base>' in out and 'QA tier command:\ntests/run-all.sh --workspace-only\n' not in out, out
# a pinned plan base (base_sha) wins over the branch name
plan['repos']['fixture']['base_sha'] = base; save()
pinned = dispatch('qa', first, 'integration:fixture')
assert 'QA tier command:\ntests/run-all.sh --workspace-only --base ' + base + '\n' in pinned, pinned
del plan['repos']['fixture']['base_sha']; save()
# a product repo without tests/run-all.sh: task and integration QA keep its checks and the run-checks.py fast tier
srv_repo = work / 'srv'; srv_repo.mkdir()
def sgit(*args):
    p = subprocess.run(['git', '-C', str(srv_repo), '-c', 'user.name=test', '-c', 'user.email=t@t', *args],
                       capture_output=True, text=True)
    assert p.returncode == 0, p.stderr
    return p.stdout.strip()
sgit('init', '-q', '-b', 'main'); (srv_repo / 'srv.cs').write_text('base'); sgit('add', '.'); sgit('commit', '-qm', 'base')
sgit('switch', '--no-track', '-c', 'topic'); (srv_repo / 'srv.cs').write_text('change'); sgit('commit', '-qam', 'change')
srv_sha = sgit('rev-parse', 'HEAD')
sgit('worktree', 'add', '-q', '-b', 'topic-s', str(work / 'srv-task'), 'topic')
srv_plan = {'schema': m.SCHEMA, 'id': 'qa-srv', 'title': 'QA', 'topic': 'topic', 'tier': 'M',
            'repos': {'srv': {'path': str(srv_repo), 'base': 'main'}},
            'tasks': [{'id': 's', 'repo': 'srv', 'kind': 'code', 'objective': 'test', 'paths': ['srv.cs'],
                       'checks': ['dotnet test x'], 'acceptance': ['tests pass']}]}
srv_pf = work / 'srv-plan.json'; srv_pf.write_text(json.dumps(srv_plan))
for tid in ('s', 'integration:srv'):
    out = cli('dispatch', str(srv_pf), '--task', tid, '--phase', 'qa', '--sha', srv_sha, '--runner', 'print')
    assert 'run the checks (run-checks.py fast tier for registry repos)' in out and 'Checks:\n- [s] dotnet test x' in out, out
    assert 'QA tier command' not in out and 'tests/run-all.sh' not in out, out
# a verify whose review FAILs ran no tests: no QA record, so the next verify keeps the original base and checks
(srv_repo / 'srv.cs').write_text('fix1'); sgit('commit', '-qam', 'fix1'); srv_fix1 = sgit('rev-parse', 'HEAD')
cli('verdict', str(srv_pf), '--task', 's', '--phase', 'verify', '--sha', srv_sha, '--by', 'codex', '--state', 'FAIL',
    '--failed-at', 'review')
assert not os.path.exists(m.verdict_file(srv_plan, 's', 'qa')), 'a review-only FAIL wrote a QA record'
assert json.loads(open(m.verdict_file(srv_plan, 's', 'review')).read())['state'] == 'FAIL'
out = cli('dispatch', str(srv_pf), '--task', 's', '--phase', 'verify', '--sha', srv_fix1, '--runner', 'print')
assert 'git diff main...' + srv_fix1 in out and 'fix delta' not in out, out
assert 'Checks:\n- [s] dotnet test x' in out, out
# a QA FAIL without --failed-suites (a product test failed): the re-verify keeps the task's check commands
cli('verdict', str(srv_pf), '--task', 's', '--phase', 'verify', '--sha', srv_fix1, '--by', 'codex', '--state', 'FAIL',
    '--failed-at', 'qa')
qa_rec = json.loads(open(m.verdict_file(srv_plan, 's', 'qa')).read())
assert qa_rec['state'] == 'FAIL' and qa_rec['sha'] == srv_fix1, qa_rec
assert json.loads(open(m.verdict_file(srv_plan, 's', 'review')).read())['state'] == 'PASS'  # QA ran after a review PASS
(srv_repo / 'srv.cs').write_text('fix2'); sgit('commit', '-qam', 'fix2'); srv_fix2 = sgit('rev-parse', 'HEAD')
out = cli('dispatch', str(srv_pf), '--task', 's', '--phase', 'verify', '--sha', srv_fix2, '--runner', 'print')
assert 'git diff ' + srv_fix1 + '...' + srv_fix2 in out and 'fix delta since previous candidate' in out, out
assert 'Checks:\n- [s] dotnet test x' in out, out
lean = m.qa_body(first,[dict(task, checks=['bash tests/pipeline.test.sh'])], base='main',
                 runall={'tests/pipeline.test.sh'})
assert 'Extra commands' not in lean and '--within tests/pipeline.test.sh -j 1' in lean, lean
assert '--only-suites' not in lean and '-j 2' not in lean, lean
# --failed-suites refusals: a PASS, a review verdict, a name neither run-all lists nor a (tests|testlab|scripts)/ suite
cli_fail('verdict', str(pf), '--task', 'a', '--phase', 'qa', '--sha', first, '--by', 'claude', '--state', 'PASS',
         '--failed-suites', 'tests/routing.test.sh')
cli_fail('verdict', str(pf), '--task', 'a', '--phase', 'review', '--sha', first, '--by', 'claude', '--state', 'FAIL',
         '--failed-suites', 'tests/routing.test.sh')
for bad in ('docs/x.md', 'tests/../x.sh', 'tests/x.txt', 'tools/lab.sh,tests/routing.test.sh', 'tests/routing.test.sh,../x.sh',
            'tests/run-all.sh', 'tests/routing.test.sh,tests/run-all.sh', './tests/run-all.sh'):
    cli_fail('verdict', str(pf), '--task', 'a', '--phase', 'qa', '--sha', first, '--by', 'claude', '--state', 'FAIL',
             '--failed-suites', bad)
p = subprocess.run([sys.executable, '-B', root + '/scripts/factory-pipeline.py', 'verdict', str(pf), '--task', 'a',
                    '--phase', 'qa', '--sha', first, '--by', 'claude', '--state', 'FAIL', '--failed-suites',
                    'tests/run-all.sh'], capture_output=True, text=True)
assert p.returncode == 2 and 'never names tests/run-all.sh' in p.stderr, (p.returncode, p.stderr)
# suites run-all lists outside tests/ (testlab/tests/test_lab.py, scripts/check-registry.sh) are accepted
for good in ('scripts/check-registry.sh', 'testlab/tests/test_lab.py'):
    cli('verdict', str(pf), '--task', 'a', '--phase', 'qa', '--sha', first, '--by', 'claude', '--state', 'FAIL',
        '--failed-suites', good)
# any other name the checkout's `run-all --list-suites` prints is accepted too
runall_src = (repo / 'tests' / 'run-all.sh').read_text()
(repo / 'tests' / 'run-all.sh').write_text(runall_src.replace('routing.test.sh\\n', 'routing.test.sh\\ntools/lab.sh\\n'),
                                          newline='\n')
assert 'tools/lab.sh' in (repo / 'tests' / 'run-all.sh').read_text()
cli('verdict', str(pf), '--task', 'a', '--phase', 'qa', '--sha', first, '--by', 'claude', '--state', 'FAIL',
    '--failed-suites', 'tools/lab.sh')
(repo / 'tests' / 'run-all.sh').write_text(runall_src, newline='\n')
cli('verdict', str(pf), '--task', 'a', '--phase', 'qa', '--sha', first, '--by', 'claude', '--state', 'FAIL',
    '--failed-suites', 'tests/routing.test.sh,tests/routing.test.sh,tests/orca-wait.test.sh')
(repo / 'fix.py').write_text('fix'); git('add', 'fix.py'); git('commit', '-qm', 'fix'); second = git('rev-parse', 'HEAD')
# a re-verify diffs against the failed candidate: affected.py gets that SHA as --base
affected.write_text('import pathlib, sys\nassert sys.argv[1:4] == ["cases", "--base", "' + first + '"], sys.argv\n'
                    'assert pathlib.Path(sys.argv[4]).read_text().splitlines() == ["fix.py"]\n'
                    'print("tests/routing.test.sh\\tselection")\n', encoding='utf-8')
verify_again = dispatch('verify', second)
assert 'git diff ' + first + '...' + second in verify_again
assert '--base ' + first + ' --within tests/routing.test.sh -j 1' in verify_again, verify_again
assert '--only-suites' not in verify_again.split('QA tier command:')[1].split('\n')[1], verify_again
assert 'tests/orca-wait.test.sh' in verify_again and 'tests/pipeline.test.sh' not in verify_again.split('QA tier command:')[1]
out = dispatch('qa', second)
# a re-QA runs --within only the failed suites (plus the task check suites the fix delta reaches), never all the task
# check suites: here the fix delta reaches no task suite, so only the failed run-all suite is named
def tier_line(text):
    return text.split('QA tier command:' + chr(10))[1].split(chr(10))[0]
def within_of(text):
    line = tier_line(text)
    assert line.startswith('tests/run-all.sh --affected --base ') and line.endswith(' -j 1'), line
    return line.split(' --within ')[1].removesuffix(' -j 1').split(',')
assert ('--base ' + first + ' --within tests/routing.test.sh -j 1') in out, out
assert within_of(out) == ['tests/routing.test.sh'], out
assert 'tests/pipeline.test.sh' not in tier_line(out) and 'tests/routing-properties.test.py' not in tier_line(out), out
# re-QA after --failed-suites: the failed suite is one of the --within suites, with its affected cases; nothing is
# left to CI (the affected suite is among the named ones)
assert 'tests/routing.test.sh --case selection' in out and 'tests/routing.test.sh ALL' not in out and 'not computed' not in out, out
assert 'Left to CI' not in out, out
# the fix delta also reaches a task check suite: the re-QA names the failed suite and that task suite, not the third one
affected.write_text('import pathlib, sys\nassert sys.argv[1:4] == ["cases", "--base", "' + first + '"], sys.argv\n'
                    'assert pathlib.Path(sys.argv[4]).read_text().splitlines() == ["fix.py"]\n'
                    'print("tests/pipeline.test.sh\tdispatch")\nprint("tests/routing.test.sh\tselection")\n', encoding='utf-8')
reached = dispatch('qa', second)
assert sorted(within_of(reached)) == ['tests/pipeline.test.sh', 'tests/routing.test.sh'], reached
assert 'tests/routing-properties.test.py' not in tier_line(reached), reached
assert 'tests/pipeline.test.sh --case dispatch' in reached and 'tests/routing.test.sh --case selection' in reached, reached
retried = dispatch('verify', second)
assert sorted(within_of(retried)) == ['tests/pipeline.test.sh', 'tests/routing.test.sh'], retried
# the selection is not computed (tests/affected.py fails): the safe side, the re-QA keeps every task check suite
affected.write_text('import sys\nsys.exit(1)\n', encoding='utf-8')
for phase in ('qa', 'verify'):
    unknown = dispatch(phase, second)
    assert 'not computed' in unknown, (phase, unknown)
    assert {'tests/pipeline.test.sh', 'tests/routing.test.sh'} <= set(within_of(unknown)), (phase, unknown)
# the guard scripts `run-all --within` runs (WITHIN_GUARDS in the checkout's run-all.sh) are never "left to CI"
guard_runall = work / 'task' / 'tests' / 'run-all.sh'
guard_src = guard_runall.read_text(encoding='utf-8')
guard_runall.write_text(guard_src + 'WITHIN_GUARDS=",scripts/checks/english-only.py,scripts/checks/portable-paths.py,"\n',
                        encoding='utf-8', newline='\n')
affected.write_text('import sys\nassert sys.argv[1] == "cases"\n'
                    'print("scripts/checks/english-only.py\tALL")\nprint("scripts/checks/portable-paths.py\tALL")\n'
                    'print("tests/routing.test.sh\tselection")\n', encoding='utf-8')
for phase in ('qa', 'verify'):
    guarded = dispatch(phase, first)
    assert 'english-only.py' not in guarded and 'portable-paths.py' not in guarded, (phase, guarded)
    assert 'Left to CI (1 affected suites outside the task checks): tests/routing.test.sh' in guarded, (phase, guarded)
    assert 'selected 2 of 3 suites (tests/affected.py; 1 affected suites left to CI)\n' in dispatch_p(phase, first).stderr
# an older run-all without WITHIN_GUARDS runs only the named suites: nothing is excused, the guards stay left to CI
guard_runall.write_text(guard_src, encoding='utf-8', newline='\n')
unguarded = dispatch('qa', first)
assert ('Left to CI (3 affected suites outside the task checks): scripts/checks/english-only.py, '
        'scripts/checks/portable-paths.py, tests/routing.test.sh') in unguarded, unguarded
affected.unlink()
# a failed suite run-all does not run (exit 2 under --only-suites) is an extra command instead
assert 'orca-wait' not in out.split('QA tier command:\n')[1].split('\n')[0], out
assert '[a] env -u TMPDIR bash tests/orca-wait.test.sh' in out.split('Extra commands:')[1], out
cli('verdict', str(pf), '--task', 'a', '--phase', 'qa', '--sha', first, '--by', 'claude', '--state', 'FAIL')
assert '--base main ' in dispatch('qa', second)
def verdict(tid, phase, by, note=None):
    args = ['verdict', str(pf), '--task', tid, '--phase', phase, '--sha', second, '--by', by, '--state', 'PASS']
    if note: args += ['--note', note]
    cli(*args)
# implementer codex: a QA session by any model passes as before (codex = the one-model fallback); a QA verdict
# recorded as the lead's own tier S run passes only for a tier S task
task['implementer'] = 'codex'
for tier, by, note, allowed in [('S', 'codex', 'tier S: lead ran task suites', True),
                                ('S', 'claude', 'tier S: lead ran task suites', True),
                                ('M', 'codex', 'tier S: lead ran task suites', False),
                                ('M', 'claude', 'tier S: lead ran task suites', False),
                                ('S', 'codex', None, True), ('M', 'codex', None, True), ('M', 'claude', None, True)]:
    plan['tier'] = tier; save()
    verdict('a', 'review', 'claude'); verdict('a', 'qa', by, note); verdict('integration:fixture', 'qa', 'claude')
    result = m.gate(plan, reg, run_checks=False)
    blocked = any('tier S lead QA, but the task is not tier S' in b for b in result['blockers'])
    assert blocked != allowed, (tier, by, note, result)
    if allowed: assert not result['blockers'], result
plan['tier'] = 'S'; save()
assert 'no separate QA session' in dispatch('qa', second)
print('QA tier command, dedup, extras, warnings, review, integration, re-QA and S/M gate assertions passed')
QA_TIERS
# tier XS: a prose-only change within registry pipeline.tiers.XS; the run lead edits and commits on plan.topic, one
# cross-model review, the lead's own QA, gate. One section per acceptance: tier, validate, dispatch, gate.
cat > "$TMP/tier-xs.py" <<'TIER_XS'
import contextlib, importlib.util, io, json, os, pathlib, subprocess, sys
root, tmp, section = sys.argv[1:]
spec = importlib.util.spec_from_file_location('xs_pipeline', root + '/scripts/factory-pipeline.py')
m = importlib.util.module_from_spec(spec); spec.loader.exec_module(m)
reg = json.loads(pathlib.Path(root + '/registry.json').read_text())
rule = reg['pipeline']['tiers']['XS']
assert rule['max_files'] == 3 and rule['max_changed_lines'] == 40 and rule['prose_only'] is True, rule
work = pathlib.Path(tmp) / ('tier-xs-' + section); work.mkdir()
repo = work / 'repo'; repo.mkdir()
os.environ['RPG_FACTORY_STATE_DIR'] = str(work / 'state')
os.environ['RPG_FACTORY_AGENTS'] = 'claude,codex'
def git(*args):
    p = subprocess.run(['git', '-C', str(repo), '-c', 'user.name=test', '-c', 'user.email=t@t', *args], capture_output=True, text=True)
    assert p.returncode == 0, (args, p.stderr)
    return p.stdout.strip()
def write(rel, lines):
    (repo / rel).parent.mkdir(parents=True, exist_ok=True)
    (repo / rel).write_text(''.join(f'line {i}\n' for i in range(lines)), newline='\n')
git('init', '-q', '-b', 'main')
write('docs/guide.md', 10); write('code.py', 1); write('changelog.d/README.md', 1)
git('add', '.'); git('commit', '-qm', 'base')
topic = 'feat/docs/xs'
git('switch', '-q', '--no-track', '-c', topic)
task = {'id': 'doc', 'repo': 'fixture', 'objective': 'o', 'paths': ['docs/guide.md', 'changelog.d/'], 'acceptance': ['a']}
plan = {'schema': m.SCHEMA, 'id': 'xs-' + section, 'title': 'XS', 'topic': topic, 'tier': 'XS',
        'repos': {'fixture': {'path': str(repo), 'base': 'main'}}, 'tasks': [task]}
pf = work / 'plan.json'
def save(): pf.write_text(json.dumps(plan))
save()
def cli(*args, rc=0):
    out, err = io.StringIO(), io.StringIO()
    argv = sys.argv
    try:
        sys.argv = [root + '/scripts/factory-pipeline.py', *[str(x) for x in args]]
        m.pr._cache.clear()
        with contextlib.redirect_stdout(out), contextlib.redirect_stderr(err):
            try:
                got = m.main()
            except SystemExit as exc:
                got = exc.code
    finally:
        sys.argv = argv
    assert (got or 0) == rc, (args, got, out.getvalue(), err.getvalue())
    return out.getvalue() + err.getvalue()
def tier(*paths):
    return cli('tier', '--plan', pf, '--repo', 'fixture', '--paths', *paths)
def errors(**change):
    p = json.loads(json.dumps(plan)); p['tasks'][0].update(change.pop('task', {})); p.update(change)
    p['_path'] = str(pf)
    return m.validate(p, reg)['errors']

if section == 'tier':
    write('docs/guide.md', 12)  # 2 changed lines, uncommitted
    out = tier('docs/guide.md')
    assert out.startswith('Tier: XS ') and '2 changed line(s)' in out and 'above XS' not in out, out
    assert '  changed lines: 2 (git diff --numstat HEAD plus untracked, 1 file(s))' in out.splitlines(), out
    assert '"tier": "XS"' in cli('tier', '--json', '--plan', pf, '--repo', 'fixture', '--paths', 'docs/guide.md', 'changelog.d/x.md')
    # one path that is not prose is never XS: the S rule takes it
    out = tier('docs/guide.md', 'code.py')
    assert not out.startswith('Tier: XS') and 'above XS: not prose: code.py' in out, out
    out = tier('docs/schema.json')
    assert out.startswith('Tier: S ') and 'not prose: docs/schema.json' in out, out
    # an oversize change is never XS: changed lines (untracked files count whole) and files above the thresholds
    write('docs/big.md', 45)
    out = tier('docs/big.md')
    assert out.startswith('Tier: S ') and 'above XS: 45 changed lines > 40' in out, out
    out = tier('a.md', 'b.md', 'c.md', 'd.md')
    assert out.startswith('Tier: S ') and '4 files > 3' in out, out
    assert m.pr.above_xs(rule, ['a.md', 'skills/x/'], 40) == []
    assert m.pr.above_xs(rule, ['a.md'], 41) == ['41 changed lines > 40']
    # the plain form (a routing snapshot) measures the changed lines too: a committed prose-only change of 50 lines on
    # the branch, measured against the merge-base of the snapshot's base, is above XS
    write('docs/plain.md', 50); git('add', '--', 'docs/plain.md'); git('commit', '-qm', 'plain')
    def snap(name, path, base):
        ctx = {'repos': [{'repo': 'fixture', 'path': path, 'branch_diff_base': base, 'touched': ['docs'],
                          'files': [{'path': 'docs/plain.md', 'source': 'branch'}], 'contracts': [], 'generated_hits': []}]}
        f = work / (name + '.json'); f.write_text(json.dumps(ctx)); return f
    out = cli('tier', '--context-json', snap('ctx-base', str(repo), 'main'))
    assert out.startswith('Tier: S ') and 'above XS: 50 changed lines > 40' in out, out
    assert '  changed lines: 50 (git diff --numstat $(git merge-base main HEAD) plus untracked, 1 file(s))' in out.splitlines(), out
    o = json.loads(cli('tier', '--json', '--context-json', snap('ctx-json', str(repo), 'main')))
    assert o['facts']['changed_lines'] == 50 and 'merge-base main HEAD' in o['facts']['lines_basis'], o['facts']
    # no base: against HEAD (the change is committed, 0 lines); no checkout: not measured
    out = cli('tier', '--context-json', snap('ctx-head', str(repo), None))
    assert out.startswith('Tier: XS ') and '  changed lines: 0 (git diff --numstat HEAD plus untracked, 1 file(s))' in out.splitlines(), out
    out = cli('tier', '--context-json', snap('ctx-none', str(work / 'missing'), 'main'))
    assert out.startswith('Tier: XS ') and '  changed lines: not measured (no checkout)' in out.splitlines(), out
    o = json.loads(cli('tier', '--json', '--context-json', snap('ctx-none-json', str(work / 'missing'), 'main')))
    assert 'changed_lines' not in o['facts'] and o['facts']['lines_basis'] == 'not measured (no checkout)', o['facts']
    # no branch_diff_base (factory-context.sh --paths leaves it null): the --base of the args, both spellings
    for given in (['--base', 'main'], ['--base=main']):
        out = cli('tier', '--context-json', snap('ctx-given', str(repo), None), '--', *given)
        assert out.startswith('Tier: S ') and 'above XS: 50 changed lines > 40' in out, (given, out)
        assert '  changed lines: 50 (git diff --numstat $(git merge-base main HEAD) plus untracked, 1 file(s))' in out.splitlines(), out
    # a base whose merge-base fails is measured against HEAD and the basis says so, never silently
    out = cli('tier', '--context-json', snap('ctx-nobase', str(repo), 'no-such-base'))
    assert ('  changed lines: 0 (git diff --numstat HEAD (merge-base no-such-base HEAD failed) plus untracked, 1 file(s))'
            in out.splitlines()), out
    # a base starting with '-' reaches git after --end-of-options, never as an option
    calls, real_git = [], m.git
    def spy(path, *args):
        calls.append(args); return real_git(path, *args)
    m.git = spy
    try:
        ctx = {'repos': [{'repo': 'fixture', 'path': str(repo), 'branch_diff_base': None, 'touched': ['docs'],
                          'files': [{'path': 'docs/plain.md', 'source': 'branch'}], 'contracts': [], 'generated_hits': []}]}
        lines, basis = m.snapshot_lines(ctx, '--all')
    finally:
        m.git = real_git
    assert ('merge-base', '--end-of-options', '--all', 'HEAD') in calls, calls
    assert lines == 0 and 'HEAD (merge-base --all HEAD failed)' in basis, (lines, basis)
    # tier --plan without a checkout measures nothing: no changed_lines fact, as in the plain form
    plan['repos']['fixture']['path'] = str(work / 'missing'); save()
    o = json.loads(cli('tier', '--json', '--plan', pf, '--repo', 'fixture', '--paths', 'docs/guide.md'))
    assert 'changed_lines' not in o['facts'] and o['facts']['lines_basis'] == 'not measured (no checkout)', o['facts']
    plan['repos']['fixture']['path'] = str(repo); save()
    print('tier: XS printed only for prose within the thresholds; the plain form measures changed lines')

if section == 'validate':
    assert errors() == [], errors()
    lead = reg['pipeline']['lead_agent']; pair = reg['pipeline']['review_pairing'][lead]
    out = cli('validate', pf)
    assert f'grade light (tier XS of the owned paths): implement {lead} ' in out and f', review {pair} ' in out, out
    assert any('not prose: code.py' in e for e in errors(task={'paths': ['docs/guide.md', 'code.py']})), 'non-prose'
    # a task-level tier XS is held to the same rule
    assert any('not prose: code.py' in e for e in errors(tier='M', task={'tier': 'XS', 'paths': ['code.py']}))
    assert any('4 files > 3' in e for e in errors(task={'paths': ['a.md', 'b.md', 'c.md', 'd.md']})), 'oversize'
    two = dict(task, id='more', paths=['other.md'])
    assert any('exactly one task, this one has 2' in e for e in errors(tasks=[task, two])), 'multi-task'
    # a task-level tier XS task sits in a multi-task plan: prose, within max_files, its owned paths disjoint from every
    # other task's of its checkout (deps or not); a non-prose, oversized or overlapping one is still refused
    xs_task, code = dict(task, tier='XS'), {'id': 'code', 'repo': 'fixture', 'kind': 'code', 'objective': 'o',
                                            'paths': ['code.py'], 'acceptance': ['a'], 'deps': ['doc']}
    assert errors(tier='M', tasks=[xs_task, code]) == [], errors(tier='M', tasks=[xs_task, code])
    assert errors(tier=None, tasks=[xs_task, code]) == [], errors(tier=None, tasks=[xs_task, code])
    why = errors(tier='M', tasks=[dict(xs_task, paths=['docs/guide.md', 'tools/x.py']), code])
    assert any('task doc: tier XS, but its owned paths are above XS: not prose: tools/x.py' in e for e in why), why
    why = errors(tier='M', tasks=[dict(xs_task, paths=['a.md', 'b.md', 'c.md', 'd.md']), code])
    assert any('task doc: tier XS, but its owned paths are above XS: 4 files > 3' in e for e in why), why
    assert not any('exactly one task' in e for e in why), why
    why = errors(tier='M', tasks=[xs_task, dict(code, paths=['docs/'])])
    assert any('task doc: tier XS in a multi-task plan, but task code owns overlapping paths (docs/guide.md ~ docs/)' in e
               for e in why), why
    assert m.implementer_of(reg['pipeline'], dict(plan, tier='M', tasks=[xs_task, code], _path=str(pf)),
                            xs_task)[0] == reg['pipeline']['lead_agent']
    assert any('tier must be XS, S, M or L' in e for e in errors(tier='XL'))
    # XS grades light, and the run lead's model (pipeline.lead_agent) is its implementer: the review is the pair
    assert m.TIER_GRADE['XS'] == 'light'
    p = dict(plan, _path=str(pf))
    assert m.implementer_of(reg['pipeline'], p, task)[0] == reg['pipeline']['lead_agent']
    # contracts: false and generated: false hold for validate as for tier: a prose path the routing snapshot names as a
    # contract end or a generated path is above XS (the fixture repo has none, so its snapshot is stubbed)
    real = m.task_context
    try:
        m.task_context = lambda pl, rg, t: ({'repos': [{'repo': 'fixture', 'touched': ['docs'], 'files': [],
                                              'contracts': [{'id': 'wire'}], 'generated_hits': ['docs/guide.md']}]}, None)
        why = errors()
        assert any('contract wire' in e and 'generated path docs/guide.md' in e for e in why), why
        assert errors(tier='M') == [], 'contracts and generated paths only bar tier XS'
    finally:
        m.task_context = real
    print('validate: XS one-task prose plan only, no contract or generated path')

if section in ('dispatch', 'gate'):
    out = cli('dispatch', pf, '--task', 'doc', '--phase', 'lead', '--runner', 'print')
    assert 'Tier XS: task doc starts no task lead, task worktree or implement session' in out, out
    assert '--task doc --phase review --sha <sha>' in out and 'tier XS: lead ran task suites' in out, out
    assert 'git add -- docs/guide.md changelog.d/' in out and 'gate ' in out and '# agent' not in out, out
    assert 'worktree add' not in out and len(git('worktree', 'list').splitlines()) == 1, out
    assert 'tier XS' in cli('dispatch', pf, '--task', 'doc', '--phase', 'implement', '--runner', 'print', rc=2)
    write('docs/guide.md', 13); git('add', '--', 'docs/guide.md'); git('commit', '-qm', 'docs: guide')
    sha = git('rev-parse', 'HEAD')
    out = cli('dispatch', pf, '--task', 'doc', '--phase', 'review', '--sha', sha, '--runner', 'print')
    lead = reg['pipeline']['lead_agent']; pair = reg['pipeline']['review_pairing'][lead]
    assert f'Review worker ({pair}) for code written by {lead}' in out, out
    assert f'Tier XS: the run lead committed it on {topic}' in out and 'no worktree of' not in out, out
    assert f"(tier XS: the run lead's checkout of {topic})" in out and "task lead's worktree" not in out, out
    if section == 'dispatch':
        print('dispatch: lead prints the run lead steps, review reads the topic checkout')
    else:
        def verdicts(at):
            cli('verdict', pf, '--task', 'doc', '--phase', 'review', '--sha', at, '--by', pair, '--state', 'PASS')
            cli('verdict', pf, '--task', 'doc', '--phase', 'qa', '--sha', at, '--by', lead, '--state', 'PASS',
                '--note', 'tier XS: lead ran task suites')
        verdicts(sha)
        out = cli('gate', pf, '--no-run-checks')
        assert out.startswith('Gate: READY_FOR_PR') and 'tier XS lead ran task suites' in out, out
        # a committed path the routing snapshot names as a contract end or generated path blocks it (stubbed snapshot)
        real = m.task_context
        try:
            m.task_context = lambda pl, rg, t: ({'repos': [{'repo': 'fixture', 'touched': ['docs'], 'files': [],
                                                  'contracts': [], 'generated_hits': ['docs/guide.md']}]}, None)
            out = cli('gate', pf, '--no-run-checks', rc=1)
            assert 'BLOCKER doc: tier XS, but the committed diff is above XS: generated path docs/guide.md' in out, out
        finally:
            m.task_context = real
        # an oversize committed diff blocks the gate, so does a path that is not prose
        write('docs/guide.md', 60); git('commit', '-qam', 'docs: more'); big = git('rev-parse', 'HEAD')
        verdicts(big)
        out = cli('gate', pf, '--no-run-checks', rc=1)
        assert 'BLOCKER doc: tier XS, but the committed diff is above XS: 50 changed lines > 40' in out, out
        git('reset', '-q', '--hard', sha)
        write('code.py', 2); git('commit', '-qam', 'fix: code'); code = git('rev-parse', 'HEAD')
        verdicts(code)
        out = cli('gate', pf, '--no-run-checks', rc=1)
        assert 'above XS: not prose: code.py' in out, out
        # a 'tier XS' lead QA counts only for a tier-XS task
        git('reset', '-q', '--hard', sha)
        plan['tier'] = 'S'; save(); verdicts(sha)
        cli('verdict', pf, '--task', 'integration:fixture', '--phase', 'qa', '--sha', sha, '--by', pair, '--state', 'PASS')
        out = cli('gate', pf, '--no-run-checks', rc=1)
        assert 'QA recorded as tier XS lead QA, but the task is not tier XS' in out, out
        print('gate: READY_FOR_PR for XS with review PASS and lead QA; oversize or non-prose diff blocks')

if section == 'status':
    # status follows the XS flow like the gate: the run lead's edit and commit on plan.topic, its review dispatch, its
    # own QA after the review PASS, and that QA at the topic HEAD as the integration QA
    lead = reg['pipeline']['lead_agent']; pair = reg['pipeline']['review_pairing'][lead]
    def st():
        o = json.loads(cli('status', '--json', pf))
        return o, o['tasks'][0]
    o, r = st()
    assert r['phase'] == 'pending' and '--task doc --phase lead' in r['next'] and r['branch'] == topic, r
    write('docs/guide.md', 13)
    o, r = st()
    assert r['phase'] == 'implementing' and any('tier XS: the run lead edits the owned paths' in n for n in r['notes']), r
    assert not any('implementation worker' in n for n in r['notes']), r
    git('add', '--', 'docs/guide.md'); git('commit', '-qm', 'docs: guide'); sha = git('rev-parse', 'HEAD')
    o, r = st()
    assert r['phase'] == 'candidate' and f'--task doc --phase review --sha {sha}' in r['next'], r
    assert '--phase verify' not in r['next'], r
    cli('verdict', pf, '--task', 'doc', '--phase', 'review', '--sha', sha, '--by', pair, '--state', 'PASS')
    o, r = st()
    # after the review PASS: the run lead's own QA record, never an integration QA session, and no gate yet
    assert r['phase'] == 'integrated', r
    assert (f'--task doc --phase qa --sha {sha} --state PASS --by {lead}' in r['next']
            and 'tier XS: lead ran task suites' in r['next'] and 'integration:' not in r['next']), r
    assert any('tier XS: the run lead runs the task tier command' in n and 'the task checks' in n for n in r['notes']), r
    assert not any(' gate ' in c for c in o['next']), o['next']
    cli('verdict', pf, '--task', 'doc', '--phase', 'qa', '--sha', sha, '--by', lead, '--state', 'PASS',
        '--note', 'tier XS: lead ran task suites')
    o, r = st()
    # the lead QA at the topic HEAD counts as the integration QA: status says the gate is ready, as the gate does
    assert r['phase'] == 'qa' and r['next'] is None, r
    assert not any('the gate needs it' in n for n in r['notes']), r
    assert any(' gate ' in c for c in o['next']), o['next']
    assert cli('gate', pf, '--no-run-checks').startswith('Gate: READY_FOR_PR')
    # a reviewed fix after the QA: the lead QA is not at the new HEAD, so status asks for it again at that HEAD
    write('docs/guide.md', 14); git('commit', '-qam', 'docs: fix'); fix = git('rev-parse', 'HEAD')
    o, r = st()
    assert r['phase'] == 'candidate' and f'--phase review --sha {fix}' in r['next'], r
    cli('verdict', pf, '--task', 'doc', '--phase', 'review', '--sha', fix, '--by', pair, '--state', 'PASS')
    o, r = st()
    assert r['phase'] == 'integrated' and f'--phase qa --sha {fix} ' in r['next'], r
    assert not any(' gate ' in c for c in o['next']), o['next']
    print('status: XS steps match the gate: review dispatch, lead QA record, gate ready at the topic HEAD')

if section == 'multi':
    # a task-level tier XS task in a multi-task plan: the run lead edits and commits it on plan.topic, which also
    # carries another task's merge; its diff is its owned paths, a dependent never stacks on it, and its lead QA is
    # its task QA (the repo still needs the integration QA)
    lead = reg['pipeline']['lead_agent']; pair = reg['pipeline']['review_pairing'][lead]
    del plan['tier']
    task['tier'] = 'XS'
    side = {'id': 'side', 'repo': 'fixture', 'kind': 'code', 'objective': 'o', 'paths': ['code.py'], 'acceptance': ['a']}
    dep = {'id': 'dep', 'repo': 'fixture', 'kind': 'code', 'objective': 'o', 'paths': ['src/'], 'acceptance': ['a'],
           'deps': ['doc']}
    plan['tasks'] = [task, side, dep]; save()
    p = dict(plan, _path=str(pf))
    assert m.validate(p, reg)['errors'] == [], m.validate(p, reg)['errors']
    assert m.xs_shared(p, reg, task) and not m.xs_shared(p, reg, side)
    info = m.repo_info(p, reg, 'fixture')
    base = info['base_sha'] or info['base']
    # dispatch: the run lead's steps, as in the one-task form, but status (not the gate) names what follows its QA
    out = cli('dispatch', pf, '--task', 'doc', '--phase', 'lead', '--runner', 'print')
    assert 'Tier XS: task doc starts no task lead, task worktree or implement session' in out, out
    assert 'tier XS: lead ran task suites' in out and "It is this task's task QA in a multi-task plan" in out, out
    assert len(git('worktree', 'list').splitlines()) == 1, out
    assert 'tier XS' in cli('dispatch', pf, '--task', 'doc', '--phase', 'implement', '--runner', 'print', rc=2)
    def st():
        o = json.loads(cli('status', '--json', pf))
        return o, {r['id']: r for r in o['tasks']}
    # the other task merges into the topic first: its non-prose file is on the topic, not in the XS task's diff
    git('switch', '-q', '--no-track', '-c', topic + '-side')
    write('code.py', 2); git('commit', '-qam', 'fix: code')
    git('switch', '-q', topic); git('merge', '-q', '--no-ff', '-m', 'merge side', topic + '-side')
    o, r = st()
    assert r['doc']['phase'] == 'pending' and '--task doc --phase lead' in r['doc']['next'], r['doc']
    assert r['dep']['phase'] == 'pending' and any('waits for doc' in n for n in r['dep']['notes']), r['dep']
    write('docs/guide.md', 13)
    o, r = st()
    assert r['doc']['phase'] == 'implementing' and any('tier XS: the run lead edits' in n for n in r['doc']['notes']), r
    git('add', '--', 'docs/guide.md'); git('commit', '-qm', 'docs: guide'); sha = git('rev-parse', 'HEAD')
    o, r = st()
    assert r['doc']['phase'] == 'candidate' and f'--task doc --phase review --sha {sha}' in r['doc']['next'], r['doc']
    # a dependent of a tier XS task never stacks on it (no task branch): it waits, then starts from the topic
    assert m.stackable(p, reg, info, dep) is None
    assert m.stackable(p, reg, info, dep, {'doc': 'candidate', 'side': 'candidate'}) is None
    assert r['dep']['phase'] == 'pending' and any('waits for doc' in n for n in r['dep']['notes']), r['dep']
    assert not any('stackable' in n for n in r['dep']['notes']), r['dep']
    # its own diff: the owned paths from the base, never the other task's merged code.py
    assert m.xs_diff_base(p, reg, info, task, sha)[:2] == (base, m.specs(task['paths'])), m.xs_diff_base(p, reg, info, task, sha)
    assert m.xs_diff_above(p, reg, m.settings(reg), task, info, sha) == []
    out = cli('dispatch', pf, '--task', 'doc', '--phase', 'review', '--sha', sha, '--runner', 'print')
    assert f'git diff {base}...{sha} -- docs/guide.md changelog.d/' in out and 'tier XS in a multi-task plan' in out, out
    assert f'git log --no-merges --full-diff --name-only {base}..{sha} -- docs/guide.md changelog.d/' in out, out
    assert f"(tier XS: the run lead's checkout of {topic})" in out, out
    cli('verdict', pf, '--task', 'doc', '--phase', 'review', '--sha', sha, '--by', pair, '--state', 'PASS')
    o, r = st()
    assert r['doc']['phase'] == 'integrated' and 'tier XS: lead ran task suites' in r['doc']['next'], r['doc']
    assert r['dep']['phase'] == 'pending' and '--task dep --phase lead' in r['dep']['next'], r['dep']
    assert m.stackable(p, reg, info, dep) is None and m.start_base(p, info, dep, reg) == topic
    cli('verdict', pf, '--task', 'doc', '--phase', 'qa', '--sha', sha, '--by', lead, '--state', 'PASS',
        '--note', 'tier XS: lead ran task suites')
    o, r = st()
    assert r['doc']['phase'] == 'qa' and r['doc']['next'] is None, r['doc']
    # the gate: the XS lead QA is its task QA; the repo still needs its integration QA
    out = cli('gate', pf, '--no-run-checks', rc=1)
    assert 'doc: tier XS lead ran task suites' in out and 'BLOCKER integration:fixture: no qa verdict' in out, out
    assert 'above XS' not in out, out
    # the gate's XS-above check still flags the XS task's own commits: a non-prose file beside its owned paths, or
    # an oversized change of them
    write('docs/guide.md', 14); write('tools/x.py', 1); git('add', '--', 'docs/guide.md', 'tools/x.py')
    git('commit', '-qm', 'docs: more'); bad = git('rev-parse', 'HEAD')
    above = m.xs_diff_above(p, reg, m.settings(reg), task, info, bad)
    assert any('not prose: tools/x.py' in w for w in above) and any('outside its owned paths: tools/x.py' in w
                                                                     for w in above), above
    git('reset', '-q', '--hard', sha)
    write('docs/guide.md', 60); git('commit', '-qam', 'docs: big'); big = git('rev-parse', 'HEAD')
    assert m.xs_diff_above(p, reg, m.settings(reg), task, info, big) == ['50 changed lines > 40'], \
        m.xs_diff_above(p, reg, m.settings(reg), task, info, big)
    cli('verdict', pf, '--task', 'doc', '--phase', 'review', '--sha', big, '--by', pair, '--state', 'PASS')
    out = cli('gate', pf, '--no-run-checks', rc=1)
    assert 'BLOCKER doc: tier XS, but the committed diff is above XS: 50 changed lines > 40' in out, out
    print('multi: a task-level XS task in a multi-task plan: owned-path diff, no stacking, task QA, integration QA')
TIER_XS
if has_case multiwave; then
python3 -B - "$TMP" <<'TEMPLATES'
import pathlib, shutil, subprocess, sys
folder = pathlib.Path(sys.argv[1]) / 'templates'; folder.mkdir()
base = folder / 'base'; base.mkdir()
# No auto maintenance: a detached `git maintenance run --auto` after a commit holds .git/objects/maintenance.lock,
# which vanished mid-copytree on Linux CI (templates/serial missing). Lock files are never copied either.
def git(repo, *args):
    subprocess.run(['git', '-C', str(repo), '-c', 'user.name=test', '-c', 'user.email=t@t', '-c', 'maintenance.auto=false',
                    '-c', 'gc.auto=0', *args], check=True, stdout=subprocess.DEVNULL, stderr=subprocess.PIPE)
def copy(src, dst):
    shutil.copytree(src, dst, ignore=shutil.ignore_patterns('*.lock'))
git(base, 'init', '-q', '-b', 'main')
(base / 'shared.txt').write_text('base')
git(base, 'add', '.'); git(base, 'commit', '-qm', 'base')
sub = folder / 'subtask'; copy(base, sub)
(sub / 'outside.txt').write_text('outside base'); git(sub, 'add', '.'); git(sub, 'commit', '-qm', 'outside base')
serial = folder / 'serial'; copy(base, serial)
(serial / 'ProjectSettings').mkdir()
(serial / 'ProjectSettings/ProjectVersion.txt').write_text('m_EditorVersion: 6000.0.0f1')
git(serial, 'add', '.'); git(serial, 'commit', '-qm', 'Unity marker')
TEMPLATES
fi
BG="$TMP/bg"; mkdir -p "$BG"
# bg_case <id> <command...>: run one case, output in $BG/<id>.out, exit code in $BG/<id>.rc
bg_case() {
  local id="$1" begin="$EPOCHREALTIME" rc now elapsed; shift
  "$@" > "$BG/$id.out" 2>&1; rc=$?
  now="$EPOCHREALTIME"; elapsed=$(( ${now/./} - ${begin/./} ))
  printf '%d.%03d' "$((elapsed / 1000000))" "$((elapsed / 1000 % 1000))" > "$BG/$id.time"
  echo "$rc" > "$BG/$id.rc"
}
(
  running=0
  next() {
    [ "$running" -lt "${PIPELINE_TEST_JOBS:-4}" ] || { wait -n; running=$((running - 1)); }
    bg_case "$@" & running=$((running + 1))
  }
  if has_case model-routing; then
  for c in $ROUTING_CASES; do next "routing-$c" env RPG_FACTORY_STATE_DIR="$TMP/state-routing-$c" python3 -B "$TMP/routing-cases.py" "$ROOT" "$TMP" "$c"; done
  fi
  if has_case multiwave; then
  for c in $MULTIWAVE_CASES; do next "multiwave-$c" python3 -B "$TMP/multiwave.py" "$ROOT" "$TMP" "$c"; done
  fi
  if has_case qa-tiers; then next qa-tiers python3 -B "$TMP/qa-tiers.py" "$ROOT" "$TMP"; fi
  if has_case tier-xs; then
  for c in tier validate dispatch gate status multi; do next "tier-xs-$c" python3 -B "$TMP/tier-xs.py" "$ROOT" "$TMP" "$c"; done
  fi
  wait
) &
BG_PID=$!
# bg_report <name> <id>: PASS when the background case exited 0, else FAIL with its output
bg_report() {
  [ -z "$BG_PID" ] || { wait "$BG_PID"; BG_PID=; }
  if [ "${PIPELINE_TEST_TIMES:-0}" = 1 ]; then printf 'TIME  %s %ss\n' "$2" "$(cat "$BG/$2.time")"; fi
  if [ "$(cat "$BG/$2.rc" 2>/dev/null)" = 0 ]; then pass=$((pass + 1)); echo "PASS  $1"
  else fail=$((fail + 1)); echo "FAIL  $1"; cat "$BG/$2.out" 2>/dev/null; fi
}

if has_case validate; then
case_start
echo "-- validate"
OK=$(plan ok "{$HEAD,\"tasks\":[
 {\"id\":\"gw\",\"repo\":\"server\",\"objective\":\"o\",\"paths\":[\"backend/gateway/\"],\"acceptance\":[\"a\"]},
 {\"id\":\"c1\",\"repo\":\"client\",\"objective\":\"o\",\"paths\":[\"Assets/A/\"],\"acceptance\":[\"a\"]},
 {\"id\":\"c2\",\"repo\":\"client\",\"objective\":\"o\",\"paths\":[\"Assets/B/\"],\"acceptance\":[\"a\"],\"implementer\":\"codex\"}]}")
expect "valid plan: OK, waves printed" 0 "^OK$" validate "$OK"
X=$(plan x "{$(sed 's/"id":"demo"/"id":"_planner"/' <<<"$HEAD"),\"tasks\":[{\"id\":\"a\",\"repo\":\"server\",\"objective\":\"o\",\"paths\":[\"backend/gateway/\"],\"acceptance\":[\"a\"]}]}")
expect "plan id _planner is reserved for the planner's specs" 1 "ERROR plan id ._planner. is reserved" validate "$X"
expect "two tasks of a Unity project never share a wave" 0 "^Wave 2: c2$" validate "$OK"
expect "the Unity project is named as no-worktree" 0 "No worktree .*: client" validate "$OK"
X=$(plan overlap "{$HEAD,\"tasks\":[
 {\"id\":\"a\",\"repo\":\"server\",\"objective\":\"o\",\"paths\":[\"backend/\"],\"acceptance\":[\"a\"]},
 {\"id\":\"b\",\"repo\":\"server\",\"objective\":\"o\",\"paths\":[\"backend/gateway/x.go\"],\"acceptance\":[\"a\"]}]}")
expect "overlapping owned paths are an error" 1 "ERROR tasks a and b own overlapping paths" validate "$X"
X=$(plan overlap-dep "{$HEAD,\"tasks\":[
 {\"id\":\"a\",\"repo\":\"server\",\"objective\":\"o\",\"paths\":[\"backend/\"],\"acceptance\":[\"a\"]},
 {\"id\":\"b\",\"repo\":\"server\",\"objective\":\"o\",\"paths\":[\"backend/gateway/x.go\"],\"acceptance\":[\"a\"],\"deps\":[\"a\"]}]}")
expect "overlap ordered by a dependency is fine" 0 "^Wave 2: b$" validate "$X"
X=$(plan cycle "{$HEAD,\"tasks\":[
 {\"id\":\"a\",\"repo\":\"server\",\"objective\":\"o\",\"paths\":[\"x/\"],\"acceptance\":[\"a\"],\"deps\":[\"b\"]},
 {\"id\":\"b\",\"repo\":\"server\",\"objective\":\"o\",\"paths\":[\"y/\"],\"acceptance\":[\"a\"],\"deps\":[\"a\"]}]}")
expect "dependency cycle is an error" 1 "ERROR dependency cycle among a, b" validate "$X"
X=$(plan same "{$HEAD,\"tasks\":[{\"id\":\"a\",\"repo\":\"server\",\"objective\":\"o\",\"paths\":[\"x/\"],\"acceptance\":[\"a\"],\"implementer\":\"codex\",\"reviewer\":\"codex\"}]}")
expect "reviewer of the implementer's model is an error" 1 "cross-model review needs the pair \(claude\)" validate "$X"
X=$(plan wt "{$HEAD,\"tasks\":[{\"id\":\"a\",\"repo\":\"client\",\"objective\":\"o\",\"paths\":[\"Assets/\"],\"acceptance\":[\"a\"],\"worktree\":true}]}")
expect "worktree: true in a Unity project is an error" 1 "takes no worktree" validate "$X"
X=$(plan res "{$HEAD,\"tasks\":[
 {\"id\":\"a\",\"repo\":\"client\",\"objective\":\"o\",\"paths\":[\"Assets/\"],\"acceptance\":[\"a\"]},
 {\"id\":\"n\",\"repo\":\"server\",\"objective\":\"o\",\"paths\":[\"x/\"],\"acceptance\":[\"a\"],\"resources\":[\"unity-test\"]}]}")
expect "two Unity test users in one wave: queue warning" 0 "WARN  wave 1: a, n share .unity-test." validate "$X"
X=$(plan unknown "{$HEAD,\"tasks\":[{\"id\":\"a\",\"repo\":\"nope\",\"objective\":\"o\",\"paths\":[\"x/\"],\"acceptance\":[\"a\"]}]}")
expect "unknown repo is an error" 1 "neither a registry repo nor in plan.repos" validate "$X"
TOOL=$(plan tool "{$HEAD,\"repos\":{\"tool\":{\"path\":\"tool\",\"base\":\"develop\"}},\"tasks\":[{\"id\":\"t\",\"repo\":\"tool\",\"objective\":\"o\",\"paths\":[\"x/\"],\"acceptance\":[\"a\"]}]}")
expect "unregistered repo with ProjectVersion.txt is a no-worktree repo" 0 "No worktree .*: tool" validate "$TOOL"
# checks name the suites that test the changed behaviour (task QA runs only them, --within): a task that owns code and
# whose checks name no suite warns; the old "checks contain test suites" warning is gone
NS_RULE="^WARN  task a: checks name no test suite; name the suites that test the changed behaviour .task QA runs only them with --within.$"
X=$(plan nosuite "{$HEAD,\"tasks\":[{\"id\":\"a\",\"repo\":\"server\",\"objective\":\"o\",\"paths\":[\"backend/gateway/\"],\"acceptance\":[\"a\"],\"checks\":[\"python3 -B scripts/x.py\"]}]}")
expect "validate: code paths whose checks name no suite warn with the checks-name-suites rule" 0 "$NS_RULE" validate "$X"
refute "validate: the checks-name-suites rule is no error" "^ERROR|INVALID" validate "$X"
X=$(plan nochecks "{$HEAD,\"tasks\":[{\"id\":\"a\",\"repo\":\"server\",\"objective\":\"o\",\"paths\":[\"backend/gateway/\"],\"acceptance\":[\"a\"]}]}")
expect "validate: code paths with no checks warn with the checks-name-suites rule" 0 "$NS_RULE" validate "$X"
X=$(plan suites "{$HEAD,\"tasks\":[{\"id\":\"a\",\"repo\":\"server\",\"objective\":\"o\",\"paths\":[\"backend/gateway/\"],\"acceptance\":[\"a\"],\"checks\":[\"bash tests/x.test.sh\",\"python3 -B scripts/x.py\"]}]}")
refute "validate: a check that names a suite satisfies the rule" "checks name no test suite" validate "$X"
refute "validate: a suite in the checks no longer warns that implementers run syntax checks only" "checks contain test suites|implementers run syntax checks only" validate "$X"
X=$(plan scoped "{$HEAD,\"tasks\":[{\"id\":\"a\",\"repo\":\"server\",\"objective\":\"o\",\"paths\":[\"backend/gateway/\"],\"acceptance\":[\"a\"],\"checks\":[\"tests/run-all.sh --affected --base main --within tests/x.test.sh -j 1\"]}]}")
refute "validate: a scoped run-all with --within names the suites and warns nothing" "checks name no test suite|full run in checks|checks contain test suites" validate "$X"
X=$(plan prose "{$HEAD,\"tasks\":[{\"id\":\"a\",\"repo\":\"server\",\"objective\":\"o\",\"paths\":[\"docs/a.md\",\"changelog.d/x.md\"],\"acceptance\":[\"a\"],\"checks\":[\"python3 -B scripts/x.py\"]}]}")
refute "validate: a prose-only task never needs a suite in its checks" "checks name no test suite" validate "$X"
# known_failing: [{check, reason}], checks that already fail at the task base
KFT='"tasks":[{"id":"a","repo":"server","objective":"o","paths":["backend/gateway/"],"acceptance":["a"]}]'
X=$(plan kf-ok "{$HEAD,\"known_failing\":[{\"check\":\"tests/foo.test.sh\",\"reason\":\"fails on base\"}],$KFT}")
expect "known_failing: a good plan validates and warns" 0 "^WARN  known failing at base: tests/foo.test.sh - fails on base$" validate "$X"
refute "known_failing: the warning is no error" "^ERROR|INVALID" validate "$X"
X=$(plan kf-str "{$HEAD,\"known_failing\":\"x\",$KFT}")
expect "known_failing: a string is rejected" 1 "known_failing must be an array of \{check, reason\} objects" validate "$X"
for bad in '[{"check":"a"}]' '["a"]' '[{"check":"","reason":"r"}]'; do
  X=$(plan kf-bad "{$HEAD,\"known_failing\":$bad,$KFT}")
  expect "known_failing $bad: rejected" 1 "known_failing\[0\]: needs non-empty string check and reason" validate "$X"
done
X=$(plan kf-key "{$HEAD,\"known_failing\":[{\"check\":\"a\",\"reason\":\"r\",\"x\":1}],$KFT}")
expect "known_failing: an unknown key is rejected" 1 "known_failing\[0\]: unknown key x" validate "$X"
refute "known_failing: an entry with an unknown key gets the error only, not also the warning" "known failing at base" validate "$X"
# the schema carries the same shape: items need check and reason, nothing else
if python3 -B - "$ROOT" <<'PY'
import json, pathlib, sys
kf = json.loads(pathlib.Path(sys.argv[1], 'docs/schemas/pipeline-plan.schema.json').read_text(encoding='utf-8'))['properties']['known_failing']
item = kf['items']
assert kf['type'] == 'array' and item['type'] == 'object', kf
assert item['required'] == ['check', 'reason'] and item['additionalProperties'] is False, item
assert all(item['properties'][k]['type'] == 'string' and item['properties'][k]['minLength'] == 1 for k in ('check', 'reason')), item
PY
then pass=$((pass + 1)); echo "PASS  schema: known_failing items require a non-empty check and reason, no other key"
else fail=$((fail + 1)); echo "FAIL  schema: known_failing shape"; fi

# worktree_waivers: [{repo, path, owner, date, reason}], the owner's recorded decision that a no-worktree repo uses one
# linked worktree (cli is the Unity project of the gate fixture: ws/IndieRPGMMOAdventure)
WVR='"repos":{"cli":{"path":"ws/IndieRPGMMOAdventure","base":"develop"}}'
WVT='"tasks":[{"id":"a","repo":"cli","objective":"o","paths":["Assets/A/"],"acceptance":["a"]}]'
WVOK='{"repo":"cli","path":"client-wt","owner":"cuong","date":"2026-12-26","reason":"one linked worktree by owner decision"}'
X=$(plan wv-ok "{$HEAD,$WVR,\"worktree_waivers\":[$WVOK],$WVT}")
expect "worktree_waivers: a valid waiver validates" 0 "^OK" validate "$X"
X=$(plan wv-str "{$HEAD,$WVR,\"worktree_waivers\":\"x\",$WVT}")
expect "worktree_waivers: a string is rejected" 1 "worktree_waivers must be an array of \{repo, path, owner, date, reason\} objects" validate "$X"
X=$(plan wv-nul "{$HEAD,$WVR,\"worktree_waivers\":null,$WVT}")
expect "worktree_waivers: null is rejected" 1 "worktree_waivers must be an array" validate "$X"
X=$(plan wv-obj "{$HEAD,$WVR,\"worktree_waivers\":[\"x\"],$WVT}")
expect "worktree_waivers: a non-object entry is rejected" 1 "worktree_waivers\[0\]: must be an object" validate "$X"
for k in repo path owner date reason; do
  X=$(plan wv-miss "{$HEAD,$WVR,\"worktree_waivers\":[$(sed "s/\"$k\":\"[^\"]*\",\?//; s/,}/}/" <<<"$WVOK")],$WVT}")
  expect "worktree_waivers: a missing $k is rejected" 1 "worktree_waivers\[0\]: needs a non-empty string .*$k" validate "$X"
  X=$(plan wv-empty "{$HEAD,$WVR,\"worktree_waivers\":[$(sed "s/\"$k\":\"[^\"]*\"/\"$k\":\" \"/" <<<"$WVOK")],$WVT}")
  expect "worktree_waivers: an empty $k is rejected" 1 "worktree_waivers\[0\]: needs a non-empty string .*$k" validate "$X"
done
X=$(plan wv-key "{$HEAD,$WVR,\"worktree_waivers\":[$(sed 's/}$/,"x":1}/' <<<"$WVOK")],$WVT}")
expect "worktree_waivers: an unknown key is rejected" 1 "worktree_waivers\[0\]: unknown key x" validate "$X"
X=$(plan wv-date "{$HEAD,$WVR,\"worktree_waivers\":[$(sed 's/2026-12-26/26-12-2026/' <<<"$WVOK")],$WVT}")
expect "worktree_waivers: a bad date format is rejected" 1 "worktree_waivers\[0\]: date \"26-12-2026\" is not YYYY-MM-DD" validate "$X"
X=$(plan wv-cal "{$HEAD,$WVR,\"worktree_waivers\":[$(sed 's/2026-12-26/2026-13-40/' <<<"$WVOK")],$WVT}")
expect "worktree_waivers: an impossible date is rejected" 1 "worktree_waivers\[0\]: date \"2026-13-40\" is not a calendar date" validate "$X"
X=$(plan wv-unk "{$HEAD,$WVR,\"worktree_waivers\":[$(sed 's/"repo":"cli"/"repo":"nope"/' <<<"$WVOK")],$WVT}")
expect "worktree_waivers: an unknown repo is rejected" 1 "worktree_waivers\[0\]: unknown repo .nope." validate "$X"
X=$(plan wv-wt "{$HEAD,$WVR,\"worktree_waivers\":[$(sed 's/"repo":"cli"/"repo":"server"/' <<<"$WVOK")],$WVT}")
expect "worktree_waivers: a repo that takes worktrees is rejected" 1 "worktree_waivers\[0\]: repo .server. takes worktrees; a waiver is only for a no-worktree repo" validate "$X"
X=$(plan wv-dup "{$HEAD,$WVR,\"worktree_waivers\":[$WVOK,$WVOK],$WVT}")
expect "worktree_waivers: a second entry for one repo is rejected" 1 "worktree_waivers\[1\]: repo .cli. is already waived" validate "$X"
# the schema carries the same shape
if python3 -B - "$ROOT" <<'PY'
import json, pathlib, re, sys
w = json.loads(pathlib.Path(sys.argv[1], 'docs/schemas/pipeline-plan.schema.json').read_text(encoding='utf-8'))['properties']['worktree_waivers']
item = w['items']
assert w['type'] == 'array' and item['type'] == 'object' and item['additionalProperties'] is False, w
assert item['required'] == ['repo', 'path', 'owner', 'date', 'reason'], item
assert all(item['properties'][k]['minLength'] == 1 for k in ('repo', 'path', 'owner', 'reason')), item
pat = item['properties']['date']['pattern']
assert re.search(pat, '2026-12-26') and not re.search(pat, '26-12-2026'), pat
PY
then pass=$((pass + 1)); echo "PASS  schema: worktree_waivers items require repo, path, owner, date and reason, no other key"
else fail=$((fail + 1)); echo "FAIL  schema: worktree_waivers shape"; fi

# validate notes a recorded review/QA verdict that a later plan change made stale (as plan-edit does), read-only, never an
# error: own plan id and state dir. The records carry the fingerprints of plan VS; VS2 changes task a's paths.
VT='{"id":"a","repo":"server","objective":"o","paths":["backend/gateway/"],"acceptance":["a"],"checks":["bash tests/x.test.sh"]}'
VHEAD=$(sed 's/"id":"demo"/"id":"vstale"/' <<<"$HEAD")
VS=$(plan vstale "{$VHEAD,\"tasks\":[$VT]}")
VS2=$(plan vstale2 "{$VHEAD,\"tasks\":[$(sed 's#backend/gateway/#backend/other/#' <<<"$VT")]}")
if python3 -B - "$ROOT" "$VS" "$TMP/state-vstale" <<'PY'
import importlib.util, json, os, sys
root, plan_path, state = sys.argv[1:]
os.environ['RPG_FACTORY_STATE_DIR'] = state
spec = importlib.util.spec_from_file_location('vstale_pipeline', root + '/scripts/factory-pipeline.py')
m = importlib.util.module_from_spec(spec); spec.loader.exec_module(m)
reg = m.load_registry(os.environ.get('RPG_FACTORY_PIPELINE_REGISTRY') or root + '/registry.json')
plan = m.read_plan(plan_path, reg)
plan['_path'] = plan_path
for tid, phase in (('a', 'review'), ('integration:server', 'qa')):
    path = m.verdict_file(plan, tid, phase)
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, 'w', encoding='utf-8') as fh:
        json.dump({'state': 'PASS', 'sha': '0' * 40, 'fingerprint': m.scope_fingerprint(plan, reg, tid)}, fh)
PY
then pass=$((pass + 1)); echo "PASS  validate stale note: review and integration QA records written for plan vstale"
else fail=$((fail + 1)); echo "FAIL  validate stale note: could not write the records"; fi
VSTALE='^NOTE  recorded review verdict of a is stale: the task.s objective, paths, acceptance, checks or agents changed since it was recorded; re-run review/QA \(status shows it\)$'
RPG_FACTORY_STATE_DIR="$TMP/state-vstale" expect "validate: an unchanged plan with recorded verdicts exits 0" 0 "^OK$" validate "$VS"
RPG_FACTORY_STATE_DIR="$TMP/state-vstale" refute "validate: an unchanged plan notes no stale verdict" "is stale" validate "$VS"
RPG_FACTORY_STATE_DIR="$TMP/state-vstale" expect "validate: changed task paths note the stale review verdict, exit 0" 0 "$VSTALE" validate "$VS2"
RPG_FACTORY_STATE_DIR="$TMP/state-vstale" expect "validate: changed task paths note the stale integration QA verdict" 0 "^NOTE  recorded qa verdict of integration:server is stale: " validate "$VS2"
RPG_FACTORY_STATE_DIR="$TMP/state-vstale" refute "validate: a stale verdict is no error" "^ERROR|INVALID" validate "$VS2"
RPG_FACTORY_STATE_DIR="$TMP/state-vstale" expect "validate --json: the stale note is in notes, exit 0" 0 '"recorded review verdict of a is stale: ' validate "$VS2" --json
RPG_FACTORY_STATE_DIR="$TMP/state-vstale-none" refute "validate: no recorded verdict, no stale note" "is stale" validate "$VS2"

case_end validate
fi

if has_case plan-edit; then
case_start
echo "-- plan-edit"
# plan-edit <plan> --from <copy> [--commit [--message TEXT]]: the plan is replaced only by a copy that validates with no
# error; an invalid copy leaves the plan file, HEAD and the index untouched. Own git checkout, no other case's state.
PE="$TMP/pe"; PEP="$PE/plans/demo.json"; PEC="$TMP/pe-copy.json"
TA='{"id":"a","repo":"server","objective":"o","paths":["backend/gateway/"],"acceptance":["a"]}'
TB='{"id":"b","repo":"server","objective":"o","paths":["backend/other/"],"acceptance":["a"]}'
TBAD='{"id":"b","repo":"nope","objective":"o","paths":["backend/other/"],"acceptance":["a"]}'
mkdir -p "$PE"; git init -q -b main "$PE"
git -C "$PE" config user.email t@t; git -C "$PE" config user.name t; git -C "$PE" config commit.gpgsign false
# pe_check <name> <command...>: PASS when the command succeeds
pe_check() { local name="$1"; shift; if "$@"; then pass=$((pass + 1)); echo "PASS  $name"; else fail=$((fail + 1)); echo "FAIL  $name"; fi; }
pe_same() { [ "$1" = "$2" ]; }
# pe_reset: the plan holds task a and is committed; no other change in the checkout (notes.txt tracked, staged.txt gone)
pe_reset() {
  git -C "$PE" reset -q --hard 2>/dev/null; git -C "$PE" clean -qfd; mkdir -p "$PE/plans"
  printf '%s\n' "{$HEAD,\"tasks\":[$TA]}" > "$PEP"; echo notes > "$PE/notes.txt"
  git -C "$PE" add -A; git -C "$PE" commit -qm reset --allow-empty
}
# pe_copy <tasks JSON array content>: the edited copy, plan id demo
pe_copy() { printf '%s\n' "{$HEAD,\"tasks\":[$1]}" > "$PEC"; }
pe_head() { git -C "$PE" rev-parse HEAD; }
pe_index() { git -C "$PE" diff --cached; }

# a valid copy replaces the plan, byte for byte, and names the task-level change; nothing is committed without --commit
pe_reset; pe_copy "$TA,$TB"; H0=$(pe_head)
expect "valid copy: plan replaced, exit 0" 0 "^OK: plan replaced$" plan-edit "$PEP" --from "$PEC"
expect "valid copy: the added task is named" 0 "^Task added: b$" plan-edit "$PEP" --from "$PEC"
pe_check "valid copy: the plan equals the copy" pe_same "$(cat "$PEP")" "$(cat "$PEC")"
pe_check "valid copy: no commit without --commit" pe_same "$(pe_head)" "$H0"
pe_check "valid copy: the index is untouched without --commit" pe_same "$(pe_index)" ""
pe_check "valid copy: no temp file is left in the plan's directory" pe_same "$(ls -A "$PE/plans")" "demo.json"
# a changed acceptance carries the staleness note, a removed task is named
pe_copy "$(sed 's/"acceptance":\["a"\]/"acceptance":["a2"]/' <<<"$TA")"
expect "valid copy: a removed task is named" 0 "^Task removed: b$" plan-edit "$PEP" --from "$PEC"
expect "valid copy: a changed acceptance is named" 0 "^Task changed: a \(acceptance\)$" plan-edit "$PEP" --from "$PEC"
expect "valid copy: the staleness note names the task" 0 "^NOTE  changed paths or acceptance make recorded verdicts of a stale" plan-edit "$PEP" --from "$PEC"

# an invalid copy never replaces the plan; plan bytes, HEAD and the index stay as they were, with and without --commit
for mode in plain commit; do
  pe_reset; echo more >> "$PE/notes.txt"; git -C "$PE" add notes.txt   # a staged change of another file
  pe_copy "$TA,$TBAD"; P0=$(cat "$PEP"); H0=$(pe_head); I0=$(pe_index)
  if [ "$mode" = commit ]; then extra=(--commit); else extra=(); fi
  expect "invalid copy ($mode): exit 1 with the error" 1 "ERROR .*neither a registry repo nor in plan.repos" plan-edit "$PEP" --from "$PEC" "${extra[@]}"
  expect "invalid copy ($mode): the plan is not replaced" 1 "^INVALID \(1 error\(s\)\): .*not replaced" plan-edit "$PEP" --from "$PEC" "${extra[@]}"
  pe_check "invalid copy ($mode): the plan file is unchanged" pe_same "$(cat "$PEP")" "$P0"
  pe_check "invalid copy ($mode): HEAD is unchanged" pe_same "$(pe_head)" "$H0"
  pe_check "invalid copy ($mode): the index is unchanged" pe_same "$(pe_index)" "$I0"
  pe_check "invalid copy ($mode): no temp file is left in the plan's directory" pe_same "$(ls -A "$PE/plans")" "demo.json"
done

# a copy with another id, an unreadable copy and --message without --commit exit 2 and change nothing
pe_reset; pe_copy "$TA,$TB"; sed -i 's/"id":"demo"/"id":"other"/' "$PEC"; P0=$(cat "$PEP"); H0=$(pe_head)
expect "id mismatch: exit 2 naming both ids" 2 'has id "other" but the plan has id "demo"' plan-edit "$PEP" --from "$PEC" --commit
pe_check "id mismatch: the plan file is unchanged" pe_same "$(cat "$PEP")" "$P0"
pe_check "id mismatch: HEAD is unchanged" pe_same "$(pe_head)" "$H0"
expect "missing copy: exit 2" 2 "cannot read edited copy" plan-edit "$PEP" --from "$TMP/pe-no-such-copy.json"
pe_check "missing copy: the plan file is unchanged" pe_same "$(cat "$PEP")" "$P0"
pe_copy "$TA,$TB"
expect "--message without --commit: exit 2" 2 "--message needs --commit" plan-edit "$PEP" --from "$PEC" --message x
pe_check "--message without --commit: the plan file is unchanged" pe_same "$(cat "$PEP")" "$P0"

# --commit stages and commits only the plan file, whatever else is dirty or staged, with the default message
pe_reset; pe_copy "$TA,$TB"; H0=$(pe_head)
echo dirty >> "$PE/notes.txt"                       # another tracked file, modified and not staged
echo wip > "$PE/staged.txt"; git -C "$PE" add staged.txt   # another file, staged
expect "--commit: exit 0 and the commit is named" 0 "^Committed plans/demo.json in .* at [0-9a-f]+$" plan-edit "$PEP" --from "$PEC" --commit
pe_check "--commit: the commit holds only the plan file" pe_same "$(git -C "$PE" show --name-only --format= HEAD)" "plans/demo.json"
pe_check "--commit: the commit has the default message" pe_same "$(git -C "$PE" log -1 --format=%s)" "docs(plans): edit plan demo"
pe_check "--commit: the plan in HEAD equals the copy" pe_same "$(git -C "$PE" show HEAD:plans/demo.json)" "$(cat "$PEC")"
pe_check "--commit: the other tracked file is still dirty" pe_same "$(git -C "$PE" diff --name-only)" "notes.txt"
pe_check "--commit: the other staged file is still staged" pe_same "$(git -C "$PE" diff --cached --name-only)" "staged.txt"
pe_check "--commit: exactly one new commit" pe_same "$(git -C "$PE" rev-list --count "$H0..HEAD")" "1"
# --message overrides the default; an edit equal to HEAD commits nothing
pe_copy "$TA,$TB,$(sed 's/"id":"b"/"id":"c"/; s#backend/other/#backend/third/#' <<<"$TB")"
expect "--commit --message: exit 0" 0 "^Committed plans/demo.json" plan-edit "$PEP" --from "$PEC" --commit --message "docs(plans): custom text"
pe_check "--commit --message: the message is the given one" pe_same "$(git -C "$PE" log -1 --format=%s)" "docs(plans): custom text"
H0=$(pe_head)
expect "--commit with no change: nothing to commit, exit 0" 0 "^Nothing to commit: plans/demo.json equals HEAD$" plan-edit "$PEP" --from "$PEC" --commit
pe_check "--commit with no change: HEAD is unchanged" pe_same "$(pe_head)" "$H0"

# --commit for a plan outside a git checkout exits 2 before anything is replaced
NG="$TMP/pe-nogit"; mkdir -p "$NG"; printf '%s\n' "{$HEAD,\"tasks\":[$TA]}" > "$NG/demo.json"; pe_copy "$TA,$TB"; P0=$(cat "$NG/demo.json")
GIT_CEILING_DIRECTORIES="$TMP" expect "--commit outside a git checkout: exit 2" 2 "is not inside a git checkout" plan-edit "$NG/demo.json" --from "$PEC" --commit
pe_check "--commit outside a git checkout: the plan file is unchanged" pe_same "$(cat "$NG/demo.json")" "$P0"
GIT_CEILING_DIRECTORIES="$TMP" expect "outside a git checkout without --commit: the plan is replaced" 0 "^OK: plan replaced$" plan-edit "$NG/demo.json" --from "$PEC"
pe_check "outside a git checkout without --commit: the plan equals the copy" pe_same "$(cat "$NG/demo.json")" "$(cat "$PEC")"

case_end plan-edit
fi

if has_case subplan; then
case_start
echo "-- subplan validate"
# subplan <name> <task> <subtasks JSON> [plan file]: a subplan of the plan $OK, or of the named plan file in $TMP
# (named relative to the subplan file)
subplan() { printf '{"schema":"rpg-factory.pipeline-subplan/1","plan":"%s","task":"%s","subtasks":%s}\n' "${4:-ok.json}" "$2" "$3" > "$TMP/sub-$1.json"; echo "$TMP/sub-$1.json"; }
SP=$(subplan ok gw '[
 {"id":"s1","objective":"o","paths":["backend/gateway/a/"],"implementer":"claude","reviewer":"codex"},
 {"id":"s2","objective":"o","paths":["backend/gateway/b.go"],"implementer":"codex","acceptance":["a"],"checks":["c"]},
 {"id":"s3","objective":"o","paths":["backend/gateway/a/x.go"],"implementer":"claude","deps":["s1","s2"]}]')
expect "valid subplan: OK" 0 "^OK$" subplan validate "$SP"
expect "valid subplan: parallel subtasks share wave 1" 0 "^Wave 1: s1, s2$" subplan validate "$SP"
expect "valid subplan: overlap ordered by deps runs in wave 2" 0 "^Wave 2: s3$" subplan validate "$SP"
expect "valid subplan --json: waves and no errors" 0 '"errors": \[\]' subplan validate "$SP" --json
X=$(subplan overlap gw '[
 {"id":"s1","objective":"o","paths":["backend/gateway/"],"implementer":"claude"},
 {"id":"s2","objective":"o","paths":["backend/gateway/x.go"],"implementer":"codex"}]')
expect "overlapping subtask paths are an error" 1 "ERROR subtasks s1 and s2 own overlapping paths \(backend/gateway/ ~ backend/gateway/x.go\)" subplan validate "$X"
X=$(subplan outside gw '[{"id":"s1","objective":"o","paths":["backend/gatewayx/a.go"],"implementer":"claude"}]')
expect "subtask path outside the task's owned paths is an error" 1 "ERROR subtask s1: path backend/gatewayx/a.go is outside the owned paths of task gw" subplan validate "$X"
X=$(subplan wider gw '[{"id":"s1","objective":"o","paths":["backend/"],"implementer":"claude"}]')
expect "subtask path wider than the owned path is an error" 1 "path backend/ is outside the owned paths" subplan validate "$X"
X=$(subplan same gw '[{"id":"s1","objective":"o","paths":["backend/gateway/a/"],"implementer":"codex","reviewer":"codex"}]')
expect "same-model reviewer is an error" 1 "ERROR subtask s1: reviewer .codex. is the implementer's model; cross-model review needs the pair \(claude\)" subplan validate "$X"
X=$(subplan noimpl gw '[{"id":"s1","objective":"o","paths":["backend/gateway/a/"],"implementer":"gpt"}]')
expect "implementer that is no pipeline agent is an error" 1 "implementer .gpt. is not a pipeline agent" subplan validate "$X"
X=$(subplan cycle gw '[
 {"id":"s1","objective":"o","paths":["backend/gateway/a/"],"implementer":"claude","deps":["s2"]},
 {"id":"s2","objective":"o","paths":["backend/gateway/b/"],"implementer":"claude","deps":["s1"]}]')
expect "subtask dependency cycle is an error" 1 "ERROR dependency cycle among s1, s2" subplan validate "$X"
X=$(subplan unkdep gw '[{"id":"s1","objective":"o","paths":["backend/gateway/a/"],"implementer":"claude","deps":["zz"]}]')
expect "unknown subtask dependency is an error" 1 "ERROR subtask s1: unknown dependency zz" subplan validate "$X"
X=$(subplan unktask nope '[{"id":"s1","objective":"o","paths":["backend/gateway/a/"],"implementer":"claude"}]')
expect "unknown task is an error" 1 "ERROR unknown task nope: plan demo has gw, c1, c2" subplan validate "$X"
X=$(subplan other gw '[{"id":"s1","task":"c1","objective":"o","paths":["backend/gateway/a/"],"implementer":"claude"}]')
expect "a subtask of another task is an error" 1 "ERROR subtask s1: belongs to task c1, not gw" subplan validate "$X"
EX=$(plan ex "{$HEAD,\"tasks\":[{\"id\":\"gw\",\"repo\":\"server\",\"objective\":\"o\",\"paths\":[\"backend/\"],\"exclusions\":[\"backend/shared/proto/\"],\"acceptance\":[\"a\"]}]}")
X=$(subplan excl gw '[{"id":"s1","objective":"o","paths":["backend/shared/proto/wire.proto"],"implementer":"claude"}]')
expect "--plan overrides the subplan's plan: a path inside a task exclusion is an error" 1 "path backend/shared/proto/wire.proto overlaps an exclusion of task gw" subplan validate "$X" --plan "$EX"
expect "without --plan the subplan's own plan applies: that path is outside gw" 1 "path backend/shared/proto/wire.proto is outside the owned paths" subplan validate "$X"
printf '{"schema":"rpg-factory.pipeline-subplan/1","task":"gw","subtasks":[]}\n' > "$TMP/sub-noplan.json"
expect "a subplan without plan and --plan is a usage error" 2 "names no .plan. and no --plan" subplan validate "$TMP/sub-noplan.json"
expect "a missing subplan file is a usage error" 2 "cannot read subplan" subplan validate "$TMP/sub-missing.json"
if python3 - "$ROOT" "$TMP" <<'PY'
import importlib.util, json, sys
spec = importlib.util.spec_from_file_location("lint", sys.argv[1] + "/scripts/checks/artifact-lint.py")
m = importlib.util.module_from_spec(spec); spec.loader.exec_module(m)
schema = json.load(open(sys.argv[1] + "/docs/schemas/pipeline-subplan.schema.json", encoding="utf-8"))
assert schema["properties"]["schema"]["const"] == "rpg-factory.pipeline-subplan/1"
for name in ("ok", "same", "cycle", "excl"):
    value = json.load(open(f"{sys.argv[2]}/sub-{name}.json", encoding="utf-8"))
    errors = m.schema_errors(value, schema, schema)
    assert not errors, (name, errors)
bad = json.load(open(f"{sys.argv[2]}/sub-ok.json", encoding="utf-8"))
bad["subtasks"][0]["owner"] = "x"
del bad["subtasks"][1]["implementer"]
assert m.schema_errors(bad, schema, schema), "an unknown field and a missing implementer must fail the schema"
PY
then pass=$((pass + 1)); echo "PASS  pipeline-subplan.schema.json is valid JSON and matches the test subplans"
else fail=$((fail + 1)); echo "FAIL  pipeline-subplan.schema.json"; fi
# path safety: owned paths are compared by spelling, so absolute and `..` paths never reach containment or overlap
X=$(subplan escape gw '[{"id":"s1","objective":"o","paths":["backend/gateway/../../outside.cs"],"implementer":"claude"}]')
expect "a subtask path leaving the task with .. is an error" 1 "ERROR subtask s1: path backend/gateway/../../outside.cs has a .\.\.. segment" subplan validate "$X"
X=$(subplan abs gw '[{"id":"s1","objective":"o","paths":["/etc/passwd"],"implementer":"claude"},{"id":"s2","objective":"o","paths":["C:/x/backend/gateway/a.go"],"implementer":"codex"}]')
expect "an absolute subtask path is an error" 1 "ERROR subtask s1: path /etc/passwd is absolute" subplan validate "$X"
expect "a drive-letter subtask path is an error" 1 "ERROR subtask s2: path C:/x/backend/gateway/a.go is absolute" subplan validate "$X"
X=$(subplan exbypass gw '[{"id":"s1","objective":"o","paths":["backend/x/../shared/proto/wire.proto"],"implementer":"claude"}]')
expect "a .. path cannot bypass a task exclusion" 1 "ERROR subtask s1: path backend/x/../shared/proto/wire.proto has a" subplan validate "$X" --plan "$EX"
refute "a .. path is not reported OK" "^OK$" subplan validate "$X" --plan "$EX"
X=$(subplan ovbypass gw '[{"id":"s1","objective":"o","paths":["backend/gateway/b.go"],"implementer":"claude"},{"id":"s2","objective":"o","paths":["backend/gateway/a/../b.go"],"implementer":"codex"}]')
expect "a .. path cannot hide an overlap" 1 "ERROR subtask s2: path backend/gateway/a/../b.go has a" subplan validate "$X"
X=$(subplan dot gw '[{"id":"s1","objective":"o","paths":["backend/gateway/b.go"],"implementer":"claude"},{"id":"s2","objective":"o","paths":["backend//gateway/./b.go"],"implementer":"codex"}]')
expect "./ and // segments are normalized before the overlap check" 1 "ERROR subtasks s1 and s2 own overlapping paths" subplan validate "$X"
X=$(plan dotdot "{$HEAD,\"tasks\":[{\"id\":\"a\",\"repo\":\"server\",\"objective\":\"o\",\"paths\":[\"backend/../x/\"],\"exclusions\":[\"/abs/\"],\"acceptance\":[\"a\"]}]}")
expect "plan validate rejects a .. owned path" 1 "ERROR task a: path backend/../x/ has a" validate "$X"
expect "plan validate rejects an absolute exclusion" 1 "ERROR task a: exclusion /abs/ is absolute" validate "$X"
expect "dispatch --paths rejects a .. path" 2 "--paths backend/gateway/../../outside.cs has a" dispatch "$OK" --task gw --phase implement --paths backend/gateway/../../outside.cs
expect "dispatch --paths rejects an absolute path" 2 "--paths C:/etc/x is absolute" dispatch "$OK" --task gw --phase implement --paths C:/etc/x
# malformed subtasks are errors, never silently dropped
X=$(subplan null gw '[null]')
expect "a null subtask is an error" 1 "ERROR subtask #1: must be an object, got null" subplan validate "$X"
refute "a null subtask is not OK" "^OK$" subplan validate "$X"
X=$(subplan mixed gw '[{"id":"s1","objective":"o","paths":["backend/gateway/a/"],"implementer":"claude"},"s2",3]')
expect "a string subtask is an error" 1 'ERROR subtask #2: must be an object, got "s2"' subplan validate "$X"
expect "a number subtask is an error" 1 "ERROR subtask #3: must be an object, got 3" subplan validate "$X"
X=$(subplan types gw '[{"id":"s1","objective":"o","paths":"backend/gateway/a/","implementer":"claude","deps":"s2"},{"id":["s2"],"objective":"o","paths":[1],"implementer":"codex"}]')
expect "paths that are not a list is an error" 1 'ERROR subtask s1: .paths. must be a list of strings, got "backend/gateway/a/"' subplan validate "$X"
expect "deps that are not a list is an error" 1 "ERROR subtask s1: .deps. must be a list of strings" subplan validate "$X"
expect "a non-string id is an error" 1 "ERROR subtask #2: .id. must be a string" subplan validate "$X"
expect "a non-string path is an error" 1 "ERROR subtask #2: .paths. must be a list of strings, got \[1\]" subplan validate "$X"
printf '{"schema":"rpg-factory.pipeline-subplan/1","plan":"ok.json","task":"gw","subtasks":{"id":"s1"}}\n' > "$TMP/sub-obj.json"
expect "subtasks that are not a list is an error" 1 "ERROR .subtasks. must be a non-empty list of objects" subplan validate "$TMP/sub-obj.json"
# one id rule (the schemas' pattern) for subplan validate, dispatch and verdict; unknown keys are errors (additionalProperties)
X=$(subplan badid gw '[{"id":"ui/settings","objective":"o","paths":["backend/gateway/a/"],"implementer":"claude"},{"id":"fix ui","objective":"o","paths":["backend/gateway/b/"],"implementer":"claude"}]')
expect "a subtask id with / is an error" 1 'ERROR subtask "ui/settings": id is not an id' subplan validate "$X"
expect "a subtask id with a space is an error" 1 'ERROR subtask "fix ui": id is not an id' subplan validate "$X"
refute "a malformed subtask id is never OK" "^OK$" subplan validate "$X"
expect "dispatch refuses the subplan with a malformed id" 1 "subplan is invalid.*id is not an id" dispatch "$OK" --task gw --phase implement --subplan "$X" --subtask ui/settings
expect "verdict refuses the same id (one rule)" 2 "--subtask is the id of a subtask of a plan task \(letters, digits" verdict "$OK" --task gw --phase review --sha abc1234 --by codex --state PASS --subtask ui/settings
X=$(subplan keys gw '[{"id":"s1","objective":"o","paths":["backend/gateway/a/"],"implementer":"claude","owner":"me"}]')
expect "an unknown subtask key is an error" 1 "ERROR subtask s1: unknown key .owner." subplan validate "$X"
printf '{"schema":"rpg-factory.pipeline-subplan/1","plan":"ok.json","task":"gw","extra":1,"subtasks":[{"id":"s1","objective":"o","paths":["backend/gateway/a/"],"implementer":"claude"}]}\n' > "$TMP/sub-top.json"
expect "an unknown subplan key is an error" 1 "ERROR unknown key .extra." subplan validate "$TMP/sub-top.json"
X=$(plan badtid "{$HEAD,\"tasks\":[{\"id\":\"a/b\",\"repo\":\"server\",\"objective\":\"o\",\"paths\":[\"x/\"],\"acceptance\":[\"a\"]}]}")
expect "plan validate: a task id with / is an error (same rule)" 1 'ERROR task id "a/b" is not an id' validate "$X"
X=$(plan intclash "{$HEAD,\"tasks\":[{\"id\":\"integration_server\",\"repo\":\"server\",\"objective\":\"o\",\"paths\":[\"x/\"],\"acceptance\":[\"a\"]}]}")
expect "plan validate: task integration_<repo> would share the integration QA's verdict file" 1 "ERROR task id .integration_server. is reserved: the integration QA of repo server" validate "$X"
X=$(plan leadreportclash "{$HEAD,\"tasks\":[{\"id\":\"run-lead\",\"repo\":\"server\",\"objective\":\"o\",\"paths\":[\"x/\"],\"acceptance\":[\"a\"]}]}")
expect "plan validate: task run-lead would share the run lead's report file" 1 "ERROR task id .run-lead. is reserved: the run lead keeps its reports under that name" validate "$X"
X=$(plan intreportclash "{$HEAD,\"repos\":{\"unused/repo\":{\"path\":\"$S\"}},\"tasks\":[{\"id\":\"integration_unused_repo\",\"repo\":\"server\",\"objective\":\"o\",\"paths\":[\"x/\"],\"acceptance\":[\"a\"]}]}")
expect "plan validate: an unused repo's sanitized integration target reserves its report name" 1 "ERROR task id .integration_unused_repo. is reserved: the integration QA of repo unused/repo keeps its verdicts and reports under that name" validate "$X"
X=$(plan intreportfree "{$HEAD,\"tasks\":[{\"id\":\"integration_helper\",\"repo\":\"server\",\"objective\":\"o\",\"paths\":[\"x/\"],\"acceptance\":[\"a\"]}]}")
expect "plan validate: an integration_ prefix without a report-name collision is allowed" 0 "^OK$" validate "$X"
# a no-worktree repo runs its subtasks one after another: the registry flag and the Unity marker
X=$(subplan par gw '[{"id":"s1","objective":"o","paths":["backend/gateway/a/"],"implementer":"claude"},{"id":"s2","objective":"o","paths":["backend/gateway/b/"],"implementer":"codex"}]')
expect "disjoint subtasks of a worktree repo share a wave" 0 "^Wave 1: s1, s2$" subplan validate "$X"
python3 -c 'import json,sys; r=json.load(open(sys.argv[1],encoding="utf-8")); r["repos"]["server"]["worktrees"]=False; r["repos"]["server"]["worktrees_reason"]="test flag"; json.dump(r,open(sys.argv[2],"w",encoding="utf-8"))' "$ROOT/registry.json" "$TMP/reg-nowt.json"
expect "registry worktrees=false: disjoint subtasks run one per wave" 0 "^Wave 2: s2$" --registry "$TMP/reg-nowt.json" subplan validate "$X"
expect "registry worktrees=false: the reason is printed" 0 "One subtask at a time \(no worktree: test flag\)" --registry "$TMP/reg-nowt.json" subplan validate "$X"
refute "registry worktrees=false: never two subtasks in one wave" "^Wave 1: s1, s2$" --registry "$TMP/reg-nowt.json" subplan validate "$X"
X=$(subplan marker t '[{"id":"s1","objective":"o","paths":["x/a/"],"implementer":"claude"},{"id":"s2","objective":"o","paths":["x/b/"],"implementer":"codex"}]')
expect "Unity marker (unregistered repo): disjoint subtasks run one per wave" 0 "^Wave 2: s2$" subplan validate "$X" --plan "$TOOL"
expect "Unity marker: the marker is named" 0 "One subtask at a time \(no worktree: ProjectSettings/ProjectVersion.txt present" subplan validate "$X" --plan "$TOOL"
expect "Unity marker --json: the serial reason is reported" 0 '"serial": "ProjectSettings' subplan validate "$X" --plan "$TOOL" --json
# placement: shared (default) or child (an Orca child of the task worktree, with a reason); never child without worktrees
SPC=$(subplan child gw '[
 {"id":"s1","objective":"o","paths":["backend/gateway/a/"],"implementer":"claude","placement":"shared"},
 {"id":"s2","objective":"o","paths":["backend/gateway/b.go"],"implementer":"codex","placement":"child","reason":"runs the full suite","checks":["c"]}]')
expect "placement shared and child (with a reason): OK" 0 "^OK$" subplan validate "$SPC"
X=$(subplan child-noreason gw '[{"id":"s1","objective":"o","paths":["backend/gateway/a/"],"implementer":"claude","placement":"child"}]')
expect "placement child without a reason is an error" 1 "ERROR subtask s1: placement child needs a .reason." subplan validate "$X"
X=$(subplan child-bad gw '[{"id":"s1","objective":"o","paths":["backend/gateway/a/"],"implementer":"claude","placement":"top"}]')
expect "an unknown placement is an error" 1 "ERROR subtask s1: placement .top. is not one of shared, child" subplan validate "$X"
X=$(subplan child-unity t '[{"id":"s1","objective":"o","paths":["x/a/"],"implementer":"claude","placement":"child","reason":"r"}]')
expect "placement child in a Unity project is an error" 1 "ERROR subtask s1: placement child in repo .tool., which takes no worktree" subplan validate "$X" --plan "$TOOL"
expect "placement child with registry worktrees=false is an error" 1 "placement child in repo .server., which takes no worktree \(test flag\)" --registry "$TMP/reg-nowt.json" subplan validate "$SPC"
if python3 - "$ROOT" "$SPC" <<'PY'
import importlib.util, json, sys
spec = importlib.util.spec_from_file_location("lint", sys.argv[1] + "/scripts/checks/artifact-lint.py")
m = importlib.util.module_from_spec(spec); spec.loader.exec_module(m)
schema = json.load(open(sys.argv[1] + "/docs/schemas/pipeline-subplan.schema.json", encoding="utf-8"))
value = json.load(open(sys.argv[2], encoding="utf-8"))
assert not m.schema_errors(value, schema, schema)
value["subtasks"][0]["placement"] = "top"
assert m.schema_errors(value, schema, schema), "an unknown placement must fail the schema"
PY
then pass=$((pass + 1)); echo "PASS  pipeline-subplan.schema.json knows placement and reason"
else fail=$((fail + 1)); echo "FAIL  pipeline-subplan.schema.json placement"; fi
# a UTF-8 BOM (PowerShell's Out-File / Set-Content) is no read error, for plans and subplans
printf '\xef\xbb\xbf' > "$TMP/bom.json"; cat "$OK" >> "$TMP/bom.json"
printf '\xef\xbb\xbf{"schema":"rpg-factory.pipeline-subplan/1","plan":"bom.json","task":"gw","subtasks":[{"id":"s1","objective":"o","paths":["backend/gateway/a/"],"implementer":"claude"}]}\n' > "$TMP/sub-bom.json"
expect "a plan with a UTF-8 BOM validates" 0 "^OK$" validate "$TMP/bom.json"
expect "a subplan (and its plan) with a UTF-8 BOM validates" 0 "^OK$" subplan validate "$TMP/sub-bom.json"
expect "dispatch reads a plan with a UTF-8 BOM" 0 "^Task lead for task gw" dispatch "$TMP/bom.json" --task gw --phase lead
expect "the task-lead spec names the subplan schema, plan and task" 0 "pipeline-subplan.schema.json; .plan. is .*ok.json, .task. is gw" dispatch "$OK" --task gw --phase lead

case_end subplan
fi

if has_case dispatch; then
case_start
echo "-- dispatch"
expect "server task lead: git creates a no-track task worktree" 0 "^git -C .* worktree add --no-track -b feat/core/demo-gw .*feat-core-demo-gw'? develop" dispatch "$OK" --task gw --phase lead --runner orca
refute "the task lead is no nested Orca worker (no worker-start)" "^orca orchestration worker-start" dispatch "$OK" --task gw --phase lead --runner orca
expect "task lead of a claude-implementer task is claude" 0 "^orca agent launch --agent claude --worktree .* --prompt " dispatch "$OK" --task gw --phase lead --runner orca
expect "task lead of a codex-implementer task is still claude (pipeline.lead_agent)" 0 "^orca agent launch --agent claude " dispatch "$OK" --task c2 --phase lead --runner orca
refute "task lead of a codex-implementer task is never codex" "^orca .*--agent codex" dispatch "$OK" --task c2 --phase lead --runner orca
expect "--agent codex on --phase lead warns" 0 "the task lead is claude \(step lead: first entry\); --agent codex is ignored for --phase lead \(implement, review and QA keep their routes\)" dispatch "$OK" --task gw --phase lead --runner orca --agent codex
expect "--agent codex on --phase lead still prints --agent claude" 0 "^orca agent launch --agent claude --worktree .* --prompt " dispatch "$OK" --task gw --phase lead --runner orca --agent codex
refute "--agent codex on --phase lead never launches codex" "^orca .*--agent codex" dispatch "$OK" --task gw --phase lead --runner orca --agent codex
expect "the codex task's implement session keeps its implementer" 0 "^orca orchestration worker-start .*--agent codex" dispatch "$OK" --task c2 --phase implement --runner orca
python3 -c 'import json,sys; r=json.load(open(sys.argv[1],encoding="utf-8")); r["pipeline"].pop("lead_agent",None); json.dump(r,open(sys.argv[2],"w",encoding="utf-8"))' "$ROOT/registry.json" "$TMP/reg-nolead.json"
expect "registry without pipeline.lead_agent: the task lead defaults to claude" 0 "^orca agent launch --agent claude " --registry "$TMP/reg-nolead.json" dispatch "$OK" --task c2 --phase lead --runner orca
expect "task lead creates its own Orca Run" 0 "create your OWN Run \(.orca orchestration run-create" dispatch "$OK" --task gw --phase lead
expect "task lead runs tier S and docs-only QA after review" 0 "For tier S and docs-only tasks, the lead runs the tier command after the review and records QA" dispatch "$OK" --task gw --phase lead
expect "task lead records its report and sends the one-line status with report --send" 0 "<pipeline> report <plan> --task gw --sha <HEAD> --body-file <file> --send. .* sends the one-line status to the run lead at run:R42" dispatch "$OK" --task gw --phase lead --report-to R42
expect_spec "task lead (orca handoff spec): the report is recorded and sent by report --send" "<pipeline> report <plan> --task gw --sha <HEAD> --body-file <file> --send. .* at run:R42" dispatch "$OK" --task gw --phase lead --report-to R42 --runner orca
refute "task lead spec: no raw orca send of the report, no --body <report> instruction" "--body <report>|--subject .?.?task done" dispatch "$OK" --task gw --phase lead --report-to R42
expect "task lead runs integrate after its verify PASS and report" 0 "After verify PASS and the report, run .<pipeline> integrate <plan> --task gw.\. Exit 3 \(conflict\): merge the topic into the task branch \(never rebase\)" dispatch "$OK" --task gw --phase lead
expect "task lead reports INTEGRATED with report --send" 0 "report <plan> --task gw --sha <HEAD> --body-file <file> --state INTEGRATED --send" dispatch "$OK" --task gw --phase lead
expect "task lead spec: the decision boundary" 0 "^Decide everything inside the owned paths yourself \(technical and artistic\)\. Ask the run lead \(.orca orchestration send --type question.\) only for a scope or owned-path change or a plan edit, a shared exclusive resource, a human gate, or a BLOCKED third FAIL\.$" dispatch "$OK" --task gw --phase lead
expect "--report-to accepts Orca's run:<id> form" 0 "sends the one-line status to the run lead at run:R42\)" dispatch "$OK" --task gw --phase lead --report-to run:R42
refute "--report-to run:<id> never doubles the prefix" "run:run:" dispatch "$OK" --task gw --phase lead --report-to run:R42
expect "--report-to goes only with the lead" 2 "--report-to goes with --phase lead, integrate or run-lead" dispatch "$OK" --task gw --phase implement --report-to R42
for pat in '"owned_paths": \[' '"backend/gateway/"' '"branch": "feat/core/demo-gw"' '"acceptance": \[' "subplan validate <subplan.json>" \
  "ONE fresh session in this task worktree" "--phase implement --subplan <subplan.json> --subtask <id>" "does NOT commit \(one shared index\)" \
  "you commit it with explicit paths" "one verify session .<dispatch> --phase verify" "\(codex for claude" \
  "verdict --phase verify" "On FAIL start a fresh fix session" "worker-release" \
  "<dispatch> = .<pipeline> dispatch <plan> --task gw." "placement child .*merge that branch into feat/core/demo-gw and remove the child at once" \
  "never create or remove a child worktree while a full tests/run-all.sh runs" \
  "branch feat/core/demo-gw, HEAD SHA, your Orca Run id" "the moment it reports, its candidate is superseded or it stops - not at task end" "status <plan> --orca-run <your run id>" \
  "Never push, tag, merge anywhere except through .integrate., or remove the task worktree; the run lead cleans up"; do
  expect "task-lead spec: $pat" 0 "$pat" dispatch "$OK" --task gw --phase lead
done
expect "Unity task lead: an agent launched in the main checkout" 0 "^orca agent launch --agent claude --worktree '?path:[^' ]*IndieRPGMMOAdventure'?" dispatch "$OK" --task c1 --phase lead --runner orca
refute "Unity task lead never creates a worktree" "new-top-level|--base-branch|worktree create" dispatch "$OK" --task c1 --phase lead --runner orca
refute "Unity task lead in the agent fallback never creates a worktree" '"isolation"|Create your own worktree' dispatch "$OK" --task c1 --phase lead --runner agent
expect "Unity task lead runs subtasks one after another" 0 "Subtasks, review and QA run one after another" dispatch "$OK" --task c1 --phase lead
refute "Unity review never creates a worktree" "new-top-level|--base-branch|worktree create" dispatch "$OK" --task c2 --phase review --sha abc1234 --runner orca
refute "Unity per-task qa never creates a worktree" "new-top-level|--base-branch|worktree create" dispatch "$OK" --task c1 --phase qa --sha abc1234 --runner orca
expect "Unity task lead works on the integration branch in the main checkout" 0 "No worktree: .*on branch feat/core/demo;" dispatch "$OK" --task c1 --phase lead
refute "Unity task lead rules 7 and 8 never mention removing a worktree" "^[78]\..*remove(s)? the (task )?worktree" dispatch "$OK" --task c1 --phase lead
expect "Unity task lead rule 8: the main checkout is never removed" 0 "^8\. Never push, merge anywhere except through .integrate., or tag; the main checkout is never removed" dispatch "$OK" --task c1 --phase lead
# the subagent rule of each session prompt comes from registry pipeline.subagents (scripts/lib/subagent_policy.py rule)
expect "task lead: rule 7 is the lead's subagent rule" 0 "^7\. Subagents: read-only scouts only, at most 2 in parallel, only when the task needs a broad search across the worktree.*use Agent subagent_type rpg-factory:factory-explorer with model sonnet \(claude-sonnet-5-5\)\.$" dispatch "$OK" --task gw --phase lead
expect "task lead: the push rule is now rule 8, after the subagent rule" 0 "^8\. Never push, tag, merge anywhere except through .integrate." dispatch "$OK" --task gw --phase lead
expect_spec "task lead (orca handoff spec): rule 7 is the subagent rule" "^7\. Subagents: read-only scouts only, at most 2 in parallel" dispatch "$OK" --task gw --phase lead --runner orca
expect_spec "task lead retains delivery reference" "Task lead for task .*references/delivery\.md" dispatch "$OK" --task gw --phase lead --runner orca
expect_spec "task lead runs context at each boundary and hands off on HANDOFF" "At each boundary \(after each subtask commit and each verdict\) run .<pipeline> context.; once it prints HANDOFF, write the handoff state .* ask the run lead for a fresh lead session instead of continuing" dispatch "$OK" --task gw --phase lead --runner orca
expect "task lead --runner agent runs claude: the claude subagent clause" 0 "7\. Subagents: read-only scouts only, at most 2 in parallel.*use Agent subagent_type rpg-factory:factory-explorer with model sonnet \(claude-sonnet-5-5\)" dispatch "$OK" --task gw --phase lead --runner agent
expect "Unity task lead: rule 7 is the subagent rule" 0 "^7\. Subagents: read-only scouts only, at most 2 in parallel" dispatch "$OK" --task c1 --phase lead
refute "Unity task lead prompt has no double period after the reason" "\.\. " dispatch "$OK" --task c1 --phase lead
# no_new_worktree <name> <args...>: exit 1, names the branch and `--phase lead`, and `git worktree list` is unchanged
no_new_worktree() {
  local name="$1"; shift; local before after out rc
  before=$(git -C "$S" worktree list --porcelain); out=$(python3 -B "$P" "$@" 2>&1); rc=$?; after=$(git -C "$S" worktree list --porcelain)
  if [ "$rc" = 1 ] && grep -q "has the task branch feat/core/demo-gw checked out" <<<"$out" && grep -q -- "--phase lead" <<<"$out" \
     && ! grep -q "new-top-level" <<<"$out" && [ "$before" = "$after" ]; then pass=$((pass + 1)); echo "PASS  $name"
  else fail=$((fail + 1)); echo "FAIL  $name (rc=$rc)"; sed 's/^/      /' <<<"$out" | head -10; fi
}
no_new_worktree "implement without the task worktree: error, no worktree" dispatch "$OK" --task gw --phase implement --runner orca
no_new_worktree "review without the task worktree: error, no worktree" dispatch "$OK" --task gw --phase review --sha abc1234 --runner orca
no_new_worktree "per-task qa without the task worktree: error, no worktree" dispatch "$OK" --task gw --phase qa --sha abc1234 --runner orca
no_new_worktree "agent fallback without the task worktree: error too" dispatch "$OK" --task gw --phase implement --runner agent
expect "client implement: main checkout, no new worktree" 0 "--agent claude --worktree '?path:[^' ]*IndieRPGMMOAdventure'?" dispatch "$OK" --task c1 --phase implement --runner orca
refute "client implement has no creation flags" "new-top-level|--base-branch|worktree create" dispatch "$OK" --task c1 --phase implement --runner orca
expect "Unity implement without --paths is a sub-session that does not commit" 0 "Do NOT commit, stage or stash" dispatch "$OK" --task c1 --phase implement
refute "Unity implement never prints a committing worker" "commit explicit|Implementation worker \(" dispatch "$OK" --task c1 --phase implement
refute "Unity implement in the agent fallback never commits or creates a worktree" "commit explicit|isolation|Create your own worktree" dispatch "$OK" --task c1 --phase implement --runner agent
expect_spec "registry worktrees=false: implement does not commit" "Do NOT commit, stage or stash" --registry "$TMP/reg-nowt.json" dispatch "$OK" --task gw --phase implement --runner orca
refute "registry worktrees=false: implement never creates a worktree" "new-top-level|--base-branch|worktree create" --registry "$TMP/reg-nowt.json" dispatch "$OK" --task gw --phase implement --runner orca
refute_spec "registry worktrees=false: the implement spec never commits" "commit explicit" --registry "$TMP/reg-nowt.json" dispatch "$OK" --task gw --phase implement --runner orca
expect_spec "Unity marker (unregistered repo): implement does not commit" "Do NOT commit, stage or stash" dispatch "$TOOL" --task t --phase implement --runner orca
refute "Unity marker: implement never creates a worktree" "new-top-level|--base-branch|worktree create" dispatch "$TOOL" --task t --phase implement --runner orca
refute_spec "Unity marker: the implement spec never commits" "commit explicit" dispatch "$TOOL" --task t --phase implement --runner orca
expect "next Unity task warns until the previous task has QA PASS" 0 "task c1 has no QA PASS yet" dispatch "$OK" --task c2 --phase implement
expect "review of codex's code goes to claude, read-only in the main checkout" 0 "--agent claude --worktree '?path:" dispatch "$OK" --task c2 --phase review --sha abc1234 --runner orca
expect "review needs a candidate SHA" 2 "review needs --sha" dispatch "$OK" --task gw --phase review
expect "per-task qa in the Unity project" 0 "task c1" dispatch "$OK" --task c1 --phase qa --sha abc1234
expect "agent fallback task lead for another repo: creates the task worktree from the base" 0 "Create your own worktree first: .*-b feat/core/demo-gw develop" dispatch "$OK" --task gw --phase lead --runner agent
refute "agent fallback for the Unity project has no isolation" '"isolation"' dispatch "$OK" --task c1 --phase implement --runner agent
# the task lead's worktree exists: every session of the task joins it
git -C "$S" worktree add -q "$TMP/demo-gw" -b feat/core/demo-gw develop 2>/dev/null
WT="--worktree '?path:[^' ]*demo-gw'?"
expect "implement joins the task worktree" 0 "--agent claude $WT" dispatch "$OK" --task gw --phase implement --runner orca
refute "implement never creates a worktree" "new-top-level|--base-branch" dispatch "$OK" --task gw --phase implement --runner orca
expect "implement sub-session does not commit" 0 "Do NOT commit, stage or stash: one shared index" dispatch "$OK" --task gw --phase implement
expect "implement runs no suites, only a syntax check" 0 "Run no test suites; only a syntax check of the files you edited" dispatch "$OK" --task gw --phase implement
expect "implement sub-session reports changed paths and check counts to the task lead" 0 "Report to the task lead: changed paths" dispatch "$OK" --task gw --phase implement
expect "subtask paths narrow the sub-session" 0 '"subtask_paths": \[' dispatch "$OK" --task gw --phase implement --paths backend/gateway/x.go
expect "a subtask session may name its own model" 0 "--agent codex $WT" dispatch "$OK" --task gw --phase implement --paths backend/gateway/x.go --agent codex --runner orca
expect "subtask paths inside a task exclusion are refused" 2 "--paths backend/shared/proto/wire.proto overlap the exclusions of task gw: backend/shared/proto/" dispatch "$EX" --task gw --phase implement --paths backend/shared/proto/wire.proto
expect "subtask paths containing a task exclusion are refused" 2 "--paths backend/shared/ overlap the exclusions of task gw" dispatch "$EX" --task gw --phase implement --paths backend/gateway/x.go backend/shared/
refute "an excluded subtask path never reaches a worker" "subtask_paths|orca orchestration" dispatch "$EX" --task gw --phase implement --paths backend/shared/proto/wire.proto --runner orca
expect "subtask paths outside the owned paths are refused" 2 "--paths backend/other outside the owned paths of task gw" dispatch "$OK" --task gw --phase implement --paths backend/other
expect "--paths goes only with implement" 2 "--paths .* goes with --phase implement" dispatch "$OK" --task gw --phase review --sha abc1234 --paths backend/gateway/x.go
expect "review of claude's code goes to codex, in the task worktree" 0 "--agent codex $WT" dispatch "$OK" --task gw --phase review --sha abc1234 --runner orca
refute "review never creates a worktree" "new-top-level|--base-branch" dispatch "$OK" --task gw --phase review --sha abc1234 --runner orca
expect "review checks HEAD is the candidate in the shared worktree" 0 "who keeps HEAD at the candidate: first check .git rev-parse HEAD. equals it" dispatch "$OK" --task gw --phase review --sha abc1234
expect "per-task qa in a worktree repo runs in the task worktree" 0 "--agent codex $WT" dispatch "$OK" --task gw --phase qa --sha abc1234 --runner orca
refute "per-task qa never creates a worktree" "new-top-level|--base-branch" dispatch "$OK" --task gw --phase qa --sha abc1234 --runner orca
expect "per-task qa names the task" 0 "QA worker .*branch feat/core/demo-gw, task gw" dispatch "$OK" --task gw --phase qa --sha abc1234
expect "a second task lead resumes in the existing task worktree" 0 "^orca agent launch --agent claude $WT" dispatch "$OK" --task gw --phase lead --runner orca
refute "a resumed task lead prints no worktree add and no orca worktree set" "worktree add|worktree set|worktree create" dispatch "$OK" --task gw --phase lead --runner orca
expect "agent fallback for a codex reviewer starts a fresh Claude session" 0 '"subagent_type": "general-purpose"' dispatch "$OK" --task gw --phase review --sha abc1234 --runner agent
expect "agent fallback for a codex reviewer says SAME_MODEL in the prompt" 0 'SAME_MODEL: this session was planned for codex; the Agent-tool fallback runs Claude only' dispatch "$OK" --task gw --phase review --sha abc1234 --runner agent
expect "agent fallback for a codex reviewer says SAME_MODEL on stderr" 0 "starts a fresh Claude session for this codex session: SAME_MODEL" dispatch "$OK" --task gw --phase review --sha abc1234 --runner agent
refute "agent fallback never uses the codex subagent" "codex:codex-rescue" dispatch "$OK" --task gw --phase review --sha abc1234 --runner agent
refute "agent fallback for a claude session is not SAME_MODEL" "SAME_MODEL: this session" dispatch "$OK" --task gw --phase implement --runner agent
expect "agent fallback for a codex subtask session: Claude, SAME_MODEL" 0 'SAME_MODEL: this session was planned for codex' dispatch "$OK" --task gw --phase implement --paths backend/gateway/x.go --agent codex --runner agent
expect "agent fallback names the existing task worktree" 0 "Placement: work in the existing checkout .*demo-gw" dispatch "$OK" --task gw --phase review --sha abc1234 --runner agent
expect "implement (shared, claude): the implement subagent rule" 0 "^Subagents: read-only scouts only, at most 2 in parallel, only when the change needs a search across many files.*use Agent subagent_type rpg-factory:factory-explorer with model sonnet \(claude-sonnet-5-5\)\.$" dispatch "$OK" --task gw --phase implement
expect "implement (shared, codex implementer): the codex subagent clause" 0 "^Subagents: read-only scouts only, at most 2 in parallel, only when the change needs a search across many files.*run them on gpt-6.1-terra with effort medium\.$" dispatch "$OK" --task c2 --phase implement
expect_spec "implement (shared, orca spec): the subagent rule" "^Subagents: read-only scouts only, at most 2 in parallel, only when the change needs a search" dispatch "$OK" --task gw --phase implement --runner orca
expect "implement (child): the implement subagent rule" 0 "^Subagents: read-only scouts only, at most 2 in parallel, only when the change needs a search across many files.*use Agent subagent_type rpg-factory:factory-explorer with model sonnet \(claude-sonnet-5-5\)\.$" dispatch "$OK" --task gw --phase implement --placement child
expect "implement of a codex subtask session --runner agent: the claude clause (the session runs claude)" 0 "Subagents: read-only scouts only, at most 2 in parallel, only when the change needs a search.*use Agent subagent_type rpg-factory:factory-explorer with model sonnet \(claude-sonnet-5-5\)" dispatch "$OK" --task gw --phase implement --paths backend/gateway/x.go --agent codex --runner agent
refute "implement of a codex subtask session --runner agent: no codex clause" "run them on gpt-6.1-terra with effort medium" dispatch "$OK" --task gw --phase implement --paths backend/gateway/x.go --agent codex --runner agent
expect "review by codex names the reviewer's own model (gpt-6.1-terra), the verdict stays the reviewer's" 0 "^Subagents: read-only scouts only, at most 3 in parallel, only when a claim in the diff needs a check across many files.*they stay on your own agent, codex \(run them on gpt-6.1-terra with effort medium\), never the other agent, and the verdict stays yours\.$" dispatch "$OK" --task gw --phase review --sha abc1234
expect "review by claude names claude's Sonnet alias" 0 "^Subagents: read-only scouts only, at most 3 in parallel, only when a claim in the diff.*they stay on your own agent, claude \(use Agent subagent_type rpg-factory:factory-explorer with model sonnet \(claude-sonnet-5-5\)\), never the other agent, and the verdict stays yours\.$" dispatch "$OK" --task c2 --phase review --sha abc1234
expect "review --runner agent turns a codex review into claude SAME_MODEL: the rule names claude's Sonnet alias" 0 "Subagents: read-only scouts only, at most 3 in parallel, only when a claim in the diff.*they stay on your own agent, claude \(use Agent subagent_type rpg-factory:factory-explorer with model sonnet \(claude-sonnet-5-5\)\), never the other agent, and the verdict stays yours\." dispatch "$OK" --task gw --phase review --sha abc1234 --runner agent
refute "review --runner agent: the rule never names the codex model" "your own agent, codex" dispatch "$OK" --task gw --phase review --sha abc1234 --runner agent
expect_spec "review (orca spec): the review rule" "^Subagents: read-only scouts only, at most 3 in parallel, only when a claim in the diff" dispatch "$OK" --task gw --phase review --sha abc1234 --runner orca
expect "task QA: no subagents" 0 "^Subagents: none in this session \(never: QA runs the checks itself and grades the evidence\)\.$" dispatch "$OK" --task gw --phase qa --sha abc1234
expect "task QA --runner agent: no subagents" 0 "Subagents: none in this session" dispatch "$OK" --task gw --phase qa --sha abc1234 --runner agent
expect_spec "task QA (orca spec): no subagents" "^Subagents: none in this session" dispatch "$OK" --task gw --phase qa --sha abc1234 --runner orca
SPEC_RULE='Your spec is complete: read skills/delivery/references/delivery\.md only when blocked by something the spec does not cover\.'
for phase in 'implement' 'implement --placement child' 'review --sha abc1234' 'verify --sha abc1234' 'qa --sha abc1234'; do
  expect_spec "$phase: spec is complete" "$SPEC_RULE" dispatch "$OK" --task gw --phase $phase --runner orca
  pp_spec dispatch "$OK" --task gw --phase $phase --runner orca
  if [ "$RC" = 0 ] && [ "$SRC" = 0 ] && ! grep -vF 'Your spec is complete: read skills/delivery/references/delivery.md only when blocked by something the spec does not cover.' <<<"$SPEC" | grep -q 'delivery\.md'; then
    pass=$((pass + 1)); echo "PASS  $phase: no other delivery reference"
  else fail=$((fail + 1)); echo "FAIL  $phase: another delivery reference or missing spec"; fi
done
# the language policy: every spec kind carries the Language line (registry workspace.report_language, else the user's language)
LANG_RULE="^Language: write everything in English \(files, plans, briefs, messages, commits, PR text\)\. Reports between sessions are English; only the run lead reports to the owner in [A-Za-z' ]+\.$"
for phase in 'lead --report-to run:x' 'implement' 'implement --placement child' 'review --sha abc1234' 'verify --sha abc1234' 'qa --sha abc1234'; do
  expect_spec "$phase: spec carries the Language line" "$LANG_RULE" dispatch "$OK" --task gw --phase $phase --runner orca
done
expect "planner: the prompt carries the Language line" 0 "$LANG_RULE" planner --request "add a thing"
expect "the registry report language is named in the Language line" 0 "to the owner in Vietnamese\.$" planner --request "add a thing"
expect "registry none: no report language means the user's language" 0 "to the owner in the user's language\.$" --registry none planner --request "add a thing"
refute_spec "non-plugin review does not name plugin checklist" 'plugin-review\.md' dispatch "$OK" --task gw --phase review --sha abc1234 --runner orca
expect_spec "non-plugin review retains routed checklist" "the routed lead skill's review checklist" dispatch "$OK" --task gw --phase review --sha abc1234 --runner orca
PLUGIN=$(plan plugin-prompt "{$HEAD,\"repos\":{\"plugin\":{\"path\":\"tool\",\"base\":\"develop\"}},\"tasks\":[{\"id\":\"t\",\"repo\":\"plugin\",\"objective\":\"o\",\"paths\":[\"x/\"],\"acceptance\":[\"a\"]}]}")
expect_spec "plugin key review names plugin checklist" 'skills/factory-core/references/plugin-review\.md' dispatch "$PLUGIN" --task t --phase review --sha abc1234 --runner orca
expect_spec "plugin key verify names plugin checklist" 'skills/factory-core/references/plugin-review\.md' dispatch "$PLUGIN" --task t --phase verify --sha abc1234 --runner orca
refute_spec "non-plugin verify does not name plugin checklist" 'plugin-review\.md' dispatch "$OK" --task gw --phase verify --sha abc1234 --runner orca
mkdir -p "$T/.claude-plugin"; printf '{}\n' > "$T/.claude-plugin/plugin.json"
expect_spec "plugin manifest review names plugin checklist" 'skills/factory-core/references/plugin-review\.md' dispatch "$TOOL" --task t --phase review --sha abc1234 --runner orca
rm "$T/.claude-plugin/plugin.json"; rmdir "$T/.claude-plugin"
# a checkout with tests/run-all.sh (no --list-suites: no suite list, no bash run) gets the tier command and the CI clause
mkdir -p "$T/tests"; echo 'exit 0' > "$T/tests/run-all.sh"
TASK_QA='Task QA: never a full tests/run-all\.sh run; CI runs the affected suites per change and ci-ok must be green before merging'
expect_spec "run-all repo verify spec: the task QA CI clause" "$TASK_QA" dispatch "$PLUGIN" --task t --phase verify --sha abc1234 --runner orca
expect_spec "run-all repo task QA spec: the task QA CI clause" "$TASK_QA" dispatch "$PLUGIN" --task t --phase qa --sha abc1234 --runner orca
# no check suites (and no suite list): the safe form, one job, and the spec says to name the suites in the task checks
SAFE_FORM="^tests/run-all\.sh --affected --base [^ ]+ -j 1$"
SAFE_WHY="No check suites: the whole affected closure runs; name the suites that test the changed behaviour in the task checks to scope it [(]--within[)]\."
expect_spec "task QA spec without check suites: the safe form --affected --base <base> -j 1" "$SAFE_FORM" dispatch "$PLUGIN" --task t --phase qa --sha abc1234 --runner orca
expect_spec "task QA spec without check suites: says to name the suites to scope it" "$SAFE_WHY" dispatch "$PLUGIN" --task t --phase qa --sha abc1234 --runner orca
expect_spec "verify spec without check suites: the safe form and its explanation" "$SAFE_FORM" dispatch "$PLUGIN" --task t --phase verify --sha abc1234 --runner orca
refute_spec "task QA spec without check suites: no --within, no --only-suites, no -j 2" "--within tests|--only-suites| -j 2$" dispatch "$PLUGIN" --task t --phase qa --sha abc1234 --runner orca
# check suites the checkout's run-all lists: --affected --base <review base> --within <the suites> -j 1, scoped to them
cat > "$T/tests/run-all.sh" <<'RUNALL'
case "$1" in --list-suites) echo tests/x.test.sh; echo tests/y.test.sh; exit 0 ;; esac
exit 0
RUNALL
SCOPED=$(plan plugin-scoped "{$HEAD,\"repos\":{\"plugin\":{\"path\":\"tool\",\"base\":\"develop\"}},\"tasks\":[{\"id\":\"t\",\"repo\":\"plugin\",\"objective\":\"o\",\"paths\":[\"x/\"],\"acceptance\":[\"a\"],\"checks\":[\"bash tests/y.test.sh\",\"tests/run-all.sh --affected --only-suites tests/x.test.sh\"]}]}")
SCOPED_FORM="^tests/run-all\.sh --affected --base [^ ]+ --within tests/x\.test\.sh,tests/y\.test\.sh -j 1$"
SCOPED_WHY="The command runs only the suites the task checks name [(]--within[)], each with its affected cases; the other affected suites are left to CI\."
expect_spec "task QA spec with check suites: --affected --base <base> --within <check suites> -j 1" "$SCOPED_FORM" dispatch "$SCOPED" --task t --phase qa --sha abc1234 --runner orca
expect_spec "task QA spec with check suites: says the other affected suites are left to CI" "$SCOPED_WHY" dispatch "$SCOPED" --task t --phase qa --sha abc1234 --runner orca
expect_spec "verify spec with check suites: the same scoped command" "$SCOPED_FORM" dispatch "$SCOPED" --task t --phase verify --sha abc1234 --runner orca
# a released verify session left its run-all alive, holding a test slot for hours: the verify spec makes the session stop
# the run it started, by its PID, never by pattern, and confirm its slot is free before any verdict or report
expect_spec "verify spec: stop the run-all you started by its PID before any verdict or report" 'Before you record any verdict or report, stop every tests/run-all\.sh run you started, by the PID you started it with: `kill <pid>` \(Windows Git Bash: `taskkill //PID <winpid> //T //F`' dispatch "$SCOPED" --task t --phase verify --sha abc1234 --runner orca
expect_spec "verify spec: never stop a run by pattern" 'never by pattern \(no `pkill -f`, no `taskkill /IM`\)' dispatch "$SCOPED" --task t --phase verify --sha abc1234 --runner orca
expect_spec "verify spec: confirm the slot is free under the resolved slot directory or by status" 'confirm your test slot is free: no directory under [^ ]*run-all-slots whose `checkout` file names this checkout, or `[^`]* status [^`]*plugin-scoped\.json[^`]*` prints no `Slots:` line for this checkout' dispatch "$SCOPED" --task t --phase verify --sha abc1234 --runner orca
expect_spec "verify spec: a slot still held is NOT_RUN or BLOCKED, never PASS" 'A slot still held means QA NOT_RUN or BLOCKED naming the slot and its PID, never PASS\.' dispatch "$SCOPED" --task t --phase verify --sha abc1234 --runner orca
refute_spec "task QA spec with check suites: no safe-form explanation, no --only-suites, no -j 2" "No check suites|--only-suites| -j 2$" dispatch "$SCOPED" --task t --phase qa --sha abc1234 --runner orca
expect "task QA with check suites: the plain print prompt names the same command" 0 "tests/run-all\.sh --affected --base [^ ]+ --within tests/x\.test\.sh,tests/y\.test\.sh -j 1" dispatch "$SCOPED" --task t --phase qa --sha abc1234 --runner print
# the integration QA names the workspace checks the change reaches, against the plan's base (the repo base branch)
expect_spec "integration QA spec: --workspace-only --base <plan base>" "^tests/run-all\.sh --workspace-only --base develop$" dispatch "$SCOPED" --task integration:plugin --phase qa --sha abc1234 --runner orca
refute_spec "integration QA spec: never a bare --workspace-only or a task-scoped form" "^tests/run-all\.sh --workspace-only$|--within" dispatch "$SCOPED" --task integration:plugin --phase qa --sha abc1234 --runner orca
expect_spec "integration QA spec: exit 6 is NOT_RUN, never PASS, and the no-base fallback is graded" "Exit 6 from the tier command means no workspace check was reached: that is NOT_RUN, never PASS; then run \`tests/run-all\.sh --workspace-only\` without --base and grade that run\." dispatch "$SCOPED" --task integration:plugin --phase qa --sha abc1234 --runner orca
rm "$T/tests/run-all.sh"; rmdir "$T/tests"
# the run lead's RPG_FACTORY_WORKSPACE reaches the implement, verify and QA specs (a worker may not inherit it);
# unset or empty, no such line
TEST_ENV="^Test environment: set RPG_FACTORY_WORKSPACE=[^ ]*ws'? for every test run \(the run lead's environment sets it; a worker session may not inherit it\)\.$"
for phase in 'implement' 'verify --sha abc1234' 'qa --sha abc1234'; do
  expect_spec "$phase spec: the run lead's RPG_FACTORY_WORKSPACE for every test run" "$TEST_ENV" dispatch "$TOOL" --task t --phase $phase --runner orca
  RPG_FACTORY_WORKSPACE= refute_spec "$phase spec: an empty RPG_FACTORY_WORKSPACE adds no test environment line" "Test environment: set RPG_FACTORY_WORKSPACE" dispatch "$TOOL" --task t --phase $phase --runner orca
done
expect_spec "worktree repo implement spec: the test environment line" "$TEST_ENV" dispatch "$OK" --task gw --phase implement --runner orca
# Session notes reach each kind of session; the lead also forwards them in its dispatch definition.
for phase in 'implement' 'verify --sha abc1234' 'lead --report-to run:x'; do
  RPG_FACTORY_SESSION_NOTE= expect_spec "$phase spec: first session note" '^Session note: one$' dispatch "$TOOL" --task t --phase $phase --runner orca --note one --note 'two  words'
  RPG_FACTORY_SESSION_NOTE= expect_spec "$phase spec: normalized second session note" '^Session note: two words$' dispatch "$TOOL" --task t --phase $phase --runner orca --note one --note 'two  words'
  RPG_FACTORY_SESSION_NOTE= refute_spec "$phase spec: no session note when empty" 'Session note:' dispatch "$TOOL" --task t --phase $phase --runner orca
  RPG_FACTORY_SESSION_NOTE= refute_spec "$phase spec: no session note forwarding rule when empty" '^9\. Session notes:' dispatch "$TOOL" --task t --phase $phase --runner orca
done
refute_spec "implement spec: an unset session note adds no note" 'Session note:' dispatch "$TOOL" --task t --phase implement --runner orca
for phase in 'review --sha abc1234' 'qa --sha abc1234'; do
  RPG_FACTORY_SESSION_NOTE='env note' expect_spec "$phase spec: environment session note" '^Session note: env note$' dispatch "$TOOL" --task t --phase $phase --runner orca
done
RPG_FACTORY_SESSION_NOTE= expect_spec "lead spec: dispatch forwards quoted notes" "<dispatch>.* --note=one '--note=two words'" dispatch "$TOOL" --task t --phase lead --report-to run:x --runner orca --note one --note 'two  words'
RPG_FACTORY_SESSION_NOTE='env note' expect_spec "lead spec: dispatch forwards environment note" "<dispatch>.* --note=one '--note=env note'" dispatch "$TOOL" --task t --phase lead --report-to run:x --runner orca --note one
RPG_FACTORY_SESSION_NOTE= expect_spec "lead spec: session note forwarding rule" '^9\. Session notes: <dispatch> carries the session notes below as --note / --note-file; keep them on every session you dispatch\.$' dispatch "$TOOL" --task t --phase lead --report-to run:x --runner orca --note one --note 'two  words'
printf 'rule nine\n' > "$TMP/nf-rule9.txt"
RPG_FACTORY_SESSION_NOTE= expect_spec "lead spec: session note forwarding rule with only --note-file" '^9\. Session notes: <dispatch> carries the session notes below as --note / --note-file; keep them on every session you dispatch\.$' dispatch "$TOOL" --task t --phase lead --report-to run:x --runner orca --note-file "$TMP/nf-rule9.txt"
RPG_FACTORY_SESSION_NOTE= expect "dispatch: empty session note is rejected" 2 - dispatch "$TOOL" --task t --phase implement --runner orca --note ''
# note_forward <name> <lead's RPG_FACTORY_SESSION_NOTE> <note>... -- <lead dispatch args...>: the lead spec's <dispatch>
# definition, its <pipeline> and <plan> placeholders replaced from the same line, runs as an implement dispatch with an
# empty caller note; it must exit 0 and the implement spec must carry each note unchanged (a note may start with - or --)
note_forward() {
  local name="$1" envnote="$2" notes=() n line cmd= out rc spec src found
  local re='<pipeline> = `([^`]*)`; <plan> = `([^`]*)`; <dispatch> = `([^`]*)`\.'
  shift 2
  while [ "$1" != -- ]; do notes+=("$1"); shift; done; shift
  RPG_FACTORY_SESSION_NOTE="$envnote" pp_spec "$@"
  while IFS= read -r line; do
    line=${line%"$CR"}
    if [[ $line =~ $re ]]; then
      cmd=${BASH_REMATCH[3]}; cmd=${cmd//<pipeline>/"${BASH_REMATCH[1]}"}; cmd=${cmd//<plan>/"${BASH_REMATCH[2]}"}; break
    fi
  done <<<"$SPEC"
  if [ "$RC" != 0 ] || [ -z "$cmd" ]; then
    fail=$((fail + 1)); echo "FAIL  $name: no <dispatch> definition in the lead spec (rc=$RC)"; head -20 <<<"$SPEC"; return
  fi
  out=$(RPG_FACTORY_SESSION_NOTE= bash -c "$cmd --phase implement --runner orca" 2>&1); rc=$?
  if [ "$rc" = 0 ]; then pass=$((pass + 1)); echo "PASS  $name: the forwarded <dispatch> runs"
  else fail=$((fail + 1)); echo "FAIL  $name: the forwarded <dispatch> exits $rc: $cmd"; sed 's/^/      /' <<<"$out" | head -20; return; fi
  spec=$(read_spec "$out"); src=$?
  for n in "${notes[@]}"; do
    found=1
    while IFS= read -r line; do [ "${line%"$CR"}" = "Session note: $n" ] && { found=0; break; }; done <<<"$spec"
    if [ "$src" = 0 ] && [ "$found" = 0 ]; then pass=$((pass + 1)); echo "PASS  $name: the implement spec has 'Session note: $n'"
    else fail=$((fail + 1)); echo "FAIL  $name: no 'Session note: $n' in the implement spec (spec rc=$src)"; head -20 <<<"$spec"; fi
  done
}
note_forward "lead -> implement: notes starting with - and --" '' -x --foo -- dispatch "$TOOL" --task t --phase lead --report-to run:x --runner orca --note=-x --note=--foo
note_forward "lead -> implement: an environment note starting with -" -e -e -- dispatch "$TOOL" --task t --phase lead --report-to run:x --runner orca
# --note-file FILE (repeatable): the file's text reaches the spec verbatim under 'Session note file <abs path>:'; a missing
# or blank file exits 2. The lead spec forwards it as --note-file=<abs path>.
printf 'forward me\nsecond line\n' > "$TMP/nf-fwd.txt"
printf ' \n\t\n\n' > "$TMP/nf-blank.txt"
expect "dispatch: a missing --note-file exits 2 and names the option" 2 '--note-file' dispatch "$TOOL" --task t --phase implement --runner orca --note-file "$TMP/nf-missing.txt"
expect "dispatch: a blank --note-file exits 2 and names the option" 2 '--note-file' dispatch "$TOOL" --task t --phase implement --runner orca --note-file "$TMP/nf-blank.txt"
expect "dispatch: a missing --note-file on a lead dispatch exits 2" 2 '--note-file' dispatch "$TOOL" --task t --phase lead --report-to run:x --runner orca --note-file "$TMP/nf-missing.txt"
for phase in 'implement' 'verify --sha abc1234' 'lead --report-to run:x'; do
  expect_spec "$phase spec: the note file header names the file" '^Session note file .*nf-fwd\.txt:$' dispatch "$TOOL" --task t --phase $phase --runner orca --note-file "$TMP/nf-fwd.txt"
  expect_spec "$phase spec: the note file text follows its header" '^forward me$' dispatch "$TOOL" --task t --phase $phase --runner orca --note-file "$TMP/nf-fwd.txt"
  refute_spec "$phase spec: no note file section without --note-file" 'Session note file' dispatch "$TOOL" --task t --phase $phase --runner orca
done
expect_spec "lead spec: dispatch forwards --note-file" '<dispatch>.*--note-file=.*nf-fwd\.txt' dispatch "$TOOL" --task t --phase lead --report-to run:x --runner orca --note-file "$TMP/nf-fwd.txt"
refute_spec "lead spec: no --note-file forwarded without one" '--note-file=' dispatch "$TOOL" --task t --phase lead --report-to run:x --runner orca
note_forward "lead -> implement: a forwarded --note-file dispatch runs" '' one -- dispatch "$TOOL" --task t --phase lead --report-to run:x --runner orca --note one --note-file "$TMP/nf-fwd.txt"
# Launch notes never travel on the command line (cmd.exe misreads parentheses and quotes): every launch line carries
# only the one-line pointer, whatever the notes contain; the spec holds them, the --note-file text unchanged.
if python3 -B - "$P" "$TOOL" "$TMP" <<'PY'
import os, pathlib, shlex, subprocess, sys
p, plan, tmp = sys.argv[1:]
env = {k: v for k, v in os.environ.items() if k != "RPG_FACTORY_SESSION_NOTE"}
body = 'file ( ) " \' & | text\n  indented   line with  gaps (x)\n\nlast line\n'
note = 'run ( ) " \' & | note\nwith  a second line'
nfile = pathlib.Path(tmp) / "nf-tricky.txt"
def dispatch(phase, notes, text):
    nfile.write_bytes(text.encode("utf-8"))  # bytes: no newline translation on Windows
    args = ["dispatch", plan, "--task", "t", "--phase", *phase, "--runner", "orca"]
    for n in notes:
        args += ["--note", n]
    args += ["--note-file", str(nfile)]
    r = subprocess.run([sys.executable, "-B", p, *args], capture_output=True, text=True, env=env)
    assert r.returncode == 0, (args, r.stderr)
    return r.stdout
def pointers(out):
    found = []
    for line in out.splitlines():
        if "Read your task spec at" not in line:
            continue
        argv = shlex.split(line)
        flag = "--prompt" if "--prompt" in argv else "--spec"
        found.append(argv[argv.index(flag) + 1])
    assert found, out
    return found
def spec_of(prompt):
    prefix, suffix = "Read your task spec at ", " and follow it."
    assert prompt.startswith(prefix) and prompt.endswith(suffix) and "\n" not in prompt, repr(prompt)
    path = pathlib.Path(prompt[len(prefix):-len(suffix)])
    assert path.is_absolute(), path
    return path.read_text(encoding="utf-8")
collapsed = " ".join(note.split())
paths = []
for phase in (["lead", "--report-to", "run:x"], ["implement"]):
    out = dispatch(phase, [note], body)
    assert "run (" not in out and "last line" not in out and "second line" not in out, out  # no note text on any line
    for prompt in pointers(out):
        spec = spec_of(prompt)
        assert f"Session note: {collapsed}" in spec, spec
        header = f"Session note file {os.path.abspath(nfile)}:\n"
        assert header + body[:-1] in spec, spec  # verbatim: gaps, indentation and the blank line are kept
        paths.append(prompt)
# two dispatches that differ only in a note, or only in the note file's text, name two different spec files
a = pointers(dispatch(["implement"], [note], body))
b = pointers(dispatch(["implement"], [note + " more"], body))
c = pointers(dispatch(["implement"], [note], body + "one more line\n"))
assert len({a[-1], b[-1], c[-1]}) == 3, (a, b, c)
assert "last line" in spec_of(a[-1]) and "one more line" not in spec_of(a[-1])  # the first spec is not overwritten
assert "one more line" in spec_of(c[-1])
PY
then pass=$((pass + 1)); echo "PASS  launch notes stay off the command line; the spec holds --note and --note-file verbatim"
else fail=$((fail + 1)); echo "FAIL  launch notes stay off the command line; the spec holds --note and --note-file verbatim"; fi
if python3 -B - "$ROOT" "$TMP" <<'PY'
import importlib.util, pathlib, shlex, sys, tempfile
spec = importlib.util.spec_from_file_location("fp", sys.argv[1] + "/scripts/factory-pipeline.py")
m = importlib.util.module_from_spec(spec); spec.loader.exec_module(m)
alias = r'C:\Users\u\AppData\Local\Microsoft\WindowsApps\python3.exe'
exe = r'C:\Py\python.exe'
which = lambda n: alias
line = m.python_alias_line('win32', which, exe)
assert line.startswith('Python: python3 here is likely the Microsoft Store alias') and alias in line and shlex.quote(exe) in line
assert m.python_alias_line('linux', which, exe) == ''
with tempfile.TemporaryDirectory(dir=sys.argv[2]) as tmp:
    probe = pathlib.Path(tmp) / 'python3.exe'
    shim = lambda n: r'C:\Py\python3.exe'
    assert m.python_alias_line('win32', shim, exe, probe) == ''
    assert m.python_alias_line('win32', lambda n: None, exe, probe) == ''
    probe.touch()
    line = m.python_alias_line('win32', shim, exe, probe)
    assert str(probe) in line and line.startswith('Python: python3 here is likely the Microsoft Store alias')
    assert m.python_alias_line('linux', shim, exe, probe) == ''
PY
then pass=$((pass + 1)); echo "PASS  python3 Store alias detection uses platform, resolved path and probe"
else fail=$((fail + 1)); echo "FAIL  python3 Store alias detection uses platform, resolved path and probe"; fi
# pp_spec splits only the prompt line: a stderr line with an unbalanced ' and " cannot break it
printf 'stub spec: quotes survive\n' > "$TMP/pp-stub-spec.md"
cat > "$TMP/pp-stub.py" <<'PPSTUB'
import shlex, sys
print("factory-pipeline: the implementer's model said \"hi", file=sys.stderr, flush=True)
print("orca orchestration worker-start --agent claude --prompt "
      + shlex.quote("Read your task spec at " + sys.argv[2] + " and follow it."), flush=True)
PPSTUB
P_SAVED="$P"; P="$TMP/pp-stub.py"
expect_spec "pp_spec: a stderr line with quote characters does not break the spec read" "^stub spec: quotes survive$" pp-stub-quote "$TMP/pp-stub-spec.md"
P="$P_SAVED"
expect "Unity task QA: no subagents" 0 "^Subagents: none in this session" dispatch "$OK" --task c1 --phase qa --sha abc1234
refute "QA never offers a scout" "read-only scouts" dispatch "$OK" --task gw --phase qa --sha abc1234
# known_failing: the lead, QA and verify specs name the checks and the FAIL_AT_BASE rule; a plan without it adds nothing
KFP=$(plan kf-spec "{$(sed 's/"id":"demo"/"id":"demokf"/' <<<"$HEAD"),\"known_failing\":[{\"check\":\"tests/foo.test.sh\",\"reason\":\"fails on base\"}],\"tasks\":[{\"id\":\"gw\",\"repo\":\"server\",\"objective\":\"o\",\"paths\":[\"backend/gateway/\"],\"acceptance\":[\"a\"]}]}")
for ph in "--phase lead" "--phase qa --sha abc1234" "--phase verify --sha abc1234"; do
  expect_spec "known_failing: the $ph spec lists the checks" "^Known failing at base \(plan known_failing\):$" dispatch "$KFP" --task gw $ph --runner orca
  expect_spec "known_failing: the $ph spec names the check and reason" "^- tests/foo\.test\.sh: fails on base$" dispatch "$KFP" --task gw $ph --runner orca
  expect_spec "known_failing: the $ph spec carries FAIL_AT_BASE" "FAIL_AT_BASE" dispatch "$KFP" --task gw $ph --runner orca
  refute_spec "no known_failing: the $ph spec has no known-failing text" "Known failing at base|FAIL_AT_BASE" dispatch "$OK" --task gw $ph --runner orca
done
# known_failing_text runs once per prompt: known_failing_block computes it once, and no call site repeats it
cat > "$TMP/kf-once.py" <<'KFONCE'
import importlib.util, sys
root = sys.argv[1]
spec = importlib.util.spec_from_file_location('kf_once', root + '/scripts/factory-pipeline.py')
m = importlib.util.module_from_spec(spec); spec.loader.exec_module(m)
calls, real = [], m.known_failing_text
m.known_failing_text = lambda plan: calls.append(1) or real(plan)
block = m.known_failing_block({'known_failing': [{'check': 'tests/foo.test.sh', 'reason': 'fails on base'}]})
assert len(calls) == 1 and block.startswith('\nKnown failing at base (plan known_failing):\n'), (calls, block)
assert m.known_failing_block({}) == ''
src = open(root + '/scripts/factory-pipeline.py', encoding='utf-8').read()
assert 'known_failing_text(plan) if known_failing_text(plan)' not in src
KFONCE
if python3 -B "$TMP/kf-once.py" "$ROOT"
then pass=$((pass + 1)); echo "PASS  known_failing: the known-failing text is computed once per prompt"
else fail=$((fail + 1)); echo "FAIL  known_failing: the known-failing text is computed more than once per prompt"; fi
# the QA cleanup names a guarded variable: an empty one can never expand to an unscoped path (QA and verify specs)
for ph in "--phase qa --sha abc1234" "--phase verify --sha abc1234"; do
  expect_spec "QA cleanup: the $ph spec guards its variable" 'rm -f -- "\$\{S:\?\}"/\*\.log' dispatch "$KFP" --task gw $ph --runner orca
  refute_spec "QA cleanup: the $ph spec never removes by an unguarded variable" 'rm -f (-- )?"?\$[A-Za-z_]' dispatch "$KFP" --task gw $ph --runner orca
done
# worker-start joins the task lead's Run: --orca-run, else the task's recorded orca_run; no Run known: no --run
ORP=$(plan orca-run-spec "{$(sed 's/"id":"demo"/"id":"demorun"/' <<<"$HEAD"),\"tasks\":[{\"id\":\"gw\",\"repo\":\"server\",\"objective\":\"o\",\"paths\":[\"backend/gateway/\"],\"acceptance\":[\"a\"],\"orca_run\":\"run:run_T\"}]}")
expect "worker-start carries the task's recorded orca_run" 0 "^orca orchestration worker-start .* --run run_T --json$" dispatch "$ORP" --task gw --phase qa --sha abc1234 --runner orca
expect "worker-start: --orca-run wins over the recorded orca_run" 0 "^orca orchestration worker-start .* --run run_X --json$" dispatch "$ORP" --task gw --phase qa --sha abc1234 --runner orca --orca-run run_X
expect "worker-start: --orca-run names the Run when the plan records none" 0 "^orca orchestration worker-start .* --run run_X --json$" dispatch "$KFP" --task gw --phase qa --sha abc1234 --runner orca --orca-run run:run_X
refute "worker-start: no Run known, no --run" "^orca orchestration worker-start .* --run " dispatch "$KFP" --task gw --phase qa --sha abc1234 --runner orca
# base health hint: print only, for a repo with a GitHub remote
refute "base health hint: none without a remote" "base health" dispatch "$OK" --task gw --phase lead --runner orca
refute_spec "base health: no line in the lead spec without a remote" "Base health:" dispatch "$OK" --task gw --phase lead --runner orca
git -C "$S" remote add origin https://github.com/x/y.git
expect "base health hint: a GitHub remote prints the gh command" 0 'base health: run `gh run list --branch [^ ]+ --limit 1`' dispatch "$OK" --task gw --phase lead --runner orca
expect_spec "base health: the lead spec carries the hint for the task lead" '^Base health: run `gh run list --branch [^ ]+ --limit 1` before starting \(print only; a red base is known_failing, not this task.s failure\)\.$' dispatch "$OK" --task gw --phase lead --runner orca
git -C "$S" remote set-url origin https://example.com/x/y.git
refute "base health hint: none for a non-GitHub remote" "base health" dispatch "$OK" --task gw --phase lead --runner orca
refute_spec "base health: no line in the lead spec for a non-GitHub remote" "Base health:" dispatch "$OK" --task gw --phase lead --runner orca
git -C "$S" remote remove origin
python3 -c 'import json,sys; r=json.load(open(sys.argv[1],encoding="utf-8")); r["pipeline"].pop("subagents",None); json.dump(r,open(sys.argv[2],"w",encoding="utf-8"))' "$ROOT/registry.json" "$TMP/reg-nosub.json"
for ph in "--task gw --phase lead" "--task gw --phase implement" "--task gw --phase review --sha abc1234" "--task gw --phase qa --sha abc1234"; do
  expect "registry without pipeline.subagents: dispatch $ph exits 1 and names the policy" 1 "subagent policy: registry pipeline.subagents is missing. Nothing was dispatched" --registry "$TMP/reg-nosub.json" dispatch "$OK" $ph --runner orca
done
expect "registry without pipeline.subagents: the planner exits 1 and names the policy" 1 "subagent policy: registry pipeline.subagents is missing" --registry "$TMP/reg-nosub.json" planner --request "add a thing"
# Every Orca launch emits one physical command line, with the exact full spec in persistent state. Include
# both new and resumed leads, narrowed subtasks, integration QA and planner requests containing newlines.
if python3 -B - "$P" "$OK" "$TMP" <<'PY'
import json, os, pathlib, shlex, subprocess, sys
p, plan, tmp = sys.argv[1:]
root = pathlib.Path(os.environ["RPG_FACTORY_STATE_DIR"])
def same(a, b):  # TEMP may be an 8.3 short path (windows CI: RUNNER~1); compare real, case-folded paths
    return os.path.normcase(os.path.realpath(a)) == os.path.normcase(os.path.realpath(b))
saved = {}
def check(args, key="demo", note=""):
    def run(runner):
        r = subprocess.run([sys.executable, "-B", p, *args, "--runner", runner], capture_output=True, text=True)
        assert r.returncode == 0, (args, r.stderr)
        return r.stdout
    command = run("orca")
    lines = command.splitlines()
    if len(lines) == 3:
        assert 'worktree add --no-track -b' in lines[0], command
        assert ' orca-wait --worktree ' in lines[1] and ' && orca worktree set ' in lines[1], command
        assert '--parent-worktree' in lines[1], command
        assert lines[2].startswith('orca agent launch '), command
    else:
        assert len(lines) == 1, repr(command)
    argv = shlex.split(lines[-1])
    assert all("\n" not in arg and "\r" not in arg for arg in argv), argv
    flag = "--prompt" if "--prompt" in argv else "--spec"
    prompt = argv[argv.index(flag) + 1]
    prefix, suffix = "Read your task spec at ", " and follow it." + note
    assert prompt.startswith(prefix) and prompt.endswith(suffix), prompt
    path = pathlib.Path(prompt[len(prefix):-len(suffix)])
    assert path.is_absolute() and same(path.parent, root / "pipeline" / key / "specs"), path
    full = path.read_text(encoding="utf-8")
    assert "\n" in full and full == run("print").split("\n", 1)[1][:-1], full  # remove only print()'s newline
    saved[str(path)] = full
    assert prompt == prefix + str(path) + suffix, prompt
    return path
for task in ("gw", "c1"):
    for phase in ("lead", "implement", "review", "qa"):
        args = ["dispatch", plan, "--task", task, "--phase", phase]
        check(args + (["--sha", "abc1234"] if phase in ("review", "qa") else []))
first = check(["dispatch", plan, "--task", "gw", "--phase", "implement", "--paths", "backend/gateway/a.go"])
second = check(["dispatch", plan, "--task", "gw", "--phase", "implement", "--paths", "backend/gateway/b.go"])
assert first != second, "subtasks must not overwrite each other's specs"
check(["dispatch", plan, "--task", "integration:client", "--phase", "qa", "--sha", "abc1234"])
fresh = pathlib.Path(tmp) / "fresh.json"
value = json.loads(pathlib.Path(plan).read_text(encoding="utf-8"))
value["topic"] += "-gw"  # the existing task worktree also serves as this fixture's integration checkout
value["tasks"] = [value["tasks"][0]]
fresh.write_text(json.dumps(value), encoding="utf-8")
check(["dispatch", str(fresh), "--task", "gw", "--phase", "lead"])  # no task branch/worktree yet
check(["dispatch", str(fresh), "--task", "integration:server", "--phase", "qa", "--sha", "abc1234"])
# the planner's one line is only the pointer (the request no longer rides on the command line); the spec keeps the
# request verbatim as its own 'Request:' line and equals the print prompt (check() asserts that), with no notes section
request = "add a thing\n  with a\tsecond requirement\n"
spec = check(["planner", "--request", request], "_planner")
text = spec.read_text(encoding="utf-8")
assert f"Request: {request}" in text and "Run lead notes:" not in text, text
# A second prompt must never alter a spec an already-launched session has yet to read.
assert all(pathlib.Path(path).read_text(encoding="utf-8") == full for path, full in saved.items())
PY
then pass=$((pass + 1)); echo "PASS  Orca phases use one-line prompts and complete, immutable persistent specs"
else fail=$((fail + 1)); echo "FAIL  Orca one-line prompts and persistent specs"; fi
case_end dispatch
fi

if has_case model-policy; then
case_start
echo "-- model policy (registry pipeline.models, lib/model_policy.py): grades, step routes, scope, override file"
MOD="--model claude-opus-5-5 --effort medium --json$"
# $OK with task gw owning a gateway directory free of contract and generated paths (backend/gateway/ holds the
# join-token source, so it grades heavy): its derived grade is light
LT=$(plan light "$(sed 's#"backend/gateway/"#"backend/gateway/internal/"#' < "$OK")")

expect "lead in the Unity project (orca agent launch): claude-opus-5-5 medium" 0 "^orca agent launch --agent claude .*$MOD" dispatch "$OK" --task c1 --phase lead --runner orca
expect "lead (print): the header names model and effort" 0 "^# agent: claude   model: claude-opus-5-5   effort: medium   worktree: " dispatch "$LT" --task gw --phase lead --runner print
expect "planner (orca): the planner step" 0 "^orca orchestration worker-start .*--worktree current .*$MOD" planner --request "add a thing" --runner orca
expect "planner (orca): the model line names agent, model, effort, step and why" 0 "^model: plan planner -> claude claude-opus-5-5 medium \(step planner: first entry\)$" planner --request "add a thing" --runner orca
expect "lead: the model line of the lead session" 0 "^model: gw lead -> claude claude-opus-5-5 medium \(step lead: first entry\)$" dispatch "$LT" --task gw --phase lead --runner print
expect "lead: the forecast of the implement route" 0 "^model: gw implement -> claude claude-sonnet-5-5 medium \(step mechanical: codex gpt-6-luna high: not preferred \(prefer claude\)\)$" dispatch "$LT" --task gw --phase lead --runner print
expect "lead: the forecast of the review route avoids the implementer's family" 0 "^model: gw review -> codex gpt-6.1-sol xhigh \(step review: claude claude-opus-5-5 high: avoided \(implementer family\)\)$" dispatch "$LT" --task gw --phase lead --runner print
expect "planner prompt: grade each task with the rubric" 0 "Grade each task light\|standard\|heavy with the rubric \(registry pipeline.models.rubric\)" planner --request "add a thing"
expect "planner prompt carries the rubric" 0 "^   - heavy: " planner --request "add a thing"
expect "planner prompt carries the planner's subagent rule" 0 "^Subagents: read-only scouts only, at most 3 in parallel, only when the plan needs facts from many files or repos.*never edits, git writes, Orca, dispatch or verdict, or nested subagents" planner --request "add a thing"
expect "planner --runner agent: the claude subagent clause" 0 "Subagents: read-only scouts only, at most 3 in parallel, only when the plan needs facts.*use Agent subagent_type rpg-factory:factory-explorer with model sonnet \(claude-sonnet-5-5\)" planner --request "add a thing" --runner agent
expect "lead spec: grade each subtask, write grade + grade_reason" 0 "Grade each subtask light\|standard\|heavy .*write .grade. \+ .grade_reason. per subtask \(none: the task's grade, light\)" dispatch "$LT" --task gw --phase lead
expect "lead spec: never a model outside the scope" 0 "Never pass --model/--effort outside the scope \(exit 2\)" dispatch "$LT" --task gw --phase lead
expect "lead spec: every session resolves through the step routes, review and QA avoid the implementer's family" 0 "Dispatch resolves every session through the step routes \(.<pipeline> routing show --plan <plan>. prints each step's entry and why\); review and QA avoid the implementer's family \(only that family up: SAME_MODEL\)" dispatch "$LT" --task gw --phase lead
expect "lead spec: fix-1, fix-2, then BLOCKED" 0 "Fix rounds: after the first FAIL implement runs step fix-1, after the second fix-2 \(heavy: the -risk steps\); after the third FAIL dispatch refuses with BLOCKED: report to the run lead" dispatch "$LT" --task gw --phase lead
expect "planner prompt: a UI task may set its step" 0 "a UI task may set .step. ui-draft or ui-review" planner --request "add a thing"
expect "lead spec carries the registry rubric" 0 "^- standard: Ordinary feature" dispatch "$LT" --task gw --phase lead
expect "lead spec names the task grade" 0 '"grade": "light"' dispatch "$LT" --task gw --phase lead
expect "validate prints the task lead's model" 0 "^Model: task lead claude claude-opus-5-5 medium \(step lead\)$" validate "$LT"
expect "validate: grade derived from tier S is light: mechanical, review avoids claude, qa" 0 "^Model: task gw grade light \(tier S of the owned paths\): implement claude claude-sonnet-5-5 medium \(step mechanical\), review codex gpt-6.1-sol xhigh \(step review\), qa codex gpt-6.1-sol high \(step qa\)$" validate "$LT"
expect "validate --json carries the models" 0 '"implement": \{' validate "$LT" --json
if python3 -c 'import json,sys; d=json.loads(sys.argv[1])["models"]; e=d["tasks"]["gw"]["review"]
assert d["lead"] == {"agent": "claude", "model": "claude-opus-5-5", "effort": "medium", "step": "lead", "why": "first entry"}, d["lead"]
assert e == {"agent": "codex", "model": "gpt-6.1-sol", "effort": "xhigh", "step": "review", "why": "claude claude-opus-5-5 high: avoided (implementer family)"}, e' "$(python3 -B "$P" validate "$LT" --json 2>/dev/null)"
then pass=$((pass + 1)); echo "PASS  validate --json: each model entry is agent, model, effort, step and why (no role)"
else fail=$((fail + 1)); echo "FAIL  validate --json: each model entry is agent, model, effort, step and why (no role)"; fi
GR=$(plan grades "{$HEAD,\"tasks\":[
 {\"id\":\"wire\",\"repo\":\"server\",\"objective\":\"o\",\"paths\":[\"backend/shared/proto/wire.proto\"],\"acceptance\":[\"a\"],\"implementer\":\"codex\"},
 {\"id\":\"two\",\"repo\":\"server\",\"objective\":\"o\",\"paths\":[\"backend/loadtest/\",\"backend/integration_test/\"],\"acceptance\":[\"a\"]},
 {\"id\":\"pg\",\"repo\":\"server\",\"objective\":\"o\",\"paths\":[\"backend/gameserver-dotnet/\"],\"acceptance\":[\"a\"],\"grade\":\"heavy\",\"grade_reason\":\"tick loop\"}]}")
expect "validate: a contract path derives heavy; codex impl-risk, claude review and qa-risk" 0 "^Model: task wire grade heavy \(tier L of the owned paths, contract or generated path\): implement codex gpt-6.1-sol xhigh \(step impl-risk\), review claude claude-opus-5-5 high \(step review\), qa claude claude-opus-5-5 high \(step qa-risk\)$" validate "$GR"
expect "lead (new worktree launch): the lead step, claude-opus-5-5 medium" 0 "^orca agent launch --agent claude .*--prompt .*$MOD" dispatch "$GR" --task two --phase lead --runner orca
expect "lead (orca agent launch, task worktree exists): claude-opus-5-5 medium" 0 "^orca agent launch --agent claude .*--prompt .*$MOD" dispatch "$LT" --task gw --phase lead --runner orca
expect "validate: two modules derive standard" 0 "^Model: task two grade standard \(tier M of the owned paths\): implement claude claude-sonnet-5-5 high \(step impl\)" validate "$GR"
expect "validate: the plan's grade wins" 0 "^Model: task pg grade heavy \(plan\): implement claude claude-opus-5-5 high \(step impl-risk\), review codex gpt-6.1-sol xhigh \(step review\), qa codex gpt-6.1-sol xhigh \(step qa-risk\)$" validate "$GR"
X=$(plan badgrade "{$HEAD,\"tasks\":[{\"id\":\"a\",\"repo\":\"server\",\"objective\":\"o\",\"paths\":[\"x/\"],\"acceptance\":[\"a\"],\"grade\":\"huge\"}]}")
expect "validate: an unknown grade is an error" 1 'ERROR task a: grade "huge" is not one of light, standard, heavy' validate "$X"
expect "dispatch refuses a plan with an unknown grade" 1 "grade .*huge.* is not one of" dispatch "$X" --task a --phase lead --runner orca
GSP=$(subplan graded gw '[
 {"id":"s1","objective":"o","paths":["backend/gateway/internal/a/"],"implementer":"claude","grade":"light","grade_reason":"rename"},
 {"id":"s2","objective":"o","paths":["backend/gateway/internal/b.go"],"implementer":"codex"},
 {"id":"s3","objective":"o","paths":["backend/gateway/internal/c/"],"implementer":"claude","grade":"heavy","grade_reason":"locking"},
 {"id":"s4","objective":"o","paths":["backend/gateway/internal/d/"],"implementer":"codex","grade":"heavy"},
 {"id":"s5","objective":"o","paths":["backend/gateway/internal/e/"],"implementer":"claude","grade":"standard"}]' light.json)
expect "subplan validate: a graded subtask prints its models" 0 "^Model: subtask s1 grade light \(subplan\): implement claude claude-sonnet-5-5 medium \(step mechanical\), review codex gpt-6.1-sol xhigh \(step review\)$" subplan validate "$GSP"
expect "subplan validate: an ungraded subtask inherits the task grade" 0 "^Model: subtask s2 grade light \(task grade: tier S of the owned paths\): implement codex gpt-6-luna high \(step mechanical\), review claude claude-opus-5-5 high \(step review\)$" subplan validate "$GSP"
expect "subplan validate: a heavy codex subtask: impl-risk, the claude reviewer" 0 "^Model: subtask s4 grade heavy \(subplan\): implement codex gpt-6.1-sol xhigh \(step impl-risk\), review claude claude-opus-5-5 high \(step review\)$" subplan validate "$GSP"
expect "subplan validate --json carries the models" 0 '"subtasks": \{' subplan validate "$GSP" --json
X=$(subplan badgrade gw '[{"id":"s1","objective":"o","paths":["backend/gateway/a/"],"implementer":"claude","grade":"huge"}]')
expect "subplan validate: an unknown subtask grade is an error" 1 "ERROR subtask s1: grade huge is not one of light, standard, heavy" subplan validate "$X"
X=$(subplan intgrade gw '[{"id":"s1","objective":"o","paths":["backend/gateway/a/"],"implementer":"claude","grade":3}]')
expect "subplan validate: a non-string grade is an error" 1 "ERROR subtask s1: .grade. must be a string" subplan validate "$X"
X=$(plan badparent "{$HEAD,\"tasks\":[{\"id\":\"a\",\"repo\":\"server\",\"objective\":\"o\",\"paths\":[\"x/\"],\"acceptance\":[\"a\"],\"grade\":\"huge\"}]}")
BP=$(subplan badparent a '[{"id":"s1","objective":"o","paths":["x/a.go"],"implementer":"claude"}]')
expect "subplan validate: an unknown parent task grade is an error, never replaced by the default" 1 'ERROR task a: grade "huge" is not one of light, standard, heavy' subplan validate "$BP" --plan "$X"
refute "subplan validate: an unknown parent task grade is not OK" "^OK$" subplan validate "$BP" --plan "$X"
refute "subplan validate: an unknown parent task grade prints no inherited model" "^Model: subtask" subplan validate "$BP" --plan "$X"
for bad in 42 '"s1"' true; do
  X=$(subplan rawtype gw "$bad")
  expect "subplan validate: subtasks $bad is INVALID, not a traceback" 1 "ERROR .subtasks. must be a non-empty list of objects" subplan validate "$X"
  refute "subplan validate: subtasks $bad raises no traceback" "Traceback|TypeError" subplan validate "$X"
done
X=$(subplan rawimpl gw '[{"id":"s1","objective":"o","paths":["backend/gateway/a/"],"implementer":["claude"],"reviewer":{"a":1}}]')
expect "subplan validate: a non-string implementer and reviewer are errors, not a traceback" 1 "ERROR subtask s1: .implementer. must be a string" subplan validate "$X"
refute "subplan validate: a non-string implementer raises no traceback" "Traceback|TypeError" subplan validate "$X"
expect "implement of a light subtask: step mechanical, claude-sonnet-5-5 medium" 0 "^orca orchestration worker-start .*--agent claude .*--model claude-sonnet-5-5 --effort medium --json$" dispatch "$LT" --task gw --phase implement --subplan "$GSP" --subtask s1 --runner orca
expect "implement of a heavy subtask: claude-opus-5-5 high" 0 "^orca orchestration worker-start .*--model claude-opus-5-5 --effort high --json$" dispatch "$LT" --task gw --phase implement --subplan "$GSP" --subtask s3 --runner orca
expect "implement of an ungraded codex subtask of a light task: gpt-6-luna high" 0 "^orca orchestration worker-start .*--agent codex .*--model gpt-6-luna --effort high --json$" dispatch "$LT" --task gw --phase implement --subplan "$GSP" --subtask s2 --runner orca
expect "implement of the task (no subplan): the task grade" 0 "^orca orchestration worker-start .*--model claude-sonnet-5-5 --effort medium --json$" dispatch "$LT" --task gw --phase implement --runner orca
expect "implement --grade heavy overrides the grade" 0 "^orca orchestration worker-start .*--model claude-opus-5-5 --effort high --json$" dispatch "$LT" --task gw --phase implement --grade heavy --runner orca
expect "codex review: gpt-6.1-sol xhigh" 0 "^orca orchestration worker-start .*--agent codex .*--model gpt-6.1-sol --effort xhigh --json$" dispatch "$LT" --task gw --phase review --sha abc1234 --runner orca
expect "claude review of a light codex subtask: the review step" 0 "^orca orchestration worker-start .*--agent claude .*--model claude-opus-5-5 --effort high --json$" dispatch "$LT" --task gw --phase review --sha abc1234 --subplan "$GSP" --subtask s2 --runner orca
expect "claude review of a heavy subtask: the review step" 0 "^orca orchestration worker-start .*--agent claude .*--model claude-opus-5-5 --effort high --json$" dispatch "$LT" --task gw --phase review --sha abc1234 --subplan "$GSP" --subtask s4 --runner orca
expect "codex qa: gpt-6.1-sol high" 0 "^orca orchestration worker-start .*--agent codex .*--model gpt-6.1-sol --effort high --json$" dispatch "$LT" --task gw --phase qa --sha abc1234 --runner orca
expect "claude qa: claude-sonnet-5-5 high" 0 "^orca orchestration worker-start .*--agent claude .*--model claude-sonnet-5-5 --effort high --json$" dispatch "$OK" --task c2 --phase qa --sha abc1234 --runner orca
expect "--model inside the scope overrides the route's model" 0 "--model claude-sonnet-5-5 --effort medium --json$" dispatch "$LT" --task gw --phase lead --runner orca --model claude-sonnet-5-5
expect "--model inside the scope: the model line says so" 0 "^model: gw lead -> claude claude-sonnet-5-5 medium \(step lead: first entry; explicit --model/--effort\)$" dispatch "$LT" --task gw --phase lead --runner orca --model claude-sonnet-5-5
expect "--model outside the scope: usage error" 2 "claude claude-haiku-4-5 / medium is outside the model scope .*Nothing was dispatched" dispatch "$LT" --task gw --phase lead --runner orca --model claude-haiku-4-5
refute "--model outside the scope prints no command" "^orca |^# agent:" dispatch "$LT" --task gw --phase implement --runner orca --model claude-haiku-4-5
expect "--effort outside the scope: usage error" 2 "claude-sonnet-5-5 / low is outside the model scope" dispatch "$LT" --task gw --phase implement --runner orca --effort low
expect "--model of another agent's scope: usage error" 2 "codex claude-opus-5-5 / xhigh is outside the model scope" dispatch "$LT" --task gw --phase review --sha abc1234 --runner orca --model claude-opus-5-5
expect "planner --model outside the scope: usage error" 2 "outside the model scope" planner --request "add a thing" --runner orca --model claude-haiku-4-5
expect "--grade takes light, standard or heavy only" 2 "invalid choice" dispatch "$LT" --task gw --phase implement --grade huge
# a non-canonical spelling of a path grades like the canonical one (dot and empty segments are dropped)
for spell in "./backend/shared/proto/wire.proto" "backend//shared/proto/wire.proto" "backend/./shared//proto/wire.proto" 'backend\shared\proto\wire.proto'; do
  esc=${spell//\\/\\\\}
  X=$(plan spell "{$HEAD,\"tasks\":[{\"id\":\"wire\",\"repo\":\"server\",\"objective\":\"o\",\"paths\":[\"$esc\"],\"acceptance\":[\"a\"]}]}")
  expect "validate: path spelling $spell grades heavy like the canonical wire.proto" 0 "^Model: task wire grade heavy \(tier L of the owned paths, contract or generated path\)" validate "$X"
done
# every valid spelling of one owned path grades alike in validate (plan_models, all tasks) and dispatch (one task):
# case (where the file system folds it: ICASE forced so the table bites on Linux too; routing still gets the
# registry's spelling), slashes, dot and empty segments, trailing slash, a directory with or without its slash (on
# disk or not), and the repo root
mkdir -p "$C/Assets/UI Toolkit/Screens.v2"; : > "$C/Assets/UI Toolkit/LICENSE"
if python3 - "$ROOT" "$C" <<'PY'
import importlib.util, json, os, sys
spec = importlib.util.spec_from_file_location("fp", sys.argv[1] + "/scripts/factory-pipeline.py")
m = importlib.util.module_from_spec(spec); spec.loader.exec_module(m)
reg = json.load(open(sys.argv[1] + "/registry.json", encoding="utf-8"))
policy = m.model_policy.load(reg)
# the two rows below grade by what is on disk (file vs directory guess): their case-folded spellings only exist
# where the fixture file system folds case; on a case-sensitive one the folded path is not found and is guessed
# as a directory, which production never does because ICASE is only true on a folding file system
FOLDS = os.path.exists(os.path.join(sys.argv[2], "assets/ui toolkit/license"))
# (grade, repo, spellings of one path, spellings that differ only in case)
TABLE = [
    ("heavy", "server", ["backend/shared/proto/wire.proto", "./backend//shared/proto/wire.proto", "backend\\shared\\proto\\wire.proto"],
     ["BACKEND/SHARED/PROTO/WIRE.PROTO", "Backend/Shared/Proto/Wire.proto"]),
    ("heavy", "server", ["backend/shared/proto/", "backend/shared/proto", "backend/./shared/proto//"], ["BACKEND/SHARED/PROTO"]),
    ("heavy", "netcode", ["Runtime/Protocol/Generated/Wire.cs"], ["runtime/protocol/generated/wire.cs"]),
    ("heavy", "client", ["Assets/Scripts/UI/Hud/Generated/Hud.uxml.g.cs"], ["assets/scripts/ui/hud/generated/HUD.UXML.G.CS"]),
    ("heavy", "uitoolkit", ["Editor/Codegen/Generated/", "Editor/Codegen/Generated", "./Editor/Codegen/Generated"],
     ["editor/codegen/generated"]),
    ("heavy", "uitoolkit", ["Tests/Runtime/Generated/Screen.uxml.g.cs"], ["TESTS/RUNTIME/GENERATED/SCREEN.UXML.G.CS"]),
    ("heavy", "client", ["Assets/UI Toolkit/Screens.v2/", "Assets/UI Toolkit/Screens.v2"],
     ["assets/ui toolkit/screens.v2"] if FOLDS else []),  # a dotted directory on disk
    ("light", "client", ["Assets/UI Toolkit/LICENSE"], ["assets/ui toolkit/license"] if FOLDS else []),  # a file on disk, no extension
    ("light", "uitoolkit", ["Editor/Foo.cs", "./Editor//Foo.cs"], ["EDITOR/FOO.CS"]),
    ("light", "server", ["backend/gateway/internal/", "backend/gateway/internal"], ["Backend/Gateway/Internal/"]),
    ("heavy", "server", [".", "./", ".//"], []),  # the repo root owns every contract and generated path
    ("heavy", "uitoolkit", [".", "./"], []),
]
bad = []
for icase in (False, True):
    m.ICASE = icase
    tasks = []
    for n, (want, repo, plain, cased) in enumerate(TABLE):
        for k, p in enumerate(plain + (cased if icase else [])):
            tasks.append(({"id": f"t{n}-{k}", "repo": repo, "objective": "o", "paths": [p], "acceptance": ["a"]}, want))
    plan = {"schema": "rpg-factory.pipeline-plan/1", "id": "spell", "title": "t", "topic": "feat/core/spell", "deliver": "pr",
            "tasks": [t for t, _ in tasks], "_path": sys.argv[1] + "/x.json"}
    models = m.plan_models(plan, reg, [])["tasks"]
    for t, want in tasks:
        alone = m.task_grades(plan, reg, policy, [t])[t["id"]]["grade"]
        if not (models[t["id"]]["grade"] == alone == want):
            bad.append((icase, t["repo"], t["paths"][0], want, models[t["id"]]["grade"], alone))
assert not bad, bad
# routing (case-sensitive resolve.jq) sees the registry's spelling, never the folded one
m.ICASE = True
assert m.grade_paths(reg, "server", ["BACKEND/SHARED/PROTO/WIRE.PROTO", "Backend/Gateway/New/x.go"], None) ==     ["backend/shared/proto/wire.proto", "backend/gateway/New/x.go"]
PY
then pass=$((pass + 1)); echo "PASS  every spelling of an owned path grades alike in validate and dispatch (case forced, slashes, dots, dirs, root)"
else fail=$((fail + 1)); echo "FAIL  every spelling of an owned path grades alike in validate and dispatch"; fi
rm -rf "$C/Assets/UI Toolkit"  # the fixture paths must not count as changes outside the owned paths later
# the model preview skips tasks validation already rejects: validate --json keeps returning structured errors
for paths in '[{"path":"x"}]' '["x",42]' '["../x"]' '[""]'; do
  X=$(plan badpaths "{$HEAD,\"tasks\":[{\"id\":\"a\",\"repo\":\"server\",\"objective\":\"o\",\"paths\":$paths,\"acceptance\":[\"a\"]}]}")
  out=$(python3 -B "$P" validate "$X" --json 2>&1); rc=$?
  if [ "$rc" = 1 ] && python3 -c 'import json,sys; d=json.loads(sys.argv[1]); assert d["errors"]' "$out" 2>/dev/null; then
    pass=$((pass + 1)); echo "PASS  validate --json with paths $paths: structured errors, no crash"
  else fail=$((fail + 1)); echo "FAIL  validate --json with paths $paths (rc=$rc)"; sed 's/^/      /' <<<"$out" | tail -5; fi
done
# an owned directory grades against the contract and generated paths it contains, not only what contains it
X=$(plan dirs "{$HEAD,\"tasks\":[
 {\"id\":\"proto\",\"repo\":\"server\",\"objective\":\"o\",\"paths\":[\"backend/shared/proto/\"],\"acceptance\":[\"a\"]},
 {\"id\":\"protonoslash\",\"repo\":\"server\",\"objective\":\"o\",\"paths\":[\"backend/shared/proto\"],\"acceptance\":[\"a\"],\"deps\":[\"proto\"]},
 {\"id\":\"protocol\",\"repo\":\"netcode\",\"objective\":\"o\",\"paths\":[\"Runtime/Protocol/\"],\"acceptance\":[\"a\"]},
 {\"id\":\"uiroot\",\"repo\":\"client\",\"objective\":\"o\",\"paths\":[\"Assets/UI Toolkit/\"],\"acceptance\":[\"a\"]},
 {\"id\":\"uss\",\"repo\":\"client\",\"objective\":\"o\",\"paths\":[\"Assets/UI Toolkit/Themes/a.uss\"],\"acceptance\":[\"a\"],\"deps\":[\"uiroot\"]},
 {\"id\":\"gwdir\",\"repo\":\"server\",\"objective\":\"o\",\"paths\":[\"backend/gateway/x/\"],\"acceptance\":[\"a\"]}]}")
for t in proto protonoslash protocol uiroot; do
  expect "validate: owned directory of task $t contains a contract or generated path: heavy" 0 "^Model: task $t grade heavy \(tier L of the owned paths, contract or generated path\)" validate "$X"
done
expect "validate: a file beside a generated glob is not heavy" 0 "^Model: task uss grade light \(tier S of the owned paths\)" validate "$X"
expect "validate: a directory holding no contract or generated path stays light" 0 "^Model: task gwdir grade light \(tier S of the owned paths\)" validate "$X"
expect_spec "dispatch: the owned directory backend/shared/proto/ grades heavy, as validate does" '"grade": "heavy"' dispatch "$X" --task proto --phase lead --runner orca
# each task grades alone: a handoff source in one task must not make another task's copy path heavy, and validate
# (all tasks) and dispatch (one task) agree
X=$(plan handoff "{$HEAD,\"tasks\":[
 {\"id\":\"feature\",\"repo\":\"authoring\",\"objective\":\"o\",\"paths\":[\"design/features/example.md\"],\"acceptance\":[\"a\"]},
 {\"id\":\"brief\",\"repo\":\"authoring\",\"objective\":\"o\",\"paths\":[\"art2d/briefs/example.md\"],\"acceptance\":[\"a\"]}]}")
expect "validate: a handoff source task is heavy" 0 "^Model: task feature grade heavy \(tier L of the owned paths, contract or generated path\)" validate "$X"
expect "validate: the copy-side task beside it stays light" 0 "^Model: task brief grade light \(tier XS of the owned paths\): implement claude claude-sonnet-5-5 medium \(step mechanical\)" validate "$X"
expect_spec "dispatch of the copy-side task: light, as validate says" '"grade": "light"' dispatch "$X" --task brief --phase lead --runner orca
expect_spec "dispatch of the handoff source task: heavy, as validate says" '"grade": "heavy"' dispatch "$X" --task feature --phase lead --runner orca
# parity: validate's batch and a one-task call (dispatch, subplan) give every task the same grade
if python3 - "$ROOT" "$X" "$TMP/dirs.json" <<'PY'
import importlib.util, json, sys
spec = importlib.util.spec_from_file_location("fp", sys.argv[1] + "/scripts/factory-pipeline.py")
m = importlib.util.module_from_spec(spec); spec.loader.exec_module(m)
reg = json.load(open(sys.argv[1] + "/registry.json", encoding="utf-8"))
policy = m.model_policy.load(reg)
for path in sys.argv[2:]:
    plan = json.load(open(path, encoding="utf-8"))
    batch = m.task_grades(plan, reg, policy, plan["tasks"])
    for t in plan["tasks"]:
        assert m.task_grades(plan, reg, policy, [t]) == {t["id"]: batch[t["id"]]}, (path, t["id"])
    models = m.plan_models(plan, reg, [])
    assert all(models["tasks"][t["id"]]["grade"] == batch[t["id"]]["grade"] for t in plan["tasks"]), path
PY
then pass=$((pass + 1)); echo "PASS  every task grades the same in validate's batch and alone (dispatch)"
else fail=$((fail + 1)); echo "FAIL  every task grades the same in validate's batch and alone (dispatch)"; fi
# the Agent tool takes the model alias only: a model without a valid alias is a usage error, never a silent default
jq 'del(.pipeline.models.agent_tool_alias["claude-sonnet-5-5"])' "$ROOT/registry.json" > "$TMP/reg-noalias.json"
jq '.pipeline.models.agent_tool_alias["claude-sonnet-5-5"] = ""' "$ROOT/registry.json" > "$TMP/reg-emptyalias.json"
out=$(python3 -B "$P" --registry "$TMP/reg-noalias.json" dispatch "$LT" --task gw --phase implement --runner agent 2>&1); rc=$?
if [ "$rc" = 2 ] && grep -q "claude-sonnet-5-5 has no Agent-tool model alias" <<<"$out" && ! grep -q '"subagent_type"' <<<"$out"
then pass=$((pass + 1)); echo "PASS  --runner agent with a model without an alias: usage error, no Agent call"
else fail=$((fail + 1)); echo "FAIL  --runner agent without an alias (rc=$rc)"; sed 's/^/      /' <<<"$out" | head -10; fi
out=$(python3 -B "$P" --registry "$TMP/reg-emptyalias.json" dispatch "$LT" --task gw --phase implement --runner agent 2>&1); rc=$?
if [ "$rc" = 1 ] && grep -q "agent_tool_alias claude-sonnet-5-5: must be a non-empty string" <<<"$out" && ! grep -q '"subagent_type"' <<<"$out"
then pass=$((pass + 1)); echo "PASS  --runner agent with an empty alias: policy error, no Agent call"
else fail=$((fail + 1)); echo "FAIL  --runner agent with an empty alias (rc=$rc)"; sed 's/^/      /' <<<"$out" | head -10; fi
out=$(python3 -B "$P" --registry "$TMP/reg-emptyalias.json" validate "$LT" 2>&1); rc=$?
if [ "$rc" = 1 ] && grep -q "agent_tool_alias claude-sonnet-5-5: must be a non-empty string" <<<"$out"
then pass=$((pass + 1)); echo "PASS  validate: an empty Agent-tool alias is a policy error"
else fail=$((fail + 1)); echo "FAIL  validate with an empty alias (rc=$rc)"; sed 's/^/      /' <<<"$out" | head -10; fi
expect "--runner orca still works for a model without an alias" 0 "^orca orchestration worker-start" --registry "$TMP/reg-noalias.json" dispatch "$LT" --task gw --phase implement --runner orca
# the Agent-tool fallback: the model alias, never an effort; a stderr note and one prompt line say so
out=$(python3 -B "$P" dispatch "$LT" --task gw --phase implement --runner agent 2>/dev/null)
if jq -e '.model == "sonnet" and (.prompt | test("\nModel: claude-sonnet-5-5 \\(step mechanical\\), planned effort medium\\. The Claude Code Agent tool takes the model alias sonnet but cannot set an effort")) and has("effort") == false' <<<"$out" >/dev/null
then pass=$((pass + 1)); echo "PASS  --runner agent: JSON carries the model alias and a prompt line on effort"
else fail=$((fail + 1)); echo "FAIL  --runner agent model alias"; sed 's/^/      /' <<<"$out" | head -10; fi
expect "--runner agent: a stderr note that effort cannot be set" 0 "--runner agent: model sonnet \(claude-sonnet-5-5\); effort medium cannot be set through the Agent tool" dispatch "$LT" --task gw --phase implement --runner agent
out=$(python3 -B "$P" dispatch "$LT" --task gw --phase review --sha abc1234 --runner agent 2>/dev/null)
if jq -e '.model == "opus"' <<<"$out" >/dev/null; then pass=$((pass + 1)); echo "PASS  --runner agent: a codex review re-resolves the review step over claude (opus)"
else fail=$((fail + 1)); echo "FAIL  --runner agent codex review model"; sed 's/^/      /' <<<"$out" | head -10; fi
expect "--runner agent: the model line says the Agent tool runs claude only" 0 "^model: gw review -> claude claude-opus-5-5 high \(step review: .*; --runner agent runs claude only\)$" dispatch "$LT" --task gw --phase review --sha abc1234 --runner agent
# a personal override file narrows the scope and replaces step routes (routes: step -> {use?, chain}); it is re-checked,
# never widens the scope. Here every claude chain entry of every step runs claude-sonnet-5-5 high.
jq '{scope: {claude: {"claude-sonnet-5-5": ["high"]}}, routes: (.pipeline.models.routes | map_values({chain: [.chain[] | if .agent == "claude" then {agent: "claude", model: "claude-sonnet-5-5", effort: "high"} else . end]}))}' "$ROOT/registry.json" > "$TMP/mp-narrow.json"
RPG_FACTORY_MODEL_POLICY="$TMP/mp-narrow.json" expect "override file: a narrowed scope and its routes apply" 0 "--model claude-sonnet-5-5 --effort high --json$" dispatch "$LT" --task gw --phase lead --runner orca
RPG_FACTORY_MODEL_POLICY="$TMP/mp-narrow.json" expect "override file: the lead's model line names the replaced route" 0 "^model: gw lead -> claude claude-sonnet-5-5 high \(step lead: first entry\)$" dispatch "$LT" --task gw --phase lead --runner orca
RPG_FACTORY_MODEL_POLICY="$TMP/mp-narrow.json" expect "override file: --model outside the narrowed scope exits 2" 2 "claude-opus-5-5 / high is outside the model scope .*claude: claude-sonnet-5-5: high\)" dispatch "$LT" --task gw --phase implement --runner orca --model claude-opus-5-5
RPG_FACTORY_MODEL_POLICY="$TMP/mp-narrow.json" expect "override file: validate prints the narrowed models" 0 "^Model: task lead claude claude-sonnet-5-5 high \(step lead\)$" validate "$LT"
printf '{"scope":{"claude":{"claude-sonnet-5-5":["high"]}}}\n' > "$TMP/mp-bad.json"
RPG_FACTORY_MODEL_POLICY="$TMP/mp-bad.json" expect "override file: a route entry left outside the narrowed scope is an error" 1 "routes lead/chain\[0\]: claude claude-opus-5-5 / medium is outside the scope" dispatch "$LT" --task gw --phase lead --runner orca
RPG_FACTORY_MODEL_POLICY="$TMP/mp-bad.json" refute "override file: a broken policy dispatches nothing" "^orca " dispatch "$LT" --task gw --phase lead --runner orca
RPG_FACTORY_MODEL_POLICY="$TMP/mp-bad.json" expect "override file: validate is INVALID with a route entry outside the scope" 1 "^ERROR model policy .*routes lead/chain\[0\]" validate "$LT"
RPG_FACTORY_MODEL_POLICY="$TMP/mp-bad.json" expect "override file: subplan validate is INVALID too" 1 "^ERROR model policy" subplan validate "$GSP"
printf '{"profiles":{"claude":{"lead":{"model":"claude-sonnet-5-5","effort":"high"}}}}\n' > "$TMP/mp-profiles.json"
RPG_FACTORY_MODEL_POLICY="$TMP/mp-profiles.json" expect "override file: the old profiles key is refused (routes replaced it)" 1 "profiles was replaced by routes" dispatch "$LT" --task gw --phase lead --runner orca
printf '{"scope":{"claude":{"claude-haiku-4-5":["high"]}}}\n' > "$TMP/mp-wide.json"
RPG_FACTORY_MODEL_POLICY="$TMP/mp-wide.json" expect "override file: widening the scope is an error" 1 "claude/claude-haiku-4-5 is outside the registry scope" dispatch "$LT" --task gw --phase lead --runner orca
STATE_MP=$(python3 -c 'import sys; sys.path.insert(0, sys.argv[1] + "/scripts/lib"); import model_policy; print(model_policy.override_path())' "$ROOT")
mkdir -p "$(dirname "$STATE_MP")"; cp "$TMP/mp-narrow.json" "$STATE_MP"
expect "override file in the persistent state dir applies without the variable" 0 "--model claude-sonnet-5-5 --effort high --json$" dispatch "$LT" --task gw --phase lead --runner orca
rm -f "$STATE_MP"
# routing check: the registry routes plus the personal routing file and override, or with --file one dev-flow routing
# file over the registry alone; OK exits 0, else one `routing: ERROR <problem>` line per problem and exit 1
SAMPLE="$ROOT/tests/fixtures/model-policy/routing-sample.json"
expect "routing check: the registry routes are OK" 0 "^routing: OK \(registry\)$" routing check
expect "routing check --file: the dev-flow sample is OK" 0 "^routing: OK \(registry plus routing file .*routing-sample\.json\)$" routing check --file "$SAMPLE"
printf '{"backend":"cli","steps":{"impl":{"chain":[{"agent":"claude","model":"claude-haiku-4-5","effort":"high"}]},"review":{"chain":[]}}}\n' > "$TMP/rt-bad.json"
pp routing check --file "$TMP/rt-bad.json"
if [ "$RC" = 1 ] && [ "$(grep -c '^routing: ERROR ' <<<"$OUT")" = 2 ] && ! has_ere "$OUT" '^routing: OK' \
   && has_ere "$OUT" '^routing: ERROR routes impl/chain\[0\]: claude claude-haiku-4-5 / high is outside the scope$' \
   && has_ere "$OUT" '^routing: ERROR routes review: chain must name at least one entry$'; then
  pass=$((pass + 1)); echo "PASS  routing check --file: a bad dev-flow file exits 1 naming each problem on its own line"
else fail=$((fail + 1)); echo "FAIL  routing check --file: a bad dev-flow file (rc=$RC)"; sed 's/^/      /' <<<"$OUT" | head -10; fi
printf '{"backend":"cli","bogus":1}\n' > "$TMP/rt-unknown.json"
expect "routing check --file: an unknown key is a problem" 1 "^routing: ERROR routing file .*rt-unknown\.json: unknown key bogus" routing check --file "$TMP/rt-unknown.json"
expect "routing check --file: a missing file is a problem" 1 "^routing: ERROR routing file .*rt-missing\.json: file not found$" routing check --file "$TMP/rt-missing.json"
RPG_FACTORY_ROUTING="$TMP/rt-bad.json" expect "routing check: the personal routing file is checked over the registry" 1 "^routing: ERROR routes review: chain must name at least one entry$" routing check
RPG_FACTORY_ROUTING="$TMP/rt-bad.json" expect "a broken personal routing file makes validate INVALID" 1 "^ERROR model policy \(registry plus routing file .*rt-bad\.json\): routes impl/chain\[0\]" validate "$LT"
RPG_FACTORY_MODEL_POLICY="$TMP/mp-bad.json" expect "routing check: the override file is checked too, one line per problem" 1 "^routing: ERROR routes lead/chain\[0\]: claude claude-opus-5-5 / medium is outside the scope$" routing check
RPG_FACTORY_MODEL_POLICY="$TMP/mp-narrow.json" expect "routing check names the override it read" 0 "^routing: OK \(registry plus override .*mp-narrow\.json\)$" routing check
expect "routing check takes no --plan" 2 "--plan goes with .routing show." routing check --plan "$LT"
# routing show: the source, each agent's availability, then per step the resolved entry and why (the skipped entries)
STEPS_N=$(jq '.pipeline.models.routes | length' "$ROOT/registry.json")
pp routing show
if [ "$RC" = 0 ] && has_ere "$OUT" '^routing: registry$' && has_ere "$OUT" '^agent claude: available ' && has_ere "$OUT" '^agent codex: available ' \
   && has_ere "$OUT" '^impl: codex gpt-6.1-sol medium \(first entry\)$' && has_ere "$OUT" '^review: claude claude-opus-5-5 high \(first entry\)$' \
   && [ "$(grep -cE '^[a-z0-9-]+: (claude|codex) ' <<<"$OUT")" = "$STEPS_N" ] && ! has_ere "$OUT" 'UNRESOLVED'; then
  pass=$((pass + 1)); echo "PASS  routing show: both agents up, every step resolves to its first entry"
else fail=$((fail + 1)); echo "FAIL  routing show with both agents (rc=$RC)"; sed 's/^/      /' <<<"$OUT" | head -20; fi
RPG_FACTORY_AGENTS=claude expect "routing show with codex down: codex unavailable" 0 "^agent codex: unavailable \(RPG_FACTORY_AGENTS override\)$" routing show
RPG_FACTORY_AGENTS=claude expect "routing show with codex down: a step names its skipped codex entry" 0 "^impl: claude claude-sonnet-5-5 high \(codex gpt-6.1-sol medium: codex unavailable\)$" routing show
expect "routing show --file: the dev-flow file is the source" 0 "^routing: registry plus routing file .*routing-sample\.json$" routing show --file "$SAMPLE"
expect "routing show --file: a policy that does not load exits 1" 1 "^routing: ERROR routes review: chain must name at least one entry$" routing show --file "$TMP/rt-bad.json"
RTP=$(plan routing-show "$(sed 's/"id":"demo"/"id":"demo-routing"/' < "$LT")")
python3 -B "$P" agents "$RTP" --down codex --reason "401 revoked" >/dev/null
expect "routing show --plan: the plan's availability marks" 0 "^agent codex: unavailable \(MODEL_UNAVAILABLE: 401 revoked\)$" routing show --plan "$RTP"
expect "routing show --plan: a step resolves without the marked agent" 0 "^qa: claude claude-sonnet-5-5 high \(codex gpt-6.1-sol high: codex unavailable\)$" routing show --plan "$RTP"
python3 -B "$P" agents "$RTP" --up codex >/dev/null
expect "routing show --plan: codex back" 0 "^qa: codex gpt-6.1-sol high \(first entry\)$" routing show --plan "$RTP"
# --agent ID restricts the step's chain to that agent; a step with no in-scope entry for it needs both --model and
# --effort (else exit 2); --model/--effort replace the resolved entry's and stay inside the scope (else exit 2)
expect "--agent of the implementer's family: said in the model line" 0 "^model: gw review -> claude claude-opus-5-5 high \(step review: explicit --agent claude; the implementer's family \(SAME_MODEL\)\)$" dispatch "$LT" --task gw --phase review --sha abc1234 --agent claude --runner print
refute "--agent of the implementer's family with the other family up: no SAME_MODEL fallback prompt" "^SAME_MODEL \(fallback" dispatch "$LT" --task gw --phase review --sha abc1234 --agent claude --runner print
expect "--agent codex on an ad hoc --paths slice: the step's codex entry" 0 "^model: gw implement -> codex gpt-6-luna high \(step mechanical: explicit --agent codex\)$" dispatch "$LT" --task gw --phase implement --paths backend/gateway/internal/x.go --agent codex --runner print
expect "--agent with --effort inside the scope" 0 "^model: gw review -> codex gpt-6.1-sol high \(step review: explicit --agent codex; explicit --model/--effort\)$" dispatch "$LT" --task gw --phase review --sha abc1234 --agent codex --effort high --runner print
expect "--agent with --effort outside the scope: usage error" 2 "codex gpt-6.1-sol / low is outside the model scope" dispatch "$LT" --task gw --phase review --sha abc1234 --agent codex --effort low --runner print
printf '{"routes":{"review":{"chain":[{"agent":"claude","model":"claude-opus-5-5","effort":"high"}]}}}\n' > "$TMP/mp-claude-review.json"
RPG_FACTORY_MODEL_POLICY="$TMP/mp-claude-review.json" expect "--agent without an in-scope entry of the step needs --model and --effort" 2 "--agent codex: step review: no chain entry is available and in scope .*pass both --model and --effort for it\. Nothing was dispatched" dispatch "$LT" --task gw --phase review --sha abc1234 --agent codex --runner print
RPG_FACTORY_MODEL_POLICY="$TMP/mp-claude-review.json" expect "--agent without an in-scope entry, --model and --effort inside the scope: dispatched" 0 "^model: gw review -> codex gpt-6.1-sol xhigh \(step review: explicit --agent codex --model --effort \(step review has no in-scope codex entry\)\)$" dispatch "$LT" --task gw --phase review --sha abc1234 --agent codex --model gpt-6.1-sol --effort xhigh --runner print
RPG_FACTORY_MODEL_POLICY="$TMP/mp-claude-review.json" expect "--agent without an in-scope entry, --effort outside the scope: usage error" 2 "codex gpt-6.1-sol / ultra is outside the model scope" dispatch "$LT" --task gw --phase review --sha abc1234 --agent codex --model gpt-6.1-sol --effort ultra --runner print
# --step: the session's step instead of the derived one (implement mechanical|impl|impl-risk|ui-draft, review and
# verify review|ui-review, qa qa|qa-risk); a task's `step` (ui-draft, ui-review) is the default, --step wins over it
expect "--step ui-draft on implement" 0 "^model: gw implement -> claude claude-opus-5-5 high \(step ui-draft: first entry\)$" dispatch "$LT" --task gw --phase implement --step ui-draft --runner print
expect "--step ui-review on review avoids the implementer's family" 0 "^model: gw review -> codex gpt-6.1-sol high \(step ui-review: claude claude-sonnet-5-5 high: avoided \(implementer family\)\)$" dispatch "$LT" --task gw --phase review --sha abc1234 --step ui-review --runner print
expect "--step ui-review on verify" 0 "^model: gw verify -> codex gpt-6.1-sol high \(step ui-review: " dispatch "$LT" --task gw --phase verify --sha abc1234 --step ui-review --runner print
expect "--step qa-risk on qa" 0 "^model: gw qa -> codex gpt-6.1-sol xhigh \(step qa-risk: first entry\)$" dispatch "$LT" --task gw --phase qa --sha abc1234 --step qa-risk --runner print
expect "--step of another phase: usage error" 2 "--step qa does not fit --phase review" dispatch "$LT" --task gw --phase review --sha abc1234 --step qa --runner print
refute "--step of another phase dispatches nothing" "^# agent:|^model: " dispatch "$LT" --task gw --phase review --sha abc1234 --step qa --runner print
expect "--step on --phase lead: usage error" 2 "--step review does not fit --phase lead" dispatch "$LT" --task gw --phase lead --step review --runner print
UIP=$(plan ui-step "$(jq -c '.id = "demo-ui" | .tasks[0].step = "ui-draft"' "$LT")")
expect "task step ui-draft: validate prints implement ui-draft and review ui-review" 0 "^Model: task gw grade light \(tier S of the owned paths\): implement claude claude-opus-5-5 high \(step ui-draft\), review codex gpt-6.1-sol high \(step ui-review\), qa codex gpt-6.1-sol high \(step qa\)$" validate "$UIP"
expect "task step ui-draft: implement runs ui-draft" 0 "^model: gw implement -> claude claude-opus-5-5 high \(step ui-draft: first entry\)$" dispatch "$UIP" --task gw --phase implement --runner print
expect "task step ui-draft: --step wins over it" 0 "^model: gw implement -> claude claude-sonnet-5-5 high \(step impl: codex gpt-6.1-sol medium: not preferred \(prefer claude\)\)$" dispatch "$UIP" --task gw --phase implement --step impl --runner print
expect "task step ui-draft: review runs ui-review" 0 "^model: gw review -> codex gpt-6.1-sol high \(step ui-review: " dispatch "$UIP" --task gw --phase review --sha abc1234 --runner print
X=$(plan bad-step "$(jq -c '.tasks[0].step = "impl"' "$LT")")
expect "validate: a task step other than ui-draft or ui-review is an error" 1 'ERROR task gw: step "impl" is not one of ui-draft, ui-review' validate "$X"
# integration QA: qa (qa-risk when a task of the repo is heavy, or --grade heavy), avoiding the implementers' family when
# they all share one (only that family up: SAME_MODEL)
INT2=$(plan int-two "$(jq -c '.id = "demo-int2"' "$OK")")
INT1=$(plan int-one "$(jq -c '.id = "demo-int1" | .tasks = [.tasks[1]]' "$OK")")
expect "integration QA of two implementer families: step qa, nothing avoided" 0 "^model: integration:client qa -> codex gpt-6.1-sol high \(step qa: first entry\)$" dispatch "$INT2" --task integration:client --phase qa --sha abc1234 --runner print
expect "integration QA --grade heavy: step qa-risk" 0 "^model: integration:client qa -> codex gpt-6.1-sol xhigh \(step qa-risk: first entry\)$" dispatch "$INT2" --task integration:client --phase qa --sha abc1234 --grade heavy --runner print
RPG_FACTORY_AGENTS=claude expect "integration QA of two families with codex down: no SAME_MODEL" 0 "^model: integration:client qa -> claude claude-sonnet-5-5 high \(step qa: codex gpt-6.1-sol high: codex unavailable\)$" dispatch "$INT2" --task integration:client --phase qa --sha abc1234 --runner print
RPG_FACTORY_AGENTS=claude expect "integration QA of one claude implementer with codex down: SAME_MODEL" 0 "^model: integration:client qa -> claude claude-sonnet-5-5 high \(step qa: SAME_MODEL \(fallback: codex unavailable\); codex gpt-6.1-sol high: codex unavailable\)$" dispatch "$INT1" --task integration:client --phase qa --sha abc1234 --runner print
# an explicit --agent that is unavailable is still dispatched as an explicit override, with one stderr warning
RPG_FACTORY_AGENTS=claude expect "an unavailable explicit --agent: one warning" 0 "^factory-pipeline: --agent codex is unavailable \(RPG_FACTORY_AGENTS override\): dispatching it as an explicit override$" dispatch "$LT" --task gw --phase review --sha abc1234 --agent codex --runner print
RPG_FACTORY_AGENTS=claude expect "an unavailable explicit --agent: still dispatched" 0 "^model: gw review -> codex gpt-6\.1-sol [a-z]+ \(step review: explicit --agent codex\)$" dispatch "$LT" --task gw --phase review --sha abc1234 --agent codex --runner print
refute "an available explicit --agent: no warning" "is unavailable \(" dispatch "$LT" --task gw --phase review --sha abc1234 --agent codex --runner print
# fix rounds: the FAIL count (distinct candidate SHAs with a FAIL among the task's review and qa verdicts; a subtask
# counts its own plus the task's) picks fix-1, then fix-2 (heavy: the -risk steps); the third FAIL refuses implement
# (exit 1, BLOCKED, nothing dispatched) and status shows it; --fix-round N replaces the count
FX=$(plan fix-rounds "$(sed 's/"id":"demo"/"id":"demo-fix"/' < "$LT")")
FXS=$(subplan fix-rounds gw '[{"id":"s1","objective":"o","paths":["backend/gateway/internal/a/"],"implementer":"claude"}]' fix-rounds.json)
fsha() { gi "$S" commit-tree "HEAD^{tree}" -p HEAD -m "$1"; }  # a candidate commit that moves no ref
F1=$(fsha "fix candidate 1"); F2=$(fsha "fix candidate 2"); F3=$(fsha "fix candidate 3"); F4=$(fsha "fix candidate 4")
expect "fix round 0: the grade's implement step" 0 "^model: gw implement -> claude claude-sonnet-5-5 medium \(step mechanical: " dispatch "$FX" --task gw --phase implement --runner print
expect "fix round 0: the prompt names it" 0 "^Fix round 0 \(step mechanical\): the first implementation" dispatch "$FX" --task gw --phase implement --runner print
python3 -B "$P" verdict "$FX" --task gw --phase review --sha "$F1" --by codex --state FAIL >/dev/null
expect "one FAIL: implement runs fix-1" 0 "^model: gw implement -> claude claude-sonnet-5-5 high \(step fix-1: codex gpt-6.1-sol high: not preferred \(prefer claude\)\)$" dispatch "$FX" --task gw --phase implement --runner print
expect "one FAIL: the prompt names fix round 1" 0 "^Fix round 1 of 2 \(step fix-1\): the candidate failed review or QA" dispatch "$FX" --task gw --phase implement --runner print
expect "one FAIL of heavy work: fix-1-risk" 0 "^model: gw implement -> claude claude-opus-5-5 high \(step fix-1-risk: " dispatch "$FX" --task gw --phase implement --grade heavy --runner print
expect "one FAIL of the task: its subtask runs fix-1 too" 0 "^model: gw/s1 implement -> claude claude-sonnet-5-5 high \(step fix-1: " dispatch "$FX" --task gw --phase implement --subplan "$FXS" --subtask s1 --runner print
python3 -B "$P" verdict "$FX" --task gw --phase qa --sha "$F2" --by codex --state FAIL >/dev/null
python3 -B "$P" verdict "$FX" --task gw --phase review --sha "$F2" --by codex --state FAIL >/dev/null
expect "two FAIL candidates (review and qa of one SHA count once): fix-2" 0 "^model: gw implement -> claude claude-sonnet-5-5 high \(step fix-2: first entry\)$" dispatch "$FX" --task gw --phase implement --runner print
expect "two FAILs of heavy work: fix-2-risk" 0 "^model: gw implement -> claude claude-opus-5-5 xhigh \(step fix-2-risk: first entry\)$" dispatch "$FX" --task gw --phase implement --grade heavy --runner print
refute "two FAILs: status shows no BLOCKED yet" "BLOCKED" status "$FX"
python3 -B "$P" verdict "$FX" --task gw --phase verify --sha "$F3" --by codex --state FAIL --failed-at review >/dev/null 2>&1
expect "a third FAIL: implement exits 1 with BLOCKED" 1 "BLOCKED: task gw has 3 FAIL verdicts \(two fix rounds spent\): report to the run lead\. Nothing was dispatched\." dispatch "$FX" --task gw --phase implement --runner print
refute "a third FAIL: nothing is dispatched" "^# agent:|^model: " dispatch "$FX" --task gw --phase implement --runner print
expect "a third FAIL: its subtask is blocked too" 1 "BLOCKED: task gw/s1 has 3 FAIL verdicts" dispatch "$FX" --task gw --phase implement --subplan "$FXS" --subtask s1 --runner print
expect "a third FAIL: status shows BLOCKED" 0 "^      note: BLOCKED: task gw has 3 FAIL verdicts \(two fix rounds spent\): report to the run lead$" status "$FX"
expect "status: the model lines name the step routes" 0 "^model: gw review -> codex gpt-6.1-sol xhigh \(step review: claude claude-opus-5-5 high: avoided \(implementer family\)\)$" status "$FX"
if python3 -c 'import json,sys; t={x["id"]: x for x in json.loads(sys.argv[1])["tasks"]}["gw"]
assert t["next"] is None and "BLOCKED: task gw has 3 FAIL verdicts (two fix rounds spent): report to the run lead" in t["notes"], t' "$(python3 -B "$P" status "$FX" --json 2>/dev/null)"
then pass=$((pass + 1)); echo "PASS  status --json: a BLOCKED task has the note and no next command"
else fail=$((fail + 1)); echo "FAIL  status --json: a BLOCKED task has the note and no next command"; fi
expect "--fix-round 1 replaces the count (and the refusal)" 0 "^model: gw implement -> claude claude-sonnet-5-5 high \(step fix-1: " dispatch "$FX" --task gw --phase implement --fix-round 1 --runner print
expect "--fix-round 0: the grade's step" 0 "^model: gw implement -> claude claude-sonnet-5-5 medium \(step mechanical: " dispatch "$FX" --task gw --phase implement --fix-round 0 --runner print
expect "--fix-round above 2: usage error" 2 "--fix-round N goes with --phase implement, N 0 to 2" dispatch "$FX" --task gw --phase implement --fix-round 3 --runner print
expect "--fix-round on review: usage error" 2 "--fix-round N goes with --phase implement" dispatch "$FX" --task gw --phase review --sha abc1234 --fix-round 1 --runner print
python3 -B "$P" verdict "$FX" --task gw --phase review --sha "$F4" --by codex --state PASS >/dev/null
refute "a later PASS clears the status BLOCKED note" "BLOCKED" status "$FX"
# dispatch and status agree: 3+ FAILs with a later PASS are not blocked, and implement runs at most fix-2
expect "3 FAILs and a later PASS: implement is not refused, step fix-2" 0 "^model: gw implement -> claude claude-sonnet-5-5 high \(step fix-2: " dispatch "$FX" --task gw --phase implement --runner print
# the refusal text only: the fix-2 implement prompt itself names BLOCKED
refute "3 FAILs and a later PASS: no BLOCKED refusal" "^BLOCKED: task gw has|Nothing was dispatched" dispatch "$FX" --task gw --phase implement --runner print
# a subtask FAIL after that PASS blocks the subtask only (its own FAIL plus the task's three); the FAIL is dated later
# than the PASS so a same-second record cannot count as the later PASS
F5=$(fsha "fix candidate 5")
python3 -B "$P" verdict "$FX" --task gw --phase review --sha "$F5" --by codex --state FAIL --subtask s1 >/dev/null
python3 - "$RPG_FACTORY_STATE_DIR" "gw@s1__review__${F5:0:12}__codex.json" <<'PY'
import glob, json, os, sys
hits = glob.glob(os.path.join(sys.argv[1], "**", sys.argv[2]), recursive=True)
assert len(hits) == 1, hits
with open(hits[0], encoding="utf-8") as f:
    rec = json.load(f)
rec["timestamp"] = "2999-01-01T00:00:00Z"
with open(hits[0], "w", encoding="utf-8") as f:
    json.dump(rec, f)
PY
expect "a subtask FAIL after the PASS: its implement exits 1 with BLOCKED" 1 "BLOCKED: task gw/s1 has 4 FAIL verdicts \(two fix rounds spent\): report to the run lead\. Nothing was dispatched\." dispatch "$FX" --task gw --phase implement --subplan "$FXS" --subtask s1 --runner print
expect "a subtask FAIL after the PASS: the task still runs fix-2" 0 "^model: gw implement -> claude claude-sonnet-5-5 high \(step fix-2: " dispatch "$FX" --task gw --phase implement --runner print
expect "a subtask FAIL after the PASS: status shows the subtask BLOCKED note" 0 "^      note: BLOCKED: task gw/s1 has 4 FAIL verdicts \(two fix rounds spent\): report to the run lead$" status "$FX"
refute "a subtask FAIL after the PASS: status shows no task-level BLOCKED note" "BLOCKED: task gw has" status "$FX"
# Plan-specific widening is isolated from other plans and from the personal override.
python3 - "$LT" "$TMP" <<'PY'
import copy, json, pathlib, sys
base = json.loads(pathlib.Path(sys.argv[1]).read_text(encoding="utf-8"))
tmp = pathlib.Path(sys.argv[2])
entry = {"agent": "claude", "model": "claude-haiku-4-5", "efforts": ["medium"],
         "basis": "owner-approved", "reason": "Owner approved on 2026-11-17"}
other = {"agent": "codex", "model": "example-model", "efforts": ["high"],
         "basis": "necessary", "reason": "No in-scope model can perform this task"}
def write(name, value):
    plan = copy.deepcopy(base)
    plan["id"] = "widen-" + name
    plan["model_scope_widen"] = value
    (tmp / ("widen-" + name + ".json")).write_text(json.dumps(plan), encoding="utf-8")
write("valid", [entry, other])
write("covered", [{**entry, "model": "claude-opus-5-5"}])
for name, value in {
    "non-array": {}, "null": None, "non-object": [42], "unknown-key": [{**entry, "extra": 1}],
    "missing-key": [{k: v for k, v in entry.items() if k != "model"}],
    "unknown-agent": [{**entry, "agent": "unknown"}], "empty-efforts": [{**entry, "efforts": []}],
    "unknown-basis": [{**entry, "basis": "maybe"}], "empty-reason": [{**entry, "reason": ""}],
    "whitespace-reason": [{**entry, "reason": "   "}],
}.items():
    write(name, value)
PY
WIDE="$TMP/widen-valid.json"
expect "plan widening: absent field rejects explicit model and effort" 2 "Nothing was dispatched" dispatch "$LT" --task gw --phase lead --runner orca --model claude-haiku-4-5 --effort medium
refute "plan widening: absent field dispatches nothing" "^orca |^# agent:" dispatch "$LT" --task gw --phase lead --runner orca --model claude-haiku-4-5 --effort medium
pp dispatch "$WIDE" --task gw --phase lead --runner orca --model claude-haiku-4-5 --effort medium
if [ "$RC" = 0 ] && has_ere "$OUT" '^orca agent launch .*--model claude-haiku-4-5 --effort medium --json$' && [ "$(grep -c '^model scope widened by plan ' <<<"$OUT")" = 1 ] && has_ere "$OUT" '^model scope widened by plan widen-valid: claude claude-haiku-4-5 \[medium\] \(basis owner-approved: Owner approved on 2026-11-17\)$'; then
  pass=$((pass + 1)); echo "PASS  plan widening: explicit dispatch names its basis exactly once"
else fail=$((fail + 1)); echo "FAIL  plan widening: explicit dispatch (rc=$RC)"; sed 's/^/      /' <<<"$OUT" | head -30; fi
refute "plan widening: default profile does not use widening" '^model scope widened by plan ' dispatch "$WIDE" --task gw --phase lead --runner orca
refute "plan widening: absent field dispatch prints no widening" '^model scope widened by plan ' dispatch "$LT" --task gw --phase lead --runner orca
refute "plan widening: absent field prints no widening" '^[Mm]odel scope widen' validate "$LT"
for bad in non-array null non-object unknown-key missing-key unknown-agent empty-efforts unknown-basis empty-reason whitespace-reason; do
  expect "plan widening: $bad fails validation" 1 '^ERROR model_scope_widen' validate "$TMP/widen-$bad.json"
done
# count_text <text> <needle>: how often the literal needle occurs in the text (no process)
count_text() { local rest="${1//"$2"/}"; echo $(( (${#1} - ${#rest}) / ${#2} )); }
# Each problem text occurs exactly once in the whole output: a whole-line duplicate check would miss a multi-problem
# error re-appended as one '; '-joined ERROR line (the PolicyError of load_for_plan), which repeats every problem.
for bad in null unknown-key missing-key non-object; do
  case "$bad" in
    null) problems=('model_scope_widen: must be an array') ;;
    unknown-key) problems=('model_scope_widen[0]: unknown key extra') ;;
    missing-key) problems=('model_scope_widen[0]: missing key model' 'model_scope_widen[0]: model must be a non-empty string') ;;
    non-object) problems=('model_scope_widen[0]: must be an object') ;;
  esac
  pp validate "$TMP/widen-$bad.json"
  once=1; for problem in "${problems[@]}"; do [ "$(count_text "$OUT" "$problem")" = 1 ] || once=0; done
  if [ "$once" = 1 ] && [ "$(grep -c '^ERROR' <<<"$OUT")" = "${#problems[@]}" ] && has_ere "$OUT" "^INVALID \(${#problems[@]} error\(s\)\)$" && [ -z "$(grep '^ERROR' <<<"$OUT" | sort | uniq -d)" ]; then pass=$((pass + 1)); echo "PASS  plan widening: $bad is reported once (each problem text occurs once, no duplicate ERROR line)"
  else fail=$((fail + 1)); echo "FAIL  plan widening: $bad is reported once (each problem text occurs once, no duplicate ERROR line)"; sed 's/^/      /' <<<"$OUT" | head -10; fi
done
# the check itself: a re-appended '; '-joined multi-problem error repeats the texts and is caught (no duplicate whole line)
joined="ERROR model_scope_widen[0]: missing key model
ERROR model_scope_widen[0]: model must be a non-empty string
ERROR model_scope_widen[0]: missing key model; model_scope_widen[0]: model must be a non-empty string"
if [ -z "$(grep '^ERROR' <<<"$joined" | sort | uniq -d)" ] && [ "$(count_text "$joined" 'model_scope_widen[0]: missing key model')" = 2 ]; then
  pass=$((pass + 1)); echo "PASS  plan widening: the problem-text count catches a re-appended joined error that a duplicate-line check misses"
else fail=$((fail + 1)); echo "FAIL  plan widening: the problem-text count does not catch a re-appended joined error"; fi
expect "plan widening: null is not an array" 1 '^ERROR model_scope_widen: must be an array' validate "$TMP/widen-null.json"
expect "plan widening: already in scope is a note" 0 '^NOTE  model_scope_widen\[0\]: .*already in the model scope' validate "$TMP/widen-covered.json"
for cmd in validate status; do
  if [ "$cmd" = validate ]; then label='Model scope widening:'; else label='model scope widening:'; fi
  pp "$cmd" "$WIDE"
  if [ "$RC" = 0 ] && [ "$(grep -c "^$label" <<<"$OUT")" = 2 ] && has_ere "$OUT" "^$label claude claude-haiku-4-5 .*basis owner-approved" && has_ere "$OUT" "^$label codex example-model .*basis necessary"; then
    pass=$((pass + 1)); echo "PASS  plan widening: $cmd lists both entries"
  else fail=$((fail + 1)); echo "FAIL  plan widening: $cmd lists both entries (rc=$RC)"; sed 's/^/      /' <<<"$OUT" | head -30; fi
done
# status --json: the valid widenings as objects (entry fields plus the text of the stderr line), [] without the field
python3 -B "$P" status --json "$WIDE" > "$TMP/wide-status.json" 2> "$TMP/wide-status.err"
python3 -B "$P" status --json "$LT" > "$TMP/lt-status.json" 2>/dev/null
if python3 - "$ROOT" "$TMP/wide-status.json" "$TMP/wide-status.err" "$TMP/lt-status.json" <<'PY'
import importlib.util, json, sys
spec = importlib.util.spec_from_file_location("lint", sys.argv[1] + "/scripts/checks/artifact-lint.py")
m = importlib.util.module_from_spec(spec); spec.loader.exec_module(m)
schema = json.load(open(sys.argv[1] + "/docs/schemas/pipeline-status.schema.json", encoding="utf-8"))
wide = json.load(open(sys.argv[2], encoding="utf-8"))
light = json.load(open(sys.argv[4], encoding="utf-8"))
for value in (wide, light):
    errors = m.schema_errors(value, schema, schema)
    assert not errors, errors
w = wide["model_scope_widen"]
assert [(e["agent"], e["model"], e["basis"]) for e in w] == [("claude", "claude-haiku-4-5", "owner-approved"),
                                                             ("codex", "example-model", "necessary")], w
assert all(set(e) == {"agent", "model", "efforts", "basis", "reason", "text"} for e in w), w
err = [ln.rstrip("\r\n") for ln in open(sys.argv[3], encoding="utf-8")]
assert ["model scope widening: " + e["text"] for e in w] == [ln for ln in err if ln.startswith("model scope widening: ")], err
assert w[0]["text"] == "claude claude-haiku-4-5 [medium] (basis owner-approved: Owner approved on 2026-11-17)", w[0]
assert light["model_scope_widen"] == [], light["model_scope_widen"]
PY
then pass=$((pass + 1)); echo "PASS  plan widening: status --json carries model_scope_widen (stderr lines kept), [] without widenings"
else fail=$((fail + 1)); echo "FAIL  plan widening: status --json model_scope_widen"; head -c 800 "$TMP/wide-status.json"; head -5 "$TMP/wide-status.err"; fi
expect "plan widening: another plan in the same state remains restricted" 2 'Nothing was dispatched' dispatch "$LT" --task gw --phase lead --runner orca --model claude-haiku-4-5 --effort medium
refute "plan widening: another plan dispatches nothing" '^orca |^# agent:' dispatch "$LT" --task gw --phase lead --runner orca --model claude-haiku-4-5 --effort medium
printf '{"scope":{"claude":{"claude-haiku-4-5":["medium"]}}}\n' > "$TMP/mp-plan-wide.json"
RPG_FACTORY_MODEL_POLICY="$TMP/mp-plan-wide.json" expect "plan widening: personal override still cannot widen" 1 'claude/claude-haiku-4-5 is outside the registry scope' dispatch "$WIDE" --task gw --phase lead --runner orca --model claude-haiku-4-5 --effort medium
RPG_FACTORY_MODEL_POLICY="$TMP/mp-plan-wide.json" refute "plan widening: invalid personal override dispatches nothing" '^orca |^# agent:' dispatch "$WIDE" --task gw --phase lead --runner orca --model claude-haiku-4-5 --effort medium
# a verdict records what the session ran with
MV=$(plan models-verdict "$(sed 's/"id":"demo"/"id":"demo-models"/' < "$OK")")
SHA=$(git -C "$S" rev-parse HEAD)
expect "verdict --model/--effort: recorded and printed" 0 "recorded review PASS for gw at .* by codex gpt-6.1-sol high: " verdict "$MV" --task gw --phase review --sha "$SHA" --by codex --state PASS --model gpt-6.1-sol --effort high
if python3 -c 'import glob,json,sys; f=glob.glob(sys.argv[1]+"/**/demo-models/gw__review.json",recursive=True)[0]; r=json.load(open(f,encoding="utf-8")); assert r["model"]=="gpt-6.1-sol" and r["effort"]=="high", r' "$TMP/state"
then pass=$((pass + 1)); echo "PASS  verdict JSON stores model and effort"
else fail=$((fail + 1)); echo "FAIL  verdict JSON stores model and effort"; fi
expect "verdict without --model stores none" 0 "recorded qa PASS for gw at [0-9a-f]+ by codex: " verdict "$MV" --task gw --phase qa --sha "$SHA" --by codex --state PASS
if python3 - "$ROOT" "$GSP" "$GR" <<'PY'
import importlib.util, json, sys
spec = importlib.util.spec_from_file_location("lint", sys.argv[1] + "/scripts/checks/artifact-lint.py")
m = importlib.util.module_from_spec(spec); spec.loader.exec_module(m)
for doc, schema_name in ((sys.argv[2], "pipeline-subplan"), (sys.argv[3], "pipeline-plan")):
    schema = json.load(open(f"{sys.argv[1]}/docs/schemas/{schema_name}.schema.json", encoding="utf-8"))
    value = json.load(open(doc, encoding="utf-8"))
    assert not m.schema_errors(value, schema, schema), (schema_name, m.schema_errors(value, schema, schema))
    items = value["subtasks"] if "subtasks" in value else value["tasks"]
    items[0]["grade"] = "huge"
    assert m.schema_errors(value, schema, schema), f"{schema_name}: an unknown grade must fail the schema"
schema = json.load(open(f"{sys.argv[1]}/docs/schemas/pipeline-plan.schema.json", encoding="utf-8"))
value = json.load(open(sys.argv[3], encoding="utf-8"))
for step in ("ui-draft", "ui-review"):
    value["tasks"][0]["step"] = step
    assert not m.schema_errors(value, schema, schema), (step, m.schema_errors(value, schema, schema))
value["tasks"][0]["step"] = "impl"
assert m.schema_errors(value, schema, schema), "a task step other than ui-draft or ui-review must fail the schema"
PY
then pass=$((pass + 1)); echo "PASS  plan and subplan schemas know grade and grade_reason, the plan schema a task's step"
else fail=$((fail + 1)); echo "FAIL  plan and subplan schemas: grade, step"; fi
case_end model-policy
fi

if has_case child-dispatch; then
case_start
echo "-- dispatch: subplan subtasks and Orca child worktrees"
CH="^orca orchestration worker-start .*--worktree new-child --name feat/core/demo-gw--"
expect "subplan placement child: worker-start --worktree new-child from the task branch" 0 "${CH}s2 --base-branch feat/core/demo-gw .*--json$" dispatch "$OK" --task gw --phase implement --subplan "$SPC" --subtask s2 --runner orca
expect "the child subtask runs its implementer (codex)" 0 "worker-start .*--agent codex --worktree new-child" dispatch "$OK" --task gw --phase implement --subplan "$SPC" --subtask s2 --runner orca
expect "a child command says the run-all rule (stderr)" 0 "never create or remove a child worktree while a full tests/run-all.sh runs \(shared .git/config\)" dispatch "$OK" --task gw --phase implement --subplan "$SPC" --subtask s2 --runner orca
expect_spec "the child implement spec commits on the child branch" "Commit on your child branch with explicit paths" dispatch "$OK" --task gw --phase implement --subplan "$SPC" --subtask s2 --runner orca
expect_spec "the child implement spec runs no suites, only a syntax check" "Run no test suites; only a syntax check of the files you edited" dispatch "$OK" --task gw --phase implement --subplan "$SPC" --subtask s2 --runner orca
expect_spec "the child implement spec: the task lead merges and removes the child at once" "the task lead merges it into feat/core/demo-gw and removes the child at once" dispatch "$OK" --task gw --phase implement --subplan "$SPC" --subtask s2 --runner orca
expect_spec "the child implement spec says the run-all rule" "never create or remove a child worktree while a full tests/run-all.sh runs" dispatch "$OK" --task gw --phase implement --subplan "$SPC" --subtask s2 --runner orca
expect_spec "the subtask's paths are in the spec" '"subtask_paths": \["backend/gateway/b.go"\]' dispatch "$OK" --task gw --phase implement --subplan "$SPC" --subtask s2 --runner orca
expect_spec "the child's reason is in the spec" '"placement_reason": "runs the full suite"' dispatch "$OK" --task gw --phase implement --subplan "$SPC" --subtask s2 --runner orca
expect "subplan placement shared: the task worktree" 0 "--agent claude $WT" dispatch "$OK" --task gw --phase implement --subplan "$SPC" --subtask s1 --runner orca
expect_spec "a shared subtask does not commit" "Do NOT commit, stage or stash" dispatch "$OK" --task gw --phase implement --subplan "$SPC" --subtask s1 --runner orca
expect "--placement shared overrides the subtask's child" 0 "--agent codex $WT" dispatch "$OK" --task gw --phase implement --subplan "$SPC" --subtask s2 --placement shared --runner orca
expect "a subtask review goes to its implementer's pair (claude for codex)" 0 "worker-start .*--agent claude --worktree new-child --name feat/core/demo-gw--s2--review-abc1234 --base-branch abc1234 " dispatch "$OK" --task gw --phase review --sha abc1234 --subplan "$SPC" --subtask s2 --runner orca
expect_spec "a child review checks HEAD is the candidate in its child" "Orca child worktree of .*demo-gw created at it" dispatch "$OK" --task gw --phase review --sha abc1234 --subplan "$SPC" --subtask s2 --runner orca
expect_spec "a subtask review records with verdict --subtask" "record with .verdict --subtask s2." dispatch "$OK" --task gw --phase review --sha abc1234 --subplan "$SPC" --subtask s2 --runner orca
expect "--placement child on qa: a frozen child at the SHA" 0 "${CH}qa-abc1234 --base-branch abc1234 " dispatch "$OK" --task gw --phase qa --sha abc1234 --placement child --runner orca
# review, QA and implement of one child subtask get distinct Orca names (they run at once on one candidate)
names=$(for ph in "implement" "review --sha abc1234" "qa --sha abc1234"; do
  # shellcheck disable=SC2086
  python3 -B "$P" dispatch "$OK" --task gw --phase $ph --subplan "$SPC" --subtask s2 --runner orca 2>/dev/null | grep -oE -- "--name [^ ]+"; done)
if [ "$(sort -u <<<"$names" | wc -l)" = 3 ] && grep -qx -- "--name feat/core/demo-gw--s2--qa-abc1234" <<<"$names"; then
  pass=$((pass + 1)); echo "PASS  implement, review and QA children of one subtask have distinct names"
else fail=$((fail + 1)); echo "FAIL  child names collide: $names"; fi
out=$(python3 -B "$P" dispatch "$OK" --task gw --phase qa --sha abc1234 --placement child --runner agent 2>/dev/null)
if jq -e '.isolation == "worktree" and (.prompt | test("never create or remove a worktree yourself")) and (.prompt | test("git worktree add") | not)' <<<"$out" >/dev/null
then pass=$((pass + 1)); echo "PASS  --runner agent child placement: the Agent tool isolates, the session never runs git worktree add"
else fail=$((fail + 1)); echo "FAIL  --runner agent child placement"; head -c 600 <<<"$out"; fi
expect "a child command says where to run it (stderr)" 0 "run the command from .*demo-gw \(Orca makes the child of the worktree it runs in\)" dispatch "$OK" --task gw --phase qa --sha abc1234 --placement child --runner orca
expect "--subtask without --subplan is a usage error" 2 "--subplan and --subtask go together" dispatch "$OK" --task gw --phase implement --subtask s2
expect "an unknown subtask is a usage error" 2 "unknown subtask zz: subplan has s1, s2" dispatch "$OK" --task gw --phase implement --subplan "$SPC" --subtask zz
expect "a subplan of another task is a usage error" 2 "splits task gw, not c1" dispatch "$OK" --task c1 --phase implement --subplan "$SPC" --subtask s1
# child in a no-worktree repo: usage error, nothing on stdout
for args in "--task c1 --phase implement" "--task c1 --phase qa --sha abc1234" "--task c1 --phase lead" "--task integration:client --phase qa --sha abc1234"; do
  # shellcheck disable=SC2086
  out=$(python3 -B "$P" dispatch "$OK" $args --placement child --runner orca 2>"$TMP/dd.err"); rc=$?
  err=$(<"$TMP/dd.err")
  if [ "$rc" = 2 ] && [ -z "$out" ] && grep -q "takes no worktree" <<<"$err"; then pass=$((pass + 1)); echo "PASS  child in the Unity project ($args): usage error, nothing printed"
  else fail=$((fail + 1)); echo "FAIL  child in the Unity project ($args) (rc=$rc)"; head -5 <<<"$out$err"; fi
done
git -C "$S" worktree remove "$TMP/demo-gw"; git -C "$S" branch -q -D feat/core/demo-gw
expect "new task worktree without an integration checkout: git no-track" 0 "^git -C .* worktree add --no-track -b feat/core/demo-gw .*feat-core-demo-gw'? develop" dispatch "$OK" --task gw --phase lead --runner orca
expect "new task worktree uses main checkout as parent" 0 " orca-wait --worktree [^ ]*feat-core-demo-gw'? && orca worktree set .*--parent-worktree .*rpg-mmo-server.*--workspace-status in-progress" dispatch "$OK" --task gw --phase lead --runner orca
refute "new task worktree does not use Orca create" "orca worktree create" dispatch "$OK" --task gw --phase lead --runner orca
# topic checked out nowhere: the Orca parent falls back to the main checkout, loudly (stderr only; stdout is unchanged)
out=$(python3 -B "$P" dispatch "$OK" --task gw --phase lead --runner orca 2>"$TMP/dd.err")
err=$(<"$TMP/dd.err")
if grep -q "^factory-pipeline: Orca parent: no checkout has the topic branch feat/core/demo checked out, .*falls back to the main checkout .*rpg-mmo-server; set plan.topic to your own integration branch" <<<"$err" \
   && ! grep -q "Orca parent:" <<<"$out" && grep -Eq -- "--parent-worktree '?path:[^' ]*rpg-mmo-server'? " <<<"$out"; then
  pass=$((pass + 1)); echo "PASS  topic not checked out: stderr hint names the main-checkout fallback, stdout has none and the parent is the main checkout"
else fail=$((fail + 1)); echo "FAIL  topic not checked out: Orca parent hint"; head -5 <<<"$err"; fi
expect "lead --placement child without integration checkout uses git" 0 "worktree add --no-track -b feat/core/demo-gw" dispatch "$OK" --task gw --phase lead --placement child --runner orca
# integration QA joins the checkout of plan.topic; without one it is an error and no worktree is created
before=$(git -C "$S" worktree list --porcelain); out=$(python3 -B "$P" dispatch "$OK" --task integration:server --phase qa --sha abc1234 --runner orca 2>&1); rc=$?
if [ "$rc" = 1 ] && grep -q "no worktree of .* has the integration branch feat/core/demo checked out" <<<"$out" && grep -q "No worktree was created" <<<"$out" \
   && ! grep -q "new-top-level" <<<"$out" && [ "$before" = "$(git -C "$S" worktree list --porcelain)" ]; then pass=$((pass + 1)); echo "PASS  integration QA without the integration checkout: error, no worktree"
else fail=$((fail + 1)); echo "FAIL  integration QA without the integration checkout (rc=$rc)"; sed 's/^/      /' <<<"$out" | head -10; fi
git -C "$S" worktree add -q "$TMP/demo-int" -b feat/core/demo develop 2>/dev/null
expect "integration QA joins the integration checkout of plan.topic" 0 "--agent codex --worktree '?path:[^' ]*demo-int'?" dispatch "$OK" --task integration:server --phase qa --sha abc1234 --runner orca
refute "integration QA never creates a worktree" "new-top-level|--base-branch|worktree create" dispatch "$OK" --task integration:server --phase qa --sha abc1234 --runner orca
expect "integration QA checks HEAD is the candidate in the shared checkout" 0 "You share the integration checkout .*demo-int with the run lead" dispatch "$OK" --task integration:server --phase qa --sha abc1234
expect "integration QA: no subagents" 0 "^Subagents: none in this session \(never: QA runs the checks itself" dispatch "$OK" --task integration:server --phase qa --sha abc1234
expect "integration QA --runner agent: no subagents" 0 "Subagents: none in this session" dispatch "$OK" --task integration:server --phase qa --sha abc1234 --runner agent
expect_spec "known_failing: the integration QA spec lists the checks" "^- tests/foo\.test\.sh: fails on base$" dispatch "$KFP" --task integration:server --phase qa --sha abc1234 --runner orca
expect_spec "integration QA: spec carries the Language line" "$LANG_RULE" dispatch "$KFP" --task integration:server --phase qa --sha abc1234 --runner orca
expect_spec "integration QA (orca spec): no subagents" "^Subagents: none in this session" dispatch "$OK" --task integration:server --phase qa --sha abc1234 --runner orca
expect_spec "integration QA: spec is complete" "$SPEC_RULE" dispatch "$OK" --task integration:server --phase qa --sha abc1234 --runner orca
expect_spec "integration QA spec: the run lead's RPG_FACTORY_WORKSPACE for every test run" "^Test environment: set RPG_FACTORY_WORKSPACE=[^ ]*ws'? for every test run \(the run lead's environment sets it; a worker session may not inherit it\)\.$" dispatch "$OK" --task integration:server --phase qa --sha abc1234 --runner orca
expect "integration QA in the Unity project: no subagents" 0 "^Subagents: none in this session" dispatch "$OK" --task integration:client --phase qa --sha abc1234
expect "new task worktree beside integration checkout" 0 "^git -C .* worktree add --no-track -b feat/core/demo-gw .*feat-core-demo-gw'? develop" dispatch "$OK" --task gw --phase lead --runner orca
refute "new task worktree with an integration checkout has no --no-parent" "--no-parent" dispatch "$OK" --task gw --phase lead --runner orca
expect "new task worktree beside integration checkout --placement shared" 0 "^git -C .* worktree add --no-track -b feat/core/demo-gw .*feat-core-demo-gw'? develop" dispatch "$OK" --task gw --phase lead --placement shared --runner orca
expect "lead --placement shared uses integration parent" 0 " orca-wait --worktree [^ ]*'? && orca worktree set .*--parent-worktree .*demo-int.*--workspace-status in-progress" dispatch "$OK" --task gw --phase lead --placement shared --runner orca
out=$(python3 -B "$P" dispatch "$OK" --task gw --phase lead --runner orca 2>"$TMP/dd.err")
err=$(<"$TMP/dd.err")
if ! grep -q "Orca parent:" <<<"$err" && grep -Eq -- "--parent-worktree '?path:[^' ]*demo-int'? " <<<"$out" && ! grep -Eq -- "--parent-worktree '?path:[^' ]*rpg-mmo-server'? " <<<"$out"; then
  pass=$((pass + 1)); echo "PASS  topic checked out: no Orca parent hint and the parent is the integration checkout"
else fail=$((fail + 1)); echo "FAIL  topic checked out: Orca parent hint"; head -5 <<<"$err"; fi
refute "lead prints no orca worktree create beside the integration checkout (any placement)" "orca worktree create" dispatch "$OK" --task gw --phase lead --placement child --runner orca
refute "no-worktree repo (Unity project): no worktree add and no orca worktree set" "worktree add|worktree set" dispatch "$OK" --task c1 --phase lead --runner orca
expect "new task worktree beside integration checkout --placement child" 0 "^git -C .* worktree add --no-track -b feat/core/demo-gw .*feat-core-demo-gw'? develop" dispatch "$OK" --task gw --phase lead --placement child --runner orca
refute "lead --placement child has no --no-parent" "--no-parent" dispatch "$OK" --task gw --phase lead --placement child --runner orca
expect "new task worktree launches lead by path" 0 "^orca agent launch --agent claude --worktree .*feat-core-demo-gw" dispatch "$OK" --task gw --phase lead --runner orca
expect "integration QA --placement child: a child of the integration checkout at the SHA" 0 "^orca orchestration worker-start .*--worktree new-child --name feat/core/demo--qa-abc1234 --base-branch abc1234 " dispatch "$OK" --task integration:server --phase qa --sha abc1234 --placement child --runner orca
expect "integration QA in a child: the command runs from the integration checkout (stderr)" 0 "run the command from .*demo-int " dispatch "$OK" --task integration:server --phase qa --sha abc1234 --placement child --runner orca
expect_spec "integration QA in a child checks HEAD in its child" "Orca child worktree of .*demo-int created at it" dispatch "$OK" --task integration:server --phase qa --sha abc1234 --placement child --runner orca
git -C "$S" worktree remove "$TMP/demo-int"; git -C "$S" branch -q -D feat/core/demo
expect "integration QA in the Unity project: main checkout" 0 "--worktree '?path:[^' ]*IndieRPGMMOAdventure'?" dispatch "$OK" --task integration:client --phase qa --sha abc1234 --runner orca
expect "planner runs in the lead's checkout (no worktree)" 0 "--worktree current" planner --request "add a thing" --runner orca

case_end child-dispatch
fi

if has_case tier; then
case_start
echo "-- tier"
ctx() { printf '%s\n' "$2" > "$TMP/ctx-$1.json"; echo "$TMP/ctx-$1.json"; }
X=$(ctx s '{"repos":[{"repo":"server","touched":["server.gateway"],"files":[{"path":"a","source":"given"}],"contracts":[],"generated_hits":[]}]}')
expect "one module, one file: S" 0 '"tier": "S"' tier --json --context-json "$X"
X=$(ctx m '{"repos":[{"repo":"server","touched":["server.gateway","server.shared"],"files":[{"path":"a","source":"given"}],"contracts":[],"generated_hits":[]}]}')
expect "two modules: M" 0 "^Tier: M" tier --context-json "$X"
X=$(ctx l '{"repos":[{"repo":"server","touched":["server.proto"],"files":[{"path":"a","source":"given"}],"contracts":[{"id":"wire-generated"}],"generated_hits":[]}]}')
expect "a contract: L" 0 "above M: contract wire-generated" tier --context-json "$X"
X=$(ctx l2 '{"repos":[{"repo":"server","touched":["server.a"],"files":[{"path":"a","source":"given"}],"contracts":[],"generated_hits":[]},{"repo":"client","touched":["client.a"],"files":[{"path":"b","source":"given"}],"contracts":[],"generated_hits":[]}]}')
expect "two repos: L" 0 "^Tier: L" tier --context-json "$X"
# the plain form through factory-context.sh: --paths leaves branch_diff_base null, so the --base of the args is the base
# of the changed-line count (a workspace of its own with the registry's root markers: the routing engine never falls
# back to a real workspace, and the linear scenario's server repo stays untouched)
WT="$TMP/ws-tier"; ST="$WT/rpg-mmo-server"
mkdir -p "$ST/backend" "$WT/IndieRPGMMOAdventure/ProjectSettings"; touch "$WT/IndieRPGMMOAdventure/ProjectSettings/ProjectVersion.txt"
git init -q -b develop "$ST"; echo team > "$ST/backend/TEAM.md"; gi "$ST" add -- backend/TEAM.md; gi "$ST" commit -qm base
gi "$ST" switch -q --no-track -c feat/docs/plain; mkdir -p "$ST/docs"; seq 50 > "$ST/docs/plain.md"
gi "$ST" add -- docs/plain.md; gi "$ST" commit -qm plain
RPG_FACTORY_WORKSPACE="$WT" expect "tier -- --paths --base: a committed prose change above max_changed_lines is above XS" 0 "above XS: 50 changed lines > 40" tier -- --repo server --paths docs/plain.md --base develop
RPG_FACTORY_WORKSPACE="$WT" expect "tier -- --paths --base: the output names the merge-base it measured against" 0 '^  changed lines: 50 \(git diff --numstat \$\(git merge-base develop HEAD\) plus untracked, 1 file\(s\)\)$' tier -- --repo server --paths docs/plain.md --base develop
RPG_FACTORY_WORKSPACE="$WT" expect "tier -- --paths --base=: the = spelling is the same base" 0 "above XS: 50 changed lines > 40" tier -- --repo server --paths docs/plain.md --base=develop
RPG_FACTORY_WORKSPACE="$WT" expect "tier -- --paths without --base: against HEAD, the committed change counts 0 lines" 0 '^  changed lines: 0 \(git diff --numstat HEAD plus untracked, 1 file\(s\)\)$' tier -- --repo server --paths docs/plain.md

case_end tier
fi

if has_case verdict-gate; then
case_start
echo "-- verdict and gate"
expect "verdict --help names the verify phase" 0 "--phase \{review,qa,verify\}" verdict --help
# the usage text (module docstring) describes verify as cmd_verdict records it, and no longer asks a subtask review
if python3 -B - "$ROOT" <<'PY'
import importlib.util, sys
spec = importlib.util.spec_from_file_location("usage_pipeline", sys.argv[1] + "/scripts/factory-pipeline.py")
m = importlib.util.module_from_spec(spec); spec.loader.exec_module(m)
doc = m.__doc__
assert "verdict <plan.json> --task ID --phase review|qa|verify --sha SHA" in doc, "synopsis"
assert "[--failed-at review|qa]" in doc, "--failed-at"
assert "--phase verify (per plan task, never integration:<repo>) records what one verify session ran" in doc
assert "needs its own PASS review" not in doc, "stale subtask review claim"
assert "One task review covers every subtask" in doc
PY
then pass=$((pass + 1)); echo "PASS  the verdict usage text names --phase verify and --failed-at and drops the own-subtask-review claim"
else fail=$((fail + 1)); echo "FAIL  verdict usage text"; fi
# srv/cli: plan.repos aliases of the fixture checkouts (unregistered: no run-checks); cli is a Unity project by its marker
G=$(plan gate "{$HEAD,\"repos\":{\"srv\":{\"path\":\"ws/rpg-mmo-server\",\"base\":\"develop\"},\"cli\":{\"path\":\"ws/IndieRPGMMOAdventure\",\"base\":\"develop\"}},\"tasks\":[
 {\"id\":\"gw\",\"repo\":\"srv\",\"objective\":\"o\",\"paths\":[\"backend/gateway/\"],\"acceptance\":[\"a\"]},
 {\"id\":\"c1\",\"repo\":\"cli\",\"objective\":\"o\",\"paths\":[\"Assets/A/\"],\"acceptance\":[\"a\"]},
 {\"id\":\"c2\",\"repo\":\"cli\",\"objective\":\"o\",\"paths\":[\"./Assets/B\"],\"acceptance\":[\"a\"],\"implementer\":\"codex\"}]}")
expect "no integration branch: NOT_READY" 1 "BLOCKER srv: integration branch feat/core/demo does not exist" gate "$G"
gi "$S" checkout -qb feat/core/demo; mkdir -p "$S/backend/gateway"; echo x > "$S/backend/gateway/a.go"; gi "$S" add -A; gi "$S" commit -qm "feat(gateway): a"
SG=$(git -C "$S" rev-parse HEAD)
gi "$C" checkout -qb feat/core/demo; mkdir -p "$C/Assets/A" "$C/Assets/B"; echo a > "$C/Assets/A/a.cs"; gi "$C" add -A; gi "$C" commit -qm "feat(ui): a"
C1=$(git -C "$C" rev-parse HEAD); echo b > "$C/Assets/B/b.cs"; gi "$C" add -A; gi "$C" commit -qm "feat(ui): b"; C2=$(git -C "$C" rev-parse HEAD)
v() { python3 -B "$P" verdict "$G" "$@" >/dev/null || echo "verdict failed: $*"; }
expect "no verdicts yet: blockers name review and QA" 1 "BLOCKER gw: no review verdict" gate "$G"
expect "verdict rejects an unknown state" 2 "--state must be one of" verdict "$G" --task gw --phase review --sha "$SG" --by codex --state GREEN
expect "verdict rejects a SHA that is not a commit of the repo" 2 "is not a commit of repo srv" verdict "$G" --task gw --phase review --sha deadbeef1 --by codex --state PASS
expect "review verdicts are per task" 2 "review verdicts are per task" verdict "$G" --task integration:srv --phase review --sha "$SG" --by codex --state PASS
expect "per-task qa verdict of a worktree repo is recorded (the task lead's QA)" 0 "recorded qa PASS for gw" verdict "$G" --task gw --phase qa --sha "$SG" --by codex --state PASS
expect "a per-task qa verdict does not replace the integration QA" 1 "BLOCKER integration:srv: no qa verdict" gate "$G"
v --task gw --phase review --sha "$SG" --by claude --state PASS
expect "same-model review blocks" 1 "BLOCKER gw: reviewed by claude, cross-model review needs codex" gate "$G"
expect "same-model review accepted only with --allow-same-model" 1 "NOTE    gw: review SAME_MODEL \(claude\) accepted" gate "$G" --allow-same-model
v --task gw --phase review --sha "$SG" --by codex --state PASS
v --task c1 --phase review --sha "$C1" --by codex --state PASS
v --task c2 --phase review --sha "$C2" --by claude --state PASS
v --task integration:srv --phase qa --sha "$SG" --by codex --state PASS
v --task integration:cli --phase qa --sha "$C2" --by codex --state PASS
# subtask reviews and per-candidate records never replace the task review the gate reads
VD="$RPG_FACTORY_STATE_DIR/pipeline/demo"
expect "verdict --subtask records the subtask's own review" 0 "recorded review FAIL for gw subtask s2 at .*gw@s2__review.json" verdict "$G" --task gw --phase review --sha "$SG" --by claude --state FAIL --subtask s2
expect "a non-pair task review at the reviewed SHA keeps the pair's record" 0 "kept the codex review of gw .*kept per candidate only" verdict "$G" --task gw --phase review --sha "$SG" --by claude --state FAIL
if jq -e '.by == "codex" and .state == "PASS"' "$VD/gw__review.json" >/dev/null && jq -e '.subtask == "s2" and .state == "FAIL"' "$VD/gw@s2__review.json" >/dev/null \
   && [ -f "$VD/gw__review__${SG:0:12}__codex.json" ] && [ -f "$VD/gw__review__${SG:0:12}__claude.json" ] && [ -f "$VD/gw@s2__review__${SG:0:12}__claude.json" ]
then pass=$((pass + 1)); echo "PASS  verdict --subtask never overwrites the task review; every verdict is kept per candidate"
else fail=$((fail + 1)); echo "FAIL  verdict records"; ls "$VD" | sed 's/^/      /'; fi
expect "--subtask goes with a plan task" 2 "--subtask is the id of a subtask" verdict "$G" --task integration:srv --phase qa --sha "$SG" --by codex --state PASS --subtask s2
expect "Unity tasks need their own QA, one after another" 1 "BLOCKER c1: no qa verdict" gate "$G"
v --task c1 --phase qa --sha "$C1" --by codex --state PASS
v --task c2 --phase qa --sha "$C1" --by claude --state PASS
expect "per-task QA on a commit without the reviewed one blocks" 1 "BLOCKER c2: QA ran on .* does not contain the reviewed commit" gate "$G"
v --task c2 --phase qa --sha "$C2" --by claude --state PASS
# every task and integration verdict PASS, but the current subtask s2 review FAIL still blocks gate and status
expect "a current subtask review FAIL blocks the gate: NOT_READY" 1 "BLOCKER gw: subtask s2 review FAIL at .* by claude" gate "$G"
expect "status names the subtask FAIL and starts the task lead" 0 "note: subtask s2 review FAIL" status "$G"
refute "status offers no gate while a subtask FAIL is open" "^Next: .* gate " status "$G"
python3 -B "$P" verdict "$G" --task gw --phase qa --sha "$SG" --by codex --state FAIL --subtask s3 >/dev/null
expect "a subtask QA FAIL blocks the gate" 1 "BLOCKER gw: subtask s3 qa FAIL" gate "$G"
# verdict file names: task "a__sub-b" and subtask b of task a never share a file (the old <task>__sub-<id> did)
X=$(plan coll "{\"schema\":\"rpg-factory.pipeline-plan/1\",\"id\":\"coll\",\"title\":\"Coll\",\"topic\":\"feat/core/coll\",
 \"repos\":{\"srv\":{\"path\":\"ws/rpg-mmo-server\",\"base\":\"develop\"}},\"tasks\":[
 {\"id\":\"a\",\"repo\":\"srv\",\"objective\":\"o\",\"paths\":[\"ca/\"],\"acceptance\":[\"a\"]},
 {\"id\":\"a__sub-b\",\"repo\":\"srv\",\"objective\":\"o\",\"paths\":[\"cb/\"],\"acceptance\":[\"a\"]}]}")
CVD="$RPG_FACTORY_STATE_DIR/pipeline/coll"
git -C "$S" branch -q feat/core/coll "$SG"
python3 -B "$P" verdict "$X" --task a --phase review --sha "$SG" --by claude --state FAIL --subtask b >/dev/null
python3 -B "$P" verdict "$X" --task a__sub-b --phase review --sha "$SG" --by codex --state PASS >/dev/null
if jq -e '.task == "a" and .subtask == "b" and .state == "FAIL"' "$CVD/a@b__review.json" >/dev/null    && jq -e '.task == "a__sub-b" and .state == "PASS" and (has("subtask") | not)' "$CVD/a__sub-b__review.json" >/dev/null    && [ -f "$CVD/a@b__review__${SG:0:12}__claude.json" ] && [ -f "$CVD/a__sub-b__review__${SG:0:12}__codex.json" ]
then pass=$((pass + 1)); echo "PASS  task a__sub-b and subtask b of task a keep their own verdict files"
else fail=$((fail + 1)); echo "FAIL  verdict file collision"; ls "$CVD" | sed 's/^/      /'; fi
expect "the subtask FAIL blocks its own task a" 1 "BLOCKER a: subtask b review FAIL" gate "$X" --no-run-checks
refute "task a__sub-b is not blocked by subtask b of task a" "BLOCKER a__sub-b: subtask|a__sub-b: no review verdict" gate "$X" --no-run-checks
# an older <task>__sub-<id> record still counts for its own task and subtask
python3 -c 'import json,sys; r=json.load(open(sys.argv[1],encoding="utf-8")); r.update(subtask="c",state="FAIL"); json.dump(r,open(sys.argv[2],"w",encoding="utf-8"))' "$CVD/a@b__review.json" "$CVD/a__sub-c__review.json"
expect "a legacy subtask record of task a still blocks it" 1 "BLOCKER a: subtask c review FAIL" gate "$X" --no-run-checks
python3 -B "$P" verdict "$X" --task a --phase review --sha "$SG" --by codex --state PASS --subtask c >/dev/null
refute "a new-style subtask PASS supersedes the legacy FAIL for that phase" "subtask c review FAIL" gate "$X" --no-run-checks
# Other phases retain their legacy evidence until that phase has a new-style record too.
python3 -c 'import json,sys; r=json.load(open(sys.argv[1],encoding="utf-8")); r["phase"]="qa"; json.dump(r,open(sys.argv[2],"w",encoding="utf-8"))' "$CVD/a__sub-c__review.json" "$CVD/a__sub-c__qa.json"
expect "a new-style review does not supersede a legacy QA FAIL" 1 "BLOCKER a: subtask c qa FAIL" gate "$X" --no-run-checks
v --task gw --phase review --sha "$SG" --by claude --state PASS --subtask s2
v --task gw --phase qa --sha "$SG" --by codex --state PASS --subtask s3
# late results: a PASS on an older candidate (SG~1) never resolves a FAIL on the newer SG; a PASS on SG resolves it, and
# a late FAIL on the older candidate then changes nothing
SA=$(git -C "$S" rev-parse "$SG~1")
v --task gw --phase review --sha "$SG" --by claude --state FAIL --subtask s4
v --task gw --phase review --sha "$SA" --by claude --state PASS --subtask s4
expect "a late subtask PASS on an older candidate keeps the newer FAIL: NOT_READY" 1 "BLOCKER gw: subtask s4 review FAIL at ${SG:0:10} by claude" gate "$G"
expect "status keeps the newer subtask FAIL after a late older PASS" 0 "note: subtask s4 review FAIL at ${SG:0:10}" status "$G"
v --task gw --phase review --sha "$SG" --by claude --state PASS --subtask s4
v --task gw --phase review --sha "$SA" --by claude --state FAIL --subtask s4
refute "a late subtask FAIL on an older candidate does not reopen the newer PASS" "subtask s4" gate "$G"
# a fix left on an unmerged child branch: its PASS on a descendant of the integration HEAD resolves nothing
SC=$(git -C "$S" commit-tree "$SG^{tree}" -p "$SG" -m "fix(gateway): child"); git -C "$S" branch -q gw-child-fix "$SC"
v --task gw --phase review --sha "$SG" --by claude --state FAIL --subtask s5
v --task gw --phase review --sha "$SC" --by claude --state PASS --subtask s5
expect "a subtask PASS on an unmerged child commit keeps the FAIL on the integration HEAD: NOT_READY" 1 "BLOCKER gw: subtask s5 review FAIL at ${SG:0:10} by claude" gate "$G"
expect "status keeps the subtask FAIL while its fix is on an unmerged child" 0 "note: subtask s5 review FAIL at ${SG:0:10}" status "$G"
git -C "$S" branch -q -D gw-child-fix
v --task gw --phase review --sha "$SG" --by claude --state PASS --subtask s5
expect "all verdicts PASS on the integrated tree: READY_FOR_PR" 0 "^Gate: READY_FOR_PR" gate "$G"
expect "manual fallback for an available model is refused, naming what --fallback takes" 2 "--fallback names the paired reviewer that is unavailable, but codex is available now, so it cannot be claimed as unavailable \(did you mean the other agent: --fallback 'claude unavailable'\?\)\. Example: --fallback 'codex unavailable' --by claude" verdict "$G" --task gw --phase review --sha "$SG" --by claude --state PASS --fallback codex
COLUMNS=250 expect "verdict --help states that --fallback names the unavailable paired reviewer, not the replacement" 0 "the paired reviewer that was unavailable \(not the replacement that reviewed\)" verdict --help
expect "refused fallback leaves paired evidence intact" 0 "^Gate: READY_FOR_PR" gate "$G"
expect "mark codex down after its implementation was reviewed" 0 "MODEL_UNAVAILABLE" agents "$G" --down codex --reason 401
expect "cross-model review survives implementer becoming unavailable" 0 "^Gate: READY_FOR_PR" gate "$G"
expect "clear codex runtime failure" 0 "codex: available" agents "$G" --up codex
# a fallback is stamped from the review dispatch of that candidate; with no dispatch and no --fallback it comes from the
# plan's own routing (the paired reviewer unavailable for the plan now), recorded with its source and reason
RPG_FACTORY_AGENTS=claude v --task c1 --phase review --sha "$C1" --by claude --state PASS
if jq -e '.fallback == "codex unavailable" and .fallback_source == "plan routing" and (.note | contains("codex unavailable per plan routing"))' "$VD/c1__review__${C1:0:12}__claude.json" >/dev/null; then pass=$((pass + 1)); echo "PASS  single claude verdict without a fallback review dispatch stamps the plan-routing fallback"
else fail=$((fail + 1)); echo "FAIL  single claude verdict without a fallback review dispatch stamps the plan-routing fallback"; cat "$VD/c1__review__${C1:0:12}__claude.json"; fi
# a review dispatch at this SHA that was NOT a fallback (codex available then) decides alone: codex marked down afterwards
# never turns the implementer's same-model verdict into a plan-routing fallback, so the gate keeps the cross-model blocker
python3 -B "$P" dispatch "$G" --task c1 --phase review --sha "$C1" --runner orca >/dev/null 2>&1 || echo "dispatch failed: c1 review at $C1"
expect "mark codex down after a non-fallback review dispatch" 0 "MODEL_UNAVAILABLE" agents "$G" --down codex --reason 401
v --task c1 --phase review --sha "$C1" --by claude --state PASS
if jq -e 'has("fallback") | not' "$VD/c1__review__${C1:0:12}__claude.json" >/dev/null && jq -e 'has("fallback_source") | not' "$VD/c1__review.json" >/dev/null; then pass=$((pass + 1)); echo "PASS  a same-model verdict after a non-fallback review dispatch gets no plan-routing fallback"
else fail=$((fail + 1)); echo "FAIL  a same-model verdict after a non-fallback review dispatch gets no plan-routing fallback"; cat "$VD/c1__review__${C1:0:12}__claude.json"; fi
expect "the gate keeps the cross-model blocker for that same-model verdict" 1 "BLOCKER c1: reviewed by claude, cross-model review needs codex" gate "$G"
expect "clear the codex runtime failure again" 0 "codex: available" agents "$G" --up codex
# dr <task> <sha>: dispatch the review (records the reviewer and any fallback); gw joins a temporary task worktree
dr() {
  if [ "$1" = gw ]; then gi "$S" worktree add -q -b feat/core/demo-gw "$TMP/gate-gw" "$2"; fi
  python3 -B "$P" dispatch "$G" --task "$1" --phase review --sha "$2" --runner orca >/dev/null 2>&1 || echo "dispatch failed: $*"
  if [ "$1" = gw ]; then gi "$S" worktree remove --force "$TMP/gate-gw"; gi "$S" branch -q -D feat/core/demo-gw; fi
}
RPG_FACTORY_AGENTS=claude dr gw "$SG"; RPG_FACTORY_AGENTS=claude dr c1 "$C1"; RPG_FACTORY_AGENTS=claude dr c2 "$C2"
RPG_FACTORY_AGENTS=claude expect "single claude records the dispatched fallback" 0 "recorded review PASS" verdict "$G" --task gw --phase review --sha "$SG" --by claude --state PASS
RPG_FACTORY_AGENTS=claude v --task c1 --phase review --sha "$C1" --by claude --state PASS
RPG_FACTORY_AGENTS=claude v --task c2 --phase review --sha "$C2" --by claude --state PASS
RPG_FACTORY_AGENTS=claude expect "single claude fallback gate accepted" 0 "SAME_MODEL \(fallback: codex unavailable\)" gate "$G"
expect "fallback evidence stays SAME_MODEL when both models return" 0 "SAME_MODEL \(fallback: codex unavailable\)" gate "$G"
RPG_FACTORY_AGENTS=codex dr gw "$SG"; RPG_FACTORY_AGENTS=codex dr c1 "$C1"; RPG_FACTORY_AGENTS=codex dr c2 "$C2"
RPG_FACTORY_AGENTS=codex expect "single codex records the dispatched fallback" 0 "recorded review PASS" verdict "$G" --task gw --phase review --sha "$SG" --by codex --state PASS
RPG_FACTORY_AGENTS=codex v --task c1 --phase review --sha "$C1" --by codex --state PASS
RPG_FACTORY_AGENTS=codex v --task c2 --phase review --sha "$C2" --by codex --state PASS
RPG_FACTORY_AGENTS=codex expect "single codex fallback gate accepted" 0 "SAME_MODEL \(fallback: claude unavailable\)" gate "$G"
v --task c1 --phase review --sha "$C1" --by codex --state PASS
v --task c2 --phase review --sha "$C2" --by claude --state PASS
expect "restore paired review" 0 "recorded review PASS" verdict "$G" --task gw --phase review --sha "$SG" --by codex --state PASS
# start from no gw review and no gw QA: only `verdict --phase verify` may satisfy the gate, and it must record both
rm -f "$VD/gw__review.json" "$VD/gw__qa.json"
expect "without a gw review and QA the gate blocks" 1 "BLOCKER gw:" gate "$G"
expect "verify FAIL names where it failed" 2 "needs --failed-at review" verdict "$G" --task gw --phase verify --sha "$SG" --by codex --state FAIL
expect "verify --failed-at review records the review FAIL" 0 "recorded review FAIL" verdict "$G" --task gw --phase verify --sha "$SG" --by codex --state FAIL --failed-at review
if jq -e '.state == "FAIL"' "$VD/gw__review.json" >/dev/null && [ ! -e "$VD/gw__qa.json" ]; then pass=$((pass + 1)); echo "PASS  a review-only verify FAIL writes no QA record (QA stays NOT_RUN)"
else fail=$((fail + 1)); echo "FAIL  a review-only verify FAIL writes no QA record (QA stays NOT_RUN)"; fi
expect "verify records review and QA" 0 "recorded review PASS" verdict "$G" --task gw --phase verify --sha "$SG" --by codex --state PASS
if jq -e '.state == "PASS" and .by == "codex"' "$VD/gw__review.json" >/dev/null && jq -e '.state == "PASS" and .by == "codex"' "$VD/gw__qa.json" >/dev/null; then pass=$((pass + 1)); echo "PASS  verify wrote both the review and the QA record"
else fail=$((fail + 1)); echo "FAIL  verify wrote both the review and the QA record"; fi
expect "verify satisfies the gate" 0 "^Gate: READY_FOR_PR" gate "$G"
expect "mark model down" 0 "MODEL_UNAVAILABLE: revoked" agents "$G" --down codex --reason revoked
expect "restore model availability" 0 "codex: available" agents "$G" --up codex

expect "READY prints the PR command against the base branch" 0 "gh pr create --base develop --head feat/core/demo" gate "$G"
expect "READY prints the CI merge gate" 0 "gh pr checks <pr> --watch" gate "$G"
cp "$G" "$TMP/gate.bak"; sed -i 's/"objective":"o","paths":\["backend/"objective":"changed","paths":["backend/' "$G"
expect "a changed task in the plan makes its verdicts STALE" 1 "gw: review verdict is STALE - the plan" gate "$G"
cp "$TMP/gate.bak" "$G"
git -C "$C" worktree add -q "$TMP/client-wt" -b feat/core/demo-c1 2>/dev/null
expect "a pipeline worktree of the Unity project blocks" 1 "no-worktree repo has pipeline worktrees" gate "$G"
# worktree_waivers: the waived path is a note, not a blocker; any other pipeline worktree of the repo still blocks
WV=$(plan gate-wv "$(sed "s#\"repos\":{#\"worktree_waivers\":[{\"repo\":\"cli\",\"path\":\"client-wt\",\"owner\":\"cuong\",\"date\":\"2026-12-26\",\"reason\":\"one linked worktree by owner decision\"}],\"repos\":{#" "$G")")
expect "a waived worktree of the Unity project is no blocker" 0 "^Gate: READY_FOR_PR" gate "$WV"
expect "the waived worktree is noted with owner, date and reason" 0 "cli: worktree .*client-wt waived by cuong on 2026-12-26: one linked worktree by owner decision" gate "$WV"
refute "a waived worktree prints no blocker" "no-worktree repo has pipeline worktrees" gate "$WV"
git -C "$C" worktree add -q "$TMP/client-wt2" -b feat/core/demo-c2 2>/dev/null
expect "a second, unwaived worktree of the waived repo still blocks" 1 "BLOCKER cli: no-worktree repo has pipeline worktrees .*client-wt2" gate "$WV"
refute "the blocker names only the unwaived worktree" "has pipeline worktrees [^(]*client-wt[ ,(]" gate "$WV"
git -C "$C" worktree remove "$TMP/client-wt2"; git -C "$C" branch -q -D feat/core/demo-c2
git -C "$C" worktree remove "$TMP/client-wt"; git -C "$C" branch -q -D feat/core/demo-c1
echo s > "$S/stray.txt"; gi "$S" add stray.txt; gi "$S" commit -qm "chore: stray"
expect "a change outside every owned path blocks" 1 "BLOCKER srv: changes outside every task's owned paths: stray.txt" gate "$G"
gi "$S" rm -q stray.txt; gi "$S" commit -qm "chore: drop stray"
echo y >> "$S/backend/gateway/a.go"; gi "$S" commit -qam "fix(gateway): after review"
expect "a change to owned paths after review makes it STALE" 1 "BLOCKER gw: review is STALE" gate "$G"
expect "and the QA on the old HEAD is STALE" 1 "BLOCKER srv: QA is STALE" gate "$G"
echo dirty > "$S/untracked.txt"
expect "an unclean integration tree blocks" 1 "integration tree .* has uncommitted changes" gate "$G"
rm "$S/untracked.txt"
SG2=$(git -C "$S" rev-parse HEAD)
v --task gw --phase review --sha "$SG2" --by codex --state PASS
v --task gw --phase review --sha "$SG2" --by claude --state PASS --subtask s2
v --task integration:srv --phase qa --sha "$SG2" --by codex --state PASS
N=$(plan none "$(sed 's/"deliver":"pr"/"deliver":"none"/' "$G")")
expect "deliver none: READY but no push or PR command" 0 "deliver is not .pr.: stop here" gate "$N"
refute "deliver none prints no gh pr create" "gh pr create" gate "$N"
R=$(plan reg "{$(sed 's/"id":"demo"/"id":"reg"/' <<<"$HEAD"),\"tasks\":[{\"id\":\"gw\",\"repo\":\"server\",\"objective\":\"o\",\"paths\":[\"backend/gateway/\"],\"acceptance\":[\"a\"]}]}")
python3 -B "$P" verdict "$R" --task gw --phase review --sha "$SG2" --by codex --state PASS >/dev/null
python3 -B "$P" verdict "$R" --task integration:server --phase qa --sha "$SG2" --by codex --state PASS >/dev/null
expect "--no-run-checks never delivers: UNVERIFIED" 1 "^Gate: UNVERIFIED" gate "$R" --no-run-checks
refute "UNVERIFIED prints no gh pr create" "gh pr create" gate "$R" --no-run-checks

case_end verdict-gate
fi

if has_case cleanup; then
case_start
echo "-- cleanup"
expect "before merge the integration branch remains" 0 "^Cleanup: CLEAN" cleanup "$G"
refute "before merge no integration branch deletion" "branch -d feat/core/demo($| )" cleanup "$G"
expect "no worktree or task branch left: CLEAN" 0 "^Cleanup: CLEAN" cleanup "$G"
git -C "$S" worktree add -q "$TMP/srv-gw" -b feat/core/demo-gw "$SG" 2>/dev/null
expect "an integrated task worktree is LEFTOVER with its remove command" 1 "git -C .* worktree remove .*srv-gw" cleanup "$G"
expect "and its merged branch is deleted with -d" 1 "branch -d feat/core/demo-gw" cleanup "$G"
expect "every run reminds to release worker sessions" 1 "orca orchestration worker-release --dispatch" cleanup "$G"
echo dirty > "$TMP/srv-gw/wip.txt"
expect "a worktree with uncommitted work is kept and named" 1 "KEPT  srv: worktree .* has uncommitted changes" cleanup "$G"
rm "$TMP/srv-gw/wip.txt"; git -C "$S" worktree remove "$TMP/srv-gw"; git -C "$S" branch -q -d feat/core/demo-gw
# an owned branch: `<task branch>-...` is the plan's (Lineage.owns), unlike a `<topic>-x` branch of another plan
gi "$S" branch feat/core/demo-gw-x develop; gi "$S" checkout -q feat/core/demo-gw-x; echo z > "$S/z.txt"; gi "$S" add z.txt; gi "$S" commit -qm z; gi "$S" checkout -q feat/core/demo
expect "an unintegrated task branch is kept, not deleted" 1 "KEPT  srv: branch feat/core/demo-gw-x is not in feat/core/demo" cleanup "$G"
refute "an unintegrated task branch gets no branch -d" "branch -d feat/core/demo-gw-x" cleanup "$G"
gi "$S" branch -q -D feat/core/demo-gw-x
expect "after removal: CLEAN" 0 "^Cleanup: CLEAN" cleanup "$G"
# a <topic>-* branch the plan does not own (Lineage.owns false: another plan whose topic extends this one) is not this
# plan's leftover, as in status: neither its worktree nor its (merged) branch is listed or offered for removal
git -C "$S" worktree add -q "$TMP/srv-v2" -b feat/core/demo-v2 "$SG" 2>/dev/null
gi "$S" branch feat/core/demo-v3 "$SG"
expect "cleanup: a <topic>-v2 worktree and a <topic>-v3 branch of another plan are not leftovers" 0 "^Cleanup: CLEAN" cleanup "$G"
refute "cleanup: a branch the plan does not own is never named" "demo-v[23]" cleanup "$G"
python3 -B "$P" status --json "$G" > "$TMP/status-foreign.json" 2>&1
if jq -e '[.. | strings | select(test("demo-v[23]"))] | length == 0' "$TMP/status-foreign.json" >/dev/null
then pass=$((pass + 1)); echo "PASS  status does not name a branch the plan does not own either (the same ownership)"
else fail=$((fail + 1)); echo "FAIL  status names a branch the plan does not own"; head -c 1500 "$TMP/status-foreign.json"; fi
git -C "$S" worktree remove "$TMP/srv-v2"; git -C "$S" branch -q -D feat/core/demo-v2 feat/core/demo-v3
# the integration checkout's own Orca child (`<topic>--qa-<sha7>`, dispatch --task integration:<repo> --phase qa) is the
# plan's: a merged one with no worktree is listed and deleted with -d, a prunable record of one is reported; a
# `<topic>-v2` branch beside it stays unnamed (Lineage.owns: `<topic>--...` yes, `<topic>-...` no)
gi "$S" branch feat/core/demo--qa-abc1234 "$SG"
gi "$S" branch feat/core/demo-v2 "$SG"
expect "cleanup: a merged <topic>--qa-<sha7> branch without a worktree is a leftover" 1 "^Cleanup: LEFTOVER" cleanup "$G"
expect "cleanup: that branch is deleted with git branch -d" 1 "branch -d feat/core/demo--qa-abc1234" cleanup "$G"
refute "cleanup: <topic>-v2 stays unnamed beside the QA child" "demo-v2" cleanup "$G"
gi "$S" branch -q -D feat/core/demo--qa-abc1234
git -C "$S" worktree add -q "$TMP/srv-qa" -b feat/core/demo--qa-abc1234 "$SG" 2>/dev/null
rm -rf "$TMP/srv-qa"
expect "cleanup: a prunable <topic>--qa-<sha7> worktree record is reported" 1 "KEPT  srv: LEFTOVER worktree record .*srv-qa .*feat/core/demo--qa-abc1234.* is prunable" cleanup "$G"
expect "cleanup: the prunable QA record gets git worktree prune" 1 "^  git -C .* worktree prune$" cleanup "$G"
refute "cleanup: <topic>-v2 stays unnamed beside the prunable QA record" "demo-v2" cleanup "$G"
git -C "$S" worktree prune; gi "$S" branch -q -D feat/core/demo--qa-abc1234 feat/core/demo-v2
expect "cleanup: after the QA child and <topic>-v2 are removed: CLEAN" 0 "^Cleanup: CLEAN" cleanup "$G"
# a leftover Orca child of the task worktree (branch and directory <task branch>--<subtask>): status and cleanup name it
git -C "$S" worktree add -q "$TMP/srv-gw" -b feat/core/demo-gw "$SG" 2>/dev/null
git -C "$S" worktree add -q "$TMP/feat-core-demo-gw--s2" -b feat/core/demo-gw--s2 feat/core/demo-gw 2>/dev/null
echo c > "$TMP/feat-core-demo-gw--s2/backend/gateway/c.go"; gi "$TMP/feat-core-demo-gw--s2" add backend/gateway/c.go; gi "$TMP/feat-core-demo-gw--s2" commit -qm "feat(gateway): c"
expect "cleanup lists a leftover child as a child of its task" 1 "KEPT  srv: child of gw: leftover child worktree .*feat-core-demo-gw--s2 \(feat/core/demo-gw--s2\): merge it into feat/core/demo-gw" cleanup "$G"
refute "an unmerged child gets no remove command" "^  orca worktree rm .*--s2" cleanup "$G"
python3 -B "$P" status --json "$G" > "$TMP/status-child.json" 2>&1
if jq -e '(.tasks[] | select(.id == "gw") | .children) as $c | ($c | length) == 1 and ($c[0].branch == "feat/core/demo-gw--s2") and ($c[0].merged == false)' "$TMP/status-child.json" >/dev/null \
   && jq -e '.tasks[] | select(.id == "gw") | any(.notes[]; test("leftover child worktree .*--s2.*orca worktree rm --worktree"))' "$TMP/status-child.json" >/dev/null
then pass=$((pass + 1)); echo "PASS  status lists the leftover child with a note"
else fail=$((fail + 1)); echo "FAIL  status children"; head -c 1500 "$TMP/status-child.json"; fi
if python3 - "$ROOT" "$TMP/status-child.json" <<'PY'
import importlib.util, json, sys
spec = importlib.util.spec_from_file_location("lint", sys.argv[1] + "/scripts/checks/artifact-lint.py")
m = importlib.util.module_from_spec(spec); spec.loader.exec_module(m)
schema = json.load(open(sys.argv[1] + "/docs/schemas/pipeline-status.schema.json", encoding="utf-8"))
assert not m.schema_errors(json.load(open(sys.argv[2], encoding="utf-8")), schema, schema)
PY
then pass=$((pass + 1)); echo "PASS  status --json with children matches the status schema"
else fail=$((fail + 1)); echo "FAIL  status --json children schema"; fi
gi "$TMP/srv-gw" merge -q --no-ff feat/core/demo-gw--s2 -m "merge s2"
expect "a merged child gets its orca worktree rm command" 1 "^  orca worktree rm --worktree '?path:[^ ]*feat-core-demo-gw--s2'?$" cleanup "$G"
echo wip > "$TMP/feat-core-demo-gw--s2/wip.txt"
expect "a merged child with uncommitted work is kept and named" 1 "KEPT  srv: child of gw: .*feat-core-demo-gw--s2 has uncommitted changes - not removed" cleanup "$G"
refute "a dirty child gets no remove command" "orca worktree rm .*--s2" cleanup "$G"
rm "$TMP/feat-core-demo-gw--s2/wip.txt"
cp "$TMP/feat-core-demo-gw--s2/.git" "$TMP/s2-gitfile"; echo "gitdir: $TMP/nowhere" > "$TMP/feat-core-demo-gw--s2/.git"
expect "a child whose git status fails is kept and named" 1 "KEPT  srv: child of gw: .git status. failed in .*feat-core-demo-gw--s2 - not removed" cleanup "$G"
refute "a child whose git status fails gets no remove command" "orca worktree rm .*--s2" cleanup "$G"
cp "$TMP/s2-gitfile" "$TMP/feat-core-demo-gw--s2/.git"
git -C "$S" worktree remove "$TMP/feat-core-demo-gw--s2"; git -C "$S" worktree remove "$TMP/srv-gw"
git -C "$S" branch -q -D feat/core/demo-gw--s2 feat/core/demo-gw
expect "child and task worktree removed: CLEAN" 0 "^Cleanup: CLEAN" cleanup "$G"
specs="$RPG_FACTORY_STATE_DIR/pipeline/demo/specs"; n=$(ls "$specs"/*.md 2>/dev/null | wc -l)
expect "cleanup names the plan's dispatch specs as kept state, still CLEAN" 0 "STATE $n spec file\(s\) in .*demo.specs .*delete by hand" cleanup "$G"
if [ "$n" -gt 0 ] && [ "$(ls "$specs"/*.md | wc -l)" = "$n" ]; then pass=$((pass + 1)); echo "PASS  cleanup never deletes the spec files"
else fail=$((fail + 1)); echo "FAIL  cleanup spec files ($n before)"; fi

case_end cleanup
fi

if has_case settled-workers; then
case_start
echo "-- cleanup and status: settled Orca workers that are not released"
# a fake `orca` first on PATH: worker-list prints $FAKE_ORCA_JSON (page 2 when --cursor is given), worktree list
# prints $FAKE_ORCA_WT (when set; only from the $FAKE_ORCA_WT_FROM-th call and before the $FAKE_ORCA_WT_UNTIL-th, calls
# counted in $FAKE_ORCA_WT.count, else an empty list), orchestration task-list prints $FAKE_ORCA_TASKS (exit 1 when
# unset), `error` exits 1,
# `garbage` prints no JSON; every call is logged so the tests can prove only worker-list ran
FB="$TMP/fakebin"; mkdir -p "$FB"
cat > "$FB/fake_orca.py" <<'PY'
import json, os, sys
with open(os.environ["FAKE_ORCA_LOG"], "a", encoding="utf-8") as fh:
    fh.write(" ".join(sys.argv[1:]) + "\n")
mode = os.environ.get("FAKE_ORCA_MODE", "list")
if sys.argv[1:3] == ["status", "--json"]:
    reachable = os.environ.get("FAKE_ORCA_REACHABLE", "true") == "true"
    print(json.dumps({"ok": True, "result": {"runtime": {"reachable": reachable}}})); sys.exit(0)
if sys.argv[1:3] == ["worktree", "list"] and mode != "error" and os.environ.get("FAKE_ORCA_WT"):
    count = os.environ["FAKE_ORCA_WT"] + ".count"
    n = (int(open(count).read() or 0) if os.path.exists(count) else 0) + 1
    open(count, "w").write(str(n))
    if not int(os.environ.get("FAKE_ORCA_WT_FROM") or 1) <= n < int(os.environ.get("FAKE_ORCA_WT_UNTIL") or n + 1):
        print(json.dumps({"ok": True, "result": {"worktrees": []}})); sys.exit(0)
    print(open(os.environ["FAKE_ORCA_WT"], encoding="utf-8").read()); sys.exit(0)
if sys.argv[1:3] == ["repo", "list"] and mode != "error" and os.environ.get("FAKE_ORCA_REPOS"):
    print(open(os.environ["FAKE_ORCA_REPOS"], encoding="utf-8").read()); sys.exit(0)
if sys.argv[1:3] == ["terminal", "list"] and mode != "error" and os.environ.get("FAKE_ORCA_TERMS"):
    print(open(os.environ["FAKE_ORCA_TERMS"], encoding="utf-8").read()); sys.exit(0)
if sys.argv[1:3] == ["orchestration", "check"] and mode != "error" and os.environ.get("FAKE_ORCA_CHECK"):
    print(open(os.environ["FAKE_ORCA_CHECK"], encoding="utf-8").read()); sys.exit(0)
if sys.argv[1:3] == ["orchestration", "task-list"] and mode != "error" and os.environ.get("FAKE_ORCA_TASKS"):
    print(open(os.environ["FAKE_ORCA_TASKS"], encoding="utf-8").read()); sys.exit(0)
if sys.argv[1:3] != ["orchestration", "worker-list"] or mode == "error":
    print("error: run not found", file=sys.stderr); sys.exit(1)
if mode in ("no_full", "no_full_json") and "--full" in sys.argv:
    if mode == "no_full_json":
        print(json.dumps({"ok": False, "error": "Unknown flag --full"}))
    else:
        print("Unknown flag --full", file=sys.stderr)
    sys.exit(1)
if mode == "garbage":
    print("not json"); sys.exit(0)
src = os.environ["FAKE_ORCA_JSON"] + (".page2" if "--cursor" in sys.argv else "")
print(json.dumps(json.load(open(src, encoding="utf-8"))))
PY
PYEXE=$(python3 -c 'import sys; print(sys.executable)')
if [ -n "$RPGF_WINDOWS" ]; then printf '@"%s" "%%~dp0fake_orca.py" %%*\r\n' "$PYEXE" > "$FB/orca.cmd"
else printf '#!/bin/sh\nexec "%s" "$(dirname "$0")/fake_orca.py" "$@"\n' "$PYEXE" > "$FB/orca"; chmod +x "$FB/orca"; fi
export FAKE_ORCA_LOG="$TMP/orca.log" FAKE_ORCA_JSON="$TMP/workers.json"
# w <dispatch> <workerState> <terminalState> <stage detail> [releaseRequestedAt]: one worker-list row
w() { jq -nc --arg d "$1" --arg ws "$2" --arg t "$3" --arg st "$4" --arg rq "${5:-}" '{dispatchId:$d,runId:"run_T",workerState:$ws,
  dispatchStatus:(if $ws=="running" then "dispatched" else "completed" end),terminalState:$t,
  resource:{releaseState:$t,releaseRequestedAt:(if $rq=="" then null else $rq end),
  retainedReason:(if $t=="retained" then "user_takeover" else null end)},projection:{stage:{detail:$st}}}'; }
jq -n --argjson a "$(w ctx_rel succeeded released settled 2026-11-05)" --argjson b "$(w ctx_ret succeeded retained settled)" \
  --argjson c "$(w ctx_run running active running)" --argjson d "$(w ctx_live succeeded active settled)" \
  '{ok:true,result:{workers:[$a,$b,$c,$d],page:{hasMore:true,nextCursor:"c2"},scope:{run:"run_T"}}}' > "$FAKE_ORCA_JSON"
jq -n --argjson e "$(w ctx_pend failed release_pending settled 2026-11-06)" --argjson f "$(w ctx_recl failed reclaimable settled)" \
  '{ok:true,result:{workers:[$e,$f],page:{hasMore:false,nextCursor:null}}}' > "$FAKE_ORCA_JSON.page2"
GO=$(plan gate-orca "$(sed 's/"id":"gw","repo":"srv"/"id":"gw","repo":"srv","orca_run":"run:run_T"/' "$G")")
fpath="$(path_entry "$FB"):$PATH"
# opath <name> <rc> <pattern> <args...> / oref <name> <pattern> <args...>: expect / refute with the fake orca first on PATH
opath() { local n="$1" rc="$2" pat="$3"; shift 3; PATH="$fpath" expect "$n" "$rc" "$pat" "$@"; }
oref() { local n="$1" pat="$2"; shift 2; PATH="$fpath" refute "$n" "$pat" "$@"; }
expect "a plan task's orca_run is valid" 0 "^OK" validate "$GO"
X=$(plan orca-bad "$(sed 's/"id":"gw","repo":"srv"/"id":"gw","repo":"srv","orca_run":""/' "$G")")
expect "an empty orca_run is an error" 1 "task gw: .orca_run. must be the task lead's Orca Run id" validate "$X"
if [ "$(python3 -B "$P" status --json "$G" | jq -c .tasks)" = "$(PATH="$fpath" python3 -B "$P" status --json "$GO" 2>/dev/null | jq -c .tasks)" ]
then pass=$((pass + 1)); echo "PASS  orca_run is not part of the verdict fingerprint (same task phases)"
else fail=$((fail + 1)); echo "FAIL  orca_run changed the task status"; fi
: > "$FAKE_ORCA_LOG"
opath "settled unreleased workers make cleanup LEFTOVER" 1 "^Cleanup: LEFTOVER" cleanup "$GO"
opath "a settled retained worker gets its release command" 1 "^  orca orchestration worker-release --dispatch ctx_ret$" cleanup "$GO"
opath "a settled worker with a live terminal is unreleased" 1 "worker-release --dispatch ctx_live$" cleanup "$GO"
opath "the next page is read: a reclaimable failed worker" 1 "UNRELEASED ctx_recl \(failed, terminal reclaimable\)" cleanup "$GO"
opath "a pending release is named with its request time" 1 "UNRELEASED ctx_pend .*release requested at 2026-11-06" cleanup "$GO"
opath "the run line counts unreleased, released and running" 1 "WORKERS UNRELEASED  run run_T: 4 settled worker\(s\) not released, 1 released, 1 running" cleanup "$GO"
oref "a released worker is no finding" "dispatch ctx_rel( |$)" cleanup "$GO"
oref "a running worker is no finding" "dispatch ctx_run( |$)" cleanup "$GO"
opath "--orca-run names a Run for a plan without orca_run" 1 "worker-release --dispatch ctx_ret" cleanup "$G" --orca-run run_T
if grep -q -- "--run run_T " "$FAKE_ORCA_LOG" && ! grep -qvE "^(orchestration worker-list --run run_T --limit 100 --full --json( --cursor c2)?|worktree list --limit 10000 --json|orchestration check --run run_T --all --json)$" "$FAKE_ORCA_LOG"
then pass=$((pass + 1)); echo "PASS  only read-only worker-list and worktree list calls, run:<id> normalised"
else fail=$((fail + 1)); echo "FAIL  orca calls"; sed 's/^/      /' "$FAKE_ORCA_LOG" | head; fi
PATH="$fpath" python3 -B "$P" cleanup --json "$GO" > "$TMP/cleanup-orca.json" 2>&1
if jq -e '.state == "LEFTOVER" and (.workers[0].unreleased | length) == 4 and any(.left[]; . == "orca:ctx_ret")' "$TMP/cleanup-orca.json" >/dev/null
then pass=$((pass + 1)); echo "PASS  cleanup --json carries the workers"
else fail=$((fail + 1)); echo "FAIL  cleanup --json workers"; head -c 1500 "$TMP/cleanup-orca.json"; fi
opath "status lists unreleased workers" 0 "^Workers:   UNRELEASED ctx_ret" status "$GO"
# one status --json run (stdout and stderr apart) for the next three cases
PATH="$fpath" python3 -B "$P" status --json "$GO" > "$TMP/so.json" 2> "$TMP/se.txt"; rc=$?
if jq -e '.next[0] | test("worker-release --dispatch ctx_ret$")' "$TMP/so.json" >/dev/null
then pass=$((pass + 1)); echo "PASS  status --json puts the release commands first in next"
else fail=$((fail + 1)); echo "FAIL  status --json next"; fi
if [ $rc = 0 ] && jq -e '.next[0] | test("worker-release --dispatch ctx_ret$")' "$TMP/so.json" >/dev/null && grep -q "^Workers:   UNRELEASED ctx_ret" "$TMP/se.txt"
then pass=$((pass + 1)); echo "PASS  status --json: unreleased workers on stderr, release command in next, exit 0"
else fail=$((fail + 1)); echo "FAIL  status --json unreleased (rc $rc)"; head -5 "$TMP/se.txt"; fi
if python3 - "$ROOT" "$TMP/so.json" <<'PY'
import importlib.util, json, sys
spec = importlib.util.spec_from_file_location("lint", sys.argv[1] + "/scripts/checks/artifact-lint.py")
m = importlib.util.module_from_spec(spec); spec.loader.exec_module(m)
schema = json.load(open(sys.argv[1] + "/docs/schemas/pipeline-status.schema.json", encoding="utf-8"))
assert not m.schema_errors(json.load(open(sys.argv[2], encoding="utf-8")), schema, schema)
PY
then pass=$((pass + 1)); echo "PASS  status --json with workers still matches the status schema"
else fail=$((fail + 1)); echo "FAIL  status --json with workers schema"; fi
jq -n --argjson a "$(w ctx_rel succeeded released settled 2026-11-05)" --argjson c "$(w ctx_run running active running)" \
  '{ok:true,result:{workers:[$a,$c],page:{hasMore:false}}}' > "$FAKE_ORCA_JSON"
opath "every settled worker released: CLEAN" 0 "^Cleanup: CLEAN" cleanup "$GO"
opath "and the run line is OK" 0 "WORKERS OK  run run_T: 0 settled" cleanup "$GO"
# both row shapes of the real worker-list: the concise row (no --full: state, liveness, terminal, terminalState only) and
# the full row (workerState, dispatchStatus, resource, projection). Released is not UNRELEASED in either shape.
if grep -q -- "worker-list --run run_T --limit 100 --full --json" "$FAKE_ORCA_LOG"
then pass=$((pass + 1)); echo "PASS  worker-list is asked for --full rows"
else fail=$((fail + 1)); echo "FAIL  worker-list without --full"; sed 's/^/      /' "$FAKE_ORCA_LOG" | head -5; fi
cw() { jq -nc --arg d "$1" --arg s "$2" --arg t "$3" '{dispatchId:$d,taskId:"task_x",state:$s,liveness:"exited",terminal:"term_x",terminalState:$t,workspace:"w",host:"local"}'; }
# fw <dispatch> <ownershipState> <releaseState> <releaseCompletedAt|-> <projection resource state>: a settled full row
fw() { jq -nc --arg d "$1" --arg o "$2" --arg r "$3" --arg c "$4" --arg p "$5" '{dispatchId:$d,runId:"run_T",workerState:"succeeded",dispatchStatus:"completed",
  resource:{ownershipState:$o,releaseState:$r,retainedReason:null,releaseCompletedAt:(if $c=="-" then null else $c end)},
  projection:{stage:{worker:"succeeded",dispatch:"completed",detail:"settled"},resource:{state:$p}}}'; }
# aw <dispatch> <state> <reason>: a settled full row that never owned a terminal (live: ctx_24828b341e1e of run_386f601a03c7):
# resource, terminalState and the terminal handle are null, the projection says absent (not_materialized, or a failed terminal_create)
aw() { jq -nc --arg d "$1" --arg s "$2" --arg r "$3" '{dispatchId:$d,runId:"run_T",workerState:$s,dispatchStatus:(if $s=="failed" then "failed" else "completed" end),
  terminalState:null,agentTerminalHandle:null,resource:null,
  projection:{stage:{worker:$s,dispatch:"completed",detail:"settled"},resource:{state:"absent",reason:$r}}}'; }
jq -n --argjson a "$(cw ctx_c_rel succeeded released)" --argjson b "$(cw ctx_c_ret succeeded retained)" \
  --argjson c "$(cw ctx_c_act succeeded active)" --argjson d "$(cw ctx_c_run ready active)" \
  --argjson e "$(fw ctx_f_own released not_requested - owned)" --argjson f "$(fw ctx_f_done owned not_requested '2026-11-11 04:25:03' owned)" \
  --argjson g "$(fw ctx_f_proj owned not_requested - released)" --argjson h "$(fw ctx_f_ret external retained - retained)" \
  --argjson i "$(aw ctx_f_abs succeeded not_materialized)" --argjson j "$(aw ctx_f_tcf failed terminal_create_failed)" \
  '{ok:true,result:{workers:[$a,$b,$c,$d,$e,$f,$g,$h,$i,$j],page:{hasMore:false,nextCursor:null}}}' > "$FAKE_ORCA_JSON"
opath "concise and full rows: released ones are counted, the rest named" 1 "WORKERS UNRELEASED  run run_T: 3 settled worker\(s\) not released, 4 released, 1 running" cleanup "$GO"
oref "a concise released row is no finding" "dispatch ctx_c_rel( |$)" cleanup "$GO"
oref "a full row released by ownershipState is no finding" "dispatch ctx_f_own( |$)" cleanup "$GO"
oref "a full row with a releaseCompletedAt is no finding" "dispatch ctx_f_done( |$)" cleanup "$GO"
oref "a full row released by its projection is no finding" "dispatch ctx_f_proj( |$)" cleanup "$GO"
oref "a concise row of a running worker is no finding" "dispatch ctx_c_run( |$)" cleanup "$GO"
opath "a concise settled row whose terminal is retained gets its release command" 1 "^  orca orchestration worker-release --dispatch ctx_c_ret$" cleanup "$GO"
opath "a concise settled row whose terminal is still active is unreleased" 1 "UNRELEASED ctx_c_act \(succeeded, terminal active" cleanup "$GO"
opath "a full retained row is unreleased" 1 "worker-release --dispatch ctx_f_ret$" cleanup "$GO"
opath "status counts the same way" 0 "^Workers: UNRELEASED  run run_T: 3 settled worker\(s\) not released, 4 released, 1 running" status "$GO"
oref "a settled row that never had a terminal (absent, not_materialized) is no finding" "dispatch ctx_f_abs( |$)" cleanup "$GO"
oref "a failed terminal_create row with an absent resource is no finding" "dispatch ctx_f_tcf( |$)" cleanup "$GO"
PATH="$fpath" python3 -B "$P" cleanup --json "$GO" > "$TMP/cleanup-abs.json" 2>&1
if jq -e '([.left[]] | any(test("ctx_f_abs|ctx_f_tcf"))) | not' "$TMP/cleanup-abs.json" >/dev/null
then pass=$((pass + 1)); echo "PASS  rows with an absent resource are not in cleanup's left list"
else fail=$((fail + 1)); echo "FAIL  absent resource rows in left"; head -c 1200 "$TMP/cleanup-abs.json"; fi
jq -n --argjson a "$(fw ctx_f_own released not_requested - owned)" --argjson i "$(aw ctx_f_abs succeeded not_materialized)" \
  --argjson j "$(aw ctx_f_tcf failed terminal_create_failed)" '{ok:true,result:{workers:[$a,$i,$j],page:{hasMore:false,nextCursor:null}}}' > "$FAKE_ORCA_JSON"
opath "only released and never-had-a-terminal rows: cleanup stays CLEAN" 0 "^Cleanup: CLEAN" cleanup "$GO"
opath "and the run line is OK with one released worker" 0 "WORKERS OK  run run_T: 0 settled worker\(s\) not released, 1 released, 0 running" cleanup "$GO"
oref "status prints no release command for them" "worker-release --dispatch ctx_f_(abs|tcf)" status "$GO"
# Older Orca rejects --full; retry the same page and keep concise rows on later pages.
jq -n --argjson a "$(cw ctx_old succeeded retained)" '{ok:true,result:{workers:[$a],page:{hasMore:true,nextCursor:"c2"}}}' > "$FAKE_ORCA_JSON"
# ctx_rel_nostate: released through terminalState, no state (concise row): released, never 'settledness not checked'
jq -n '{ok:true,result:{workers:[{dispatchId:"ctx_missing",terminalState:null,state:null},
  {dispatchId:"ctx_rel_nostate",terminalState:"released"}],page:{hasMore:false}}}' > "$FAKE_ORCA_JSON.page2"
for mode in no_full no_full_json; do
  : > "$FAKE_ORCA_LOG"
  FAKE_ORCA_MODE=$mode opath "older Orca $mode: cleanup finds unreleased worker" 1 "UNRELEASED ctx_old" cleanup "$GO"
  FAKE_ORCA_MODE=$mode opath "older Orca $mode: status finds unreleased worker" 0 "UNRELEASED ctx_old" status "$GO"
  FAKE_ORCA_MODE=$mode opath "older Orca $mode: missing fields are named" 0 "1 worker.s. without terminalState, release not checked; 1 worker.s. without state, settledness not checked" status "$GO"
  FAKE_ORCA_MODE=$mode opath "older Orca $mode: a row with terminalState released and no state counts as released" 0 "1 settled worker.s. not released, 1 released, 0 running" status "$GO"
  if grep -q -- "worker-list --run run_T --limit 100 --json --cursor c2" "$FAKE_ORCA_LOG" && ! grep -q -- "--full --json --cursor c2" "$FAKE_ORCA_LOG"; then
    pass=$((pass + 1)); echo "PASS  $mode retries without full for later pages"
  else fail=$((fail + 1)); echo "FAIL  $mode pagination fallback"; fi
done
# a task lead's report: the durable record (`report`) and, with an Orca Run, a 'task done' message of an older lead
export FAKE_ORCA_CHECK="$TMP/orca-check.json"
jq -n '{ok:true,result:{messages:[{id:"m1",type:"heartbeat",subject:"alive"},{id:"m2",type:"status",subject:"task done: gw",body:"branch x"}]}}' > "$FAKE_ORCA_CHECK"
: > "$FAKE_ORCA_LOG"
opath "status --orca-run: a task done message without a durable record is a note" 0 "note: lead report: task done: gw \(an Orca message only" status "$GO"
if grep -q "^orchestration check --run run_T --all --json$" "$FAKE_ORCA_LOG" && ! grep -E "orchestration check" "$FAKE_ORCA_LOG" | grep -qE -- "--ack|--peek|--unread|--wait"
then pass=$((pass + 1)); echo "PASS  the inbox is read with check --all only (never marks a message read)"
else fail=$((fail + 1)); echo "FAIL  orchestration check call"; sed 's/^/      /' "$FAKE_ORCA_LOG" | head -5; fi
FAKE_ORCA_MODE=error oref "orca check failing: no opinion, no note, no traceback" "Orca message only|Traceback" status "$GO"
oref "without an Orca Run the inbox is not read" "Orca message only" status "$G"
expect "report: records the lead report of gw" 0 "^recorded lead report for gw at ${SG:0:10}: " report "$GO" --task gw --sha "$SG" --body "gw done: all checks pass"
opath "the durable record is shown with its SHA and summary" 0 "note: lead report: [0-9TZ:-]+ @${SG:0:10} gw done: all checks pass" status "$GO"
oref "a durable record replaces the message note" "Orca message only" status "$GO"
unset FAKE_ORCA_CHECK
for mode in error garbage; do
  FAKE_ORCA_MODE=$mode opath "orca $mode: NOT_AVAILABLE, never a failure" 0 "WORKERS NOT_AVAILABLE  run run_T: orca worker-list exited" cleanup "$GO"
  FAKE_ORCA_MODE=$mode oref "orca $mode: no traceback" "Traceback" status "$GO"
done
# status_json_na <name> [env...]: status --json exits 0, stdout is valid JSON, stderr has the NOT_AVAILABLE Run line
status_json_na() { local n="$1" rc; shift
  env "$@" python3 -B "$P" status --json "$GO" > "$TMP/so.json" 2> "$TMP/se.txt"; rc=$?
  if [ $rc = 0 ] && jq -e '.valid' "$TMP/so.json" >/dev/null && grep -q "^Workers: NOT_AVAILABLE  run run_T" "$TMP/se.txt"
  then pass=$((pass + 1)); echo "PASS  $n"
  else fail=$((fail + 1)); echo "FAIL  $n (rc $rc)"; head -5 "$TMP/se.txt"; fi; }
status_json_na "orca erroring: status --json prints NOT_AVAILABLE on stderr, valid JSON, exit 0" PATH="$fpath" FAKE_ORCA_MODE=error
noorca=""; IFS=: read -ra parts <<<"$PATH"
for d in "${parts[@]}"; do [ -e "$d/orca" ] || [ -e "$d/orca.exe" ] || [ -e "$d/orca.cmd" ] || noorca="$noorca${noorca:+:}$d"; done
PATH="$noorca" expect "orca missing: NOT_AVAILABLE, cleanup stays CLEAN" 0 "WORKERS NOT_AVAILABLE  run run_T: orca is not on PATH" cleanup "$GO"
PATH="$noorca" expect "orca missing: status still exits 0" 0 "^Workers: NOT_AVAILABLE  run run_T" status "$GO"
status_json_na "orca missing: status --json prints NOT_AVAILABLE on stderr, valid JSON, exit 0" PATH="$noorca"
refute "no Run named: no worker line" "WORKERS " cleanup "$G"
# a plan-owned branch in a differently named directory: Orca's
# lineage (parentWorktreeId, or the parent's childWorktreeIds) names it; orca unavailable means the naming rule only
git -C "$S" worktree add -q "$TMP/srv-gw" -b feat/core/demo-gw "$SG" 2>/dev/null
git -C "$S" worktree add -q "$TMP/isolated-qa" -b feat/core/demo-gw-isolated feat/core/demo-gw 2>/dev/null
wtp() { git -C "$1" rev-parse --show-toplevel; }
export FAKE_ORCA_WT="$TMP/orca-wt.json"
jq -n --arg p "$(wtp "$TMP/srv-gw")" --arg c "$(wtp "$TMP/isolated-qa")" --arg o "$TMP/other-child"   '{ok:true,result:{worktrees:[{id:"r::gw",path:$p,parentWorktreeId:null,childWorktreeIds:[]},
   {id:"r::qa",path:$c,parentWorktreeId:"r::gw",childWorktreeIds:[]},{id:"r::o",path:$o,parentWorktreeId:"r::gw"}]}}' > "$FAKE_ORCA_WT"
: > "$FAKE_ORCA_LOG"
opath "Orca lineage: a child named isolated-qa is a child of its task" 1 "KEPT  srv: child of gw: leftover child worktree .*isolated-qa \(feat/core/demo-gw-isolated\): merged, then remove it" cleanup "$G"
opath "Orca lineage: the merged child gets its orca worktree rm command" 1 "^  orca worktree rm --worktree '?path:[^ ]*isolated-qa'?$" cleanup "$G"
PATH="$fpath" python3 -B "$P" cleanup "$G" > "$TMP/cleanup-child-wait.txt" 2>&1
wait_at=$(grep -nE "^  python3 -B [^ ]*factory-pipeline.py'? orca-wait --gone --worktree '?[^ ]*isolated-qa'?$" "$TMP/cleanup-child-wait.txt" | head -1 | cut -d: -f1)
br_at=$(grep -nE "^  git -C .* branch -d " "$TMP/cleanup-child-wait.txt" | head -1 | cut -d: -f1)
rm_at=$(grep -nE "^  orca worktree rm --worktree '?path:[^ ]*isolated-qa'?$" "$TMP/cleanup-child-wait.txt" | head -1 | cut -d: -f1)
if [ -n "$wait_at" ] && [ -n "$br_at" ] && [ "$rm_at" -lt "$wait_at" ] && [ "$wait_at" -lt "$br_at" ]
then pass=$((pass + 1)); echo "PASS  cleanup: the removed child's orca-wait --gone comes before the first git branch -d"
else fail=$((fail + 1)); echo "FAIL  cleanup child wait order (rm $rm_at, wait $wait_at, branch -d $br_at)"; sed 's/^/      /' "$TMP/cleanup-child-wait.txt" | head -12; fi
opath "Orca lineage: the child note says its branch goes only once the worktree record is gone" 1 "KEPT  srv: child of gw: leftover child worktree .*isolated-qa.*its branch is deleted only once the worktree record is gone" cleanup "$G"
if PATH="$fpath" python3 -B "$P" status --json "$G" 2>/dev/null | jq -e '.tasks[] | select(.id == "gw") | (.children | length) == 1 and .children[0].branch == "feat/core/demo-gw-isolated"' >/dev/null
then pass=$((pass + 1)); echo "PASS  Orca lineage: status lists the isolated-qa child"
else fail=$((fail + 1)); echo "FAIL  Orca lineage: status children"; fi
if grep -q "^worktree list --limit 10000 --json$" "$FAKE_ORCA_LOG" && ! grep -qvE "^(worktree list --limit 10000 --json|terminal list --worktree path:[^ ]+ --limit 100 --json|orchestration worker-list .*)$" "$FAKE_ORCA_LOG"
then pass=$((pass + 1)); echo "PASS  Orca lineage is read with the read-only worktree list only"
else fail=$((fail + 1)); echo "FAIL  Orca lineage calls"; sed 's/^/      /' "$FAKE_ORCA_LOG" | head; fi
jq '.result.worktrees |= map(if .id == "r::qa" then .parentWorktreeId = null elif .id == "r::gw" then .childWorktreeIds = ["r::qa"] else . end)' "$FAKE_ORCA_WT" > "$FAKE_ORCA_WT.2"; mv "$FAKE_ORCA_WT.2" "$FAKE_ORCA_WT"
opath "Orca lineage: the parent's childWorktreeIds also name the child" 1 "KEPT  srv: child of gw: leftover child worktree .*isolated-qa" cleanup "$G"
FAKE_ORCA_MODE=error oref "orca failing: the naming rule only, the isolated-qa child is not named" "child of gw" cleanup "$G"
FAKE_ORCA_MODE=error oref "orca failing: no traceback" "Traceback" cleanup "$G"
PATH="$noorca" refute "orca missing: the naming rule only, never an error" "child of gw|Traceback" cleanup "$G"
PATH="$noorca" expect "orca missing: status still exits 0 with a child by lineage only" 0 "^Pipeline demo" status "$G"
unset FAKE_ORCA_WT
git -C "$S" worktree remove "$TMP/isolated-qa"; git -C "$S" worktree remove "$TMP/srv-gw"
git -C "$S" branch -q -D feat/core/demo-gw-isolated feat/core/demo-gw
expect "lineage children removed: CLEAN" 0 "^Cleanup: CLEAN" cleanup "$G"
echo "-- orca-wait: Orca lists a worktree it did not create only after a while, and removes one asynchronously"
export FAKE_ORCA_WT="$TMP/orca-wt-wait.json"
OW="$TMP/ow-task"
jq -n --arg p "$OW" '{ok:true,result:{worktrees:[{id:"r::ow",path:$p,parentWorktreeId:null}]}}' > "$FAKE_ORCA_WT"
# owait <name> <rc> <pattern> <list calls|-> [VAR=value...] -- <orca-wait args...>: one orca-wait run with the fake orca
# first on PATH (a later PATH= replaces it), its exit code, output and number of `worktree list` calls
owait() {
  local n="$1" want="$2" pat="$3" calls="$4" out rc got envs=(); shift 4
  while [ "$1" != -- ]; do envs+=("$1"); shift; done; shift
  rm -f "$FAKE_ORCA_WT.count"
  out=$(env PATH="$fpath" ${envs[@]+"${envs[@]}"} python3 -B "$P" orca-wait "$@" 2>&1); rc=$?
  got=$(cat "$FAKE_ORCA_WT.count" 2>/dev/null || echo 0)
  if [ "$rc" = "$want" ] && has_ere "$out" "$pat" && { [ "$calls" = - ] || [ "$got" = "$calls" ]; }; then pass=$((pass + 1)); echo "PASS  $n"
  else fail=$((fail + 1)); echo "FAIL  $n (rc=$rc, want $want, list calls $got, want $calls)"; sed 's/^/      /' <<<"$out" | head -5; fi
}
: > "$FAKE_ORCA_LOG"
owait "orca-wait: a listed worktree passes on the first list call" 0 "^orca-wait: [^ ]*ow-task is listed by Orca$" 1 -- --worktree "$OW" --interval 0
owait "orca-wait: retries until Orca lists the worktree (third call)" 0 "^orca-wait: [^ ]*ow-task is listed by Orca$" 3 FAKE_ORCA_WT_FROM=3 -- --worktree "path:$OW" --interval 0 --timeout 60
owait "orca-wait: never listed: exit 1 after the timeout, the worktree stays hidden, set it by hand once listed" 1 "Orca does not list [^ ]*ow-task after 0 s: the worktree stays hidden in Orca.*retry this command, or run .orca worktree set. by hand once .orca worktree list. shows the path" 1 FAKE_ORCA_WT_FROM=99 -- --worktree "$OW" --interval 0 --timeout 0
owait "orca-wait --gone: retries until the worktree record is gone (third call)" 0 "^orca-wait: [^ ]*ow-task is no longer listed by Orca$" 3 FAKE_ORCA_WT_UNTIL=3 -- --gone --worktree "$OW" --interval 0 --timeout 60
owait "orca-wait --gone: the record stays: exit 1, the branch is still in use, delete it by hand once gone" 1 "Orca still lists [^ ]*ow-task after 0 s: its branch is still in use by the worktree.*delete the branch by hand once .orca worktree list. no longer shows the path" 1 -- --gone --worktree "$OW" --interval 0 --timeout 0
owait "orca-wait: another worktree listed is not this one" 1 "Orca does not list [^ ]*ow-task-2 after 0 s" 1 -- --worktree "$OW-2" --interval 0 --timeout 0
if ! grep -qvE "^worktree list --limit 10000 --json$" "$FAKE_ORCA_LOG" && grep -q "^worktree list" "$FAKE_ORCA_LOG"
then pass=$((pass + 1)); echo "PASS  orca-wait only reads Orca (worktree list)"
else fail=$((fail + 1)); echo "FAIL  orca-wait orca calls"; sed 's/^/      /' "$FAKE_ORCA_LOG" | head; fi
owait "orca-wait: orca failing: exit 1 with a clear line, nothing else to tell" 1 "orca-wait: .orca worktree list --json. failed.*run the next command by hand" - FAKE_ORCA_MODE=error -- --worktree "$OW" --interval 0
owait "orca-wait: orca missing: exit 1, not on PATH" 1 "orca-wait: orca is not on PATH: cannot tell" - PATH="$noorca" -- --worktree "$OW" --interval 0
owait "orca-wait: a negative timeout is a usage error" 2 "--timeout and --interval must be 0 or more seconds" 0 -- --worktree "$OW" --timeout -1
unset FAKE_ORCA_WT
echo "-- cleanup: plain task worktree, prunable record, leftover directory, stale Orca record, bound terminals"
# kill, taskkill and Stop-Process match as whole words only (a hyphen counts as a word character, ERE has no portable
# \b): a checkout path containing 'skill' (the status and cleanup "next:" lines print the script path, e.g.
# .../feat-skills-vfx-graph-touchpoints) must not trip it.
NOKILL='(^|[^[:alnum:]_-])(kill|taskkill|Stop-Process)([^[:alnum:]_-]|$)|--force'
for nk in 'kill 4242' 'kill -9 4242' 'run: kill' '  taskkill /PID 42 /F' 'taskkill /F /PID 4' 'Stop-Process -Id 42' \
          'git worktree remove --force x'; do
  if has_ere "$nk" "$NOKILL"; then pass=$((pass + 1)); echo "PASS  NOKILL matches '$nk'"
  else fail=$((fail + 1)); echo "FAIL  NOKILL must match '$nk'"; fi
done
for nk in '/c/x/feat-assetgen-style-skill-scenarios/scripts/factory-pipeline.py status' 'skills/factory-core' 'nokill-word-match' \
          "  git -C /w/feat-skills-vfx-graph-touchpoints worktree remove '/w/skills/srv-gw'"; do
  if has_ere "$nk" "$NOKILL"; then fail=$((fail + 1)); echo "FAIL  NOKILL must not match '$nk'"
  else pass=$((pass + 1)); echo "PASS  NOKILL ignores '$nk'"; fi
done
# a plain git task worktree: removed with `git worktree remove` (no --force)
git -C "$S" worktree add -q "$TMP/srv-gw" -b feat/core/demo-gw "$SG" 2>/dev/null
opath "plain task worktree: git worktree remove without --force" 1 "^  git -C .* worktree remove [^ ]*srv-gw'?$" cleanup "$G"
oref "plain task worktree: no --force, no process kill anywhere in the output" "$NOKILL" cleanup "$G"
# terminals bound to it (read-only orca terminal list) and the CLI-exit reminder
export FAKE_ORCA_TERMS="$TMP/orca-terms.json"
jq -n '{ok:true,result:{terminals:[{handle:"term_codex1",title:"codex implementer"}]}}' > "$FAKE_ORCA_TERMS"
opath "a bound Orca terminal is named before the removal" 1 "KEPT  srv: worktree .*srv-gw is still bound to Orca terminal term_codex1 \(codex implementer\)" cleanup "$G"
opath "the removal still prints git worktree remove" 1 "worktree remove .*srv-gw" cleanup "$G"
opath "the task lead confirms each released worker's CLI exited (codex process gone)" 1 "confirms that each released worker's CLI exited \(a released Codex worker: its codex process is gone\)" cleanup "$G"
opath "a process the run did not start is named to the user, never stopped" 1 "named to the user \(PID, command\) and left to the user's decision, never stopped by the run" cleanup "$G"
FAKE_ORCA_MODE=error opath "terminal list failing: no opinion, no traceback, still LEFTOVER" 1 "^Cleanup: LEFTOVER" cleanup "$G"
FAKE_ORCA_MODE=error oref "terminal list failing: no terminal line, no traceback" "bound to Orca terminal|Traceback" cleanup "$G"
unset FAKE_ORCA_TERMS
git -C "$S" worktree remove "$TMP/srv-gw"; git -C "$S" branch -q -d feat/core/demo-gw
# a prunable record (directory gone, git still lists the worktree): `git branch -d` fails until git worktree prune
git -C "$S" worktree add -q "$TMP/srv-gw" -b feat/core/demo-gw "$SG" 2>/dev/null
rm -rf "$TMP/srv-gw"
if ! git -C "$S" branch -d feat/core/demo-gw >/dev/null 2>&1; then pass=$((pass + 1)); echo "PASS  precondition: a prunable record blocks git branch -d"
else fail=$((fail + 1)); echo "FAIL  precondition: git branch -d succeeded on a prunable record"; fi
opath "a prunable task worktree record is LEFTOVER, never CLEAN" 1 "^Cleanup: LEFTOVER" cleanup "$G"
opath "the prunable record is named" 1 "KEPT  srv: LEFTOVER worktree record .*srv-gw .*feat/core/demo-gw.* is prunable" cleanup "$G"
opath "git worktree prune is printed" 1 "^  git -C .* worktree prune$" cleanup "$G"
PATH="$fpath" python3 -B "$P" cleanup "$G" > "$TMP/cleanup-prune.txt" 2>&1
if [ "$(grep -n 'worktree prune$' "$TMP/cleanup-prune.txt" | head -1 | cut -d: -f1)" -lt "$(grep -n 'branch -d feat/core/demo-gw' "$TMP/cleanup-prune.txt" | head -1 | cut -d: -f1)" ] 2>/dev/null
then pass=$((pass + 1)); echo "PASS  git worktree prune comes before git branch -d"
else fail=$((fail + 1)); echo "FAIL  prune order"; sed 's/^/      /' "$TMP/cleanup-prune.txt" | head -12; fi
git -C "$S" worktree prune
if git -C "$S" branch -q -d feat/core/demo-gw 2>/dev/null; then pass=$((pass + 1)); echo "PASS  after git worktree prune the task branch deletes with -d"
else fail=$((fail + 1)); echo "FAIL  git branch -d after prune"; fi
expect "after prune and branch delete: CLEAN" 0 "^Cleanup: CLEAN" cleanup "$G"
# a leftover task directory (empty, then with a file), no git worktree any more: LEFTOVER with prune then orca worktree rm
LD="$WS/feat-core-demo-gw"; mkdir -p "$LD"
opath "an empty leftover task directory is LEFTOVER, never CLEAN" 1 "^Cleanup: LEFTOVER" cleanup "$G"
opath "the leftover directory is named" 1 "KEPT  srv: LEFTOVER directory .*feat-core-demo-gw \(no git worktree any more\)" cleanup "$G"
opath "the leftover directory gets git worktree prune" 1 "^  git -C .* worktree prune$" cleanup "$G"
opath "then orca worktree rm of the directory" 1 "^  orca worktree rm --worktree '?path:[^ ]*feat-core-demo-gw'?$" cleanup "$G"
opath "a busy directory: a process holds it, the user decides" 1 "reports the directory busy .*name its PID and command to the user and leave the decision to them" cleanup "$G"
refute "an empty leftover directory is never CLEAN" "^Cleanup: CLEAN" cleanup "$G"
PATH="$fpath" python3 -B "$P" cleanup --json "$G" > "$TMP/cleanup-left.json" 2>&1
if jq -e '.state == "LEFTOVER" and any(.leftovers[]; .kind == "directory" and (.path | test("feat-core-demo-gw$")) and (.commands | length) == 2 and (.commands[0] | test("worktree prune$")) and (.commands[1] | test("orca worktree rm")))' "$TMP/cleanup-left.json" >/dev/null
then pass=$((pass + 1)); echo "PASS  cleanup --json carries the leftover directory with its commands"
else fail=$((fail + 1)); echo "FAIL  cleanup --json leftovers"; head -c 1500 "$TMP/cleanup-left.json"; fi
# one directory reached through two spellings (forward and back slashes, as git and Windows Python give them) is listed once
if jq -e '([.leftovers[] | select(.kind == "directory" and (.path | test("feat-core-demo-gw$")))] | length) == 1
          and ([.left[] | select(test("feat-core-demo-gw$"))] | length) == 1
          and ([.commands[] | select(test("orca worktree rm .*feat-core-demo-gw"))] | length) == 1' "$TMP/cleanup-left.json" >/dev/null
then pass=$((pass + 1)); echo "PASS  cleanup lists the leftover directory once in left, leftovers and commands"
else fail=$((fail + 1)); echo "FAIL  cleanup lists a leftover directory twice"; head -c 1500 "$TMP/cleanup-left.json"; fi
python3 - "$ROOT" <<'PY'
import importlib.util, os, sys
spec = importlib.util.spec_from_file_location("pipeline", sys.argv[1] + "/scripts/factory-pipeline.py")
m = importlib.util.module_from_spec(spec); spec.loader.exec_module(m)
# the dedupe key of cleanup(): slash spellings of one directory collapse to one
assert m.norm_wt("C:/ws/x-gw") == m.norm_wt("C:\\ws\\x-gw") == m.norm_wt("C:\\ws\\x-gw\\")
PY
if [ $? = 0 ]; then pass=$((pass + 1)); echo "PASS  cleanup dedupe key: forward and back slash spellings are one directory"
else fail=$((fail + 1)); echo "FAIL  cleanup dedupe key"; fi
# the processes that may keep the leftover directory busy (read-only process listing, injected fixture): named with PID,
# command and start time; the user decides
jq -n --arg d "$LD" '[{pid:3101,ppid:1,name:"codex.exe",command:("C:/tools/codex.exe --cwd " + $d),started:"2026-11-10T08:00:00"},
  {pid:3102,ppid:99999,name:"wsl.exe",command:"wsl.exe -d Ubuntu -- sleep infinity",started:"2026-11-09T20:00:00"},
  {pid:3103,ppid:3101,name:"wsl.exe",command:"wsl.exe -d Ubuntu -- sleep infinity",started:"2026-11-10T08:00:05"},
  {pid:3104,ppid:1,name:"node.exe",command:"node other.js",started:"2026-11-10T09:00:00"},
  {pid:3105,ppid:1,name:"node.exe",command:("node " + $d + "2/tool.js"),started:"2026-11-10T09:30:00"},
  {pid:3106,ppid:1,name:"node.exe",command:("node " + $d + "/sub/tool.js"),started:"2026-11-10T09:40:00"}]' > "$TMP/proc-busy.json"
export BUSYP="$TMP/proc-busy.json"
RPG_FACTORY_PROCESS_TABLE="$BUSYP" opath "a process whose command line names the leftover directory is listed with PID, command and start" 1 "KEPT  srv: BUSY\? process 3101 \(codex.exe\) started 2026-11-10T08:00:00: .*codex.exe --cwd .*feat-core-demo-gw - its command line names the directory; .*the user decides" cleanup "$G"
RPG_FACTORY_PROCESS_TABLE="$BUSYP" opath "an orphaned wsl.exe sleep infinity is listed" 1 "BUSY\? process 3102 \(wsl.exe\) started 2026-11-09T20:00:00: .*sleep infinity - orphaned wsl.exe sleep infinity" cleanup "$G"
RPG_FACTORY_PROCESS_TABLE="$BUSYP" oref "a wsl.exe sleep infinity whose parent is alive is not named" "process 3103" cleanup "$G"
RPG_FACTORY_PROCESS_TABLE="$BUSYP" oref "an unrelated process is not named" "process 3104" cleanup "$G"
RPG_FACTORY_PROCESS_TABLE="$BUSYP" oref "a sibling directory with the same prefix (...-gw2) is not named" "process 3105" cleanup "$G"
RPG_FACTORY_PROCESS_TABLE="$BUSYP" opath "a process inside the directory (path boundary) is named" 1 "BUSY\? process 3106 \(node.exe\) started 2026-11-10T09:40:00: .*sub/tool.js - its command line names the directory" cleanup "$G"
RPG_FACTORY_PROCESS_TABLE="$BUSYP" oref "busy processes: never a kill command" "$NOKILL" cleanup "$G"
RPG_FACTORY_PROCESS_TABLE="$BUSYP" oref "busy processes: no traceback" "Traceback" cleanup "$G"
RPG_FACTORY_PROCESS_TABLE=none opath "a process listing that fails names nothing, still LEFTOVER" 1 "^Cleanup: LEFTOVER" cleanup "$G"
RPG_FACTORY_PROCESS_TABLE=none oref "a failing process probe: no BUSY line, no traceback" "BUSY\? process|Traceback" cleanup "$G"
PATH="$fpath" RPG_FACTORY_PROCESS_TABLE="$BUSYP" python3 -B "$P" cleanup --json "$G" > "$TMP/cleanup-busy.json" 2>&1
if jq -e 'any(.leftovers[]; .kind == "directory" and (.processes | map(.pid) | sort) == [3101, 3102, 3106] and all(.processes[]; .command != "" and .started != "" and .why != ""))' "$TMP/cleanup-busy.json" >/dev/null
then pass=$((pass + 1)); echo "PASS  cleanup --json lists the busy candidates (PID, command, start) per leftover directory"
else fail=$((fail + 1)); echo "FAIL  cleanup --json processes"; head -c 1500 "$TMP/cleanup-busy.json"; fi
echo x > "$LD/file.txt"
opath "a non-empty leftover task directory is LEFTOVER too" 1 "KEPT  srv: LEFTOVER directory .*feat-core-demo-gw" cleanup "$G"
# `orca worktree rm` removes asynchronously (a `git branch -d` right after it failed with 'used by worktree'): the
# integrated task branch of the removed directory is deleted only after an orca-wait --gone on that directory
git -C "$S" branch -q feat/core/demo-gw "$SG"
PATH="$fpath" RPG_FACTORY_PROCESS_TABLE=none python3 -B "$P" cleanup "$G" > "$TMP/cleanup-wait.txt" 2>&1
rm_at=$(grep -nE "^  orca worktree rm --worktree '?path:[^ ]*feat-core-demo-gw'?$" "$TMP/cleanup-wait.txt" | head -1 | cut -d: -f1)
wait_at=$(grep -nE "^  python3 -B [^ ]*factory-pipeline.py'? orca-wait --gone --worktree '?[^ ]*feat-core-demo-gw'?$" "$TMP/cleanup-wait.txt" | head -1 | cut -d: -f1)
br_at=$(grep -nE "^  git -C .* branch -d feat/core/demo-gw$" "$TMP/cleanup-wait.txt" | head -1 | cut -d: -f1)
if [ -n "$rm_at" ] && [ -n "$wait_at" ] && [ -n "$br_at" ] && [ "$rm_at" -lt "$wait_at" ] && [ "$wait_at" -lt "$br_at" ] \
   && [ "$(grep -cE "^  python3 .* orca-wait --gone " "$TMP/cleanup-wait.txt")" = 1 ]
then pass=$((pass + 1)); echo "PASS  cleanup: orca worktree rm, then one orca-wait --gone, then git branch -d"
else fail=$((fail + 1)); echo "FAIL  cleanup wait order (rm $rm_at, wait $wait_at, branch -d $br_at)"; sed 's/^/      /' "$TMP/cleanup-wait.txt" | head -12; fi
opath "cleanup: the leftover note says the branch goes only once the worktree record is gone" 1 "KEPT  srv: LEFTOVER directory .*feat-core-demo-gw.*its branch is deleted only once the worktree record is gone \(.orca-wait --gone.\)" cleanup "$G"
git -C "$S" branch -q -D feat/core/demo-gw
oref "cleanup: no branch to delete, no orca-wait command" "^  python3 .* orca-wait " cleanup "$G"
oref "cleanup output never kills a process" "$NOKILL" cleanup "$G"
# a stale Orca record of a removed task worktree (directory gone): LEFTOVER with the same commands
rm -rf "$LD"
export FAKE_ORCA_WT="$TMP/orca-wt-stale.json"
jq -n --arg p "$LD" '{ok:true,result:{worktrees:[{id:"r::gw",path:$p,parentWorktreeId:null}]}}' > "$FAKE_ORCA_WT"
opath "a stale Orca record of a removed task worktree is LEFTOVER" 1 "KEPT  srv: LEFTOVER Orca record of the removed task worktree .*feat-core-demo-gw: .git worktree prune., then .orca worktree rm." cleanup "$G"
opath "the stale record gets prune then orca worktree rm" 1 "^  orca worktree rm --worktree '?path:[^ ]*feat-core-demo-gw'?$" cleanup "$G"
oref "a stale Orca record is never CLEAN" "^Cleanup: CLEAN" cleanup "$G"
oref "the stale record output never kills a process" "$NOKILL" cleanup "$G"
FAKE_ORCA_MODE=error opath "orca failing: no opinion on records, CLEAN" 0 "^Cleanup: CLEAN" cleanup "$G"
PATH="$noorca" expect "orca missing: no opinion on records, CLEAN" 0 "^Cleanup: CLEAN" cleanup "$G"
unset FAKE_ORCA_WT
opath "no leftover directory and no record: CLEAN again" 0 "^Cleanup: CLEAN" cleanup "$G"
# no printed dispatch or cleanup command is an orca worktree create (it writes branch.<name>.base into the shared .git/config)
: > "$FAKE_ORCA_LOG"
git -C "$S" worktree add -q "$TMP/srv-gw" -b feat/core/demo-gw "$SG" 2>/dev/null
for c in "dispatch $G --task gw --phase lead --runner orca" "dispatch $G --task gw --phase lead --placement child --runner orca" "cleanup $G" "cleanup $G --after-merge"; do
  out=$(PATH="$fpath" python3 -B "$P" $c 2>&1)
  if ! grep -q "worktree create" <<<"$out"; then pass=$((pass + 1)); echo "PASS  no orca worktree create printed: $c" | sed "s#$TMP/##g"
  else fail=$((fail + 1)); echo "FAIL  orca worktree create printed: $c"; fi
done
git -C "$S" worktree remove "$TMP/srv-gw"; git -C "$S" branch -q -d feat/core/demo-gw
if ! grep -qE "worktree (create|set|rm)|terminal (close|send)" "$FAKE_ORCA_LOG"; then pass=$((pass + 1)); echo "PASS  dispatch and cleanup only read Orca: no worktree create, set or rm, no terminal close"
else fail=$((fail + 1)); echo "FAIL  orca write call"; sed 's/^/      /' "$FAKE_ORCA_LOG" | head; fi
# a new task worktree is an Orca child of the integration checkout ($S on feat/core/demo); dispatch only prints it
: > "$FAKE_ORCA_LOG"
opath "fake orca: git creates the task worktree" 0 "^git -C .* worktree add --no-track -b feat/core/demo-gw" dispatch "$G" --task gw --phase lead --runner orca
oref "fake orca: a new task worktree under the integration checkout has no --no-parent" "--no-parent" dispatch "$G" --task gw --phase lead --runner orca
opath "fake orca: orca worktree set names the integration checkout as parent, printed (not run)" 0 " && orca worktree set --worktree '?path:[^' ]*feat-core-demo-gw'? --parent-worktree '?path:[^' ]*rpg-mmo-server'? --display-name " dispatch "$G" --task gw --phase lead --runner orca
opath "fake orca: orca worktree set runs only after orca-wait sees the new worktree" 0 "^python3 -B [^ ]*factory-pipeline.py'? orca-wait --worktree '?[^' ]*feat-core-demo-gw'? && orca worktree set " dispatch "$G" --task gw --phase lead --runner orca
opath "fake orca: shared placement launches the lead" 0 "^orca agent launch --agent claude --worktree .*feat-core-demo-gw" dispatch "$G" --task gw --phase lead --placement shared --runner orca
if ! grep -q "worktree create" "$FAKE_ORCA_LOG"; then pass=$((pass + 1)); echo "PASS  fake orca: dispatch --phase lead only prints the worktree create"
else fail=$((fail + 1)); echo "FAIL  fake orca: dispatch ran orca worktree create"; sed 's/^/      /' "$FAKE_ORCA_LOG" | head; fi
# Orca lists a worktree it did not create (git worktree add) under "Hidden worktrees" when the repo's
# externalWorktreeVisibility is hide: dispatch prints `orca repo set ... show` before the worktree add (lead handoff)
# or the worker-start that creates one (child placement), only for hide; show, inherit, absent, an unlisted repo and a
# failing orca print nothing. The fake orca only answers the read-only `repo list`.
export FAKE_ORCA_REPOS="$TMP/orca-repos.json"
repos() { jq -n --arg p "$1" --arg v "$2" '{ok:true,result:{repos:[{id:"r1",path:$p,externalWorktreeVisibility:(if $v=="" then null else $v end)}]}}' > "$FAKE_ORCA_REPOS"; }
vis_out() { PATH="$fpath" python3 -B "$P" "$@" 2>&1; }
SHOW_RE="^orca repo set --repo '?path:[^' ]*rpg-mmo-server'? --external-worktree-visibility show$"
line_of() { grep -nE "$1" <<<"$2" | head -1 | cut -d: -f1; }
: > "$FAKE_ORCA_LOG"
repos "$(wtp "$S")" hide
out=$(vis_out dispatch "$G" --task gw --phase lead --runner orca)
repo_ln=$(line_of "$SHOW_RE" "$out"); add_ln=$(line_of "^git -C .* worktree add --no-track" "$out")
if [ -n "$repo_ln" ] && [ -n "$add_ln" ] && [ "$repo_ln" -lt "$add_ln" ]; then pass=$((pass + 1)); echo "PASS  visibility hide: the lead dispatch prints orca repo set ... show before the worktree add"
else fail=$((fail + 1)); echo "FAIL  visibility hide: repo set line $repo_ln, worktree add line $add_ln"; sed 's/^/      /' <<<"$out" | head -8; fi
if grep -qx "repo list --json" "$FAKE_ORCA_LOG" && ! grep -q "^repo set" "$FAKE_ORCA_LOG"; then pass=$((pass + 1)); echo "PASS  visibility hide: only the read-only repo list ran, repo set is printed, never run"
else fail=$((fail + 1)); echo "FAIL  visibility hide: orca calls"; sed 's/^/      /' "$FAKE_ORCA_LOG" | head -5; fi
for v in show inherit ""; do
  repos "$(wtp "$S")" "$v"; out=$(vis_out dispatch "$G" --task gw --phase lead --runner orca)
  if ! grep -q "orca repo set" <<<"$out" && grep -q "^git -C .* worktree add --no-track" <<<"$out"; then pass=$((pass + 1)); echo "PASS  visibility '${v:-absent}': no repo set line, the worktree add is still printed"
  else fail=$((fail + 1)); echo "FAIL  visibility '${v:-absent}' printed a repo set line"; sed 's/^/      /' <<<"$out" | head -5; fi
done
repos "$TMP/another-repo" hide; out=$(vis_out dispatch "$G" --task gw --phase lead --runner orca)
if ! grep -q "orca repo set" <<<"$out"; then pass=$((pass + 1)); echo "PASS  visibility hide of another repo: no repo set line"
else fail=$((fail + 1)); echo "FAIL  visibility hide of another repo printed a repo set line"; fi
repos "$(wtp "$S")" hide; out=$(FAKE_ORCA_MODE=error vis_out dispatch "$G" --task gw --phase lead --runner orca); rc=$?
if ! grep -q "orca repo set" <<<"$out" && grep -q "^git -C .* worktree add --no-track" <<<"$out"; then pass=$((pass + 1)); echo "PASS  orca failing: no repo set line, no error"
else fail=$((fail + 1)); echo "FAIL  orca failing: rc=$rc"; sed 's/^/      /' <<<"$out" | head -5; fi
repos "$(wtp "$S")" hide
out=$(vis_out dispatch "$G" --task integration:srv --phase qa --sha "$SG" --placement child --runner orca)
repo_ln=$(line_of "$SHOW_RE" "$out"); start_ln=$(line_of "^orca orchestration worker-start .*--worktree new-child" "$out")
if [ -n "$repo_ln" ] && [ -n "$start_ln" ] && [ "$repo_ln" -lt "$start_ln" ]; then pass=$((pass + 1)); echo "PASS  visibility hide: a child placement prints repo set before its worker-start"
else fail=$((fail + 1)); echo "FAIL  visibility hide, child placement: repo set line $repo_ln, worker-start line $start_ln"; sed 's/^/      /' <<<"$out" | head -8; fi
# `orca repo list` holds the main checkout: a placement whose repo path (or child parent) is a linked worktree of it
# still gets the hint, naming the main checkout; show prints nothing
git -C "$S" worktree add -q "$TMP/vis-link" -b vis-link develop 2>/dev/null
if PATH="$fpath" python3 -B - "$ROOT" "$(wtp "$S")" "$(wtp "$TMP/vis-link")" "$FAKE_ORCA_REPOS" <<'PY'
import importlib.util, json, shlex, sys
spec = importlib.util.spec_from_file_location("fp", sys.argv[1] + "/scripts/factory-pipeline.py")
m = importlib.util.module_from_spec(spec); spec.loader.exec_module(m)
main, link, repos = sys.argv[2:5]
def names_main(line):
    args = shlex.split(line or "")
    return args[:3] == ["orca", "repo", "set"] and any(m.norm_wt(a[len("path:"):]) == m.norm_wt(main) for a in args if a.startswith("path:"))
top = {"worktree": "new-top-level", "new": True, "repo": f"path:{link}", "base": "develop"}
child = {"worktree": "new-child", "new": True, "child_of": link, "base": "develop"}
assert names_main(m.place_show_line(top)), m.place_show_line(top)
assert names_main(m.place_show_line(child)), m.place_show_line(child)
assert m.place_show_line({"worktree": "current", "new": False}) is None
assert m.place_show_line({"worktree": "new-top-level", "new": True}) is None
json.dump({"ok": True, "result": {"repos": [{"id": "r1", "path": main, "externalWorktreeVisibility": "show"}]}}, open(repos, "w"))
assert m.place_show_line(top) is None
PY
then pass=$((pass + 1)); echo "PASS  visibility hide: a repo path that is a linked worktree maps to its main checkout for the hint (show: none)"
else fail=$((fail + 1)); echo "FAIL  visibility hide: linked-worktree repo path"; fi
git -C "$S" worktree remove --force "$TMP/vis-link"; git -C "$S" branch -q -D vis-link
unset FAKE_ORCA_REPOS
# children of the integration checkout ($S on feat/core/demo): the integration QA child dispatch names
# (<topic>--qa) and another plan-owned child; status lists them
# once per repo in integration_children with cleanup guidance, cleanup names them "child of integration:srv"
opath "integration QA --placement child (orca on PATH): worker-start --worktree new-child at the SHA" 0 "^orca orchestration worker-start .*--worktree new-child --name feat/core/demo--qa-${SG:0:7} --base-branch $SG " dispatch "$G" --task integration:srv --phase qa --sha "$SG" --placement child --runner orca
git -C "$S" worktree add -q "$TMP/feat-core-demo--qa" -b feat/core/demo--qa "$SG" 2>/dev/null
git -C "$S" worktree add -q "$TMP/int-helper" -b feat/core/demo-gw-int-helper "$SG" 2>/dev/null
git -C "$S" worktree add -q "$TMP/foreign-sibling" -b feat/skills/vfx-graph "$SG" 2>/dev/null
git -C "$S" worktree add -q "$TMP/foreign-lineage" -b isolated-qa "$SG" 2>/dev/null
export FAKE_ORCA_WT="$TMP/orca-wt.json"
jq -n --arg p "$(wtp "$S")" --arg h "$(wtp "$TMP/int-helper")" --arg f "$(wtp "$TMP/foreign-sibling")" --arg x "$(wtp "$TMP/foreign-lineage")" \
  '{ok:true,result:{worktrees:[{id:"r::int",path:$p,parentWorktreeId:null},{id:"r::h",path:$h,parentWorktreeId:"r::int"},{id:"r::f",path:$f,parentWorktreeId:"r::int"},{id:"r::x",path:$x,parentWorktreeId:"r::int"}]}}' > "$FAKE_ORCA_WT"
PATH="$fpath" python3 -B "$P" status --json "$G" > "$TMP/status-int.json" 2>/dev/null
if jq -e '(.integration_children | length) == 2 and all(.integration_children[]; .repo == "srv" and .merged
     and (.note | test("leftover child worktree .*merged, then remove it at once: orca worktree rm --worktree")))
   and ([.integration_children[].branch] | sort) == ["feat/core/demo--qa", "feat/core/demo-gw-int-helper"]
   and all(.tasks[]; (.children | length) == 0)' "$TMP/status-int.json" >/dev/null && python3 - "$ROOT" "$TMP/status-int.json" <<'PY'
import importlib.util, json, sys
spec = importlib.util.spec_from_file_location("lint", sys.argv[1] + "/scripts/checks/artifact-lint.py")
m = importlib.util.module_from_spec(spec); spec.loader.exec_module(m)
schema = json.load(open(sys.argv[1] + "/docs/schemas/pipeline-status.schema.json", encoding="utf-8"))
assert not m.schema_errors(json.load(open(sys.argv[2], encoding="utf-8")), schema, schema)
PY
then pass=$((pass + 1)); echo "PASS  status lists integration-checkout children once per repo (name and lineage), schema-valid"
else fail=$((fail + 1)); echo "FAIL  status integration_children"; head -c 1500 "$TMP/status-int.json"; fi
if jq -e 'all(.integration_children[]; .branch != "feat/skills/vfx-graph" and .branch != "isolated-qa")' "$TMP/status-int.json" >/dev/null
then pass=$((pass + 1)); echo "PASS  status excludes foreign sibling and foreign lineage child"
else fail=$((fail + 1)); echo "FAIL  status includes foreign lineage"; fi
# a worktree of another plan in the same repo (its topic extends this one: feat/core/demo-v2) whose Orca parent is this
# integration checkout is no child of this plan: status lists only the worktrees of its own plan
git -C "$S" worktree add -q "$TMP/foreign-plan" -b feat/core/demo-v2-x "$SG" 2>/dev/null
jq -n --arg p "$(wtp "$S")" --arg h "$(wtp "$TMP/int-helper")" --arg f "$(wtp "$TMP/foreign-plan")" \
  '{ok:true,result:{worktrees:[{id:"r::int",path:$p,parentWorktreeId:null},{id:"r::h",path:$h,parentWorktreeId:"r::int"},{id:"r::f",path:$f,parentWorktreeId:"r::int"}]}}' > "$FAKE_ORCA_WT"
PATH="$fpath" python3 -B "$P" status --json "$G" > "$TMP/status-foreign-plan.json" 2>/dev/null
if jq -e '([.integration_children[].branch] | sort) == ["feat/core/demo--qa", "feat/core/demo-gw-int-helper"]' "$TMP/status-foreign-plan.json" >/dev/null
then pass=$((pass + 1)); echo "PASS  status does not list another plan's worktree (topic extending this one) as a child of the integration checkout"
else fail=$((fail + 1)); echo "FAIL  status lists another plan's worktree as a child"; jq -c '.integration_children' "$TMP/status-foreign-plan.json"; fi
git -C "$S" worktree remove --force "$TMP/foreign-plan"; git -C "$S" branch -q -D feat/core/demo-v2-x
opath "status text names the integration child with its rm command" 0 "^  \[integration:srv\] child: leftover child worktree .*feat-core-demo--qa .*orca worktree rm" status "$G"
opath "cleanup names the integration QA child" 1 "KEPT  srv: child of integration:srv: leftover child worktree .*feat-core-demo--qa" cleanup "$G"
opath "cleanup names the lineage helper of the integration checkout" 1 "KEPT  srv: child of integration:srv: leftover child worktree .*int-helper" cleanup "$G"
oref "foreign siblings are not cleanup children" "child of integration:srv:.*(foreign-sibling|foreign-lineage)" cleanup "$G"
unset FAKE_ORCA_WT
# test slots (tests/run-all.sh lock_publish: <state>/locks/run-all-slots/<n>/{pid,winpid,checkout,started}) held by a run
# in one of the plan's checkouts are named with PID, checkout, start and liveness; one elsewhere is not; nothing is stopped
SLOTS="$RPG_FACTORY_STATE_DIR/locks/run-all-slots"; mkdir -p "$SLOTS/1" "$SLOTS/2" "$SLOTS/3"
printf '4242\n' > "$SLOTS/1/pid"; printf '4242\n' > "$SLOTS/1/winpid"; wtp "$S" > "$SLOTS/1/checkout"; printf '2026-11-11T01:02:03Z\n' > "$SLOTS/1/started"
printf '5151\n' > "$SLOTS/2/pid"; printf '5151\n' > "$SLOTS/2/winpid"; printf '%s\n' "$TMP/elsewhere" > "$SLOTS/2/checkout"; printf '2026-11-11T02:00:00Z\n' > "$SLOTS/2/started"
printf '9999\n' > "$SLOTS/3/pid"; printf '9999\n' > "$SLOTS/3/winpid"; printf '%s/sub\n' "$(wtp "$S")" > "$SLOTS/3/checkout"; printf '2026-11-11T03:00:00Z\n' > "$SLOTS/3/started"
jq -n '[{pid:4242,ppid:1,name:"bash.exe",command:"bash tests/run-all.sh",started:"2026-11-11T01:02:03"}]' > "$TMP/proc-slots.json"
export SLOTP="$TMP/proc-slots.json"
RPG_FACTORY_PROCESS_TABLE="$SLOTP" opath "status names the slot held in the plan's checkout, alive" 0 "^Slots: slot 1 held by PID 4242 in .*rpg-mmo-server since 2026-11-11T01:02:03Z \(alive\)" status "$G"
RPG_FACTORY_PROCESS_TABLE="$SLOTP" opath "status names a slot whose holder is gone" 0 "^Slots: slot 3 held by PID 9999 in .*rpg-mmo-server/sub since 2026-11-11T03:00:00Z \(not running\)" status "$G"
RPG_FACTORY_PROCESS_TABLE="$SLOTP" oref "a slot held in another checkout is not named" "slot 2 held" status "$G"
RPG_FACTORY_PROCESS_TABLE="$SLOTP" oref "slot lines never carry a kill command" "$NOKILL" status "$G"
RPG_FACTORY_PROCESS_TABLE=none opath "process listing failing: liveness unknown, never an error" 0 "^Slots: slot 1 held by PID 4242 .*\(liveness unknown\)" status "$G"
RPG_FACTORY_PROCESS_TABLE="$SLOTP" opath "cleanup names the slot too" 1 "^  SLOT slot 1 held by PID 4242 in .*rpg-mmo-server since 2026-11-11T01:02:03Z \(alive\)" cleanup "$G"
RPG_FACTORY_PROCESS_TABLE="$SLOTP" oref "cleanup slot lines never carry a kill command" "$NOKILL" cleanup "$G"
# winpid equal to pid (slots 1 and 3 above): no "(Windows PID" text in status or cleanup
RPG_FACTORY_PROCESS_TABLE="$SLOTP" oref "equal winpid: status prints no Windows PID text" "Windows PID" status "$G"
RPG_FACTORY_PROCESS_TABLE="$SLOTP" oref "equal winpid: cleanup prints no Windows PID text" "Windows PID" cleanup "$G"
PATH="$fpath" RPG_FACTORY_PROCESS_TABLE="$SLOTP" python3 -B "$P" status --json "$G" > "$TMP/so-slots.json" 2> "$TMP/se-slots.txt"; rc=$?
if [ $rc = 0 ] && jq -e '.valid and (has("_slots") | not)' "$TMP/so-slots.json" >/dev/null && grep -q "^Slots: slot 1 held by PID 4242" "$TMP/se-slots.txt"
then pass=$((pass + 1)); echo "PASS  status --json: slots on stderr, stdout stays the status schema"
else fail=$((fail + 1)); echo "FAIL  status --json slots (rc $rc)"; head -5 "$TMP/se-slots.txt"; fi
PATH="$fpath" RPG_FACTORY_PROCESS_TABLE="$SLOTP" python3 -B "$P" cleanup --json "$G" > "$TMP/cleanup-slots.json" 2>&1
if jq -e '(.slots | map(.slot) | sort) == ["1", "3"] and (.slots[] | select(.slot == "1") | .alive == true and .pid == "4242") and (.slots[] | select(.slot == "3") | .alive == false)' "$TMP/cleanup-slots.json" >/dev/null
then pass=$((pass + 1)); echo "PASS  cleanup --json carries the slot holders"
else fail=$((fail + 1)); echo "FAIL  cleanup --json slots"; head -c 1200 "$TMP/cleanup-slots.json"; fi
# a slot whose winpid differs from its pid (MSYS shell PID vs Windows PID) names both; liveness follows the winpid
mkdir -p "$SLOTS/4"
printf '6161\n' > "$SLOTS/4/pid"; printf '6262\n' > "$SLOTS/4/winpid"; wtp "$S" > "$SLOTS/4/checkout"; printf '2026-11-11T04:00:00Z\n' > "$SLOTS/4/started"
jq -n '[{pid:6262,ppid:1,name:"bash.exe",command:"bash tests/run-all.sh",started:"2026-11-11T04:00:00"}]' > "$TMP/proc-slots-win.json"
SLOTW="$TMP/proc-slots-win.json"
RPG_FACTORY_PROCESS_TABLE="$SLOTW" opath "status names both PIDs when winpid differs, alive by the Windows PID" 0 "^Slots: slot 4 held by PID 6161 \(Windows PID 6262\) in .*rpg-mmo-server since 2026-11-11T04:00:00Z \(alive\)" status "$G"
RPG_FACTORY_PROCESS_TABLE="$SLOTW" opath "cleanup names both PIDs when winpid differs" 1 "^  SLOT slot 4 held by PID 6161 \(Windows PID 6262\) in .*rpg-mmo-server since 2026-11-11T04:00:00Z \(alive\)" cleanup "$G"
RPG_FACTORY_PROCESS_TABLE="$SLOTW" oref "differing winpid: an equal-winpid slot (1) still prints no Windows PID text" "slot 1 held by PID 4242 \(Windows PID" status "$G"
# progress file of a held slot (written by tests/run-all.sh): status prints the last check, its result, the counts and the
# age of the update; a slot without one says "no progress yet"; a malformed file is no progress, never an error
mkdir -p "$SLOTS/8" "$SLOTS/9" "$SLOTS/10"
for sn in 8 9 10; do
  printf '%s\n' "818$sn" > "$SLOTS/$sn/pid"; printf '%s\n' "818$sn" > "$SLOTS/$sn/winpid"; wtp "$S" > "$SLOTS/$sn/checkout"; printf '2026-11-11T07:0%s:00Z\n' "$sn" > "$SLOTS/$sn/started"
done
FRESH="$(python3 -c 'import datetime as d; print((d.datetime.now(d.timezone.utc) - d.timedelta(seconds=30)).strftime("%Y-%m-%dT%H:%M:%SZ"))')"
printf 'updated=%s\ncheck=tests/git-guard.test.sh\nresult=PASS\npassed=7\nfailed=1\n' "$FRESH" > "$SLOTS/8/progress"
printf 'this is not a progress file\nupdated=\n' > "$SLOTS/10/progress"
jq -n '[{pid:8188,ppid:1,name:"bash.exe",command:"bash tests/run-all.sh",started:"2026-11-11T07:08:00"},{pid:8189,ppid:1,name:"bash.exe",command:"bash tests/run-all.sh",started:"2026-11-11T07:09:00"}]' > "$TMP/proc-slots-prog.json"
SLOTG="$TMP/proc-slots-prog.json"
RPG_FACTORY_PROCESS_TABLE="$SLOTG" opath "status shows the slot's last check, result, counts and update age" 0 "^Slots: slot 8 held by PID 8188 in .* \(alive\), last check tests/git-guard.test.sh PASS \(7 passed, 1 failed\) updated [0-9]+s ago: the user decides, the run never stops it$" status "$G"
RPG_FACTORY_PROCESS_TABLE="$SLOTG" opath "status says no progress yet for a slot without a progress file" 0 "^Slots: slot 9 held by PID 8189 in .*, no progress yet: the user decides, the run never stops it$" status "$G"
RPG_FACTORY_PROCESS_TABLE="$SLOTG" opath "a malformed progress file reads as no progress yet" 0 "^Slots: slot 10 held by PID 81810 in .*, no progress yet: " status "$G"
RPG_FACTORY_PROCESS_TABLE="$SLOTG" oref "progress lines never carry a kill command" "$NOKILL" status "$G"
PATH="$fpath" RPG_FACTORY_PROCESS_TABLE="$SLOTG" python3 -B "$P" status --json "$G" > "$TMP/so-prog.json" 2> "$TMP/se-prog.txt"; rc=$?
if [ $rc = 0 ] && jq -e '.valid' "$TMP/so-prog.json" >/dev/null && grep -q "^Slots: slot 8 held by PID 8188 .*last check tests/git-guard.test.sh PASS (7 passed, 1 failed) updated [0-9]*s ago" "$TMP/se-prog.txt"
then pass=$((pass + 1)); echo "PASS  status --json: the slot progress line is on stderr"
else fail=$((fail + 1)); echo "FAIL  status --json slot progress (rc $rc)"; head -5 "$TMP/se-prog.txt"; fi
# status --json also carries the holders as a structured `slots` field (the cleanup --json entries): slot 8 with its
# progress fields, 9 (no file) and 10 (malformed) with progress null, liveness from the process table; schema-valid;
# the stderr Slots: lines stay the same text as without --json
if [ $rc = 0 ] && jq -e '(.slots | map(.slot) | sort) == ["1", "10", "3", "4", "8", "9"]
     and (.slots[] | select(.slot == "8") | .pid == "8188" and .winpid == "8188" and .alive == true and (.checkout | test("rpg-mmo-server$"))
          and .started == "2026-11-11T07:08:00Z"
          and (.progress | .check == "tests/git-guard.test.sh" and .result == "PASS" and .passed == 7 and .failed == 1
               and (.age_seconds | . >= 25 and . < 600) and (.updated | test("Z$"))))
     and (.slots[] | select(.slot == "9") | .progress == null and .alive == true)
     and (.slots[] | select(.slot == "10") | .progress == null and .alive == false)
     and (has("_slots") | not)' "$TMP/so-prog.json" >/dev/null && python3 - "$ROOT" "$TMP/so-prog.json" <<'PY'
import importlib.util, json, sys
spec = importlib.util.spec_from_file_location("lint", sys.argv[1] + "/scripts/checks/artifact-lint.py")
m = importlib.util.module_from_spec(spec); spec.loader.exec_module(m)
schema = json.load(open(sys.argv[1] + "/docs/schemas/pipeline-status.schema.json", encoding="utf-8"))
out = json.load(open(sys.argv[2], encoding="utf-8"))
assert not m.schema_errors(out, schema, schema), m.schema_errors(out, schema, schema)
# the schema rejects a slot entry whose progress lacks a field or whose alive is not boolean/null
bad = dict(out, slots=[dict(out["slots"][0], alive="yes")])
assert m.schema_errors(bad, schema, schema), "alive must be boolean or null"
PY
then pass=$((pass + 1)); echo "PASS  status --json carries a schema-valid slots field with each holder's progress (null without one)"
else fail=$((fail + 1)); echo "FAIL  status --json slots field"; jq -c '.slots' "$TMP/so-prog.json" 2>/dev/null | head -c 1500; fi
PATH="$fpath" RPG_FACTORY_PROCESS_TABLE="$SLOTG" python3 -B "$P" status "$G" > "$TMP/st-prog.txt" 2>/dev/null
if diff <(grep '^Slots: ' "$TMP/st-prog.txt" | sed -E 's/updated [0-9]+s ago/updated Ns ago/') \
        <(sed -E 's/updated [0-9]+s ago/updated Ns ago/' "$TMP/se-prog.txt" | grep '^Slots: ') >/dev/null \
   && [ "$(grep -c '^Slots: ' "$TMP/se-prog.txt")" = 6 ] && grep -q ': the user decides, the run never stops it$' "$TMP/se-prog.txt"
then pass=$((pass + 1)); echo "PASS  status --json: the stderr Slots: lines equal the text output's"
else fail=$((fail + 1)); echo "FAIL  status --json stderr Slots: lines differ from the text output"; cat "$TMP/se-prog.txt" | head -8; fi
# an INVALID plan: status --json still validates, with an empty slots field (exit 1)
printf '%s\n' '{"schema":"rpg-factory.pipeline-plan/1","id":"badslots","title":"t","topic":"feat/core/badslots","repos":{"rec":{"path":"rec","base":"develop"}},"tasks":[{"repo":"rec","objective":"o","paths":["x/"],"acceptance":["a"]}]}' > "$TMP/badslots.json"
PATH="$fpath" RPG_FACTORY_PROCESS_TABLE="$SLOTG" python3 -B "$P" status --json "$TMP/badslots.json" > "$TMP/so-badslots.json" 2>/dev/null; rc=$?
if [ $rc = 1 ] && jq -e '(.valid | not) and .slots == []' "$TMP/so-badslots.json" >/dev/null && python3 - "$ROOT" "$TMP/so-badslots.json" <<'PY'
import importlib.util, json, sys
spec = importlib.util.spec_from_file_location("lint", sys.argv[1] + "/scripts/checks/artifact-lint.py")
m = importlib.util.module_from_spec(spec); spec.loader.exec_module(m)
schema = json.load(open(sys.argv[1] + "/docs/schemas/pipeline-status.schema.json", encoding="utf-8"))
out = json.load(open(sys.argv[2], encoding="utf-8"))
assert not m.schema_errors(out, schema, schema), m.schema_errors(out, schema, schema)
PY
then pass=$((pass + 1)); echo "PASS  status --json of an invalid plan has an empty slots field and validates"
else fail=$((fail + 1)); echo "FAIL  status --json invalid plan slots (rc $rc)"; head -c 800 "$TMP/so-badslots.json"; fi
PATH="$fpath" RPG_FACTORY_PROCESS_TABLE="$SLOTG" python3 -B "$P" cleanup --json "$G" > "$TMP/cleanup-prog.json" 2>&1
if jq -e '(.slots[] | select(.slot == "8") | .progress | .check == "tests/git-guard.test.sh" and .result == "PASS" and .passed == 7 and .failed == 1 and (.age_seconds | . >= 25 and . < 600) and (.updated | test("Z$"))) and (.slots[] | select(.slot == "9") | .progress == null) and (.slots[] | select(.slot == "10") | .progress == null)' "$TMP/cleanup-prog.json" >/dev/null
then pass=$((pass + 1)); echo "PASS  cleanup --json carries each slot's progress and its age"
else fail=$((fail + 1)); echo "FAIL  cleanup --json slot progress"; head -c 1500 "$TMP/cleanup-prog.json"; fi
printf 'updated=2026-11-11T07:00:00Z\ncheck=tests/x.test.sh\nresult=running\npassed=0\nfailed=0\n' > "$SLOTS/8/progress"
RPG_FACTORY_PROCESS_TABLE="$SLOTG" opath "an old progress update shows its age in hours" 0 "^Slots: slot 8 held by PID 8188 in .*last check tests/x.test.sh running \(0 passed, 0 failed\) updated [0-9]+h ago" status "$G"
rm -rf "$SLOTS/8" "$SLOTS/9" "$SLOTS/10"
# children of the plan's worktrees count as the plan's checkouts, as `children_of` finds them: a branch with an Orca prefix
# (codex/<task branch>--qa in a sibling directory) and a plan branch known only through Orca's lineage (any
# directory); a slot in a checkout that is neither stays unnamed
git -C "$S" worktree add -q "$TMP/slot-pfx-child" -b codex/feat/core/demo-gw--qa "$SG" 2>/dev/null
git -C "$S" worktree add -q "$TMP/slot-lineage-child" -b codex/feat/core/demo-gw-slot-lineage "$SG" 2>/dev/null
git -C "$S" worktree add -q "$TMP/slot-unrelated" -b slot-unrelated-br "$SG" 2>/dev/null
mkdir -p "$SLOTS/5" "$SLOTS/6" "$SLOTS/7"
for n in 5:slot-pfx-child:7001 6:slot-lineage-child:7002 7:slot-unrelated:7003; do
  IFS=: read -r sn sd sp <<<"$n"
  printf '%s\n' "$sp" > "$SLOTS/$sn/pid"; printf '%s\n' "$sp" > "$SLOTS/$sn/winpid"; wtp "$TMP/$sd" > "$SLOTS/$sn/checkout"; printf '2026-11-11T05:0%s:00Z\n' "$sn" > "$SLOTS/$sn/started"
done
export FAKE_ORCA_WT="$TMP/orca-wt-slots.json"
jq -n --arg p "$(wtp "$S")" --arg c "$(wtp "$TMP/slot-lineage-child")" \
  '{ok:true,result:{worktrees:[{id:"r::int",path:$p,parentWorktreeId:null},{id:"r::lc",path:$c,parentWorktreeId:"r::int"}]}}' > "$FAKE_ORCA_WT"
RPG_FACTORY_PROCESS_TABLE="$SLOTP" opath "status names a slot held in a prefixed child worktree (codex/<task branch>--qa)" 0 "^Slots: slot 5 held by PID 7001 in .*slot-pfx-child since 2026-11-11T05:05:00Z" status "$G"
RPG_FACTORY_PROCESS_TABLE="$SLOTP" opath "status names a slot held in a lineage-only child worktree" 0 "^Slots: slot 6 held by PID 7002 in .*slot-lineage-child since 2026-11-11T05:06:00Z" status "$G"
RPG_FACTORY_PROCESS_TABLE="$SLOTP" oref "a slot in an unrelated worktree of the repo is not named" "slot 7 held" status "$G"
RPG_FACTORY_PROCESS_TABLE="$SLOTP" opath "cleanup names the prefixed child's slot" 1 "^  SLOT slot 5 held by PID 7001 in .*slot-pfx-child" cleanup "$G"
RPG_FACTORY_PROCESS_TABLE="$SLOTP" opath "cleanup names the lineage-only child's slot" 1 "^  SLOT slot 6 held by PID 7002 in .*slot-lineage-child" cleanup "$G"
RPG_FACTORY_PROCESS_TABLE="$SLOTP" oref "cleanup does not name the unrelated worktree's slot" "slot 7 held" cleanup "$G"
RPG_FACTORY_PROCESS_TABLE="$SLOTP" oref "child slot lines never carry a kill command" "$NOKILL" status "$G"
# Orca unavailable: the naming rule alone still names the prefixed child, never the lineage-only one
RPG_FACTORY_PROCESS_TABLE="$SLOTP" FAKE_ORCA_MODE=error opath "orca failing: the prefixed child's slot is still named" 0 "^Slots: slot 5 held by PID 7001" status "$G"
RPG_FACTORY_PROCESS_TABLE="$SLOTP" FAKE_ORCA_MODE=error oref "orca failing: lineage-only slot is not named and no traceback" "slot 6 held|Traceback" status "$G"
unset FAKE_ORCA_WT
git -C "$S" worktree remove --force "$TMP/slot-pfx-child"; git -C "$S" worktree remove --force "$TMP/slot-lineage-child"
git -C "$S" worktree remove --force "$TMP/slot-unrelated"
git -C "$S" branch -q -D codex/feat/core/demo-gw--qa codex/feat/core/demo-gw-slot-lineage slot-unrelated-br
# a slot left by a verify dispatch: a live holder in a task worktree of the plan (gw's worktree or its child
# <task branch>--*) after that task's verify reported (a qa verdict newer than the slot's start) or its Orca worker in
# that checkout was released is flagged LEFT BY VERIFY with the stop command for that PID only (taskkill with a Windows
# PID, else kill); a verdict older than the slot's start, a dead holder or a slot outside task worktrees is not flagged;
# status never runs the command (fake slots and a fake process table only)
rm -rf "$SLOTS"; mkdir -p "$SLOTS"
git -C "$S" worktree add -q "$TMP/slot-gw" -b feat/core/demo-gw "$SG" 2>/dev/null
git -C "$S" worktree add -q "$TMP/slot-gw-verify" -b feat/core/demo-gw--verify "$SG" 2>/dev/null
python3 -B "$P" verdict "$G" --task gw --phase qa --sha "$SG" --by codex --state PASS >/dev/null || echo "verdict failed: gw qa"
LATER="$(python3 -c 'import datetime as d; print((d.datetime.now(d.timezone.utc) + d.timedelta(hours=1)).strftime("%Y-%m-%dT%H:%M:%SZ"))')"
RELEASED="$(python3 -c 'import datetime as d; print((d.datetime.now(d.timezone.utc) + d.timedelta(hours=2)).strftime("%Y-%m-%d %H:%M:%S"))')"
# lslot <n> <pid> <winpid|-> <checkout> <started>
lslot() { mkdir -p "$SLOTS/$1"; printf '%s\n' "$2" > "$SLOTS/$1/pid"; [ "$3" = - ] || printf '%s\n' "$3" > "$SLOTS/$1/winpid"
  printf '%s\n' "$4" > "$SLOTS/$1/checkout"; printf '%s\n' "$5" > "$SLOTS/$1/started"; }
lslot 21 7101 7102 "$(wtp "$TMP/slot-gw")" 2026-11-11T05:00:00Z        # older than the qa verdict, Windows PID: taskkill
lslot 22 7103 - "$(wtp "$TMP/slot-gw-verify")" 2026-11-11T05:00:00Z    # the task's child worktree, no Windows PID: kill
lslot 23 7104 7104 "$(wtp "$TMP/slot-gw")" "$LATER"                   # started after the verdict: not flagged
lslot 24 7105 7105 "$(wtp "$S")" 2026-11-11T05:00:00Z                  # the integration checkout: not a task worktree
lslot 25 7106 7106 "$(wtp "$TMP/slot-gw")" 2026-11-11T05:00:00Z       # holder gone: not flagged
jq -n '[7101,7102,7103,7104,7105] | map({pid:.,ppid:1,name:"bash.exe",command:"bash tests/run-all.sh",started:"2026-11-11T05:00:00"})' > "$TMP/proc-left.json"
LEFTP="$TMP/proc-left.json"
RPG_FACTORY_PROCESS_TABLE="$LEFTP" opath "status flags a live slot in the task worktree after the task's qa verdict, with taskkill for its Windows PID" 0 "^Slots: LEFT BY VERIFY slot 21 held by PID 7101 \(Windows PID 7102\) in .*slot-gw since 2026-11-11T05:00:00Z \(alive\): task gw: verify reported (qa|review) [A-Z_]+( \(subtask [^)]*\))? at ${SG:0:10} \([^)]*\) after the run started; stop that PID only: taskkill //PID 7102 //T //F \(status never runs it\)$" status "$G"
RPG_FACTORY_PROCESS_TABLE="$LEFTP" opath "status flags a slot in the task's child worktree, kill <pid> without a Windows PID" 0 "^Slots: LEFT BY VERIFY slot 22 held by PID 7103 in .*slot-gw-verify since 2026-11-11T05:00:00Z \((alive|liveness unknown)\): task gw: verify reported (qa|review) .*; stop that PID only: kill 7103 \(status never runs it\)$" status "$G"
RPG_FACTORY_PROCESS_TABLE="$LEFTP" opath "the stop command is first in Next" 0 "^Next: taskkill //PID 7102 //T //F$" status "$G"
RPG_FACTORY_PROCESS_TABLE="$LEFTP" opath "the task row names the left slot and its stop command" 0 "note: test slot 21 \(PID 7101\) in .*slot-gw left by the verify session \(verify reported (qa|review) .*\): stop that PID only: taskkill //PID 7102 //T //F$" status "$G"
RPG_FACTORY_PROCESS_TABLE="$LEFTP" opath "a flagged slot keeps its plain Slots: line" 0 "^Slots: slot 21 held by PID 7101 \(Windows PID 7102\) in .*slot-gw since 2026-11-11T05:00:00Z \(alive\)" status "$G"
RPG_FACTORY_PROCESS_TABLE="$LEFTP" oref "a slot started after the task's last verdict is not flagged" "LEFT BY VERIFY slot 23 |kill 7104" status "$G"
RPG_FACTORY_PROCESS_TABLE="$LEFTP" oref "a slot outside the task worktrees (integration checkout) is not flagged" "LEFT BY VERIFY slot 24 |kill 7105" status "$G"
RPG_FACTORY_PROCESS_TABLE="$LEFTP" oref "a slot whose holder is gone is not flagged" "LEFT BY VERIFY slot 25 |kill 7106" status "$G"
RPG_FACTORY_PROCESS_TABLE="$LEFTP" oref "cleanup prints no LEFT BY VERIFY line and no stop command" "LEFT BY VERIFY|taskkill //PID|kill 710" cleanup "$G"
PATH="$fpath" RPG_FACTORY_PROCESS_TABLE="$LEFTP" python3 -B "$P" status --json "$G" > "$TMP/so-left.json" 2> "$TMP/se-left.txt"; rc=$?
if [ $rc = 0 ] && grep -q "^Slots: LEFT BY VERIFY slot 21 held by PID 7101 .*taskkill //PID 7102 //T //F" "$TMP/se-left.txt" \
   && jq -e '.next[0] == "taskkill //PID 7102 //T //F" and (.slots | map(.slot) | sort) == ["21", "22", "23", "24", "25"]
     and all(.slots[]; has("left_by") | not)' "$TMP/so-left.json" >/dev/null && python3 - "$ROOT" "$TMP/so-left.json" <<'PY'
import importlib.util, json, sys
spec = importlib.util.spec_from_file_location("lint", sys.argv[1] + "/scripts/checks/artifact-lint.py")
m = importlib.util.module_from_spec(spec); spec.loader.exec_module(m)
schema = json.load(open(sys.argv[1] + "/docs/schemas/pipeline-status.schema.json", encoding="utf-8"))
out = json.load(open(sys.argv[2], encoding="utf-8"))
assert not m.schema_errors(out, schema, schema), m.schema_errors(out, schema, schema)
PY
then pass=$((pass + 1)); echo "PASS  status --json: the LEFT BY VERIFY line on stderr, the stop command first in next, schema-valid"
else fail=$((fail + 1)); echo "FAIL  status --json LEFT BY VERIFY (rc $rc)"; grep "LEFT BY" "$TMP/se-left.txt" | head -3; jq -c '.next' "$TMP/so-left.json" 2>/dev/null; fi
# released: slot 23 started after the verdict; a verify worker of gw's Run (Orca task title `verify demo/gw`) in that
# checkout released after the slot's start flags it; a worker released in another checkout, or released before the
# start, does not; an implement worker released there, or a worker whose task title is unknown, flags nothing
GOL=$(plan gate-orca-left "$(sed 's/"id":"gw","repo":"srv"/"id":"gw","repo":"srv","orca_run":"run:run_L"/' "$G")")
# lw <dispatch> <checkout> <releaseCompletedAt> <Orca task id>: a settled, released full worker-list row of Run run_L
lw() { jq -nc --arg d "$1" --arg p "$2" --arg c "$3" --arg t "$4" '{dispatchId:$d,runId:"run_L",taskId:$t,workerState:"succeeded",
  dispatchStatus:"completed",terminalState:"released",resource:{ownershipState:"released",releaseState:"released",
  worktreeId:("repo-id::" + $p),releaseRequestedAt:$c,releaseCompletedAt:$c},
  projection:{taskId:$t,stage:{detail:"settled"},workspace:{id:("repo-id::" + $p)},resource:{state:"released"}}}'; }
jq -n '{ok:true,result:{tasks:[{id:"task_v",status:"completed",title:"verify demo/gw"},
  {id:"task_vs",status:"completed",title:"verify demo/gw/nits"},{id:"task_i",status:"completed",title:"implement demo/gw/nits"},
  {id:"task_f",status:"completed",title:"fix demo/gw"}]}}' > "$TMP/tasks-left.json"
export FAKE_ORCA_TASKS="$TMP/tasks-left.json"
jq -n --argjson a "$(lw ctx_vfy "$(wtp "$TMP/slot-gw")" "$RELEASED" task_v)" --argjson b "$(lw ctx_other "$(wtp "$S")" "$RELEASED" task_v)" \
  '{ok:true,result:{workers:[$a,$b],page:{hasMore:false,nextCursor:null}}}' > "$TMP/workers-left.json"
FAKE_ORCA_JSON="$TMP/workers-left.json" RPG_FACTORY_PROCESS_TABLE="$LEFTP" opath "a verify worker of the task's Run released in the slot's checkout after its start flags the slot" 0 "^Slots: LEFT BY VERIFY slot 23 held by PID 7104 in .*slot-gw since $LATER \(alive\): task gw: its Orca worker ctx_vfy was released \($RELEASED\) after the run started; stop that PID only: taskkill //PID 7104 //T //F \(status never runs it\)$" status "$GOL"
FAKE_ORCA_JSON="$TMP/workers-left.json" RPG_FACTORY_PROCESS_TABLE="$LEFTP" oref "a worker released in another checkout flags no slot there" "LEFT BY VERIFY slot 24 |ctx_other" status "$GOL"
# a subtask verify (title verify demo/gw/nits) counts; its task id only in projection.taskId is enough
jq -n --argjson a "$(lw ctx_vsub "$(wtp "$TMP/slot-gw")" "$RELEASED" task_vs | jq -c 'del(.taskId)')" \
  '{ok:true,result:{workers:[$a],page:{hasMore:false,nextCursor:null}}}' > "$TMP/workers-left-sub.json"
FAKE_ORCA_JSON="$TMP/workers-left-sub.json" RPG_FACTORY_PROCESS_TABLE="$LEFTP" opath "a subtask verify worker (task id in projection.taskId) flags the slot" 0 "^Slots: LEFT BY VERIFY slot 23 held by PID 7104 .*: task gw: its Orca worker ctx_vsub was released" status "$GOL"
jq -n --argjson a "$(lw ctx_impl "$(wtp "$TMP/slot-gw")" "$RELEASED" task_i)" --argjson b "$(lw ctx_fix "$(wtp "$TMP/slot-gw")" "$RELEASED" task_f)" \
  '{ok:true,result:{workers:[$a,$b],page:{hasMore:false,nextCursor:null}}}' > "$TMP/workers-left-impl.json"
FAKE_ORCA_JSON="$TMP/workers-left-impl.json" RPG_FACTORY_PROCESS_TABLE="$LEFTP" oref "an implement or fix worker released in the slot's checkout flags nothing" "LEFT BY VERIFY slot 23 |ctx_impl|ctx_fix" status "$GOL"
FAKE_ORCA_TASKS= FAKE_ORCA_JSON="$TMP/workers-left.json" RPG_FACTORY_PROCESS_TABLE="$LEFTP" oref "task-list failing: a released worker's title is unknown, no opinion" "LEFT BY VERIFY slot 23 |ctx_vfy|Traceback" status "$GOL"
jq -n --argjson a "$(lw ctx_vfy "$(wtp "$TMP/slot-gw")" "2026-11-11 04:00:00" task_v)" \
  '{ok:true,result:{workers:[$a],page:{hasMore:false,nextCursor:null}}}' > "$TMP/workers-left-old.json"
FAKE_ORCA_JSON="$TMP/workers-left-old.json" RPG_FACTORY_PROCESS_TABLE="$LEFTP" oref "a worker released before the slot's start flags nothing" "LEFT BY VERIFY slot 23 " status "$GOL"
: > "$FAKE_ORCA_LOG"
FAKE_ORCA_JSON="$TMP/workers-left.json" RPG_FACTORY_PROCESS_TABLE="$LEFTP" PATH="$fpath" python3 -B "$P" status "$GOL" >/dev/null 2>&1
if [ "$(grep -c 'worker-list' "$FAKE_ORCA_LOG")" = 1 ] && [ "$(grep -c 'task-list' "$FAKE_ORCA_LOG")" = 1 ] \
   && grep -qx "orchestration task-list --run run_L --json" <(tr -d '\r' < "$FAKE_ORCA_LOG")
then pass=$((pass + 1)); echo "PASS  the released-worker check reuses the one worker-list call of status and reads the titles with one task-list call"
else fail=$((fail + 1)); echo "FAIL  status called worker-list or task-list more than once"; cat "$FAKE_ORCA_LOG"; fi
unset FAKE_ORCA_TASKS
git -C "$S" worktree remove --force "$TMP/slot-gw"; git -C "$S" worktree remove --force "$TMP/slot-gw-verify"
git -C "$S" branch -q -D feat/core/demo-gw feat/core/demo-gw--verify
rm -rf "$SLOTS"

case_end settled-workers
fi

if has_case orca-first; then
case_start
echo "-- Orca first: --runner agent inside a reachable Orca session needs --orca-unavailable"
# the fake orca's `status --json` answers reachable unless FAKE_ORCA_REACHABLE=false
inorca() { PATH="$fpath" ORCA_WORKTREE_ID=x "$@"; }
inorca expect "inside Orca: dispatch --runner agent exits 2 naming --runner orca" 2 "ORCA_WORKTREE_ID is set.*use --runner orca" dispatch "$OK" --task integration:client --phase qa --sha abc1234 --runner agent
inorca expect "inside Orca: the refusal names --orca-unavailable REASON" 2 "needs --orca-unavailable REASON" dispatch "$OK" --task c1 --phase lead --runner agent
inorca refute "inside Orca: the refusal prints no agent call" '"subagent_type"' dispatch "$OK" --task c1 --phase lead --runner agent
inorca expect "inside Orca: planner --runner agent exits 2 too" 2 "use --runner orca" planner --request "add a thing" --runner agent
PATH="$fpath" ORCA_AGENT_HOOK_ENDPOINT=e expect "inside Orca (ORCA_AGENT_HOOK_ENDPOINT only): refused" 2 "ORCA_AGENT_HOOK_ENDPOINT is set" planner --request "add a thing" --runner agent
inorca expect "inside Orca with --orca-unavailable: the planner prompt opens with the reason" 0 '"prompt": "Orca unavailable: quota hit\. This session runs through' planner --request "add a thing" --runner agent --orca-unavailable "quota hit"
inorca expect "inside Orca with --orca-unavailable: the agent call's prompt names the reason (whitespace collapsed)" 0 '\\nOrca unavailable: quota hit\. This session runs through the Claude Code Agent-tool fallback' dispatch "$OK" --task integration:client --phase qa --sha abc1234 --runner agent --orca-unavailable 'quota   hit'
inorca expect "inside Orca with --orca-unavailable: stderr note" 0 "Orca unavailable \(quota hit\)" planner --request "add a thing" --runner agent --orca-unavailable "quota hit"
inorca expect "inside Orca with --orca-unavailable: the lead prompt passes the flag on" 0 "pass --orca-unavailable with it to every factory-pipeline.py planner or dispatch" dispatch "$OK" --task c1 --phase lead --runner agent --orca-unavailable "quota hit"
expect "outside Orca with --orca-unavailable: the reason is named too" 0 "Orca unavailable: quota hit\." planner --request "add a thing" --runner agent --orca-unavailable "quota hit"
inorca expect "inside Orca: the default runner is orca" 0 "^orca orchestration worker-start " planner --request "add a thing"
inorca refute "inside Orca: the default runner is not print" "^# agent:" planner --request "add a thing"
expect "outside Orca: the default runner is print" 0 "^# agent: " planner --request "add a thing"
PATH="$fpath" expect "orca reachable but no ORCA_* variable: the default runner is print" 0 "^# agent: " planner --request "add a thing"
PATH="$fpath" expect "orca reachable but no ORCA_* variable: --runner agent as before" 0 '"subagent_type": "general-purpose"' planner --request "add a thing" --runner agent
FAKE_ORCA_REACHABLE=false inorca expect "Orca env set, runtime unreachable: --runner agent as before" 0 '"subagent_type": "general-purpose"' planner --request "add a thing" --runner agent
FAKE_ORCA_REACHABLE=false inorca expect "Orca env set, runtime unreachable: the default runner is print" 0 "^# agent: " planner --request "add a thing"
noorca=$(IFS=:; for d in $PATH; do [ -e "$d/orca" ] || [ -e "$d/orca.cmd" ] || [ -e "$d/orca.exe" ] || printf '%s:' "$d"; done)
PATH="${noorca%:}" ORCA_WORKTREE_ID=x expect "Orca env set, orca not on PATH: --runner agent as before" 0 '"subagent_type": "general-purpose"' dispatch "$OK" --task integration:client --phase qa --sha abc1234 --runner agent
inorca expect "--orca-unavailable with --runner orca is a usage error" 2 "--orca-unavailable REASON goes with --runner agent only" planner --request "add a thing" --runner orca --orca-unavailable x
expect "--orca-unavailable without --runner is a usage error" 2 "goes with --runner agent only" planner --request "add a thing" --orca-unavailable x
expect "--orca-unavailable with a blank reason is a usage error" 2 "--orca-unavailable needs a REASON" planner --request "add a thing" --runner agent --orca-unavailable "  "
git -C "$S" worktree remove "$TMP/feat-core-demo--qa"; git -C "$S" worktree remove "$TMP/int-helper"; git -C "$S" worktree remove "$TMP/foreign-sibling"; git -C "$S" worktree remove "$TMP/foreign-lineage"
git -C "$S" branch -q -D feat/core/demo--qa feat/core/demo-gw-int-helper feat/skills/vfx-graph isolated-qa
if python3 -B "$P" status --json "$G" 2>/dev/null | jq -e '.integration_children == []' >/dev/null
then pass=$((pass + 1)); echo "PASS  integration children removed: status lists none"
else fail=$((fail + 1)); echo "FAIL  integration_children after removal"; fi

case_end orca-first
fi

if has_case review-findings; then
case_start
echo "-- review findings"
# (the step is impl-risk, or a fix round's step: plan id demo shares its verdicts with verdict-gate's FAIL of gw)
expect "--agent cannot swap the planned implementer" 2 "is planned for claude \(step [a-z0-9-]+\); set .implementer: codex. in the plan \(review and QA avoid it\)" dispatch "$OK" --task gw --phase implement --agent codex
X=$(plan alias "{$HEAD,\"repos\":{\"cli2\":{\"path\":\"ws/IndieRPGMMOAdventure\"}},\"tasks\":[
 {\"id\":\"a\",\"repo\":\"client\",\"objective\":\"o\",\"paths\":[\"Assets/A/\"],\"acceptance\":[\"a\"]},
 {\"id\":\"b\",\"repo\":\"cli2\",\"objective\":\"o\",\"paths\":[\"Assets/A/x.cs\"],\"acceptance\":[\"a\"]}]}")
expect "two keys for one Unity checkout: overlap still found" 1 "ERROR tasks a and b own overlapping paths" validate "$X"
X=$(plan alias2 "{$HEAD,\"repos\":{\"cli2\":{\"path\":\"ws/IndieRPGMMOAdventure\"}},\"tasks\":[
 {\"id\":\"a\",\"repo\":\"client\",\"objective\":\"o\",\"paths\":[\"Assets/A/\"],\"acceptance\":[\"a\"]},
 {\"id\":\"b\",\"repo\":\"cli2\",\"objective\":\"o\",\"paths\":[\"Assets/B/\"],\"acceptance\":[\"a\"]}]}")
expect "two keys for one Unity checkout: still one task per wave" 0 "^Wave 2: b$" validate "$X"
# status and dispatch serialize by checkout too: two plan aliases of one Unity checkout are never both ready
X=$(plan alias3 "{\"schema\":\"rpg-factory.pipeline-plan/1\",\"id\":\"alias3\",\"title\":\"Alias\",\"topic\":\"feat/core/alias3\",
 \"repos\":{\"u1\":{\"path\":\"ws/IndieRPGMMOAdventure\",\"base\":\"develop\"},\"u2\":{\"path\":\"ws/IndieRPGMMOAdventure\",\"base\":\"develop\"}},\"tasks\":[
 {\"id\":\"a\",\"repo\":\"u1\",\"objective\":\"o\",\"paths\":[\"Assets/A/\"],\"acceptance\":[\"a\"]},
 {\"id\":\"b\",\"repo\":\"u2\",\"objective\":\"o\",\"paths\":[\"Assets/B/\"],\"acceptance\":[\"a\"]}]}")
if python3 -B "$P" status --json "$X" 2>/dev/null | python3 -c 'import json,sys; o=json.load(sys.stdin); r={t["id"]:t for t in o["tasks"]}
assert o["ready"]==["a"], o["ready"]
assert r["b"]["next"] is None and any(n=="waits for a" for n in r["b"]["notes"]), r["b"]'
then pass=$((pass + 1)); echo "PASS  status: two aliases of one Unity checkout are never both ready (b waits for a)"
else fail=$((fail + 1)); echo "FAIL  status alias serialization"; python3 -B "$P" status "$X" 2>&1 | head -20; fi
expect "dispatch warns the second alias task that the first has no QA PASS" 0 "takes one task at a time: task a has no QA PASS yet" dispatch "$X" --task b --phase lead --runner print
# after task a's review and per-task QA PASS (task b not started), the checkout is b's: no integration QA of either
# alias runs beside b's task lead, and the aliases' integration QAs run one at a time once b passed its QA too
gi "$C" checkout -qb feat/core/alias3 develop; mkdir -p "$C/Assets/A" "$C/Assets/B"
echo a > "$C/Assets/A/al.cs"; gi "$C" add Assets/A; gi "$C" commit -qm "feat: alias a"; UA=$(git -C "$C" rev-parse HEAD)
python3 -B "$P" verdict "$X" --task a --phase review --sha "$UA" --by codex --state PASS >/dev/null
python3 -B "$P" verdict "$X" --task a --phase qa --sha "$UA" --by codex --state PASS >/dev/null
if python3 -B "$P" status --json "$X" 2>/dev/null | python3 -c 'import json,sys; o=json.load(sys.stdin); r={t["id"]:t for t in o["tasks"]}
assert o["ready"]==["b"] and o["ready_wave"]==2, (o["ready"], o["ready_wave"])
assert r["a"]["phase"]=="qa" and r["a"]["next"] is None, r["a"]
assert "--task b --phase lead" in r["b"]["next"] and "integration:" not in json.dumps(o), r["b"]'
then pass=$((pass + 1)); echo "PASS  status: after the first alias task's QA only the next task lead is offered (no integration QA)"
else fail=$((fail + 1)); echo "FAIL  status alias integration QA beside a task lead"; python3 -B "$P" status "$X" 2>&1 | head -20; fi
expect "dispatch warns an alias's integration QA while a task of the checkout has no QA PASS" 0 "u1 takes one task at a time: task b has no QA PASS yet" dispatch "$X" --task integration:u1 --phase qa --sha "$UA" --runner print
expect "integrator: an alias waits for every task of its checkout to pass QA" 2 "u1 takes one task at a time: task b has no QA PASS yet; start the integrator after it" dispatch "$X" --task integration:u1 --phase integrate --runner print
refute "integrator: an alias waiting for a task prints no session spec" "^Integrator for plan" dispatch "$X" --task integration:u1 --phase integrate --runner print
echo b > "$C/Assets/B/al.cs"; gi "$C" add Assets/B; gi "$C" commit -qm "feat: alias b"; UB=$(git -C "$C" rev-parse HEAD)
python3 -B "$P" verdict "$X" --task b --phase review --sha "$UB" --by codex --state PASS >/dev/null
python3 -B "$P" verdict "$X" --task b --phase qa --sha "$UB" --by codex --state PASS >/dev/null
expect "integrator: current QA for every alias task allows the first alias" 0 "^Integrator for plan alias3 .*repo u1," dispatch "$X" --task integration:u1 --phase integrate --runner print
expect "integrator: the second alias waits for the first alias's integration QA" 2 "u2 takes one task at a time: integration QA of u1 runs first in this checkout; wait for its verdict" dispatch "$X" --task integration:u2 --phase integrate --runner print
# dispatch reads the per-task QA like status: a PASS recorded for an older version of task a is STALE, not PASS
python3 -c 'import json,sys; p=json.load(open(sys.argv[1],encoding="utf-8")); p["tasks"][0]["objective"]="changed"; json.dump(p,open(sys.argv[2],"w",encoding="utf-8"))' "$X" "$TMP/alias3-stale.json"
expect "dispatch: a STALE per-task QA PASS leaves the alias's integration QA open" 0 "u1 takes one task at a time: task a has no QA PASS yet" dispatch "$TMP/alias3-stale.json" --task integration:u1 --phase qa --sha "$UB" --runner print
expect "integrator: a STALE per-task QA PASS blocks the alias's integrator" 2 "^integrate phase: a is candidate, not integrated" dispatch "$TMP/alias3-stale.json" --task integration:u1 --phase integrate --runner print
expect "dispatch: a STALE QA PASS of the serial predecessor still warns the next task lead" 0 "takes one task at a time: task a has no QA PASS yet" dispatch "$TMP/alias3-stale.json" --task b --phase lead --runner print
refute "dispatch: a current QA PASS of every alias task: no warning" "takes one task at a time" dispatch "$X" --task integration:u1 --phase qa --sha "$UB" --runner print
if python3 -B "$P" status --json "$X" 2>/dev/null | python3 -c 'import json,sys; o=json.load(sys.stdin); r={t["id"]:t for t in o["tasks"]}
assert "--task integration:u1 --phase integrate" in r["a"]["next"], r["a"]
assert r["b"]["next"] is None and any("integration QA of u1 runs first" in n for n in r["b"]["notes"]), r["b"]'
then pass=$((pass + 1)); echo "PASS  status: integration QAs of two aliases of one Unity checkout run one at a time"
else fail=$((fail + 1)); echo "FAIL  status alias integration QA order"; python3 -B "$P" status "$X" 2>&1 | head -20; fi
python3 -B "$P" verdict "$X" --task integration:u1 --phase qa --sha "$UB" --by codex --state PASS >/dev/null
expect "integrator: the second alias follows the first alias's integration QA PASS" 0 "^Integrator for plan alias3 .*repo u2," dispatch "$X" --task integration:u2 --phase integrate --runner print
if python3 -B "$P" status --json "$X" 2>/dev/null | python3 -c 'import json,sys; o=json.load(sys.stdin); r={t["id"]:t for t in o["tasks"]}
assert r["a"]["phase"]=="qa" and r["a"]["next"] is None, r["a"]
assert "--task integration:u2 --phase integrate" in r["b"]["next"], r["b"]'
then pass=$((pass + 1)); echo "PASS  status: the second alias's integration QA follows the first one's PASS"
else fail=$((fail + 1)); echo "FAIL  status alias second integration QA"; python3 -B "$P" status "$X" 2>&1 | head -20; fi
python3 -B "$P" verdict "$X" --task integration:u2 --phase qa --sha "$UB" --by codex --state PASS >/dev/null
refute "gate: the aliases' tasks share the integration branch, so neither alias's changes are stray" "changes outside every task's owned paths" gate "$X" --no-run-checks
expect "gate: two aliases of one Unity checkout with every verdict are READY_FOR_PR" 0 "READY_FOR_PR" gate "$X" --no-run-checks
# a dependent no-worktree task owning its predecessor's path: the predecessor's commits on the shared integration
# branch are not its own, so it is no review candidate before the predecessor's verdict and its own commit
X=$(plan uov "{\"schema\":\"rpg-factory.pipeline-plan/1\",\"id\":\"uov\",\"title\":\"Uov\",\"topic\":\"feat/core/uov\",
 \"repos\":{\"u1\":{\"path\":\"ws/IndieRPGMMOAdventure\",\"base\":\"develop\"}},\"tasks\":[
 {\"id\":\"a\",\"repo\":\"u1\",\"objective\":\"o\",\"paths\":[\"Assets/U/\"],\"acceptance\":[\"a\"]},
 {\"id\":\"b\",\"repo\":\"u1\",\"objective\":\"o\",\"paths\":[\"Assets/U/\"],\"acceptance\":[\"a\"],\"deps\":[\"a\"]}]}")
gi "$C" checkout -qb feat/core/uov develop; mkdir -p "$C/Assets/U"
echo a > "$C/Assets/U/u.cs"; gi "$C" add Assets/U; gi "$C" commit -qm "feat: uov a"; VA=$(git -C "$C" rev-parse HEAD)
echo wip > "$C/Assets/U/wip.cs"  # the predecessor's uncommitted work in the shared path is not b's
if python3 -B "$P" status --json "$X" 2>/dev/null | python3 -c 'import json,sys; o=json.load(sys.stdin); r={t["id"]:t for t in o["tasks"]}
assert r["a"]["phase"]=="candidate" and "--task a --phase verify --sha "+sys.argv[1] in r["a"]["next"], r["a"]
assert r["b"]["phase"]=="pending" and r["b"]["next"] is None and any(n=="waits for a" for n in r["b"]["notes"]), r["b"]
assert "--task b --phase review" not in json.dumps(o), o' "$VA"
then pass=$((pass + 1)); echo "PASS  status: a dependent no-worktree task with the same path is pending before its predecessor's QA (no review at a's commit)"
else fail=$((fail + 1)); echo "FAIL  status no-worktree dependent before QA"; python3 -B "$P" status "$X" 2>&1 | head -20; fi
rm -f "$C/Assets/U/wip.cs"
for failed_phase in review qa; do
  python3 -B "$P" verdict "$X" --task a --phase review --sha "$VA" --by codex --state PASS >/dev/null
  python3 -B "$P" verdict "$X" --task a --phase "$failed_phase" --sha "$VA" --by codex --state FAIL >/dev/null
  echo "fix after $failed_phase FAIL" >> "$C/Assets/U/u.cs"
  gi "$C" add Assets/U; gi "$C" commit -qm "fix: uov a after $failed_phase FAIL"; VA=$(git -C "$C" rev-parse HEAD)
  if python3 -B "$P" status --json "$X" 2>/dev/null | python3 -c 'import json,sys; o=json.load(sys.stdin); r={t["id"]:t for t in o["tasks"]}
assert r["a"]["phase"]=="candidate" and "--task a --phase verify --sha "+sys.argv[1] in r["a"]["next"], r["a"]
assert r["b"]["phase"]=="pending" and r["b"]["next"] is None and "waits for a" in r["b"]["notes"], r["b"]
assert "--task b --phase review" not in json.dumps(o), o' "$VA"
  then pass=$((pass + 1)); echo "PASS  status: predecessor fixes after $failed_phase FAIL keep the dependent pending without a review command"
  else fail=$((fail + 1)); echo "FAIL  status dependent after predecessor $failed_phase FAIL"; python3 -B "$P" status "$X" 2>&1 | head -20; fi
done
python3 -B "$P" verdict "$X" --task a --phase review --sha "$VA" --by codex --state PASS >/dev/null
python3 -B "$P" verdict "$X" --task a --phase qa --sha "$VA" --by codex --state PASS >/dev/null
echo b >> "$C/Assets/U/u.cs"; gi "$C" add Assets/U; gi "$C" commit -qm "feat: uov b"; VB=$(git -C "$C" rev-parse HEAD)
if python3 -B "$P" status --json "$X" 2>/dev/null | python3 -c 'import json,sys; o=json.load(sys.stdin); r={t["id"]:t for t in o["tasks"]}
assert r["b"]["phase"]=="candidate" and r["b"]["sha"]==sys.argv[1] and "--task b --phase verify --sha "+sys.argv[1] in r["b"]["next"], r["b"]' "$VB"
then pass=$((pass + 1)); echo "PASS  status: after the predecessor's QA PASS, the dependent task's own commit makes it a candidate at that SHA"
else fail=$((fail + 1)); echo "FAIL  status no-worktree dependent after QA"; python3 -B "$P" status "$X" 2>&1 | head -20; fi
# a delta re-QA of earlier tasks at a later HEAD moves their current QA PASS to HEAD: the later tasks of the serial chain
# keep their own commits (they start at the newest predecessor PASS before their own evidence), a task that never started
# stays pending, and the integrator accepts the chain. All tasks own one path, as in the field case.
RT='{"repo":"u1","objective":"o","paths":["Assets/R/"],"acceptance":["a"]'
X3=$(plan ras3 "{\"schema\":\"rpg-factory.pipeline-plan/1\",\"id\":\"ras3\",\"title\":\"Ras3\",\"topic\":\"feat/core/ras\",
 \"repos\":{\"u1\":{\"path\":\"ws/IndieRPGMMOAdventure\",\"base\":\"develop\"}},\"tasks\":[
 {\"id\":\"a\",${RT:1}},{\"id\":\"b\",${RT:1},\"deps\":[\"a\"]},{\"id\":\"c\",${RT:1},\"deps\":[\"b\"]}]}")
X4=$(plan ras4 "{\"schema\":\"rpg-factory.pipeline-plan/1\",\"id\":\"ras4\",\"title\":\"Ras4\",\"topic\":\"feat/core/ras\",
 \"repos\":{\"u1\":{\"path\":\"ws/IndieRPGMMOAdventure\",\"base\":\"develop\"}},\"tasks\":[
 {\"id\":\"a\",${RT:1}},{\"id\":\"b\",${RT:1},\"deps\":[\"a\"]},{\"id\":\"c\",${RT:1},\"deps\":[\"b\"]},{\"id\":\"d\",${RT:1},\"deps\":[\"c\"]}]}")
gi "$C" checkout -qb feat/core/ras develop; mkdir -p "$C/Assets/R"
for t in a b c; do
  echo "$t" >> "$C/Assets/R/r.cs"; gi "$C" add Assets/R; gi "$C" commit -qm "feat: ras $t"; RS=$(git -C "$C" rev-parse HEAD)
  for PX in "$X3" "$X4"; do
    for ph in review qa; do python3 -B "$P" verdict "$PX" --task "$t" --phase "$ph" --sha "$RS" --by codex --state PASS >/dev/null; done
  done
done
for t in a b c; do for PX in "$X3" "$X4"; do
  python3 -B "$P" verdict "$PX" --task "$t" --phase qa --sha "$RS" --by claude --state PASS >/dev/null
done; done
if python3 -B "$P" status --json "$X4" 2>/dev/null | python3 -c 'import json,sys; o=json.load(sys.stdin); r={t["id"]:t for t in o["tasks"]}
for t in "abc":
    assert r[t]["phase"] in ("integrated","qa"), (t, r[t])
nxt=r["d"]["next"] or ""
assert r["d"]["phase"]=="pending" and "--task d --phase lead" in nxt, r["d"]
assert "--phase verify" not in nxt and "--phase review" not in nxt, r["d"]'
then pass=$((pass + 1)); echo "PASS  status: a no-worktree chain re-QAed at HEAD keeps its phases, a task that never started stays pending"
else fail=$((fail + 1)); echo "FAIL  status no-worktree chain after a delta re-QA"; python3 -B "$P" status "$X4" 2>&1 | head -30; fi
expect "integrator: a no-worktree chain re-QAed at HEAD is accepted" 0 "^Integrator for plan" dispatch "$X3" --task integration:u1 --phase integrate --runner print
refute "integrator: a no-worktree chain re-QAed at HEAD is not reported as not integrated" "not integrated" dispatch "$X3" --task integration:u1 --phase integrate --runner print
# edge: the predecessor has an older QA PASS, a fix commit and a re-QA PASS; the next task has only a lead report at
# the re-QA sha (no commit of its own): the predecessor's fix commit is not its own, so it stays pending
X5=$(plan ras5 "{\"schema\":\"rpg-factory.pipeline-plan/1\",\"id\":\"ras5\",\"title\":\"Ras5\",\"topic\":\"feat/core/ras5\",
 \"repos\":{\"u1\":{\"path\":\"ws/IndieRPGMMOAdventure\",\"base\":\"develop\"}},\"tasks\":[
 {\"id\":\"p\",\"repo\":\"u1\",\"objective\":\"o\",\"paths\":[\"Assets/S/\"],\"acceptance\":[\"a\"]},
 {\"id\":\"q\",\"repo\":\"u1\",\"objective\":\"o\",\"paths\":[\"Assets/S/\"],\"acceptance\":[\"a\"],\"deps\":[\"p\"]}]}")
gi "$C" checkout -qb feat/core/ras5 develop; mkdir -p "$C/Assets/S"
echo p > "$C/Assets/S/s.cs"; gi "$C" add Assets/S; gi "$C" commit -qm "feat: ras5 p"; S1=$(git -C "$C" rev-parse HEAD)
for ph in review qa; do python3 -B "$P" verdict "$X5" --task p --phase "$ph" --sha "$S1" --by codex --state PASS >/dev/null; done
echo fix >> "$C/Assets/S/s.cs"; gi "$C" add Assets/S; gi "$C" commit -qm "fix: ras5 p"; S2=$(git -C "$C" rev-parse HEAD)
for ph in review qa; do python3 -B "$P" verdict "$X5" --task p --phase "$ph" --sha "$S2" --by codex --state PASS >/dev/null; done
python3 -B "$P" report "$X5" --task q --sha "$S2" --body "q blocked before its first commit" >/dev/null
if python3 -B "$P" status --json "$X5" 2>/dev/null | python3 -c 'import json,sys; o=json.load(sys.stdin); r={t["id"]:t for t in o["tasks"]}
assert r["q"]["phase"]=="pending", r["q"]
assert "--task q --phase verify" not in json.dumps(o) and "--task q --phase review" not in json.dumps(o), o'
then pass=$((pass + 1)); echo "PASS  status: a lead report at the predecessor's re-QA sha without an own commit stays pending"
else fail=$((fail + 1)); echo "FAIL  status lead report at the predecessor PASS sha"; python3 -B "$P" status "$X5" 2>&1 | head -30; fi
gi "$C" checkout -q feat/core/demo
X=$(plan norm "{$HEAD,\"tasks\":[
 {\"id\":\"a\",\"repo\":\"server\",\"objective\":\"o\",\"paths\":[\"./backend/gateway\"],\"acceptance\":[\"a\"]},
 {\"id\":\"b\",\"repo\":\"server\",\"objective\":\"o\",\"paths\":[\"backend\\\\gateway\\\\x.go\"],\"acceptance\":[\"a\"]}]}")
expect "./ and backslash spellings of one path overlap" 1 "ERROR tasks a and b own overlapping paths" validate "$X"
X=$(ctx br '{"repos":[{"repo":"server","touched":["server.gateway"],"files":[{"path":"a","source":"branch"},{"path":"b","source":"branch"},{"path":"c","source":"branch"},{"path":"d","source":"branch"},{"path":"e","source":"branch"},{"path":"f","source":"branch"},{"path":"g","source":"branch"}],"contracts":[],"generated_hits":[]}]}')
expect "files committed on the branch count for the tier" 0 "7 files > 6" tier --context-json "$X"
TP=$(plan tp "{$HEAD,\"repos\":{\"other\":{\"path\":\"ws/rpg-mmo-server\",\"base\":\"develop\"}},\"tasks\":[{\"id\":\"o\",\"repo\":\"other\",\"objective\":\"o\",\"paths\":[\"x/\"],\"acceptance\":[\"a\"]}]}")
out=$(cd "$TMP" && python3 -B "$P" dispatch "$TP" --task o --phase lead --runner agent 2>&1)
if grep -q "Create your own worktree first" <<<"$out" && ! grep -q '"isolation"' <<<"$out"; then pass=$((pass + 1)); echo "PASS  agent fallback for another repo names repo and base, no isolation"
else fail=$((fail + 1)); echo "FAIL  agent fallback placement"; head -c 400 <<<"$out"; fi

case_end review-findings
fi

if has_case tier-plugin; then
case_start
echo "-- tier for a repo the registry does not know (the plugin repo)"
PL=$(plan plug "{$HEAD,\"repos\":{\"plugin\":{\"path\":\"tool\",\"base\":\"develop\"}},\"tasks\":[{\"id\":\"t\",\"repo\":\"plugin\",\"objective\":\"o\",\"paths\":[\"scripts/\"],\"acceptance\":[\"a\"]}]}")
expect "one file of a plan repo: S from the paths alone" 0 '"tier": "S"' tier --json --plan "$PL" --repo plugin --paths scripts/factory-pipeline.py
expect "plan repo tier names its basis" 0 "basis: paths \(repo not in the registry\)" tier --plan "$PL" --repo plugin --paths scripts/a.py
out=$(python3 -B "$P" tier --json --plan "$PL" --repo plugin --paths skills/factory-core/SKILL.md skills/ui-ux/SKILL.md scripts/lib/x.py scripts/y.py tests/z.sh README.md 2>&1)
if python3 -c 'import json,sys; o=json.loads(sys.argv[1]); f=o["facts"]
assert o["tier"]=="M", o["tier"]
assert f["modules"]==["other","scripts","scripts/lib","skills/factory-core","skills/ui-ux","tests"], f["modules"]
assert f["files"]==6 and f["repos"]==["plugin"] and f["contracts"]==[] and f["generated"]==[]' "$out"; then
  pass=$((pass + 1)); echo "PASS  plan repo tier: skills/<name>, scripts/lib, listed dirs and other are modules; M"
else fail=$((fail + 1)); echo "FAIL  plan repo tier facts"; head -c 600 <<<"$out"; fi
out=$(python3 -B "$P" tier --json --plan "$PL" --repo plugin --paths .claude/CLAUDE.md evals/e.json changelog.d/x.md README.md skills/README.md hooks/hooks.json registry/core.json docs/d.md commands/c.md 2>&1)
if python3 -c 'import json,sys; f=json.loads(sys.argv[1])["facts"]
assert f["modules"]==["commands","docs","hooks","other","registry"], f["modules"]' "$out"; then
  pass=$((pass + 1)); echo "PASS  plan repo tier: .claude, evals, changelog.d and root files are one other module"
else fail=$((fail + 1)); echo "FAIL  plan repo tier other module"; head -c 600 <<<"$out"; fi
expect "seven files of a plan repo: above S" 0 "7 files > 6" tier --plan "$PL" --repo plugin --paths scripts/a scripts/b scripts/c scripts/d scripts/e scripts/f scripts/g
expect "tier --plan needs --paths" 2 "needs --repo <plan repo key> and --paths" tier --plan "$PL" --repo plugin
expect "tier --plan with an unknown repo key fails cleanly" 2 "neither a registry repo nor in plan.repos" tier --plan "$PL" --repo nope --paths x
expect "--repo without --plan is a usage error" 2 "go with --plan" tier --repo plugin --paths x
expect "tier <plan> names the right forms, not a factory-context error" 2 "tier takes no positional argument .*tier --plan <plan.json> --repo <key> --paths <files>.*tier -- --repo <key> --paths <files>" tier "$PL"
refute "tier <plan> never reaches factory-context.sh" "factory-context: unknown argument" tier "$PL"
expect "tier <plan> with trailing flags is the same usage error" 2 "tier takes no positional argument" tier --json "$PL" --repo plugin --paths scripts/a.py

case_end tier-plugin
fi

if has_case nudge; then
case_start
echo "-- nudge (a start prompt that stayed unsubmitted in its Orca terminal)"
# a fake `orca` first on PATH: `status --json` is reachable unless FAKE_ORCA_REACHABLE=false, `terminal list` prints the
# $FAKE_ORCA_TERMS file whatever worktree is asked for (the verb must filter by worktreePath itself), `terminal read`
# prints $FAKE_ORCA_SCREENS/<handle>.json (exit 1 when there is none), `terminal send` succeeds unless FAKE_ORCA_SEND=fail,
# `orchestration worker-list` prints the $FAKE_ORCA_WORKERS file (exit 1 when unset), `orchestration worker-show` prints
# $FAKE_ORCA_SHOWS/<dispatch>.json (exit 1 when there is none);
# every call is logged to $FAKE_ORCA_LOG with a carriage return argument shown as <CR>. On Windows the fake is a .cmd shim
# (cmd.exe drops a bare CR argument, and the verb refuses to send through a batch shim), so the send assertions below
# depend on $RPGF_WINDOWS.
NB="$TMP/nudgebin"; mkdir -p "$NB" "$TMP/nd-screens"
cat > "$NB/fake_orca.py" <<'PY'
import json, os, sys
sys.stdout.reconfigure(encoding="utf-8")
sys.stderr.reconfigure(encoding="utf-8")
a = sys.argv[1:]
with open(os.environ["FAKE_ORCA_LOG"], "a", encoding="utf-8", newline="\n") as fh:
    fh.write(" ".join(x.replace("\r", "<CR>") for x in a) + "\n")
if a[:2] == ["status", "--json"]:
    reachable = os.environ.get("FAKE_ORCA_REACHABLE", "true") == "true"
    print(json.dumps({"ok": True, "result": {"runtime": {"reachable": reachable}}})); sys.exit(0)
if a[:2] == ["terminal", "list"]:
    print(open(os.environ["FAKE_ORCA_TERMS"], encoding="utf-8").read()); sys.exit(0)
if a[:2] == ["terminal", "read"]:
    path = os.path.join(os.environ["FAKE_ORCA_SCREENS"], a[a.index("--terminal") + 1] + ".json")
    if not os.path.exists(path):
        print("error: terminal not found", file=sys.stderr); sys.exit(1)
    print(open(path, encoding="utf-8").read()); sys.exit(0)
if a[:2] == ["terminal", "send"]:
    if os.environ.get("FAKE_ORCA_SEND") == "fail":
        print("error: send failed", file=sys.stderr); sys.exit(1)
    print(json.dumps({"ok": True, "result": {"send": {"handle": a[a.index("--terminal") + 1], "accepted": True}}})); sys.exit(0)
if a[:2] == ["orchestration", "worker-list"]:
    path = os.environ.get("FAKE_ORCA_WORKERS", "")
    if not path or not os.path.exists(path):
        print("error: run not found", file=sys.stderr); sys.exit(1)
    print(open(path, encoding="utf-8").read()); sys.exit(0)
if a[:2] == ["orchestration", "worker-show"]:
    path = os.path.join(os.environ.get("FAKE_ORCA_SHOWS", ""), a[a.index("--dispatch") + 1] + ".json")
    if not os.path.exists(path):
        print("error: dispatch not found", file=sys.stderr); sys.exit(1)
    print(open(path, encoding="utf-8").read()); sys.exit(0)
print("error: unexpected call", file=sys.stderr); sys.exit(1)
PY
NPY=$(python3 -c 'import sys; print(sys.executable)')
if [ -n "$RPGF_WINDOWS" ]; then printf '@"%s" "%%~dp0fake_orca.py" %%*\r\n' "$NPY" > "$NB/orca.cmd"
else printf '#!/bin/sh\nexec "%s" "$(dirname "$0")/fake_orca.py" "$@"\n' "$NPY" > "$NB/orca"; chmod +x "$NB/orca"; fi
export FAKE_ORCA_LOG="$TMP/nudge-orca.log" FAKE_ORCA_TERMS="$TMP/nd-terms.json" FAKE_ORCA_SCREENS="$TMP/nd-screens"
unset FAKE_ORCA_REACHABLE FAKE_ORCA_SEND FAKE_ORCA_WORKERS FAKE_ORCA_SHOWS
npath="$(path_entry "$NB"):$PATH"
noorca=""; IFS=: read -ra parts <<<"$PATH"
for d in "${parts[@]}"; do [ -e "$d/orca" ] || [ -e "$d/orca.exe" ] || [ -e "$d/orca.cmd" ] || noorca="$noorca${noorca:+:}$d"; done
# one plan, seven tasks with a real task worktree each: gw (the main scenario), wr (wrapped pointers), cm, rp and vd (a
# commit, a lead report or a verdict after the spec was written), im and ld (implement versus lead specs, section 8)
for t in gw wr cm rp vd im ld; do git -C "$S" worktree add -q "$TMP/nd-$t" -b "feat/core/nd-$t" develop 2>/dev/null; done
nwt() { git -C "$1" rev-parse --show-toplevel; }
WGW=$(nwt "$TMP/nd-gw"); WWR=$(nwt "$TMP/nd-wr"); WCM=$(nwt "$TMP/nd-cm"); WRP=$(nwt "$TMP/nd-rp"); WVD=$(nwt "$TMP/nd-vd")
WIM=$(nwt "$TMP/nd-im"); WLD=$(nwt "$TMP/nd-ld")
ND=$(plan nd "{\"schema\":\"rpg-factory.pipeline-plan/1\",\"id\":\"nd\",\"title\":\"Nudge\",\"topic\":\"feat/core/nd\",
 \"repos\":{\"srv\":{\"path\":\"ws/rpg-mmo-server\",\"base\":\"develop\"}},\"tasks\":[
 {\"id\":\"gw\",\"repo\":\"srv\",\"objective\":\"o\",\"paths\":[\"nd-gw/\"],\"acceptance\":[\"a\"]},
 {\"id\":\"wr\",\"repo\":\"srv\",\"objective\":\"o\",\"paths\":[\"nd-wr/\"],\"acceptance\":[\"a\"]},
 {\"id\":\"cm\",\"repo\":\"srv\",\"objective\":\"o\",\"paths\":[\"nd-cm/\"],\"acceptance\":[\"a\"]},
 {\"id\":\"rp\",\"repo\":\"srv\",\"objective\":\"o\",\"paths\":[\"nd-rp/\"],\"acceptance\":[\"a\"]},
 {\"id\":\"vd\",\"repo\":\"srv\",\"objective\":\"o\",\"paths\":[\"nd-vd/\"],\"acceptance\":[\"a\"]},
 {\"id\":\"im\",\"repo\":\"srv\",\"objective\":\"o\",\"paths\":[\"nd-im/\"],\"acceptance\":[\"a\"]},
 {\"id\":\"ld\",\"repo\":\"srv\",\"objective\":\"o\",\"paths\":[\"nd-ld/\"],\"acceptance\":[\"a\"]}]}")
NREC="$RPG_FACTORY_STATE_DIR/pipeline/nd"; NSP="$NREC/specs"; mkdir -p "$NSP"
T0=$(date +%s)
# mkspec <name>: a spec file of this plan whose mtime is T0 (the moment the session was started)
mkspec() { local f="$NSP/nd-$1-implement-0123456789abcdef.md"; printf 'spec %s\n' "$1" > "$f"; touch -d "@$T0" "$f"; echo "$f"; }
SA=$(mkspec stuck); SW=$(mkspec wrap); SM=$(mkspec mid); SC=$(mkspec commit); SR=$(mkspec report); SV=$(mkspec verdict)
SE=$(mkspec echo); SX=$(mkspec composer)
printf 'not a spec of this plan\n' > "$TMP/nd-foreign.md"
# screen <handle> <line>...: the visible screen (result.terminal.tail) of a terminal
screen() { local h="$1" t; shift; t=$(jq -nc '$ARGS.positional' --args "$@")
  jq -nc --arg h "$h" --argjson t "$t" '{ok:true,result:{terminal:{handle:$h,status:"running",tail:$t}}}' > "$TMP/nd-screens/$h.json"; }
for h in term_stuck term_recent term_nolast term_other; do screen "$h" "Claude Code" "" "> Read your task spec at $SA and follow it."; done
screen term_nopointer "Working on the task..." "> "
screen term_foreign "> Read your task spec at $TMP/nd-foreign.md and follow it."
# the real Orca wrap: the line breaks after "at", the path continues on an indented next line
screen term_wrap "  Read your task spec at" "  $SW and follow it."
# a path that itself wraps in the middle
screen term_mid "Read your task spec at ${SM:0:$((${#SM} - 8))}" "${SM: -8} and follow it."
screen term_commit "> Read your task spec at $SC and follow it."
screen term_report "> Read your task spec at $SR and follow it."
screen term_verdict "> Read your task spec at $SV and follow it."
# an echoed worker-start command carries a pointer to a spec of this plan, but not on a composer line: no pointer
screen term_echo "$ orca worker-start --spec 'Read your task spec at $SE and follow it.'" "Started." "> "
# the same echo above a real composer-line pointer: the composer line's spec counts
screen term_echoabove "$ orca worker-start --spec 'Read your task spec at $SE and follow it.'" "" \
  "> Read your task spec at $SX and follow it."
# trow <handle> <worktree> <seconds since the last output|->: one `terminal list` row (lastOutputAt in epoch ms)
trow() { local ts=null; [ "$3" = - ] || ts=$(( ($(date +%s) - $3) * 1000 ))
  jq -nc --arg h "$1" --arg w "$2" --argjson t "$ts" '{handle:$h,worktreePath:$w,title:$h,status:"running"} + (if $t == null then {} else {lastOutputAt:$t} end)'; }
{ trow term_stuck "$WGW" 600; trow term_recent "$WGW" 5; trow term_nopointer "$WGW" 600; trow term_nolast "$WGW" -
  trow term_noread "$WGW" 600; trow term_foreign "$WGW" 600; trow term_other "$TMP/elsewhere" 600; trow term_echo "$WGW" 600
  trow term_wrap "$WWR" 600; trow term_mid "$WWR" 600; trow term_echoabove "$WWR" 600; trow term_commit "$WCM" 600; trow term_report "$WRP" 600
  trow term_verdict "$WVD" 600; } | jq -s '{ok:true,result:{terminals:.}}' > "$TMP/nd-terms.json"
# nrun <args...>: the verb with the fake orca first on PATH (NPATH overrides it), its output and exit code in NOUT/NRC and a
# fresh call log; each nrun runs the verb (no capture-once reuse: a --send changes what the next run sees)
nrun() { : > "$FAKE_ORCA_LOG"; PATH="${NPATH:-$npath}" pp nudge "$@"; NOUT="$OUT"; NRC="$RC"; }
# nok / nno <name> <ere>: NOUT has / lacks a line matching the pattern; nrc <name> <rc>; nchk <name> <command...>
nok() { if has_ere "$NOUT" "$2"; then pass=$((pass + 1)); echo "PASS  $1"
  else fail=$((fail + 1)); echo "FAIL  $1 (pattern '$2')"; sed 's/^/      /' <<<"$NOUT" | head -30; fi; }
nno() { if has_ere "$NOUT" "$2"; then fail=$((fail + 1)); echo "FAIL  $1 (found '$2')"; sed 's/^/      /' <<<"$NOUT" | head -30
  else pass=$((pass + 1)); echo "PASS  $1"; fi; }
nrc() { if [ "$NRC" = "$2" ]; then pass=$((pass + 1)); echo "PASS  $1"
  else fail=$((fail + 1)); echo "FAIL  $1 (rc=$NRC, want $2)"; sed 's/^/      /' <<<"$NOUT" | head -30; fi; }
nchk() { local n="$1"; shift; if "$@"; then pass=$((pass + 1)); echo "PASS  $n"
  else fail=$((fail + 1)); echo "FAIL  $n"; sed 's/^/      /' <<<"$NOUT" | head -20; sed 's/^/      log: /' "$FAKE_ORCA_LOG" | head -10; fi; }
nsends() { [ "$(grep -c '^terminal send ' "$FAKE_ORCA_LOG")" = "$1" ]; }
nsent_to() { grep -Eq "^terminal send --terminal $1 --text( <CR>)? --json$" "$FAKE_ORCA_LOG"; }
nnosent() { ! nsent_to "$1"; }
nonly_reads() { [ -s "$FAKE_ORCA_LOG" ] && ! grep -qvE '^(status --json|terminal list --worktree path:[^ ]+ --limit 100 --json|terminal read --terminal [a-z_]+ --screen --json)$' "$FAKE_ORCA_LOG"; }
nrec() { jq -e "$1" "$NREC/${2:-gw}__nudge.json" >/dev/null; }
norecord() { [ ! -e "$NREC/${1:-gw}__nudge.json" ]; }
nrecords() { [ "$(ls "$NREC" | grep -c '__nudge\.json$')" = "$1" ]; }
SENDCMD="^  send: orca terminal send --terminal term_stuck --text [$]'[\\\\]r'$"

# 1. without --send: one row per terminal, the exact send command, nothing sent and nothing written
nrun "$ND" --task gw
nrc "nudge without --send exits 0" 0
nok "a terminal that still shows the start prompt, is idle and made no progress is STUCK" "^gw  term_stuck  idle [0-9]+s  STUCK  start prompt not submitted \(spec .*nd-stuck-implement-0123456789abcdef\.md\)$"
nok "the exact send command is printed" "$SENDCMD"
nok "recent output is ok and gets nothing" "^gw  term_recent  idle [0-9]+s  ok  recent output \([0-9]+s < 120s\)$"
nok "a screen without the start-prompt pointer is ok" "^gw  term_nopointer  idle [0-9]+s  ok  no start-prompt pointer on screen$"
nok "a pointer to a file outside this plan's specs is no pointer" "^gw  term_foreign  idle [0-9]+s  ok  no start-prompt pointer on screen$"
nok "an echoed worker-start command carrying a pointer is no pointer" "^gw  term_echo  idle [0-9]+s  ok  no start-prompt pointer on screen$"
nok "a row without lastOutputAt is ok (no opinion)" "^gw  term_nolast  idle \?s  ok  no lastOutputAt \(no opinion\)$"
nok "an unreadable screen is ok (no opinion)" "^gw  term_noread  idle [0-9]+s  ok  screen unreadable \(no opinion\)$"
nno "a terminal of another worktree is not listed" "term_other"
nno "other tasks' terminals are not listed under --task gw" "term_(wrap|mid|commit|report|verdict|echoabove)"
nchk "without --send nothing is sent and only read-only orca calls run" nsends 0
nchk "the calls are status, terminal list for the task worktree and terminal read" nonly_reads
nchk "without --send nothing is written" norecord gw
nrun "$ND" --task gw --idle 600000
nok "--idle raises the threshold: output 600 s old is recent" "^gw  term_stuck  idle [0-9]+s  ok  recent output \([0-9]+s < 600000s\)$"
nno "and nothing is STUCK" "STUCK"
nrun "$ND" --task gw --idle 1
nok "--idle 1: output 5 s old is STUCK" "^gw  term_recent  idle [0-9]+s  STUCK  start prompt not submitted"
nrun "$ND" --task zz
nrc "an unknown task is a usage error" 2
nok "and is named" "unknown task zz"
nrun "$ND" --task integration:srv
nrc "an integration task is a usage error" 2
nrun "$ND" --idle abc
nrc "a non-numeric --idle is a usage error" 2

# 2. --send: one carriage return per stuck terminal, recorded; a failed send is exit 1 and is not recorded
if [ -z "$RPGF_WINDOWS" ]; then
  FAKE_ORCA_SEND=fail nrun "$ND" --task gw --send
  nrc "a failed send exits 1" 1
  nok "and names the terminal" "^  send FAILED \(term_stuck\): "
  nchk "the send was tried once" nsends 1
  nchk "a failed send writes no record" norecord gw
  nrun "$ND" --task gw --send
  nrc "--send exits 0" 0
  nok "--send says it sent the carriage return" "^  sent CR to term_stuck$"
  nchk "exactly one send, to the stuck terminal" nsends 1
  nchk "a terminal send --terminal <handle> --text line is logged" nsent_to term_stuck
  nchk "the echoed worker-start pointer gets no send" nnosent term_echo
  nrec_ok() { nrec '.plan == "nd" and .task == "gw" and (.nudges | length) == 1 and .nudges[0].handle == "term_stuck"
    and (.nudges[0].spec | endswith("nd-stuck-implement-0123456789abcdef.md")) and .nudges[0].still_stuck == false
    and (.nudges[0].at | test("^[0-9]{4}-")) and (.nudges[0].checked_at | test("^[0-9]{4}-"))'; }
  nchk "the nudge record holds handle, time and spec path" nrec_ok
else
  # cmd.exe drops a bare CR argument: the verb refuses to send through the .cmd shim, exits 1 and records nothing
  nrun "$ND" --task gw --send
  nrc "Windows: --send through a batch shim exits 1" 1
  nok "Windows: the batch shim is named with the hand command" "^  send FAILED \(term_stuck\): orca resolves to a batch shim, which drops the CR argument: run the send command above by hand$"
  nok "Windows: the send command is still printed" "$SENDCMD"
  nchk "Windows: no terminal send is run" nsends 0
  nchk "Windows: nothing is recorded" norecord gw
  # the record `nudge --send` writes on Linux, written by hand (contract shape) so the later cases run here too
  jq -n --arg s "$SA" '{plan:"nd",task:"gw",nudges:[{spec:$s,handle:"term_stuck",at:"2026-01-01T00:00:00Z",checked_at:"2026-01-01T00:00:00Z",still_stuck:false}]}' > "$NREC/gw__nudge.json"
fi

# 3. the same spec is never nudged again
nrun "$ND" --task gw --send
nrc "a second --send exits 0" 0
nok "the same spec is reported as nudged, still stuck" "^gw  term_stuck  idle [0-9]+s  STUCK  nudged, still stuck: relaunch the session \(nudged at [0-9TZ:-]+\)$"
nchk "a second --send sends nothing" nsends 0
nno "and prints no send command" "^  send: orca terminal send"
nno "and no sent line" "sent CR"
nrec_still() { nrec '(.nudges | length) == 1 and .nudges[0].still_stuck == true and (.nudges[0].checked_at | test("^[0-9]{4}-"))'; }
nchk "the record entry is marked still stuck, one entry per spec" nrec_still
cp "$NREC/gw__nudge.json" "$TMP/nd-record.bak"
nrun "$ND" --task gw
nok "without --send the repeated spec is reported too" "STUCK  nudged, still stuck: relaunch the session"
nchk "and sends nothing" nsends 0
nchk "and leaves the record as it was" cmp -s "$NREC/gw__nudge.json" "$TMP/nd-record.bak"

# 4. status shows a stuck? note until the task makes progress
nstatus() { PATH="$npath" python3 -B "$P" status --json "$ND" > "$TMP/nd-status.json" 2>/dev/null; }
nnote() { jq -e '.tasks[] | select(.id == "gw") | any(.notes[]; test("^stuck\\?: session term_stuck still shows its start prompt after a nudge at [0-9TZ:-]+: relaunch the session$"))' "$TMP/nd-status.json" >/dev/null; }
nnonote() { jq -e '.tasks | length > 0' "$TMP/nd-status.json" >/dev/null && ! jq -e '.tasks[] | select(.id == "gw") | any(.notes[]; startswith("stuck?"))' "$TMP/nd-status.json" >/dev/null; }
nstatus; NOUT=$(head -c 1500 "$TMP/nd-status.json")
nchk "status shows the stuck? note after a nudge that did not help" nnote
PATH="$npath" expect "status prints the note too" 0 "note: stuck\?: session term_stuck still shows its start prompt after a nudge at [0-9TZ:-]+: relaunch the session" status "$ND"
printf '{garbage' > "$NREC/gw__nudge.json"
PATH="$npath" refute "a garbled record is no opinion: no traceback" "Traceback" status "$ND"
nstatus; NOUT=$(head -c 1500 "$TMP/nd-status.json")
nchk "a garbled record shows no stuck? note and status still answers" nnonote
cp "$TMP/nd-record.bak" "$NREC/gw__nudge.json"
python3 -B "$P" report "$ND" --task gw --sha "$(git -C "$S" rev-parse develop)" --body "gw done" >/dev/null
touch -d "@$(( $(date +%s) + 120 ))" "$NREC/gw__lead-report.json"
nstatus; NOUT=$(head -c 1500 "$TMP/nd-status.json")
nchk "progress after the nudge (a newer lead report) removes the stuck? note" nnonote

# 5. task progress since the spec was written: ok, nothing sent, never nudged
nrun "$ND" --task cm
nok "cm: before any progress the terminal is STUCK" "^cm  term_commit  idle [0-9]+s  STUCK  start prompt not submitted"
GIT_COMMITTER_DATE="$((T0 + 100)) +0000" gi "$TMP/nd-cm" commit -q --allow-empty -m "feat: cm"
nrun "$ND" --task cm --send
nrc "a commit after the spec was written: exit 0" 0
nok "a commit after the spec was written is progress: ok" "^cm  term_commit  idle [0-9]+s  ok  progress since the spec was written: commit$"
nchk "and nothing is sent" nsends 0
nchk "and nothing is recorded" norecord cm
nrun "$ND" --task rp
nok "rp: before any progress the terminal is STUCK" "^rp  term_report  idle [0-9]+s  STUCK"
printf '{}\n' > "$NREC/rp__lead-report.json"; touch -d "@$((T0 + 100))" "$NREC/rp__lead-report.json"
nrun "$ND" --task rp --send
nok "a lead report after the spec was written is progress: ok" "^rp  term_report  idle [0-9]+s  ok  progress since the spec was written: report$"
nchk "a report: nothing is sent" nsends 0
nrun "$ND" --task vd
nok "vd: before any progress the terminal is STUCK" "^vd  term_verdict  idle [0-9]+s  STUCK"
printf '{}\n' > "$NREC/vd__review.json"; touch -d "@$((T0 + 100))" "$NREC/vd__review.json"
nrun "$ND" --task vd --send
nok "a verdict after the spec was written is progress: ok" "^vd  term_verdict  idle [0-9]+s  ok  progress since the spec was written: verdict$"
nchk "a verdict: nothing is sent" nsends 0
nchk "only gw has a nudge record" nrecords 1

# 6. a wrapped pointer is still recognised (the real Orca shape: a line ending in "at", the path indented on the next line)
nrun "$ND" --task wr
nok "a pointer wrapped after 'at' (indented continuation) is recognised" "^wr  term_wrap  idle [0-9]+s  STUCK  start prompt not submitted \(spec .*nd-wrap-implement-0123456789abcdef\.md\)$"
nok "a path wrapped in the middle is recognised" "^wr  term_mid  idle [0-9]+s  STUCK  start prompt not submitted \(spec .*nd-mid-implement-0123456789abcdef\.md\)$"
nchk "the wrapped screens send nothing without --send" nsends 0
nok "an echoed pointer above a composer-line pointer: the composer line's spec counts" "^wr  term_echoabove  idle [0-9]+s  STUCK  start prompt not submitted \(spec .*nd-composer-implement-0123456789abcdef\.md\)$"
# dispatch writes the implementer and reviewer model records together with the spec: they are not task progress
printf '{}\n' > "$NREC/wr__reviewer__0123456789ab.model.json"; printf '{}\n' > "$NREC/wr@sub__implementer.model.json"
touch -d "@$((T0 + 100))" "$NREC/wr__reviewer__0123456789ab.model.json" "$NREC/wr@sub__implementer.model.json"
nrun "$ND" --task wr
nok "model records newer than the spec are no progress: the terminal is still STUCK" "^wr  term_wrap  idle [0-9]+s  STUCK  start prompt not submitted"
nno "and no progress is reported for the model records" "progress since the spec was written"
rm -f "$NREC/wr__reviewer__0123456789ab.model.json" "$NREC/wr@sub__implementer.model.json"

# 7. no Orca: a note and exit 0, nothing sent or written
NPATH="$noorca" nrun "$ND" --send
nrc "orca missing: exit 0" 0
nok "orca missing: a note" "^nudge: Orca is not available \(orca is not on PATH\): nothing to check$"
nchk "orca missing: no new record" nrecords 1
FAKE_ORCA_REACHABLE=false nrun "$ND" --send
nrc "orca unreachable: exit 0" 0
nok "orca unreachable: a note" "^nudge: Orca is not available \(the Orca runtime is not reachable\): nothing to check$"
nchk "orca unreachable: only the status probe ran" test "$(tr -d '\r' < "$FAKE_ORCA_LOG")" = "status --json"
nchk "orca unreachable: no new record" nrecords 1

# 8. an implement spec (`<task>-implement-<16 hex>.md`) is cleared only by progress of its own subtask: the subtask
# whose implementer record (`<task>@<sid>__implementer.model.json`, written by dispatch) names the spec. Task-level
# progress (the lead commits sibling work, the lead reports, sibling verdicts) proves nothing about this session. Other
# specs (lead, verify) keep the task-level rule.
# mkspec2 <basename>: a spec file of this plan named exactly <basename>, mtime T0
mkspec2() { local f="$NSP/$1"; printf 'spec %s\n' "$1" > "$f"; touch -d "@$T0" "$f"; echo "$f"; }
IA=$(mkspec2 im-implement-aaaaaaaaaaaaaaaa.md); IB=$(mkspec2 im-implement-bbbbbbbbbbbbbbbb.md)
IC=$(mkspec2 im-implement-cccccccccccccccc.md)
LL=$(mkspec2 ld-lead-dddddddddddddddd.md); LV=$(mkspec2 ld-verify-eeeeeeeeeeeeeeee.md)
# the implementer records of subtasks sa and sb name specs A and B; spec C has no record
jq -n --arg s "$IA" '{agent:"claude",spec:$s}' > "$NREC/im@sa__implementer.model.json"
jq -n --arg s "$IB" '{agent:"claude",spec:$s}' > "$NREC/im@sb__implementer.model.json"
touch -d "@$T0" "$NREC/im@sa__implementer.model.json" "$NREC/im@sb__implementer.model.json"
# the task lead commits (a sibling subtask's work) on the task branch after both specs were written
GIT_COMMITTER_DATE="$((T0 + 100)) +0000" gi "$TMP/nd-im" commit -q --allow-empty -m "feat: im sibling work"
screen term_impl_a "Claude Code" "" "> Read your task spec at $IA and follow it."
screen term_impl_b "Working on the task..." "> "
screen term_impl_c "> Read your task spec at $IC and follow it."
screen term_lead "> Read your task spec at $LL and follow it."
screen term_verify "> Read your task spec at $LV and follow it."
{ jq -c '.result.terminals[]' "$TMP/nd-terms.json"
  trow term_impl_a "$WIM" 600; trow term_impl_b "$WIM" 600; trow term_impl_c "$WIM" 600
  trow term_lead "$WLD" 600; trow term_verify "$WLD" 600; } | jq -s '{ok:true,result:{terminals:.}}' > "$TMP/nd-terms.new"
mv "$TMP/nd-terms.new" "$TMP/nd-terms.json"
nsends_to() { [ "$(grep -cE "^terminal send --terminal $1 " "$FAKE_ORCA_LOG")" = "$2" ]; }
nrun "$ND" --task im
nrc "im without --send exits 0" 0
nok "an idle implement terminal still showing its pointer is STUCK despite a task-branch commit after its spec" "^im  term_impl_a  idle [0-9]+s  STUCK  start prompt not submitted \(spec .*im-implement-aaaaaaaaaaaaaaaa\.md\)$"
nok "the sibling implement terminal whose pointer is gone is ok" "^im  term_impl_b  idle [0-9]+s  ok  no start-prompt pointer on screen$"
nok "an implement spec no implementer record names stays STUCK despite the commit" "^im  term_impl_c  idle [0-9]+s  STUCK  start prompt not submitted \(spec .*im-implement-cccccccccccccccc\.md\)$"
nno "the task-branch commit is no progress for an implement spec" "^im  .*progress since the spec was written"
nchk "im without --send: nothing is sent" nsends 0
nchk "im without --send: nothing is recorded" norecord im
if [ -z "$RPGF_WINDOWS" ]; then
  nrun "$ND" --task im --send
  nrc "im --send exits 0" 0
  nok "im --send sends the CR to the stuck implement terminal" "^  sent CR to term_impl_a$"
  nchk "exactly one send to term_impl_a" nsends_to term_impl_a 1
  nchk "the terminal without a pointer gets no send" nnosent term_impl_b
  nchk "the unrecorded implement spec's terminal is sent too: two sends in all" nsends 2
  nrec_im() { nrec '.plan == "nd" and .task == "im" and (.nudges | length) == 2
    and any(.nudges[]; .handle == "term_impl_a" and (.spec | endswith("im-implement-aaaaaaaaaaaaaaaa.md")) and .still_stuck == false)' im; }
  nchk "the im nudge record names term_impl_a and spec A" nrec_im
else
  nrun "$ND" --task im --send
  nrc "Windows: im --send through a batch shim exits 1" 1
  nok "Windows: the batch shim is named for term_impl_a" "^  send FAILED \(term_impl_a\): orca resolves to a batch shim, which drops the CR argument: run the send command above by hand$"
  nchk "Windows: im: no terminal send is run" nsends 0
  nchk "Windows: im: nothing is recorded" norecord im
  # the record `nudge --send` writes on Linux, written by hand (contract shape) so the later cases run here too
  jq -n --arg a "$IA" --arg c "$IC" '{plan:"nd",task:"im",nudges:[
    {spec:$a,handle:"term_impl_a",at:"2026-01-01T00:00:00Z",checked_at:"2026-01-01T00:00:00Z",still_stuck:false},
    {spec:$c,handle:"term_impl_c",at:"2026-01-01T00:00:00Z",checked_at:"2026-01-01T00:00:00Z",still_stuck:false}]}' > "$NREC/im__nudge.json"
fi
nrun "$ND" --task im --send
nok "a second --send: term_impl_a is nudged, still stuck" "^im  term_impl_a  idle [0-9]+s  STUCK  nudged, still stuck: relaunch the session \(nudged at [0-9TZ:-]+\)$"
nchk "a second --send sends nothing" nsends 0
# a commit on the sibling subtask's branch clears the sibling's own spec, never spec A
screen term_impl_b "> Read your task spec at $IB and follow it."
nrun "$ND" --task im
nok "before its subtask commit, the sibling implement terminal showing spec B is STUCK" "^im  term_impl_b  idle [0-9]+s  STUCK  start prompt not submitted \(spec .*im-implement-bbbbbbbbbbbbbbbb\.md\)$"
SBC=$(GIT_COMMITTER_DATE="$((T0 + 100)) +0000" gi "$S" commit-tree -p develop -m "feat: im sb" "develop^{tree}")
git -C "$S" branch -q feat/core/nd-im--sb "$SBC"
nrun "$ND" --task im
nok "a commit on the subtask branch <task branch>--sb after spec B is progress of sb" "^im  term_impl_b  idle [0-9]+s  ok  progress since the spec was written: subtask sb commit$"
nok "the sibling's subtask commit does not clear spec A" "^im  term_impl_a  idle [0-9]+s  STUCK  "
# a newer verdict of sibling sb, a task-level verdict and a lead report do not clear spec A either
printf '{}\n' > "$NREC/im@sb__review.json"; touch -d "@$((T0 + 100))" "$NREC/im@sb__review.json"
nrun "$ND" --task im
nok "a newer sibling verdict (im@sb__review.json) alone does not clear spec A" "^im  term_impl_a  idle [0-9]+s  STUCK  "
printf '{}\n' > "$NREC/im__qa.json"; printf '{}\n' > "$NREC/im__lead-report.json"
touch -d "@$((T0 + 100))" "$NREC/im__qa.json" "$NREC/im__lead-report.json"
nrun "$ND" --task im
nok "a newer task verdict and lead report do not clear spec A" "^im  term_impl_a  idle [0-9]+s  STUCK  "
nno "and no progress is reported for spec A" "^im  term_impl_a  .*progress since the spec was written"
nok "the unrecorded spec C stays STUCK under every kind of task progress" "^im  term_impl_c  idle [0-9]+s  STUCK  "
# the subtask's own verdict clears spec A
printf '{}\n' > "$NREC/im@sa__review.json"; touch -d "@$((T0 + 100))" "$NREC/im@sa__review.json"
nrun "$ND" --task im --send
nok "a verdict of the spec's own subtask after the spec is progress: ok" "^im  term_impl_a  idle [0-9]+s  ok  progress since the spec was written: subtask sa verdict$"
nchk "the progressed implement terminal gets no send" nnosent term_impl_a
# lead and verify specs keep the task-level rule
nrun "$ND" --task ld
nok "ld: before any progress the lead terminal is STUCK" "^ld  term_lead  idle [0-9]+s  STUCK  start prompt not submitted \(spec .*ld-lead-dddddddddddddddd\.md\)$"
nok "ld: before any progress the verify terminal is STUCK" "^ld  term_verify  idle [0-9]+s  STUCK  start prompt not submitted \(spec .*ld-verify-eeeeeeeeeeeeeeee\.md\)$"
GIT_COMMITTER_DATE="$((T0 + 100)) +0000" gi "$TMP/nd-ld" commit -q --allow-empty -m "feat: ld"
nrun "$ND" --task ld --send
nok "a lead spec with a task-branch commit after it is ok (task-level rule)" "^ld  term_lead  idle [0-9]+s  ok  progress since the spec was written: commit$"
nok "a verify spec with a task-branch commit after it is ok (task-level rule)" "^ld  term_verify  idle [0-9]+s  ok  progress since the spec was written: commit$"
nchk "ld: nothing is sent" nsends 0
nchk "ld: nothing is recorded" norecord ld

# 9. only the composer region counts on ruled screens; activity clears submitted pointers on unruled screens
RA=$(mkspec region-echo); RB=$(mkspec region-unruled); RC=$(mkspec region-composer)
RD=$(mkspec region-transcript); RE=$(mkspec region-short)
screen term_region_echo "  === TASK ===" "  Read your task spec at" "  $RA and follow it." \
  "  Read 1 file, ran 1 shell command" "● Working" "✻ Waiting for 1 shell..." \
  "────────────────────────────────────────────────────────────" "❯ " \
  "────────────────────────────────────────────────────────────" "  ? for shortcuts"
screen term_region_unruled "  === TASK ===" "  Read your task spec at" "  $RB and follow it." \
  "  Read 1 file, ran 1 shell command" "● Working" "✻ Waiting for 1 shell..." "❯ " "  ? for shortcuts"
screen term_region_composer "Transcript text" "────────────────────────────────────────────────────────────" \
  "❯ Read your task spec at $RC and follow it." "────────────────────────────────────────────────────────────"
screen term_region_transcript "  Read your task spec at $RD and follow it." \
  "────────────────────────────────────────────────────────────" "❯ " "────────────────────────────────────────────────────────────"
screen term_region_short "──────────" "> Read your task spec at $RE and follow it."
{ jq -c '.result.terminals[]' "$TMP/nd-terms.json"
  trow term_region_echo "$WWR" 600; trow term_region_unruled "$WWR" 600
  trow term_region_composer "$WWR" 600; trow term_region_transcript "$WWR" 600
  trow term_region_short "$WWR" 600; } | jq -s '{ok:true,result:{terminals:.}}' > "$TMP/nd-terms.new"
mv "$TMP/nd-terms.new" "$TMP/nd-terms.json"
nrun "$ND" --task wr
nrc "composer region cases exit 0" 0
nok "the issue screen with an echoed pointer and empty composer is ok" "^wr  term_region_echo  idle [0-9]+s  ok  no start-prompt pointer on screen$"
nok "activity after an unruled echoed pointer clears it" "^wr  term_region_unruled  idle [0-9]+s  ok  no start-prompt pointer on screen$"
nok "a pointer between composer rules is STUCK" "^wr  term_region_composer  idle [0-9]+s  STUCK  start prompt not submitted \(spec .*nd-region-composer-implement-0123456789abcdef\.md\)$"
nok "a transcript pointer above the composer rules is ignored without activity" "^wr  term_region_transcript  idle [0-9]+s  ok  no start-prompt pointer on screen$"
nok "a short rule leaves an unruled composer pointer STUCK" "^wr  term_region_short  idle [0-9]+s  STUCK  start prompt not submitted \(spec .*nd-region-short-implement-0123456789abcdef\.md\)$"
nno "the echoed and transcript pointers are never STUCK" "^wr  term_region_(echo|unruled|transcript)  .* STUCK"
nchk "composer region cases send nothing without --send" nsends 0

# 10. STALLED workers of a task lead's Orca Run: a running worker whose agent terminal is silent for --stall seconds (and
# no human prompt holds it) is STALLED with re-dispatch advice; read-only, --send never touches it, exit code unchanged
nok "without a Run the stalled-worker check is skipped with a note" "^nudge: no Orca Run named \(task orca_run or --orca-run\): stalled workers not checked$"
mkdir -p "$TMP/nd-shows"; export FAKE_ORCA_WORKERS="$TMP/nd-workers.json" FAKE_ORCA_SHOWS="$TMP/nd-shows"
WST="$TMP/nd-stall"
# wrow <dispatch> <workerState> <dispatchStatus> <stage detail>: one full worker-list row of Run run_S
wrow() { jq -nc --arg d "$1" --arg ws "$2" --arg ds "$3" --arg sd "$4" '{dispatchId:$d,taskId:"t",runId:"run_S",workerState:$ws,
  dispatchStatus:$ds,agentTerminalHandle:("term_"+$d),terminalState:"active",resource:{releaseState:"not_requested"},
  projection:{stage:{detail:$sd}}}'; }
{ wrow ctx_noturn ready dispatched input_accepted; wrow ctx_ended ready dispatched input_accepted
  wrow ctx_active ready dispatched input_accepted; wrow ctx_settled succeeded completed settled
  wrow ctx_wait ready dispatched input_accepted; wrow ctx_lasterr ready dispatched input_accepted
  wrow ctx_noshow ready dispatched input_accepted; } | jq -s '{ok:true,result:{workers:.,page:{hasMore:false}}}' > "$FAKE_ORCA_WORKERS"
# wshow <dispatch> <dispatch_input states (comma list, may be empty)> <lastError|-> <agentWait json>: worker-show --full
wshow() { jq -nc --arg d "$1" --arg st "$2" --arg le "$3" --arg w "$WST" --argjson aw "$4" '{ok:true,result:{
  worker:{dispatchId:$d,state:"ready",worktreeId:("wt1::"+$w),agentTerminalHandle:("term_"+$d),
    effects:([{kind:"terminal",role:"agent",action:"created",id:("term_"+$d)}]
      + [($st | split(",")[] | select(. != "")) | {kind:"dispatch_input",role:"agent",id:("term_"+$d),state:.}]),
    lastError:(if $le == "-" then null else $le end)},
  observation:{status:"live",exactWorker:true,agentWait:$aw}}}' > "$TMP/nd-shows/$1.json"; }
wshow ctx_noturn turn_unobserved - null; wshow ctx_ended accepted - null; wshow ctx_active accepted - null
wshow ctx_settled accepted - null; wshow ctx_wait accepted - '{"evidence":"hook","prompt":"Allow?"}'
wshow ctx_lasterr "" "turn start was not observed within 60000 ms" null
{ jq -c '.result.terminals[]' "$TMP/nd-terms.json"
  for d in ctx_noturn ctx_ended ctx_settled ctx_wait ctx_lasterr ctx_noshow; do trow "term_$d" "$WST" 1200; done
  trow term_ctx_active "$WST" 30; } | jq -s '{ok:true,result:{terminals:.}}' > "$TMP/nd-terms.new"
mv "$TMP/nd-terms.new" "$TMP/nd-terms.json"
ADVICE_NT="^  re-dispatch: check \`orca terminal read --terminal term_ctx_noturn\`, then \`orca orchestration worker-stop --dispatch ctx_noturn\` and dispatch a fresh session \(factory-pipeline\.py dispatch \.\.\. --phase <same phase>\); release it with \`orca orchestration worker-release --dispatch ctx_noturn\`$"
nrun "$ND" --task cm --orca-run run_S
nrc "stalled workers: exit 0 (a STALLED row is not an error)" 0
nok "a running worker with turn_unobserved and an idle terminal is STALLED: no turn start" "^run_S  ctx_noturn  idle [0-9]+s  STALLED  no turn start$"
nok "the STALLED row is followed by the re-dispatch advice" "$ADVICE_NT"
nok "a running worker with an accepted input and an idle terminal is STALLED: turn ended without worker_done" "^run_S  ctx_ended  idle [0-9]+s  STALLED  turn ended without worker_done$"
nok "a lastError that says the turn start was not observed is no turn start" "^run_S  ctx_lasterr  idle [0-9]+s  STALLED  no turn start$"
nok "a recently active worker is ok" "^run_S  ctx_active  idle [0-9]+s  ok  active \([0-9]+s < 900s\)$"
nok "a worker waiting on a human is ok" "^run_S  ctx_wait  idle \?s  ok  waiting on a human$"
nok "a failing worker-show is no opinion" "^run_S  ctx_noshow  idle \?s  ok  worker-show failed .*\(no opinion\)$"
nno "a settled worker is skipped" "ctx_settled"
nnoshow_settled() { ! grep -q "worker-show --dispatch ctx_settled" "$FAKE_ORCA_LOG"; }
nchk "a settled worker is not even shown" nnoshow_settled
nchk "worker-list is asked for full rows of the named Run" grep -q -- "^orchestration worker-list --run run_S --limit 100 --full --json$" "$FAKE_ORCA_LOG"
nonly_stall_reads() { [ -s "$FAKE_ORCA_LOG" ] && ! grep -qvE '^(status --json|terminal list --worktree path:[^ ]+ --limit 100 --json|terminal read --terminal [a-z_]+ --screen --json|orchestration worker-list --run run_S --limit 100 --full --json|orchestration worker-show --dispatch ctx_[a-z]+ --full --json)$' "$FAKE_ORCA_LOG"; }
nchk "the stalled check runs only read-only orca calls" nonly_stall_reads
nrun "$ND" --task cm --orca-run run_S --stall 5000
nok "--stall raises the threshold: 1200 s of silence is active" "^run_S  ctx_noturn  idle [0-9]+s  ok  active \([0-9]+s < 5000s\)$"
nno "and nothing is STALLED" "STALLED"
nrun "$ND" --task cm --orca-run run_S --stall 0
nok "--stall 0: the active worker is STALLED too" "^run_S  ctx_active  idle [0-9]+s  STALLED  turn ended without worker_done$"
nrun "$ND" --task cm --orca-run run_S --stall -1
nrc "a negative --stall is a usage error" 2
nrun "$ND" --task cm --orca-run run_S --stall abc
nrc "a non-numeric --stall is a usage error" 2
nsnap() { ls "$NREC"; cat "$NREC"/*__nudge.json 2>/dev/null; }
nsnap > "$TMP/nd-snap.before"
nrun "$ND" --task cm --orca-run run_S --send
nrc "--send with STALLED rows exits 0" 0
nok "--send still lists the STALLED row" "^run_S  ctx_noturn  idle [0-9]+s  STALLED  no turn start$"
nchk "--send sends nothing for a STALLED row" nsends 0
nchk "--send runs only read-only calls for STALLED rows (no worker-stop, release or message)" nonly_stall_reads
nsame_snap() { nsnap | cmp -s - "$TMP/nd-snap.before"; }
nchk "--send writes nothing for a STALLED row" nsame_snap
rm -f "$FAKE_ORCA_WORKERS"
nrun "$ND" --task cm --orca-run run_S
nrc "a failing worker-list exits 0" 0
nok "a failing worker-list is no opinion" "^run_S: worker-list failed \(.*\): stalled workers not checked \(no opinion\)$"
unset FAKE_ORCA_WORKERS FAKE_ORCA_SHOWS

for t in gw wr cm rp vd im ld; do git -C "$S" worktree remove --force "$TMP/nd-$t" 2>/dev/null; git -C "$S" branch -q -D "feat/core/nd-$t" 2>/dev/null; done
git -C "$S" branch -q -D feat/core/nd-im--sb 2>/dev/null
unset FAKE_ORCA_LOG FAKE_ORCA_TERMS FAKE_ORCA_SCREENS
case_end nudge
fi

if has_case status; then
case_start
echo "-- status (resume a run from git and the verdicts)"
# srv: a worktree repo (a, then b); cli: a Unity project (c1, then c2 in the main checkout); topic feat/core/st
ST=$(plan st "{\"schema\":\"rpg-factory.pipeline-plan/1\",\"id\":\"st\",\"title\":\"Status\",\"topic\":\"feat/core/st\",
 \"repos\":{\"srv\":{\"path\":\"ws/rpg-mmo-server\",\"base\":\"develop\"},\"cli\":{\"path\":\"ws/IndieRPGMMOAdventure\",\"base\":\"develop\"}},\"tasks\":[
 {\"id\":\"a\",\"repo\":\"srv\",\"objective\":\"o\",\"paths\":[\"sa/\"],\"acceptance\":[\"a\"]},
 {\"id\":\"b\",\"repo\":\"srv\",\"objective\":\"o\",\"paths\":[\"sb/\"],\"acceptance\":[\"a\"],\"deps\":[\"a\"]},
 {\"id\":\"c1\",\"repo\":\"cli\",\"objective\":\"o\",\"paths\":[\"Assets/C/\"],\"acceptance\":[\"a\"]},
 {\"id\":\"c2\",\"repo\":\"cli\",\"objective\":\"o\",\"paths\":[\"Assets/D/\"],\"acceptance\":[\"a\"],\"implementer\":\"codex\"}]}")
sv() { python3 -B "$P" verdict "$ST" "$@" >/dev/null || echo "verdict failed: $*"; }
# review_diff_lists <name> <files>: run the `git diff X...Y` printed in b's review spec in the fixture; it lists exactly <files>
review_diff_lists() {
  local name="$1" want="$2" out spec range got
  out=$(python3 -B "$P" dispatch "$ST" --task b --phase review --sha "$SB" --runner orca 2>&1)
  spec=$(python3 -c 'import pathlib,shlex,sys
args=shlex.split(sys.argv[1]); flag="--prompt" if "--prompt" in args else "--spec"; prompt=args[args.index(flag)+1]
print(pathlib.Path(prompt[len("Read your task spec at "):-len(" and follow it.")]).read_text(encoding="utf-8"))' "$out" 2>&1)
  range=$(grep -oE 'git diff [^ `]+\.\.\.[0-9a-f]+' <<<"$spec" | head -1 | cut -d' ' -f3)
  got=$([ -n "$range" ] && git -C "$S" diff --name-only "$range" | tr '\n' ' ' | sed 's/ $//')
  if [ -n "$range" ] && [ "$got" = "$want" ]; then pass=$((pass + 1)); echo "PASS  $name"
  else fail=$((fail + 1)); echo "FAIL  $name (range '$range' lists '$got', want '$want')"; fi
}
# st_phase <name> <task> <phase> [<next-regex>]: the task's phase in status --json (and its next command)
st_phase() {
  local name="$1" id="$2" want="$3" nx="${4:-}" out
  pp status --json "$ST"; out="$OUT"
  if python3 -c 'import json,re,sys; o=json.loads(sys.argv[1]); r={t["id"]:t for t in o["tasks"]}[sys.argv[2]]
assert r["phase"]==sys.argv[3], r
assert not sys.argv[4] or re.search(sys.argv[4], r["next"] or ""), r' "$out" "$id" "$want" "$nx"; then
    pass=$((pass + 1)); echo "PASS  $name"
  else fail=$((fail + 1)); echo "FAIL  $name"; head -c 1500 <<<"$out"; echo; fi
}
# st_note <name> <task> <regex>: one of the task's notes in status --json matches
st_note() {
  local name="$1" id="$2" pat="$3" out; pp status --json "$ST"; out="$OUT"
  if python3 -c 'import json,re,sys; o=json.loads(sys.argv[1]); r={t["id"]:t for t in o["tasks"]}[sys.argv[2]]
assert any(re.search(sys.argv[3], n) for n in r["notes"]), r["notes"]' "$out" "$id" "$pat"; then
    pass=$((pass + 1)); echo "PASS  $name"
  else fail=$((fail + 1)); echo "FAIL  $name"; head -c 1500 <<<"$out"; echo; fi
}
# st_json <name> <python expression over o (status --json of a plan, default $ST) and t (its task rows by id)> [plan]:
# the expression holds, the output validates against the status schema, and every task's READY_FOR_PR note says what
# its ready_for_pr field says (one computation for both)
st_json() {
  local name="$1" expr="$2" out; pp status --json "${3:-$ST}"; out="$OUT"
  if python3 - "$ROOT" "$out" "$expr" <<'PY'
import importlib.util, json, re, sys
spec = importlib.util.spec_from_file_location("lint", sys.argv[1] + "/scripts/checks/artifact-lint.py")
m = importlib.util.module_from_spec(spec); spec.loader.exec_module(m)
schema = json.load(open(sys.argv[1] + "/docs/schemas/pipeline-status.schema.json", encoding="utf-8"))
o = json.loads(sys.argv[2]); t = {r["id"]: r for r in o["tasks"]}
errors = m.schema_errors(o, schema, schema)
assert not errors, errors
for r in o["tasks"]:
    f = r["ready_for_pr"]
    want = [] if f is None else ["READY_FOR_PR: yes" if f["ready"] else f"READY_FOR_PR: no ({f['missing']})"]
    assert [n for n in r["notes"] if n.startswith("READY_FOR_PR: ")] == want, (r["id"], r["notes"], f)
assert eval(sys.argv[3]), {k: (v["lead_report"], v["ready_for_pr"]) for k, v in t.items()}
PY
  then pass=$((pass + 1)); echo "PASS  $name"
  else fail=$((fail + 1)); echo "FAIL  $name"; head -c 1500 <<<"$out"; echo; fi
}
st_phase "nothing started in a worktree repo: pending, next starts the task lead" a pending "dispatch .* --task a --phase lead --runner orca"
st_phase "nothing started in the Unity project: next starts its task lead in the main checkout" c1 pending "dispatch .* --task c1 --phase lead --runner orca"
st_phase "a dependent task waits (no next command)" b pending '^$'
st_json "status --json: a pending task has lead_report and ready_for_pr null; no widening is model_scope_widen []" \
  't["b"]["lead_report"] is None and t["b"]["ready_for_pr"] is None and o["model_scope_widen"] == []'
refute "no integration commits in owned paths: no \"integrated earlier\" note" "no review record: integrated earlier" status "$ST"
expect "the first Unity task is ready, the second waits for its QA" 0 "note: waits for c1" status "$ST"
expect "status prints the ready wave and its tasks" 0 "^Ready wave: 1  \(dispatch: a, c1\)" status "$ST"
expect "resume requires an existing task worktree" 1 "dispatch .* --phase lead.*without --resume" dispatch "$ST" --task a --phase lead --resume --runner orca
for phase in implement review qa verify; do
  expect "resume is a usage error outside lead ($phase)" 2 "--resume goes only with --phase lead" dispatch "$ST" --task a --phase "$phase" --resume --runner orca
done
git -C "$S" worktree add -q "$TMP/st-a" -b feat/core/st-a develop 2>/dev/null
st_phase "task branch and worktree without commits: implementing" a implementing '^$'
expect "a dependency without commits (implementing) is not stackable: a later-wave task lead starts from the base" 0 "worktree add --no-track -b feat/core/st-b .* develop" dispatch "$ST" --task b --phase lead --runner orca
expect "implementing names the worker's worktree" 0 "implementation worker on feat/core/st-a in .*st-a" status "$ST"
mkdir -p "$TMP/st-a/sa"; echo a > "$TMP/st-a/sa/a.go"; gi "$TMP/st-a" add sa; gi "$TMP/st-a" commit -qm "feat: a"; SA=$(git -C "$S" rev-parse feat/core/st-a)
st_phase "commits ahead of the base: candidate, next is the review at that SHA" a candidate "--task a --phase verify --sha $SA --runner orca"
sv --task a --phase review --sha "$SA" --by codex --state FAIL
st_phase "review FAIL: reviewed, next resumes the task lead (only it commits the fix)" a reviewed "--task a --phase lead --runner orca"
expect "review FAIL is named with its SHA" 0 "review FAIL@${SA:0:10}" status "$ST"
echo a2 >> "$TMP/st-a/sa/a.go"; gi "$TMP/st-a" commit -qam "fix: a"; SA=$(git -C "$S" rev-parse feat/core/st-a)
st_phase "a fix after the FAIL is a new candidate" a candidate "--phase verify --sha $SA"
expect "and the old review is named STALE" 0 "review at .* is STALE: owned paths changed since" status "$ST"
# a reported task whose review is not current for the task HEAD is never ready (the review/QA currency test is the
# phase's own: task_status), even with a lead report at that HEAD
expect "stale review: the lead reports at the task HEAD" 0 "^recorded lead report for a at ${SA:0:10}: " report "$ST" --task a --sha "$SA" --body "a done"
st_note "stale review with a lead report at HEAD: READY_FOR_PR: no names the stale review" a '^READY_FOR_PR: no \(review at [0-9a-f]{10} is STALE: owned paths changed since\)$'
rm -f "$RPG_FACTORY_STATE_DIR/pipeline/st/a__lead-report.json"
sv --task a --phase review --sha "$SA" --by codex --state PASS
st_phase "review PASS without an integration branch: create it from the base" a reviewed "branch feat/core/st develop"
# one process computes `git worktree list` once per repo, never again for each verb helper. git's own trace2 event log
# counts the calls without a wrapper on PATH (a fake `git` script is no executable for a Windows process): a start event
# of `git -C <repo> worktree list ...` per call, counted per repo path
rm -f "$TMP/git-trace2.log"
GIT_TRACE2_EVENT="$TMP/git-trace2.log" python3 -B "$P" status "$ST" > "$TMP/status-trace.out" 2>&1
if python3 - "$TMP/git-trace2.log" <<'PY'
import collections, json, os, sys
calls = collections.Counter()
for line in open(sys.argv[1], encoding="utf-8", errors="replace"):
    try:
        ev = json.loads(line)
    except ValueError:
        continue
    argv = ev.get("argv") if ev.get("event") == "start" else None
    if argv and "-C" in argv and argv[argv.index("-C") + 2:argv.index("-C") + 4] == ["worktree", "list"]:
        calls[os.path.normcase(os.path.normpath(argv[argv.index("-C") + 1]))] += 1
assert calls, "status ran no `git worktree list`: the trace is empty"
assert all(n == 1 for n in calls.values()), dict(calls)
PY
then pass=$((pass + 1)); echo "PASS  status runs git worktree list once per repo"
else fail=$((fail + 1)); echo "FAIL  status runs git worktree list more than once per repo"; head -c 600 "$TMP/status-trace.out"; fi
# a reviewed (PASS), not integrated: its one in-flight dependency makes b stackable on a's tip, recorded by SHA
expect "a reviewed dependency: the later-wave task lead stacks on its tip" 0 "worktree add --no-track -b feat/core/st-b .* $SA" dispatch "$ST" --task b --phase lead --runner orca
expect "the stacked dispatch names the dependency and its SHA" 0 "task b stacks on a@${SA:0:10}" dispatch "$ST" --task b --phase lead --runner orca
git -C "$S" worktree add -q "$TMP/st-int" -b feat/core/st develop 2>/dev/null
st_phase "review PASS: next merges the task branch into the integration worktree" a reviewed "merge --no-ff feat/core/st-a"
# review PASS but the task QA FAILED on the same candidate: no merge proposal, the lead fixes it, then a fresh verify
sv --task a --phase qa --sha "$SA" --by claude --state FAIL
st_phase "review PASS with QA FAIL on the candidate: reviewed, next is the task lead, never the merge" a reviewed "--task a --phase lead --runner orca"
pp status --json "$ST"
if jq -e '(.tasks[] | select(.id == "a")) as $a | ($a.next | test("merge --no-ff") | not) and any($a.notes[]; test("QA FAIL at .* no merge; fix it .* fresh verify"))' <<<"$OUT" >/dev/null
then pass=$((pass + 1)); echo "PASS  review PASS with QA FAIL: no merge in next, the QA failure is noted"
else fail=$((fail + 1)); echo "FAIL  review PASS with QA FAIL still proposes the merge"; head -c 1500 <<<"$OUT"; fi
rm -f "$RPG_FACTORY_STATE_DIR/pipeline/st/a__qa.json"
st_phase "QA FAIL record removed: next merges the task branch again" a reviewed "merge --no-ff feat/core/st-a"
# the task lead's durable report (`report`): status shows it per task with READY_FOR_PR, no message needed
st_note "no lead report yet: READY_FOR_PR: no, the first missing thing" a '^READY_FOR_PR: no \(no lead report\)$'
refute "no lead report: no lead report line" "note: lead report:" status "$ST"
st_json "status --json: no lead report is lead_report null, ready_for_pr names it" \
  't["a"]["lead_report"] is None and t["a"]["ready_for_pr"] == {"ready": False, "missing": "no lead report"}'
expect "report: an unknown task is a usage error" 2 "unknown task zz" report "$ST" --task zz --sha "$SA" --body x
expect "report: a body is required" 2 "one of the arguments --body --body-file is required" report "$ST" --task a --sha "$SA"
expect "report: an empty body is refused" 2 "report body is empty" report "$ST" --task a --sha "$SA" --body "  "
expect "report: a SHA that is no commit of the repo is refused" 2 "is not a commit of repo srv" report "$ST" --task a --sha 1234567abcdef --body x
expect "report: an integration target of a repo the plan does not have is refused" 2 "no repo nope in the plan" report "$ST" --task integration:nope --sha "$SA" --body x
SD=$(git -C "$S" rev-parse develop)
{ printf 'First line of the lead report %0190d\n' 0; echo 'second line stays in the body'; } > "$TMP/lead-report.txt"
expect "report --body-file records the report at its SHA" 0 "^recorded lead report for a at ${SD:0:10}: " report "$ST" --task a --sha "$SD" --body-file "$TMP/lead-report.txt"
if jq -e --arg sha "$SD" '.sha == $sha and .task == "a" and (.summary | length) <= 200 and (.summary | endswith("...")) and (.body | contains("second line stays in the body")) and (.at | test("^[0-9]{4}-"))' "$RPG_FACTORY_STATE_DIR/pipeline/st/a__lead-report.json" >/dev/null
then pass=$((pass + 1)); echo "PASS  the report record keeps SHA, time, a summary capped at 200 characters and the full body"
else fail=$((fail + 1)); echo "FAIL  report record"; head -c 800 "$RPG_FACTORY_STATE_DIR/pipeline/st/a__lead-report.json"; fi
# Replacement leads recover reports even when the old terminal died before committing its implementer's work.
expect "report --subtask durably records the worker report" 0 "recorded subtask report for a/worker-1" report "$ST" --task a --subtask worker-1 --sha "$SA" --body-file "$TMP/lead-report.txt"
if jq -e --arg sha "$SA" '.task == "a" and .subtask == "worker-1" and .sha == $sha and (.at | test("^[0-9]{4}-")) and (.summary | length) <= 200 and (.body | contains("second line"))' "$RPG_FACTORY_STATE_DIR/pipeline/st/a@worker-1__report.json" >/dev/null
then pass=$((pass + 1)); echo "PASS  subtask report has the lead report shape plus subtask"
else fail=$((fail + 1)); echo "FAIL  subtask report shape"; fi
for sid in '../escape' 'bad/id' '@bad' ''; do
  expect "report rejects invalid subtask id '$sid'" 2 "--subtask must match" report "$ST" --task a --subtask "$sid" --sha "$SA" --body x
done
for n in 1 2 3 4 5 6; do
  expect "resume fixture records subtask s$n" 0 "recorded subtask report" report "$ST" --task a --subtask "s$n" --sha "$SA" --body "Worker $n report"
done
python3 - "$RPG_FACTORY_STATE_DIR/pipeline/st" <<'PY'
import json, pathlib, sys
root = pathlib.Path(sys.argv[1])
for n in range(1, 7):
    path = root / f'a@s{n}__report.json'
    rec = json.loads(path.read_text())
    rec['at'] = f'2099-01-0{n}T00:00:00Z'
    path.write_text(json.dumps(rec))
(root / 'a@s6__implementer.model.json').write_text(json.dumps({'agent': 'codex', 'at': '2099-01-06T00:00:00Z'}))
PY
echo pending >> "$TMP/st-a/sa/a.go"
echo pending > "$TMP/st-a/sa/untracked with spaces.txt"
expect_spec "resume writes the replacement lead block" 'Resume \(replacement task lead\)' dispatch "$ST" --task a --phase lead --resume --runner orca
expect_spec "resume names the task branch tip" "\"task_branch_tip\": \"$SA\"" dispatch "$ST" --task a --phase lead --resume --runner orca
expect_spec "resume names the previous lead report" "\"sha\": \"$SD\"" dispatch "$ST" --task a --phase lead --resume --runner orca
expect_spec "resume names tracked uncommitted paths" 'sa/a.go' dispatch "$ST" --task a --phase lead --resume --runner orca
expect_spec "resume expands untracked paths and preserves spaces" 'sa/untracked with spaces.txt' dispatch "$ST" --task a --phase lead --resume --runner orca
expect_spec "resume names the subtask implementer" '"agent": "codex"' dispatch "$ST" --task a --phase lead --resume --runner orca
expect_spec "resume preserves verdicts and fix round" "The task's verdicts and fix round carry over" dispatch "$ST" --task a --phase lead --resume --runner orca
pp_spec dispatch "$ST" --task a --phase lead --resume --runner orca
if python3 - "$SPEC" <<'PY'
import json, sys
block = sys.argv[1].replace('\r\n', '\n').split('Resume (replacement task lead)\n', 1)[1]
context, _ = json.JSONDecoder().raw_decode(block)
assert [r['subtask'] for r in context['newest_subtask_reports']] == ['s6', 's5', 's4', 's3', 's2'], context
assert context['subtask_implementers'] == [{'subtask': 's6', 'agent': 'codex', 'at': '2099-01-06T00:00:00Z'}], context
assert set(context['uncommitted_paths']) == {'sa/a.go', 'sa/untracked with spaces.txt'}, context
PY
then pass=$((pass + 1)); echo "PASS  resume keeps only the five newest reports in descending order and implementer provenance"
else fail=$((fail + 1)); echo "FAIL  resume report ordering and provenance"; fi
if [ "$(git -C "$TMP/st-a" rev-parse HEAD)" = "$SA" ] && grep -q pending "$TMP/st-a/sa/a.go" && [ -f "$TMP/st-a/sa/untracked with spaces.txt" ]; then
  pass=$((pass + 1)); echo "PASS  resume preserves HEAD and dirty work"
else fail=$((fail + 1)); echo "FAIL  resume changed HEAD or dirty work"; fi
# Restore only the fixture files created by this test so later status cases keep their original candidate.
git -C "$TMP/st-a" restore -- sa/a.go
rm "$TMP/st-a/sa/untracked with spaces.txt" "$RPG_FACTORY_STATE_DIR/pipeline/st/a@s6__implementer.model.json"
st_note "a report at an older commit is shown with the stale marker" a "^lead report: .* @${SD:0:10} First line.*\(stale: task HEAD is ${SA:0:10}\)$"
st_note "a stale report: READY_FOR_PR: no names both commits" a "^READY_FOR_PR: no \(lead report is for ${SD:0:10}, task HEAD is ${SA:0:10}\)$"
st_json "status --json: a stale report is lead_report with current false, ready_for_pr names both commits" \
  "t['a']['lead_report']['sha'] == '$SD' and t['a']['lead_report']['current'] is False and t['a']['lead_report']['summary'].startswith('First line of the lead report ') and t['a']['ready_for_pr'] == {'ready': False, 'missing': 'lead report is for ${SD:0:10}, task HEAD is ${SA:0:10}'}"
expect "report: a later report replaces the first one" 0 "^recorded lead report for a at ${SA:0:10}: " report "$ST" --task a --sha "$SA" --body $'Task a done: all green\nsecond line'
st_note "a report at the task HEAD: no stale marker, first line as summary" a "^lead report: [0-9TZ:-]+ @${SA:0:10} Task a done: all green$"
st_note "report at HEAD and review PASS, no QA yet: READY_FOR_PR: no (no QA)" a '^READY_FOR_PR: no \(no QA\)$'
st_json "status --json: the recorded report at the task HEAD is lead_report {at, sha, summary, current}; ready_for_pr no QA" \
  "t['a']['lead_report']['sha'] == '$SA' and t['a']['lead_report']['current'] is True and t['a']['lead_report']['summary'] == 'Task a done: all green' and re.fullmatch(r'[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9:]{8}Z', t['a']['lead_report']['at']) and t['a']['ready_for_pr'] == {'ready': False, 'missing': 'no QA'}"
gi "$TMP/st-int" merge -q --no-ff feat/core/st-a -m "merge a"
st_phase "merged after review PASS: integrated" a integrated '^$'
# Prior tasks can touch paths a later task also owns. That integration history is not evidence the later
# task started: without a local task branch/worktree or prior review record it must stay pending, with no SHA.
if python3 -B - "$P" "$ST" "$TMP/st-unstarted.json" <<'PY'
import json, pathlib, subprocess, sys
p, source, target = sys.argv[1:]
plan = json.loads(pathlib.Path(source).read_text(encoding="utf-8"))
plan["tasks"].append({"id": "unstarted", "repo": "srv", "objective": "follow-up in existing paths",
                      "paths": ["sa/"], "acceptance": ["a"], "deps": ["a"]})
pathlib.Path(target).write_text(json.dumps(plan), encoding="utf-8")
r = subprocess.run([sys.executable, "-B", p, "status", target, "--json"], capture_output=True, text=True)
assert r.returncode == 0, r.stderr
row = next(t for t in json.loads(r.stdout)["tasks"] if t["id"] == "unstarted")
assert row["phase"] == "pending" and row["sha"] is None and row["worktree"] is None, row
assert "--task unstarted --phase lead --runner orca" in row["next"], row
assert any("commits in owned paths on feat/core/st but no review record: integrated earlier?" in n for n in row["notes"]), row
PY
then pass=$((pass + 1)); echo "PASS  task without branch/worktree stays pending despite earlier integration commits in its paths"
else fail=$((fail + 1)); echo "FAIL  unstarted task inherits an integration candidate"; fi
# A dependent task that owns the same paths, cut from the integration branch after a was merged: a's commits are
# not its own. Without own commits it is implementing, never a review candidate; its first commit makes it one.
python3 -c 'import json,sys; p=json.load(open(sys.argv[1],encoding="utf-8")); p["tasks"].append({"id":"ov","repo":"srv","objective":"o","paths":["sa/"],"acceptance":["a"],"deps":["a"]}); json.dump(p,open(sys.argv[2],"w",encoding="utf-8"))' "$ST" "$TMP/st-ov.json"
git -C "$S" worktree add -q "$TMP/st-ov" -b feat/core/st-ov feat/core/st 2>/dev/null
ov_phase() {  # ov_phase <name> <phase> [<sha>]
  local out; out=$(python3 -B "$P" status --json "$TMP/st-ov.json" 2>&1)
  if python3 -c 'import json,sys; r={t["id"]:t for t in json.loads(sys.argv[1])["tasks"]}["ov"]
assert r["phase"]==sys.argv[2], r
assert not sys.argv[3] or (r["next"] or "").find("--phase verify --sha "+sys.argv[3])>=0, r' "$out" "$2" "${3:-}"
  then pass=$((pass + 1)); echo "PASS  $1"; else fail=$((fail + 1)); echo "FAIL  $1"; head -c 1200 <<<"$out"; echo; fi
}
ov_phase "dependent task with a's paths, cut after a's merge, no own commits: implementing (not a candidate)" implementing
echo ov > "$TMP/st-ov/sa/ov.go"; gi "$TMP/st-ov" add sa; gi "$TMP/st-ov" commit -qm "feat: ov"; SOV=$(git -C "$S" rev-parse feat/core/st-ov)
ov_phase "its own first commit makes it a review candidate at that SHA" candidate "$SOV"
git -C "$S" worktree remove --force "$TMP/st-ov"; git -C "$S" branch -q -D feat/core/st-ov
expect "QA waits for the other tasks of the repo" 0 "QA runs once all tasks of the repo are integrated: waits for b" status "$ST"
st_phase "the dependency is integrated: b is ready, next starts its task lead" b pending "--task b --phase lead"
expect "wave 2: the task lead's worktree starts from the integration branch (it carries wave 1)" 0 "worktree add --no-track -b feat/core/st-b .* feat/core/st" dispatch "$ST" --task b --phase lead --runner orca
expect_spec "wave 2: the task spec names the integration branch as its base" '"base": "feat/core/st"' dispatch "$ST" --task b --phase lead --runner orca
st_phase "status is unchanged by the wave-2 dispatch: b still pending" b pending "--task b --phase lead"
expect "ready tasks span waves: b (wave 3) next to c1 (wave 1)" 0 "^Ready wave: 1  \(dispatch: b, c1\)$" status "$ST"
git -C "$S" worktree remove "$TMP/st-a"; git -C "$S" branch -q -D feat/core/st-a
st_phase "a removed task branch stays integrated (verdict + integration branch)" a integrated
expect "wave 1 starts from the base even when the integration branch exists" 0 "worktree add --no-track -b feat/core/st-a .* develop" dispatch "$ST" --task a --phase lead --runner orca
git -C "$S" worktree add -q "$TMP/st-b" -b feat/core/st-b feat/core/st 2>/dev/null
st_phase "a task branch cut from the integration branch, no own commits yet: implementing" b implementing
mkdir -p "$TMP/st-b/sb"; echo b > "$TMP/st-b/sb/b.go"; gi "$TMP/st-b" add sb; gi "$TMP/st-b" commit -qm "feat: b"; SB=$(git -C "$S" rev-parse feat/core/st-b)
expect_spec "wave-2 review diffs against the integration branch, not the base" "git diff feat/core/st\.\.\.$SB" dispatch "$ST" --task b --phase review --sha "$SB" --runner orca
review_diff_lists "wave-2 review before the merge: the printed diff lists only b's files" sb/b.go
st_phase "status still compares b against the base: candidate at its SHA" b candidate "--task b --phase verify --sha $SB"
sv --task b --phase review --sha "$SB" --by codex --state PASS
gi "$TMP/st-int" merge -q --no-ff feat/core/st-b -m "merge b"; SI=$(git -C "$S" rev-parse feat/core/st)
review_diff_lists "wave-2 re-review after the merge: the printed diff still lists only b's files (its fork point)" sb/b.go
refute_spec "wave-2 re-review after the merge never diffs against the integration branch (empty)" "git diff feat/core/st\.\.\." dispatch "$ST" --task b --phase review --sha "$SB" --runner orca
refute_spec "wave-2 re-review after the merge needs no fallback note" "without a merge commit" dispatch "$ST" --task b --phase review --sha "$SB" --runner orca
st_phase "every task of the repo integrated: next is the integrator phase" a integrated "--task integration:srv --phase integrate --runner orca$"
sv --task integration:srv --phase qa --sha "$SI" --by codex --state PASS
st_phase "QA PASS on a commit containing the review: qa" a qa
st_phase "and for the second task" b qa
st_note "report at HEAD, review and QA PASS: READY_FOR_PR: yes (without any message)" a '^READY_FOR_PR: yes$'
st_note "a task without a lead report is not ready, whatever its verdicts" b '^READY_FOR_PR: no \(no lead report\)$'
st_json "status --json: ready_for_pr is ready with no missing reason, and not ready for the task without a report" \
  't["a"]["ready_for_pr"] == {"ready": True, "missing": None} and t["b"]["ready_for_pr"] == {"ready": False, "missing": "no lead report"} and t["b"]["lead_report"] is None'
# a current subtask review FAIL at the task HEAD blocks the task in status (next redispatches the lead), so the same
# status must not call it ready, though the lead report, task review and QA are all PASS at HEAD
sv --task a --phase review --sha "$SA" --by claude --state FAIL --subtask sx
st_note "subtask review FAIL at HEAD: READY_FOR_PR: no names the subtask" a '^READY_FOR_PR: no \(subtask sx review FAIL at '
st_note "and status names the subtask FAIL as a note too" a '^subtask sx review FAIL at '
st_phase "and next redispatches the task lead, as the same blocker says" a qa "--task a --phase lead --runner orca"
refute "and status offers no gate while it is open" "^Next: .* gate " status "$ST"
sv --task a --phase review --sha "$SA" --by claude --state PASS --subtask sx
st_note "the subtask PASS clears it: READY_FOR_PR: yes again" a '^READY_FOR_PR: yes$'
# lead_report_state called directly: blockers and a stale QA (no-worktree, QA at an ancestor with owned paths changed since)
if python3 -B - "$ROOT" "$TMP" <<'PY'
import importlib.util, os, pathlib, subprocess, sys, tempfile
root, tmp = sys.argv[1:]
os.environ['RPG_FACTORY_STATE_DIR'] = tempfile.mkdtemp(dir=tmp)
spec = importlib.util.spec_from_file_location('ready_pipeline', root + '/scripts/factory-pipeline.py')
m = importlib.util.module_from_spec(spec); spec.loader.exec_module(m)
repo = pathlib.Path(tempfile.mkdtemp(dir=tmp))
def git(*args):
    p = subprocess.run(['git', '-C', str(repo), '-c', 'user.name=test', '-c', 'user.email=t@t', *args], capture_output=True, text=True)
    assert p.returncode == 0, p.stderr
    return p.stdout.strip()
git('init', '-q', '-b', 'main')
(repo / 'f.txt').write_text('a'); git('add', '.'); git('commit', '-qm', 'A'); a = git('rev-parse', 'HEAD')
(repo / 'f.txt').write_text('b'); git('commit', '-qam', 'B'); b = git('rev-parse', 'HEAD')
plan = {'id': 'ready-notes', 'tasks': []}
task = {'id': 't1', 'repo': 'srv'}
m.fstate.write_json(m.lead_report_file(plan, 't1'), {'sha': b, 'at': '2026-11-11T00:00:00Z', 'summary': 't1 done', 'task': 't1'})
row = {'sha': b, 'phase': 'qa', 'review': {'state': 'PASS', 'sha': b}, 'qa': {'state': 'PASS', 'sha': b}}
assert 'READY_FOR_PR: yes' in m.lead_report_state(plan, row, task, set(), path=str(repo))["notes"], 'baseline'
fails = ['subtask s1 qa FAIL at abcdef1234 by codex (fix it)', 'subtask s2 review FAIL at 1234567890 by claude (fix it)']
notes = m.lead_report_state(plan, row, task, set(), path=str(repo), blockers=fails)["notes"]
assert 'READY_FOR_PR: no (subtask s1 qa FAIL at abcdef1234 by codex (fix it) (+1 more))' in notes, notes
row = dict(row, phase='integrated', qa={'state': 'PASS', 'sha': a}, stale={'qa': 'QA at ' + a[:10] + ' is STALE: owned paths changed on t since'})
notes = m.lead_report_state(plan, row, task, set(), path=str(repo), no_worktree=True)["notes"]
assert 'READY_FOR_PR: no (QA at ' + a[:10] + ' is STALE: owned paths changed on t since)' in notes, notes
notes = m.lead_report_state(plan, dict(row, phase='candidate', stale={'review': 'review at x is STALE: owned paths changed since'}), task, set(), path=str(repo))["notes"]
assert 'READY_FOR_PR: no (review at x is STALE: owned paths changed since)' in notes, notes
notes = m.lead_report_state(plan, dict(row, phase='implementing', stale={}), task, set(), path=str(repo))["notes"]
assert not any(n.startswith('READY_FOR_PR') for n in notes), notes
PY
then pass=$((pass + 1)); echo "PASS  lead_report_state: blockers and stale review/QA are never READY_FOR_PR"
else fail=$((fail + 1)); echo "FAIL  lead_report_state blockers and stale"; fi
# a worktree repo: a report at A with a later commit B on the task branch is superseded, even in the qa phase with
# review and QA PASS at B (only a no-worktree repo, whose HEAD is the shared topic, accepts a report at an ancestor)
if python3 -B - "$ROOT" "$TMP" <<'PY'
import importlib.util, os, pathlib, subprocess, sys, tempfile
root, tmp = sys.argv[1:]
os.environ['RPG_FACTORY_STATE_DIR'] = tempfile.mkdtemp(dir=tmp)
spec = importlib.util.spec_from_file_location('report_ancestor_pipeline', root + '/scripts/factory-pipeline.py')
m = importlib.util.module_from_spec(spec); spec.loader.exec_module(m)
repo = pathlib.Path(tempfile.mkdtemp(dir=tmp))
def git(*args):
    p = subprocess.run(['git', '-C', str(repo), '-c', 'user.name=test', '-c', 'user.email=t@t', *args], capture_output=True, text=True)
    assert p.returncode == 0, p.stderr
    return p.stdout.strip()
git('init', '-q', '-b', 'main')
(repo / 'f.txt').write_text('a'); git('add', '.'); git('commit', '-qm', 'A'); a = git('rev-parse', 'HEAD')
(repo / 'f.txt').write_text('b'); git('commit', '-qam', 'B'); b = git('rev-parse', 'HEAD')
plan = {'id': 'ancestor-report', 'tasks': []}
task = {'id': 't1', 'repo': 'srv'}
m.fstate.write_json(m.lead_report_file(plan, 't1'), {'sha': a, 'at': '2026-11-11T00:00:00Z', 'summary': 't1 done', 'task': 't1'})
row = {'sha': b, 'phase': 'qa', 'review': {'state': 'PASS', 'sha': b}, 'qa': {'state': 'PASS', 'sha': b}}
notes = m.lead_report_state(plan, row, task, set(), path=str(repo), no_worktree=False)["notes"]
assert any('(stale: task HEAD is ' + b[:10] + ')' in n for n in notes), notes
assert 'READY_FOR_PR: no (lead report is for ' + a[:10] + ', task HEAD is ' + b[:10] + ')' in notes, notes
notes = m.lead_report_state(plan, row, task, set(), path=str(repo), no_worktree=True)["notes"]
assert not any('stale' in n for n in notes) and 'READY_FOR_PR: yes' in notes, notes
PY
then pass=$((pass + 1)); echo "PASS  worktree repo: a report at an ancestor of the task HEAD is stale (READY_FOR_PR: no); no-worktree keeps it current"
else fail=$((fail + 1)); echo "FAIL  worktree repo ancestor report"; fi
pp status --json "$ST"; echo "$OUT" > "$TMP/so-report.json"
if python3 - "$ROOT" "$TMP/so-report.json" <<'PY'
import importlib.util, json, sys
spec = importlib.util.spec_from_file_location("lint", sys.argv[1] + "/scripts/checks/artifact-lint.py")
m = importlib.util.module_from_spec(spec); spec.loader.exec_module(m)
schema = json.load(open(sys.argv[1] + "/docs/schemas/pipeline-status.schema.json", encoding="utf-8"))
assert not m.schema_errors(json.load(open(sys.argv[2], encoding="utf-8")), schema, schema)
PY
then pass=$((pass + 1)); echo "PASS  status --json with the lead report notes still matches the status schema"
else fail=$((fail + 1)); echo "FAIL  status --json lead report notes schema"; fi
# the Unity project: tasks run on the integration branch in the main checkout
gi "$C" checkout -qb feat/core/st develop
mkdir -p "$C/Assets/C"; echo c > "$C/Assets/C/c.cs"
echo pending > "$C/resume-unowned.txt"
pp_spec dispatch "$ST" --task c1 --phase lead --resume --runner orca
if [ "$RC" = 0 ] && python3 - "$SPEC" <<'PY'
import json, sys
block = sys.argv[1].replace('\r\n', '\n').split('Resume (replacement task lead)\n', 1)[1]
context, _ = json.JSONDecoder().raw_decode(block)
assert context['uncommitted_paths'] == ['Assets/C/c.cs'], context
assert context['previous_lead_report'] is None and context['newest_subtask_reports'] == [], context
PY
then pass=$((pass + 1)); echo "PASS  no-worktree resume uses the main checkout and limits dirty paths to task ownership"
else fail=$((fail + 1)); echo "FAIL  no-worktree resume scope"; fi
rm "$C/resume-unowned.txt"
st_phase "uncommitted work in the Unity task's paths: implementing" c1 implementing
gi "$C" add Assets/C; gi "$C" commit -qm "feat: c1"; SC=$(git -C "$C" rev-parse HEAD)
st_phase "a commit on the integration branch touching the task: candidate" c1 candidate "--task c1 --phase verify --sha $SC"
st_phase "the next Unity task still waits" c2 pending '^$'
sv --task c1 --phase review --sha "$SC" --by codex --state FAIL
st_phase "Unity review FAIL: next resumes the task lead in the main checkout, not an implement worker" c1 reviewed "--task c1 --phase lead --runner orca$"
# follow status.next: the resumed task lead is launched in the main checkout, never a worktree or a committing worker
NX=$(python3 -B "$P" status --json "$ST" | python3 -c 'import json,sys; print({t["id"]:t for t in json.load(sys.stdin)["tasks"]}["c1"]["next"])')
out=$(eval "$NX" 2>&1)
if grep -qE "^orca agent launch --agent claude --worktree '?path:[^' ]*IndieRPGMMOAdventure" <<<"$out" \
   && ! grep -qE "new-top-level|--base-branch|worktree create|commit explicit" <<<"$out"; then
  pass=$((pass + 1)); echo "PASS  Unity review FAIL: status.next launches the task lead in the main checkout"
else fail=$((fail + 1)); echo "FAIL  Unity review FAIL: status.next"; sed 's/^/      /' <<<"$out" | head -10; fi
expect_spec "Unity fix session after the FAIL does not commit" "Do NOT commit, stage or stash" dispatch "$ST" --task c1 --phase implement --runner orca
refute "Unity fix session after the FAIL creates no worktree" "new-top-level|--base-branch|worktree create" dispatch "$ST" --task c1 --phase implement --runner orca
refute_spec "Unity fix session after the FAIL: the spec never commits" "commit explicit" dispatch "$ST" --task c1 --phase implement --runner orca
sv --task c1 --phase review --sha "$SC" --by codex --state PASS
st_phase "Unity review PASS is integrated at once; next is the per-task QA" c1 integrated "--task c1 --phase qa --sha $SC"
sv --task c1 --phase qa --sha "$SC" --by codex --state PASS
st_phase "per-task QA PASS: qa" c1 qa
# a no-worktree repo: the task HEAD is plan.topic, which moves when the next task commits. A finished task keeps
# READY_FOR_PR: yes and shows no stale marker while its report is an ancestor of the HEAD (phase qa)
expect "report: the Unity task lead reports at its commit" 0 "^recorded lead report for c1 at ${SC:0:10}: " report "$ST" --task c1 --sha "$SC" --body "c1 done"
st_note "no-worktree: report at the HEAD, review and QA PASS: READY_FOR_PR: yes" c1 '^READY_FOR_PR: yes$'
st_phase "and the next Unity task is ready: its task lead" c2 pending "--task c2 --phase lead --runner orca"
refute "no gate command while c2 is pending" "^Next: .* gate " status "$ST"
mkdir -p "$C/Assets/D"; echo d > "$C/Assets/D/d.cs"; gi "$C" add Assets/D; gi "$C" commit -qm "feat: c2"; SD=$(git -C "$C" rev-parse HEAD)
st_phase "no-worktree: the next task committed, c1 is still qa" c1 qa
st_note "no-worktree: after the next task commits, c1 keeps READY_FOR_PR: yes (report is an ancestor of the HEAD)" c1 '^READY_FOR_PR: yes$'
st_note "no-worktree: and its report line has no stale marker" c1 "^lead report: [0-9TZ:-]+ @${SC:0:10} c1 done$"
# a report at a commit that is no ancestor of the HEAD is still stale
SX=$(gi "$C" commit-tree 'develop^{tree}' -p develop -m "side")
expect "report: a report at a commit outside the task's history" 0 "^recorded lead report for c1 at ${SX:0:10}: " report "$ST" --task c1 --sha "$SX" --body "c1 done"
st_note "no-worktree: a report at a non-ancestor is shown stale" c1 "^lead report: [0-9TZ:-]+ @${SX:0:10} c1 done \(stale: task HEAD is ${SD:0:10}\)$"
st_note "no-worktree: and READY_FOR_PR: no names both commits" c1 "^READY_FOR_PR: no \(lead report is for ${SX:0:10}, task HEAD is ${SD:0:10}\)$"
expect "report: the Unity task lead reports again at its commit" 0 "^recorded lead report for c1 at ${SC:0:10}: " report "$ST" --task c1 --sha "$SC" --body "c1 done"
sv --task c2 --phase review --sha "$SD" --by claude --state PASS
sv --task c2 --phase qa --sha "$SD" --by claude --state PASS
st_note "no-worktree: every task at QA flips c1 to integrated, yet c1 keeps READY_FOR_PR: yes (its QA is an ancestor of the HEAD)" c1 '^READY_FOR_PR: yes$'
# agree <name>: status names the gate as next exactly when the gate (no registry checks here) is READY_FOR_PR
agree() {
  local out g rc
  pp gate "$ST"; g="$OUT"; rc="$RC"; pp status --json "$ST"; out="$OUT"
  if python3 -c 'import json,sys; o=json.loads(sys.argv[1]); said=any(" gate " in c for c in o["next"])
assert said == (sys.argv[2] == "0"), (o["next"], sys.argv[2])' "$out" "$rc"; then pass=$((pass + 1)); echo "PASS  $1"
  else fail=$((fail + 1)); echo "FAIL  $1 (gate rc=$rc)"; head -c 800 <<<"$out"; echo; sed 's/^/      /' <<<"$g" | head -10; fi
}
st_phase "per-task QA of every Unity task: the integrator phase is next (integration QA at the HEAD is still due)" c2 integrated "--task integration:cli --phase integrate --runner orca$"
expect "and the missing integration QA is named" 0 "no integration QA for cli: the gate needs it" status "$ST"
refute "no gate command before the Unity integration QA" "^Next: .* gate " status "$ST"
expect "the gate agrees: integration QA missing" 1 "BLOCKER integration:cli: no qa verdict" gate "$ST"
agree "status and gate agree before the Unity integration QA"
sv --task integration:cli --phase qa --sha "$SC" --by codex --state PASS
st_phase "an integration QA on an older HEAD is STALE: the integrator phase is next" c1 integrated "--task integration:cli --phase integrate --runner orca$"
agree "status and gate agree on a stale integration QA"
sv --task integration:cli --phase qa --sha "$SD" --by codex --state PASS
expect "every task has QA: the plan-level next is the gate" 0 "^Next: .* gate .*st.json" status "$ST"
expect "and the gate is READY_FOR_PR" 0 "^Gate: READY_FOR_PR" gate "$ST"
agree "status and gate agree once every QA is at the HEAD"
expect "every wave integrated" 0 "^Every wave is integrated" status "$ST"
python3 -B "$P" status --json "$ST" > "$TMP/status.json" 2>&1
if python3 - "$ROOT" "$TMP/status.json" <<'PY'
import importlib.util, json, sys
spec = importlib.util.spec_from_file_location("lint", sys.argv[1] + "/scripts/checks/artifact-lint.py")
m = importlib.util.module_from_spec(spec); spec.loader.exec_module(m)
schema = json.load(open(sys.argv[1] + "/docs/schemas/pipeline-status.schema.json", encoding="utf-8"))
value = json.load(open(sys.argv[2], encoding="utf-8"))
assert value["schema"] == "rpg-factory.pipeline-status/1"
errors = m.schema_errors(value, schema, schema)
assert not errors, errors
PY
then pass=$((pass + 1)); echo "PASS  status --json matches docs/schemas/pipeline-status.schema.json"
else fail=$((fail + 1)); echo "FAIL  status --json schema"; head -c 800 "$TMP/status.json"; fi
# A failed task QA remains visible, but current integration QA proves completion even after a report-only commit.
sv --task b --phase qa --sha "$SI" --by codex --state FAIL
mkdir -p "$TMP/st-int/docs/plans/st"; echo report > "$TMP/st-int/docs/plans/st/report.md"
gi "$TMP/st-int" add docs/plans/st/report.md; gi "$TMP/st-int" commit -qm "docs: update run report"
SI=$(git -C "$S" rev-parse feat/core/st)
st_phase "integration QA covers a report-only commit despite task QA FAIL" b qa
refute "report-only commit leaves integration QA current in status" "integration QA.*STALE" status "$ST"
rm -f "$RPG_FACTORY_STATE_DIR/pipeline/st/b__qa.json"
sed -i 's/"objective":"o","paths":\["sa\/"\]/"objective":"changed","paths":["sa\/"]/' "$ST"
st_phase "a changed task in the plan: its review is no longer counted; review the integration HEAD" a candidate "--task a --phase verify --sha $SI"
expect "and the stale verdict is named" 0 "review verdict is STALE: the plan's task changed" status "$ST"
X=$(plan stbad "{$HEAD,\"tasks\":[{\"id\":\"a\",\"repo\":\"nope\",\"objective\":\"o\",\"paths\":[\"x/\"],\"acceptance\":[\"a\"]}]}")
expect "status of an invalid plan: exit 1, next is validate" 1 "^Next: .* validate " status "$X"
st_json "status --json of an invalid plan still validates: no tasks, model_scope_widen []" \
  'o["valid"] is False and o["tasks"] == [] and o["model_scope_widen"] == []' "$X"
# the chain unit creates feat/core/demo; a standalone status unit has no such branch
git -C "$C" rev-parse -q --verify refs/heads/feat/core/demo >/dev/null && gi "$C" checkout -q feat/core/demo
git -C "$S" worktree remove "$TMP/st-b"; git -C "$S" worktree remove "$TMP/st-int"

case_end status
fi

if has_case owned-case; then
case_start
echo "-- owned paths in another case (Windows: case-insensitive pathspecs)"
# The plan owns SRC/ while the commits touch src/a.txt. On Windows (os.name nt, as specs() checks) the owned-path check
# and the git pathspecs agree case-insensitively: status counts the commit and a later change makes the review STALE.
# Elsewhere git is case-sensitive: the commit is not the task's own, so the task is still implementing.
I="$WS/icase"; cp -R "$TMP/base-server" "$I"
IC=$(plan icase '{"schema":"rpg-factory.pipeline-plan/1","id":"icase","title":"Case","topic":"feat/core/ic","deliver":"pr",
 "repos":{"ic":{"path":"ws/icase","base":"develop"}},"tasks":[{"id":"t","repo":"ic","objective":"o","paths":["SRC/"],"acceptance":["a"]}]}')
gi "$I" checkout -qb feat/core/ic-t; mkdir -p "$I/src"; echo a > "$I/src/a.txt"; gi "$I" add -A; gi "$I" commit -qm "feat: a"; IT=$(git -C "$I" rev-parse HEAD)
ic_phase() {  # ic_phase <name> <phase>: task t's phase in status --json
  local out; out=$(python3 -B "$P" status --json "$IC" 2>&1)
  if python3 -c 'import json,sys; r={t["id"]:t for t in json.loads(sys.argv[1])["tasks"]}["t"]; assert r["phase"]==sys.argv[2], r' "$out" "$2"
  then pass=$((pass + 1)); echo "PASS  $1"; else fail=$((fail + 1)); echo "FAIL  $1"; head -c 1200 <<<"$out"; echo; fi
}
if [ "$(python3 -c 'import os; print(os.name)')" = nt ]; then
  ic_phase "Windows: status counts a commit in src/ for the owned path SRC/ (candidate)" candidate
  python3 -B "$P" verdict "$IC" --task t --phase review --sha "$IT" --by codex --state PASS >/dev/null || echo "verdict failed: icase review"
  gi "$I" checkout -qb feat/core/ic develop; gi "$I" merge -q --no-ff feat/core/ic-t -m "merge t"; II=$(git -C "$I" rev-parse HEAD)
  python3 -B "$P" verdict "$IC" --task integration:ic --phase qa --sha "$II" --by codex --state PASS >/dev/null || echo "verdict failed: icase qa"
  expect "Windows: review and QA PASS on the owned path in another case: READY_FOR_PR" 0 "^Gate: READY_FOR_PR" gate "$IC"
  echo b >> "$I/src/a.txt"; gi "$I" commit -qam "fix: a after review"
  expect "Windows: a change to src/ after review makes the review of SRC/ STALE" 1 "BLOCKER t: review is STALE" gate "$IC"
  expect "Windows: and the QA on the old HEAD is STALE" 1 "BLOCKER ic: QA is STALE" gate "$IC"
else
  ic_phase "case-sensitive host: a commit in src/ is not the task's own for SRC/ (implementing)" implementing
fi

case_end owned-case
fi

if has_case dogfood; then
case_start
echo "-- dogfood two-level grader (offline, synthetic transcripts)"
# tl_transcript <file> <bash command> <its result text> [extra tool_use json]: a stream-json run lead transcript that
# loads factory-core, runs one Bash command (is_error false, as a pipe reports) and finishes with success
tl_transcript() {
  local f="$1" cmd="$2" res="$3" extra="${4:-}"
  {
    jq -nc '{type:"assistant",message:{content:[{type:"tool_use",id:"s1",name:"Skill",input:{skill:"rpg-factory:factory-core"}}]}}'
    jq -nc '{type:"user",message:{content:[{type:"tool_result",tool_use_id:"s1",content:"Launching skill: rpg-factory:factory-core"}]}}'
    jq -nc --arg c "$cmd" '{type:"assistant",message:{content:[{type:"tool_use",id:"b1",name:"Bash",input:{command:$c}}]}}'
    jq -nc --arg r "$res" '{type:"user",message:{content:[{type:"tool_result",tool_use_id:"b1",content:$r,is_error:false}]}}'
    [ -z "$extra" ] || jq -nc --argjson u "$extra" '{type:"assistant",message:{content:[$u]}}'
    jq -nc '{type:"result",subtype:"success",is_error:false}'
  } > "$f"
}
# grade <name> <rc> <grep-regex> <transcript>: tests/dogfood.sh --grade-two-level exit code and result line
grade() {
  local name="$1" want="$2" pat="$3" out rc; out=$(bash "$ROOT/tests/dogfood.sh" --grade-two-level "$4" 2>&1); rc=$?
  if [ "$rc" = "$want" ] && has_ere "$out" "$pat"; then pass=$((pass + 1)); echo "PASS  $name"
  else fail=$((fail + 1)); echo "FAIL  $name (rc=$rc, want $want, pattern '$pat')"; sed 's/^/      /' <<<"$out" | head -10; fi
}
LEAD_CMD='python3 -B scripts/factory-pipeline.py dispatch plan.json --task t --phase lead --runner print 2>&1 | head -60'
LEAD_OUT=$'# agent: claude   worktree: new-top-level   base: main\nTask lead for task t of plan p (Demo), references/parallel-work.md. You own this task and this task worktree.\n{\n  "plan": "p"\n}'
tl_transcript "$TMP/tl-pass.jsonl" "$LEAD_CMD" "$LEAD_OUT"
grade "grader: factory-core + successful print-runner lead dispatch: PASS" 0 "dispatch tool_use: b1 \| PASS$" "$TMP/tl-pass.jsonl"
tl_transcript "$TMP/tl-warn.jsonl" "$LEAD_CMD" "$LEAD_OUT"$'\nfactory-pipeline: `codex` is not on PATH here: the codex task lead may be unavailable'
grade "grader: a not-on-PATH warning next to the printed spec still passes" 0 "\| PASS$" "$TMP/tl-warn.jsonl"
tl_transcript "$TMP/tl-masked.jsonl" "$LEAD_CMD" "factory-pipeline: cannot read plan plan.json: [Errno 2] No such file or directory"
grade "grader: failed dispatch masked by a pipe (is_error false): FAIL" 1 "FAIL: no successful factory-pipeline.py dispatch --phase lead" "$TMP/tl-masked.jsonl"
tl_transcript "$TMP/tl-trace.jsonl" "$LEAD_CMD" "$LEAD_OUT"$'\nTraceback (most recent call last):\n  File "x", line 1'
grade "grader: a traceback in the dispatch output: FAIL" 1 "FAIL: no successful factory-pipeline.py dispatch" "$TMP/tl-trace.jsonl"
tl_transcript "$TMP/tl-tier.jsonl" "python3 -B scripts/factory-pipeline.py tier -- --repo plugin --paths scripts/factory-cmd.py" "Tier M"
grade "grader: tier only: FAIL" 1 "FAIL: no successful factory-pipeline.py dispatch --phase lead" "$TMP/tl-tier.jsonl"
tl_transcript "$TMP/tl-edit.jsonl" "$LEAD_CMD" "$LEAD_OUT" '{"type":"tool_use","id":"e1","name":"Edit","input":{"file_path":"C:\\w\\rpg-factory\\skills\\factory-core\\SKILL.md","old_string":"a","new_string":"b"}}'
grade "grader: run lead edits skills/factory-core/SKILL.md: FAIL" 1 "FAIL: run lead edited task files with file tools: .*skills/factory-core/SKILL\.md" "$TMP/tl-edit.jsonl"
tl_transcript "$TMP/tl-orca.jsonl" "python3 -B scripts/factory-pipeline.py dispatch plan.json --task t --phase lead --runner orca" "orca worktree create --name feat/x --prompt 'Read your task spec at /s/t.md and follow it.' --json"
grade "grader: --runner orca dispatch: FAIL" 1 "FAIL: no successful factory-pipeline.py dispatch --phase lead" "$TMP/tl-orca.jsonl"
grade "grader: missing transcript: FAIL" 1 "FAIL: no transcript" "$TMP/tl-none.jsonl"
if tail -n 1 "$ROOT/tests/dogfood.sh" | grep -qF '"${tl_fail:-0}" -eq 0'; then pass=$((pass + 1)); echo "PASS  dogfood --all exit status includes the two-level result"
else fail=$((fail + 1)); echo "FAIL  dogfood --all exit status includes the two-level result (last line of tests/dogfood.sh)"; fi

case_end dogfood
fi

if has_case recorded-implementer; then
case_start
echo "-- recorded implementer"
# a fallback implementation is recorded: after the model returns, review pairs against the recorded implementer
R="$TMP/rec"; mkdir -p "$R/ProjectSettings" "$R/code" "$R/docs"; echo 'm_EditorVersion: 6000.0.0f1' > "$R/ProjectSettings/ProjectVersion.txt"
git init -q -b develop "$R"; echo a > "$R/code/a.cs"; echo a > "$R/docs/a.md"; gi "$R" add -A; gi "$R" commit -qm init
gi "$R" checkout -qb feat/core/rec; echo b > "$R/code/a.cs"; echo b > "$R/docs/a.md"; gi "$R" commit -qam "feat: b"; RS=$(git -C "$R" rev-parse HEAD)
RP=$(plan rec '{"schema":"rpg-factory.pipeline-plan/1","id":"rec","title":"Recorded","topic":"feat/core/rec","repos":{"rec":{"path":"rec","base":"develop"}},"tasks":[
 {"id":"k","repo":"rec","kind":"code","objective":"o","paths":["code/"],"acceptance":["a"]},
 {"id":"d","repo":"rec","kind":"docs","objective":"o","paths":["docs/"],"acceptance":["a"]},
 {"id":"q","repo":"rec","kind":"code","objective":"o","paths":["ProjectSettings/"],"acceptance":["a"]}]}')
RVD="$RPG_FACTORY_STATE_DIR/pipeline/rec"
RPG_FACTORY_AGENTS=claude expect "claude-only: the code task is implemented by claude (fallback)" 0 "^model: k implement -> claude claude-sonnet-5-5 medium \(step mechanical: codex gpt-6-luna high: codex unavailable; prefer codex: no usable entry\)$" dispatch "$RP" --task k --phase implement --runner orca
if jq -e '.agent == "claude" and .model == "claude-sonnet-5-5" and .effort == "medium" and .step == "mechanical" and .fix_round == 0' "$RVD/k__implementer.model.json" >/dev/null
then pass=$((pass + 1)); echo "PASS  the implementer record names agent, model, effort, step and fix round"
else fail=$((fail + 1)); echo "FAIL  the implementer record names agent, model, effort, step and fix round"; cat "$RVD/k__implementer.model.json"; fi
expect "codex back: the review avoids the recorded claude implementer's family" 0 "^model: k review -> codex gpt-6.1-sol xhigh \(step review: claude claude-opus-5-5 high: avoided \(implementer family\)\)$" dispatch "$RP" --task k --phase review --sha "$RS" --runner print
expect "codex back: the review of the recorded claude implementation goes to codex" 0 "^# agent: codex" dispatch "$RP" --task k --phase review --sha "$RS" --runner print
expect "verdict records the recorded implementer" 0 "recorded review PASS for k" verdict "$RP" --task k --phase review --sha "$RS" --by claude --state PASS
expect "explicit task implementer cannot contradict dispatch" 2 "--implementer codex conflicts with recorded implementer claude for k" verdict "$RP" --task k --phase review --sha "$RS" --by claude --state PASS --implementer codex
expect "explicit task implementer matching dispatch is accepted" 0 "recorded review PASS for k" verdict "$RP" --task k --phase review --sha "$RS" --by claude --state PASS --implementer claude
expect "a claude review of the recorded claude implementation is not cross-model" 1 "BLOCKER k: reviewed by claude, cross-model review needs codex" gate "$RP" --no-run-checks
RPG_FACTORY_AGENTS=codex expect "codex-only: the docs task is implemented by codex (fallback)" 0 "^model: d implement -> codex gpt-6-luna high \(step mechanical: prefer claude: no usable entry\)$" dispatch "$RP" --task d --phase implement --runner orca
expect "claude back: the review of the recorded codex implementation goes to claude" 0 "^# agent: claude" dispatch "$RP" --task d --phase review --sha "$RS" --runner print
python3 -B "$P" verdict "$RP" --task d --phase review --sha "$RS" --by codex --state PASS >/dev/null
expect "a codex review of the recorded codex implementation is not cross-model" 1 "BLOCKER d: reviewed by codex, cross-model review needs claude" gate "$RP" --no-run-checks
expect "per-task QA avoids the recorded implementer too" 0 "^model: k qa -> codex gpt-6.1-sol high \(step qa: first entry\)$" dispatch "$RP" --task k --phase qa --sha "$RS" --runner print
expect "per-task QA of the recorded codex implementation avoids codex" 0 "^model: d qa -> claude claude-sonnet-5-5 high \(step qa: codex gpt-6.1-sol high: avoided \(implementer family\)\)$" dispatch "$RP" --task d --phase qa --sha "$RS" --runner print
RPG_FACTORY_AGENTS=claude expect "no record: review avoids the planned implementer (codex), not availability" 0 "^model: q review -> claude claude-opus-5-5 high \(step review: first entry\)$" dispatch "$RP" --task q --phase review --sha "$RS" --runner print
RPG_FACTORY_AGENTS=claude refute "no record: a claude review of the planned codex implementation is no SAME_MODEL" "^model: q review -> .*SAME_MODEL" dispatch "$RP" --task q --phase review --sha "$RS" --runner print
RPG_FACTORY_AGENTS=claude expect "claude-only QA of the recorded claude implementation is SAME_MODEL" 0 "^model: k qa -> claude claude-sonnet-5-5 high \(step qa: SAME_MODEL \(fallback: codex unavailable\); codex gpt-6.1-sol high: codex unavailable\)$" dispatch "$RP" --task k --phase qa --sha "$RS" --runner print
# verdict stamps a fallback only from this candidate's review dispatch and only for its reviewer
RPG_FACTORY_AGENTS=claude python3 -B "$P" verdict "$RP" --task k --phase review --sha "$RS" --by claude --state PASS >/dev/null
expect "claude-only verdict with no fallback review dispatch: the plan routing makes it an accepted fallback note" 1 "NOTE    k: SAME_MODEL \(fallback: codex unavailable\); note: codex unavailable per plan routing" gate "$RP" --no-run-checks
refute "claude-only verdict with no fallback review dispatch: no cross-model blocker for k" "BLOCKER k: reviewed by claude" gate "$RP" --no-run-checks
RPG_FACTORY_AGENTS=claude expect "claude-only review dispatch of the claude implementation is a SAME_MODEL fallback" 0 "^model: k review -> claude claude-opus-5-5 high \(step review: SAME_MODEL \(fallback: codex unavailable\)\)$" dispatch "$RP" --task k --phase review --sha "$RS" --runner orca
if jq -e '.agent == "claude" and .implementer == "claude" and .fallback == "codex"' "$RVD/k__reviewer__${RS:0:12}.model.json" >/dev/null
then pass=$((pass + 1)); echo "PASS  the SAME_MODEL review dispatch records the unavailable family as the reviewer's fallback"
else fail=$((fail + 1)); echo "FAIL  the SAME_MODEL review dispatch records the unavailable family as the reviewer's fallback"; cat "$RVD/k__reviewer__${RS:0:12}.model.json"; fi
python3 -B "$P" verdict "$RP" --task k --phase review --sha "$RS" --by codex --state FAIL >/dev/null
if ! grep -q '"fallback": "' "$RVD/k__review.json"; then pass=$((pass + 1)); echo "PASS  a verdict by another model than the dispatched fallback reviewer stamps no fallback"
else fail=$((fail + 1)); echo "FAIL  a verdict by another model than the dispatched fallback reviewer stamps no fallback"; fi
expect "the dispatched fallback reviewer's verdict is stamped (both models back)" 0 "recorded review PASS for k" verdict "$RP" --task k --phase review --sha "$RS" --by claude --state PASS
expect "gate accepts the dispatched fallback" 1 "NOTE    k: SAME_MODEL \(fallback: codex unavailable\)" gate "$RP" --no-run-checks
gi "$R" commit -q --allow-empty -m "chore: next"; RS2=$(git -C "$R" rev-parse HEAD)
# a first review of a task (q) with no review dispatch record at its SHA and codex available stamps no fallback and still
# blocks; --implementer names the claude implementation a claude-only session made
python3 -B "$P" verdict "$RP" --task q --phase review --sha "$RS2" --by claude --state PASS --implementer claude >/dev/null
QK="$RVD/q__review__${RS2:0:12}__claude.json"
if [ -f "$QK" ] && ! grep -q '"fallback' "$QK"; then pass=$((pass + 1)); echo "PASS  a first review without a dispatch record and with codex available stamps no fallback"
else fail=$((fail + 1)); echo "FAIL  a first review without a dispatch record and with codex available stamps no fallback"; fi
expect "a first review without a dispatch record and with codex available still blocks" 1 "BLOCKER q: reviewed by claude, cross-model review needs codex" gate "$RP" --no-run-checks
# the same review while codex is down for the plan: recorded from the plan routing, the explicit --note kept and extended
RPG_FACTORY_AGENTS=claude expect "claude-only first review of q without a dispatch record is recorded" 0 "recorded review PASS for q" verdict "$RP" --task q --phase review --sha "$RS2" --by claude --state PASS --implementer claude --note 'lead review'
refute "claude-only first review of q: no cross-model blocker" "BLOCKER q: reviewed by claude" gate "$RP" --no-run-checks
expect "claude-only first review of q: the gate note shows the fallback, the explicit note and the routing reason" 1 "NOTE    q: SAME_MODEL \(fallback: codex unavailable\); note: lead review; codex unavailable per plan routing" gate "$RP" --no-run-checks
if jq -e '.fallback == "codex unavailable" and .fallback_source == "plan routing" and (.note | startswith("lead review; "))' "$QK" >/dev/null; then pass=$((pass + 1)); echo "PASS  the plan-routing fallback keeps the explicit --note and records its source"
else fail=$((fail + 1)); echo "FAIL  the plan-routing fallback keeps the explicit --note and records its source"; cat "$QK"; fi
# codex marked down for the plan (agents --down) works the same while the environment still lists it
python3 -B "$P" agents "$RP" --down codex --reason "401 revoked" >/dev/null
expect "codex marked down: a claude review of q is recorded from the plan routing" 0 "factory-pipeline: review of q by claude recorded as a fallback: codex unavailable per plan routing \(MODEL_UNAVAILABLE: 401 revoked\)" verdict "$RP" --task q --phase review --sha "$RS2" --by claude --state PASS --implementer claude
refute "codex marked down: no cross-model blocker for q" "BLOCKER q: reviewed by claude" gate "$RP" --no-run-checks
python3 -B "$P" agents "$RP" --up codex >/dev/null
# a delta review: a later SHA of an already reviewed task keeps the fallback its earlier review's dispatch recorded
RPG_FACTORY_AGENTS=claude expect "claude-only review dispatch of k at the next candidate is a SAME_MODEL fallback" 0 "^model: k review -> claude claude-opus-5-5 high \(step review: SAME_MODEL \(fallback: codex unavailable\)\)$" dispatch "$RP" --task k --phase review --sha "$RS2" --runner orca
RPG_FACTORY_AGENTS=claude python3 -B "$P" verdict "$RP" --task k --phase review --sha "$RS2" --by claude --state PASS >/dev/null
KK="$RVD/k__review__${RS2:0:12}__claude.json"
if [ -f "$KK" ] && grep -q '"fallback": "' "$KK"; then pass=$((pass + 1)); echo "PASS  the dispatched fallback review of k at the next candidate is stamped"
else fail=$((fail + 1)); echo "FAIL  the dispatched fallback review of k at the next candidate is stamped"; fi
gi "$R" commit -q --allow-empty -m "chore: delta"; RS5=$(git -C "$R" rev-parse HEAD)
if [ ! -e "$RVD/k__reviewer__${RS5:0:12}.model.json" ]; then pass=$((pass + 1)); echo "PASS  no review dispatch exists at the delta SHA"
else fail=$((fail + 1)); echo "FAIL  no review dispatch exists at the delta SHA"; fi
RPG_FACTORY_AGENTS=claude expect "a delta review of k by the implementer's model is recorded without a dispatch at its SHA" 0 "recorded review PASS for k" verdict "$RP" --task k --phase review --sha "$RS5" --by claude --state PASS
KD="$RVD/k__review__${RS5:0:12}__claude.json"
if [ -f "$KD" ] && jq -e '(.fallback == "codex" or .fallback == "codex unavailable") and (.fallback_from | length > 0)' "$KD" >/dev/null; then pass=$((pass + 1)); echo "PASS  a delta review keeps the earlier dispatch-recorded fallback (fallback and fallback_from)"
else fail=$((fail + 1)); echo "FAIL  a delta review keeps the earlier dispatch-recorded fallback (fallback and fallback_from)"; fi
expect "gate accepts the delta review as a SAME_MODEL note" 1 "NOTE    k: SAME_MODEL \(fallback: codex unavailable\)" gate "$RP" --no-run-checks
refute "a delta review with a recorded fallback is not a cross-model blocker" "BLOCKER k: reviewed by claude" gate "$RP" --no-run-checks
# a review dispatch at the SHA that was not a fallback (codex available again) decides alone: a claude verdict after it is
# not a delta review and never inherits the earlier fallback
gi "$R" commit -q --allow-empty -m "chore: delta dispatched"; RS6=$(git -C "$R" rev-parse HEAD)
expect "both models available: the review dispatch of k at the next candidate goes to codex without a fallback" 0 "^model: k review -> codex gpt-6.1-sol xhigh \(step review: claude claude-opus-5-5 high: avoided \(implementer family\)\)$" dispatch "$RP" --task k --phase review --sha "$RS6" --runner orca
expect "a claude verdict at a SHA whose review dispatch went to codex is recorded" 0 "recorded review PASS for k" verdict "$RP" --task k --phase review --sha "$RS6" --by claude --state PASS
KX="$RVD/k__review__${RS6:0:12}__claude.json"
if [ -f "$KX" ] && ! grep -q '"fallback": "' "$KX"; then pass=$((pass + 1)); echo "PASS  a claude verdict after a non-fallback codex review dispatch does not inherit the earlier fallback"
else fail=$((fail + 1)); echo "FAIL  a claude verdict after a non-fallback codex review dispatch does not inherit the earlier fallback"; fi
expect "that claude verdict stays a cross-model blocker" 1 "BLOCKER k: reviewed by claude, cross-model review needs codex" gate "$RP" --no-run-checks
# negative: an earlier fallback review whose SHA is not an ancestor of the new SHA (a commit on a side line) is not inherited
RPG_FACTORY_AGENTS=claude expect "claude-only: the code task q is implemented by claude (fallback)" 0 "^model: q implement -> claude " dispatch "$RP" --task q --phase implement --runner orca
SS=$(gi "$R" commit-tree "$RS^{tree}" -p "$RS" -m "side line")
RPG_FACTORY_AGENTS=claude expect "claude-only review dispatch of q on a side-line commit is a SAME_MODEL fallback" 0 "^model: q review -> claude claude-opus-5-5 high \(step review: SAME_MODEL \(fallback: codex unavailable\)\)$" dispatch "$RP" --task q --phase review --sha "$SS" --runner orca
RPG_FACTORY_AGENTS=claude python3 -B "$P" verdict "$RP" --task q --phase review --sha "$SS" --by claude --state PASS >/dev/null
QS="$RVD/q__review__${SS:0:12}__claude.json"
if [ -f "$QS" ] && grep -q '"fallback": "' "$QS"; then pass=$((pass + 1)); echo "PASS  the side-line fallback review of q is stamped"
else fail=$((fail + 1)); echo "FAIL  the side-line fallback review of q is stamped"; fi
python3 -B "$P" verdict "$RP" --task q --phase review --sha "$RS5" --by claude --state PASS >/dev/null
QN="$RVD/q__review__${RS5:0:12}__claude.json"
if [ -f "$QN" ] && ! grep -q '"fallback' "$QN"; then pass=$((pass + 1)); echo "PASS  an earlier fallback review that is not an ancestor of the new SHA is not inherited"
else fail=$((fail + 1)); echo "FAIL  an earlier fallback review that is not an ancestor of the new SHA is not inherited"; fi
expect "a review without an ancestral fallback review still blocks" 1 "BLOCKER q: reviewed by claude, cross-model review needs codex" gate "$RP" --no-run-checks
# a subtask fallback is never laundered by the task review: subtask s by claude (codex down), codex back, task review by
# claude paired against the lead's explicitly declared codex implementation
RSP=$(plan recsub '{"schema":"rpg-factory.pipeline-plan/1","id":"recsub","title":"Recorded subtasks","topic":"feat/core/rec","repos":{"rec":{"path":"rec","base":"develop"}},"tasks":[
 {"id":"k","repo":"rec","kind":"code","objective":"o","paths":["code/","docs/"],"acceptance":["a"]}]}')
RSS="$TMP/sub-recsub.json"
printf '%s\n' '{"schema":"rpg-factory.pipeline-subplan/1","plan":"recsub.json","task":"k","subtasks":[
 {"id":"s","objective":"o","kind":"code","paths":["code/"]},{"id":"s2","objective":"o","kind":"code","paths":["docs/a.md"]},
 {"id":"s3","objective":"o","kind":"docs","paths":["docs/b/"]}]}' > "$RSS"
RSVD="$RPG_FACTORY_STATE_DIR/pipeline/recsub"
rs() { python3 -B "$P" "$@" --runner orca >/dev/null 2>&1 || echo "dispatch failed: $*"; }
rv() { python3 -B "$P" verdict "$RSP" "$@" >/dev/null || echo "verdict failed: $*"; }
RPG_FACTORY_AGENTS=claude rs dispatch "$RSP" --task k --phase implement --subplan "$RSS" --subtask s
RPG_FACTORY_AGENTS=claude rs dispatch "$RSP" --task k --phase implement --subplan "$RSS" --subtask s2
rs dispatch "$RSP" --task k --phase review --sha "$RS2"
rv --task k --phase review --sha "$RS2" --by claude --state PASS
expect "unanimous claude subtasks require codex task review by default" 1 "reviewed by claude, cross-model review needs codex" gate "$RSP" --no-run-checks
expect "explicit subtask implementer cannot contradict dispatch" 2 "--implementer codex conflicts with recorded implementer claude for k subtask s" verdict "$RSP" --task k --subtask s --phase review --sha "$RS2" --by claude --state PASS --implementer codex
expect "explicit subtask implementer matching dispatch is accepted" 0 "recorded review PASS for k subtask s" verdict "$RSP" --task k --subtask s --phase review --sha "$RS2" --by claude --state PASS --implementer claude
# a task review pairs against the unanimous subtask implementers when the task has no implementer record of its own, so an
# explicit --implementer that contradicts them is refused too (not only one that contradicts a task-level record)
expect "explicit task implementer contradicting the unanimous subtask implementers is refused" 2 "--implementer codex conflicts with the recorded subtask implementer claude for k" verdict "$RSP" --task k --phase review --sha "$RS2" --by claude --state PASS --implementer codex
expect "explicit task implementer matching the unanimous subtask implementers is accepted" 0 "recorded review PASS for k" verdict "$RSP" --task k --phase review --sha "$RS2" --by codex --state PASS --implementer claude
# the lead's own task-level implement dispatch (codex, planned for a code task): the record the explicit declarations below match
rs dispatch "$RSP" --task k --phase implement
expect "explicit task implementer matching the task-level dispatch is accepted" 0 "recorded review PASS for k" verdict "$RSP" --task k --phase review --sha "$RS2" --by claude --state PASS --implementer codex
expect "explicit task implementer contradicting the task-level dispatch is still refused" 2 "--implementer claude conflicts with recorded implementer codex for k" verdict "$RSP" --task k --phase review --sha "$RS2" --by codex --state PASS --implementer claude
expect "explicit implementer preserves its paired reviewer record" 0 "kept the claude review of k" verdict "$RSP" --task k --phase review --sha "$RS2" --by codex --state FAIL --implementer codex
if jq -e '.by == "claude" and .state == "PASS" and .implementer == "codex"' "$RSVD/k__review.json" >/dev/null; then pass=$((pass + 1)); echo "PASS  explicit implementer keeps paired PASS intact"
else fail=$((fail + 1)); echo "FAIL  explicit implementer keeps paired PASS intact"; fi
rv --task k --phase review --sha "$RS2" --by claude --state PASS --implementer codex
rv --task integration:rec --phase qa --sha "$RS2" --by codex --state PASS
expect "code subtask by the verifier is accepted with a note" 0 "NOTE    k: subtask s SAME_MODEL \(single verify\)" gate "$RSP" --no-run-checks
rv --task k --phase review --sha "$RS2" --by codex --state PASS --subtask s
refute "a subtask review by its implementer's pair covers that subtask" "BLOCKER k: subtask s recorded" gate "$RSP" --no-run-checks
RPG_FACTORY_AGENTS=claude rs dispatch "$RSP" --task k --phase review --sha "$RS2" --subplan "$RSS" --subtask s2
rv --task k --phase review --sha "$RS2" --by claude --state PASS --subtask s2
expect "a dispatch-recorded SAME_MODEL fallback subtask review passes the gate" 0 "^Gate: READY_FOR_PR" gate "$RSP" --no-run-checks
refute "prose subtask by the verifier is silent" "subtask s2 SAME_MODEL" gate "$RSP" --no-run-checks
# An ancestral PASS covers only unchanged reviewed paths; old records conservatively cover the whole task.
rv --task k --phase review --sha "$RS2" --by codex --state PASS --subtask s --subplan "$RSS"
rv --task k --phase review --sha "$RS2" --by codex --state PASS --subtask s2 --subplan "$RSS"
echo c > "$R/code/a.cs"; gi "$R" commit -qam "fix: later subtask edit"; RS3=$(git -C "$R" rev-parse HEAD)
rv --task k --phase review --sha "$RS3" --by claude --state PASS --implementer codex
rv --task integration:rec --phase qa --sha "$RS3" --by codex --state PASS
expect "single verify covers the later subtask edit" 0 "^Gate: READY_FOR_PR" gate "$RSP" --no-run-checks
rv --task k --phase review --sha "$RS3" --by codex --state PASS --subtask s --subplan "$RSS"
expect "a fresh paired subtask review covers the later edit" 0 "^Gate: READY_FOR_PR" gate "$RSP" --no-run-checks
echo c > "$R/docs/a.md"; gi "$R" commit -qam "docs: outside code subtask"; RS4=$(git -C "$R" rev-parse HEAD)
rv --task k --phase review --sha "$RS4" --by claude --state PASS --implementer codex
rv --task integration:rec --phase qa --sha "$RS4" --by codex --state PASS
rv --task k --phase review --sha "$RS4" --by codex --state PASS --subtask s2 --subplan "$RSS"
expect "an edit outside subtask paths keeps its ancestral review valid" 0 "^Gate: READY_FOR_PR" gate "$RSP" --no-run-checks
# Restore the fixture candidate used by subsequent verdict routing checks.
RS2=$RS4
# verdict --subtask pairs against the subtask's routing: --subplan (docs subtask s3: claude), else its review dispatch
rv --task k --phase review --sha "$RS2" --by codex --state PASS --subtask s3 --subplan "$RSS"
if jq -e '.implementer == "claude"' "$RSVD/k@s3__review.json" >/dev/null; then pass=$((pass + 1)); echo "PASS  verdict --subtask --subplan routes the implementer over the subtask's kind"
else fail=$((fail + 1)); echo "FAIL  verdict --subtask --subplan routes the implementer over the subtask's kind"; fi
rs dispatch "$RSP" --task k --phase review --sha "$RS" --subplan "$RSS" --subtask s3
rv --task k --phase review --sha "$RS" --by codex --state PASS --subtask s3
if jq -e '.implementer == "claude"' "$RSVD/k@s3__review__${RS:0:12}__codex.json" >/dev/null; then pass=$((pass + 1)); echo "PASS  verdict --subtask takes the implementer its review dispatch routed"
else fail=$((fail + 1)); echo "FAIL  verdict --subtask takes the implementer its review dispatch routed"; fi
expect "verdict --fallback refuses an unknown agent" 2 "--fallback must be one of claude, codex" verdict "$RSP" --task k --phase review --sha "$RS2" --by claude --state PASS --fallback gemini
expect "verdict --fallback goes with review only" 2 "--fallback .* goes with --phase review" verdict "$RSP" --task k --phase qa --sha "$RS2" --by claude --state PASS --fallback codex
expect "retrospective fallback requires a note" 2 "requires --note" verdict "$RSP" --task k --subtask s --phase review --sha "$RS2" --by claude --state PASS --fallback 'codex unavailable'
RPG_FACTORY_AGENTS=claude expect "legacy manual fallback also requires a note" 2 "requires --note" verdict "$RSP" --task k --subtask s --phase review --sha "$RS2" --by claude --state PASS --fallback codex
expect "retrospective fallback rejects a blank note" 2 "requires --note" verdict "$RSP" --task k --subtask s --phase review --sha "$RS2" --by claude --state PASS --fallback 'codex unavailable' --note ' '
expect "retrospective fallback requires same-model review" 2 "requires a SAME_MODEL review" verdict "$RSP" --task k --subtask s --phase review --sha "$RS2" --by codex --state PASS --fallback 'codex unavailable' --note '401 outage'
expect "retrospective fallback validates unavailable model" 2 "--fallback must be one of" verdict "$RSP" --task k --subtask s --phase review --sha "$RS2" --by claude --state PASS --fallback 'codex offline' --note '401 outage'
expect "retrospective fallback rejects an empty reason" 2 "--fallback must be one of" verdict "$RSP" --task k --subtask s --phase review --sha "$RS2" --by claude --state PASS --fallback '' --note '401 outage'
expect "retrospective fallback must name the paired model" 2 "requires a SAME_MODEL review" verdict "$RSP" --task k --subtask s --phase review --sha "$RS2" --by claude --state PASS --fallback 'claude unavailable' --note '401 outage'
# Exercise acceptance when the fallback is needed, without an archived current paired PASS covering the same slice.
rm -f "$RSVD/k@s__review__"*"__codex.json"
jq '.subtasks[0] += {implementer: "claude", reviewer: "codex"}' "$RSS" > "$TMP/sub-own-reviewer.json"
expect "retrospective subtask fallback accepts a subplan with its own reviewer" 0 "recorded review PASS" verdict "$RSP" --task k --subtask s --phase review --sha "$RS2" --by claude --state PASS --fallback 'codex unavailable' --note '401 outage' --subplan "$TMP/sub-own-reviewer.json"
expect "verdict rejects undocumented reviewer alias" 2 "unrecognized arguments: --reviewer" verdict "$RSP" --task k --phase review --sha "$RS2" --by claude --reviewer claude --state PASS
expect "gate displays single verify note for code" 0 "NOTE    k: subtask s SAME_MODEL \(single verify\)" gate "$RSP" --no-run-checks
if jq -e '.fallback == "codex unavailable" and .note == "401 outage"' "$RSVD/k@s__review.json" >/dev/null; then pass=$((pass + 1)); echo "PASS  retrospective fallback stores reason and note"
else fail=$((fail + 1)); echo "FAIL  retrospective fallback stores reason and note"; fi
expect "retrospective task fallback requires --subtask" 2 "requires --subtask" verdict "$RSP" --task k --phase review --sha "$RS2" --by claude --state PASS --implementer claude --fallback 'codex unavailable' --note 'past outage'
rv --task k --phase review --sha "$RS2" --by claude --state PASS --implementer codex
rv --task k --subtask s --phase review --sha "$RS2" --by codex --state PASS --subplan "$RSS"
NOID=$(plan noid '{"schema":"rpg-factory.pipeline-plan/1","id":"noid","title":"t","topic":"feat/core/noid","repos":{"rec":{"path":"rec","base":"develop"}},"tasks":[{"repo":"rec","objective":"o","paths":["x/"],"acceptance":["a"]}]}')
expect "status of a task without id: INVALID" 1 "INVALID" status "$NOID"
refute "status of a task without id: no traceback" "Traceback" status "$NOID"
jq 'del(.pipeline.qa_prefer)' "$ROOT/registry.json" > "$TMP/reg-noqa.json"
out=$("$ROOT/scripts/check-registry.sh" --structure-only --registry "$TMP/reg-noqa.json" 2>&1)
if ! grep -qE "jq: error|qa_prefer" <<<"$out"; then pass=$((pass + 1)); echo "PASS  check-registry without pipeline.qa_prefer: no jq error"
else fail=$((fail + 1)); echo "FAIL  check-registry without pipeline.qa_prefer: no jq error"; echo "$out" | head -5; fi
# check_reg <name> <jq mutation> <problem regex>: check-registry.sh fails on the mutated registry and names the problem
check_reg() {
  local out rc; jq "$2" "$ROOT/registry.json" > "$TMP/reg-bad.json"
  out=$("$ROOT/scripts/check-registry.sh" --structure-only --registry "$TMP/reg-bad.json" 2>&1); rc=$?
  if [ "$rc" != 0 ] && grep -qE -- "$3" <<<"$out"; then pass=$((pass + 1)); echo "PASS  $1"
  else fail=$((fail + 1)); echo "FAIL  $1 (rc=$rc)"; echo "$out" | head -5; fi
}
check_reg "check-registry: unknown agent in agent_routing fails" '.pipeline.agent_routing.code = "gpt"' "pipeline.agent_routing: invalid kind or agent code"
check_reg "check-registry: unknown kind in agent_routing fails" '.pipeline.agent_routing.bogus = "claude"' "pipeline.agent_routing: invalid kind or agent bogus"
check_reg "check-registry: unknown agent in qa_prefer fails" '.pipeline.qa_prefer = "gpt"' "pipeline.qa_prefer: unknown agent"
check_reg "check-registry: unknown agent in available_agents fails" '.pipeline.available_agents = ["gpt"]' "pipeline.available_agents: unknown agent gpt"

case_end recorded-implementer
fi

if has_case cleanup-merged; then
case_start
echo "-- cleanup after merge to main"
M="$TMP/merged-repo"; O="$TMP/merged-origin.git"; MW="$TMP/merged-topic"
git init -q --bare "$O"
git init -q -b main "$M"
echo base > "$M/base"; gi "$M" add base; gi "$M" commit -qm base
git -C "$M" remote add origin "$O"; git -C "$M" push -qu origin main
git -C "$M" worktree add -q -b feat/merged "$MW" main
echo merged > "$MW/change"; gi "$MW" add change; gi "$MW" commit -qm change
git -C "$M" branch feat/merged-task feat/merged
git -C "$M" branch feat/merged-task-other main
git -C "$M" worktree add -q "$TMP/other-wt" feat/merged-task-other
echo other > "$TMP/other-wt/other"; gi "$TMP/other-wt" add other; gi "$TMP/other-wt" commit -qm other
git -C "$M" worktree remove "$TMP/other-wt"
git -C "$M" push -q origin feat/merged feat/merged-task feat/merged-task-other
MP=$(plan merged "{\"schema\":\"rpg-factory.pipeline-plan/1\",\"id\":\"merged\",\"title\":\"t\",\"topic\":\"feat/merged\",\"repos\":{\"srv\":{\"path\":\"$M\",\"base\":\"main\"}},\"tasks\":[{\"id\":\"task\",\"repo\":\"srv\",\"objective\":\"o\",\"paths\":[\"change\"],\"acceptance\":[\"a\"]}]}")
refute "unmerged integration worktree stays" "worktree remove .*merged-topic" cleanup "$MP"
git -C "$M" merge -q --ff-only feat/merged; git -C "$M" push -q origin main
refute "without after-merge the integration worktree stays" "worktree remove .*merged-topic" cleanup "$MP"
refute "without after-merge remote branches stay" "push origin --delete" cleanup "$MP"
expect "merged integration worktree is removable" 1 "worktree remove .*merged-topic" cleanup "$MP" --after-merge
expect "merged integration branch is removable" 1 "branch -d feat/merged$" cleanup "$MP" --after-merge
expect "merged task branch is removable" 1 "branch -d feat/merged-task$" cleanup "$MP" --after-merge
expect "merged remote branch is removable" 1 "push origin --delete feat/merged-task$" cleanup "$MP" --after-merge
expect "merged remote integration branch is removable" 1 "push origin --delete feat/merged$" cleanup "$MP" --after-merge
expect "unmerged remote branch is kept" 1 "remote branch feat/merged-task-other is not in origin/main" cleanup "$MP" --after-merge
refute "unmerged remote branch is never deleted" "push origin --delete feat/merged-task-other$" cleanup "$MP" --after-merge
refute "primary checkout is never removed" "worktree remove .*merged-repo$" cleanup "$MP" --after-merge
MWP=$(plan merged-wt "{\"schema\":\"rpg-factory.pipeline-plan/1\",\"id\":\"merged-wt\",\"title\":\"t\",\"topic\":\"feat/merged\",\"repos\":{\"srv\":{\"path\":\"$MW\",\"base\":\"main\"}},\"tasks\":[{\"id\":\"task\",\"repo\":\"srv\",\"objective\":\"o\",\"paths\":[\"change\"],\"acceptance\":[\"a\"]}]}")
expect "integration checkout removal runs from primary checkout" 1 "git -C .*merged-repo worktree remove .*merged-topic" cleanup "$MWP" --after-merge
echo dirty > "$MW/wip"
expect "dirty integration worktree is kept" 1 "KEPT  srv: worktree .*merged-topic has uncommitted changes" cleanup "$MP" --after-merge
refute "dirty integration worktree is not removed" "worktree remove .*merged-topic" cleanup "$MP" --after-merge
rm "$MW/wip"
git -C "$M" worktree remove "$MW"
git -C "$M" branch -d feat/merged-task feat/merged >/dev/null
git -C "$M" push -q origin --delete feat/merged
expect "merged remote task remains removable without topic refs" 1 "push origin --delete feat/merged-task$" cleanup "$MP" --after-merge
MISSING=$(plan missing "{\"schema\":\"rpg-factory.pipeline-plan/1\",\"id\":\"missing\",\"title\":\"t\",\"topic\":\"feat/merged\",\"repos\":{\"srv\":{\"path\":\"$MW\",\"base\":\"main\"}},\"tasks\":[{\"id\":\"task\",\"repo\":\"srv\",\"objective\":\"o\",\"paths\":[\"change\"],\"acceptance\":[\"a\"]}]}")
expect "missing integration checkout is LEFTOVER and names the main checkout remedy" 1 "KEPT  srv: repo path .*merged-topic is missing - point repos.srv.path at the main checkout" cleanup "$MISSING" --after-merge
git -C "$M" push -q origin --delete feat/merged-task feat/merged-task-other
git -C "$M" branch -D feat/merged-task-other >/dev/null
expect "cleanup is clean after removal" 0 "^Cleanup: CLEAN" cleanup "$MP" --after-merge
expect "clean cleanup names the next plan" 0 "^Next: start the next plan from main$" cleanup "$MP" --after-merge

# --after-merge compares with origin/<base> after a fetch, not the local base or a stale remote-tracking ref
CMSR="$TMP/stale-repo"; CMSO="$TMP/stale-origin.git"; CMSC="$TMP/stale-clone"
git init -q --bare "$CMSO"
git init -q -b main "$CMSR"
echo base > "$CMSR/base"; gi "$CMSR" add base; gi "$CMSR" commit -qm base
git -C "$CMSR" remote add origin "$CMSO"; git -C "$CMSR" push -qu origin main
git -C "$CMSR" switch -q -c feat/stale; echo s > "$CMSR/change"; gi "$CMSR" add change; gi "$CMSR" commit -qm change
git -C "$CMSR" branch feat/stale-task feat/stale
git -C "$CMSR" push -q origin feat/stale feat/stale-task
git -C "$CMSR" switch -q main
git clone -q -b main "$CMSO" "$CMSC"
git -C "$CMSC" merge -q --ff-only origin/feat/stale; git -C "$CMSC" push -q origin HEAD:main
CMSP=$(plan stale "{\"schema\":\"rpg-factory.pipeline-plan/1\",\"id\":\"stale\",\"title\":\"t\",\"topic\":\"feat/stale\",\"repos\":{\"srv\":{\"path\":\"$CMSR\",\"base\":\"main\"}},\"tasks\":[{\"id\":\"task\",\"repo\":\"srv\",\"objective\":\"o\",\"paths\":[\"change\"],\"acceptance\":[\"a\"]}]}")
expect "after-merge: origin/main advanced by another clone (stale local refs): the merged task branch is removable" 1 "branch -d feat/stale-task$" cleanup "$CMSP" --after-merge
expect "after-merge: the merged topic branch is removable after the fetch" 1 "branch -d feat/stale$" cleanup "$CMSP" --after-merge
expect "after-merge: the merged remote task branch is removable after the fetch" 1 "push origin --delete feat/stale-task$" cleanup "$CMSP" --after-merge
refute "after-merge: a merged branch is not reported as not in origin/main" "is not in origin/main" cleanup "$CMSP" --after-merge
# an unreachable origin is a kept note, never a crash; the last fetched origin/main is used
git -C "$CMSR" remote set-url origin "$TMP/stale-no-such-origin.git"
expect "after-merge: an unreachable origin is a kept note" 1 "KEPT  srv: git fetch origin main failed: compared with the last fetched origin/main" cleanup "$CMSP" --after-merge
refute "after-merge: an unreachable origin does not crash" "Traceback" cleanup "$CMSP" --after-merge
expect "after-merge: an unreachable origin still compares with the last fetched ref" 1 "branch -d feat/stale-task$" cleanup "$CMSP" --after-merge

# a repo whose base is develop is compared with origin/develop, never main
CMDR="$TMP/dev-repo"; CMDO="$TMP/dev-origin.git"
git init -q --bare "$CMDO"
git init -q -b develop "$CMDR"
echo base > "$CMDR/base"; gi "$CMDR" add base; gi "$CMDR" commit -qm base
git -C "$CMDR" branch main
git -C "$CMDR" remote add origin "$CMDO"; git -C "$CMDR" push -q origin develop main
git -C "$CMDR" switch -q -c feat/dev; echo d > "$CMDR/change"; gi "$CMDR" add change; gi "$CMDR" commit -qm change
git -C "$CMDR" branch feat/dev-task feat/dev
git -C "$CMDR" branch feat/dev-task-other develop
git -C "$CMDR" worktree add -q "$TMP/dev-other-wt" feat/dev-task-other
echo other > "$TMP/dev-other-wt/other"; gi "$TMP/dev-other-wt" add other; gi "$TMP/dev-other-wt" commit -qm other
git -C "$CMDR" worktree remove "$TMP/dev-other-wt"
git -C "$CMDR" push -q origin feat/dev feat/dev-task feat/dev-task-other
git -C "$CMDR" switch -q develop
git -C "$CMDR" merge -q --ff-only feat/dev; git -C "$CMDR" push -q origin develop
CMDP=$(plan devbase "{\"schema\":\"rpg-factory.pipeline-plan/1\",\"id\":\"devbase\",\"title\":\"t\",\"topic\":\"feat/dev\",\"repos\":{\"srv\":{\"path\":\"$CMDR\",\"base\":\"develop\"}},\"tasks\":[{\"id\":\"task\",\"repo\":\"srv\",\"objective\":\"o\",\"paths\":[\"change\"],\"acceptance\":[\"a\"]}]}")
expect "after-merge: a develop-based repo compares with origin/develop (task branch removable)" 1 "branch -d feat/dev-task$" cleanup "$CMDP" --after-merge
expect "after-merge: a develop-based repo deletes the merged remote branch" 1 "push origin --delete feat/dev-task$" cleanup "$CMDP" --after-merge
expect "after-merge: an unmerged remote branch is kept and names origin/develop" 1 "remote branch feat/dev-task-other is not in origin/develop - not deleted" cleanup "$CMDP" --after-merge
# no origin/<base> ref at all: the local base is the fallback, with a kept note
git -C "$CMDR" remote remove origin
expect "after-merge: without origin/develop the local develop is the fallback, with a note" 1 "KEPT  srv: origin/develop does not exist: compared with the local develop" cleanup "$CMDP" --after-merge
expect "after-merge: the local fallback still lists the merged branch" 1 "branch -d feat/dev-task$" cleanup "$CMDP" --after-merge

case_end cleanup-merged
fi

if has_case model-routing; then
case_start
echo "-- model routing"
for case in $ROUTING_CASES; do bg_report "routing $case" "routing-$case"; done

case_end model-routing
fi

if has_case multiwave; then
case_start
echo "-- multi-wave currency and verdict provenance"
for case in $MULTIWAVE_CASES; do bg_report "multiwave $case" "multiwave-$case"; done

case_end multiwave
fi

if has_case approval-commits; then
case_start
echo "-- signed approve-record commits are gate steps"
if ! command -v ssh-keygen >/dev/null 2>&1; then
  echo "SKIP  approval-commits: ssh-keygen is missing"
else
  AK="$TMP/approval-key"
  ssh-keygen -q -t ed25519 -N '' -f "$AK"
  for shape in signed unsigned field rev; do
    AR="$TMP/approval-$shape"; git init -q -b main "$AR"
    echo base > "$AR/base"; gi "$AR" add base; gi "$AR" commit -qm base
    gi "$AR" checkout -qb feat/approval
    # Nested authoring roots must bind records to the matching prefix and run id.
    python3 -B - "$AR" <<'PY'
import json, pathlib, sys
p = pathlib.Path(sys.argv[1]) / 'authoring/assetgen/runs/texture-001/run.md'
p.parent.mkdir(parents=True)
front = {'kind': 'gen-run', 'id': 'AGEN-texture-001', 'status': 'reviewed', 'spec': {'prompt': 'keep'}}
p.write_bytes(('---json\n' + json.dumps(front, indent=2) + '\n---\n- Status: reviewed\n').encode())
PY
    gi "$AR" add authoring; gi "$AR" commit -qm 'feat: texture'
    AP=$(plan "approval-$shape" "{\"schema\":\"rpg-factory.pipeline-plan/1\",\"id\":\"approval-$shape\",\"title\":\"Approval\",\"topic\":\"feat/approval\",\"repos\":{\"r\":{\"path\":\"$AR\",\"base\":\"main\"}},\"tasks\":[{\"id\":\"t\",\"repo\":\"r\",\"objective\":\"texture\",\"paths\":[\"authoring/assetgen/\"],\"acceptance\":[\"reviewed\"]}]}")
    AS=$(git -C "$AR" rev-parse HEAD)
    python3 -B "$P" verdict "$AP" --task t --phase review --sha "$AS" --by codex --state PASS >/dev/null
    python3 -B "$P" verdict "$AP" --task integration:r --phase qa --sha "$AS" --by codex --state PASS >/dev/null
    python3 -B - "$ROOT" "$AR" "$shape" <<'PY'
import json, pathlib, sys
sys.path.insert(0, sys.argv[1] + '/scripts/assetgen')
import approval
root = pathlib.Path(sys.argv[2])
run = root / 'authoring/assetgen/runs/texture-001'
if sys.argv[3] == 'field':
    p = run / 'run.md'
    p.write_bytes(p.read_bytes().replace(b'"keep"', b'"changed"'))
result = approval.approve_record(str(run), 'Fixture Person', today='2026-01-01')
if sys.argv[3] == 'rev':
    p = pathlib.Path(result['approval'])
    record = json.loads(p.read_text())
    record['rev'] = '0' * 40
    p.write_text(json.dumps(record) + '\n')
PY
    gi "$AR" add authoring
    if [ "$shape" = unsigned ]; then gi "$AR" -c commit.gpgsign=false commit -qm 'chore: approve'
    else gi "$AR" -c gpg.format=ssh -c user.signingkey="$AK" commit -S -qm 'chore: approve'; fi
    if [ "$shape" = signed ]; then
      refute "approval: signed status-only change keeps review current in status" "review at .*STALE" status "$AP"
      refute "approval: signed change keeps review current at gate" "t: review is STALE" gate "$AP" --no-run-checks
      refute "approval: signed record is not stray" "changes outside every task's owned paths" gate "$AP" --no-run-checks
      expect "approval: integration QA still needs the approval HEAD" 1 "BLOCKER r: QA is STALE" gate "$AP" --no-run-checks
    else
      expect "approval: $shape keeps review stale in status" 0 "review at .*STALE" status "$AP"
      expect "approval: $shape keeps review stale at gate" 1 "BLOCKER t: review is STALE" gate "$AP" --no-run-checks
      expect "approval: $shape record is stray" 1 "changes outside every task's owned paths: authoring/approvals/AGEN-texture-001/" gate "$AP" --no-run-checks
    fi
    python3 -B "$P" verdict "$AP" --task integration:r --phase qa --sha "$(git -C "$AR" rev-parse HEAD)" --by codex --state PASS >/dev/null
    if [ "$shape" = signed ]; then
      expect "approval: signed approval with fresh integration QA clears the gate" 0 "^Gate: READY_FOR_PR" gate "$AP" --no-run-checks
    fi
  done
fi
case_end approval-commits
fi

if has_case gate-merge; then
case_start
echo "-- gate after a merge of the default branch"
# A merge of the default branch into the topic after the reviews keeps them current (the owned paths' content on the
# default branch is nobody's task work), a real later change to an owned path still makes them STALE, and the run lead's
# plan file and report.md are never stray.
GM="$TMP/gm-repo"; git init -q -b main "$GM"
mkdir -p "$GM/own"; echo v1 > "$GM/AGENTS.md"; echo a > "$GM/own/a.txt"; gi "$GM" add -A; gi "$GM" commit -qm base
gi "$GM" checkout -qb feat/gm
echo t > "$GM/own/t.txt"; gi "$GM" add -A; gi "$GM" commit -qm "feat: task"
GP=$(plan gm "{\"schema\":\"rpg-factory.pipeline-plan/1\",\"id\":\"gm\",\"title\":\"Gm\",\"topic\":\"feat/gm\",\"deliver\":\"pr\",\"repos\":{\"r\":{\"path\":\"$GM\",\"base\":\"main\"}},\"tasks\":[{\"id\":\"t\",\"repo\":\"r\",\"objective\":\"o\",\"paths\":[\"own/\",\"AGENTS.md\"],\"acceptance\":[\"a\"]}]}")
gmv() { python3 -B "$P" verdict "$GP" "$@" >/dev/null || echo "verdict failed: $*"; }
# gmqa: integration QA PASS on the current HEAD
gmqa() { gmv --task integration:r --phase qa --sha "$(git -C "$GM" rev-parse HEAD)" --by codex --state PASS; }
GM0=$(git -C "$GM" rev-parse HEAD)
gmv --task t --phase review --sha "$GM0" --by codex --state PASS; gmqa
expect "gate-merge: reviewed and QA'd: READY_FOR_PR" 0 "^Gate: READY_FOR_PR" gate "$GP" --no-run-checks
# the default branch changes an owned path (AGENTS.md) and the topic merges it
git -C "$GM" worktree add -q "$TMP/gm-main" main
echo v2 > "$TMP/gm-main/AGENTS.md"; gi "$TMP/gm-main" commit -qam "docs: agents v2"
gi "$GM" merge -q --no-ff main -m "Merge main into feat/gm"; gmqa
expect "gate-merge: a merge of the default branch after the review keeps it current" 0 "^Gate: READY_FOR_PR" gate "$GP" --no-run-checks
refute "gate-merge: no STALE after the default-branch merge" "STALE" gate "$GP" --no-run-checks
# a task branch that merged the default branch, itself merged into the topic (the main-sync shape)
echo v3 > "$TMP/gm-main/AGENTS.md"; gi "$TMP/gm-main" commit -qam "docs: agents v3"
gi "$GM" checkout -q -b feat/gm-sync; gi "$GM" merge -q --no-ff main -m "Merge main into feat/gm-sync"
gi "$GM" checkout -q feat/gm; gi "$GM" merge -q --no-ff feat/gm-sync -m "Merge task sync"; gmqa
expect "gate-merge: a task branch merge that brought the default branch keeps the review current" 0 "^Gate: READY_FOR_PR" gate "$GP" --no-run-checks
refute "gate-merge: nested default-branch merge is not STALE" "STALE" gate "$GP" --no-run-checks
# content equal to the reviewed commit: changed and changed back after the review
echo x >> "$GM/own/t.txt"; gi "$GM" commit -qam "fix: tweak"; git -C "$GM" checkout -q "$GM0" -- own/t.txt; gi "$GM" commit -qm "fix: revert tweak"; gmqa
expect "gate-merge: an owned path with the reviewed content is not STALE" 0 "^Gate: READY_FOR_PR" gate "$GP" --no-run-checks
# a real later change to an owned path
echo real >> "$GM/own/t.txt"; gi "$GM" commit -qam "fix: real change"; gmqa
expect "gate-merge: a real later change to an owned path makes the review STALE" 1 "BLOCKER t: review is STALE - owned paths changed after .*own/t.txt" gate "$GP" --no-run-checks
gmv --task t --phase review --sha "$(git -C "$GM" rev-parse HEAD)" --by codex --state PASS
expect "gate-merge: a new review clears it" 0 "^Gate: READY_FOR_PR" gate "$GP" --no-run-checks
# a clean merge of the default branch into an owned file the topic also changed (a different region) keeps the review
# current; a merge that needs a hand resolution in that file makes it STALE
seq 1 20 | sed 's/^/line /' > "$GM/own/t.txt"; gi "$GM" commit -qam "feat: multi-line t"
gi "$TMP/gm-main" merge -q --no-edit feat/gm
sed -i '2s/.*/topic two/' "$GM/own/t.txt"; gi "$GM" commit -qam "feat: topic changes line 2"
gmv --task t --phase review --sha "$(git -C "$GM" rev-parse HEAD)" --by codex --state PASS
sed -i '18s/.*/main eighteen/' "$TMP/gm-main/own/t.txt"; gi "$TMP/gm-main" commit -qam "fix: main changes line 18"
gi "$GM" merge -q --no-ff main -m "Merge main into feat/gm (clean, same file)"; gmqa
expect "gate-merge: a clean merge touching another region of an owned file keeps the review current" 0 "^Gate: READY_FOR_PR" gate "$GP" --no-run-checks
refute "gate-merge: no STALE after the clean merge in an owned file" "STALE" gate "$GP" --no-run-checks
sed -i '5s/.*/topic five/' "$GM/own/t.txt"; gi "$GM" commit -qam "feat: topic changes line 5"
gmv --task t --phase review --sha "$(git -C "$GM" rev-parse HEAD)" --by codex --state PASS
sed -i '5s/.*/main five/' "$TMP/gm-main/own/t.txt"; gi "$TMP/gm-main" commit -qam "fix: main changes line 5"
gi "$GM" merge -q --no-ff --no-edit main >/dev/null 2>&1 || true
git -C "$GM" show HEAD:own/t.txt | sed '5s/.*/hand resolved five/' > "$GM/own/t.txt"
gi "$GM" add own/t.txt; gi "$GM" commit -qm "Merge main into feat/gm (hand resolution in own/t.txt)"; gmqa
expect "gate-merge: a merge that needs a hand resolution in an owned file makes the review STALE" 1 "BLOCKER t: review is STALE - owned paths changed after .*own/t.txt" gate "$GP" --no-run-checks
gmv --task t --phase review --sha "$(git -C "$GM" rev-parse HEAD)" --by codex --state PASS
expect "gate-merge: a new review after the hand resolution clears it" 0 "^Gate: READY_FOR_PR" gate "$GP" --no-run-checks
# a hand resolution in an owned file with a non-ASCII name (git prints a C-quoted header) makes the review STALE too
CAFE=$(printf 'own/caf\303\251.txt')
seq 1 10 | sed 's/^/cafe /' > "$GM/$CAFE"; gi "$GM" add "$CAFE"; gi "$GM" commit -qm "feat: non-ASCII owned file"
gi "$TMP/gm-main" merge -q --no-edit feat/gm
sed -i '3s/.*/topic cafe three/' "$GM/$CAFE"; gi "$GM" commit -qam "feat: topic changes cafe line 3"
gmv --task t --phase review --sha "$(git -C "$GM" rev-parse HEAD)" --by codex --state PASS
sed -i '3s/.*/main cafe three/' "$TMP/gm-main/$CAFE"; gi "$TMP/gm-main" commit -qam "fix: main changes cafe line 3"
gi "$GM" merge -q --no-ff --no-edit main >/dev/null 2>&1 || true
git -C "$GM" show "HEAD:$CAFE" | sed '3s/.*/hand resolved cafe three/' > "$GM/$CAFE"
gi "$GM" add "$CAFE"; gi "$GM" commit -qm "Merge main into feat/gm (hand resolution in non-ASCII file)"; gmqa
expect "gate-merge: a hand resolution in a non-ASCII owned file makes the review STALE, naming the file in plain UTF-8" 1 "BLOCKER t: review is STALE - owned paths changed after .*$CAFE" gate "$GP" --no-run-checks
gmv --task t --phase review --sha "$(git -C "$GM" rev-parse HEAD)" --by codex --state PASS
expect "gate-merge: a new review after the non-ASCII hand resolution clears it" 0 "^Gate: READY_FOR_PR" gate "$GP" --no-run-checks
# a clean change to the non-ASCII owned file by its task is not stray (git reports its name raw, not C-quoted)
sed -i '8s/.*/topic cafe eight/' "$GM/$CAFE"; gi "$GM" commit -qam "feat: topic changes cafe line 8"
gmv --task t --phase review --sha "$(git -C "$GM" rev-parse HEAD)" --by codex --state PASS; gmqa
expect "gate-merge: a clean change to a non-ASCII owned file keeps READY_FOR_PR" 0 "^Gate: READY_FOR_PR" gate "$GP" --no-run-checks
refute "gate-merge: a non-ASCII owned file is not stray" "changes outside every task's owned paths" gate "$GP" --no-run-checks
# a name git still C-quotes (a TAB) under a directory-owned path: a hand resolution in it makes the review STALE (fail safe).
# Built with git plumbing only (the name cannot be checked out on Windows); the topic branch is never checked out.
NQ="$TMP/nq-repo"; git init -q -b main "$NQ"
nqtree() {
  local blob inner
  blob=$(git -C "$NQ" hash-object -w --stdin)
  inner=$(printf '100644 blob %s\ta\tb.txt\0' "$blob" | git -C "$NQ" mktree -z)
  printf '040000 tree %s\town\0' "$inner" | git -C "$NQ" mktree -z
}
nqline2() { seq 1 10 | sed "s/^/line /; 2s/.*/$1/"; }
NQ0=$(gi "$NQ" commit-tree "$(nqline2 'line 2' | nqtree)" -m base)
NQT=$(gi "$NQ" commit-tree "$(nqline2 'topic two' | nqtree)" -p "$NQ0" -m "feat: topic changes line 2")
NQM=$(gi "$NQ" commit-tree "$(nqline2 'main two' | nqtree)" -p "$NQ0" -m "fix: main changes line 2")
NQX=$(gi "$NQ" commit-tree "$(nqline2 'hand resolved two' | nqtree)" -p "$NQT" -p "$NQM" -m "Merge main into feat/nq (hand resolution)")
git -C "$NQ" update-ref refs/heads/main "$NQM"; git -C "$NQ" update-ref refs/heads/feat/nq "$NQX"
NP=$(plan nq "{\"schema\":\"rpg-factory.pipeline-plan/1\",\"id\":\"nq\",\"title\":\"Nq\",\"topic\":\"feat/nq\",\"deliver\":\"pr\",\"repos\":{\"r\":{\"path\":\"$NQ\",\"base\":\"main\"}},\"tasks\":[{\"id\":\"t\",\"repo\":\"r\",\"objective\":\"o\",\"paths\":[\"own/\"],\"acceptance\":[\"a\"]}]}")
python3 -B "$P" verdict "$NP" --task t --phase review --sha "$NQT" --by codex --state PASS >/dev/null || echo "verdict failed: nq review"
python3 -B "$P" verdict "$NP" --task integration:r --phase qa --sha "$NQX" --by codex --state PASS >/dev/null || echo "verdict failed: nq qa"
expect "gate-merge: a hand resolution in an owned file whose name git still quotes makes the review STALE, naming it" 1 'BLOCKER t: review is STALE - owned paths changed after .*own/a.*b\.txt' gate "$NP" --no-run-checks
# a name ending in U+00A0 (raw, last line of git diff --name-only): git() must not strip it, or it no longer matches the diff --cc header
NB="$TMP/nb-repo"; git init -q -b main "$NB"
nbtree() {
  local blob inner
  blob=$(git -C "$NB" hash-object -w --stdin)
  inner=$(printf '100644 blob %s\tz\302\240\0' "$blob" | git -C "$NB" mktree -z)
  printf '040000 tree %s\town\0' "$inner" | git -C "$NB" mktree -z
}
NB0=$(gi "$NB" commit-tree "$(nqline2 'line 2' | nbtree)" -m base)
NBT=$(gi "$NB" commit-tree "$(nqline2 'topic two' | nbtree)" -p "$NB0" -m "feat: topic changes line 2")
NBM=$(gi "$NB" commit-tree "$(nqline2 'main two' | nbtree)" -p "$NB0" -m "fix: main changes line 2")
NBX=$(gi "$NB" commit-tree "$(nqline2 'hand resolved two' | nbtree)" -p "$NBT" -p "$NBM" -m "Merge main into feat/nb (hand resolution)")
git -C "$NB" update-ref refs/heads/main "$NBM"; git -C "$NB" update-ref refs/heads/feat/nb "$NBX"
NBP=$(plan nb "{\"schema\":\"rpg-factory.pipeline-plan/1\",\"id\":\"nb\",\"title\":\"Nb\",\"topic\":\"feat/nb\",\"deliver\":\"pr\",\"repos\":{\"r\":{\"path\":\"$NB\",\"base\":\"main\"}},\"tasks\":[{\"id\":\"t\",\"repo\":\"r\",\"objective\":\"o\",\"paths\":[\"own/\"],\"acceptance\":[\"a\"]}]}")
python3 -B "$P" verdict "$NBP" --task t --phase review --sha "$NBT" --by codex --state PASS >/dev/null || echo "verdict failed: nb review"
python3 -B "$P" verdict "$NBP" --task integration:r --phase qa --sha "$NBX" --by codex --state PASS >/dev/null || echo "verdict failed: nb qa"
expect "gate-merge: a hand resolution in an owned file whose name ends in U+00A0 makes the review STALE, naming it" 1 'BLOCKER t: review is STALE - owned paths changed after .*own/z' gate "$NBP" --no-run-checks
# the run lead's plan file and report.md are never stray; any other unowned file still is
mkdir -p "$GM/docs/plans/gm"
python3 -B -c 'import json,sys; p=json.load(open(sys.argv[1])); p["repos"]["r"]["path"]="../.."; json.dump(p,open(sys.argv[2],"w"))' "$GP" "$GM/docs/plans/gm.json"
echo r > "$GM/docs/plans/gm/report.md"
gi "$GM" add -A; gi "$GM" commit -qm "docs(plans): gm plan and report"; gmqa
expect "gate-merge: the plan file and its report.md are not stray" 0 "^Gate: READY_FOR_PR" gate "$GP" --no-run-checks
refute "gate-merge: no stray line for docs/plans" "changes outside every task's owned paths" gate "$GP" --no-run-checks
echo update >> "$GM/docs/plans/gm/report.md"; gi "$GM" commit -qam "docs: update report"
expect "gate-merge: report-only commit keeps QA current" 0 "^Gate: READY_FOR_PR" gate "$GP" --no-run-checks
expect "gate-merge: gate notes the QA exemption" 0 "NOTE +r: QA at .* covers HEAD .*only run lead files changed since" gate "$GP" --no-run-checks
refute "gate-merge: status does not mark report-only QA stale" "integration QA.*STALE" status "$GP"
refute "gate-merge: status does not request QA or the integrator after report-only commit" "--task integration:r --phase (qa|integrate)" status "$GP"
gmqa
gi "$GM" commit --allow-empty -qm "chore: empty commit"
expect "gate-merge: empty commit keeps QA current" 0 "^Gate: READY_FOR_PR" gate "$GP" --no-run-checks
expect "gate-merge: empty commit notes QA covers HEAD" 0 "NOTE +r: QA at .* covers HEAD" gate "$GP" --no-run-checks
echo code >> "$GM/own/t.txt"; gi "$GM" commit -qam "fix: later code"
expect "gate-merge: code after QA is stale" 1 "BLOCKER r: QA is STALE" gate "$GP" --no-run-checks
gmv --task t --phase review --sha "$(git -C "$GM" rev-parse HEAD)" --by codex --state PASS
expect "gate-merge: status asks for the integrator (integration QA) after a code commit" 0 "--task integration:r --phase integrate --runner orca" status "$GP"
refute "gate-merge: code commit is not covered by QA" "covers HEAD" gate "$GP" --no-run-checks
gmqa
echo unrelated > "$TMP/gm-main/unrelated.txt"; gi "$TMP/gm-main" add unrelated.txt; gi "$TMP/gm-main" commit -qm "unrelated commit"
gmv --task integration:r --phase qa --sha "$(git -C "$TMP/gm-main" rev-parse HEAD)" --by codex --state PASS
expect "gate-merge: non-ancestor QA is stale" 1 "BLOCKER r: QA is STALE" gate "$GP" --no-run-checks
gmqa
echo 'C:/Users/example/project' >> "$GM/docs/plans/gm/report.md"; gi "$GM" commit -qam "docs: nonportable report"
expect "gate-merge: machine path in report blocks gate" 1 'BLOCKER r: run lead file docs/plans/gm/report.md has machine-specific path text' gate "$GP" --no-run-checks
echo portable > "$GM/docs/plans/gm/report.md"; gi "$GM" commit -qam "docs: portable report"; gmqa
# English-only rule (scripts/lib/english.py) on run lead files read from the integration HEAD: a non-English line blocks
# the gate naming file and line, status shows the same blocker, the allowlist on the integration HEAD silences it
printf 'B\xc3\xa1o c\xc3\xa1o: \xc4\x91\xc3\xa3 ki\xe1\xbb\x83m tra nh\xe1\xbb\xafng thay \xc4\x91\xe1\xbb\x95i\n' >> "$GM/docs/plans/gm/report.md"; gi "$GM" commit -qam "docs: non-English report"; gmqa
expect "gate-merge: a non-English line in a run lead file blocks gate with file and line" 1 'BLOCKER r: run lead file docs/plans/gm/report.md line 2 is not English' gate "$GP" --no-run-checks
expect "gate-merge: the English blocker names the rule" 1 'line 2 is not English \(.*\): rule english-only \(scripts/lib/english.py\)' gate "$GP" --no-run-checks
refute "gate-merge: the English blocker is not a machine-path blocker" 'has machine-specific path text' gate "$GP" --no-run-checks
expect "gate-merge: status shows the same English blocker as gate" 0 'gate blocker: r: run lead file docs/plans/gm/report.md line 2 is not English' status "$GP"
mkdir -p "$GM/tests/fixtures"; printf '# path:line or path:* # reason\ndocs/plans/gm/report.md:2 # fixture\n' > "$GM/tests/fixtures/english-allow.txt"
gi "$GM" add tests/fixtures/english-allow.txt; gi "$GM" commit -qm "test: allowlist report line 2"; gmqa
refute "gate-merge: an allowlisted line does not block gate" 'is not English' gate "$GP" --no-run-checks
refute "gate-merge: an allowlisted line is not a gate blocker in status" 'gate blocker: r: run lead file docs/plans/gm/report.md line' status "$GP"
printf '# path:line or path:* # reason\ndocs/plans/gm/report.md:3 # fixture\n' > "$GM/tests/fixtures/english-allow.txt"; gi "$GM" commit -qam "test: allowlist another line"; gmqa
expect "gate-merge: an allowlist entry for another line does not cover line 2" 1 'BLOCKER r: run lead file docs/plans/gm/report.md line 2 is not English' gate "$GP" --no-run-checks
printf '# path:line or path:* # reason\ndocs/plans/gm/report.md:* # fixture\n' > "$GM/tests/fixtures/english-allow.txt"; gi "$GM" commit -qam "test: allowlist whole report"; gmqa
refute "gate-merge: a path:* allowlist entry does not block gate" 'is not English' gate "$GP" --no-run-checks
printf 'docs/plans/gm/report.md line 2 without the reason separator\n' > "$GM/tests/fixtures/english-allow.txt"; gi "$GM" commit -qam "test: malformed allowlist"; gmqa
expect "gate-merge: a malformed allowlist blocks gate" 1 'BLOCKER r: .*english-allow.txt' gate "$GP" --no-run-checks
# the allowlist is looked up with the exact tree path, like scripts/checks/english-only.py, whether or not the file system
# folds case (ICASE forced both ways; norm_path stays for the run lead file membership test): a run lead file with an
# upper-case path passes with its exact-case entry and still blocks with a case-folded one (CI is case-exact)
if python3 - "$ROOT" "$TMP" <<'PY'
import importlib.util, os, subprocess, sys, tempfile
spec = importlib.util.spec_from_file_location("fp", sys.argv[1] + "/scripts/factory-pipeline.py")
m = importlib.util.module_from_spec(spec); spec.loader.exec_module(m)
env = dict(os.environ, GIT_AUTHOR_NAME="t", GIT_AUTHOR_EMAIL="t@example.com", GIT_COMMITTER_NAME="t", GIT_COMMITTER_EMAIL="t@example.com")
def git(repo, *args):
    return subprocess.run(["git", "-C", repo, *args], check=True, capture_output=True, text=True, env=env).stdout.strip()
repo = tempfile.mkdtemp(prefix="gmcase-", dir=sys.argv[2])
git(repo, "init", "-q", "-b", "main")
os.makedirs(repo + "/docs/plans/GmCase"); os.makedirs(repo + "/tests/fixtures")
with open(repo + "/docs/plans/GmCase/report.md", "wb") as f:  # the bytes of the Vietnamese line the cases above use
    f.write(b"B\xc3\xa1o c\xc3\xa1o: \xc4\x91\xc3\xa3 ki\xe1\xbb\x83m tra nh\xe1\xbb\xafng thay \xc4\x91\xe1\xbb\x95i\n")
plan = {"id": "GmCase", "_path": os.path.join(tempfile.gettempdir(), "gmcase-plan-outside.json")}
info = {"path": repo}
def blockers(entry):
    with open(repo + "/tests/fixtures/english-allow.txt", "w", encoding="utf-8", newline="\n") as f:
        f.write("# path:line or path:* # reason\n" + (entry + " # fixture\n" if entry else ""))
    git(repo, "add", "-A"); git(repo, "commit", "-qm", "c", "--allow-empty")
    return m.run_lead_file_blockers(plan, info, "r", git(repo, "rev-parse", "HEAD"))
bad = []
for icase in (False, True):
    m.ICASE = icase
    for entry, blocks in (("docs/plans/GmCase/report.md:1", False), ("docs/plans/GmCase/report.md:*", False),
                          ("docs/plans/gmcase/report.md:1", True), ("docs/plans/gmcase/report.md:*", True), ("", True)):
        got = blockers(entry)
        english = [b for b in got if "is not English" in b]
        if bool(english) != blocks or len(got) != len(english):
            bad.append((icase, entry, got))
assert not bad, bad
PY
then pass=$((pass + 1)); echo "PASS  gate-merge: the English allowlist matches the exact tree path of a mixed-case run lead file (case forced both ways)"
else fail=$((fail + 1)); echo "FAIL  gate-merge: the English allowlist matches the exact tree path of a mixed-case run lead file"; fi
# restore: no allowlist, an English report; later cases see the original state
gi "$GM" rm -q -f tests/fixtures/english-allow.txt; echo portable > "$GM/docs/plans/gm/report.md"; gi "$GM" commit -qam "docs: English report again"; gmqa
expect "gate-merge: an English report without an allowlist passes" 0 "^Gate: READY_FOR_PR" gate "$GP" --no-run-checks
refute "gate-merge: an English report has no English blocker" 'is not English' gate "$GP" --no-run-checks
refute "gate-merge: status has no gate blocker for an English report" 'gate blocker: r: run lead file' status "$GP"
# the run lead's follow-ups in docs/plans/backlog.md (delivery.md section 8) are never stray either
echo b > "$GM/docs/plans/backlog.md"; gi "$GM" add -A; gi "$GM" commit -qm "docs(plans): backlog follow-ups"; gmqa
expect "gate-merge: the run lead's docs/plans/backlog.md is not stray" 0 "^Gate: READY_FOR_PR" gate "$GP" --no-run-checks
refute "gate-merge: no stray line for docs/plans/backlog.md" "changes outside every task's owned paths" gate "$GP" --no-run-checks
# a plan file inside the repo under another name: its own path, its sibling directory's report.md and the backlog.md
# next to it
mkdir -p "$GM/runlead/Other"
python3 -B -c 'import json,sys; p=json.load(open(sys.argv[1])); p["repos"]["r"]["path"]=".."; json.dump(p,open(sys.argv[2],"w"))' "$GP" "$GM/runlead/Other.json"
echo r > "$GM/runlead/Other/report.md"
echo b > "$GM/runlead/backlog.md"
gi "$GM" add -A; gi "$GM" commit -qm "docs(plans): in-repo plan"; gmqa
GP2="$GM/runlead/Other.json"; gmv() { python3 -B "$P" verdict "$GP2" "$@" >/dev/null || echo "verdict failed: $*"; }
gmv --task t --phase review --sha "$(git -C "$GM" rev-parse HEAD)" --by codex --state PASS; gmqa
refute "gate-merge: a plan file inside the repo is not stray" "changes outside every task's owned paths: .*runlead" gate "$GP2" --no-run-checks
echo 'C:/Users/example/project' >> "$GM/runlead/Other/report.md"; gi "$GM" commit -qam "docs: nonportable capitalized report"
expect "gate-merge: machine path in capitalized report blocks gate" 1 'BLOCKER r: run lead file runlead/Other/report.md has machine-specific path text' gate "$GP2" --no-run-checks
echo r > "$GM/runlead/Other/report.md"; gi "$GM" commit -qam "docs: portable capitalized report"; gmqa
echo o > "$GM/other.txt"; gi "$GM" add other.txt; gi "$GM" commit -qm "chore: stray"
expect "gate-merge: another unowned file is still stray" 1 "BLOCKER r: changes outside every task's owned paths: other.txt$" gate "$GP2" --no-run-checks
git -C "$GM" worktree remove --force "$TMP/gm-main"
# gm_fixture <dir> <branch> <default> <plan id> <repo key> <base>: a repo with own/t.txt reviewed and QA'd on the topic; sets GX, GXP
gm_fixture() {
  GX="$TMP/$1"; git init -q -b "$3" "$GX"; mkdir -p "$GX/own"; echo a > "$GX/own/t.txt"; gi "$GX" add -A; gi "$GX" commit -qm base
  gi "$GX" checkout -qb "$2"; echo t1 > "$GX/own/t.txt"; gi "$GX" commit -qam "feat: task"
  local base="$6"; [ "$base" = HEAD ] && base="$(git -C "$GX" rev-parse HEAD)"
  GXP=$(plan "$4" "{\"schema\":\"rpg-factory.pipeline-plan/1\",\"id\":\"$4\",\"title\":\"X\",\"topic\":\"$2\",\"deliver\":\"pr\",\"repos\":{\"$5\":{\"path\":\"$GX\",\"base\":\"$base\"}},\"tasks\":[{\"id\":\"t\",\"repo\":\"$5\",\"objective\":\"o\",\"paths\":[\"own/\"],\"acceptance\":[\"a\"]}]}")
  gxv "$GXP" --task t --phase review --sha "$(git -C "$GX" rev-parse HEAD)" --by codex --state PASS; gxqa "$GXP" "$5"
}
gxv() { local plan="$1"; shift; python3 -B "$P" verdict "$plan" "$@" >/dev/null || echo "verdict failed: $*"; }
gxqa() { gxv "$1" --task "integration:$2" --phase qa --sha "$(git -C "$GX" rev-parse HEAD)" --by codex --state PASS; }
# a default-branch merge whose own conflict resolution edits an owned path to new content is task-owned work: STALE
gm_fixture gm-conf feat/gc main gc r main
git -C "$GX" worktree add -q "$TMP/gm-conf-main" main; echo m > "$TMP/gm-conf-main/own/t.txt"; gi "$TMP/gm-conf-main" commit -qam "fix: main edits t"
gi "$GX" merge -q --no-ff main -m "Merge main into feat/gc" >/dev/null 2>&1; echo resolved > "$GX/own/t.txt"; gi "$GX" add own/t.txt; gi "$GX" commit -qm "Merge main into feat/gc"; gxqa "$GXP" r
expect "gate-merge: a default-branch merge whose conflict resolution edits an owned path is STALE" 1 "BLOCKER t: review is STALE - owned paths changed after .*own/t.txt" gate "$GXP" --no-run-checks
git -C "$GX" worktree remove --force "$TMP/gm-conf-main"
# a registry default branch other than main, with the plan base pinned to a SHA: the merge of develop keeps the review current
gm_fixture gm-dev feat/gd develop gd server HEAD
git -C "$GX" worktree add -q "$TMP/gm-dev-main" develop; mkdir -p "$TMP/gm-dev-main/own"; echo d > "$TMP/gm-dev-main/own/d.txt"
gi "$TMP/gm-dev-main" add -A; gi "$TMP/gm-dev-main" commit -qm "feat: develop adds own/d.txt"
gi "$GX" merge -q --no-ff develop -m "Merge develop into feat/gd"; gxqa "$GXP" server
expect "gate-merge: a merge of the registry default branch (plan base a SHA) keeps the review current (registered repo: checks not graded)" 1 "^Gate: UNVERIFIED" gate "$GXP" --no-run-checks
refute "gate-merge: no STALE after the develop merge with a SHA base" "STALE|BLOCKER" gate "$GXP" --no-run-checks
git -C "$GX" worktree remove --force "$TMP/gm-dev-main"
# a topic commit made after the review that later lands on the default branch through another PR stays task work: STALE
gm_fixture gm-late feat/gl main gl r main
echo late > "$GX/own/t.txt"; gi "$GX" commit -qam "fix: after review"
git -C "$GX" worktree add -q "$TMP/gm-late-main" main; gi "$TMP/gm-late-main" merge -q --no-ff feat/gl -m "Merge PR: feat/gl"
gi "$GX" merge -q --no-ff main -m "Merge main into feat/gl"; gxqa "$GXP" r
expect "gate-merge: a post-review topic commit that also landed on the default branch is STALE" 1 "BLOCKER t: review is STALE - owned paths changed after .*own/t.txt" gate "$GXP" --no-run-checks
git -C "$GX" worktree remove --force "$TMP/gm-late-main"
# stray changes: a file a merge of the default branch brought in is nobody's task work, also with the plan base pinned to
# a SHA, and docs/plans/backlog.md is the run lead's with the plan file outside the repo; a real stray file still blocks
gm_fixture gm-stray feat/gs main gs r HEAD
git -C "$GX" worktree add -q "$TMP/gm-stray-main" main; echo u > "$TMP/gm-stray-main/unrelated.txt"
gi "$TMP/gm-stray-main" add unrelated.txt; gi "$TMP/gm-stray-main" commit -qm "docs: main adds unrelated.txt"
gi "$GX" merge -q --no-ff main -m "Merge main into feat/gs"; gxqa "$GXP" r
expect "gate-merge: a file a default-branch merge brought in is not stray (plan base a SHA)" 0 "^Gate: READY_FOR_PR" gate "$GXP" --no-run-checks
refute "gate-merge: no stray line for the default-branch merge file" "changes outside every task's owned paths" gate "$GXP" --no-run-checks
mkdir -p "$GX/docs/plans"; echo b > "$GX/docs/plans/backlog.md"; gi "$GX" add -A; gi "$GX" commit -qm "docs(plans): backlog follow-ups"; gxqa "$GXP" r
expect "gate-merge: docs/plans/backlog.md is not stray with the plan file outside the repo" 0 "^Gate: READY_FOR_PR" gate "$GXP" --no-run-checks
refute "gate-merge: no stray line for docs/plans/backlog.md (plan file outside the repo)" "changes outside every task's owned paths" gate "$GXP" --no-run-checks
echo s > "$GX/stray.txt"; gi "$GX" add stray.txt; gi "$GX" commit -qm "chore: stray"; gxqa "$GXP" r
expect "gate-merge: a real stray file still blocks, naming only it" 1 "BLOCKER r: changes outside every task's owned paths: stray.txt$" gate "$GXP" --no-run-checks
git -C "$GX" worktree remove --force "$TMP/gm-stray-main"
# a Unity package repo (root package.json with a 'unity' field) keeps its run report under Documentation~/plans/<id>/,
# the backlog beside it; a repo without that field keeps docs/plans/ and its Documentation~/plans files stay stray
gm_fixture gm-unity feat/gu main gu r main
mkdir -p "$GX/Documentation~/plans/gu"; echo r > "$GX/Documentation~/plans/gu/report.md"; echo b > "$GX/Documentation~/plans/backlog.md"
gi "$GX" add -A; gi "$GX" commit -qm "docs(plans): run report"; gxqa "$GXP" r
expect "gate-merge: a repo without a package.json 'unity' field: Documentation~/plans/<id>/report.md is stray" 1 "BLOCKER r: changes outside every task's owned paths: .*Documentation~/plans/gu/report.md" gate "$GXP" --no-run-checks
printf '{"name":"com.example.pkg","version":"1.0.0"}\n' > "$GX/package.json"; echo package.json >> "$GX/.git/info/exclude"
expect "gate-merge: a package.json without a 'unity' field is not a Unity package: the report stays stray" 1 "BLOCKER r: changes outside every task's owned paths: .*Documentation~/plans/gu/report.md" gate "$GXP" --no-run-checks
printf '{"name":"com.example.pkg","version":"1.0.0","unity":"6000.0"}\n' > "$GX/package.json"
expect "gate-merge: a Unity package repo: Documentation~/plans/<id>/report.md and its backlog are not stray" 0 "^Gate: READY_FOR_PR" gate "$GXP" --no-run-checks
refute "gate-merge: no stray line for Documentation~/plans in a Unity package repo" "changes outside every task's owned paths" gate "$GXP" --no-run-checks
# the topic merged origin/main while the local main is stale (a main-sync after a fetch): the merged file is not stray;
# a merge that edits that file beyond the default branch's content still is
gm_fixture gm-origin feat/go main go r main
git -C "$GX" worktree add -q --detach "$TMP/gm-origin-up" main
echo o > "$TMP/gm-origin-up/upstream.txt"; gi "$TMP/gm-origin-up" add upstream.txt; gi "$TMP/gm-origin-up" commit -qm "docs: upstream adds upstream.txt"
git -C "$GX" update-ref refs/remotes/origin/main "$(git -C "$TMP/gm-origin-up" rev-parse HEAD)"
gi "$GX" merge -q --no-ff origin/main -m "Merge origin/main into feat/go"; gxqa "$GXP" r
expect "gate-merge: a file an origin/main merge brought in is not stray (stale local main)" 0 "^Gate: READY_FOR_PR" gate "$GXP" --no-run-checks
refute "gate-merge: no stray line for the origin/main merge file" "changes outside every task's owned paths" gate "$GXP" --no-run-checks
echo o2 > "$TMP/gm-origin-up/upstream.txt"; gi "$TMP/gm-origin-up" commit -qam "docs: upstream edits upstream.txt"
git -C "$GX" update-ref refs/remotes/origin/main "$(git -C "$TMP/gm-origin-up" rev-parse HEAD)"
gi "$GX" merge -q --no-ff --no-commit origin/main >/dev/null 2>&1; echo hand > "$GX/upstream.txt"; gi "$GX" add upstream.txt
gi "$GX" commit -qm "Merge origin/main into feat/go (edits upstream.txt)"; gxqa "$GXP" r
expect "gate-merge: a default-branch merge that edits an unowned file beyond the default branch is stray" 1 "BLOCKER r: changes outside every task's owned paths: upstream.txt$" gate "$GXP" --no-run-checks
git -C "$GX" worktree remove --force "$TMP/gm-origin-up"
# The plan plugin-subagent-rules shape: task ta owns own/a.txt, ts (main-sync) depends on ta (or not) and also owns it, tl depends
# on ts and owns own/l.txt only. ta is reviewed on the topic; main edits own/a.txt; ts merges main inside its branch (a conflict
# resolution) and the topic merges ts; tl is cut from the topic before that merge, syncs the topic into itself and the topic merges tl.
# gn_build <name> <ts depends on ta: 1|0> <variant: ok|direct|evil|topic>; sets GX, GXP
gn_set() { sed -i "$2s/.*/$3/" "$GX/own/$1"; }
gn_build() {
  GX="$TMP/$1"; git init -q -b main "$GX"; mkdir -p "$GX/own"; seq 1 10 > "$GX/own/a.txt"; echo l > "$GX/own/l.txt"; gi "$GX" add -A; gi "$GX" commit -qm base
  local deps='"ta"'; [ "$2" = 0 ] && deps=''
  GXP=$(plan "$1" "{\"schema\":\"rpg-factory.pipeline-plan/1\",\"id\":\"$1\",\"title\":\"X\",\"topic\":\"feat/$1\",\"deliver\":\"pr\",\"repos\":{\"r\":{\"path\":\"$GX\",\"base\":\"main\"}},\"tasks\":[{\"id\":\"ta\",\"repo\":\"r\",\"objective\":\"o\",\"paths\":[\"own/a.txt\"],\"acceptance\":[\"a\"]},{\"id\":\"ts\",\"repo\":\"r\",\"objective\":\"o\",\"paths\":[\"own/a.txt\"],\"deps\":[$deps],\"acceptance\":[\"a\"]},{\"id\":\"tl\",\"repo\":\"r\",\"objective\":\"o\",\"paths\":[\"own/l.txt\"],\"deps\":[\"ts\"],\"acceptance\":[\"a\"]}]}")
  gi "$GX" checkout -qb "feat/$1"; gn_set a.txt 5 a1; gi "$GX" commit -qam "feat: ta"
  gxv "$GXP" --task ta --phase review --sha "$(git -C "$GX" rev-parse HEAD)" --by codex --state PASS
  gi "$GX" branch "feat/$1-ts"; gi "$GX" branch "feat/$1-tl"
  git -C "$GX" worktree add -q "$TMP/$1-main" main; echo m > "$TMP/$1-main/own/a.txt"; seq 2 10 >> "$TMP/$1-main/own/a.txt"; gi "$TMP/$1-main" commit -qam "fix: main edits a"
  gi "$GX" checkout -q "feat/$1-ts"; gn_set a.txt 1 s; gi "$GX" commit -qam "feat: ts"
  gi "$GX" merge -q --no-ff main -m "Merge main into ts" >/dev/null 2>&1; gn_set a.txt 1 resolved; gi "$GX" add own/a.txt; gi "$GX" commit -qm "Merge main into ts"
  gxv "$GXP" --task ts --phase review --sha "$(git -C "$GX" rev-parse HEAD)" --by codex --state PASS
  gi "$GX" checkout -q "feat/$1"; gi "$GX" merge -q --no-ff "feat/$1-ts" -m "Merge task ts"
  gi "$GX" checkout -q "feat/$1-tl"; echo l2 >> "$GX/own/l.txt"; gi "$GX" commit -qam "feat: tl"
  [ "$3" = direct ] && { gn_set a.txt 10 evil; gi "$GX" commit -qam "fix: tl edits a"; }
  gi "$GX" merge -q --no-ff --no-commit "feat/$1" >/dev/null; [ "$3" = evil ] && gn_set a.txt 8 evil; gi "$GX" add -A; gi "$GX" commit -qm "Merge topic into tl"
  gxv "$GXP" --task tl --phase review --sha "$(git -C "$GX" rev-parse HEAD)" --by codex --state PASS
  gi "$GX" checkout -q "feat/$1"; gi "$GX" merge -q --no-ff "feat/$1-tl" -m "Merge task tl"
  [ "$3" = topic ] && { gn_set a.txt 10 evil; gi "$GX" commit -qam "fix: topic edits a"; }
  gxqa "$GXP" r; git -C "$GX" worktree remove --force "$TMP/$1-main"
}
gn_build gn-ok 1 ok
refute "gate-merge: a default-branch merge nested in a task merge keeps the earlier task's review current" "ta: review is STALE" gate "$GXP" --no-run-checks
gn_build gn-nodep 0 ok
expect "gate-merge: a nested merge's conflict resolution is STALE for the earlier task without a covering review" 1 "BLOCKER ta: review is STALE - owned paths changed after .*own/a.txt" gate "$GXP" --no-run-checks
gn_build gn-direct 1 direct
expect "gate-merge: a direct edit in a task branch outside the merge keeps the earlier review STALE" 1 "BLOCKER ta: review is STALE - owned paths changed after .*own/a.txt" gate "$GXP" --no-run-checks
gn_build gn-evil 1 evil
expect "gate-merge: an edit inside a task branch's sync merge commit keeps the earlier review STALE" 1 "BLOCKER ta: review is STALE - owned paths changed after .*own/a.txt" gate "$GXP" --no-run-checks
gn_build gn-topic 1 topic
expect "gate-merge: a direct post-review topic edit keeps the earlier review STALE" 1 "BLOCKER ta: review is STALE - owned paths changed after .*own/a.txt" gate "$GXP" --no-run-checks

# gate grades the fast checks of a repo whose tasks own paths of two domains: one run-checks call per domain (run-checks.py
# refuses the paths of several domains), the rows merged; a single-domain repo keeps its one call
cat > "$TMP/gate-domains.py" <<'GATE_DOMAINS'
import importlib.util, json, os, pathlib, subprocess, sys
root, tmp = sys.argv[1:]
spec = importlib.util.spec_from_file_location('gd_pipeline', root + '/scripts/factory-pipeline.py')
m = importlib.util.module_from_spec(spec); spec.loader.exec_module(m)
reg = json.loads(pathlib.Path(root + '/registry.json').read_text())
work = pathlib.Path(tmp) / 'gate-domains'; work.mkdir()
repo = work / 'repo'; repo.mkdir()
os.environ['RPG_FACTORY_STATE_DIR'] = str(work / 'state')
def git(*args):
    p = subprocess.run(['git', '-C', str(repo), '-c', 'user.name=test', '-c', 'user.email=t@t', *args], capture_output=True, text=True)
    assert p.returncode == 0, (args, p.stderr)
    return p.stdout.strip()
git('init', '-q', '-b', 'main')
(repo / 'README.md').write_text('base\n'); git('add', '.'); git('commit', '-qm', 'base')
topic = 'feat/vfx/gd'
git('switch', '-q', '--no-track', '-c', topic)
def plan_of(*paths):
    tasks = [{'id': 't%d' % i, 'repo': 'authoring', 'objective': 'o', 'paths': [p], 'acceptance': ['a']} for i, p in enumerate(paths)]
    return {'schema': m.SCHEMA, 'id': 'gd', 'title': 'GD', 'topic': topic, 'repos': {'authoring': {'path': str(repo), 'base': 'main'}},
            'tasks': tasks, '_path': str(work / 'plan.json')}
real_run, calls = m.subprocess.run, []
def domain_of(path):
    return 'assetgen' if path.startswith('assetgen/') else 'vfx'
def fake_run(argv, *a, **k):
    if not any(str(x).endswith('run-checks.py') for x in argv):
        return real_run(argv, *a, **k)
    paths = argv[argv.index('--paths') + 1:]
    calls.append(paths)
    domains = sorted({domain_of(p) for p in paths})
    if len(domains) > 1:  # what run-checks.py does on an AMBIGUOUS routing
        return subprocess.CompletedProcess(argv, 2, '', 'usage: --paths belong to more than one domain (assetgen, vfx)')
    if mode['bad'] == domains[0]:
        return subprocess.CompletedProcess(argv, 0, 'not json', 'boom')
    state = 'FAIL' if mode['fail'] == domains[0] else 'PASS'
    rows = [{'check': domains[0] + '-lint', 'tier': 'fast', 'state': state}, {'check': 'shared-fast', 'tier': 'fast', 'state': 'PASS'},
            {'check': domains[0] + '-review', 'tier': 'extended', 'state': 'HUMAN_REQUIRED'}]
    return subprocess.CompletedProcess(argv, 0, json.dumps({'checks': rows}), '')
m.subprocess.run = fake_run
mode = {'bad': None, 'fail': None}
def gate(*paths):
    del calls[:]
    return m.gate(plan_of(*paths), reg)
two = ('vfx/specs/a.md', 'assetgen/runs/x.json', 'vfx/specs/b.md')
g = gate(*two)
assert not any('more than one domain' in b or 'run-checks --status failed' in b for b in g['blockers']), g
assert sorted(sorted(c) for c in calls) == [['assetgen/runs/x.json'], ['vfx/specs/a.md', 'vfx/specs/b.md']], calls
assert not any('fast checks not PASS' in b for b in g['blockers']), g
assert any(n.endswith('open (report them): vfx-review HUMAN_REQUIRED, assetgen-review HUMAN_REQUIRED') for n in g['notes']), g
assert not any('shared-fast' in n for n in g['notes']), g
# one failing fast check of one domain blocks, naming only that check once
mode['fail'] = 'assetgen'
bad = [b for b in gate(*two)['blockers'] if 'fast checks not PASS' in b]
assert len(bad) == 1 and bad[0].endswith('assetgen-lint FAIL') and 'vfx-lint' not in bad[0], bad
# a group whose run-checks prints no JSON blocks, naming the group's domain
mode.update(fail=None, bad='assetgen')
bad = [b for b in gate(*two)['blockers'] if 'run-checks --status failed' in b]
assert len(bad) == 1 and 'run-checks --status failed (assetgen): boom' in bad[0], bad
# a single-domain repo keeps one call with every path, and the failure text without a domain label
mode.update(bad='vfx')
bad = [b for b in gate('vfx/specs/a.md', 'vfx/specs/b.md')['blockers'] if 'run-checks --status failed' in b]
assert calls == [['vfx/specs/a.md', 'vfx/specs/b.md']] and len(bad) == 1 and 'run-checks --status failed: boom' in bad[0], (calls, bad)
# the grouping itself: unrouted-lead paths join the first group, jq failure falls back to the single call
assert m.paths_by_domain(reg, 'authoring', list(two)) == [('vfx', ['vfx/specs/a.md', 'vfx/specs/b.md']), ('assetgen', ['assetgen/runs/x.json'])]
real_static = m.static_resolve
m.static_resolve = lambda *a: (None, 'jq unavailable')
assert m.paths_by_domain(reg, 'authoring', list(two)) == [('', list(two))]
m.static_resolve = real_static
print('gate-domains assertions passed')
GATE_DOMAINS
python3 -B "$TMP/gate-domains.py" "$ROOT" "$TMP" > "$TMP/gate-domains.out" 2>&1
if [ $? -eq 0 ] && grep -q "gate-domains assertions passed" "$TMP/gate-domains.out"
then pass=$((pass + 1)); echo "PASS  gate-merge: a repo whose tasks own paths of two domains is graded with one run-checks call per domain, rows merged; a single-domain repo keeps one call"
else fail=$((fail + 1)); echo "FAIL  gate-merge: a two-domain repo gate must call run-checks once per domain"; cat "$TMP/gate-domains.out"; fi
# A task that owns docs/ contains the run lead files (docs/plans/<id>/report.md): a commit of only run lead files after the
# task's review and QA keeps both current in gate and status (a NOTE names the kept verdict); a change to another file under
# docs/ makes the review STALE again in both. The plan file sits outside the repo.
RL="$TMP/rl-repo"; git init -q -b main "$RL"; mkdir -p "$RL/docs"; echo a > "$RL/docs/a.md"; gi "$RL" add -A; gi "$RL" commit -qm base
gi "$RL" checkout -qb feat/rl; echo t > "$RL/docs/t.md"; gi "$RL" add -A; gi "$RL" commit -qm "docs: task"
RP=$(plan rl "{\"schema\":\"rpg-factory.pipeline-plan/1\",\"id\":\"rl\",\"title\":\"Rl\",\"topic\":\"feat/rl\",\"deliver\":\"pr\",\"repos\":{\"r\":{\"path\":\"$RL\",\"base\":\"main\"}},\"tasks\":[{\"id\":\"t\",\"repo\":\"r\",\"objective\":\"o\",\"paths\":[\"docs/\"],\"acceptance\":[\"a\"]}]}")
rlv() { python3 -B "$P" verdict "$RP" "$@" >/dev/null || echo "verdict failed: $*"; }
RL0=$(git -C "$RL" rev-parse HEAD); RL10=${RL0:0:10}
rlv --task t --phase review --sha "$RL0" --by codex --state PASS
rlv --task t --phase qa --sha "$RL0" --by codex --state PASS
rlv --task integration:r --phase qa --sha "$RL0" --by codex --state PASS
expect "gate-runlead: reviewed and QA'd: READY_FOR_PR" 0 "^Gate: READY_FOR_PR" gate "$RP" --no-run-checks
refute "gate-runlead: no NOTE before any later commit" "only run lead files changed since" gate "$RP" --no-run-checks
# (1) a commit of only the run lead's report.md, inside the task's owned docs/
mkdir -p "$RL/docs/plans/rl"; echo r > "$RL/docs/plans/rl/report.md"; gi "$RL" add -A; gi "$RL" commit -qm "docs(plans): rl report"
rlv --task integration:r --phase qa --sha "$(git -C "$RL" rev-parse HEAD)" --by codex --state PASS
refute "gate-runlead: a run lead file commit does not make the task review STALE" "BLOCKER t: review is STALE" gate "$RP" --no-run-checks
refute "gate-runlead: a run lead file commit does not make the task QA STALE" "BLOCKER t: QA is STALE" gate "$RP" --no-run-checks
expect "gate-runlead: a run lead file commit keeps READY_FOR_PR" 0 "^Gate: READY_FOR_PR" gate "$RP" --no-run-checks
expect "gate-runlead: gate notes the kept review" 0 "NOTE +t: review at $RL10 covers HEAD: only run lead files changed since" gate "$RP" --no-run-checks
refute "gate-runlead: status shows no STALE review after a run lead file commit" "review at .* is STALE" status "$RP"
refute "gate-runlead: status shows no STALE QA after a run lead file commit" "QA at .* is STALE" status "$RP"
expect "gate-runlead: status shows the same kept review as gate" 0 "covers HEAD: only run lead files changed since" status "$RP"
# (2) a change to another file under docs/ keeps the verdicts STALE
echo o > "$RL/docs/other.md"; gi "$RL" add -A; gi "$RL" commit -qm "docs: other"
rlv --task integration:r --phase qa --sha "$(git -C "$RL" rev-parse HEAD)" --by codex --state PASS
expect "gate-runlead: another owned file changed after the review keeps it STALE" 1 "BLOCKER t: review is STALE - owned paths changed after $RL10.*docs/other.md" gate "$RP" --no-run-checks
refute "gate-runlead: a STALE review prints no kept-review NOTE" "NOTE +t: review at .* covers HEAD" gate "$RP" --no-run-checks
expect "gate-runlead: status agrees with gate: the review is STALE" 0 "review at $RL10 is STALE: owned paths changed since" status "$RP"
refute "gate-runlead: status prints no kept-review note when a non-run-lead file changed" "covers HEAD: only run lead files changed since" status "$RP"

# A post-merge cleanup removed the integration worktree (and maybe the local topic) while the plan was still open: a
# repo whose work already merged into origin/<base> is done; a fresh or unmerged topic keeps today's blockers.
gdrepo() { # <name> -> repo with main = origin/main = base, topic feat/<name> checked out at main
  local d="$TMP/$1-repo"; git init -q -b main "$d"; mkdir -p "$d/own"; echo a > "$d/own/a.txt"; gi "$d" add -A; gi "$d" commit -qm base
  git -C "$d" update-ref refs/remotes/origin/main main; gi "$d" checkout -qb "feat/$1"
}
gdplan() { plan "$1" "{\"schema\":\"rpg-factory.pipeline-plan/1\",\"id\":\"$1\",\"title\":\"G\",\"topic\":\"feat/$1\",\"deliver\":\"pr\",\"repos\":{\"r\":{\"path\":\"$TMP/$1-repo\",\"base\":\"main\"}},\"tasks\":[{\"id\":\"t\",\"repo\":\"r\",\"objective\":\"o\",\"paths\":[\"own/\"],\"acceptance\":[\"a\"]}]}"; }
gdreview() { python3 -B "$P" verdict "$1" --task t --phase review --sha "$(git -C "$2" rev-parse "feat/$3")" --by codex --state PASS >/dev/null || echo "verdict failed: gd review"; }
# (a) merged into origin/main, integration worktree gone, local topic deleted
gdrepo gda; echo t > "$TMP/gda-repo/own/t.txt"; gi "$TMP/gda-repo" add -A; gi "$TMP/gda-repo" commit -qm "feat: task"
GDA=$(gdplan gda); gdreview "$GDA" "$TMP/gda-repo" gda
gi "$TMP/gda-repo" checkout -q main; gi "$TMP/gda-repo" merge -q --ff-only feat/gda; git -C "$TMP/gda-repo" update-ref refs/remotes/origin/main main
git -C "$TMP/gda-repo" branch -q -D feat/gda
expect "gate-merged: topic merged into origin/main with no worktree and no local topic is done, with a note" 0 "NOTE +r: feat/gda already merged into origin/main \([0-9a-f]{10}\): done" gate "$GDA" --no-run-checks
expect "gate-merged: the merged repo is READY_FOR_PR" 0 "^Gate: READY_FOR_PR" gate "$GDA"
refute "gate-merged: no missing-topic blocker for the merged repo" "does not exist|is not checked out|STALE" gate "$GDA"
refute "gate-merged: no push or PR command for a merged repo" "git .* push|gh pr create" gate "$GDA" --no-run-checks
# (b) the local topic still exists and is merged
GDB_REPO="$TMP/gdb-repo"; gdrepo gdb; echo t > "$GDB_REPO/own/t.txt"; gi "$GDB_REPO" add -A; gi "$GDB_REPO" commit -qm "feat: task"
GDB=$(gdplan gdb); gdreview "$GDB" "$GDB_REPO" gdb
gi "$GDB_REPO" checkout -q main; gi "$GDB_REPO" merge -q --no-ff feat/gdb -m "Merge feat/gdb"; git -C "$GDB_REPO" update-ref refs/remotes/origin/main main
expect "gate-merged: a merged local topic with the worktree gone is done too" 0 "NOTE +r: feat/gdb already merged into origin/main" gate "$GDB" --no-run-checks
# (c) a fresh topic equal to the base with no review verdict keeps the old blockers
gdrepo gdc; GDC=$(gdplan gdc)
expect "gate-merged: a fresh topic equal to the base is not done: no review verdict" 1 "BLOCKER t: no review verdict" gate "$GDC" --no-run-checks
refute "gate-merged: a fresh topic prints no merged note" "already merged into origin" gate "$GDC" --no-run-checks
git -C "$TMP/gdc-repo" checkout -q main; git -C "$TMP/gdc-repo" branch -q -D feat/gdc
expect "gate-merged: a fresh topic with no local branch keeps the missing-topic blocker" 1 "BLOCKER r: integration branch feat/gdc does not exist" gate "$GDC" --no-run-checks
# (d) the topic has a commit that is not in origin/main: the old behaviour (and a merged review does not help)
gdrepo gdd; echo t > "$TMP/gdd-repo/own/t.txt"; gi "$TMP/gdd-repo" add -A; gi "$TMP/gdd-repo" commit -qm "feat: task"
GDD=$(gdplan gdd); gdreview "$GDD" "$TMP/gdd-repo" gdd
git -C "$TMP/gdd-repo" update-ref refs/remotes/origin/main feat/gdd
echo more > "$TMP/gdd-repo/own/more.txt"; gi "$TMP/gdd-repo" add -A; gi "$TMP/gdd-repo" commit -qm "feat: more"
expect "gate-merged: a topic with a commit outside origin/main is not done" 1 "BLOCKER" gate "$GDD" --no-run-checks
refute "gate-merged: an unmerged topic prints no merged note" "already merged into origin" gate "$GDD" --no-run-checks
# a review PASS on a commit that is not on origin/main does not count either, even when the topic branch is gone
git -C "$TMP/gdd-repo" update-ref refs/remotes/origin/main main; git -C "$TMP/gdd-repo" checkout -q main; git -C "$TMP/gdd-repo" branch -q -D feat/gdd
expect "gate-merged: a review sha outside origin/main with the topic gone is not done" 1 "BLOCKER r: integration branch feat/gdd does not exist" gate "$GDD" --no-run-checks
# (e) the local topic is gone but the pushed origin/<topic> has a commit origin/main lacks: not merged, old blocker stays
gdrepo gde; echo t > "$TMP/gde-repo/own/t.txt"; gi "$TMP/gde-repo" add -A; gi "$TMP/gde-repo" commit -qm "feat: task"
GDE=$(gdplan gde); gdreview "$GDE" "$TMP/gde-repo" gde
gi "$TMP/gde-repo" checkout -q main; gi "$TMP/gde-repo" merge -q --ff-only feat/gde; git -C "$TMP/gde-repo" update-ref refs/remotes/origin/main main
gi "$TMP/gde-repo" checkout -q feat/gde; echo more > "$TMP/gde-repo/own/more.txt"; gi "$TMP/gde-repo" add -A; gi "$TMP/gde-repo" commit -qm "feat: more"
git -C "$TMP/gde-repo" update-ref refs/remotes/origin/feat/gde feat/gde
gi "$TMP/gde-repo" checkout -q main; git -C "$TMP/gde-repo" branch -q -D feat/gde
expect "gate-merged: origin/<topic> with a commit outside origin/main and no local topic is not done" 1 "BLOCKER r: integration branch feat/gde does not exist" gate "$GDE" --no-run-checks
refute "gate-merged: an unmerged origin/<topic> prints no merged note" "already merged into origin" gate "$GDE" --no-run-checks
# a pushed origin/<topic> that origin/main contains does not block the done note
git -C "$TMP/gde-repo" update-ref refs/remotes/origin/feat/gde main
expect "gate-merged: origin/<topic> contained in origin/main keeps the done note" 0 "NOTE +r: feat/gde already merged into origin/main" gate "$GDE" --no-run-checks

case_end gate-merge
fi

if has_case qa-tiers; then
case_start
echo "-- QA tiers"
bg_report "QA tiers regression matrix" qa-tiers
case_end qa-tiers
fi

if has_case tier-xs; then
case_start
echo "-- tier XS"
bg_report "tier XS: tier prints XS only for prose-only changes within the thresholds" tier-xs-tier
bg_report "tier XS: validate accepts a one-task prose plan and a prose task-level XS task in a multi-task plan; non-prose, multi-task XS plan, oversize, overlapping, contract and generated are errors" tier-xs-validate
bg_report "tier XS: dispatch lead prints the run lead's steps, no implement session, review reads the topic checkout" tier-xs-dispatch
bg_report "tier XS: gate READY_FOR_PR with review PASS and lead QA; an oversize, non-prose, contract or generated diff blocks" tier-xs-gate
bg_report "tier XS: status shows the run lead's review dispatch and QA record, then the gate, as the gate sees it" tier-xs-status
bg_report "tier XS: a task-level XS task in a multi-task plan: owned-path diff, no stacking on it, lead QA is task QA, integration QA still due, above-XS diff blocks" tier-xs-multi
case_end tier-xs
fi

if has_case runall-preflight; then
case_start
echo "-- run-all: --affected needs a python3 that runs; per-suite timings"
rp_ok() { pass=$((pass + 1)); echo "PASS  $1"; }
rp_no() { fail=$((fail + 1)); echo "FAIL  $1"; [ -z "${2:-}" ] || sed 's/^/      /' <<<"$2" | head -30; }
# A python3 that cannot run, first on PATH: the Microsoft Store stub Git Bash finds on Windows prints this hint and
# exits 9009; a silent one only has its exit status. --affected exits 2 with the reason before any suite, lock or slot
# (its own state dir stays empty); --no-wait keeps a regression from queueing behind another session's run.
RP="$TMP/runall-preflight"; mkdir -p "$RP/stub" "$RP/silent" "$RP/state"
printf '#!/bin/sh\necho "Python was not found; run without arguments to install from the Microsoft Store, or disable this shortcut from Settings > Apps > Advanced app settings > App execution aliases."\nexit 9009\n' > "$RP/stub/python3"
printf '#!/bin/sh\nexit 1\n' > "$RP/silent/python3"
chmod +x "$RP/stub/python3" "$RP/silent/python3"
for kind in stub silent; do
  rp_out=$(cd "$ROOT" && PATH="$(path_entry "$RP/$kind"):$PATH" RPG_FACTORY_STATE_DIR="$RP/state" \
    bash tests/run-all.sh --affected --base HEAD --no-wait 2>"$RP/$kind.err"); rp_rc=$?
  rp_err=$(cat "$RP/$kind.err")
  if [ "$kind" = stub ]; then rp_why='Python was not found; run without arguments to install from the Microsoft Store'
  else rp_why='exit status 1'; fi
  if [ "$rp_rc" = 2 ] && [[ $rp_err == *"run-all: --affected needs python3 to select suites, and python3 cannot run: $rp_why"* ]] \
      && ! grep -qE '^(PASS|FAIL|SKIP)  |^affected mode:|^run-all: [0-9]+ checks' <<<"$rp_out"$'\n'"$rp_err" \
      && [ -z "$(ls -A "$RP/state")" ]; then
    rp_ok "run-all --affected with a $kind python3 exits 2 naming the reason ($rp_why), runs no suite and takes no lock or slot"
  else rp_no "run-all --affected with a $kind python3: rc=$rp_rc (want 2), state: $(ls -A "$RP/state" | head -c 100)" "$rp_out"$'\n'"$rp_err"; fi
done
# without --affected run-all never probes: the stub may break what it runs, but never as the --affected exit 2
rp_out=$(cd "$ROOT" && PATH="$(path_entry "$RP/stub"):$PATH" RPG_FACTORY_STATE_DIR="$RP/state" bash tests/run-all.sh --list-suites 2>&1); rp_rc=$?
if [ "$rp_rc" != 2 ] && [[ $rp_out != *"needs python3"* ]]; then rp_ok "run-all --list-suites with the stub python3 does not probe (rc=$rp_rc, not the probe's 2)"
else rp_no "run-all --list-suites with the stub python3 probed: rc=$rp_rc" "$rp_out"; fi

# Timings: run-all sourced (no checks of its own, like tests/run-all-parallel.test.sh) on stand-in suites - one passing
# (a case subset), one failing (exit ZZ_FAIL_RC), one graded by a runp handler, and a syntax line that is not timed -
# at -j 1 and -j 2, then runall_finish, which writes <STATE>/run-all/timings.json. No assertion reads a wall time:
# seconds are only checked to be integers >= 0, and the [Ns] of the result lines is removed before comparing.
RT="$RP/timings"; mkdir -p "$RT/fix/tests"
printf '#!/usr/bin/env bash\necho pass-out\n' > "$RT/fix/tests/zz-pass.sh"
printf '#!/usr/bin/env bash\necho fail-out\nexit "${ZZ_FAIL_RC:-3}"\n' > "$RT/fix/tests/zz-fail.sh"
printf '#!/usr/bin/env bash\necho post-out\n' > "$RT/fix/tests/zz-post.sh"
printf '#!/usr/bin/env bash\necho ran >> "$ZZ_LOG"\n' > "$RT/fix/tests/zz-reuse.sh"
cat > "$RT/plan.sh" <<'PLAN'
fixture=$1; state=$2; shift 2
. "$ROOT_UNDER_TEST/tests/run-all.sh" "$@"
ROOT=$fixture; cd "$ROOT" || exit 1
STATE=$state; HEAD_SHA=fixture-head; full_run=false
CASE_SUITES=(tests/zz-pass.sh); CASE_LISTS=(alpha)
zz_post() { if [ "$1" -eq 0 ] && grep -q post-out <<<"$2"; then _ok "graded by zz_post"; else _bad "graded by zz_post" "$2"; fi; }
if [ -n "${ZZ_REUSE_HASH:-}" ]; then   # a recorded suite PASS: reused, so never run and never timed
  HASH_SUITES=(tests/zz-reuse.sh); HASHES=("$ZZ_REUSE_HASH")
  suite_cache_file tests/zz-reuse.sh && mkdir -p "${cache_file%/*}" && echo PASS > "$cache_file"
  run reused bash tests/zz-reuse.sh
fi
run pass bash tests/zz-pass.sh
run fails bash tests/zz-fail.sh
runp graded zz_post bash tests/zz-post.sh
run "bash -n: tests/zz-fail.sh" bash -n tests/zz-fail.sh
drain
runall_finish
echo "counts $pass $fail $skip"
[ "$pass" -gt 0 ] && [ "$fail" -eq 0 ]
PLAN
# check.py <timings.json> <want JSON>: want maps each suite to [rc, cases] (a line this run wrote) or to the exact
# object (a line it must keep); exactly those suites, one valid JSON line each, sorted, LF only
cat > "$RT/check.py" <<'PY'
import json, sys
path, want = sys.argv[1], json.loads(sys.argv[2])
with open(path, encoding='utf-8', newline='') as f:
    text = f.read()
assert text.endswith('\n') and '\r' not in text, repr(text[-120:])
rows = [json.loads(line) for line in text.split('\n')[:-1]]
assert [r['suite'] for r in rows] == sorted(want), ([r['suite'] for r in rows], sorted(want))
for r in rows:
    w = want[r['suite']]
    if isinstance(w, dict):
        assert r == w, (r, w)
        continue
    assert set(r) == {'suite', 'seconds', 'rc', 'cases', 'head', 'date'}, r
    assert type(r['seconds']) is int and r['seconds'] >= 0, r
    assert r['rc'] == w[0] and r['cases'] == w[1] and r['head'] == 'fixture-head', (r, w)
    assert isinstance(r['date'], str) and r['date'], r
PY
# rp_plan <state> <jobs> [VAR=value...]: RP_OUT (the [Ns] times removed) and RP_RC of the stand-in plan
rp_plan() {
  local st="$1" j="$2"; shift 2
  RP_OUT=$(env "$@" ROOT_UNDER_TEST="$ROOT" ZZ_LOG="$RT/ran" bash "$RT/plan.sh" "$RT/fix" "$st" -j "$j" 2>&1); RP_RC=$?
  RP_OUT=$(sed -E 's/ \[[0-9]+s\]$//' <<<"$RP_OUT")
}
rp_check() { # <name> <timings.json> <want JSON>
  local o; if o=$(python3 -B "$RT/check.py" "$2" "$3" 2>&1); then rp_ok "$1"; else rp_no "$1" "$o$(printf '\n'; cat "$2" 2>/dev/null)"; fi
}
rp_want="PASS  pass (cases alpha)
FAIL  fails
      fail-out
PASS  graded by zz_post
PASS  bash -n: tests/zz-fail.sh
counts 3 1 0"
OTHER='{"suite": "tests/other.sh", "seconds": 7, "rc": 0, "cases": null, "head": "old", "date": "2026-01-01T00:00:00Z"}'
S1="$RT/state"; mkdir -p "$S1/run-all"
printf '%s\nnot json\n' "$OTHER" > "$S1/run-all/timings.json"
rp_plan "$S1" 1
if [ "$RP_RC" = 1 ] && [ "$RP_OUT" = "$rp_want" ]; then rp_ok "timings -j 1: result lines, counts (3 1 0) and exit status 1 as without timings"
else rp_no "timings -j 1: rc=$RP_RC" "$(diff <(echo "$rp_want") <(echo "$RP_OUT"))"; fi
rp_check "timings -j 1: one JSON line per suite that ran (seconds >= 0, rc, cases), the other suite's line kept, a malformed line dropped" \
  "$S1/run-all/timings.json" "{\"tests/other.sh\": $OTHER, \"tests/zz-fail.sh\": [3, null], \"tests/zz-pass.sh\": [0, \"alpha\"], \"tests/zz-post.sh\": [0, null]}"
[ "$(ls -A "$S1/run-all")" = timings.json ] && rp_ok "timings: the state dir's run-all/ holds only timings.json (no temp file, no suite record)" \
  || rp_no "timings: run-all/ holds $(ls -A "$S1/run-all" | tr '\n' ' ')"
# a second run (-j 2) replaces the lines of the suites it ran (zz-fail now exits 4) and adds none
rp_plan "$S1" 2 ZZ_FAIL_RC=4
if [ "$RP_RC" = 1 ] && [ "$RP_OUT" = "$rp_want" ]; then rp_ok "timings -j 2: the same lines, counts and exit status as -j 1"
else rp_no "timings -j 2: rc=$RP_RC" "$(diff <(echo "$rp_want") <(echo "$RP_OUT"))"; fi
rp_check "timings -j 2: a suite run again replaces its line (rc 3 -> 4) instead of adding one; the other suite's line stays" \
  "$S1/run-all/timings.json" "{\"tests/other.sh\": $OTHER, \"tests/zz-fail.sh\": [4, null], \"tests/zz-pass.sh\": [0, \"alpha\"], \"tests/zz-post.sh\": [0, null]}"
# an unwritable state dir (its parent is a file) and no state dir at all: the same lines, counts and exit status
echo blocker > "$RT/blocker"
for j in 1 2; do
  for st in "$RT/blocker/state" ""; do
    rp_plan "$st" "$j"
    if [ "$RP_RC" = 1 ] && [ "$RP_OUT" = "$rp_want" ]; then rp_ok "timings -j $j, state '${st:+unwritable}': result lines, counts and exit status unchanged, no timings error shown"
    else rp_no "timings -j $j, state '$st': rc=$RP_RC" "$(diff <(echo "$rp_want") <(echo "$RP_OUT"))"; fi
  done
done
[ "$(cat "$RT/blocker")" = blocker ] && rp_ok "timings: an unwritable state dir is left as it was" || rp_no "timings: the blocker file changed"
# suite reuse is unchanged: a recorded PASS is reused (the suite does not run) and gets no timings line
rp_hash=$(printf '%064d' 0 | tr 0 a)
rm -f "$RT/ran"; rp_plan "$S1" 2 ZZ_REUSE_HASH="$rp_hash"
if [ "$RP_RC" = 1 ] && [ "$RP_OUT" = "PASS  reused (reused tests/zz-reuse.sh inputs $rp_hash)"$'\n'"${rp_want%counts*}counts 4 1 0" ] && [ ! -e "$RT/ran" ]; then
  rp_ok "timings: a reused suite still passes from its record without running"
else rp_no "timings reuse: rc=$RP_RC, ran: $(cat "$RT/ran" 2>/dev/null)" "$RP_OUT"; fi
rp_check "timings: a reused suite gets no line; the suites that ran replace theirs" \
  "$S1/run-all/timings.json" "{\"tests/other.sh\": $OTHER, \"tests/zz-fail.sh\": [3, null], \"tests/zz-pass.sh\": [0, \"alpha\"], \"tests/zz-post.sh\": [0, null]}"
[ ! -e "$S1/locks/run-all-timings" ] && rp_ok "timings: the lock dir locks/run-all-timings is gone after every write" \
  || rp_no "timings: the lock dir is left behind: $(ls -A "$S1/locks/run-all-timings" 2>&1 | tr '\n' ' ')"

# Concurrent writers serialize on <STATE>/locks/run-all-timings. writer.sh <state> <suite secs rc cases>...: one
# timings_write of run-all sourced. The test-only barrier RUNALL_TIMINGS_BARRIER orders it without timing: writer A
# holds the lock after its read (read.<pid>) until go exists; writer B starts then and must find the lock held
# (waiting.<pid>). Without the lock B would write first and A's stale snapshot would drop B's row. Waits are bounded
# polls on file existence (600 x 0.1 s), never an assertion on elapsed time.
cat > "$RT/writer.sh" <<'W'
state=$1; shift; rows=("$@"); set --
. "$ROOT_UNDER_TEST/tests/run-all.sh"
STATE=$state; HEAD_SHA=fixture-head; TIMINGS=("${rows[@]}")
timings_write
W
rp_write() { ROOT_UNDER_TEST="$ROOT" bash "$RT/writer.sh" "$@"; }
rp_waitfor() { # <path glob>: 0 once a file matches it, 1 after the bounded poll
  local i; for ((i = 0; i < 600; i++)); do compgen -G "$1" > /dev/null && return 0; sleep 0.1; done; return 1
}
S2="$RT/state2"; RB="$RT/barrier"; mkdir -p "$S2" "$RB"
RUNALL_TIMINGS_BARRIER="$RB" rp_write "$S2" tests/zz-a.sh 5 0 "" & rp_a=$!
rp_b=""; rp_seen="A never read"
if rp_waitfor "$RB/read.*"; then
  RUNALL_TIMINGS_BARRIER="$RB" rp_write "$S2" tests/zz-b.sh 6 1 beta & rp_b=$!
  if rp_waitfor "$RB/waiting.*"; then rp_seen=""; else rp_seen="B never found the lock held"; fi
fi
rp_reads=$(compgen -G "$RB/read.*" | wc -l | tr -d ' ')
touch "$RB/go"; wait "$rp_a"; [ -z "$rp_b" ] || wait "$rp_b"
if [ -z "$rp_seen" ] && [ "$rp_reads" = 1 ]; then rp_ok "timings lock: writer B waited while writer A held the lock after its read"
else rp_no "timings lock barrier: ${rp_seen:-$rp_reads writers read before go (want 1)}" "$(ls -A "$RB" | tr '\n' ' ')"; fi
rp_check "timings lock: two concurrent writers keep both runs' rows (A's snapshot does not drop B's line)" \
  "$S2/run-all/timings.json" '{"tests/zz-a.sh": [0, null], "tests/zz-b.sh": [1, "beta"]}'
[ ! -e "$S2/locks/run-all-timings" ] && rp_ok "timings lock: released after both writes" \
  || rp_no "timings lock: left behind after both writes: $(ls -A "$S2/locks/run-all-timings" 2>&1 | tr '\n' ' ')"
# a stale lock is taken over once and the write lands: one held by a dead pid (a python3 that has exited), one older
# than 60 s with no pid file
S3="$RT/state3"; mkdir -p "$S3/locks/run-all-timings"
python3 -B -c 'import os; print(os.getpid())' | tr -d '\r' > "$S3/locks/run-all-timings/pid"
rp_write "$S3" tests/zz-a.sh 2 0 ""
rp_check "timings lock: a lock dir whose pid is dead is taken over and the write lands" \
  "$S3/run-all/timings.json" '{"tests/zz-a.sh": [0, null]}'
[ ! -e "$S3/locks/run-all-timings" ] && rp_ok "timings lock: the taken-over lock is released after the write" \
  || rp_no "timings lock: the taken-over lock is left: $(ls -A "$S3/locks/run-all-timings" 2>&1 | tr '\n' ' ')"
mkdir -p "$S3/locks/run-all-timings"
python3 -B -c 'import os, sys, time; t = time.time() - 120; os.utime(sys.argv[1], (t, t))' "$S3/locks/run-all-timings"
rp_write "$S3" tests/zz-b.sh 3 0 ""
rp_check "timings lock: a lock dir older than 60 s without a pid is taken over and the write lands" \
  "$S3/run-all/timings.json" '{"tests/zz-a.sh": [0, null], "tests/zz-b.sh": [0, null]}'
[ ! -e "$S3/locks/run-all-timings" ] && rp_ok "timings lock: the aged lock is released after the write" \
  || rp_no "timings lock: the aged lock is left: $(ls -A "$S3/locks/run-all-timings" 2>&1 | tr '\n' ' ')"
# a lock held by a live process: the run waits the bounded 10 s, skips the write and keeps its lines, counts and exit
# status; the holder's lock and the timings file are left as they were. The holder is a python3 that writes its pid and
# exits once <stop> exists (bounded), so no process is killed.
S4="$RT/state4"; mkdir -p "$S4/locks"
python3 -B -c 'import os, sys, time
os.mkdir(sys.argv[1])
with open(os.path.join(sys.argv[1], "pid"), "w") as f: f.write(f"{os.getpid()}\n")
open(sys.argv[2], "w").close()
for _ in range(1800):
    if os.path.exists(sys.argv[3]): break
    time.sleep(0.1)' "$S4/locks/run-all-timings" "$RT/holder.up" "$RT/holder.stop" & rp_h=$!
if rp_waitfor "$RT/holder.up"; then
  rp_held=$(cat "$S4/locks/run-all-timings/pid")
  rp_plan "$S4" 1
  if [ "$RP_RC" = 1 ] && [ "$RP_OUT" = "$rp_want" ] && [ ! -e "$S4/run-all/timings.json" ] \
      && [ "$(cat "$S4/locks/run-all-timings/pid" 2>/dev/null)" = "$rp_held" ]; then
    rp_ok "timings lock: a lock held by a live process skips the write after the bounded wait; lines, counts and exit status unchanged, the holder's lock kept"
  else rp_no "timings lock held: rc=$RP_RC, timings: $(ls -A "$S4/run-all" 2>&1 | tr '\n' ' '), pid: $(cat "$S4/locks/run-all-timings/pid" 2>&1)" \
    "$(diff <(echo "$rp_want") <(echo "$RP_OUT"))"; fi
else rp_no "timings lock held: the holder never started"; fi
touch "$RT/holder.stop"; wait "$rp_h"
case_end runall-preflight
fi

if has_case context-cost; then
case_start
echo "-- context and cost: session context against handoff_at, the Context line of status and orca-wait, cost per task"
# Synthetic transcripts only (tests/fixtures/context-usage, its README holds the expected numbers): a temp copy is the
# Claude config dir and the Codex home, never the home directory of this machine. Git keeps no mtimes, so the order the
# newest-session rule sees is set with touch -d. The placeholder cwd is the drive form C:/rpgf-fixture/demo-project.
# The suite runs inside agent sessions: their own session id (CLAUDE_CODE_SESSION_ID, CODEX_THREAD_ID,
# CODEX_SESSION_ID) would pick a transcript in the current directory, so no case sees the runner's id; the cases that
# test the id set it themselves.
unset CLAUDE_CODE_SESSION_ID CODEX_THREAD_ID CODEX_SESSION_ID
CU="$TMP/cu"; mkdir -p "$CU"; cp -R "$ROOT/tests/fixtures/context-usage/." "$CU/"
export CLAUDE_CONFIG_DIR="$CU/claude" CODEX_HOME="$CU/codex"
FX="C:/rpgf-fixture/demo-project"; CPD="$CU/claude/projects/C--rpgf-fixture-demo-project"
OLD=11111111-1111-4111-8111-111111111111.jsonl; NEW=22222222-2222-4222-8222-222222222222.jsonl
CXD="$CU/codex/sessions/2026/11/30"
ROLL="$CXD/rollout-2026-11-30T10-00-00-0000fixt-0000-4000-8000-000000000001.jsonl"
ROLL2="$CXD/rollout-2026-11-30T09-00-00-0000fixt-0000-4000-8000-000000000002.jsonl"
touch -d '2026-11-30 08:00:00' "$CPD/$OLD"; touch -d '2026-11-30 09:00:00' "$ROLL"; touch -d '2026-11-30 10:00:00' "$CPD/$NEW"
expect "context: the newest Claude session's last turn (input + cache read + cache write) against handoff_at" 0 \
  "^context: 26502 tokens / handoff_at 200000$" context --cwd "$FX"
refute "context: under handoff_at there is no HANDOFF" "HANDOFF" context --cwd "$FX"
refute "context: no message text of the Claude transcript" "SECRET-FIXTURE-TEXT" context --cwd "$FX"
expect "context --transcript: that file's last turn (the older session)" 0 "^context: 1305 tokens / handoff_at 200000$" \
  context --transcript "$CPD/$OLD"
expect "context --transcript: a subagent transcript (sidechain records only) counts its own last turn" 0 \
  "^context: 1104 tokens / handoff_at 200000$" context --transcript "$CPD/${NEW%.jsonl}/subagents/agent-fixture01.jsonl"
printf '%s\n' '{"$comment": "context-cost case", "lead": {"handoffAt": 26502}}' > "$TMP/cc-routing-at.json"
printf '%s\n' '{"lead": {"handoffAt": 26503}}' > "$TMP/cc-routing-above.json"
printf '%s\n' '{"lead": {"handoff_at": 1000}}' > "$TMP/cc-policy-low.json"
RPG_FACTORY_ROUTING="$TMP/cc-routing-at.json" expect "context: HANDOFF at handoff_at (personal routing file lead.handoffAt)" 0 \
  "^context: 26502 tokens / handoff_at 26502  HANDOFF$" context --cwd "$FX"
RPG_FACTORY_MODEL_POLICY="$TMP/cc-policy-low.json" expect "context: HANDOFF over handoff_at (personal override lead.handoff_at)" 0 \
  "^context: 26502 tokens / handoff_at 1000  HANDOFF$" context --cwd "$FX"
RPG_FACTORY_ROUTING="$TMP/cc-routing-above.json" expect "context: one token under handoff_at is no HANDOFF" 0 \
  "^context: 26502 tokens / handoff_at 26503$" context --cwd "$FX"
expect "context: UNKNOWN with the reason when the cwd has no transcript" 0 \
  "^context: UNKNOWN / handoff_at 200000 \(no transcript for .*nothing-here\)$" context --cwd C:/rpgf-fixture/nothing-here
expect "context: UNKNOWN for a --transcript in an unrecognised format" 0 \
  "^context: UNKNOWN / handoff_at 200000 \(format not recognised: .*unrecognised\.jsonl\)$" context --transcript "$CU/unrecognised.jsonl"
refute "context: no line of an unrecognised transcript is printed" "SECRET-FIXTURE-TEXT" context --transcript "$CU/unrecognised.jsonl"
expect "context: UNKNOWN for a --transcript that does not exist" 0 \
  "^context: UNKNOWN / handoff_at 200000 \(no transcript for .*missing\.jsonl\)$" context --transcript "$CU/missing.jsonl"
# the Codex rollout of this cwd (recorded as c:\RPGF-Fixture\demo-project) becomes the newest session; the rollout of
# another cwd is newer still and never counts (it would say 9000)
touch -d '2026-11-30 11:00:00' "$ROLL"; touch -d '2026-11-30 12:00:00' "$ROLL2"
expect "context: a newer Codex rollout whose recorded cwd matches (case and slashes differ) is the session" 0 \
  "^context: 2100 tokens / handoff_at 200000$" context --cwd "$FX"
refute "context: no message text of the Codex rollout" "SECRET-FIXTURE-TEXT" context --cwd "$FX"
# the session's own id: context(session_id=...) picks that session's transcript over the newest one (a shared task
# worktree holds the transcripts of the lead and its workers in one project directory)
cc_sid() { python3 -B -c 'import sys; sys.path.insert(0, sys.argv[1]); import context_usage as c
r = c.context(cwd=sys.argv[2], session_id=sys.argv[3]); print(r["tokens"], r["source"])' "$ROOT/scripts/lib" "$@"; }
cc_check() {  # cc_check <name> <want> <session id>: the tokens and source of context(cwd=FX, session_id=id)
  local got; got=$(cc_sid "$FX" "$3" 2>&1)
  if [ "$got" = "$2" ]; then pass=$((pass + 1)); echo "PASS  $1"
  else fail=$((fail + 1)); echo "FAIL  $1 (got '$got', want '$2')"; fi
}
cc_check "context(session_id): the older Claude session by its id, not the newer Codex rollout" "1305 claude"   11111111-1111-4111-8111-111111111111
touch -d '2026-11-30 13:00:00' "$CPD/$NEW"
cc_check "context(session_id): a Codex rollout by its session_meta id, not the newer Claude session" "2100 codex"   0000fixt-0000-4000-8000-000000000001
cc_check "context(session_id): an id without a transcript falls back to the newest session" "26502 claude"   no-such-session
cc_check "context(session_id): an id that is not a file name never names a path" "26502 claude"   ../11111111-1111-4111-8111-111111111111
touch -d '2026-11-30 10:00:00' "$CPD/$NEW"
CLAUDE_CODE_SESSION_ID=11111111-1111-4111-8111-111111111111 expect   "context --cwd: the caller's own session id applies only to its own directory, not to another --cwd" 0   "^context: 2100 tokens / handoff_at 200000$" context --cwd "$FX"
# a plan: the run lead's checkout (holds plan.json) and one task worktree; the lead's Claude project directory gets the
# three Claude transcripts, the task worktree a Codex rollout whose recorded cwd is that worktree
CCL="$TMP/cc-lead"; CCR="$TMP/cc-repo"; CCT="$TMP/cc-t1"
for d in "$CCL" "$CCR"; do git init -q -b develop "$d"; echo base > "$d/README.md"; gi "$d" add -A; gi "$d" commit -qm base; done
git -C "$CCR" worktree add -q -b feat/cc-t1 "$CCT" develop 2>/dev/null
CCP="$CCL/plan.json"
printf '%s\n' "{\"schema\":\"rpg-factory.pipeline-plan/1\",\"id\":\"cc\",\"title\":\"t\",\"topic\":\"feat/cc\",\"repos\":{\"srv\":{\"path\":\"$CCR\",\"base\":\"develop\"}},\"tasks\":[{\"id\":\"t1\",\"repo\":\"srv\",\"objective\":\"o\",\"paths\":[\"a/\"],\"acceptance\":[\"a\"]}]}" > "$CCP"
# cc_pdir [dir]: the Claude project directory context_usage derives for dir (none: the current directory, as a process
# started there sees it). The lead's transcripts go to both spellings (git's toplevel for cost, the process cwd for the
# Context line), which are one directory wherever the two spellings agree.
cc_pdir() { python3 -B -c 'import sys; sys.path.insert(0, sys.argv[1]); import context_usage as c
print(c.claude_project_dir(sys.argv[2] if len(sys.argv) > 2 else None))' "$ROOT/scripts/lib" "$@"; }
for pd in "$(cc_pdir "$(git -C "$CCL" rev-parse --show-toplevel)")" "$(cd "$CCL" && cc_pdir)"; do
  mkdir -p "$pd"; cp -R "$CPD/." "$pd/"; touch -d '2026-11-30 08:00:00' "$pd/$OLD"; touch -d '2026-11-30 10:00:00' "$pd/$NEW"
done
python3 -B -c 'import json, sys
src, dst, cwd = sys.argv[1:4]
lines = open(src, encoding="utf-8").read().splitlines(True)
first = json.loads(lines[0]); first["payload"]["cwd"] = cwd
open(dst, "w", encoding="utf-8", newline="\n").write(json.dumps(first) + "\n" + "".join(lines[1:]))' \
  "$ROLL" "$CXD/rollout-2026-11-30T12-00-00-0000fixt-0000-4000-8000-000000000003.jsonl" "$(git -C "$CCT" rev-parse --show-toplevel)"
ccwd="$PWD"; cd "$CCL" || exit 1
expect "status: a Context line for the run lead's checkout (the current directory)" 0 \
  "^Context: context: 26502 tokens / handoff_at 200000$" status "$CCP"
refute "status: no message text in the Context line" "SECRET-FIXTURE-TEXT" status "$CCP"
CLAUDE_CODE_SESSION_ID=11111111-1111-4111-8111-111111111111 expect   "status: the Context line reads the caller's own session (CLAUDE_CODE_SESSION_ID), not the newest transcript" 0   "^Context: context: 1305 tokens / handoff_at 200000$" status "$CCP"
CLAUDE_CODE_SESSION_ID=11111111-1111-4111-8111-111111111111 expect   "context: without --cwd the caller's own session (CLAUDE_CODE_SESSION_ID)" 0   "^context: 1305 tokens / handoff_at 200000$" context
CLAUDE_CODE_SESSION_ID=no-such-session expect "context: an own session id without a transcript falls back to the newest" 0   "^context: 26502 tokens / handoff_at 200000$" context
python3 -B "$P" status --json "$CCP" > "$TMP/cc-status.json" 2> "$TMP/cc-status.err"
if jq -e '.plan == "cc"' "$TMP/cc-status.json" >/dev/null && ! grep -q 'Context' "$TMP/cc-status.json" \
    && ! grep -q 'Context' "$TMP/cc-status.err" \
    && python3 -B "$P" status --json "$CCP" 2>&1 | jq -e '.plan == "cc"' >/dev/null
then pass=$((pass + 1)); echo "PASS  status --json: no Context line on stdout or stderr (2>&1 still parses as JSON)"
else fail=$((fail + 1)); echo "FAIL  status --json Context line"; head -c 600 "$TMP/cc-status.err"; fi
# a fake `orca` first on PATH: `worktree list` lists $CC_ORCA_PATH, anything else fails
CB="$TMP/ccbin"; mkdir -p "$CB"
cat > "$CB/fake_orca.py" <<'PY'
import json, os, sys
if sys.argv[1:3] == ["worktree", "list"]:
    rows = [{"id": "r::cc", "path": os.environ["CC_ORCA_PATH"], "parentWorktreeId": None}]
    print(json.dumps({"ok": True, "result": {"worktrees": rows}})); sys.exit(0)
print("error: unexpected call", file=sys.stderr); sys.exit(1)
PY
CCPY=$(python3 -c 'import sys; print(sys.executable)')
if [ -n "$RPGF_WINDOWS" ]; then printf '@"%s" "%%~dp0fake_orca.py" %%*\r\n' "$CCPY" > "$CB/orca.cmd"
else printf '#!/bin/sh\nexec "%s" "$(dirname "$0")/fake_orca.py" "$@"\n' "$CCPY" > "$CB/orca"; chmod +x "$CB/orca"; fi
ccpath="$(path_entry "$CB"):$PATH"
CC_ORCA_PATH="$CCT" PATH="$ccpath" expect "orca-wait: listed, then the Context line of the current directory" 0 \
  "^Context: context: 26502 tokens / handoff_at 200000$" orca-wait --worktree "$CCT" --interval 0
CC_ORCA_PATH="$CCT" PATH="$ccpath" expect "orca-wait: the listed line is still printed" 0 "^orca-wait: [^ ]*cc-t1 is listed by Orca$" \
  orca-wait --worktree "$CCT" --interval 0
CC_ORCA_PATH="$CCT" PATH="$ccpath" refute "orca-wait: no message text in the Context line" "SECRET-FIXTURE-TEXT" \
  orca-wait --worktree "$CCT" --interval 0
CC_ORCA_PATH="$CCT" PATH="$ccpath" expect "orca-wait: the Context line after the timeout too (exit 1)" 1 \
  "^Context: context: 26502 tokens / handoff_at 200000$" orca-wait --worktree "$CCT-none" --interval 0 --timeout 0
cd "$ccwd" || exit 1
# cost without prices: every model as weighted tokens by the registry token_weights (in 1, cached 0.1, write 1.25, out 5)
expect "cost: the header names the token_weights and that no price applies" 0 \
  '^cost: plan cc: since: all transcripts \(plan file not committed\); no price date; models without a price are shown as weighted tokens by token_weights \(in=1 cached=0\.1 write=1\.25 out=5\)$' cost "$CCP"
expect "cost: the run lead's sonnet as weighted tokens without a price" 0 \
  '^cost: run lead claude-sonnet-5-5 in=5 cached=45000 write=6500 out=1000 -> 17630 weighted tokens \(no price\)$' cost "$CCP"
expect "cost: haiku summed over the session and its subagent transcript" 0 \
  '^cost: run lead claude-haiku-5-5 in=11 cached=900 write=300 out=69 -> 821 weighted tokens \(no price\)$' cost "$CCP"
expect "cost: the task worktree's Codex rollout counts for the task, first model" 0 \
  '^cost: t1 gpt-fixture-a in=1600 cached=900 write=0 out=150 -> 2440 weighted tokens \(no price\)$' cost "$CCP"
expect "cost: the task worktree's Codex rollout, the model after the switch" 0 \
  '^cost: t1 gpt-fixture-b in=600 cached=1400 write=100 out=80 -> 1265 weighted tokens \(no price\)$' cost "$CCP"
expect "cost: a per-model total line" 0 \
  '^cost: total claude-opus-5-5 in=15 cached=2200 write=300 out=80 -> 1010 weighted tokens \(no price\)$' cost "$CCP"
expect "cost: the total without prices is weighted tokens only" 0 '^cost: total \$0\.00 \+ 23166 weighted tokens$' cost "$CCP"
refute "cost: no message text" "SECRET-FIXTURE-TEXT" cost "$CCP"
# cost with a price for one model (personal override): USD for it, weighted tokens for the others
printf '%s\n' '{"prices": {"as_of": "2026-11-30", "claude-sonnet-5-5": {"in": 3, "cached": 0.3, "write": 3.75, "out": 15}}}' > "$TMP/cc-prices.json"
RPG_FACTORY_MODEL_POLICY="$TMP/cc-prices.json" expect "cost with prices: the header names the price date" 0 \
  '^cost: plan cc: since: all transcripts \(plan file not committed\); prices as of 2026-11-30; models without a price are shown as weighted tokens' cost "$CCP"
RPG_FACTORY_MODEL_POLICY="$TMP/cc-prices.json" expect "cost with prices: USD for the priced model" 0 \
  '^cost: run lead claude-sonnet-5-5 in=5 cached=45000 write=6500 out=1000 -> \$0\.05$' cost "$CCP"
RPG_FACTORY_MODEL_POLICY="$TMP/cc-prices.json" expect "cost with prices: an unpriced model stays weighted tokens, labelled so" 0 \
  '^cost: run lead claude-opus-5-5 in=15 cached=2200 write=300 out=80 -> 1010 weighted tokens \(no price\)$' cost "$CCP"
RPG_FACTORY_MODEL_POLICY="$TMP/cc-prices.json" expect "cost with prices: the total is USD plus the remaining weighted tokens" 0 \
  '^cost: total \$0\.05 \+ 5536 weighted tokens$' cost "$CCP"
RPG_FACTORY_MODEL_POLICY="$TMP/cc-prices.json" python3 -B "$P" cost --json "$CCP" > "$TMP/cc-cost.json" 2> "$TMP/cc-cost.err"
if jq -e '(.models["claude-sonnet-5-5"].usd * 1000000 | round) == 52890 and .models["claude-sonnet-5-5"].weighted == null
          and .tasks.t1["gpt-fixture-a"].weighted == 2440 and .tasks["run lead"]["claude-haiku-5-5"].in == 11
          and .as_of == "2026-11-30" and .since == null and (.total.weighted | round) == 5536' "$TMP/cc-cost.json" >/dev/null \
    && ! grep -q 'SECRET-FIXTURE-TEXT' "$TMP/cc-cost.json" "$TMP/cc-cost.err"
then pass=$((pass + 1)); echo "PASS  cost --json: usd for the priced model, weighted for the others, per task and in total, no message text"
else fail=$((fail + 1)); echo "FAIL  cost --json"; head -c 1500 "$TMP/cc-cost.json"; head -c 300 "$TMP/cc-cost.err"; fi
# usage(path, since): a record stamped before since is skipped, one at or after it and one without a timestamp count;
# a Codex turn before since still moves the running total (its delta is not counted again later)
cc_since() { python3 -B -c 'import sys, json; sys.path.insert(0, sys.argv[1]); import context_usage as c
since = c.parse_time(sys.argv[3]) if sys.argv[3] != "-" else None
print(json.dumps(c.usage(sys.argv[2], since), sort_keys=True))' "$ROOT/scripts/lib" "$@"; }
CCS="$TMP/cc-since"; mkdir -p "$CCS"
cat > "$CCS/claude.jsonl" <<'JSONL'
{"type":"user","timestamp":"2026-11-29T23:00:00.000Z","message":{"role":"user","content":"SECRET-FIXTURE-TEXT"}}
{"type":"assistant","timestamp":"2026-11-29T23:00:01.000Z","requestId":"r1","message":{"id":"m1","role":"assistant","model":"claude-since","usage":{"input_tokens":1,"cache_read_input_tokens":10,"cache_creation_input_tokens":100,"output_tokens":1000}}}
{"type":"assistant","timestamp":"2026-11-30T01:00:00.000+01:00","requestId":"r2","message":{"id":"m2","role":"assistant","model":"claude-since","usage":{"input_tokens":2,"cache_read_input_tokens":20,"cache_creation_input_tokens":200,"output_tokens":2000}}}
{"type":"assistant","timestamp":"2026-11-30T09:00:00.123456789Z","requestId":"r3","message":{"id":"m3","role":"assistant","model":"claude-since","usage":{"input_tokens":4,"cache_read_input_tokens":40,"cache_creation_input_tokens":400,"output_tokens":4000}}}
{"type":"assistant","requestId":"r4","message":{"id":"m4","role":"assistant","model":"claude-since","usage":{"input_tokens":8,"cache_read_input_tokens":80,"cache_creation_input_tokens":800,"output_tokens":8000}}}
JSONL
cat > "$CCS/codex.jsonl" <<'JSONL'
{"timestamp":"2026-11-29T22:00:00.000Z","type":"session_meta","payload":{"id":"0000fixt-0000-4000-8000-0000000000ss","cwd":"C:/rpgf-fixture/since"}}
{"timestamp":"2026-11-29T22:00:01.000Z","type":"turn_context","payload":{"model":"gpt-since"}}
{"timestamp":"2026-11-29T23:00:00.000Z","type":"event_msg","payload":{"type":"token_count","info":{"total_token_usage":{"input_tokens":100,"cached_input_tokens":40,"output_tokens":10},"last_token_usage":{"input_tokens":100,"cached_input_tokens":40,"output_tokens":10}}}}
{"timestamp":"2026-11-30T09:00:00.000Z","type":"event_msg","payload":{"type":"token_count","info":{"total_token_usage":{"input_tokens":250,"cached_input_tokens":100,"output_tokens":30},"last_token_usage":{"input_tokens":150,"cached_input_tokens":60,"output_tokens":20}}}}
JSONL
cc_since_check() {  # cc_since_check <name> <want json> <file> <since or ->
  local got; got=$(cc_since "$CCS/$3" "$4" 2>&1)
  if [ "$got" = "$2" ]; then pass=$((pass + 1)); echo "PASS  $1"
  else fail=$((fail + 1)); echo "FAIL  $1 (got '$got', want '$2')"; fi
}
cc_since_check "usage(since=None): every Claude record counts" \
  '{"claude-since": {"cached": 150, "in": 15, "out": 15000, "write": 1500}}' claude.jsonl -
cc_since_check "usage(since): Claude records before since are skipped (offsets compared in UTC; no timestamp counts)" \
  '{"claude-since": {"cached": 140, "in": 14, "out": 14000, "write": 1400}}' claude.jsonl 2026-11-30T00:00:00Z
cc_since_check "usage(since=None): every Codex turn counts" \
  '{"gpt-since": {"cached": 100, "in": 150, "out": 30, "write": 0}}' codex.jsonl -
cc_since_check "usage(since): a Codex turn before since is skipped, the later delta counts once" \
  '{"gpt-since": {"cached": 60, "in": 90, "out": 20, "write": 0}}' codex.jsonl 2026-11-30T00:00:00+00:00
# cost: since = the plan file's first commit (committed at 2026-11-30T00:00:00Z); the stamped Claude transcript in the
# lead's project directory counts only from there (m2 at the commit time, m3, m4 without a timestamp), the fixture
# transcripts carry no timestamp and count whole
for pd in "$(cc_pdir "$(git -C "$CCL" rev-parse --show-toplevel)")" "$(cd "$CCL" && cc_pdir)"; do
  cp "$CCS/claude.jsonl" "$pd/33333333-3333-4333-8333-333333333333.jsonl"
done
CCQ="$CCL/cc-q.json"; sed 's/"id":"cc"/"id":"cq"/' "$CCP" > "$CCQ"
gi "$CCL" add cc-q.json
GIT_COMMITTER_DATE="2026-11-30T00:00:00+00:00" GIT_AUTHOR_DATE="2026-11-30T00:00:00+00:00" gi "$CCL" commit -qm "plan cq"
CCQT=$(git -C "$CCL" log --diff-filter=A --format=%cI -- cc-q.json | tail -n 1)
expect "cost: the header names the plan file's first commit as the window" 0 \
  '^cost: plan cq: since 2026-11-30T00:00:00(Z|\+00:00); no price date' cost "$CCQ"
expect "cost: records before the plan file's first commit do not count" 0 \
  "^cost: run lead claude-since in=14 cached=140 write=1400 out=14000 " cost "$CCQ"
expect "cost: records without a timestamp still count" 0 \
  "^cost: run lead claude-sonnet-5-5 in=5 cached=45000 write=6500 out=1000 " cost "$CCQ"
python3 -B "$P" cost --json "$CCQ" > "$TMP/cc-cost-q.json" 2>/dev/null
if jq -e --arg t "$CCQT" '.since == $t and .tasks["run lead"]["claude-since"].in == 14' "$TMP/cc-cost-q.json" >/dev/null \
    && ! grep -q 'SECRET-FIXTURE-TEXT' "$TMP/cc-cost-q.json"
then pass=$((pass + 1)); echo "PASS  cost --json: since is the plan file's first commit and older records drop out"
else fail=$((fail + 1)); echo "FAIL  cost --json since"; head -c 800 "$TMP/cc-cost-q.json"; fi
CLAUDE_CONFIG_DIR="$TMP/no-claude-config" CODEX_HOME="$TMP/no-codex-home" expect "cost: no transcript in any checkout of the plan" 0 \
  "^cost: no transcripts for the plan's checkouts$" cost "$CCP"
export CLAUDE_CONFIG_DIR="$TMP/no-claude-config" CODEX_HOME="$TMP/no-codex-home"
case_end context-cost
fi

if has_case integrate; then
case_start
echo "-- integrate: merge a verified task branch into the topic under the integration lock"
# Every scenario has its own repo ($TMP/ig-<id>, the integration checkout on feat/ig-<id>), its own plan (ig-<id>) and so
# its own lock directory: <state dir>/pipeline/ig-<id>/integrate-<16 hex of the checkout path>.lock. The task t1 lives in the worktree
# $TMP/ig-<id>-t1 on feat/ig-<id>-t1 and owns own/.
IGSTATE="$RPG_FACTORY_STATE_DIR/pipeline"
ichk() { local n="$1"; shift; if "$@" >/dev/null 2>&1; then pass=$((pass + 1)); echo "PASS  $n"; else fail=$((fail + 1)); echo "FAIL  $n"; fi; }
# int_fix <id>: the repo, the topic checkout, the task worktree with one commit (sets IR IT ITOPIC IPL ISHA)
int_fix() {
  IR="$TMP/ig-$1"; IT="$TMP/ig-$1-t1"; ITOPIC="feat/ig-$1"; IPL="$TMP/ig-$1.json"
  git init -q -b main "$IR"; echo base > "$IR/README.md"; gi "$IR" add -A; gi "$IR" commit -qm base
  gi "$IR" checkout -qb "$ITOPIC"
  git -C "$IR" worktree add -q -b "$ITOPIC-t1" "$IT" "$ITOPIC"
  mkdir -p "$IT/own"; echo t1 > "$IT/own/t1.txt"; gi "$IT" add -A; gi "$IT" commit -qm "feat: t1"
  ISHA=$(git -C "$IT" rev-parse HEAD)
}
# int_plan <id> [topic] [extra task json]: the plan file of the scenario (sets IPL)
int_plan() {
  IPL="$TMP/ig-$1.json"
  printf '%s\n' "{\"schema\":\"rpg-factory.pipeline-plan/1\",\"id\":\"ig-$1\",\"title\":\"Integrate\",\"topic\":\"${2:-feat/ig-$1}\",\"repos\":{\"srv\":{\"path\":\"$TMP/ig-$1\",\"base\":\"main\"}},\"tasks\":[{\"id\":\"t1\",\"repo\":\"srv\",\"objective\":\"o\",\"paths\":[\"own/\"],\"acceptance\":[\"a\"]}${3:+,$3}]}" > "$IPL"
}
# int_ok <task> <sha>: the verify verdict (review PASS and QA PASS) and the lead report, all at <sha>
int_ok() {
  python3 -B "$P" verdict "$IPL" --task "$1" --phase review --sha "$2" --by codex --state PASS >/dev/null || echo "verdict failed: $1 review"
  python3 -B "$P" verdict "$IPL" --task "$1" --phase qa --sha "$2" --by codex --state PASS >/dev/null || echo "verdict failed: $1 qa"
  python3 -B "$P" report "$IPL" --task "$1" --sha "$2" --body "$1 done" >/dev/null || echo "report failed: $1"
}
int_topic() { git -C "$IR" rev-parse "$ITOPIC"; }
# int_lock <id>: the lock directory, keyed by the integration checkout path (sha1 of the normalised real path, '/' separators)
int_lock() {
  python3 -c 'import hashlib, os, sys
p = os.path.normcase(os.path.realpath(sys.argv[1])).replace("\\", "/")
print(os.path.join(sys.argv[2], "integrate-" + hashlib.sha1(p.encode("utf-8")).hexdigest()[:16] + ".lock"))' "$TMP/ig-$1" "$IGSTATE/ig-$1" | tr -d '\r'
}
int_quiet() { [ -z "$(git -C "$IR" status --porcelain)" ] && ! git -C "$IR" rev-parse -q --verify MERGE_HEAD >/dev/null; }
int_unchanged() { [ "$(int_topic)" = "$IBEFORE" ] && int_quiet; }

# happy path
int_fix ok; int_plan ok; int_ok t1 "$ISHA"; IBEFORE=$(int_topic)
expect "integrate: a verified task is merged into the topic" 0 "^integrated t1 @${ISHA:0:10} into feat/ig-ok as [0-9a-f]{10}$" integrate "$IPL" --task t1
IMERGE=$(int_topic)
ichk "integrate: the topic moved to a merge commit with the old topic and the task HEAD as parents" \
  [ "$(git -C "$IR" rev-list --parents -n 1 "$ITOPIC")" = "$IMERGE $IBEFORE $ISHA" ]
ichk "integrate: the merge subject is 'Merge task t1 into <topic>'" [ "$(git -C "$IR" log -1 --format=%s "$ITOPIC")" = "Merge task t1 into feat/ig-ok" ]
ichk "integrate: the task's file is in the topic checkout" [ -f "$IR/own/t1.txt" ]
ichk "integrate: the integration checkout is clean and not mid-merge" int_quiet
ichk "integrate: <task>__integrated.json records task_sha, merge_sha, topic and branch" \
  jq -e --arg t "$ISHA" --arg m "$IMERGE" '.task == "t1" and .plan == "ig-ok" and .repo == "srv" and .task_sha == $t and .merge_sha == $m and .topic == "feat/ig-ok" and .branch == "feat/ig-ok-t1" and (.at | length > 0)' "$IGSTATE/ig-ok/t1__integrated.json"
ichk "integrate: <task>__integrated.json merge_sha equals the topic HEAD after the merge" \
  [ "$(jq -r .merge_sha "$IGSTATE/ig-ok/t1__integrated.json")" = "$(git -C "$IR" rev-parse "$ITOPIC")" ]
ichk "integrate: the lock directory is gone" [ ! -e "$(int_lock ok)" ]
expect "integrate: a second run finds the task already in the topic" 0 "^integrate: t1 @${ISHA:0:10} is already in feat/ig-ok$" integrate "$IPL" --task t1
ichk "integrate: the second run merged nothing" [ "$(int_topic)" = "$IMERGE" ]

# no verify PASS, then a verify that is not at the task HEAD
int_fix nov; int_plan nov; IBEFORE=$(int_topic)
expect "integrate: no review verdict is a blocker" 1 "^BLOCKER no review verdict: run verify first$" integrate "$IPL" --task t1
expect "integrate: no QA verdict is a blocker" 1 "^BLOCKER no QA verdict: run verify first$" integrate "$IPL" --task t1
expect "integrate: no lead report is a blocker" 1 "^BLOCKER no lead report: run report first$" integrate "$IPL" --task t1
expect "integrate: the blockers are counted and nothing is merged" 1 "^integrate: t1 NOT integrated \([0-9]+ blocker\(s\)\)$" integrate "$IPL" --task t1
ichk "integrate: a blocked run leaves the topic unchanged and takes no lock" [ "$(int_topic)" = "$IBEFORE" -a ! -e "$(int_lock nov)" ]
python3 -B "$P" verdict "$IPL" --task t1 --phase review --sha "$ISHA" --by codex --state FAIL >/dev/null
python3 -B "$P" verdict "$IPL" --task t1 --phase qa --sha "$ISHA" --by codex --state PASS >/dev/null
python3 -B "$P" report "$IPL" --task t1 --sha "$ISHA" --body "t1 done" >/dev/null
expect "integrate: a review FAIL is a blocker" 1 "^BLOCKER review FAIL at ${ISHA:0:10}$" integrate "$IPL" --task t1
int_ok t1 "$ISHA"
echo more >> "$IT/own/t1.txt"; gi "$IT" commit -qam "fix: t1 again"; ISHA2=$(git -C "$IT" rev-parse HEAD)
expect "integrate: a review at an older SHA than the task HEAD is a blocker" 1 "^BLOCKER review is at ${ISHA:0:10}, task HEAD is ${ISHA2:0:10}$" integrate "$IPL" --task t1
expect "integrate: a QA at an older SHA than the task HEAD is a blocker" 1 "^BLOCKER QA is at ${ISHA:0:10}, task HEAD is ${ISHA2:0:10}$" integrate "$IPL" --task t1
expect "integrate: a lead report for an older SHA is a blocker" 1 "^BLOCKER lead report is for ${ISHA:0:10}, task HEAD is ${ISHA2:0:10}$" integrate "$IPL" --task t1
ichk "integrate: the stale verify left the topic unchanged" [ "$(int_topic)" = "$IBEFORE" ]
int_ok t1 "$ISHA2"
expect "integrate: a fresh verify at the new HEAD integrates" 0 "^integrated t1 @${ISHA2:0:10} into feat/ig-nov as [0-9a-f]{10}$" integrate "$IPL" --task t1

# a dependency that is not integrated, then integrated in order
int_fix dep
git -C "$IR" worktree add -q -b "$ITOPIC-t2" "$TMP/ig-dep-t2" "$ITOPIC"
mkdir -p "$TMP/ig-dep-t2/own2"; echo t2 > "$TMP/ig-dep-t2/own2/t2.txt"; gi "$TMP/ig-dep-t2" add -A; gi "$TMP/ig-dep-t2" commit -qm "feat: t2"
IS2=$(git -C "$TMP/ig-dep-t2" rev-parse HEAD)
int_plan dep "" '{"id":"t2","repo":"srv","objective":"o","paths":["own2/"],"acceptance":["a"],"deps":["t1"]}'
int_ok t2 "$IS2"; IBEFORE=$(int_topic)
expect "integrate: a dependency that is not integrated blocks and names the remedy" 1 "^BLOCKER dependency t1 is not integrated into feat/ig-dep \(phase [a-z]+\): integrate t1 first$" integrate "$IPL" --task t2
ichk "integrate: the dependency blocker left the topic unchanged" [ "$(int_topic)" = "$IBEFORE" ]
int_ok t1 "$ISHA"
expect "integrate: the dependency integrates first" 0 "^integrated t1 @${ISHA:0:10} into feat/ig-dep as " integrate "$IPL" --task t1
# the integrator phase waits for t2: dispatch refuses (exit 2) and names the task that is missing, status does not offer it
expect "integrate: dispatch --phase integrate is refused while a task is not integrated, and names it" 2 "^integrate phase: t2 is [a-z]+, not integrated \(run integrate --task t2\)$" dispatch "$IPL" --phase integrate --runner print
expect "integrate: the refusal counts the tasks that are missing" 2 "dispatch --phase integrate refused: 1 task\(s\) of srv not integrated$" dispatch "$IPL" --phase integrate --runner print
refute "integrate: the refusal does not name an integrated task" "integrate phase: t1 is" dispatch "$IPL" --phase integrate --runner print
refute "integrate: status does not offer the integrator while a task is not integrated" "--phase integrate" status "$IPL"
expect "integrate: then the dependent task integrates" 0 "^integrated t2 @${IS2:0:10} into feat/ig-dep as " integrate "$IPL" --task t2
expect "integrate: dispatch --phase integrate is allowed once every task is integrated, on the step integrate" 0 "^model: integration:srv integrate -> codex gpt-6.1-sol high \(step integrate: claude claude-opus-5-5 medium: avoided \(implementer family\)\)$" dispatch "$IPL" --phase integrate --runner print
expect "integrate: status names --phase integrate as the next step once every task is integrated" 0 "^ +next: .*--task integration:srv --phase integrate --runner orca$" status "$IPL"
refute "integrate: status offers no integration QA dispatch instead" "^ +next: .*--task integration:srv --phase qa" status "$IPL"
ichk "integrate: both merges are on the topic (t2 is the newest, t1 is below it)" \
  [ "$(git -C "$IR" log --merges --format=%s "$ITOPIC" | tr '\n' '|')" = "Merge task t2 into feat/ig-dep|Merge task t1 into feat/ig-dep|" ]

# a dirty task worktree, a dirty integration checkout, a topic that is checked out nowhere
int_fix dirty; int_plan dirty; int_ok t1 "$ISHA"; IBEFORE=$(int_topic)
echo wip > "$IT/wip.txt"
expect "integrate: a dirty task worktree blocks" 1 "^BLOCKER task worktree .*ig-dirty-t1 has uncommitted changes$" integrate "$IPL" --task t1
rm "$IT/wip.txt"; echo stray > "$IR/stray.txt"
expect "integrate: a dirty integration checkout blocks" 1 "^BLOCKER integration checkout .*ig-dirty has uncommitted changes$" integrate "$IPL" --task t1
ichk "integrate: a dirty checkout leaves the topic unchanged and takes no lock" [ "$(int_topic)" = "$IBEFORE" -a ! -e "$(int_lock dirty)" ]
rm "$IR/stray.txt"; gi "$IR" checkout -q main
expect "integrate: a topic that is checked out nowhere blocks" 1 "^BLOCKER feat/ig-dirty is not checked out in any worktree of " integrate "$IPL" --task t1
gi "$IR" checkout -q "$ITOPIC"

# a conflict: the merge is aborted, the topic is unchanged, nothing is left mid-merge
int_fix cf
mkdir -p "$IR/own"; echo topic > "$IR/own/shared.txt"; gi "$IR" add -A; gi "$IR" commit -qm "feat: topic shared"
echo task > "$IT/own/shared.txt"; gi "$IT" add -A; gi "$IT" commit -qm "feat: task shared"; ISHA=$(git -C "$IT" rev-parse HEAD)
int_plan cf; int_ok t1 "$ISHA"; IBEFORE=$(int_topic)
expect "integrate: a conflict exits 3 and says the merge was aborted" 3 "^integrate: CONFLICT merging feat/ig-cf-t1 into feat/ig-cf: merge aborted, feat/ig-cf unchanged$" integrate "$IPL" --task t1
expect "integrate: a conflict lists the conflicting file" 3 "^  conflict: own/shared.txt$" integrate "$IPL" --task t1
expect "integrate: a conflict names the remedy (merge the topic into the task branch, never rebase)" 3 "^remedy: merge feat/ig-cf into feat/ig-cf-t1 in the task worktree \(never rebase\), resolve inside the owned paths, run a delta verify, then integrate again$" integrate "$IPL" --task t1
ichk "integrate: after a conflict the topic is unchanged, clean and not mid-merge" int_unchanged
ichk "integrate: after a conflict the lock is released and no record is written" [ ! -e "$(int_lock cf)" -a ! -e "$IGSTATE/ig-cf/t1__integrated.json" ]

# a merge that fails without a conflict (the task branch has no common history with the topic: git refuses before it
# writes MERGE_HEAD) is "merge failed" with exit 5, never CONFLICT; the topic is unchanged and the lock is released
IR="$TMP/ig-mf"; IT="$TMP/ig-mf-t1"; ITOPIC="feat/ig-mf"
git init -q -b main "$IR"; echo base > "$IR/README.md"; gi "$IR" add -A; gi "$IR" commit -qm base; gi "$IR" checkout -qb "$ITOPIC"
IROOT=$(gi "$IR" commit-tree -m unrelated "$(git -C "$IR" mktree </dev/null)")
git -C "$IR" worktree add -q -b "$ITOPIC-t1" "$IT" "$IROOT"
mkdir -p "$IT/own"; echo t1 > "$IT/own/t1.txt"; gi "$IT" add -A; gi "$IT" commit -qm "feat: t1"; ISHA=$(git -C "$IT" rev-parse HEAD)
int_plan mf; int_ok t1 "$ISHA"; IBEFORE=$(int_topic)
expect "integrate: a merge that fails without a conflict exits 5 and says 'merge failed' with git's last error line" 5 "^integrate: merge failed: .+ \(feat/ig-mf unchanged\)$" integrate "$IPL" --task t1
refute "integrate: a merge failure without a conflict is not reported as CONFLICT, and gives no conflict remedy" "CONFLICT|^remedy:|^  conflict:" integrate "$IPL" --task t1
ichk "integrate: after a merge failure the topic is unchanged and clean" int_unchanged
ichk "integrate: after a merge failure the lock is released and no record is written" [ ! -e "$(int_lock mf)" -a ! -e "$IGSTATE/ig-mf/t1__integrated.json" ]

# a pre-merge-commit hook that rejects the merge: git stops with MERGE_HEAD set and no conflict files; integrate aborts the
# merge and reports "merge failed" (exit 5), never CONFLICT; no MERGE_HEAD is left, the topic is unchanged, the lock is gone
int_fix hk; int_plan hk; int_ok t1 "$ISHA"; IBEFORE=$(int_topic)
printf '#!/bin/sh\necho "hook says no" >&2\nexit 1\n' > "$IR/.git/hooks/pre-merge-commit"; chmod +x "$IR/.git/hooks/pre-merge-commit"
expect "integrate: a pre-merge-commit hook rejection exits 5 and says 'merge failed'" 5 "^integrate: merge failed: .+ \(feat/ig-hk unchanged\)$" integrate "$IPL" --task t1
refute "integrate: a hook rejection is not reported as CONFLICT, and gives no conflict remedy" "CONFLICT|^remedy:|^  conflict:" integrate "$IPL" --task t1
ichk "integrate: after a hook rejection no MERGE_HEAD is left" [ -z "$(git -C "$IR" rev-parse -q --verify MERGE_HEAD)" ]
ichk "integrate: after a hook rejection the topic is unchanged and clean" int_unchanged
ichk "integrate: after a hook rejection the lock is released and no record is written" [ ! -e "$(int_lock hk)" -a ! -e "$IGSTATE/ig-hk/t1__integrated.json" ]
rm -f "$IR/.git/hooks/pre-merge-commit"
expect "integrate: without the hook the same task integrates" 0 "^integrated t1 @${ISHA:0:10} into feat/ig-hk as [0-9a-f]{10}$" integrate "$IPL" --task t1

# Merge subprocess errors must not escape with a traceback or leave an unfinished merge or held lock.
# For timeout and SubprocessError, a real --no-commit merge leaves MERGE_HEAD before the injected error.
for IMERR in launch subprocess timeout; do
  int_fix "err-$IMERR"; int_plan "err-$IMERR"; int_ok t1 "$ISHA"; IBEFORE=$(int_topic)
  IGOUT=$(python3 -B -c 'import runpy, subprocess, sys
kind, script = sys.argv[1:3]
real_run = subprocess.run
def fail_merge(argv, *args, **kwargs):
    if "merge" in argv and "--no-ff" in argv:
        assert kwargs.get("timeout") == 1800, kwargs
        if kind == "launch":
            raise OSError(2, "launch denied by the test")
        pending = real_run([*argv[:-1], "--no-commit", argv[-1]], *args, **kwargs)
        assert pending.returncode == 0, pending.stderr
        if kind == "timeout":
            raise subprocess.TimeoutExpired(argv, kwargs["timeout"])
        raise subprocess.SubprocessError("merge interrupted by the test")
    return real_run(argv, *args, **kwargs)
subprocess.run = fail_merge
sys.argv = sys.argv[2:]
runpy.run_path(script, run_name="__main__")' "$IMERR" "$P" integrate "$IPL" --task t1 2>&1); IGRC=$?
  ichk "integrate: a merge $IMERR error exits 5" [ "$IGRC" = 5 ]
  ichk "integrate: a merge $IMERR error reports the cause and unchanged topic" has_ere "$IGOUT" "^integrate: merge failed: .+ \(feat/ig-err-$IMERR unchanged\)$"
  ichk "integrate: a merge $IMERR error leaves the topic unchanged, clean and not mid-merge" int_unchanged
  ichk "integrate: a merge $IMERR error releases the lock and writes no integration record" [ ! -e "$(int_lock "err-$IMERR")" -a ! -e "$IGSTATE/ig-err-$IMERR/t1__integrated.json" ]
done

# an error while the lock directory is removed after a successful merge is a warning: the merge result (exit 0) stays.
# The lock cleanup of this one run is made to fail from outside (shutil.rmtree of an integrate lock raises PermissionError).
int_fix rm; int_plan rm; int_ok t1 "$ISHA"; IBEFORE=$(int_topic)
IGOUT=$(python3 -c 'import runpy, shutil, sys
real = shutil.rmtree
def deny(path, *args, **kwargs):
    if "integrate-" in str(path) and str(path).endswith(".lock"):
        raise PermissionError(13, "denied by the test")
    return real(path, *args, **kwargs)
shutil.rmtree = deny
script = sys.argv[1]
sys.argv = sys.argv[1:]
runpy.run_path(script, run_name="__main__")' "$P" integrate "$IPL" --task t1 2>&1); IGRC=$?
ichk "integrate: a lock cleanup error after a successful merge keeps exit 0" [ "$IGRC" = 0 ]
ichk "integrate: a lock cleanup error prints a warning naming the lock and the error" has_ere "$IGOUT" "^integrate: warning: cannot remove lock .*integrate-[0-9a-f]{16}\.lock: .*denied by the test"
ichk "integrate: a lock cleanup error still prints the merge result" has_ere "$IGOUT" "^integrated t1 @${ISHA:0:10} into feat/ig-rm as [0-9a-f]{10}$"
ichk "integrate: a lock cleanup error leaves the merge and its record in place" [ "$(int_topic)" != "$IBEFORE" -a -f "$IGSTATE/ig-rm/t1__integrated.json" ]
rm -rf "$(int_lock rm)"

# a busy lock held by a live process
int_fix busy; int_plan busy; int_ok t1 "$ISHA"; IBEFORE=$(int_topic); IL=$(int_lock busy)
python3 -c 'import os,time; print(os.getpid(), flush=True); time.sleep(120)' > "$TMP/ig-sleeper.pid" &
ISLP=$!
for _ in $(seq 1 100); do [ -s "$TMP/ig-sleeper.pid" ] && break; sleep 0.1; done
IBPID=$(tr -d '\r\n' < "$TMP/ig-sleeper.pid")
mkdir -p "$IL"; printf 'task=other\npid=%s\nstart=2026-01-01T00:00:00+00:00\n' "$IBPID" > "$IL/holder.txt"
expect "integrate: a busy lock with --no-wait exits 4 and names the holder" 4 "^integrate: lock busy: held by other pid $IBPID since 2026-01-01T00:00:00\+00:00 \(.*integrate-[0-9a-f]{16}\.lock\)$" integrate "$IPL" --task t1 --no-wait
expect "integrate: a dry run on a busy lock exits 4 too" 4 "^integrate: lock busy: held by other pid $IBPID " integrate "$IPL" --task t1 --dry-run
expect "integrate: --timeout expiry exits 4 after waiting" 4 "^integrate: lock held by other pid $IBPID: waiting up to 1s$" integrate "$IPL" --task t1 --timeout 1
expect "integrate: --timeout expiry ends with the busy line" 4 "^integrate: lock busy: held by other pid $IBPID " integrate "$IPL" --task t1 --timeout 1
expect "integrate: --lock-only on a busy lock exits 4" 4 "^integrate: lock busy: held by other pid $IBPID " integrate "$IPL" --lock-only --repo srv --no-wait -- git rev-parse HEAD
# the lock is keyed by the integration checkout, not by the plan's repo key: a second key for the same checkout shares it
printf '%s\n' "{\"schema\":\"rpg-factory.pipeline-plan/1\",\"id\":\"ig-busy\",\"title\":\"Integrate\",\"topic\":\"feat/ig-busy\",\"repos\":{\"srv\":{\"path\":\"$TMP/ig-busy\",\"base\":\"main\"},\"alias\":{\"path\":\"$TMP/ig-busy\",\"base\":\"main\"}},\"tasks\":[{\"id\":\"t1\",\"repo\":\"srv\",\"objective\":\"o\",\"paths\":[\"own/\"],\"acceptance\":[\"a\"]}]}" > "$TMP/ig-busy-alias.json"
expect "integrate: another repo key of the same checkout finds the same lock busy (--lock-only)" 4 "^integrate: lock busy: held by other pid $IBPID since 2026-01-01T00:00:00\+00:00 \(.*integrate-[0-9a-f]{16}\.lock\)$" integrate "$TMP/ig-busy-alias.json" --lock-only --repo alias --no-wait -- git rev-parse HEAD
refute "integrate: the lock directory is not named after the repo key" "integrate-(srv|alias)\.lock" integrate "$TMP/ig-busy-alias.json" --lock-only --repo alias --no-wait -- git rev-parse HEAD
ichk "integrate: both repo keys use the one lock directory of the checkout" [ "$(ls "$IGSTATE/ig-busy" | grep -c '^integrate-.*\.lock$')" = 1 ]
ichk "integrate: a busy lock leaves the topic unchanged and the holder's lock in place" [ "$(int_topic)" = "$IBEFORE" -a -f "$IL/holder.txt" ]
if command -v taskkill >/dev/null 2>&1; then taskkill //PID "$IBPID" //F >/dev/null 2>&1; else kill "$IBPID" 2>/dev/null; fi
kill "$ISLP" 2>/dev/null; wait "$ISLP" 2>/dev/null
# the holder is gone now: its lock is stale and taken over
expect "integrate: the lock of a process that died is taken over, then the merge succeeds" 0 "^integrate: stale lock .*integrate-[0-9a-f]{16}\.lock \(holder other pid $IBPID is gone\): taking it over$" integrate "$IPL" --task t1
ichk "integrate: the taken-over lock is released after the merge" [ ! -e "$IL" -a "$(int_topic)" != "$IBEFORE" ]

# a stale lock of a process that already exited
int_fix stale; int_plan stale; int_ok t1 "$ISHA"; IL=$(int_lock stale)
IDEAD=$(python3 -c 'import os; print(os.getpid())' | tr -d '\r\n')
mkdir -p "$IL"; printf 'task=crashed\npid=%s\nstart=2026-01-01T00:00:00+00:00\n' "$IDEAD" > "$IL/holder.txt"
expect "integrate: a dry run says it would take a stale lock over" 0 "^integrate: stale lock .*integrate-[0-9a-f]{16}\.lock \(holder crashed pid $IDEAD is gone\): would take it over$" integrate "$IPL" --task t1 --dry-run
ichk "integrate: the dry run left the stale lock alone" [ -f "$IL/holder.txt" ]
expect "integrate: a stale lock (dead PID) is taken over and the merge succeeds" 0 "^integrate: stale lock .*\(holder crashed pid $IDEAD is gone\): taking it over$" integrate "$IPL" --task t1 --no-wait
ichk "integrate: the stale lock is gone and the task is merged" [ ! -e "$IL" -a -f "$IR/own/t1.txt" ]

# a protected topic is refused, before everything else
for prot in develop main staging release-1.0; do
  key="p-${prot//./-}"
  int_fix "$key"; int_plan "$key" "$prot"
  expect "integrate: topic $prot is refused with exit 2" 2 "^integrate: refused: topic $prot is a protected branch \(develop, main, master, staging, release-\*\)$" integrate "$IPL" --task t1
  ichk "integrate: the refusal for $prot took no lock and wrote no record" [ ! -e "$(int_lock "$key")" -a ! -e "$IGSTATE/ig-$key/t1__integrated.json" ]
done

# tier XS and a repo without task worktrees: the commits are on the topic already
int_fix xs
printf '%s\n' "{\"schema\":\"rpg-factory.pipeline-plan/1\",\"id\":\"ig-xs\",\"title\":\"Integrate\",\"topic\":\"feat/ig-xs\",\"tier\":\"XS\",\"repos\":{\"srv\":{\"path\":\"$TMP/ig-xs\",\"base\":\"main\"}},\"tasks\":[{\"id\":\"t1\",\"repo\":\"srv\",\"objective\":\"o\",\"paths\":[\"docs/note.md\"],\"acceptance\":[\"a\"]}]}" > "$IPL"
IBEFORE=$(int_topic)
expect "integrate: a tier XS task is a no-op with exit 0" 0 "^integrate: t1 is tier XS: its commits are already on feat/ig-xs, nothing to merge$" integrate "$IPL" --task t1
ichk "integrate: the XS no-op merged nothing and took no lock" [ "$(int_topic)" = "$IBEFORE" -a ! -e "$(int_lock xs)" ]
INW=$(plan ig-nw "{\"schema\":\"rpg-factory.pipeline-plan/1\",\"id\":\"ig-nw\",\"title\":\"Integrate\",\"topic\":\"feat/core/ig-nw\",\"repos\":{\"cli\":{\"path\":\"ws/IndieRPGMMOAdventure\",\"base\":\"develop\"}},\"tasks\":[{\"id\":\"c1\",\"repo\":\"cli\",\"objective\":\"o\",\"paths\":[\"Assets/C/\"],\"acceptance\":[\"a\"]}]}")
expect "integrate: a repo without task worktrees is a no-op with exit 0" 0 "^integrate: repo cli has no task worktrees: c1 commits on feat/core/ig-nw directly, nothing to merge$" integrate "$INW" --task c1

# --dry-run checks and merges nothing; --lock-only runs a command under the lock
int_fix dry; int_plan dry; int_ok t1 "$ISHA"; IBEFORE=$(int_topic)
expect "integrate: --dry-run says the task can be merged" 0 "^integrate: dry run: t1 @${ISHA:0:10} can be merged into feat/ig-dry \(no merge made\)$" integrate "$IPL" --task t1 --dry-run
ichk "integrate: --dry-run merged nothing, wrote no record and left no lock" [ "$(int_topic)" = "$IBEFORE" -a ! -e "$IGSTATE/ig-dry/t1__integrated.json" -a ! -e "$(int_lock dry)" ]
IL=$(int_lock dry)
expect "integrate: --lock-only runs the command in the integration checkout under the lock" 0 "^task=tester$" integrate "$IPL" --lock-only --repo srv --holder tester -- bash -c 'cat "$1/holder.txt"' _ "$IL"
expect "integrate: the lock's holder.txt records the integration checkout it is keyed by" 0 "^checkout=.*ig-dry$" integrate "$IPL" --lock-only --repo srv --holder tester -- bash -c 'cat "$1/holder.txt"' _ "$IL"
expect "integrate: --lock-only runs in the integration checkout (cwd is the topic checkout)" 0 "ig-dry$" integrate "$IPL" --lock-only --repo srv -- git rev-parse --show-toplevel
expect "integrate: --lock-only exits with the command's exit code" 7 - integrate "$IPL" --lock-only --repo srv -- bash -c 'exit 7'
ichk "integrate: --lock-only releases the lock afterwards" [ ! -e "$IL" ]
expect "integrate: --lock-only needs a command after --" 2 "needs a command after --" integrate "$IPL" --lock-only --repo srv
expect "integrate: --task and --lock-only are mutually exclusive" 2 - integrate "$IPL" --task t1 --lock-only --repo srv -- true
expect "integrate: an unknown task is a usage error" 2 "unknown task zz" integrate "$IPL" --task zz

# ---- the integrator phase: dispatch --phase integrate, report targets and report --send, the lead spec ----------------
# One plan (ig-ip, deliver pr) in a repo with a tests/run-all.sh (so the integration QA has a tier command): the task t1
# is verified, integrated, then the integrator is dispatched and the reports are recorded and sent through a fake orca.
# ichk_json <name> <jq filter> [jq args]: the filter holds (jq -e) on `status --json` of $IPL
ichk_json() {
  local n="$1" f="$2"; shift 2
  if python3 -B "$P" status --json "$IPL" 2>/dev/null | jq -e "$@" "$f" >/dev/null 2>&1; then pass=$((pass + 1)); echo "PASS  $n"
  else fail=$((fail + 1)); echo "FAIL  $n"; fi
}
# the fake orca: logs its argv as one JSON line in $IG_ORCA_LOG and answers {"ok": true}; IG_ORCA_FAIL=1 makes it fail
IGFB="$TMP/ig-fakebin"; mkdir -p "$IGFB"
cat > "$IGFB/fake_orca.py" <<'PY'
import json, os, sys
with open(os.environ["IG_ORCA_LOG"], "a", encoding="utf-8") as fh:
    fh.write(json.dumps(sys.argv[1:]) + "\n")
if os.environ.get("IG_ORCA_FAIL"):
    print("error: run not found", file=sys.stderr); sys.exit(1)
print(json.dumps({"ok": True, "result": {}}))
PY
IGPY=$(python3 -c 'import sys; print(sys.executable)')
if [ -n "$RPGF_WINDOWS" ]; then printf '@"%s" "%%~dp0fake_orca.py" %%*\r\n' "$IGPY" > "$IGFB/orca.cmd"
else printf '#!/bin/sh\nexec "%s" "$(dirname "$0")/fake_orca.py" "$@"\n' "$IGPY" > "$IGFB/orca"; chmod +x "$IGFB/orca"; fi
export IG_ORCA_LOG="$TMP/ig-orca.log"
IGWITH="$(path_entry "$IGFB")"   # PATH entry of the fake orca
IGNOORCA=$(IFS=:; for d in $PATH; do [ -e "$d/orca" ] || [ -e "$d/orca.cmd" ] || [ -e "$d/orca.exe" ] || printf '%s:' "$d"; done); IGNOORCA="${IGNOORCA%:}"
ig_sends() { if [ -s "$IG_ORCA_LOG" ]; then grep -c . "$IG_ORCA_LOG"; else echo 0; fi; }
# ig_sent <name> <to> <subject> <body>: the fake orca got exactly this one argv (the call of `orca orchestration send`)
ig_sent() {
  ichk "$1" jq -e --arg to "$2" --arg subj "$3" --arg body "$4" \
    '. == ["orchestration","send","--to",$to,"--type","status","--subject",$subj,"--body",$body,"--json"]' "$IG_ORCA_LOG"
}

int_fix ip
mkdir -p "$IR/tests"; echo 'exit 0' > "$IR/tests/run-all.sh"; gi "$IR" add -A; gi "$IR" commit -qm "test: run-all"
printf '%s\n' "{\"schema\":\"rpg-factory.pipeline-plan/1\",\"id\":\"ig-ip\",\"title\":\"Integrate\",\"topic\":\"feat/ig-ip\",\"deliver\":\"pr\",\"repos\":{\"srv\":{\"path\":\"$TMP/ig-ip\",\"base\":\"main\"}},\"tasks\":[{\"id\":\"t1\",\"repo\":\"srv\",\"objective\":\"o\",\"paths\":[\"own/\"],\"acceptance\":[\"a\"]}]}" > "$IPL"
IPN="$TMP/ig-ip-nopr.json"; sed 's/,"deliver":"pr"//' "$IPL" > "$IPN"
IWT=$(git -C "$IR" worktree list --porcelain | grep '^worktree ')

# refused before the task is integrated (exit 2, one line per missing task), and the usage errors
expect "integrator: --phase integrate before the task is integrated is refused and names the task" 2 "^integrate phase: t1 is candidate, not integrated \(run integrate --task t1\)$" dispatch "$IPL" --phase integrate --runner print
expect "integrator: the refusal ends with the count of missing tasks" 2 "dispatch --phase integrate refused: 1 task\(s\) of srv not integrated$" dispatch "$IPL" --phase integrate --runner print
expect "integrator: a plain task id is a usage error" 2 "--phase integrate needs --task integration:<repo>, not a plan task id" dispatch "$IPL" --task t1 --phase integrate --runner print
expect "integrator: a repo without tasks is a usage error" 2 "no task of the plan is in repo zz" dispatch "$IPL" --task integration:zz --phase integrate --runner print
git init -q -b main "$TMP/ig-ip-lib"; echo l > "$TMP/ig-ip-lib/README.md"; gi "$TMP/ig-ip-lib" add -A; gi "$TMP/ig-ip-lib" commit -qm base
printf '%s\n' "{\"schema\":\"rpg-factory.pipeline-plan/1\",\"id\":\"ig-ip2\",\"title\":\"Integrate\",\"topic\":\"feat/ig-ip\",\"repos\":{\"srv\":{\"path\":\"$TMP/ig-ip\",\"base\":\"main\"},\"lib\":{\"path\":\"$TMP/ig-ip-lib\",\"base\":\"main\"}},\"tasks\":[{\"id\":\"t1\",\"repo\":\"srv\",\"objective\":\"o\",\"paths\":[\"own/\"],\"acceptance\":[\"a\"]},{\"id\":\"t2\",\"repo\":\"lib\",\"objective\":\"o\",\"paths\":[\"lib/\"],\"acceptance\":[\"a\"]}]}" > "$TMP/ig-ip2.json"
expect "integrator: without --task and with two repos it is a usage error naming the repo keys" 2 "--phase integrate needs --task integration:<repo>; repo keys: lib, srv" dispatch "$TMP/ig-ip2.json" --phase integrate --runner print
ichk "integrator: a refusal creates no worktree" [ "$(git -C "$IR" worktree list --porcelain | grep '^worktree ')" = "$IWT" ]
ichk_json "status --json: no integration report and no run lead report yet" '.integration_reports == {} and .run_lead_report == null'

# the task lead spec: report --send, integrate after the verify PASS, the decision boundary, no raw orca send of the report
expect "lead spec: the report is recorded and sent with report --send" 0 "<pipeline> report <plan> --task t1 --sha <HEAD> --body-file <file> --send" dispatch "$IPL" --task t1 --phase lead --report-to R3 --runner print
expect "lead spec: --report-to names the run the one-line status goes to" 0 "sends the one-line status to the run lead at run:R3\)" dispatch "$IPL" --task t1 --phase lead --report-to R3 --runner print
expect "lead spec: the task lead integrates and the run lead owns the integrator phase and cleanup" 0 "you integrate it with .integrate.; the run lead owns the plan, the integrator phase and cleanup" dispatch "$IPL" --task t1 --phase lead --runner print
expect "lead spec: integrate runs after the verify PASS and the report, with the conflict remedy" 0 "After verify PASS and the report, run .<pipeline> integrate <plan> --task t1.\. Exit 3 \(conflict\): merge the topic into the task branch \(never rebase\)" dispatch "$IPL" --task t1 --phase lead --report-to R3 --runner print
expect "lead spec: INTEGRATED is reported with report --send" 0 "report <plan> --task t1 --sha <HEAD> --body-file <file> --state INTEGRATED --send" dispatch "$IPL" --task t1 --phase lead --report-to R3 --runner print
expect "lead spec: the decision boundary" 0 "^Decide everything inside the owned paths yourself \(technical and artistic\)\. Ask the run lead \(.orca orchestration send --type question.\) only for a scope or owned-path change or a plan edit, a shared exclusive resource, a human gate, or a BLOCKED third FAIL\.$" dispatch "$IPL" --task t1 --phase lead --report-to R3 --runner print
refute "lead spec: no raw orca send of the report and no --body <report> instruction" "--body <report>|--subject .?.?task done" dispatch "$IPL" --task t1 --phase lead --report-to R3 --runner print
ichk "lead dispatch: --report-to stores the task and run_lead addresses in report-to.json (owner stays null)" \
  jq -e '.tasks.t1 == "R3" and .run_lead == "R3" and .owner == null' "$IGSTATE/ig-ip/report-to.json"

# verify, report and integrate the task; status then names the integrator phase
int_ok t1 "$ISHA"
expect "integrator: the task integrates" 0 "^integrated t1 @${ISHA:0:10} into feat/ig-ip as [0-9a-f]{10}$" integrate "$IPL" --task t1
expect "integrator: status names --phase integrate as the next step" 0 "^ +next: .*dispatch .*ig-ip\.json.* --task integration:srv --phase integrate --runner orca$" status "$IPL"
refute "integrator: status no longer names the integration QA dispatch" "^ +next: .*--task integration:srv --phase qa" status "$IPL"
ichk_json "status --json: the integrated task's next is the integrator phase" '.tasks[0].next | test("--task integration:srv --phase integrate --runner orca$")'

# the integrator session: one fresh session in the integration checkout on the step integrate
IHEAD=$(git -C "$IR" rev-parse "$ITOPIC")
expect "integrator: the step integrate avoids the shared claude implementer family" 0 "^model: integration:srv integrate -> codex gpt-6.1-sol high \(step integrate: claude claude-opus-5-5 medium: avoided \(implementer family\)\)$" dispatch "$IPL" --phase integrate --runner print --report-to run:R7
RPG_FACTORY_AGENTS=claude expect "integrator: only the implementer family available is a SAME_MODEL fallback" 0 "^model: integration:srv integrate -> claude claude-opus-5-5 medium \(step integrate: SAME_MODEL \(fallback: codex unavailable\)\)$" dispatch "$IPL" --phase integrate --runner print
IPCODE=$(plan ig-ip-code "$(jq -c '.id = "ig-ip-code" | .tasks[0].kind = "code"' "$IPL")")
python3 -B "$P" verdict "$IPCODE" --task t1 --phase verify --sha "$ISHA" --by claude --state PASS >/dev/null
expect "integrator: code implemented by codex uses claude on the integrate route" 0 "^model: integration:srv integrate -> claude claude-opus-5-5 medium \(step integrate: first entry\)$" dispatch "$IPCODE" --phase integrate --runner print
RPG_FACTORY_AGENTS=codex expect "integrator: only the codex implementer family available is a SAME_MODEL fallback" 0 "^model: integration:srv integrate -> codex gpt-6.1-sol high \(step integrate: SAME_MODEL \(fallback: claude unavailable\); claude claude-opus-5-5 medium: claude unavailable\)$" dispatch "$IPCODE" --phase integrate --runner print
expect "integrator: the session starts in the existing integration checkout" 0 "^# agent: codex +model: gpt-6.1-sol +effort: high +worktree: path:[^ ]*ig-ip +\(the integration checkout\)$" dispatch "$IPL" --phase integrate --runner print --report-to run:R7
expect "integrator: the spec title names plan, title, repo and topic" 0 "^Integrator for plan ig-ip \(Integrate\), repo srv, branch feat/ig-ip$" dispatch "$IPL" --phase integrate --runner print --report-to run:R7
expect "integrator: step 1 runs the integration QA and records the QA verdict at the topic HEAD" 0 " verdict .*ig-ip\.json.? --task integration:srv --phase qa --sha $IHEAD --by codex --state <PASS\|FAIL\|NOT_RUN\|BLOCKED> --report <qa-report-file>.\. Only PASS continues\.$" dispatch "$IPL" --phase integrate --runner print --report-to run:R7
expect "integrator: step 2 runs the gate and needs READY" 0 "^2\. In .*ig-ip, run .*gate .*ig-ip\.json.*\. READY \(Gate: READY_FOR_PR, exit 0\) is required to continue\.$" dispatch "$IPL" --phase integrate --runner print --report-to run:R7
expect "integrator: step 3 drafts the report from the integrator template" 0 "^3\. Draft docs/plans/ig-ip/report\.md from templates/pipeline/integrator-report\.md " dispatch "$IPL" --phase integrate --runner print --report-to run:R7
expect "integrator: the report is staged under the integrate lock (--lock-only)" 0 "^.?.*factory-pipeline\.py.? integrate .*ig-ip\.json.* --lock-only --repo srv --holder integrator -- git add -- docs/plans/ig-ip/report\.md.?$" dispatch "$IPL" --phase integrate --runner print --report-to run:R7
expect "integrator: the report is committed under the integrate lock (--lock-only)" 0 "^.?.*factory-pipeline\.py.? integrate .*ig-ip\.json.* --lock-only --repo srv --holder integrator -- git commit -m .docs\(plans\): add run report for ig-ip. -- docs/plans/ig-ip/report\.md.?$" dispatch "$IPL" --phase integrate --runner print --report-to run:R7
expect "integrator: deliver pr pushes the topic" 0 "^4\. deliver: pr authorizes pushing the topic: .git push -u origin feat/ig-ip.\. " dispatch "$IPL" --phase integrate --runner print --report-to run:R7
expect "integrator: deliver pr opens the PR with the gate's commands and watches CI" 0 "gh pr create \.\.\. --body-file docs/plans/ig-ip/report\.md.*gh pr checks <pr> --watch" dispatch "$IPL" --phase integrate --runner print --report-to run:R7
expect "integrator: step 5 records PASS and sends the report of the integration repo" 0 "^5\. Record and send .*factory-pipeline\.py.? report .*ig-ip\.json.* --task integration:srv --sha <HEAD> --body-file '?[^ ]*ig-ip/docs/plans/ig-ip/report\.md'? --state PASS --send. using the current integration HEAD.*final PASS outcome" dispatch "$IPL" --phase integrate --runner print --report-to run:R7
expect "integrator: step 6 stops on any FAIL and sends BLOCKED naming the failing suite or blocker" 0 "^6\. On any FAIL \(QA, gate NOT READY, CI red, push/PR error\), stop immediately; .*--task integration:srv --sha <HEAD> --body-file '?[^ ]*ig-ip/docs/plans/ig-ip/report\.md'? --state BLOCKED --send.?, naming the failing suite or blocker" dispatch "$IPL" --phase integrate --runner print --report-to run:R7
expect "integrator: the spec requires an outcome line before a BLOCKED report is sent" 0 "Fill the report's first line with BLOCKED and the failing suite or blocker before sending" dispatch "$IPL" --phase integrate --runner print --report-to run:R7
expect "integrator: never merge the PR, tag, force-push or remove a worktree" 0 "^Never merge the PR, tag, force-push or remove a worktree\. Write everything in English\.$" dispatch "$IPL" --phase integrate --runner print --report-to run:R7
expect "integrator: the spec carries the language line" 0 "^Language: write everything in English " dispatch "$IPL" --phase integrate --runner print --report-to run:R7
expect "integrator: the spec carries the test environment line" 0 "^Test environment: set RPG_FACTORY_WORKSPACE=" dispatch "$IPL" --phase integrate --runner print --report-to run:R7
expect "integrator: the QA subagent rule applies to the session" 0 "^Subagents: none in this session \(never: QA runs the checks itself and grades the evidence\)\.$" dispatch "$IPL" --phase integrate --runner print
ichk "integrator: --report-to run:R7 sets run_lead and keeps the task's address" \
  jq -e '.run_lead == "R7" and .tasks.t1 == "R3" and .owner == null' "$IGSTATE/ig-ip/report-to.json"
IQ1=$(python3 -B "$P" dispatch "$IPL" --phase integrate --runner print 2>&1 | tr -d '\r' | grep -E '^tests/run-all\.sh --workspace-only')
IQ2=$(python3 -B "$P" dispatch "$IPL" --task integration:srv --phase qa --sha "$IHEAD" --runner print 2>&1 | tr -d '\r' | grep -E '^tests/run-all\.sh --workspace-only')
ichk "integrator: step 1 prints the integration QA tier command that the integration QA dispatch prints" [ -n "$IQ1" -a "$IQ1" = "$IQ2" ]
expect "integrator: the integration QA tier command is the workspace tier against the plan base" 0 "^tests/run-all\.sh --workspace-only --base main$" dispatch "$IPL" --phase integrate --runner print
expect "integrator: without deliver pr the push, PR and CI watch are skipped and the report says so" 0 "^4\. deliver is not pr: skip push, PR creation and CI watch and say so in the report\.$" dispatch "$IPN" --phase integrate --runner print
refute "integrator: without deliver pr no push or PR command is printed" "git push|gh pr " dispatch "$IPN" --phase integrate --runner print
# a Unity package (root package.json with a 'unity' field; untracked and excluded so the checkout stays clean) keeps its
# run report under Documentation~/plans/<id>/; the same plan in a repo without the field keeps docs/plans/<id>/ (above)
echo package.json >> "$IR/.git/info/exclude"; printf '{"name":"com.example.pkg","unity":"6000.0"}\n' > "$IR/package.json"
expect "integrator: a Unity package repo drafts the report under Documentation~/plans/<id>/" 0 "^3\. Draft Documentation~/plans/ig-ip/report\.md from templates/pipeline/integrator-report\.md " dispatch "$IPL" --phase integrate --runner print
expect "integrator: a Unity package repo stages the report under Documentation~/plans/<id>/ (--lock-only)" 0 "^.?.*factory-pipeline\.py.? integrate .*ig-ip\.json.* --lock-only --repo srv --holder integrator -- git add -- '?Documentation~/plans/ig-ip/report\.md'?.?$" dispatch "$IPL" --phase integrate --runner print
expect "integrator: a Unity package repo commits the report under Documentation~/plans/<id>/ (--lock-only)" 0 "^.?.*factory-pipeline\.py.? integrate .*ig-ip\.json.* --lock-only --repo srv --holder integrator -- git commit -m .docs\(plans\): add run report for ig-ip. -- '?Documentation~/plans/ig-ip/report\.md'?.?$" dispatch "$IPL" --phase integrate --runner print
expect "integrator: a Unity package repo opens the PR with the report under Documentation~/plans/<id>/" 0 "gh pr create \.\.\. --body-file Documentation~/plans/ig-ip/report\.md" dispatch "$IPL" --phase integrate --runner print
expect "integrator: a Unity package repo records the report under Documentation~/plans/<id>/" 0 "^5\. Record and send .*--body-file '?[^ ]*ig-ip/Documentation~/plans/ig-ip/report\.md'? --state PASS --send" dispatch "$IPL" --phase integrate --runner print
refute "integrator: a Unity package repo names no docs/plans/<id>/report.md" "docs/plans/ig-ip/report\.md" dispatch "$IPL" --phase integrate --runner print
rm -f "$IR/package.json"
expect "integrator: --placement child is an Orca child of the integration checkout at its HEAD" 0 "worktree: new-child +base: $IHEAD +\(Orca child of .*ig-ip\)$" dispatch "$IPL" --phase integrate --placement child --runner print
IREPORT=$(python3 -c 'import os,shlex,sys; print(shlex.quote(os.path.join(os.path.abspath(sys.argv[1]), "docs/plans/ig-ip/report.md").replace("\\", "/")))' "$IR" | tr -d '\r')
IPROMPT=$(python3 -B "$P" dispatch "$IPL" --phase integrate --placement child --runner print 2>/dev/null)
ichk "integrator: child PASS report reads the absolute path in the integration checkout" \
  grep -F -- "--body-file $IREPORT --state PASS --send" <<<"$IPROMPT"
ichk "integrator: child BLOCKED report reads the absolute path in the integration checkout" \
  grep -F -- "--body-file $IREPORT --state BLOCKED --send" <<<"$IPROMPT"
expect "integrator: the run lead removes an integrator child after the report" 0 "The run lead removes the integrator's child worktree after the report \(status lists it\); the integrator never removes it" dispatch "$IPL" --phase integrate --placement child --runner print
ichk "integrator: dispatch (shared and child, print) creates no worktree" [ "$(git -C "$IR" worktree list --porcelain | grep '^worktree ')" = "$IWT" ]
gi "$IR" checkout -q main
expect "integrator: the topic checked out nowhere is exit 1 and creates nothing" 1 "integrate phase: no worktree of .* has the integration branch feat/ig-ip checked out" dispatch "$IPL" --phase integrate --runner print
gi "$IR" checkout -q "$ITOPIC"
ichk "integrator: that refusal created no worktree either" [ "$(git -C "$IR" worktree list --porcelain | grep '^worktree ')" = "$IWT" ]

# report --send: record first, then send one line of at most 200 characters (contract section 4)
H10="${ISHA:0:10}"; IBASE=$(git -C "$IR" rev-parse main)
: > "$IG_ORCA_LOG"
PATH="$IGNOORCA" expect "report --send without orca: the record is written, the command is printed, exit 0" 0 "^report: not sent \(orca is not on PATH\): orca orchestration send --to run:R3 --type status --subject 'ig-ip/t1 PASS' --body 'ig-ip/t1 PASS @$H10: t1 done \(details: status\)' --json$" report "$IPL" --task t1 --sha "$ISHA" --body "t1 done" --send
ichk "report --send without orca: the lead report is on disk" jq -e --arg s "$ISHA" '.task == "t1" and .sha == $s and .body == "t1 done" and .summary == "t1 done"' "$IGSTATE/ig-ip/t1__lead-report.json"
ichk "report --send without orca: nothing is sent" [ "$(ig_sends)" = 0 ]
PATH="$IGWITH:$PATH" expect "report --send: the one line is sent to the task's run and printed" 0 "^sent: ig-ip/t1 PASS @$H10: t1 done \(details: status\)$" report "$IPL" --task t1 --sha "$ISHA" --body "t1 done" --send
ichk "report --send: exactly one orca call" [ "$(ig_sends)" = 1 ]
ig_sent "report --send: orca orchestration send --to run:R3 --type status, subject <plan>/<task> <STATE>, body the one line" run:R3 "ig-ip/t1 PASS" "ig-ip/t1 PASS @$H10: t1 done (details: status)"
: > "$IG_ORCA_LOG"
IG_ORCA_FAIL=1 PATH="$IGWITH:$PATH" expect "report --send: a failed send exits 1" 1 "^report: send failed: exit 1: error: run not found$" report "$IPL" --task t1 --sha "$ISHA" --body "t1 retry" --send
ichk "report --send: a failed send leaves the record written first" jq -e '.body == "t1 retry"' "$IGSTATE/ig-ip/t1__lead-report.json"
ichk "report --send: the failed send was tried once" [ "$(ig_sends)" = 1 ]
: > "$IG_ORCA_LOG"
PATH="$IGWITH:$PATH" expect "report --state INTEGRATED --send: STATE is the given state" 0 "^sent: ig-ip/t1 INTEGRATED @$H10: t1 integrated \(details: status\)$" report "$IPL" --task t1 --sha "$ISHA" --body "t1 integrated" --state INTEGRATED --send
ig_sent "report --state INTEGRATED --send: the subject carries the state" run:R3 "ig-ip/t1 INTEGRATED" "ig-ip/t1 INTEGRATED @$H10: t1 integrated (details: status)"
ichk "report --state INTEGRATED: the record keeps the state" jq -e '.state == "INTEGRATED"' "$IGSTATE/ig-ip/t1__lead-report.json"
: > "$IG_ORCA_LOG"
PATH="$IGWITH:$PATH" expect "report --send at a SHA without a verify verdict: NOT_RUN" 0 "^sent: ig-ip/t1 NOT_RUN @${IBASE:0:10}: at base \(details: status\)$" report "$IPL" --task t1 --sha "$IBASE" --body "at base" --send
: > "$IG_ORCA_LOG"
PATH="$IGWITH:$PATH" expect "report --send --to: the address is the given run (the run: prefix is accepted)" 0 "^sent: ig-ip/t1 PASS @$H10: to another run \(details: status\)$" report "$IPL" --task t1 --sha "$ISHA" --body "to another run" --send --to run:R5
ig_sent "report --send --to: orca send goes to run:R5" run:R5 "ig-ip/t1 PASS" "ig-ip/t1 PASS @$H10: to another run (details: status)"
expect "report --to without --send is a usage error" 2 "--to goes with --send" report "$IPL" --task t1 --sha "$ISHA" --body x --to R5
LONG=$(printf 'x%.0s' $(seq 1 400))
: > "$IG_ORCA_LOG"
PATH="$IGWITH:$PATH" pp report "$IPL" --task t1 --sha "$ISHA" --body $'\n\n  first line '"$LONG"$'\nsecond line' --send
IGLINE=$(grep '^sent: ' <<<"$OUT" | tr -d '\r'); IGLINE="${IGLINE#sent: }"
ichk "report --send: the line is at most 200 characters" [ "$RC" = 0 -a "${#IGLINE}" -le 200 -a "${#IGLINE}" -ge 190 ]
ichk "report --send: the long summary is cut, the ' (details: status)' suffix stays" has_ere "$IGLINE" "^ig-ip/t1 PASS @$H10: first line x+\.\.\. \(details: status\)$"
ichk "report --send: the argv body is the same line, at most 200 characters" jq -e --arg line "$IGLINE" '.[9] == $line and (.[9] | length) <= 200' "$IG_ORCA_LOG"

# the integration and run-lead targets
: > "$IG_ORCA_LOG"
for IRESULT in PASS BLOCKED; do
  if [ "$IRESULT" = PASS ]; then IOUTCOME="PASS: https://github.com/example/project/pull/1, CI green"
  else IOUTCOME="BLOCKED: CI red: ci-ok | tests/pipeline.test.sh failed"; fi
  printf '%s\n\n# Run report - ig-ip / srv (integration)\n\nDetails follow.\n' "$IOUTCOME" > "$TMP/ig-outcome-report.md"
  : > "$IG_ORCA_LOG"
  PATH="$IGWITH:$PATH" pp report "$IPL" --task integration:srv --sha "$ISHA" --body-file "$TMP/ig-outcome-report.md" --state "$IRESULT" --send
  ichk "report --send: an integration outcome file ($IRESULT) is recorded and sent" [ "$RC" = 0 ]
  ig_sent "report --send: the integration summary carries the $IRESULT outcome, PR/CI state or failing check" run:R7 "ig-ip/integration:srv $IRESULT" "ig-ip/integration:srv $IRESULT @$H10: $IOUTCOME (details: status)"
  ichk "report --send: the integration record holds the $IRESULT outcome as its summary" jq -e --arg outcome "$IOUTCOME" --arg state "$IRESULT" '.state == $state and .summary == $outcome' "$IGSTATE/ig-ip/integration_srv__lead-report.json"
done
: > "$IG_ORCA_LOG"
expect "report: --task integration:srv is recorded as a report of the repo" 0 "^recorded lead report for integration:srv at $H10: .*integration_srv__lead-report\.json$" report "$IPL" --task integration:srv --sha "$ISHA" --body "integration QA PASS, gate READY" --state BLOCKED
ichk "report: the integration report holds plan, task, sha, summary, body and state" \
  jq -e --arg s "$ISHA" '.plan == "ig-ip" and .task == "integration:srv" and .sha == $s and .summary == "integration QA PASS, gate READY" and .body == "integration QA PASS, gate READY" and .state == "BLOCKED" and (.at | length > 0)' "$IGSTATE/ig-ip/integration_srv__lead-report.json"
expect "report: an integration target of a repo the plan does not have is a usage error" 2 "no repo zz in the plan" report "$IPL" --task integration:zz --sha "$ISHA" --body x
expect "report: --subtask goes only with a plan task" 2 "--subtask goes only with a plan task" report "$IPL" --task integration:srv --subtask s1 --sha "$ISHA" --body x
PATH="$IGWITH:$PATH" expect "report --send of the integration report goes to the run lead's run, state from --state" 0 "^sent: ig-ip/integration:srv BLOCKED @$H10: integration QA PASS, gate READY \(details: status\)$" report "$IPL" --task integration:srv --sha "$ISHA" --body "integration QA PASS, gate READY" --state BLOCKED --send
ig_sent "report --send of the integration report: orca send --to run:R7 (run_lead, not the task's run)" run:R7 "ig-ip/integration:srv BLOCKED" "ig-ip/integration:srv BLOCKED @$H10: integration QA PASS, gate READY (details: status)"
: > "$IG_ORCA_LOG"
PATH="$IGWITH:$PATH" expect "report --send of the integration report without --state: NOT_RUN" 0 "^sent: ig-ip/integration:srv NOT_RUN @$H10: no state \(details: status\)$" report "$IPL" --task integration:srv --sha "$ISHA" --body "no state" --send
expect "report: --task run-lead is recorded" 0 "^recorded lead report for run-lead at $H10: .*run-lead__lead-report\.json$" report "$IPL" --task run-lead --sha "$ISHA" --body "run lead note"
ichk "report: the run lead report holds task run-lead, the sha and the summary" jq -e --arg s "$ISHA" '.task == "run-lead" and .sha == $s and .summary == "run lead note"' "$IGSTATE/ig-ip/run-lead__lead-report.json"
: > "$IG_ORCA_LOG"
PATH="$IGWITH:$PATH" expect "report --send of the run lead report without an owner address: not sent, exit 0" 0 "^report: not sent \(no Orca run address\): orca orchestration send --to 'run:<run id>' --type status --subject 'ig-ip/run-lead NOT_RUN' --body 'ig-ip/run-lead NOT_RUN @$H10: run lead note \(details: status\)' --json$" report "$IPL" --task run-lead --sha "$ISHA" --body "run lead note" --send
ichk "report --send without an address: nothing is sent" [ "$(ig_sends)" = 0 ]
jq '.owner = "OWN1"' "$IGSTATE/ig-ip/report-to.json" > "$TMP/ig-report-to.json" && cp "$TMP/ig-report-to.json" "$IGSTATE/ig-ip/report-to.json"
PATH="$IGWITH:$PATH" expect "report --send of the run lead report goes to the owner's run" 0 "^sent: ig-ip/run-lead NOT_RUN @$H10: run lead note \(details: status\)$" report "$IPL" --task run-lead --sha "$ISHA" --body "run lead note" --send
ig_sent "report --send of the run lead report: orca send --to run:OWN1" run:OWN1 "ig-ip/run-lead NOT_RUN" "ig-ip/run-lead NOT_RUN @$H10: run lead note (details: status)"

# status shows both reports
expect "status: the integration report is a note on the repo's task row" 0 "^ +note: integration report: [0-9TZ:-]+ @$H10 NOT_RUN no state$" status "$IPL"
expect "status: the run lead report is a Run lead line" 0 "^Run lead: [0-9TZ:-]+ @$H10 run lead note$" status "$IPL"
ichk_json "status --json: integration_reports.srv has at, sha, state and summary" '.integration_reports.srv | (.sha == $s and .state == "NOT_RUN" and .summary == "no state" and (.at | length > 0))' --arg s "$ISHA"
ichk_json "status --json: run_lead_report has at, sha and summary" '.run_lead_report | (.sha == $s and .summary == "run lead note" and (.at | length > 0))' --arg s "$ISHA"

# a FAIL verdict at the SHA: the line carries FAIL
python3 -B "$P" verdict "$IPL" --task t1 --phase review --sha "$ISHA" --by codex --state FAIL >/dev/null
: > "$IG_ORCA_LOG"
PATH="$IGWITH:$PATH" expect "report --send with a FAIL verify verdict at that SHA: FAIL" 0 "^sent: ig-ip/t1 FAIL @$H10: t1 after fail \(details: status\)$" report "$IPL" --task t1 --sha "$ISHA" --body "t1 after fail" --send

case_end integrate
fi

if has_case board; then
case_start
echo "-- board: plan-path record, board, status --brief, dispatch --phase run-lead"
# A private state dir: the board lists every recorded plan of the state dir, so no plan of another case may show up.
BD_OLD_STATE="$RPG_FACTORY_STATE_DIR"; export RPG_FACTORY_STATE_DIR="$TMP/bd-state"
BDP="$RPG_FACTORY_STATE_DIR/pipeline"
bchk() { local n="$1"; shift; if "$@" >/dev/null 2>&1; then pass=$((pass + 1)); echo "PASS  $n"; else fail=$((fail + 1)); echo "FAIL  $n"; fi; }
# bd_run <args...>: BDRC, BDOUT (stdout only) and BDERR (stderr only) of `factory-pipeline.py <args>`
bd_run() { python3 -B "$P" "$@" >"$TMP/bd.out" 2>"$TMP/bd.err"; BDRC=$?; BDOUT=$(<"$TMP/bd.out"); BDERR=$(<"$TMP/bd.err"); }
# bd_out <name> <rc> <ere> <args...>: exit code, and an ERE that one stdout line matches ('-' = no pattern)
bd_out() {
  local n="$1" want="$2" pat="$3"; shift 3; bd_run "$@"
  if [ "$BDRC" = "$want" ] && { [ "$pat" = - ] || has_ere "$BDOUT" "$pat"; }; then pass=$((pass + 1)); echo "PASS  $n"
  else fail=$((fail + 1)); echo "FAIL  $n (rc=$BDRC, want $want, pattern '$pat')"; sed 's/^/      /' <<<"$BDOUT" | head -20; sed 's/^/      err: /' <<<"$BDERR" | head -10; fi
}
# bd_err <name> <rc> <ere> <args...>: exit code, and an ERE that one stderr line matches; stdout must stay empty
bd_err() {
  local n="$1" want="$2" pat="$3"; shift 3; bd_run "$@"
  if [ "$BDRC" = "$want" ] && [ -z "$BDOUT" ] && has_ere "$BDERR" "$pat"; then pass=$((pass + 1)); echo "PASS  $n"
  else fail=$((fail + 1)); echo "FAIL  $n (rc=$BDRC, want $want, pattern '$pat', stdout '${BDOUT:0:80}')"; sed 's/^/      err: /' <<<"$BDERR" | head -10; fi
}
# bd_no <name> <ere>: the last bd_run's stdout has no line matching the ERE
bd_no() { if has_ere "$BDOUT" "$2"; then fail=$((fail + 1)); echo "FAIL  $1 (found '$2')"; sed 's/^/      /' <<<"$BDOUT" | head -20; else pass=$((pass + 1)); echo "PASS  $1"; fi; }
# bd_json <name> <jq filter> [jq args]: the filter holds (jq -e) on the stdout of the last bd_run
bd_json() {
  local n="$1" f="$2"; shift 2
  if jq -e "$@" "$f" "$TMP/bd.out" >/dev/null 2>&1; then pass=$((pass + 1)); echo "PASS  $n"
  else fail=$((fail + 1)); echo "FAIL  $n"; head -c 600 "$TMP/bd.out" | sed 's/^/      /'; fi
}
# bd_repo <name> [topic]: a repo on main with one commit; with a topic, the topic is checked out in it
bd_repo() {
  git init -q -b main "$TMP/$1"; echo base > "$TMP/$1/README.md"; gi "$TMP/$1" add -A; gi "$TMP/$1" commit -qm base
  [ -z "${2:-}" ] || gi "$TMP/$1" checkout -qb "$2"
}
# bd_plan <id> <repo name> [extra task json]: the plan file $TMP/<id>.json, topic feat/<id>, task t1 (owns own/)
bd_plan() {
  printf '%s\n' "{\"schema\":\"rpg-factory.pipeline-plan/1\",\"id\":\"$1\",\"title\":\"Board\",\"topic\":\"feat/$1\",\"repos\":{\"srv\":{\"path\":\"$TMP/$2\",\"base\":\"main\"}},\"tasks\":[{\"id\":\"t1\",\"repo\":\"srv\",\"objective\":\"o\",\"paths\":[\"own/\"],\"acceptance\":[\"a\"]}${3:+,$3}]}" > "$TMP/$1.json"
}
# bd_files: every file of the state dir with size and mtime (a board run must leave it unchanged)
bd_files() { find "$RPG_FACTORY_STATE_DIR" -type f -printf '%p %s %T@\n' 2>/dev/null | sort; }

# the plans: bd-done (its topic is merged into main and deleted: nothing left), bd-live (two tasks, topic checked out),
# bd-nock (never started: no topic or task branch or report), bd-nock2 (topic exists but is checked out nowhere), bd-gone and bd-bad
bd_repo bd-done feat/bd-done; echo x > "$TMP/bd-done/x"; gi "$TMP/bd-done" add -A; gi "$TMP/bd-done" commit -qm x
gi "$TMP/bd-done" checkout -q main; gi "$TMP/bd-done" merge -q --ff-only feat/bd-done; gi "$TMP/bd-done" branch -q -d feat/bd-done
bd_repo bd-live feat/bd-live; bd_repo bd-nock; bd_repo bd-nock2; git -C "$TMP/bd-nock2" branch feat/bd-nock2
bd_plan bd-done bd-done
bd_plan bd-live bd-live '{"id":"t2","repo":"srv","objective":"o","paths":["own2/"],"acceptance":["a"],"deps":["t1"]}'
bd_plan bd-nock bd-nock; bd_plan bd-nock2 bd-nock2; bd_plan bd-gone bd-nock; bd_plan bd-bad bd-nock

# nothing is recorded yet: the board is empty, and neither board nor status records a plan path
bd_out "board: no recorded plan is an empty board" 0 '^Board: 0 plan\(s\)$' board
bd_run board --json
bd_json "board --json: no plan is {schema, plans [], hidden 0, skipped_paths 0}" '.schema == "rpg-factory.pipeline-board/1" and .plans == [] and .hidden == 0 and .skipped_paths == 0'
bd_run status "$TMP/bd-live.json"
bchk "status records no plan path" [ ! -e "$BDP/bd-live/plan-path" ]

# status --brief: one line per task, then the Context line, nothing else
bd_run status "$TMP/bd-live.json" --brief; BDBRIEF="$BDOUT"
bchk "status --brief: exit 0" [ "$BDRC" = 0 ]
bchk "status --brief: a startable task is '<id> <phase> <next owner> <next action>'" has_ere "$BDBRIEF" '^t1 pending run lead dispatch --task t1 --phase lead$'
bchk "status --brief: a waiting task with no next keeps its task lead owner" has_ere "$BDBRIEF" '^t2 pending task lead wait$'
bchk "status --brief: the Context line closes the output" has_ere "$(tail -n 1 <<<"$BDBRIEF")" '^Context: '
bchk "status --brief: two tasks and the Context line are exactly three lines" [ "$(wc -l <<<"$BDBRIEF" | tr -d ' ')" = 3 ]
bd_no "status --brief: no model, note, next or plan header line" '^(model:|Pipeline |  |Next:|Ready wave:|Workers:)'
bd_err "status --brief with --json is a usage error" 2 'mutually exclusive' status "$TMP/bd-live.json" --brief --json
bd_run status "$TMP/bd-live.json" --json
bd_json "status --json is unchanged by --brief: the same plan and tasks, no brief line" '.plan == "bd-live" and (.tasks | length) == 2 and .tasks[0].id == "t1"'
jq '.schema = "invalid"' "$TMP/bd-live.json" > "$TMP/bd-invalid.json"
bd_out "status --brief: INVALID includes its first error" 1 '^INVALID .+' status "$TMP/bd-invalid.json" --brief
bchk "status --brief: INVALID is followed only by Context" bash -c '[ "$(wc -l < "$1")" -eq 2 ] && tail -n 1 "$1" | grep -q "^Context: "' _ "$TMP/bd.out"

# Direct cases cover every owner, including chained XS QA and commands with misleading path/argument words.
cat > "$TMP/bd-helpers.py" <<'PY'
import json, os, sys
from types import SimpleNamespace

sys.path.insert(0, os.path.join(sys.argv[1], 'scripts', 'lib'))
import pipeline_board as b

prefix = 'python3 -B "some path/factory-pipeline.py" --registry none '
cases = [
    (prefix + 'verdict p --task t1 --phase qa --note "tier XS: lead ran task suites"', 'run lead', 'verdict --task t1 --phase qa'),
    ('cd "a path" && tests/run-all.sh --affected && ' + prefix + 'verdict p --task t1 --phase qa --note "tier XS: lead ran task suites"', 'run lead', 'verdict --task t1 --phase qa'),
    (prefix + 'validate p && ' + prefix + 'cleanup p', 'run lead', 'cleanup'),
    ('git -C "merge path" branch feat/topic main', 'run lead', 'branch'),
    ('git -C repo merge --no-ff feat/task', 'run lead', 'merge feat/task'),
    ('git -C repo merge feat/dep', 'task lead', 'merge feat/dep'),
    (prefix + 'verdict p --task t1 --phase review', 'task lead', 'verdict --task t1 --phase review'),
    (prefix + 'verdict p --task integration:srv --phase qa', 'integrator', 'verdict --task integration:srv --phase qa'),
    (prefix + 'report p --task run-lead', 'run lead', 'report --task run-lead'),
    (prefix + 'report p --task integration:srv', 'integrator', 'report --task integration:srv'),
    (prefix + 'report p --task t1', 'task lead', 'report --task t1'),
    (prefix + 'sync p --task t1', 'task lead', 'sync --task t1'),
    (prefix + 'cleanup p', 'run lead', 'cleanup'),
    (prefix + 'validate p', 'run lead', 'validate'),
    (prefix + 'gate p', 'integrator', 'gate'),
    (prefix + 'dispatch p --task t1 --phase verify', 'task lead', 'dispatch --task t1 --phase verify'),
    (prefix + 'dispatch p --task t1 --phase lead', 'run lead', 'dispatch --task t1 --phase lead'),
    (prefix + 'recover "integrate" --task t1', 'run lead', 'recover --task t1'),
    ('helper recover --task t1', 'run lead', 'recover --task t1'),
    ('orca orchestration worker-release --dispatch ctx1', 'run lead', 'worker-release'),
]
for command, owner, action in cases:
    actual = b.next_action({'phase': 'pending', 'next': command})
    assert actual == (owner, action), (command, actual, (owner, action))
actual = b.next_action({'phase': 'candidate', 'next': prefix + 'dispatch p --task t1 --phase review'})
assert actual == ('run lead', 'dispatch --task t1 --phase review'), actual
assert b.next_action({'notes': ['waits for t1']}) == ('task lead', 'wait')
assert b.next_action({'notes': ['BLOCKED: needs owner action']}) == ('owner', 'wait')

# A spec/output failure must preserve the owner; the emitters themselves still see the old owner on success.
folder = os.path.join(sys.argv[2], 'bd-helper-state')
os.makedirs(folder)
address_path = os.path.join(folder, 'report-to.json')
initial = {'owner': 'OLD', 'run_lead': 'RL', 'tasks': {'t1': 'RL'}}
with open(address_path, 'w', encoding='utf-8') as f:
    json.dump(initial, f)
plan = {'id': 'helper/plan', 'topic': 'feat/helper', '_path': os.path.join(sys.argv[2], 'bd-live.json'),
        'tasks': [{'repo': 'srv'}]}
h = SimpleNamespace(
    verdict_dir=lambda p: folder,
    repo_info=lambda *args: {'path': sys.argv[2], 'worktrees': False},
    dispatch_route=lambda *args, **kw: {'agent': 'claude'},
    session_model=lambda *args: None,
    pipeline_argv=lambda *args: ['python3', '-B', 'factory-pipeline.py'],
    with_session_lines=lambda a, prompt, reg: prompt,
)
def old_owner():
    with open(address_path, encoding='utf-8') as f:
        assert json.load(f) == initial
def fail(*args):
    old_owner()
    raise OSError('injected handoff failure')
def emitted(*args):
    old_owner()
def args(runner):
    return SimpleNamespace(task=None, subplan=None, subtask=None, sha=None, paths=None, placement=None,
                           report_to='run:NEW', resume=False, runner=runner)
for stage in ('spec', 'orca-output', 'print-output'):
    h.orca_prompt = fail if stage == 'spec' else lambda a, prompt, plan: prompt
    h.emit_lead_handoff = fail if stage == 'orca-output' else emitted
    h.emit = fail if stage == 'print-output' else emitted
    try:
        b.dispatch_run_lead(args('print' if stage == 'print-output' else 'orca'), {}, plan, {}, h)
    except OSError:
        old_owner()
    else:
        raise AssertionError('injected failure did not propagate: ' + stage)
h.emit_lead_handoff = emitted
b.dispatch_run_lead(args('orca'), {}, plan, {}, h)
with open(address_path, encoding='utf-8') as f:
    assert json.load(f) == dict(initial, owner='NEW')
b.record_plan_path(plan, h)
with open(os.path.join(folder, 'plan-path'), encoding='utf-8') as f:
    assert f.read() == os.path.abspath(plan['_path']) + '\n'
print('21 command owner cases; waits keep owners; spec/output failures preserve owner; successful emit records owner; shared verdict directory')
PY
bchk "board helpers: explicit owners, XS chained QA, missing-topic branch, unknown verbs and atomic handoff ownership" python3 -B "$TMP/bd-helpers.py" "$ROOT" "$TMP"

# the plan-path record: every dispatch of a valid plan, any phase and runner, records the absolute path
bd_run dispatch "$TMP/bd-live.json" --task t1 --phase lead --runner print --report-to RL7
bd_run dispatch "$TMP/bd-done.json" --task t1 --phase lead --runner print
pathrec() { python3 -c 'import os, sys
v = open(sys.argv[1], encoding="utf-8").read(); p = v[:-1]
assert v.endswith("\n") and "\n" not in p and os.path.isabs(p) and os.path.isfile(p) and os.path.samefile(p, sys.argv[2]), v' "$1" "$2"; }
bchk "plan-path: dispatch records the plan file's absolute path, one newline-terminated line, for bd-live" pathrec "$BDP/bd-live/plan-path" "$TMP/bd-live.json"
bchk "plan-path: dispatch records it for bd-done too" pathrec "$BDP/bd-done/plan-path" "$TMP/bd-done.json"
BDBEFORE=$(<"$BDP/bd-live/plan-path")
bd_run dispatch "$TMP/bd-live.json" --task t1 --phase lead --runner print
bchk "plan-path: a second dispatch rewrites the same content" [ "$(<"$BDP/bd-live/plan-path")" = "$BDBEFORE" ]
bd_err "run-lead dispatch without an integration checkout still records the plan path (exit 1, before anything is emitted)" 1 'run-lead phase: no worktree' dispatch "$TMP/bd-nock.json" --phase run-lead --runner print
bchk "plan-path: recorded by the refused run-lead dispatch" pathrec "$BDP/bd-nock/plan-path" "$TMP/bd-nock.json"
bd_run validate "$TMP/bd-gone.json"
bchk "plan-path: validate records none" [ ! -e "$BDP/bd-gone/plan-path" ]

# A completed plan keeps its report after its merged topic branch is deleted.
BD_DONE_SHA=$(git -C "$TMP/bd-done" rev-parse main)
bd_run report "$TMP/bd-done.json" --task t1 --sha "$BD_DONE_SHA" --body "task completed before cleanup"
bchk "board fixture: the done plan has a task report" [ "$BDRC" = 0 ]

# board, stage 1: three recorded plans: bd-live and never-started bd-nock visible, bd-done hidden
bd_out "board: the completed plan with nothing left is hidden, and the header counts it" 0 '^Board: 2 plan\(s\) \(1 done hidden; --all shows them\)$' board
bd_no "board: the done plan has no line without --all" '^bd-done '
bd_out "board: a never-started plan stays visible without --all even when cleanup is CLEAN" 0 \
  '^bd-nock  run -  pending 1  next: run lead: dispatch --task t1 --phase lead  blockers 0  -  age -$' board
bd_run board --json
bd_json "board --json: the never-started plan is CLEAN but visible without reports" '.plans[] | select(.plan == "bd-nock") | .cleanup == "CLEAN" and .newest_report_at == null and .age_seconds == null'
bd_out "board: a plan with nothing started: run lead run, pending count, run-lead owner dispatching the first task, no blockers, no report, no age" 0 \
  '^bd-live  run RL7  pending 2  next: run lead: dispatch --task t1 --phase lead  blockers 0  -  age -$' board
bd_out "board --all: also lists the done plan, and the header drops the hidden count" 0 '^Board: 3 plan\(s\)$' board --all
bd_out "board --all: the done plan has no run lead run but retains its report age" 0 '^bd-done  run -  pending 1  next: run lead: dispatch --task t1 --phase lead  blockers 0  -  age [0-9]+[smhd]$' board --all

# board, stage 2: bd-live in flight: t1 reviewed with a FAIL, a lead report, an integration report, a run-lead report
git -C "$TMP/bd-live" worktree add -q -b feat/bd-live-t1 "$TMP/bd-live-t1" feat/bd-live
mkdir -p "$TMP/bd-live-t1/own"; echo 1 > "$TMP/bd-live-t1/own/a"; gi "$TMP/bd-live-t1" add -A; gi "$TMP/bd-live-t1" commit -qm "feat: t1"
BDSHA=$(git -C "$TMP/bd-live-t1" rev-parse HEAD)
python3 -B "$P" report "$TMP/bd-live.json" --task t1 --sha "$BDSHA" --body "t1 done" >/dev/null
python3 -B "$P" verdict "$TMP/bd-live.json" --task t1 --phase review --sha "$BDSHA" --by codex --state FAIL >/dev/null
printf 'https://github.com/example/project/pull/12, CI green\n\nDetails follow.\n' > "$TMP/bd-ir.md"
python3 -B "$P" report "$TMP/bd-live.json" --task integration:srv --sha "$BDSHA" --body-file "$TMP/bd-ir.md" --state PASS >/dev/null
bd_out "board: an in-flight plan: phase counts in phase order, next owner and action, blockers, the PR/CI line and the report age" 0 \
  '^bd-live  run RL7  pending 1 reviewed 1  next: task lead: dispatch --task t1 --phase lead  blockers [1-9][0-9]*  integration PASS https://github.com/example/project/pull/12, CI green  age [0-9]+[smhd]$' board
bd_run status "$TMP/bd-live.json" --brief
bchk "status --brief: a reviewed task's next belongs to its task lead" has_ere "$BDOUT" '^t1 reviewed task lead dispatch --task t1 --phase lead$'
bchk "status --brief: a pending task's lead dispatch belongs to the run lead" has_ere "$BDOUT" '^t2 pending run lead dispatch --task t2 --phase lead$'

# board --json: the schema fields
bd_run board --json
bd_json "board --json: schema, hidden and skipped_paths" '.schema == "rpg-factory.pipeline-board/1" and .hidden == 1 and .skipped_paths == 0 and (.plans | length) == 2'
bd_json "board --json: plan, path, topic, run_lead, validity" '.plans[0] | .plan == "bd-live" and .topic == "feat/bd-live" and .run_lead == "RL7" and .valid == true and .error == null and (.path | endswith("bd-live.json"))'
bd_json "board --json: phases holds a count for every phase" '.plans[0].phases == {"pending": 1, "implementing": 0, "candidate": 0, "reviewed": 1, "integrated": 0, "qa": 0}'
bd_json "board --json: next has owner, action and the full command" '.plans[0].next | .owner == "task lead" and .action == "dispatch --task t1 --phase lead" and (.command | contains("--task t1 --phase lead"))'
bd_json "board --json: blockers counts the FAIL notes" '.plans[0].blockers >= 1'
bd_json "board --json: integration is the newest integration report record" '.plans[0].integration | .state == "PASS" and .sha == $s and (.summary | startswith("https://github.com/example/project/pull/12"))' --arg s "$BDSHA"
bd_json "board --json: newest_report_at is an ISO time and age_seconds a small number" '.plans[0] | (.newest_report_at | test("^[0-9]{4}-[0-9]{2}-[0-9]{2}T")) and (.age_seconds | type) == "number" and .age_seconds >= 0 and .age_seconds < 3600'
bd_json "board --json: cleanup is LEFTOVER while the plan has its worktrees" '.plans[0].cleanup == "LEFTOVER"'
bd_run board --json --all
bd_json "board --json --all: shows the done plan, cleanup CLEAN, saved report age, no run lead, hidden 0" '.hidden == 0 and (.plans | length) == 3 and (.plans[] | select(.plan == "bd-done") | .cleanup == "CLEAN" and .valid == true and (.newest_report_at | type) == "string" and (.age_seconds | type) == "number" and .age_seconds >= 0 and .integration == null and .phases.pending == 1 and (.run_lead == "-" or .run_lead == null))'

# the board is read-only: no write into the state dir, no repo change, no network git command
bd_files > "$TMP/bd-files.before"; BDGIT=$(git -C "$TMP/bd-live" status --porcelain; git -C "$TMP/bd-live-t1" status --porcelain)
rm -f "$TMP/bd-git.trace"; GIT_TRACE="$TMP/bd-git.trace" bd_run board --all
bd_files > "$TMP/bd-files.after"
bchk "board: leaves every file of the state dir as it was" cmp -s "$TMP/bd-files.before" "$TMP/bd-files.after"
bchk "board: leaves the repos clean" [ "$BDGIT" = "$(git -C "$TMP/bd-live" status --porcelain; git -C "$TMP/bd-live-t1" status --porcelain)" ]
bchk "board: ran git (the trace is not empty)" [ -s "$TMP/bd-git.trace" ]
bchk "board: runs no fetch, ls-remote, pull, push or clone" bash -c '! grep -qE "git( -C [^ ]+)?( -c [^ ]+)* (fetch|ls-remote|pull|push|clone)( |$)" "$1"' _ "$TMP/bd-git.trace"

# a plan file that is gone is skipped (a note on stderr), an unreadable plan is one INVALID line, neither fails the board
bd_run dispatch "$TMP/bd-gone.json" --task t1 --phase lead --runner print
bd_run dispatch "$TMP/bd-bad.json" --task t1 --phase lead --runner print
rm -f "$TMP/bd-gone.json"; printf '{ not json' > "$TMP/bd-bad.json"
bd_out "board: a plan whose file is gone is skipped, one unreadable plan is one INVALID line, the board exits 0" 0 '^bd-bad  INVALID  .+$' board
bchk "board: the skipped path is reported on stderr" has_ere "$BDERR" '^skipped 1 plan path\(s\) no longer on disk$'
bchk "board: the header counts the INVALID plan and the hidden done plan" has_ere "$BDOUT" '^Board: 3 plan\(s\) \(1 done hidden; --all shows them\)$'
bchk "board: the other plan keeps its line" has_ere "$BDOUT" '^bd-live  run RL7  '
bd_no "board: the missing plan has no line" '^bd-gone '
bd_run board --json
bd_json "board --json: skipped_paths 1 and the bad plan is an entry with valid false and an error" '.skipped_paths == 1 and (.plans | length) == 3 and (.plans[] | select(.plan == "bd-bad") | .valid == false and (.error | length) > 0 and .next.owner == "-")'

# dispatch --phase run-lead: a launch in the integration checkout
bd_run dispatch "$TMP/bd-live.json" --phase run-lead --runner print
bchk "run-lead: exit 0" [ "$BDRC" = 0 ]
bchk "run-lead: the launch is in the existing integration checkout, no new worktree" has_ere "$BDOUT" '^# agent: .*worktree: path:.*bd-live .*\(the integration checkout\)$'
bchk "run-lead: the spec names the plan, its title, the topic and the integration checkout" has_ere "$BDOUT" '^Run lead for plan bd-live \(Board\), branch feat/bd-live, integration checkout .*bd-live\.$'
bchk "run-lead: the spec points at delivery.md and pipeline-cli.md" has_ere "$BDOUT" 'skills/delivery/references/delivery\.md.*docs/pipeline-cli\.md'
bchk "run-lead: the spec polls status --brief" has_ere "$BDOUT" 'Poll `.*factory-pipeline\.py.* status .*bd-live\.json.* --brief`'
bchk "run-lead: the spec polls board" has_ere "$BDOUT" '`.*factory-pipeline\.py.* board`'
bchk "run-lead: the spec waits with orca-wait.sh --brief" has_ere "$BDOUT" 'scripts/orca-wait\.sh --run <your run> --brief'
bchk "run-lead: the spec names the plan file" has_ere "$BDOUT" '^Plan file: .*bd-live\.json\.$'
bchk "run-lead: the spec reports with report --task run-lead --send" has_ere "$BDOUT" 'report .*bd-live\.json.* --task run-lead --sha .* --body-file .* --send`'
bd_no "run-lead: no owner address without --report-to" ' --send --to '
bchk "run-lead: --resume is not set, so no last report is shown" bash -c '! grep -q "Last run-lead report" "$1"' _ "$TMP/bd.out"
bchk "run-lead: the route is the lead step (model line on stderr)" has_ere "$BDERR" '^model: run-lead lead -> '

# --report-to: the owner's run in the spec and in report-to.json, the other keys kept
bd_run dispatch "$TMP/bd-live.json" --phase run-lead --runner print --report-to OWN9
bchk "run-lead --report-to: the report command sends to the owner's run" has_ere "$BDOUT" 'report .*--task run-lead .* --send --to OWN9`'
bchk "run-lead --report-to: report-to.json holds the owner and keeps run_lead and tasks" \
  jq -e '.owner == "OWN9" and .run_lead == "RL7" and .tasks.t1 == "RL7"' "$BDP/bd-live/report-to.json"
bd_run dispatch "$TMP/bd-live.json" --phase run-lead --runner print --report-to run:OWN8
bchk "run-lead --report-to run:<id>: the run: prefix is not stored" jq -e '.owner == "OWN8"' "$BDP/bd-live/report-to.json"
bd_out "board: the run lead run stays the one of report-to.json's run_lead, not the owner" 0 '^bd-live  run RL7  ' board

# --resume: the last run-lead report, or the note that there is none
bd_run dispatch "$TMP/bd-live.json" --phase run-lead --runner print --resume
bchk "run-lead --resume: without a report it says so" has_ere "$BDOUT" '^no run-lead report recorded$'
python3 -B "$P" report "$TMP/bd-live.json" --task run-lead --sha "$BDSHA" --body "run lead note" >/dev/null
bd_run dispatch "$TMP/bd-live.json" --phase run-lead --runner print --resume
bchk "run-lead --resume: the last run-lead report is in the spec" has_ere "$BDOUT" '^Last run-lead report:$'
bchk "run-lead --resume: with its summary and sha" bash -c 'grep -q "\"summary\": \"run lead note\"" "$1" && grep -q "\"sha\": \"$2\"" "$1"' _ "$TMP/bd.out" "$BDSHA"
cp "$BDP/bd-live/report-to.json" "$TMP/bd-addresses.json"
jq 'del(.run_lead)' "$TMP/bd-addresses.json" > "$BDP/bd-live/report-to.json"
jq '.sender = "run:REPORT7"' "$BDP/bd-live/run-lead__lead-report.json" > "$TMP/bd-run-report.json"
cp "$TMP/bd-run-report.json" "$BDP/bd-live/run-lead__lead-report.json"
bd_out "board: no run_lead address falls back to the run-lead report sender" 0 '^bd-live  run REPORT7  ' board
cp "$TMP/bd-addresses.json" "$BDP/bd-live/report-to.json"
bd_out "board: report-to run_lead takes precedence over a report sender" 0 '^bd-live  run RL7  ' board
jq 'del(.run_lead)' "$TMP/bd-addresses.json" > "$BDP/bd-live/report-to.json"
jq 'del(.sender)' "$TMP/bd-run-report.json" > "$BDP/bd-live/run-lead__lead-report.json"
bd_out "board: no Run in either record stays unknown despite an owner address" 0 '^bd-live  run -  ' board
cp "$TMP/bd-addresses.json" "$BDP/bd-live/report-to.json"
bd_run dispatch "$TMP/bd-live.json" --phase run-lead --runner print
bchk "run-lead: without --resume the report is not in the spec" bash -c '! grep -q "Last run-lead report" "$1"' _ "$TMP/bd.out"

# --runner orca: the launch command in the checkout, the spec in a persisted file
bd_out "run-lead --runner orca: orca agent launch in the integration checkout" 0 \
  "^orca agent launch --agent [a-z]+ --worktree path:.*bd-live --prompt 'Read your task spec at .*\.md and follow it\.'.* --json\$" dispatch "$TMP/bd-live.json" --phase run-lead --runner orca
BDSPEC=$(read_spec "$BDOUT")
bchk "run-lead --runner orca: the persisted spec is the run lead's" has_ere "$BDSPEC" '^Run lead for plan bd-live \(Board\), branch feat/bd-live, integration checkout '
bchk "run-lead --runner orca: the persisted spec waits with --brief" has_ere "$BDSPEC" 'orca-wait\.sh --run <your run> --brief'

# usage errors
for BDARG in '--task t1' '--subtask s1' '--sha abc' '--placement child' '--subplan x.json'; do
  bd_err "run-lead with $BDARG is a usage error" 2 '^factory-pipeline: --phase run-lead takes no --task/--subplan/--subtask/--sha/--paths/--placement$' dispatch "$TMP/bd-live.json" --phase run-lead --runner print $BDARG
done
bd_err "run-lead with --paths is a usage error" 2 '--paths' dispatch "$TMP/bd-live.json" --phase run-lead --runner print --paths own/
bd_err "--resume goes only with --phase lead or run-lead" 2 '--resume goes only with --phase lead or run-lead' dispatch "$TMP/bd-live.json" --task t1 --phase implement --runner print --resume

# no integration checkout: exit 1, the git worktree add command on stderr, nothing on stdout, no spec written
bd_err "run-lead without an integration checkout: exit 1, names the checkout and the branch" 1 'run-lead phase: no worktree of .*bd-nock has the integration branch feat/bd-nock checked out\. Create it: ' dispatch "$TMP/bd-nock.json" --phase run-lead --runner print
bchk "run-lead without an integration checkout: the remedy is git worktree add --no-track -b <topic> <path> <base>" has_ere "$BDERR" 'git -C .*bd-nock.* worktree add --no-track -b feat/bd-nock .*feat-bd-nock.* main'
bchk "run-lead without an integration checkout: no spec file is written" [ ! -e "$BDP/bd-nock/specs" ]
bd_err "run-lead with --runner orca without a checkout: same refusal, nothing on stdout" 1 'run-lead phase: no worktree of ' dispatch "$TMP/bd-nock.json" --phase run-lead --runner orca
bd_err "run-lead when the topic branch exists but is checked out nowhere: worktree add <path> <topic>, without -b" 1 'worktree add .*feat-bd-nock2.* feat/bd-nock2$' dispatch "$TMP/bd-nock2.json" --phase run-lead --runner print
bchk "run-lead with an existing topic branch: no --no-track -b in the remedy" bash -c '! grep -q -- "--no-track -b" "$1"' _ "$TMP/bd.err"

# Exercise the derived next commands through the public brief and board views as well as the helper cases above.
bd_repo bd-xs feat/bd-xs; bd_plan bd-xs bd-xs
jq '.tier = "XS" | .tasks[0].paths = ["docs/note.md"]' "$TMP/bd-xs.json" > "$TMP/bd-xs-edit.json"
mv "$TMP/bd-xs-edit.json" "$TMP/bd-xs.json"
mkdir -p "$TMP/bd-xs/docs"; echo note > "$TMP/bd-xs/docs/note.md"
gi "$TMP/bd-xs" add docs/note.md; gi "$TMP/bd-xs" commit -qm "docs: note"
BDXS_SHA=$(git -C "$TMP/bd-xs" rev-parse HEAD)
bd_out "status --brief: tier XS candidate review dispatch belongs to the run lead" 0 \
  '^t1 candidate run lead dispatch --task t1 --phase review$' status "$TMP/bd-xs.json" --brief
bd_run verdict "$TMP/bd-xs.json" --task t1 --phase review --sha "$BDXS_SHA" --by codex --state PASS
bd_out "status --brief: tier XS QA belongs to the run lead and names verdict" 0 \
  '^t1 integrated run lead verdict --task t1 --phase qa$' status "$TMP/bd-xs.json" --brief
bd_run dispatch "$TMP/bd-xs.json" --phase run-lead --runner print
bd_out "board: tier XS QA belongs to the run lead and names verdict" 0 \
  '^bd-xs .*next: run lead: verdict --task t1 --phase qa ' board
git -C "$TMP/bd-nock" worktree add -q -b feat/bd-nock-t1 "$TMP/bd-nock-t1" main
mkdir -p "$TMP/bd-nock-t1/own"; echo change > "$TMP/bd-nock-t1/own/a"
gi "$TMP/bd-nock-t1" add own/a; gi "$TMP/bd-nock-t1" commit -qm "feat: task"
BDNOCK_SHA=$(git -C "$TMP/bd-nock-t1" rev-parse HEAD)
bd_run verdict "$TMP/bd-nock.json" --task t1 --phase review --sha "$BDNOCK_SHA" --by claude --state PASS
bd_out "status --brief: missing topic branch belongs to the run lead and names branch" 0 \
  '^t1 reviewed run lead branch$' status "$TMP/bd-nock.json" --brief
bd_out "board: missing topic branch belongs to the run lead and names branch" 0 \
  '^bd-nock .*next: run lead: branch ' board

export RPG_FACTORY_STATE_DIR="$BD_OLD_STATE"
case_end board
fi
[ "$reused" = 0 ] || echo "capture once: $reused assertion(s) reused the output of the identical command before them"
total=$((pass + fail)); echo "pipeline tests: $total run, $pass passed, $fail failed"
[ "$total" -gt 0 ] && [ "$fail" -eq 0 ]
