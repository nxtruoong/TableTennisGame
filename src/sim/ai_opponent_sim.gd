class_name AiOpponentSim
extends RefCounted

const HOME_POS_XZ: Vector2 = Vector2(-0.12, -1.76)
const INTERCEPT_Z_DEPTH: float = -1.52
const SIDESTEP_TRIGGER_DIST: float = 0.62
const DIVE_TRIGGER_DIST: float = 1.18


static func decide(
	ai_state: PlayerFootworkState,
	ball: BallState,
	rally_hits: int,
	difficulty: float = 0.75
) -> Dictionary:
	var cmd: FootworkInput = FootworkInput.new()
	cmd.aim_target_xz = Vector2(0.0, 0.90)

	var ball_heading_to_ai: bool = (
		ball.is_live
		and ball.last_hit_by == TableSpec.CourtSide.PLAYER
		and (ball.velocity.z < -0.5 or ball.position.z < 0.0)
	)

	var target_pos_xz: Vector2 = HOME_POS_XZ
	if ball_heading_to_ai:
		target_pos_xz = _predict_intercept_xz(ball)
	var to_target: Vector2 = target_pos_xz - ai_state.position_xz
	var dist: float = to_target.length()

	if dist > 0.09:
		cmd.move_dir_xz = to_target.normalized()
		if ball_heading_to_ai and dist >= DIVE_TRIGGER_DIST and ball.position.z < -0.55 and ai_state.dive_cooldown <= 0.0:
			cmd.trigger_dive = true
		elif ball_heading_to_ai and dist >= SIDESTEP_TRIGGER_DIST and ball.position.z < 0.25 and ai_state.sidestep_cooldown <= 0.0:
			cmd.trigger_sidestep = true

	var should_strike: bool = false
	var shot_req: ShotRequest = null
	var reach_eval: StrikeReachEval = null

	if ball_heading_to_ai and ball.bounces_opponent_side == 1 and ball.position.z <= -0.95:
		reach_eval = PlayerFootworkSim.evaluate_contact(ai_state, ball.position)
		var ball_near_strike_depth: bool = ball.position.z <= ai_state.position_xz.y + 0.68
		var falling_or_apex: bool = ball.velocity.y <= 0.65 or ball.position.y >= TableSpec.TABLE_HEIGHT + 0.28
		if reach_eval.reachable and ball_near_strike_depth and falling_or_apex:
			should_strike = true
			shot_req = _build_return_request(ai_state, ball, reach_eval, rally_hits, difficulty)

	return {
		"footwork_input": cmd,
		"should_strike": should_strike,
		"shot_request": shot_req,
		"reach_eval": reach_eval,
	}


static func _predict_intercept_xz(ball: BallState) -> Vector2:
	if ball.bounces_opponent_side >= 1:
		var t_to_line: float = clampf((INTERCEPT_Z_DEPTH - ball.position.z) / minf(ball.velocity.z, -1.0), 0.0, 0.45)
		var est_x: float = clampf(ball.position.x + ball.velocity.x * t_to_line, -1.65, 1.65)
		var est_z: float = clampf(ball.position.z + ball.velocity.z * t_to_line - 0.35, -2.55, -1.55)
		return Vector2(est_x, est_z)

	var post_state: BallState = null
	var land_xz: Vector2 = Vector2.ZERO
	if ball.is_serve and ball.bounces_player_side == 0:
		var serve_sample: Dictionary = BallPhysics.simulate_serve_trajectory(ball, 1.8, TableSpec.FIXED_DT * 2.0)
		post_state = serve_sample["final_state"] as BallState
		land_xz = serve_sample["receiver_landing_xz"]
	else:
		var sample: Dictionary = BallPhysics.simulate_until_first_bounce(ball, 1.4, TableSpec.FIXED_DT * 2.0)
		post_state = sample["final_state"] as BallState
		land_xz = sample["landing_xz"]
	var post_vx: float = post_state.velocity.x
	var post_vz: float = minf(post_state.velocity.z, -1.5)
	var lookahead: float = clampf((-1.45 - land_xz.y) / post_vz, 0.06, 0.32)
	var intercept_x: float = clampf(land_xz.x + post_vx * lookahead, -1.65, 1.65)
	var intercept_z: float = clampf(land_xz.y + post_vz * lookahead - 0.38, -2.45, -1.55)
	return Vector2(intercept_x, intercept_z)


static func build_serve_request(ai_state: PlayerFootworkState, point_index: int, difficulty: float = 0.75) -> ShotRequest:
	var req: ShotRequest = ShotRequest.new()
	req.striker = TableSpec.CourtSide.OPPONENT
	req.contact_position = Vector3(ai_state.position_xz.x - 0.14, TableSpec.TABLE_HEIGHT + 0.24, -1.48)
	req.in_sweet_spot = true
	req.balance = 1.0
	var variant: int = posmod(point_index, 3)
	match variant:
		0:
			req.mode = TableSpec.ShotMode.DRIVE
			req.topspin_input = 0.20
			req.sidespin_input = -0.90
			req.stroke_speed = lerpf(0.60, 0.88, difficulty)
			req.stroke_distance = 0.35
			req.target_xz = Vector2(0.30, 0.62)
		1:
			req.mode = TableSpec.ShotMode.PUSH
			req.topspin_input = -0.92
			req.sidespin_input = 0.35
			req.stroke_speed = lerpf(0.55, 0.85, difficulty)
			req.stroke_distance = 0.18
			req.target_xz = Vector2(-0.24, 0.52)
		_:
			req.mode = TableSpec.ShotMode.DRIVE
			req.topspin_input = 0.85
			req.sidespin_input = 0.55
			req.stroke_speed = lerpf(0.68, 0.94, difficulty)
			req.stroke_distance = 0.88
			req.target_xz = Vector2(0.38, 1.12)
	return req


static func _build_return_request(
	ai_state: PlayerFootworkState,
	ball: BallState,
	reach: StrikeReachEval,
	rally_hits: int,
	difficulty: float
) -> ShotRequest:
	var req: ShotRequest = ShotRequest.new()
	req.striker = TableSpec.CourtSide.OPPONENT
	req.contact_position = ball.position
	req.incoming_velocity = ball.velocity
	req.incoming_spin = ball.spin
	req.balance = reach.effective_balance
	req.in_sweet_spot = reach.in_sweet_spot
	req.sidestep_tilted = reach.sidestep_tilted

	var aim_x: float = 0.44 if (rally_hits % 2 == 0) else -0.44
	var aim_z: float = 0.96 if (rally_hits % 3 != 0) else 0.72
	req.target_xz = Vector2(aim_x, aim_z)

	var incoming_top: float = TableSpec.topspin_along_travel(ball.spin, -1.0)
	var incoming_side: float = TableSpec.sidespin_right_rate(ball.spin)

	if ball.position.y >= TableSpec.TABLE_HEIGHT + 0.38 and reach.effective_balance >= 0.65:
		req.mode = TableSpec.ShotMode.FLAT_HIT
		req.stroke_speed = lerpf(0.70, 0.92, difficulty)
		req.topspin_input = 0.0
		req.sidespin_input = 0.0
	elif incoming_top < -120.0 and ball.position.z > -1.25:
		req.mode = TableSpec.ShotMode.PUSH
		req.topspin_input = -0.75
		req.stroke_distance = 0.25 if (rally_hits % 3 == 0) else 0.80
		req.stroke_speed = lerpf(0.45, 0.78, difficulty)
		req.sidespin_input = clampf(-incoming_side / 320.0, -0.5, 0.5)
	elif incoming_top > 180.0 and reach.effective_balance < 0.62:
		req.mode = TableSpec.ShotMode.CHOP
		req.topspin_input = -0.85
		req.stroke_speed = lerpf(0.50, 0.75, difficulty)
		req.sidespin_input = 0.25 if aim_x > 0.0 else -0.25
	else:
		req.mode = TableSpec.ShotMode.DRIVE
		req.topspin_input = lerpf(0.55, 0.90, difficulty)
		req.sidespin_input = clampf(-incoming_side / 300.0 + (0.35 if rally_hits % 4 == 1 else -0.35 if rally_hits % 4 == 3 else 0.0), -0.85, 0.85)
		req.stroke_speed = lerpf(0.52, 0.84, difficulty)
		req.stroke_distance = 0.75

	req.timing_error = (1.0 - clampf(difficulty, 0.2, 1.0)) * (0.06 if (rally_hits % 2 == 0) else -0.06)
	return req
