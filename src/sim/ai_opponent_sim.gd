class_name AiOpponentSim
extends RefCounted

const HOME_DEPTH_Z: float = 1.76
const INTERCEPT_DEPTH_Z: float = 1.52
const DIVE_TRIGGER_DIST: float = 1.18


static func decide(
	ai_state: PlayerFootworkState,
	ball: BallState,
	rally_hits: int,
	difficulty: float = 0.75,
	opponent_pos_xz: Vector2 = Vector2.ZERO,
	ai_rubber: RubberProfile = null
) -> Dictionary:
	var my_side: TableSpec.CourtSide = ai_state.side
	var other_side: TableSpec.CourtSide = (
		TableSpec.CourtSide.OPPONENT
		if my_side == TableSpec.CourtSide.PLAYER
		else TableSpec.CourtSide.PLAYER
	)
	var side_sign: float = 1.0 if my_side == TableSpec.CourtSide.PLAYER else -1.0
	var out_dir_z: float = -side_sign
	var my_bounces: int = (
		ball.bounces_player_side
		if my_side == TableSpec.CourtSide.PLAYER
		else ball.bounces_opponent_side
	)
	var other_bounces: int = (
		ball.bounces_opponent_side
		if my_side == TableSpec.CourtSide.PLAYER
		else ball.bounces_player_side
	)

	var style: RubberProfile.Archetype = ai_rubber.archetype if ai_rubber != null else RubberProfile.Archetype.ALL_ROUND
	var home_depth: float = HOME_DEPTH_Z
	match style:
		RubberProfile.Archetype.TACKY_LOOPER:
			home_depth = 1.88
		RubberProfile.Archetype.SPEED_SMASHER:
			home_depth = 1.56
		RubberProfile.Archetype.LONG_PIPS_CHOPPER:
			home_depth = 2.06

	var cmd: FootworkInput = FootworkInput.new()
	cmd.aim_target_xz = Vector2(0.0, out_dir_z * 0.90)

	var ball_heading_to_me: bool = (
		ball.is_live
		and ball.last_hit_by == other_side
		and (ball.velocity.z * side_sign > 0.5 or ball.position.z * side_sign > 0.0)
	)

	var target_pos_xz: Vector2 = Vector2(0.12 * side_sign, home_depth * side_sign)
	if ball_heading_to_me:
		target_pos_xz = _predict_intercept_xz(ball, side_sign, my_bounces, other_bounces, style)
	var to_target: Vector2 = target_pos_xz - ai_state.position_xz
	var dist: float = to_target.length()

	if dist > 0.09:
		cmd.move_dir_xz = to_target.normalized()
		if ball_heading_to_me and dist >= DIVE_TRIGGER_DIST and ball.position.z * side_sign > 0.55 and ai_state.dive_cooldown <= 0.0:
			cmd.trigger_dive = true

	var desired_stance: TableSpec.Stance = TableSpec.Stance.FOREHAND
	var right_x: float = 1.0 if my_side == TableSpec.CourtSide.PLAYER else -1.0
	if ball_heading_to_me:
		var incoming_top: float = TableSpec.topspin_along_travel(ball.spin, side_sign)
		var local_ball_x: float = (ball.position.x - ai_state.position_xz.x) * right_x
		if incoming_top < -120.0 and ball.position.z * side_sign < 1.25:
			desired_stance = TableSpec.Stance.PUSH
		elif local_ball_x < -0.06:
			desired_stance = TableSpec.Stance.BACKHAND
		else:
			desired_stance = TableSpec.Stance.FOREHAND

	var should_strike: bool = false
	var shot_req: ShotRequest = null
	var reach_eval: StrikeReachEval = null

	if ball_heading_to_me and my_bounces == 1 and ball.position.z * side_sign >= 0.85:
		var eval_state: PlayerFootworkState = ai_state.duplicate_state()
		eval_state.stance = desired_stance
		reach_eval = PlayerFootworkSim.evaluate_contact(eval_state, ball.position)
		var ball_near_strike_depth: bool = (ai_state.position_xz.y - ball.position.z) * side_sign <= 0.68
		var rising_ok: bool = style == RubberProfile.Archetype.SPEED_SMASHER and ball.position.y >= TableSpec.TABLE_HEIGHT + 0.16
		var falling_or_apex: bool = rising_ok or ball.velocity.y <= 0.65 or ball.position.y >= TableSpec.TABLE_HEIGHT + 0.28
		if reach_eval.reachable and ball_near_strike_depth and falling_or_apex:
			should_strike = true
			shot_req = _build_return_request(eval_state, ball, reach_eval, rally_hits, difficulty, side_sign, opponent_pos_xz, ai_rubber)

	return {
		"footwork_input": cmd,
		"should_strike": should_strike,
		"shot_request": shot_req,
		"reach_eval": reach_eval,
		"desired_stance": desired_stance,
	}


static func _predict_intercept_xz(
	ball: BallState,
	side_sign: float,
	my_bounces: int,
	other_bounces: int,
	style: RubberProfile.Archetype = RubberProfile.Archetype.ALL_ROUND
) -> Vector2:
	var depth_bias: float = 0.0
	if style == RubberProfile.Archetype.SPEED_SMASHER:
		depth_bias = -0.14
	elif style == RubberProfile.Archetype.LONG_PIPS_CHOPPER:
		depth_bias = 0.26
	elif style == RubberProfile.Archetype.TACKY_LOOPER:
		depth_bias = 0.10

	if my_bounces >= 1:
		var vz_toward: float = maxf(ball.velocity.z * side_sign, 1.0)
		var depth_left: float = (INTERCEPT_DEPTH_Z + depth_bias) - ball.position.z * side_sign
		var t_to_line: float = clampf(depth_left / vz_toward, 0.0, 0.45)
		var est_x: float = clampf(ball.position.x + ball.velocity.x * t_to_line, -1.65, 1.65)
		var est_depth: float = clampf(ball.position.z * side_sign + vz_toward * t_to_line + 0.35 + depth_bias * 0.5, 1.50, 2.75)
		return Vector2(est_x, est_depth * side_sign)

	var post_state: BallState = null
	var land_xz: Vector2 = Vector2.ZERO
	if ball.is_serve and other_bounces == 0:
		var serve_sample: Dictionary = BallPhysics.simulate_serve_trajectory(ball, 1.8, TableSpec.FIXED_DT * 2.0)
		post_state = serve_sample["final_state"] as BallState
		land_xz = serve_sample["receiver_landing_xz"]
	else:
		var sample: Dictionary = BallPhysics.simulate_until_first_bounce(ball, 1.4, TableSpec.FIXED_DT * 2.0)
		post_state = sample["final_state"] as BallState
		land_xz = sample["landing_xz"]
	var post_vx: float = post_state.velocity.x
	var post_vz_toward: float = maxf(post_state.velocity.z * side_sign, 1.5)
	var lookahead: float = clampf((1.45 + depth_bias - land_xz.y * side_sign) / post_vz_toward, 0.06, 0.38)
	var intercept_x: float = clampf(land_xz.x + post_vx * lookahead, -1.65, 1.65)
	var intercept_depth: float = clampf(land_xz.y * side_sign + post_vz_toward * lookahead + 0.38 + depth_bias * 0.4, 1.50, 2.70)
	return Vector2(intercept_x, intercept_depth * side_sign)


static func build_serve_request(ai_state: PlayerFootworkState, point_index: int, difficulty: float = 0.75) -> ShotRequest:
	var side_sign: float = 1.0 if ai_state.side == TableSpec.CourtSide.PLAYER else -1.0
	var out_dir_z: float = -side_sign
	var req: ShotRequest = ShotRequest.new()
	req.striker = ai_state.side
	req.contact_position = Vector3(clampf(ai_state.position_xz.x + 0.14 * side_sign, -0.65, 0.65), TableSpec.TABLE_HEIGHT + 0.24, 1.48 * side_sign)
	req.in_sweet_spot = true
	req.balance = 1.0
	req.auto_racket_angle = true
	var variant: int = posmod(point_index, 3)
	match variant:
		0:
			req.mode = TableSpec.ShotMode.DRIVE
			req.topspin_input = 0.20
			req.sidespin_input = 0.90 * side_sign
			req.stroke_speed = lerpf(0.60, 0.88, difficulty)
			req.stroke_distance = 0.35
			req.target_xz = Vector2(-0.30 * side_sign, out_dir_z * 0.62)
		1:
			req.mode = TableSpec.ShotMode.PUSH
			req.topspin_input = -0.92
			req.sidespin_input = -0.35 * side_sign
			req.stroke_speed = lerpf(0.55, 0.85, difficulty)
			req.stroke_distance = 0.18
			req.target_xz = Vector2(0.24 * side_sign, out_dir_z * 0.52)
		_:
			req.mode = TableSpec.ShotMode.DRIVE
			req.topspin_input = 0.85
			req.sidespin_input = -0.55 * side_sign
			req.stroke_speed = lerpf(0.68, 0.94, difficulty)
			req.stroke_distance = 0.88
			req.target_xz = Vector2(-0.38 * side_sign, out_dir_z * 1.12)
	return req


static func _build_return_request(
	ai_state: PlayerFootworkState,
	ball: BallState,
	reach: StrikeReachEval,
	rally_hits: int,
	difficulty: float,
	side_sign: float,
	opponent_pos_xz: Vector2 = Vector2.ZERO,
	ai_rubber: RubberProfile = null
) -> ShotRequest:
	var out_dir_z: float = -side_sign
	var style: RubberProfile.Archetype = ai_rubber.archetype if ai_rubber != null else RubberProfile.Archetype.ALL_ROUND
	var req: ShotRequest = ShotRequest.new()
	req.striker = ai_state.side
	req.contact_position = ball.position
	req.incoming_velocity = ball.velocity
	req.incoming_spin = ball.spin
	req.balance = reach.effective_balance
	req.in_sweet_spot = reach.in_sweet_spot
	req.rubber = ai_rubber
	req.auto_racket_angle = true

	var aim_x: float = 0.44 if (rally_hits % 2 == 0) else -0.44
	var aim_z: float = out_dir_z * (0.96 if (rally_hits % 3 != 0) else 0.72)
	if opponent_pos_xz.length_squared() > 0.01:
		if absf(opponent_pos_xz.x) > 0.30:
			aim_x = -signf(opponent_pos_xz.x) * lerpf(0.42, 0.62, difficulty)
		elif rally_hits % 3 == 0:
			aim_x = clampf(opponent_pos_xz.x + 0.08 * side_sign, -0.55, 0.55)
		if absf(opponent_pos_xz.y) > 2.05 and rally_hits % 2 == 1:
			aim_z = out_dir_z * 0.48
	req.target_xz = Vector2(aim_x, aim_z)

	var incoming_top: float = TableSpec.topspin_along_travel(ball.spin, side_sign)
	var incoming_side: float = TableSpec.sidespin_right_rate(ball.spin)

	if style == RubberProfile.Archetype.LONG_PIPS_CHOPPER and incoming_top > 90.0:
		req.mode = TableSpec.ShotMode.CHOP
		req.topspin_input = -0.95
		req.stroke_speed = lerpf(0.58, 0.86, difficulty)
		req.sidespin_input = 0.30 if aim_x > 0.0 else -0.30
	elif ball.position.y >= TableSpec.TABLE_HEIGHT + 0.36 and reach.effective_balance >= 0.62:
		req.mode = TableSpec.ShotMode.FLAT_HIT
		req.stroke_speed = lerpf(0.74, 0.96, difficulty)
		req.topspin_input = 0.0
		req.sidespin_input = 0.0
	elif style == RubberProfile.Archetype.SPEED_SMASHER and ball.position.y >= TableSpec.TABLE_HEIGHT + 0.20 and incoming_top >= -90.0:
		req.mode = TableSpec.ShotMode.FLAT_HIT
		req.stroke_speed = lerpf(0.68, 0.90, difficulty)
		req.topspin_input = 0.15
		req.sidespin_input = 0.0
	elif incoming_top < -120.0 and ball.position.z * side_sign < 1.25:
		req.mode = TableSpec.ShotMode.PUSH
		req.topspin_input = -0.78
		req.stroke_distance = 0.22 if (rally_hits % 3 == 0 or absf(opponent_pos_xz.y) > 2.05) else 0.82
		req.stroke_speed = lerpf(0.45, 0.78, difficulty)
		req.sidespin_input = clampf(-incoming_side / 320.0, -0.5, 0.5)
	elif incoming_top > 180.0 and reach.effective_balance < 0.62:
		req.mode = TableSpec.ShotMode.CHOP
		req.topspin_input = -0.85
		req.stroke_speed = lerpf(0.50, 0.75, difficulty)
		req.sidespin_input = 0.25 if aim_x > 0.0 else -0.25
	else:
		req.mode = TableSpec.ShotMode.DRIVE
		req.topspin_input = (
			lerpf(0.82, 1.0, difficulty)
			if style == RubberProfile.Archetype.TACKY_LOOPER
			else lerpf(0.55, 0.90, difficulty)
		)
		var side_extra: float = 0.50 if style == RubberProfile.Archetype.TACKY_LOOPER else 0.35
		req.sidespin_input = clampf(-incoming_side / 300.0 + (side_extra if rally_hits % 4 == 1 else -side_extra if rally_hits % 4 == 3 else 0.0), -0.90, 0.90)
		req.stroke_speed = lerpf(0.54, 0.86, difficulty)
		req.stroke_distance = 0.78

	var clamped_diff: float = clampf(difficulty, 0.2, 1.0)
	var err_scale: float = (1.0 - clamped_diff) / 0.8
	var timing_sign: float = 1.0 if (rally_hits % 2 == 0) else -1.0
	var yaw_sign: float = 1.0 if (rally_hits % 3 == 0) else -1.0
	var pitch_sign: float = 1.0 if (rally_hits % 4 < 2) else -1.0
	req.timing_error = err_scale * 0.14 * timing_sign
	req.face_angle_error_deg = Vector2(yaw_sign * err_scale * 5.2, pitch_sign * err_scale * 2.4)
	return req
