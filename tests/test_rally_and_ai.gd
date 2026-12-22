class_name TestRallyAndAi
extends RefCounted

var passed: int = 0
var failed: int = 0
var failures: Array[String] = []
var _case_assertions: int = 0


func run_all() -> void:
	_run_case("rally_rules_11pt_serve_rotation_deuce_and_focus", _test_rally_rules_11pt_serve_rotation_deuce_and_focus)
	_run_case("ai_opponent_intercepts_and_returns_player_drive", _test_ai_opponent_intercepts_and_returns_player_drive)
	_run_case("wide_sidespin_shot_forces_ai_dive_or_off_balance", _test_wide_sidespin_shot_forces_ai_dive_or_off_balance)
	_run_case("rally_rules_legal_serve_fault_and_let_serve_replay", _test_rally_rules_serve_and_let)
	_run_case("rally_rules_immediate_drop_below_table_outside", _test_rally_rules_immediate_drop_below_table_outside)
	_run_case("full_ai_vs_ai_multi_point_rally_stress_test", _test_full_ai_vs_ai_stress)
	_run_case("rally_replay_buffer_records_interpolates_and_caps_ring", _test_rally_replay_buffer)
	_run_case("ai_archetypes_chopper_smasher_and_open_corner_targeting", _test_ai_archetypes_and_targeting)
	_run_case("rally_stats_tracks_speed_spin_and_sweet_spot", _test_rally_stats)
	_run_case("stroke_gesture_solver_swipes_chops_and_sidespin", _test_stroke_gesture_solver)
	_run_case("drill_manager_falkenberg_lob_and_medal_ratings", _test_drill_manager)
	_run_case("rally_rules_best_of_5_game_progression_and_server_alternation", _test_best_of_5_sets)


func _run_case(case_name: String, fn: Callable) -> void:
	var before_failures: int = failures.size()
	_case_assertions = 0
	var completed: Variant = fn.call()
	if completed != true:
		failures.append("Test function aborted abnormally before completion")
	elif _case_assertions == 0:
		failures.append("Test function executed zero assertions")
	if failures.size() == before_failures:
		passed += 1
		print("[PASS] %s (%d assertions)" % [case_name, _case_assertions])
	else:
		failed += 1
		print("[FAIL] %s" % case_name)
		for i: int in range(before_failures, failures.size()):
			print("       - %s" % failures[i])


func _assert_true(condition: bool, message: String) -> void:
	_case_assertions += 1
	if not condition:
		failures.append(message)


func _test_rally_rules_11pt_serve_rotation_deuce_and_focus() -> bool:
	var rs: RallyState = RallyState.new()
	rs = RallyRules.begin_rally(rs)
	_assert_true(rs.phase == RallyState.Phase.IN_RALLY, "begin_rally must enter IN_RALLY")

	var start_focus: float = rs.focus_meter
	rs = RallyRules.on_shot_hit(rs, TableSpec.CourtSide.PLAYER, TableSpec.ShotQuality.SWEET_SPOT)
	_assert_true(rs.focus_meter > start_focus + 0.15, "Sweet Spot hit must charge Focus meter")
	rs = RallyRules.step_focus(rs, true, 1.0)
	_assert_true(rs.focus_meter < start_focus + 0.05, "Active Focus mode must drain Focus meter")

	var dbl_ball: BallState = BallState.new()
	dbl_ball.last_hit_by = TableSpec.CourtSide.PLAYER
	dbl_ball.bounces_opponent_side = 2
	var evs: Array[CollisionEvent] = [CollisionEvent.new(TableSpec.ContactType.TABLE_SURFACE, TableSpec.CourtSide.OPPONENT, Vector3(0.0, 0.78, -0.8), 0.5)]
	rs = RallyRules.evaluate_ball_events(rs, dbl_ball, evs)
	_assert_true(rs.phase == RallyState.Phase.POINT_OVER and rs.player_score == 1, "Double bounce on opponent side awards point to player")
	_assert_true(rs.server == TableSpec.CourtSide.PLAYER, "Serve must stay with player after 1 total point")

	rs = RallyRules.prepare_next_point(rs)
	rs = RallyRules.begin_rally(rs)
	rs = RallyRules.evaluate_ball_events(rs, dbl_ball, evs)
	_assert_true(rs.player_score == 2 and rs.server == TableSpec.CourtSide.OPPONENT, "Serve must rotate every 2 points before deuce")

	rs.player_score = 10
	rs.opponent_score = 10
	rs.phase = RallyState.Phase.IN_RALLY
	rs = RallyRules.evaluate_ball_events(rs, dbl_ball, evs)
	_assert_true(rs.player_score == 11 and rs.phase == RallyState.Phase.POINT_OVER, "11-10 deuce must NOT end match without 2-point lead")

	rs = RallyRules.prepare_next_point(rs)
	rs = RallyRules.begin_rally(rs)
	rs = RallyRules.evaluate_ball_events(rs, dbl_ball, evs)
	_assert_true(rs.player_score == 12 and rs.phase == RallyState.Phase.MATCH_OVER and rs.winner == TableSpec.CourtSide.PLAYER,
		"12-10 must finish match with PLAYER winner")
	return true


func _test_ai_opponent_intercepts_and_returns_player_drive() -> bool:
	var ai: PlayerFootworkState = PlayerFootworkSim.create_default(TableSpec.CourtSide.OPPONENT)
	var req: ShotRequest = ShotRequest.new()
	req.striker = TableSpec.CourtSide.PLAYER
	req.contact_position = Vector3(0.05, 0.96, 1.15)
	req.target_xz = Vector2(0.18, -0.95)
	req.mode = TableSpec.ShotMode.DRIVE
	req.topspin_input = 0.80
	req.stroke_speed = 0.65
	var res: ShotResult = ShotSolver.solve(req)

	var ball: BallState = BallState.new()
	ball.position = req.contact_position
	ball.velocity = res.launch_velocity
	ball.spin = res.launch_spin
	ball.last_hit_by = TableSpec.CourtSide.PLAYER

	var ai_returned: bool = false
	var return_res: ShotResult = null
	var dt: float = 1.0 / 120.0
	for _step_i: int in range(180):
		var bres: StepResult = BallPhysics.step(ball, dt)
		ball = bres.state
		var dec: Dictionary = AiOpponentSim.decide(ai, ball, 2, 0.80)
		ai = PlayerFootworkSim.step(ai, dec["footwork_input"], dt)
		if dec["should_strike"]:
			var ai_req: ShotRequest = dec["shot_request"]
			return_res = ShotSolver.solve(ai_req)
			ai = PlayerFootworkSim.apply_contact_result(ai, dec["reach_eval"])
			ball.velocity = return_res.launch_velocity
			ball.spin = return_res.launch_spin
			ball.last_hit_by = TableSpec.CourtSide.OPPONENT
			ball.bounces_player_side = 0
			ball.bounces_opponent_side = 0
			ai_returned = true
			break

	_assert_true(ai_returned, "AI opponent must intercept and return clean player topspin drive")
	if return_res != null:
		var flight: Dictionary = BallPhysics.simulate_until_first_bounce(ball)
		_assert_true(flight["bounced_on_table"] and flight["bounced_side"] == TableSpec.CourtSide.PLAYER,
			"AI return must legally bounce back onto player side of table")
	return true


func _test_wide_sidespin_shot_forces_ai_dive_or_off_balance() -> bool:
	var ai: PlayerFootworkState = PlayerFootworkSim.create_default(TableSpec.CourtSide.OPPONENT)
	ai.position_xz = Vector2(-0.75, -1.78)

	var req: ShotRequest = ShotRequest.new()
	req.striker = TableSpec.CourtSide.PLAYER
	req.contact_position = Vector3(0.0, 0.96, 1.15)
	req.incoming_velocity = Vector3(0.0, -0.2, 8.0)
	req.target_xz = Vector2(0.70, -1.16)
	req.mode = TableSpec.ShotMode.DRIVE
	req.topspin_input = 0.65
	req.sidespin_input = 1.0
	req.stroke_speed = 0.90
	req.in_sweet_spot = true
	var res: ShotResult = ShotSolver.solve(req)

	var ball: BallState = BallState.new()
	ball.position = req.contact_position
	ball.velocity = res.launch_velocity
	ball.spin = res.launch_spin
	ball.last_hit_by = TableSpec.CourtSide.PLAYER

	var saw_dive: bool = false
	var min_ai_balance: float = 1.0
	var dt: float = 1.0 / 120.0
	for _step_i: int in range(160):
		ball = BallPhysics.step(ball, dt).state
		var dec: Dictionary = AiOpponentSim.decide(ai, ball, 3, 0.80)
		ai = PlayerFootworkSim.step(ai, dec["footwork_input"], dt)
		if ai.tier == PlayerFootworkState.Tier.DIVE:
			saw_dive = true
		min_ai_balance = minf(min_ai_balance, ai.balance)
		if dec["should_strike"]:
			ai = PlayerFootworkSim.apply_contact_result(ai, dec["reach_eval"])
			min_ai_balance = minf(min_ai_balance, ai.balance)
			break

	_assert_true(saw_dive, "Wide heavy sidespin angle must force AI to trigger DIVE")
	_assert_true(min_ai_balance < 0.88, "Forced wide chase must drain AI balance (min_bal=%.2f)" % min_ai_balance)
	return true


func _test_rally_rules_serve_and_let() -> bool:
	var rs: RallyState = RallyRules.begin_rally(RallyState.new())
	var serve_ball: BallState = BallState.new()
	serve_ball.last_hit_by = TableSpec.CourtSide.PLAYER
	serve_ball.is_serve = true
	serve_ball.bounces_player_side = 1

	var own_ev: Array[CollisionEvent] = [CollisionEvent.new(TableSpec.ContactType.TABLE_SURFACE, TableSpec.CourtSide.PLAYER, Vector3(0.0, 0.78, 0.72), 0.2)]
	rs = RallyRules.evaluate_ball_events(rs, serve_ball, own_ev)
	_assert_true(rs.phase == RallyState.Phase.IN_RALLY, "Single own-side serve bounce must stay IN_RALLY")

	var bad_serve: BallState = BallState.new()
	bad_serve.last_hit_by = TableSpec.CourtSide.PLAYER
	bad_serve.is_serve = true
	bad_serve.bounces_player_side = 0
	bad_serve.bounces_opponent_side = 1
	var opp_ev: Array[CollisionEvent] = [CollisionEvent.new(TableSpec.ContactType.TABLE_SURFACE, TableSpec.CourtSide.OPPONENT, Vector3(0.0, 0.78, -0.75), 0.5)]
	var fault_rs: RallyState = RallyRules.evaluate_ball_events(rs, bad_serve, opp_ev)
	_assert_true(fault_rs.phase == RallyState.Phase.POINT_OVER and fault_rs.opponent_score == 1,
		"Serve skipping server own side must award fault point to receiver")

	var let_ball: BallState = BallState.new()
	let_ball.last_hit_by = TableSpec.CourtSide.PLAYER
	let_ball.is_serve = true
	let_ball.bounces_player_side = 1
	let_ball.bounces_opponent_side = 1
	let_ball.touched_net = true
	var let_rs: RallyState = RallyRules.evaluate_ball_events(rs, let_ball, opp_ev)
	_assert_true(let_rs.phase == RallyState.Phase.LET_SERVE and let_rs.let_count == 1,
		"Legal serve touching net cord must trigger LET_SERVE replay")
	_assert_true(let_rs.player_score == 0 and let_rs.opponent_score == 0 and let_rs.server == TableSpec.CourtSide.PLAYER,
		"LET_SERVE must keep score and server unchanged")
	return true


func _test_rally_rules_immediate_drop_below_table_outside() -> bool:
	var rs: RallyState = RallyRules.begin_rally(RallyState.new())
	rs.rally_hits = 2
	var empty_events: Array[CollisionEvent] = []

	var winner_ball: BallState = BallState.new()
	winner_ball.last_hit_by = TableSpec.CourtSide.PLAYER
	winner_ball.bounces_opponent_side = 1
	winner_ball.position = Vector3(0.15, TableSpec.TABLE_HEIGHT - 0.22, -1.95)
	winner_ball.velocity = Vector3(0.0, -1.8, -5.0)
	var won_rs: RallyState = RallyRules.evaluate_ball_events(rs, winner_ball, empty_events)
	_assert_true(won_rs.phase == RallyState.Phase.POINT_OVER and won_rs.player_score == 1,
		"Falling ball past opponent baseline below table height must award winner point immediately without waiting for floor")

	var miss_ball: BallState = BallState.new()
	miss_ball.last_hit_by = TableSpec.CourtSide.PLAYER
	miss_ball.bounces_opponent_side = 0
	miss_ball.position = Vector3(1.10, TableSpec.TABLE_HEIGHT - 0.24, -0.80)
	miss_ball.velocity = Vector3(1.5, -2.0, -4.0)
	var miss_rs: RallyState = RallyRules.evaluate_ball_events(rs, miss_ball, empty_events)
	_assert_true(miss_rs.phase == RallyState.Phase.POINT_OVER and miss_rs.opponent_score == 1,
		"Wide miss dropping below table height outside table must award point to receiver immediately without waiting for floor")

	var low_save_ball: BallState = BallState.new()
	low_save_ball.last_hit_by = TableSpec.CourtSide.PLAYER
	low_save_ball.bounces_opponent_side = 0
	low_save_ball.position = Vector3(0.0, TableSpec.TABLE_HEIGHT - 0.24, 1.65)
	low_save_ball.velocity = Vector3(0.0, 3.2, -6.5)
	var live_rs: RallyState = RallyRules.evaluate_ball_events(rs, low_save_ball, empty_events)
	_assert_true(live_rs.phase == RallyState.Phase.IN_RALLY,
		"Rising under-table save struck upward must remain IN_RALLY")

	var past_court_ball: BallState = BallState.new()
	past_court_ball.last_hit_by = TableSpec.CourtSide.PLAYER
	past_court_ball.bounces_opponent_side = 1
	past_court_ball.position = Vector3(0.0, 1.10, -3.60)
	past_court_ball.velocity = Vector3(0.0, 0.5, -4.0)
	var past_rs: RallyState = RallyRules.evaluate_ball_events(rs, past_court_ball, empty_events)
	_assert_true(past_rs.phase == RallyState.Phase.POINT_OVER and past_rs.last_point_winner == TableSpec.CourtSide.PLAYER,
		"High winner passing court bounds must award point without waiting for floor hit")

	var settled_ball: BallState = BallState.new()
	settled_ball.last_hit_by = TableSpec.CourtSide.PLAYER
	settled_ball.bounces_opponent_side = 1
	settled_ball.position = Vector3(0.0, TableSpec.TABLE_HEIGHT + TableSpec.BALL_RADIUS, -0.45)
	settled_ball.velocity = Vector3(0.0, 0.0, -0.05)
	var settled_rs: RallyState = RallyRules.evaluate_ball_events(rs, settled_ball, empty_events)
	_assert_true(settled_rs.phase == RallyState.Phase.POINT_OVER and settled_rs.last_point_winner == TableSpec.CourtSide.PLAYER,
		"Ball settled on opponent table must award point without touching floor")

	var ghost_ball: BallState = BallState.new()
	ghost_ball.last_hit_by = TableSpec.CourtSide.PLAYER
	ghost_ball.bounces_opponent_side = 1
	ghost_ball.bounces_player_side = 1
	var ghost_ev: Array[CollisionEvent] = [
		CollisionEvent.new(TableSpec.ContactType.TABLE_SURFACE, TableSpec.CourtSide.PLAYER, Vector3(0.0, 0.78, 0.25), 0.5)
	]
	var ghost_rs: RallyState = RallyRules.evaluate_ball_events(rs, ghost_ball, ghost_ev)
	_assert_true(ghost_rs.phase == RallyState.Phase.POINT_OVER and ghost_rs.last_point_winner == TableSpec.CourtSide.PLAYER,
		"Ghost backspin bouncing back over net after receiver bounce must award point to striker")

	var next_pt_rs: RallyState = RallyRules.prepare_next_point(past_rs)
	_assert_true(next_pt_rs.phase == RallyState.Phase.WAITING_SERVE and next_pt_rs.last_point_reason.is_empty(),
		"prepare_next_point must enter WAITING_SERVE and clear previous last_point_reason")
	return true


func _test_full_ai_vs_ai_stress() -> bool:
	var rs: RallyState = RallyState.new()
	var dt: float = TableSpec.FIXED_DT
	var total_rallies: int = 0
	var max_rally_hits: int = 0
	var any_nan: bool = false

	for _point_i: int in range(12):
		if rs.phase == RallyState.Phase.MATCH_OVER:
			break
		var p_fw: PlayerFootworkState = PlayerFootworkSim.create_default(TableSpec.CourtSide.PLAYER)
		var o_fw: PlayerFootworkState = PlayerFootworkSim.create_default(TableSpec.CourtSide.OPPONENT)
		var srv_fw: PlayerFootworkState = p_fw if rs.server == TableSpec.CourtSide.PLAYER else o_fw
		var srv_req: ShotRequest = AiOpponentSim.build_serve_request(srv_fw, _point_i, 0.85)
		var srv_res: ShotResult = ShotSolver.solve_serve(srv_req)

		var ball: BallState = BallState.new()
		ball.position = srv_req.contact_position
		ball.velocity = srv_res.launch_velocity
		ball.spin = srv_res.launch_spin
		ball.last_hit_by = rs.server
		ball.is_serve = true
		rs = RallyRules.begin_rally(rs)

		var p_cd: float = 0.0
		var o_cd: float = 0.0
		for _step_i: int in range(3600):
			p_cd = maxf(0.0, p_cd - dt)
			o_cd = maxf(0.0, o_cd - dt)
			var bres: StepResult = BallPhysics.step(ball, dt)
			ball = bres.state
			if not ball.position.is_finite() or not ball.velocity.is_finite() or not ball.spin.is_finite():
				any_nan = true
				break

			var p_dec: Dictionary = AiOpponentSim.decide(p_fw, ball, rs.rally_hits, 0.88)
			p_fw.stance = p_dec["desired_stance"] as TableSpec.Stance
			p_fw = PlayerFootworkSim.step(p_fw, p_dec["footwork_input"], dt)
			var o_dec: Dictionary = AiOpponentSim.decide(o_fw, ball, rs.rally_hits, 0.80)
			o_fw.stance = o_dec["desired_stance"] as TableSpec.Stance
			o_fw = PlayerFootworkSim.step(o_fw, o_dec["footwork_input"], dt)

			if p_dec["should_strike"] and p_cd <= 0.0:
				var p_req: ShotRequest = p_dec["shot_request"]
				var p_res: ShotResult = ShotSolver.solve(p_req)
				p_fw = PlayerFootworkSim.apply_contact_result(p_fw, p_dec["reach_eval"])
				ball.position = p_req.contact_position
				ball.velocity = p_res.launch_velocity
				ball.spin = p_res.launch_spin
				ball.last_hit_by = TableSpec.CourtSide.PLAYER
				ball.bounces_player_side = 0
				ball.bounces_opponent_side = 0
				ball.is_serve = false
				p_cd = 0.25
				rs = RallyRules.on_shot_hit(rs, TableSpec.CourtSide.PLAYER, p_res.quality)
			elif o_dec["should_strike"] and o_cd <= 0.0:
				var o_req: ShotRequest = o_dec["shot_request"]
				var o_res: ShotResult = ShotSolver.solve(o_req)
				o_fw = PlayerFootworkSim.apply_contact_result(o_fw, o_dec["reach_eval"])
				ball.position = o_req.contact_position
				ball.velocity = o_res.launch_velocity
				ball.spin = o_res.launch_spin
				ball.last_hit_by = TableSpec.CourtSide.OPPONENT
				ball.bounces_player_side = 0
				ball.bounces_opponent_side = 0
				ball.is_serve = false
				o_cd = 0.25
				rs = RallyRules.on_shot_hit(rs, TableSpec.CourtSide.OPPONENT, o_res.quality)

			max_rally_hits = maxi(max_rally_hits, rs.rally_hits)
			rs = RallyRules.evaluate_ball_events(rs, ball, bres.events)
			if rs.phase != RallyState.Phase.IN_RALLY:
				total_rallies += 1
				rs = RallyRules.prepare_next_point(rs)
				break

	_assert_true(not any_nan, "AI vs AI stress simulation must never produce NaN/Inf")
	_assert_true(total_rallies >= 10, "At least 10 rallies must resolve cleanly without deadlock (got %d)" % total_rallies)
	_assert_true(max_rally_hits >= 3, "AI vs AI rallies must sustain multi-hit exchanges (max_hits=%d)" % max_rally_hits)
	_assert_true(rs.player_score + rs.opponent_score >= 8,
		"Score must progress legitimately across simulated points (got %d-%d)" % [rs.player_score, rs.opponent_score])
	return true


func _test_rally_replay_buffer() -> bool:
	var buf: RallyReplayBuffer = RallyReplayBuffer.new()
	var p: PlayerFootworkState = PlayerFootworkSim.create_default(TableSpec.CourtSide.PLAYER)
	var o: PlayerFootworkState = PlayerFootworkSim.create_default(TableSpec.CourtSide.OPPONENT)
	var b: BallState = BallState.new()

	for i: int in range(600):
		b.position = Vector3(float(i) * 0.01, 0.90, 1.0 - float(i) * 0.005)
		b.spin = Vector3(120.0, 0.0, 0.0)
		p.position_xz = Vector2(float(i) * 0.002, 1.72)
		buf.record_step(RallyReplayBuffer.SAMPLE_INTERVAL, b, p, &"fh_drive_topspin", o, &"idle_ready", -1.0)

	_assert_true(buf.size() == RallyReplayBuffer.MAX_FRAMES, "Replay ring buffer must cap at MAX_FRAMES")
	var dur: float = buf.duration_sec()
	_assert_true(dur > 7.5 and dur < 8.1, "480 frames at 60Hz must span ~8.0s (got %.2f)" % dur)

	var mid: Dictionary = buf.sample_at_time(dur * 0.5)
	_assert_true(mid.has("ball_pos") and mid.has("player_action") and mid["player_action"] == &"fh_drive_topspin",
		"Interpolated replay sample must preserve ball position and rig action")
	var start_s: Dictionary = buf.sample_at_time(0.0)
	var end_s: Dictionary = buf.sample_at_time(dur)
	_assert_true((end_s["ball_pos"] as Vector3).x > (start_s["ball_pos"] as Vector3).x + 2.0,
		"Replay timeline must advance monotonically from oldest to newest sample")
	buf.clear()
	_assert_true(buf.is_empty(), "clear() must empty replay buffer")
	return true


func _test_ai_archetypes_and_targeting() -> bool:
	var chopper_rub: RubberProfile = RubberProfile.create(RubberProfile.Archetype.LONG_PIPS_CHOPPER)
	var smasher_rub: RubberProfile = RubberProfile.create(RubberProfile.Archetype.SPEED_SMASHER)

	var ai: PlayerFootworkState = PlayerFootworkSim.create_default(TableSpec.CourtSide.OPPONENT)
	ai.position_xz = Vector2(0.0, -1.65)
	var ball: BallState = BallState.new()
	ball.position = Vector3(0.05, TableSpec.TABLE_HEIGHT + 0.28, -1.20)
	ball.velocity = Vector3(0.0, -0.4, -8.5)
	ball.spin = TableSpec.spin_for_travel_direction(320.0, 0.0, -1.0)
	ball.last_hit_by = TableSpec.CourtSide.PLAYER
	ball.bounces_opponent_side = 1

	var player_wide_right: Vector2 = Vector2(0.65, 1.78)
	var chop_dec: Dictionary = AiOpponentSim.decide(ai, ball, 4, 0.85, player_wide_right, chopper_rub)
	var smash_dec: Dictionary = AiOpponentSim.decide(ai, ball, 4, 0.85, player_wide_right, smasher_rub)

	_assert_true(chop_dec["should_strike"] and (chop_dec["shot_request"] as ShotRequest).mode == TableSpec.ShotMode.CHOP,
		"Long-Pips Chopper AI must chop heavy incoming topspin")
	_assert_true(smash_dec["should_strike"] and (smash_dec["shot_request"] as ShotRequest).mode == TableSpec.ShotMode.FLAT_HIT,
		"Carbon Speed Smasher AI must aggressively flat-attack mid-high ball")
	var targeted_x: float = (chop_dec["shot_request"] as ShotRequest).target_xz.x
	_assert_true(targeted_x < -0.35,
		"AI facing player camped wide right (+0.65) must attack open left corner (target_x=%.2f)" % targeted_x)

	var easy_dec: Dictionary = AiOpponentSim.decide(ai, ball, 4, 0.25, player_wide_right, smasher_rub)
	var pro_dec: Dictionary = AiOpponentSim.decide(ai, ball, 4, 1.0, player_wide_right, smasher_rub)
	var easy_req: ShotRequest = easy_dec["shot_request"] as ShotRequest
	var pro_req: ShotRequest = pro_dec["shot_request"] as ShotRequest
	_assert_true(easy_req.auto_racket_angle and pro_req.auto_racket_angle,
		"AI must always keep auto_racket_angle enabled at every difficulty")
	_assert_true(pro_req.face_angle_error_deg.length() < 1e-4 and absf(pro_req.timing_error) < 1e-4,
		"Max difficulty AI must have zero face-angle and timing error")
	_assert_true(easy_req.face_angle_error_deg.length() > (smash_dec["shot_request"] as ShotRequest).face_angle_error_deg.length() + 1.5,
		"Lower AI difficulty must produce larger face-angle error (easy=%.2f, hard=%.2f)" % [
			easy_req.face_angle_error_deg.length(), (smash_dec["shot_request"] as ShotRequest).face_angle_error_deg.length()
		])
	_assert_true(absf(easy_req.timing_error) > absf((smash_dec["shot_request"] as ShotRequest).timing_error) + 0.04,
		"Lower AI difficulty must produce larger timing error (easy=%.3f, hard=%.3f)" % [
			absf(easy_req.timing_error), absf((smash_dec["shot_request"] as ShotRequest).timing_error)
		])
	return true


func _test_rally_stats() -> bool:
	var st: RallyStats = RallyStats.new()
	var sweet_res: ShotResult = ShotResult.new()
	sweet_res.quality = TableSpec.ShotQuality.SWEET_SPOT
	sweet_res.launch_velocity = Vector3(0.0, 0.0, -20.0)
	sweet_res.launch_spin = Vector3(314.159, 0.0, 0.0)
	var off_res: ShotResult = ShotResult.new()
	off_res.quality = TableSpec.ShotQuality.OFF_BALANCE_POPUP
	off_res.launch_velocity = Vector3(0.0, 0.0, -7.0)

	st.record_shot(TableSpec.CourtSide.PLAYER, sweet_res, 5)
	st.record_shot(TableSpec.CourtSide.PLAYER, off_res, 6)
	st.record_shot(TableSpec.CourtSide.OPPONENT, off_res, 7)
	st.record_event(CollisionEvent.new(TableSpec.ContactType.TABLE_EDGE, TableSpec.CourtSide.OPPONENT, Vector3.ZERO, 0.5))

	_assert_true(absf(st.sweet_spot_percent() - 50.0) < 0.1, "1 of 2 sweet spot hits must equal 50%")
	_assert_true(absf(st.max_speed_kmh() - 72.0) < 0.2, "20 m/s must report 72 km/h")
	_assert_true(absf(st.max_spin_rps() - 50.0) < 0.2, "314.159 rad/s must report 50 rev/s")
	_assert_true(st.ai_stumbles_forced == 1 and st.edge_balls == 1 and st.longest_rally_hits == 7,
		"RallyStats must track AI stumbles forced, edge balls, and longest rally")
	return true


func _test_stroke_gesture_solver() -> bool:
	var vp: Vector2 = Vector2(1280.0, 720.0)

	var chord_compound: Vector2 = StrokeGestureSolver.resolve_spin_chord(true, false, false, true, false)
	var chord_cancel_v: Vector2 = StrokeGestureSolver.resolve_spin_chord(true, true, false, false, false)
	var chord_cancel_h: Vector2 = StrokeGestureSolver.resolve_spin_chord(false, false, true, true, false)
	var chord_flat: Vector2 = StrokeGestureSolver.resolve_spin_chord(false, false, false, false, true)
	_assert_true(is_equal_approx(chord_compound.x, 1.0) and is_equal_approx(chord_compound.y, 1.0),
		"MB5 + RMB chord must resolve to (+1.0 topspin, +1.0 right sidespin)")
	_assert_true(is_equal_approx(chord_cancel_v.x, 0.0) and is_equal_approx(chord_cancel_h.y, 0.0),
		"Opposing buttons on the same axis must cancel cleanly to 0.0")
	_assert_true(chord_flat.is_equal_approx(Vector2.ZERO), "MMB Flat chord must resolve to zero spin")

	var slow_attack: Dictionary = StrokeGestureSolver.solve_stance_gesture(
		TableSpec.Stance.FOREHAND, true, false, false, true, false, Vector2(0.0, -90.0), 280.0, vp, 1.0
	)
	var med_attack: Dictionary = StrokeGestureSolver.solve_stance_gesture(
		TableSpec.Stance.FOREHAND, true, false, false, true, false, Vector2(0.0, -90.0), 860.0, vp, 1.0
	)
	var fast_attack: Dictionary = StrokeGestureSolver.solve_stance_gesture(
		TableSpec.Stance.FOREHAND, true, false, false, true, false, Vector2(0.0, -90.0), 1750.0, vp, 1.0
	)
	_assert_true(slow_attack["mode"] == TableSpec.ShotMode.DRIVE and float(slow_attack["topspin_input"]) > 0.9 and float(slow_attack["sidespin_input"]) > 0.9,
		"MB5 + RMB upward swipe in Forehand must produce compound topspin+right-sidespin DRIVE")
	_assert_true(String(slow_attack["speed_band"]) == "SLOW" and String(med_attack["speed_band"]) == "MED" and String(fast_attack["speed_band"]) == "FAST",
		"Windowed px/sec velocity must separate SLOW / MED / FAST bands cleanly")
	_assert_true(float(slow_attack["stroke_speed"]) < float(med_attack["stroke_speed"]) - 0.15 and float(med_attack["stroke_speed"]) < float(fast_attack["stroke_speed"]) - 0.15,
		"SLOW < MED < FAST stroke speeds must increase distinctly (%.2f, %.2f, %.2f)" % [
			float(slow_attack["stroke_speed"]), float(med_attack["stroke_speed"]), float(fast_attack["stroke_speed"])
		])

	var sens_low: Dictionary = StrokeGestureSolver.solve_stance_gesture(
		TableSpec.Stance.FOREHAND, true, false, false, false, false, Vector2(0.0, -80.0), 860.0, vp, GameConfig.swipe_sensitivity_scale_for_level(1)
	)
	var sens_high: Dictionary = StrokeGestureSolver.solve_stance_gesture(
		TableSpec.Stance.FOREHAND, true, false, false, false, false, Vector2(0.0, -80.0), 860.0, vp, GameConfig.swipe_sensitivity_scale_for_level(10)
	)
	_assert_true(float(sens_high["stroke_speed"]) > float(sens_low["stroke_speed"]) + 0.35,
		"Higher swipe sensitivity must scale identical px/sec swipe into faster stroke_speed (low=%.2f, high=%.2f)" % [
			float(sens_low["stroke_speed"]), float(sens_high["stroke_speed"])
		])

	var back_up_stripped: Dictionary = StrokeGestureSolver.solve_stance_gesture(
		TableSpec.Stance.FOREHAND, false, true, false, false, false, Vector2(0.0, -100.0), 900.0, vp, 1.0
	)
	_assert_true(bool(back_up_stripped["stripped_forbidden_spin"]) and is_equal_approx(float(back_up_stripped["topspin_input"]), 0.0) and back_up_stripped["mode"] == TableSpec.ShotMode.FLAT_HIT,
		"MB4 Backspin + upward Attack swipe must strip forbidden backspin into FLAT_HIT")

	var top_down_stripped: Dictionary = StrokeGestureSolver.solve_stance_gesture(
		TableSpec.Stance.BACKHAND, true, false, false, false, false, Vector2(0.0, 110.0), 900.0, vp, 1.0
	)
	_assert_true(bool(top_down_stripped["stripped_forbidden_spin"]) and is_equal_approx(float(top_down_stripped["topspin_input"]), 0.0) and top_down_stripped["mode"] == TableSpec.ShotMode.CHOP,
		"MB5 Topspin + downward Chop swipe must strip forbidden topspin into flat CHOP")

	var back_down_chop: Dictionary = StrokeGestureSolver.solve_stance_gesture(
		TableSpec.Stance.BACKHAND, false, true, true, false, false, Vector2(0.0, 110.0), 900.0, vp, 1.0
	)
	_assert_true(not bool(back_down_chop["stripped_forbidden_spin"]) and back_down_chop["mode"] == TableSpec.ShotMode.CHOP and float(back_down_chop["topspin_input"]) <= -0.95 and float(back_down_chop["sidespin_input"]) <= -0.95,
		"MB4 + LMB downward swipe must produce heavy backspin + left-sidespin CHOP")

	var push_top_stripped: Dictionary = StrokeGestureSolver.solve_stance_gesture(
		TableSpec.Stance.PUSH, true, false, false, false, false, Vector2(0.0, -40.0), 300.0, vp, 1.0
	)
	var push_back_long: Dictionary = StrokeGestureSolver.solve_stance_gesture(
		TableSpec.Stance.PUSH, false, true, false, false, false, Vector2(0.0, -140.0), 1200.0, vp, 1.0
	)
	_assert_true(push_top_stripped["mode"] == TableSpec.ShotMode.PUSH and bool(push_top_stripped["stripped_forbidden_spin"]) and is_equal_approx(float(push_top_stripped["topspin_input"]), 0.0),
		"MB5 Topspin in PUSH stance must strip topspin into Flat Push")
	_assert_true(push_back_long["mode"] == TableSpec.ShotMode.PUSH and float(push_back_long["topspin_input"]) <= -0.85 and float(push_back_long["stroke_distance"]) > float(push_top_stripped["stroke_distance"]) + 0.35,
		"Fast longer backspin Push must produce heavy backspin and deeper stroke_distance than short slow Push")

	var err_apex: float = StrokeGestureSolver.compute_timing_error(1.20, 1.84, TableSpec.CourtSide.PLAYER, 0.0)
	var err_rising: float = StrokeGestureSolver.compute_timing_error(1.20, 1.84, TableSpec.CourtSide.PLAYER, 2.2)
	_assert_true(absf(err_rising) > absf(err_apex) + 0.02,
		"Rising ball velocity must amplify timing error (apex=%.3f, rising=%.3f)" % [err_apex, err_rising])
	return true


func _test_drill_manager() -> bool:
	var singles: Array[DrillManager.DrillType] = DrillManager.all_single_drills()
	var combos: Array[DrillManager.DrillType] = DrillManager.all_combo_drills()
	_assert_true(singles.size() == 11, "Expected 11 single-shot practice drills, got %d" % singles.size())
	_assert_true(combos.size() == 5, "Expected 5 combination practice drills, got %d" % combos.size())

	var dm: DrillManager = DrillManager.new()
	_assert_true(dm.active_drill == DrillManager.DrillType.SINGLE_TOPSPIN,
		"Default Practice drill must be SINGLE_TOPSPIN")

	for sd: DrillManager.DrillType in singles:
		_assert_true(not DrillManager.is_combination(sd), "%s must classify as single shot" % DrillManager.drill_name(sd))
		dm.set_drill(sd)
		var fd: Dictionary = dm.next_feed_request()
		var req: ShotRequest = fd["request"] as ShotRequest
		var res: ShotResult = ShotSolver.solve(req)
		_assert_true(res.launch_velocity.is_finite() and res.launch_velocity.length() > 2.0,
			"Single drill %s must solve a valid live shot" % DrillManager.drill_name(sd))

	for cd: DrillManager.DrillType in combos:
		_assert_true(DrillManager.is_combination(cd), "%s must classify as combination drill" % DrillManager.drill_name(cd))

	dm.set_drill(DrillManager.DrillType.COMBO_FALKENBERG)
	var f1: ShotRequest = dm.next_feed_request()["request"] as ShotRequest
	var f2: ShotRequest = dm.next_feed_request()["request"] as ShotRequest
	var f3: ShotRequest = dm.next_feed_request()["request"] as ShotRequest
	_assert_true(f1.target_xz.x < -0.40 and f2.target_xz.x < -0.40 and f3.target_xz.x > 0.50,
		"Falkenberg drill must cycle BH -> BH step-around -> wide FH")

	for _i: int in range(10):
		dm.record_return(TableSpec.ShotQuality.SWEET_SPOT)
	_assert_true(dm.streak == 10 and dm.rating_label() == "GOLD",
		"10 straight Sweet Spot returns must earn GOLD rating (got %s)" % dm.rating_label())
	dm.record_miss()
	_assert_true(dm.streak == 0 and dm.best_streak == 10,
		"Miss must reset current streak while preserving best_streak")

	dm.set_drill(DrillManager.DrillType.COMBO_ATTACK_DEFEND)
	var a1: ShotRequest = dm.next_feed_request()["request"] as ShotRequest
	var a2: ShotRequest = dm.next_feed_request()["request"] as ShotRequest
	var a3: ShotRequest = dm.next_feed_request()["request"] as ShotRequest
	_assert_true(a1.mode == TableSpec.ShotMode.DRIVE and a2.mode == TableSpec.ShotMode.CHOP and a3.contact_position.y > 1.15,
		"Attack-Defend combo must cycle Loop -> Chop -> High Lob")

	dm.set_drill(DrillManager.DrillType.COMBO_ALL_SHOTS_MIX)
	var seen_modes: Dictionary = {}
	var saw_compound_spin: bool = false
	for _k: int in range(11):
		var mix_req: ShotRequest = dm.next_feed_request()["request"] as ShotRequest
		seen_modes[mix_req.mode] = true
		if absf(mix_req.topspin_input) >= 0.70 and absf(mix_req.sidespin_input) >= 0.70:
			saw_compound_spin = true
	_assert_true(seen_modes.size() == 4 and saw_compound_spin,
		"COMBO_ALL_SHOTS_MIX must cover all 4 ShotModes and compound spins across 11 feeds")
	return true


func _test_best_of_5_sets() -> bool:
	var rs: RallyState = RallyState.new()
	rs.games_to_win = 3
	rs.player_score = 10
	rs.opponent_score = 8
	rs.phase = RallyState.Phase.IN_RALLY

	var win_ball: BallState = BallState.new()
	win_ball.last_hit_by = TableSpec.CourtSide.PLAYER
	win_ball.bounces_opponent_side = 2
	var evs: Array[CollisionEvent] = [CollisionEvent.new(TableSpec.ContactType.TABLE_SURFACE, TableSpec.CourtSide.OPPONENT, Vector3(0.0, 0.78, -0.8), 0.5)]

	rs = RallyRules.evaluate_ball_events(rs, win_ball, evs)
	_assert_true(rs.phase == RallyState.Phase.GAME_OVER and rs.player_games == 1,
		"Winning Game 1 in Best-of-5 must enter GAME_OVER with player_games=1")
	rs = RallyRules.prepare_next_point(rs)
	_assert_true(rs.phase == RallyState.Phase.WAITING_SERVE and rs.player_score == 0 and rs.opponent_score == 0,
		"prepare_next_point after GAME_OVER must reset game scores to 0-0")
	_assert_true(rs.server == TableSpec.CourtSide.OPPONENT,
		"Opening server must alternate to OPPONENT for Game 2")

	rs.player_games = 2
	rs.player_score = 10
	rs.opponent_score = 5
	rs.phase = RallyState.Phase.IN_RALLY
	rs = RallyRules.evaluate_ball_events(rs, win_ball, evs)
	_assert_true(rs.phase == RallyState.Phase.MATCH_OVER and rs.player_games == 3 and rs.winner == TableSpec.CourtSide.PLAYER,
		"Winning 3rd game must conclude Best-of-5 match with PLAYER winner")
	return true
