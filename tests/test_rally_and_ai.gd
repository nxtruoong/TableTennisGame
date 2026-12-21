class_name TestRallyAndAi
extends RefCounted

var passed: int = 0
var failed: int = 0
var failures: Array[String] = []
var _case_assertions: int = 0


func run_all() -> void:
	_run_case("rally_rules_11pt_serve_rotation_deuce_and_focus", _test_rally_rules_11pt_serve_rotation_deuce_and_focus)
	_run_case("ai_opponent_intercepts_and_returns_player_drive", _test_ai_opponent_intercepts_and_returns_player_drive)
	_run_case("wide_sidespin_shot_forces_ai_sidestep_or_off_balance", _test_wide_sidespin_shot_forces_ai_sidestep_or_off_balance)
	_run_case("rally_rules_legal_serve_fault_and_let_serve_replay", _test_rally_rules_serve_and_let)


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


func _test_wide_sidespin_shot_forces_ai_sidestep_or_off_balance() -> bool:
	var ai: PlayerFootworkState = PlayerFootworkSim.create_default(TableSpec.CourtSide.OPPONENT)
	ai.position_xz = Vector2(-0.75, -1.78)

	var req: ShotRequest = ShotRequest.new()
	req.striker = TableSpec.CourtSide.PLAYER
	req.contact_position = Vector3(0.0, 0.96, 1.15)
	req.target_xz = Vector2(0.68, -0.82)
	req.mode = TableSpec.ShotMode.DRIVE
	req.topspin_input = 0.55
	req.sidespin_input = 1.0
	req.stroke_speed = 0.85
	req.in_sweet_spot = true
	req.sidestep_tilted = true
	var res: ShotResult = ShotSolver.solve(req)

	var ball: BallState = BallState.new()
	ball.position = req.contact_position
	ball.velocity = res.launch_velocity
	ball.spin = res.launch_spin
	ball.last_hit_by = TableSpec.CourtSide.PLAYER

	var saw_burst_move: bool = false
	var min_ai_balance: float = 1.0
	var dt: float = 1.0 / 120.0
	for _step_i: int in range(160):
		ball = BallPhysics.step(ball, dt).state
		var dec: Dictionary = AiOpponentSim.decide(ai, ball, 3, 0.80)
		ai = PlayerFootworkSim.step(ai, dec["footwork_input"], dt)
		if ai.tier == PlayerFootworkState.Tier.SIDESTEP or ai.tier == PlayerFootworkState.Tier.DIVE:
			saw_burst_move = true
		min_ai_balance = minf(min_ai_balance, ai.balance)
		if dec["should_strike"]:
			ai = PlayerFootworkSim.apply_contact_result(ai, dec["reach_eval"])
			min_ai_balance = minf(min_ai_balance, ai.balance)
			break

	_assert_true(saw_burst_move, "Wide heavy sidespin angle must force AI to trigger SIDESTEP or DIVE")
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
