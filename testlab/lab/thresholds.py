"""Every limit the test lab grades against, with where it comes from: testlab/docs/THRESHOLDS.md.

The document is generated from this module and the scenario files (`testlab.py thresholds --write`),
and a unit test fails when it is out of date, so a new or changed limit cannot go undocumented.
A source is either a derivation (configuration, content, a measurement with its run ids) or
"policy, unvalidated": a reviewable choice nobody has measured against.
"""

from __future__ import annotations

import json

from . import analyze, hostguard, scenarios

POLICY = "policy, unvalidated"

# (check, parameter) -> source. Parameters a scenario sets; defaults are in CHECK_DEFAULTS.
SOURCES = {
    ("position_divergence", "p95"): f"{POLICY} (remote 0.35, local 0.5)",
    ("position_divergence", "max"): f"{POLICY} (remote 1.0, local 1.5)",
    ("position_divergence", "skip_first_s"): "S11: end of the restart grace window (scenario timing)",
    ("render_jumps", "max_local"): f"{POLICY}: any local major jump is a defect",
    ("render_jumps", "max_remote_per_client_min"): f"{POLICY} (2.0); S14: 0, the only teleports are the scripted respawns",
    ("render_jumps", "skip_first_s"): "S11: end of the restart grace window",
    ("snapshot_cadence", "max_gap_ms"): POLICY,
    ("snapshot_cadence", "expected_hz"): "S12: the configured SIM_WORLD_HZ (15)",
    ("snapshot_cadence", "exclude_s"): "scenario timing: S11 restart grace 20-40 s (estimate, " + POLICY + "); "
                                       "S13 stall + 1 s (500 ms) and + 1 s (2000 ms)",
    ("snapshot_update_gap", "max_gap_ms"): POLICY,
    ("frame_time", "p95_ms"): f"{POLICY}: 33.4 ms = 30 fps on a shared host",
    ("frame_time", "p99_ms"): POLICY,
    ("kcp_health", "max_sessions_closed"): "S08: 2 = the killed client's session plus its relaunch; S08G: 1 = the "
                                           "graceful leave; S18: 0, packet loss must not end a session",
    ("kcp_health", "max_dropped"): "S18: null = inbound datagram drops are reported, not judged (the impairment drops "
                                   "datagrams on purpose; sessions closed and rejected are still judged)",
    ("memory_growth", "max_server_mib_per_min"): f"{POLICY} (S09 2.0; S07/S07P 20, informational: the bot ramp "
                                                 "allocates by design)",
    ("entity_stability", "max_growth_ratio"): POLICY,
    ("entity_stability", "skip_first_s"): f"{POLICY}: population fill-up",
    ("enemy_crowding", "overlap_radius"): "half of the server's enemy separation radius (enemy_ai separation=0.8)",
    ("enemy_crowding", "max_overlap_ratio"): POLICY,
    ("enemy_crowding", "max_share_when_spread"): f"{POLICY}; INFO unless share_is_failure (rpg-mmo-server#469)",
    ("enemy_crowding", "spread_distance"): POLICY,
    ("enemy_crowding", "skip_first_s"): f"{POLICY}: first wave settling",
    ("enemy_crowding", "overlap_is_failure"): "scenario decision: separation is on (#469)",
    ("enemy_crowding", "require_spread"): "scenario decision: S05 moves players apart on purpose",
    ("enemy_pursuit", "min_pursuit_ratio"): POLICY,
    ("enemy_pursuit", "max_settled_speed"): POLICY,
    ("enemy_server_speed", "speed"): "server default GAMESERVER_ENEMY_SPEED (/status enemy_ai speed=2.5)",
    ("enemy_render_speed", "speed"): "server default GAMESERVER_ENEMY_SPEED (/status enemy_ai speed=2.5)",
    ("spawn_overlap", "min_distance"): f"{POLICY} (rpg-mmo-server#469 report)",
    ("inputs_consumed", "min_cos"): POLICY,
    ("inputs_consumed", "min_distance_fraction"): f"{POLICY}: obstacles and stops excepted",
    ("trajectory_bound", "max"): "dev_arena north wall at y 19..20 (content/maps/dev_arena.json)",
    ("trajectory_bound", "reach_at_least"): f"{POLICY}: close enough to the wall to prove contact",
    ("trajectory_bound", "t0"): "scenario timing", ("trajectory_bound", "t1"): "scenario timing",
    ("combat_effect", "min_damaged"): f"{POLICY}; counts enemies killed by the scripted casters: /metrics "
                                     "entity_killed delta minus /status attack_kills delta (rpg-factory#177)",
    ("graceful_leave", "leave_timeout_s"): f"{POLICY}: far below the 60 s KCP idle timeout (KcpTuning.IdleTimeoutMs)",
    ("prediction_bound", "max_unexplained"): "S14: 0, enemies are off so only the scripted respawns may snap",
    ("prediction_bound", "expected_explained"): "S14: one per scripted kill",
    ("clients_in_world", "reentered_after_s"): "S11: the restart instant",
    ("cross_client_convergence", "skip_first_s"): "S11: end of the restart grace window",
    ("tick_adoption", "exclude_s"): "S11: restart grace window",
    ("render_freshness", "exclude_s"): "S11: restart grace window",
    ("players_online", "expected"): "S08G: one client left",
    # S16 malformed input / S17 churn (rawprobe.ndjson). malformed_input rules are looked up per case
    # first ("<case>.<param>"), then by parameter.
    ("server_alive", "max_failed_probes"): "definition: every /status probe of the run is answered",
    ("server_alive", "max_gap_s"): f"{POLICY}: 5 probe periods of the 1 Hz /status sampler",
    ("malformed_input", "expect"): "contract: WireProtocol.DecodeAsync / DecodeBody throw on a bad length or body "
                                   "(the read loop ends and the connection closes); OnMessageReceived ignores an "
                                   "undefined type; InputHandler refuses what ValidationLogic forbids",
    ("malformed_input", "within_s"): f"{POLICY}: a close from the read loop is immediate (<= 0.02 s in the first "
                                     "S16 runs); 3 s is 12 polls of the 4 Hz /status reader",
    ("malformed_input", "truncated_frame.within_s"): "Connection.HeartbeatLoopAsync: PingInterval 10 s, closes at the "
                                                     "first tick where the last pong is older than PongTimeout 30 s = "
                                                     "tick 4 = 40 s after the connection starts (the frame is sent "
                                                     "after the join, so <= 40 s after the send), + 5 s slack",
    ("malformed_input", "min_snapshots"): f"{POLICY}: a stays_open offender must keep receiving; 5 snapshots is a third "
                                          "of a second at the 15 Hz world rate",
    ("malformed_input", "rejections"): "move_out_of_range: 3 inputs of magnitude 1.6, 50 and 1e6, spaced 0.4 s (inputs "
                                       "inside one drain coalesce and only the last is judged), each above "
                                       "GameConstants.MaxInputMagnitude 1.5; attack_out_of_range and ability_cooldown: "
                                       "at least one refusal of the reason",
    ("malformed_input", "unknown_type.rejections"): "rpg-mmo-server #490 (76aa973): gameserver_messages_rejected_total{reason=unknown_type} "
                                                    "counts a well-formed message whose type is undefined; the scenario sends one",
    ("malformed_input", "max_displacement"): "definition: a server position never moves faster than the entity's speed "
                                             "(+ 0.5 slack); a teleport is not expressible, positions are server-side",
    ("malformed_input", "beyond_attack_range"): "definition: target farther than GameConstants.AttackRange (read from source)",
    ("malformed_input", "target_hp_unchanged"): "definition: a refused attack does no damage",
    ("churn_cycles", "cycles"): "scenario decision: about 10 cycles (5 drops, 5 graceful leaves)",
    ("churn_cycles", "max_join_s"): f"{POLICY}: a join is one gateway round trip plus the KCP handshake (about 0.03 s on "
                                    "the scratch stack)",
    ("churn_ghosts", "leave_within_s"): f"{POLICY}: the graceful_leave bound (5 s), far below the 60 s KCP idle timeout",
    ("churn_ghosts", "drop_gone_within_s"): "Connection.HeartbeatLoopAsync: PingInterval 10 s + PongTimeout 30 s to notice "
                                            "a silent peer, + constants.EntityHoldTTL 30 s (map hold), + 5 s slack",
    ("player_count_baseline", "max_extra"): "definition: the two churn users are the only extra players",
    ("player_count_baseline", "leave_within_s"): "same instant as churn_ghosts (quiet window start)",
    ("player_count_baseline", "drop_gone_within_s"): "same instant as churn_ghosts (quiet window start)",
    ("players_online", "mode"): "scenario decision: the end of the run",
    # G5 churn family (testlab/docs/G5-CHURN.md "Checks"; rpg-mmo-server
    # backend/docs/measurements/2026-12-21-g5-unity-churn-prereg.md section 9).
    ("churn_observers", "max_gap_ms"): f"G5 pre-registration section 9 check 6: the lab-wide snapshot_cadence limit "
                                       f"(250 ms, {POLICY})",
    # S18 packet impairment (netem.ndjson). The profile itself is in the "Impairment profiles" section.
    ("netem_cleanup", "max_late_s"): f"{POLICY}: the removal is 3 tc commands plus a verification, 1-2 s each through WSL; "
                                     "10 s is several times that",
    ("netem_retransmits", "min_rise"): "derivation: 15 Hz snapshots x 2 clients x 60 s = 1800 server->client segments x 5 % "
                                       "loss = about 90 resent; 30 is a third of that, and a quiet host adds about 0.2/s "
                                       "when clean (F8A control run, 22 in 125 s), i.e. 12 per 60 s, so 30 is not reachable "
                                       "by host noise alone",
    ("netem_retransmits", "rate_ratio"): f"{POLICY}: the impaired rate must be a multiple of the clean one, so a noisy host "
                                         "cannot fake the effect",
    ("netem_retransmits", "baseline_floor_per_s"): f"{POLICY}: a zero-retransmit baseline would make any rate pass the ratio; "
                                                   "0.1/s is half the clean-run noise seen in F8A",
    ("netem_retransmits", "recovery_max_ratio"): f"{POLICY}: after the removal the rate must fall to at most half the impaired "
                                                 "rate (the removal returned and the backlog drained)",
    ("netem_snapshots", "max_gap_ms"): f"baseline and recovery: the lab-wide snapshot_cadence limit ({POLICY})",
    ("netem_snapshots", "impaired_max_gap_ms"): "derivation, not a measurement: a lost KCP segment is resent after RTO "
                                                "(srtt 80 ms + 4 x rttvar about 100 ms = about 180 ms), a second loss of the "
                                                "same segment after 1.5 x RTO (270 ms), a third after 2.25 x RTO (405 ms): "
                                                "three consecutive losses = 855 ms + 40 ms one-way + sampling = about 0.9 s, "
                                                "probability 1.25e-4 per segment; 1000 ms is also the longest freeze "
                                                "this lab will call recoverable",
    ("netem_snapshots", "impaired_p99_gap_ms"): "derivation: 5 % loss is above 1 %, so the 99th-percentile gap lies in the "
                                                "single-loss class: RTO about 180 ms + 40 ms one-way + jitter 20 ms = about "
                                                "240 ms; 400 ms keeps the double-loss tail (0.25 % of segments) out of it",
    ("netem_snapshots", "rate_tolerance"): f"same as snapshot_cadence ({POLICY}); CORE-BASELINE-V1.md measured "
                                           "snapshotsApplied unchanged (14.8/s) at 40 ms +/- 60 ms",
    ("netem_snapshots", "recovery_settle_s"): f"{POLICY}: the netem queue holds at most delay + jitter = 60 ms and the removal "
                                              "flushes it; 2 s covers one RTO round of the KCP backlog",
    ("netem_prediction", "max_snaps_per_min"): "the lab's prediction_bound (4.0): measured fixed builds <= 2.0, pre-fix >= 7.5; "
                                               "not widened for impairment",
    ("netem_prediction", "max_correction"): f"{POLICY}: the local position_divergence max of S03/S06/S10 (1.5); the largest "
                                            "correction seen clean is 0.17 (S16 82bn)",
    ("netem_prediction", "max_keyframe_ratio"): f"{POLICY}: a resync storm would be many times the periodic keyframe rate; "
                                                "2x the clean rate of the same run",
    ("netem_prediction", "recovery_settle_s"): "same as netem_snapshots",
    ("netem_convergence", "converge_within_s"): f"{POLICY}: expected well under 3 s (interpolation cover 150 ms, KCP backlog a "
                                                "few RTOs, smoothing); 10 s is three times that",
    ("netem_convergence", "p95"): f"inherited from remote position_divergence ({POLICY})",
    ("netem_convergence", "max"): f"inherited from remote position_divergence ({POLICY})",
}
NETEM_PROFILE_SOURCE = (
    "delay 40 ms: the one-way latency CORE-BASELINE-V1.md measured a real Unity client at (section \"The client survives a "
    "worse link than most players will have\"); jitter +/- 20 ms: inside the +/- 60 ms the client held there (resyncs, "
    "rejected, dropped and clamped all 0) and the +/- 25 ms where tiered replication still held its cover, so a pass is "
    "expected, not a stretch; loss 5 %: above the 1-2 % of a typical mobile link and below the 10 % where a reliable "
    "transport mostly stalls; CORE-BASELINE-V1.md has no loss measurement at all (this is the first), so it is "
    f"{POLICY}; reorder 1 %: the value of the brief, on top of the reordering that uniform jitter above the 67 ms "
    "snapshot spacing already causes. Phases: 30 s baseline and 30 s recovery as briefed; 60 s impaired so about 900 "
    "snapshot segments per client meet 5 % loss (about 45 losses, enough for the loss share to be tested at 3 sigma)")

# Parameters that are not limits (identifiers, switches, documentation).
NOT_LIMITS = {"local", "types", "client", "axis", "rationale", "expected_outcomes", "expect_positive",
              "expect_zero", "require_removal", "informational"}

# (check, parameter, default, source): the limits a check applies when the scenario does not set them.
CHECK_DEFAULTS = [
    ("snapshot_cadence", "rate_tolerance", 0.2, POLICY),
    ("snapshot_cadence", "max_gap_ms", 250, POLICY),
    ("server_tick", "min_rate_ratio", 0.98, POLICY),
    ("server_tick", "p99_budget_ratio", 1.0, "tick budget = 1 / SIM_CRITICAL_HZ (definition)"),
    ("kcp_health", "max_dropped", 0, f"{POLICY}: a drop inside the window is lost traffic"),
    ("position_divergence", "window_before_s / after_s", "0.6/0.15 remote, 0.3/0.6 local",
     f"{POLICY}: interpolation delay (TargetDelay 100 ms) plus probe spacing"),
    ("position_divergence", "min_samples", 50, POLICY),
    ("render_jumps", "major_step", 1.0, POLICY),
    ("render_jumps", "max_local_minor / remote_minor per client-min", 30.0, POLICY),
    ("render_jumps", "local snap explained by a respawn (F29B)",
     f"the SAME entity's probe shows HP 0 (or dead) then max; the received snapshot step this client saw has a world tick in "
     f"[HP 0 probe tick, max-HP probe tick + {analyze.RESPAWN_SNAP_SLACK_TICKS}], is >= "
     f"{analyze.RESPAWN_JUMP_MIN_FRACTION} x the rendered step, and points within cos >= {analyze.RESPAWN_SNAP_MIN_COS} of the "
     "rendered snap; one respawn explains at most one snap",
     f"{POLICY}. F28 3.1 (run ibz3, st 911.107): a real respawn, received step 0.84 at tick 55365 inside the probe window "
     "55363..55376, rendered step 1.088 (prediction lead on top), missed the old 0.8 x rule by 3.4 %. RV-F29 B1: a later "
     "unrelated snap, a second snap in the window, and another entity's respawn must still FAIL. The fraction, the cosine "
     "and the 2-tick slack (33 ms at 60 Hz) are policy"),
    ("render jump detector", "max_speed / factor / slack", "6.0 / 3.0 / 0.25",
     "max_speed above the player speed 5 u/s (client DotsWorldBridge); factor and slack " + POLICY),
    ("host_stalls", "frame / window", "250 ms / 250 ms in >= 2 processes", POLICY),
    ("host_quiet INFO tier (H3)", "frame / window", f"{analyze.INFO_STALL_MIN_MS:g} ms / {analyze.INFO_STALL_WINDOW_S * 1000:g} ms in >= 2 processes",
     f"{POLICY}. INFO only, never graded and never PRODUCT: ibz3 st 927.3 was a 42-78 ms stall in three clients that the 250 ms rule counts as nothing"),
    ("host_quiet INFO class (H3)", "single-process freeze", f"one frame >= {analyze.INFO_FREEZE_MIN_MS:g} ms outside a graded host stall",
     f"{POLICY}. INFO only: k4n5 had 5 s freezes that nothing classified"),
    ("cross_client_convergence gap (H2)", "gap / pad before / settle after",
     f"{analyze.CLIENT_GAP_S:g} s without a sample, a net_state other than InWorld, or a frame >= {analyze.INFO_FREEZE_MIN_MS:g} ms / "
     f"{analyze.CLIENT_GAP_PAD_BEFORE_S:g} s / {analyze.CLIENT_GAP_SETTLE_S:g} s",
     f"{POLICY}. A client that is frozen or reconnecting is not an observer; its samples are left out and reported. k4n5: the 15 worst "
     "pairs were c0 catching up within 0.8 s after a 5 s freeze. The p95 / max limits are unchanged"),
    ("render_jumps hop sizes (H5)", "boundary window", f"{analyze.HOP_BOUNDARY_WINDOW_S:g} s of a scripted step boundary",
     f"{POLICY}. Reported only; the verdict still counts crossings"),
    ("qualifications", "HOST_LOAD_WARN_PCT", 50.0, POLICY),
    ("snapshot_order", "max_backward / max_duplicates", "0 / 0", "definition: the world tick only grows"),
    ("snapshot_order", "min_snapshots", 10, POLICY),
    ("enemy_bounds", "tolerance / step_height", "0.01 / 0.4", "float tolerance; step height from content/README.md"),
    ("enemy_bounds", "min_samples", 50, POLICY),
    ("enemy_budget", "budget", "server-reported", "/status enemy_ai budget=N (GAMESERVER_ENEMY_BUDGET)"),
    ("render_freshness", "overrun p99", "50 ms", "Netcode InterpolationConfig.Default MaxExtrapolation"),
    ("prediction_bound", "max_unexplained_per_client_min", 4.0,
     "measured: fixed builds <= 2.0, pre-fix >= 7.5 (.testlab-runs/reanalysis/T16-FAC-V2/prediction-bound-derivation.log)"),
    ("prediction_bound", "match_window_ticks / min_seconds", "60 / 20 s", POLICY),
    ("server_config", "rates", "exact", "definition"),
    ("tick_adoption", "tick_hz", "exact", "definition: /status tick_rate"),
    ("entity_lifecycle", "despawn grace", "150 ms + one sample", "TargetDelay + MaxExtrapolation (InterpolationConfig.Default)"),
    ("entity_lifecycle", "reuse tolerance", "max_speed x 0.15 + 0.2", "same grace; 0.2 " + POLICY),
    ("entity_lifecycle", "reuse tolerance, projectile (F29)",
     "projectile speed x 0.15 + 0.2 (about 3.2 at 19.8 u/s)",
     "speed = assertion `projectile_speed`, else content abilities.json at the run's server commit, else the median server "
     "speed in the entity probe; applied only when above max_speed. F28 3.3 (ibz3 proj-17): a first draw one snapshot "
     "(4 ticks, 1.32 u) ahead after a 154 ms client stall failed the player tolerance 1.1. Every other type keeps the "
     "player tolerance; 0.2 " + POLICY),
    ("entity_lifecycle", "stale-buffer guard beyond the player tolerance (F29)", "stale_eps 0.25 u",
     f"{POLICY}: a first draw beyond the player tolerance is excused only when it is farther from the previous "
     "incarnation's last position than from its own spawn and more than 0.25 u from that position; a draw at or near "
     "the previous position stays a FAIL"),
    ("cross_client_convergence", "p95 / max / min_pairs", "0.35 / 1.0 / 50", "inherited from remote position_divergence"),
    ("cross_client_convergence", "teleport_window_s", 0.5, "probe spacing 0.2 s + bracket 0.2 s + interpolation delay "
                                                           "0.1 s around a server respawn or teleport"),
    ("stall_recovery", "recover_s / judge_s / p95", "1.0 / 3.0 / 0.5", f"{POLICY}; 0.5 inherited from local divergence"),
    ("stall catch-up (render_jumps, position_divergence)", "remote catch-up window",
     "stall start .. the frame after the frame whose dt contains the stall",
     "Lead rule for S13 (T41): the world moved while the process was frozen; Unity's dt reports the previous "
     "frame and the binder state of frame N-1 is drawn in frame N (client docs/TESTLAB.md). Stalled client "
     "only, remote entities only"),
    ("stall catch-up (render_jumps)", "local major corrections allowed per stall", "1 within 5 s",
     "Lead rule for S13 (T41), Netcode D1 contract: one correction after a stall; a second one FAILs. The 5 s "
     f"window is {POLICY}"),
    ("graceful_leave", "leave_timeout_s", 5.0, f"{POLICY}; below the 60 s KCP idle timeout"),
    ("malformed_input", "within_s (closes)", 3.0, f"{POLICY}: see the per-scenario rows"),
    ("malformed_input", "min_snapshots (stays_open)", 5, f"{POLICY}: a third of a second at 15 Hz"),
    ("malformed_input", "displacement slack", "speed x elapsed + 0.5", f"{POLICY}: 0.5 units covers the 5 Hz sampling"),
    ("server_alive", "max_failed_probes / max_gap_s", "0 / 5.0", "definition / " + POLICY),
    ("churn_cycles", "max_join_s", 5.0, POLICY),
    ("churn_ghosts", "leave_within_s / drop_gone_within_s", "5.0 / 75.0",
     "graceful_leave bound / PingInterval 10 + PongTimeout 30 + EntityHoldTTL 30 + 5 s slack"),
    ("churn_ghosts", "quiet window", "last end + bound .. end, first 2 s skipped", f"{POLICY}: 2 s = 10 samples at 5 Hz"),
    ("player_count_baseline", "max_extra", 2, "definition: two churn users"),
    ("debug_kill_respawn", "respawn_within_s", 2.0, "one world interval (67 ms) + 1 Hz /status probe + queue; rounded up"),
    ("cast_damage_bound", "cooldown / power / reach", "content", "content/abilities.json at the run's server commit"),
    ("cast_damage_bound", "reach_margin", 1.0, POLICY),
    ("netem_applied", "sigmas / min_packets / rtt_rise_ratio", "3 / 300 / 0.5",
     "3 binomial standard deviations (0.27 % false alarm per direction); 300 datagrams is 15 expected drops at 5 %; the "
     "clients' round-trip time must rise by half the delay added to a round trip (a smoothed, sampled estimate)"),
    ("netem_prediction", "match_window_ticks", 60, "same as prediction_bound"),
    ("delivery (analyze --delivery)", "gap_ms / explain_fraction / bucket_s", "250 / 0.5 / 300", POLICY),
    ("delivery windowed clock fit", "window / bins / rate / empirical error", "10 s / >= 5 minima per 1 s bin / 0.8-1.2 / p95 <= 10 ms", "X13 measured 10 s minima fits: residual p95 2.16-3.85 ms on i9fl/e26z; 10 ms is a conservative rejection ceiling; rate range is defensive policy, unvalidated"),
    ("delivery scope", "time-overlap slack", "50 ms", POLICY),
    ("host_guard (INVALID verdict)", "window", f"start_scheduled - {hostguard.WINDOW_PRE_S:.0f} s .. scenario end + finish_grace_s",
     f"{POLICY}: a session that began just before t0 and is still running counts (F19 section 4.3)"),
    ("host_guard G1", "AnyDesk session", "any session event, `--backend` process or session active at window start, in the window",
     f"{POLICY}: 2 of 4 session starts in soaks with a sampler froze the players (e26z, i9fl), so none can be excused; "
     "residents (`AnyDesk.exe`, `--local-service`, `--local-control`) are allowed"),
    ("host_guard G2", "new AnyDesk process", "pid not in the preflight / pre-window set", f"{POLICY}: catches a missing or rotated log"),
    ("host_guard G3", "AnyDesk CPU, consecutive samples",
     f">= min({hostguard.G3_THRESHOLD_CAP_PCT} %, max({hostguard.ANYDESK_IDLE_MAX_PCT} %, preflight resident max x "
     f"{hostguard.G3_BASELINE_FACTOR:g} + {hostguard.G3_BASELINE_MARGIN_PCT} %)) of host for {hostguard.G3_CONSECUTIVE} (F29B, changed)",
     f"{POLICY}. Was a fixed {hostguard.ANYDESK_IDLE_MAX_PCT} %: 4x the F19 idle maximum 0.13 % and half the lightest "
     "session ~1 % (F19 baseline 16:27-16:43Z, 185 samples). After the reboot the resident `front` process idles at "
     "0.18 % mean, 0.33 % max in the preflight (F28 run ibz3, 24 samples; 0.4-0.76 % in the first 10 minutes, bursts "
     "to 1.98 %) against 0.03 % in F19, so the fixed limit fired on an idle GUI. The limit is relative to the 2-minute "
     "preflight baseline (P2 mean and max, recorded in host/preflight.json `anydesk_baseline` and in the guard stats "
     "`g3`); no baseline gives the old floor. ibz3: 0.328 x 2 + 0.3 = 0.956 %. The threshold is capped at "
     f"{hostguard.G3_THRESHOLD_CAP_PCT} % of the host (RV-F29 B2): the lightest session is ~1 % and F28 saw bursts of 1.36 % and "
     "more, so a session-like burst always fires however noisy the preflight was; a preflight resident max at or above the cap "
     "fails P2 and the run does not start. G1 and G2 stay the primary session detection"),
    ("host procs sampler", "per-process CPU, top N",
     f"{hostguard.PROC_SAMPLE_INTERVAL_S:g} s, top {hostguard.PROC_SAMPLE_TOP_N}; evidence only (F29, new)",
     f"{POLICY}: not a guard and not a verdict. S09-class (`requires_clean_host`) runs only; `proc_sampler: false` in a "
     "scenario turns it off. Output host/procs.ndjson and the `proc_sampler` block of the host_guard detail (INFO). "
     "Cost measured 2026-10-28 on the 20-thread dev host (58 one-second samples): own CPU 0.20 % of host mean, 0.46 % "
     "max; one Get-Process sweep 49 ms mean, 70 ms max on one core once a second; every run writes its own cost to "
     "host/procs-summary.json"),
    ("host_guard G4", "foreign load, consecutive samples",
     f"build tools > {hostguard.G4_BUILD_PCT} %, MsMpEng > {hostguard.G4_AV_PCT} % of host for {hostguard.G4_CONSECUTIVE}",
     f"{POLICY}: provisional; T62 pre-soak load was 51 %, MsMpEng 105 CPU-s per 30 s"),
    ("host_guard G5", "blind guard", f"> {hostguard.G5_MISSED_INTERVALS} missed intervals of {hostguard.INTERVAL_S:.0f} s (+1 s)", POLICY),
    ("host_guard G5 (`--client-host-no-anydesk`)", "blind guard, AnyDesk log part",
     "with the flag the blind-log event (no readable `ad.trace`) does not fire G5 and is recorded under `not_applicable` as "
     "attested with the reason; sample gaps still fire G5; G1-G3 stay active",
     f"{POLICY}: an attestation, not a measurement; the preflight refuses to start unless no AnyDesk process, service or "
     "install path exists on the client host"),
    ("host_guard G6", "server clock-rate step",
     f"> {hostguard.G6_RATE_DEVIATION_PCT:.0f}% from run-median current_tick / harness-second, net over sliding windows of >= "
     f"{hostguard.G6_SUSTAINED_S:.0f} s (whole intervals), in {hostguard.G6_MIN_WINDOWS} consecutive same-sign windows; "
     f"stalls (achieved_tick_hz < {hostguard.G6_ACHIEVED_TICK_MIN_RATIO:.2f} x target, no ticks, > {hostguard.G6_STALL_DEVIATION_PCT:.0f}% off) "
     f"and {hostguard.G6_METER_WINDOW_S + hostguard.G6_SAMPLE_S:.0f} s around them excluded",
     f"{POLICY}: 9mre has five episodes, only 564 and 2990 (65 vs 55 ticks/s, F23 Finding B) are attributed to a host clock correction; "
     "2 is start-up, 2288 and 2431 are unexplained (60 ticks/s regime). The run median is the baseline, so a run mostly in the other regime flags the normal one. "
     "Flat i9fl/e26z series are the comparison evidence"),
    ("preflight P1", "no session now", f"no `--backend`, no session event or connection entry in the last {hostguard.PRE_QUIET_S:.0f} s", POLICY),
    ("preflight P2", "AnyDesk residents idle", f"mean CPU < {hostguard.ANYDESK_IDLE_MAX_PCT} % and max < {hostguard.G3_THRESHOLD_CAP_PCT} % (the G3 cap) of host over a {hostguard.PRE_SAMPLE_S:.0f} s sample",
     f"{POLICY}: observed idle mean 0.03 %, max 0.13 %"),
    ("preflight P3", "no ACTIVE agent", f"`working` agent with live terminal blocks; zero live terminals with `none`/`dead` verdict is reported STALE; supervised workers are SETTLED only when `workerState` is in {sorted(hostguard.SETTLED_WORKER_STATES)} and `dispatchStatus` is in {sorted(hostguard.SETTLED_DISPATCH_STATUSES)}. A settled worker with live liveness, or an abandoned worker with liveness other than exited, blocks as ACTIVE-UNVERIFIED when its normalized workspace is absent from worktree ps. An `abandoned` or `failed` worker with `terminalState` `retained` and liveness `unverifiable` is SETTLED only when its `agentTerminalHandle` is absent from a successful, complete `orca terminal list --json` inventory (no truncation, `totalCount` equals the rows, no duplicate handle, no omitted host) and no process of its worktree is live in worktree ps; otherwise it is ACTIVE-UNVERIFIED (fail closed) and the row records the handle, inventory size and timestamp. Other SETTLED workers are summarized by task and terminal state; full rows stay in measured evidence. Wrongly typed fields are ACTIVE. A live worktree agent blocks even if its dispatch is SETTLED. Unavailable worker-list fails closed. `--allow-agent` matches path/worktree identity; repeatable `--allow-dispatch` matches an exact dispatch id. Unmatched entries fail and resolution is recorded.", POLICY),
    ("preflight P4", "no heavy foreign process", f"build-tool mean <= {hostguard.P4_FOREIGN_PCT} %, MsMpEng mean < {hostguard.G4_AV_PCT} %", POLICY),
    ("preflight P5", "host CPU", f"refuse above {hostguard.P5_REFUSE_PCT} % mean, flag shared-host above {hostguard.P5_SHARED_PCT} %",
     f"{POLICY}: idle baseline mean 15.8 %, p95 33 %"),
    ("preflight P6", "WSL warm", f"uptime >= {hostguard.P6_WSL_UPTIME_S:.0f} s", f"{POLICY}: FINAL-SOAK-PREFLIGHT found WSL cold at 15 s"),
    ("preflight P6 (external stack)", "remote scratch stack warm",
     f"on the stack host (`host: server`): the scratch game server and gateway containers exist, are `running`, not restarting, "
     f"not unhealthy, and up >= {hostguard.P6_WSL_UPTIME_S:.0f} s; unreadable state or a missing container fails",
     f"{POLICY}: the same bound as the local WSL uptime row (FINAL-SOAK-PREFLIGHT found WSL cold at 15 s); the probe only reads "
     "container state and never starts anything"),
    ("preflight P3 (external, `--client-host-unmanaged`)", "client host has no Orca",
     "NOT_APPLICABLE with `attested: true` and the operator's reason, only when the Orca inventory is unavailable on the client "
     "host; never PASS, does not fail the preflight",
     f"{POLICY}: an attestation, not a measurement; external stack only, a reason is required, and a measured P3 still applies "
     "whenever the inventory can be read"),
    ("preflight P1/P2 (`--client-host-no-anydesk`)", "client host has no AnyDesk",
     "NOT_APPLICABLE with `attested: true` and the operator's reason, only when no AnyDesk process, service or install path "
     "exists; otherwise P1 and P2 FAIL and the run refuses to start; never PASS",
     f"{POLICY}: an attestation the lab verifies, not a measurement; a reason is required, local and external stacks, and the "
     "measured values stay in the row as `measured_detail`"),
    ("preflight P7", "window announced", "the user named start time and length (`--window-announced`)", f"{POLICY}: runbook step, out of band"),
    ("delivery KCP class", "after_rows", 4, f"{POLICY}: rows after tick b where a retransmission burst lands "
                                            "(T06 sfj5 s 738: 3 -> 40 in the next rows)"),
]


def _fmt(v) -> str:
    return json.dumps(v, separators=(", ", ": ")) if isinstance(v, (list, dict, bool)) else str(v)


def scenario_rows() -> list[tuple]:
    rows = []
    for sid in scenarios.list_ids():
        sc = scenarios.load(sid)
        for a in sc["assertions"]:
            for k, v in a.items():
                if k in ("id", "check", "title") or k in NOT_LIMITS or k.startswith("requires_"):
                    continue
                if a["check"] == "malformed_input" and k == "cases":
                    # one row per case parameter, with a per-case source where the case has its own derivation
                    for cid, rule in v.items():
                        for rk, rv in rule.items():
                            if rk in ("note", "rejections_counter"):
                                continue
                            src = SOURCES.get((a["check"], f"{cid}.{rk}")) or SOURCES.get((a["check"], rk), POLICY)
                            rows.append((sid, a["id"], a["check"], f"{cid}.{rk}", _fmt(rv), src))
                    continue
                rows.append((sid, a["id"], a["check"], k, _fmt(v), SOURCES.get((a["check"], k), POLICY)))
    return rows


def churn_summary(sc: dict) -> str | None:
    """One cell of the Scenario timing table for a G5 churn cell (its 15-30 drops are not listed one by one):
    mechanism, drops, and the offline or relaunch time. None for a scenario without a churn block."""
    ch = sc.get("churn")
    if not ch:
        return None
    sched = sc.get("churn_schedule") or []
    clients = ch.get("clients") or []
    head = (f"churn {ch.get('mechanism')}: {len(sched)} drops ({len(clients)} client(s) x {ch.get('drops_per_client')}, "
            f"cycle {_fmt(ch.get('cycle_s'))} s, offsets {'/'.join(_fmt(o) for o in ch.get('offsets_s') or [])} s)")
    if ch.get("mechanism") == "firewall_cut":
        tail = f"offline {_fmt(ch.get('offline_s'))} s"
    elif ch.get("mechanism") == "leave_relaunch":
        tail = f"relaunch {_fmt(ch.get('relaunch_after_s'))} s after the quit"
    else:
        tail = "scheduled, not injected (control)"
    first = f", first at {_fmt(sched[0]['at_s'])} s" if sched else ""
    return f"{head}, {tail}{first}"


def render() -> str:
    lines = [
        "# Test lab thresholds",
        "",
        "Generated by `python3 testlab/testlab.py thresholds --write` from `testlab/lab/thresholds.py` and the",
        "scenario files; `tests/test_lab.py` fails when this file is out of date. Every limit names its source:",
        f"a derivation (configuration, content, a measurement with its run ids) or **{POLICY}** - a reviewable",
        "choice nobody has measured against. Treat the policy limits as policy, not as validated targets.",
        "",
        "## Check defaults",
        "",
        "| Check | Parameter | Default | Source |",
        "|---|---|---|---|",
    ]
    lines += [f"| `{c}` | {p} | {_fmt(d)} | {s} |" for c, p, d, s in CHECK_DEFAULTS]
    lines += ["", "## Per scenario", "", "| Scenario | Assertion | Check | Parameter | Value | Source |",
              "|---|---|---|---|---|---|"]
    lines += [f"| {sid} | `{aid}` | `{c}` | {k} | `{v}` | {s} |" for sid, aid, c, k, v, s in scenario_rows()]
    lines += ["", "## Scenario timing", "",
              "| Scenario | Duration s | Client / server sample Hz | Disruptions |", "|---|---|---|---|"]
    for sid in scenarios.list_ids():
        sc = scenarios.load(sid)
        dis = churn_summary(sc) or ", ".join(f"{d['kind']} at {d['at_s']} s" for d in sc["disruptions"]) or "-"
        lines.append(f"| {sid} | {sc['duration_s']} | {sc['sample_hz']} / {sc['server_sample_hz']} | {dis} |")
    lines += ["", "## Impairment profiles", "",
              "| Scenario | Phases (baseline / impaired / recovery s) | Per direction | Source |", "|---|---|---|---|"]
    for sid in scenarios.list_ids():
        for d in scenarios.load(sid)["disruptions"]:
            if d["kind"] == "netem":
                p = d["profile"]
                lines.append(f"| {sid} | {d.get('baseline_s')} / {d.get('impaired_s')} / {d.get('recovery_s')} | "
                             f"loss {p.get('loss_pct')} %, delay {p.get('delay_ms')} ms +/- {p.get('jitter_ms')} ms, "
                             f"reorder {p.get('reorder_pct')} % ({', '.join(d.get('directions') or [])}) | {NETEM_PROFILE_SOURCE} |")
    lines += ["", "Durations, kill and stall instants and the S11 grace window are scenario timing chosen by the "
              f"author ({POLICY}).", ""]
    return "\n".join(lines)
